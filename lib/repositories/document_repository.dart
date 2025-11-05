import 'dart:io';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import '../models/document_model.dart';
import '../services/firestore_service.dart';
import '../services/local_storage_service.dart';
import '../services/encryption_service.dart';
import '../services/cloud_backup_service.dart';

/// Repository for document data access and operations
class DocumentRepository {
  final FirestoreService firestoreService;
  final LocalStorageService storageService;
  final EncryptionService encryptionService;
  final CloudBackupService? cloudBackupService;

  DocumentRepository({
    required this.firestoreService,
    required this.storageService,
    required this.encryptionService,
    this.cloudBackupService,
  });

  /// Expose a simple file-exists check for callers that need to decide
  /// whether a local encrypted file is present on disk.
  Future<bool> localFileExists(String filePath) {
    return storageService.fileExists(filePath);
  }

  // ==================== DOCUMENT UPLOAD ====================

  /// Upload document from image picker
  Future<DocumentModel> uploadDocument({
    required String userId,
    required String memberId,
    required XFile imageFile,
    required DocumentType type,
    String? customType,
    DateTime? expiresAt,
    bool cloudBackupEnabled = false,
  }) async {
    try {
      // Read file bytes
      final bytes = await imageFile.readAsBytes();
      
      // Encrypt data
      final encryptedResult = await encryptionService.encryptData(
        data: bytes,
        userId: userId,
      );
      final encryptedBytes = Uint8List.fromList(encryptedResult['encryptedData']);
      
      // Generate filename for Azure storage
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final azureFileName = '$userId/$memberId/${timestamp}_${imageFile.name}';
      
      // Upload to Azure storage
      final storagePath = await storageService.uploadDocument(
        azureFileName,
        encryptedBytes,
      );
      
      // Create document model
      final document = DocumentModel(
        id: '', // Will be set by Firestore
        type: type,
        customType: customType ?? '',
        filename: imageFile.name,
        storagePath: storagePath,
        backupPath: null,
        uploadedAt: DateTime.now(),
        expiresAt: expiresAt,
        encrypted: true,
        iv: encryptedResult['iv'],
        keyId: encryptedResult['keyId'],
      );
      
      // Save metadata to Firestore
      final docId = await firestoreService.addDocument(userId, memberId, document);

      // Optional cloud backup
      String? backupPath;
      if (cloudBackupEnabled && cloudBackupService != null) {
        try {
          // Ensure Drive AppData scope is granted before first upload attempt
          try { await ensureDriveBackupAccess(); } catch (_) {}
          backupPath = await cloudBackupService!.uploadBackup(
            userId: userId,
            memberId: memberId,
            documentId: docId,
            data: encryptedBytes,
          );
          final updated = document.copyWith(id: docId, backupPath: backupPath);
          await firestoreService.updateDocument(userId, memberId, updated);
          return updated;
        } catch (_) {
          // ignore backup failure; keep local
        }
      }

      return document.copyWith(id: docId, backupPath: backupPath);
    } catch (e) {
      throw Exception('Failed to upload document: $e');
    }
  }

  /// Upload document from file path
  Future<DocumentModel> uploadDocumentFromPath({
    required String userId,
    required String memberId,
    required String filePath,
    required DocumentType type,
    String? customType,
    DateTime? expiresAt,
    bool cloudBackupEnabled = false,
  }) async {
    try {
      final file = File(filePath);
      final bytes = await file.readAsBytes();
      final filename = file.path.split('/').last;
      
      // Encrypt data
      final encryptedResult = await encryptionService.encryptData(
        data: bytes,
        userId: userId,
      );
      final encryptedBytes = Uint8List.fromList(encryptedResult['encryptedData']);
      
      // Generate filename for Azure storage
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final azureFileName = '$userId/$memberId/${timestamp}_$filename';
      
      // Upload to Azure storage
      final storagePath = await storageService.uploadDocument(
        azureFileName,
        encryptedBytes,
      );
      
      // Create document model
      final document = DocumentModel(
        id: '', // Will be set by Firestore
        type: type,
        customType: customType ?? '',
        filename: filename,
        storagePath: storagePath,
        backupPath: null,
        uploadedAt: DateTime.now(),
        expiresAt: expiresAt,
        encrypted: true,
        iv: encryptedResult['iv'],
        keyId: encryptedResult['keyId'],
      );
      
      // Save metadata to Firestore
      final docId = await firestoreService.addDocument(userId, memberId, document);

      // Optional cloud backup
      String? backupPath;
      if (cloudBackupEnabled && cloudBackupService != null) {
        try {
          // Ensure Drive AppData scope is granted before first upload attempt
          try { await ensureDriveBackupAccess(); } catch (_) {}
          backupPath = await cloudBackupService!.uploadBackup(
            userId: userId,
            memberId: memberId,
            documentId: docId,
            data: encryptedBytes,
          );
          final updated = document.copyWith(id: docId, backupPath: backupPath);
          await firestoreService.updateDocument(userId, memberId, updated);
          return updated;
        } catch (_) {
          // ignore backup failure
        }
      }

      return document.copyWith(id: docId, backupPath: backupPath);
    } catch (e) {
      throw Exception('Failed to upload document from path: $e');
    }
  }

  // ==================== DOCUMENT RETRIEVAL ====================

  /// Get all documents for a family member
  Stream<List<DocumentModel>> getDocuments(String userId, String memberId) {
    try {
      return firestoreService.getDocuments(userId, memberId);
    } catch (e) {
      throw Exception('Failed to get documents: $e');
    }
  }

  /// Get single document
  Future<DocumentModel?> getDocument(String userId, String memberId, String documentId) async {
    try {
      return await firestoreService.getDocument(userId, memberId, documentId);
    } catch (e) {
      throw Exception('Failed to get document: $e');
    }
  }

  /// Download and decrypt document
  Future<Uint8List> downloadDocument({
    required String userId,
    required String memberId,
    required DocumentModel document,
  }) async {
    try {
      // Download encrypted data
      Uint8List encryptedData;
      try {
        // Try local first
        encryptedData = await storageService.downloadDocument(document.storagePath);
      } catch (_) {
        // Local missing: try cloud restore if a backup exists
        if (document.backupPath != null && document.backupPath!.isNotEmpty && cloudBackupService != null) {
          final cloudData = await cloudBackupService!.downloadBackup(document.backupPath!);
          // Try to decrypt BEFORE writing to disk or updating metadata
          try {
            final decrypted = await encryptionService.decryptData(
              encryptedData: cloudData,
              ivString: document.iv!,
              userId: userId,
            );
            // Only on successful decrypt, persist the encrypted bytes locally and update metadata
            final timestamp = DateTime.now().millisecondsSinceEpoch;
            final relativeName = '$userId/auto-restore/${timestamp}_${document.filename}';
            final newLocalPath = await storageService.uploadDocument(relativeName, cloudData);
            final restored = document.copyWith(storagePath: newLocalPath, uploadedAt: DateTime.now());
            await firestoreService.updateDocument(userId, memberId, restored);
            return decrypted;
          } catch (decryptionError) {
            // Do not update document; the backup was encrypted with a different key (prior install)
            throw Exception('Encrypted backup cannot be decrypted on this device. Please relink the file to re-encrypt with current keys.');
          }
        } else {
          rethrow;
        }
      }

      // Decrypt data (local path)
      final decryptedData = await encryptionService.decryptData(
        encryptedData: encryptedData,
        ivString: document.iv!,
        userId: userId,
      );
      return decryptedData;
    } catch (e) {
      throw Exception('Failed to download document: $e');
    }
  }

  // ==================== DOCUMENT OPERATIONS ====================

  /// Update document
  Future<void> updateDocument({
    required String userId,
    required String memberId,
    required DocumentModel document,
  }) async {
    try {
      await firestoreService.updateDocument(userId, memberId, document);
    } catch (e) {
      throw Exception('Failed to update document: $e');
    }
  }

  /// Delete document
  Future<void> deleteDocument({
    required String userId,
    required String memberId,
    required DocumentModel document,
  }) async {
    try {
      // Delete from storage
      await storageService.deleteDocument(document.storagePath);
      // Best-effort delete cloud backup
      if (document.backupPath != null && cloudBackupService != null) {
        try { await cloudBackupService!.deleteBackup(document.backupPath!); } catch (_) {}
      }
      
      // Delete metadata from Firestore
      await firestoreService.deleteDocument(userId, memberId, document.id);
    } catch (e) {
      throw Exception('Failed to delete document: $e');
    }
  }

  /// Relink an existing document to a new local file path (after reinstall or move)
  /// Encrypts the new file, stores it locally, updates the document's storagePath/iv/keyId/filename
  /// and persists metadata to Firestore. Returns the updated DocumentModel.
  Future<DocumentModel> relinkDocumentFile({
    required String userId,
    required String memberId,
    required DocumentModel document,
    required String newFilePath,
    bool cloudBackupEnabled = false,
  }) async {
    try {
      // Read source file
      final file = File(newFilePath);
      final bytes = await file.readAsBytes();

      // Encrypt with current user key
      final encryptedResult = await encryptionService.encryptData(
        data: bytes,
        userId: userId,
      );

      // Generate a new relative name under our local storage tree
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final baseName = p.basename(newFilePath);
      final relativeName = '$userId/$memberId/${timestamp}_$baseName';

      // Save encrypted bytes to local storage
      final newStoragePath = await storageService.uploadDocument(
        relativeName,
        Uint8List.fromList(encryptedResult['encryptedData']),
      );

      // Best-effort: remove old local file if it exists
      try {
        await storageService.deleteDocument(document.storagePath);
      } catch (_) {
        // ignore cleanup errors
      }

      // Build updated model
      String? backupPath = document.backupPath;

      // Optional cloud backup upload/refresh
      if (cloudBackupEnabled && cloudBackupService != null) {
        try {
          backupPath = await cloudBackupService!.uploadBackup(
            userId: userId,
            memberId: memberId,
            documentId: document.id,
            data: Uint8List.fromList(encryptedResult['encryptedData']),
          );
        } catch (_) {
          // ignore backup failures
        }
      }

      final updated = document.copyWith(
        storagePath: newStoragePath,
        backupPath: backupPath,
        iv: encryptedResult['iv'],
        keyId: encryptedResult['keyId'],
        filename: baseName,
        uploadedAt: DateTime.now(),
      );

      // Persist metadata update
      await firestoreService.updateDocument(userId, memberId, updated);

      return updated;
    } catch (e) {
      throw Exception('Failed to relink document: $e');
    }
  }

  /// Create a cloud backup for an existing document if it's missing one and the local
  /// encrypted file still exists. Returns the backupPath (Drive fileId) if created, else null.
  Future<String?> backupExistingDocument({
    required String userId,
    required String memberId,
    required DocumentModel document,
  }) async {
    if (cloudBackupService == null) return null;
    if (document.backupPath != null && document.backupPath!.isNotEmpty) return document.backupPath;
    // Ensure local encrypted file exists
    final encryptedBytes = await storageService.downloadDocument(document.storagePath);
    final backupPath = await cloudBackupService!.uploadBackup(
      userId: userId,
      memberId: memberId,
      documentId: document.id,
      data: encryptedBytes,
    );
    final updated = document.copyWith(backupPath: backupPath);
    await firestoreService.updateDocument(userId, memberId, updated);
    return backupPath;
  }

  /// Ensure the user has granted Drive AppData access for backups.
  Future<bool> ensureDriveBackupAccess() async {
    if (cloudBackupService == null) return false;
    return await cloudBackupService!.authService.ensureDriveAppDataScope();
  }

  

  // ==================== SEARCH & FILTER ====================

  /// Search documents
  Future<List<Map<String, dynamic>>> searchDocuments(String userId, String query) async {
    try {
      return await firestoreService.searchDocuments(userId, query);
    } catch (e) {
      throw Exception('Failed to search documents: $e');
    }
  }

  /// Get expiring documents
  Future<List<Map<String, dynamic>>> getExpiringDocuments(String userId, int daysThreshold) async {
    try {
      return await firestoreService.getExpiringDocuments(userId, daysThreshold);
    } catch (e) {
      throw Exception('Failed to get expiring documents: $e');
    }
  }

  // ==================== SHARING ====================

  /// Prepare document for sharing (re-encrypt with one-time key)
  Future<Map<String, dynamic>> prepareForSharing({
    required String userId,
    required String memberId,
    required DocumentModel document,
  }) async {
    try {
      // Download and decrypt original
      final decryptedData = await downloadDocument(
        userId: userId,
        memberId: memberId,
        document: document,
      );
      
      // Re-encrypt with one-time key
      final shareResult = await encryptionService.generateOneTimeKey(decryptedData);
      
      return {
        'data': shareResult['encryptedData'],
        'key': shareResult['key'],
        'iv': shareResult['iv'],
        'filename': document.filename,
      };
    } catch (e) {
      throw Exception('Failed to prepare document for sharing: $e');
    }
  }

  // ==================== DOCUMENT COUNT ====================

  /// Get total document count for a family member
  Future<int> getDocumentCount(String userId, String memberId) async {
    try {
      final stream = getDocuments(userId, memberId);
      final documents = await stream.first;
      return documents.length;
    } catch (e) {
      return 0;
    }
  }
}
