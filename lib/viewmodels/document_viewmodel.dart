import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/document_model.dart';
import '../repositories/document_repository.dart';
import '../services/notification_service.dart';

/// ViewModel for document management operations
class DocumentViewModel extends ChangeNotifier {
  final DocumentRepository documentRepository;
  final NotificationService notificationService;
  final String userId;

  Map<String, List<DocumentModel>> _documentsMap = {};
  Map<String, Uint8List?> _downloadedDocuments = {};
  bool _isLoading = false;
  String? _error;
  List<Map<String, dynamic>> _searchResults = [];

  DocumentViewModel({
    required this.documentRepository,
    required this.notificationService,
    required this.userId,
  });

  // Getters
  bool get isLoading => _isLoading;
  String? get error => _error;
  List<Map<String, dynamic>> get searchResults => _searchResults;

  /// Get documents for a specific family member
  List<DocumentModel> getDocumentsForMember(String memberId) {
    return _documentsMap[memberId] ?? [];
  }

  /// Get downloaded document data
  Uint8List? getDownloadedDocument(String documentId) {
    return _downloadedDocuments[documentId];
  }

  /// Load documents for a family member
  void loadDocuments(String memberId) {
    if (userId.isEmpty) return;

    documentRepository.getDocuments(userId, memberId).listen(
      (documents) async {
        _documentsMap[memberId] = documents;
        _isLoading = false;
        notifyListeners();

        // Cancel and schedule notifications for each document
        for (var doc in documents) {
          await notificationService.cancelExpiryNotifications(doc.id);
          await notificationService.scheduleExpiryNotifications(doc, '');
        }
      },
      onError: (error) {
        _error = error.toString();
        _isLoading = false;
        notifyListeners();
      },
    );
  }

  /// Upload document
  Future<bool> uploadDocument({
    required String memberId,
    required XFile imageFile,
    required DocumentType type,
    String? customType,
    DateTime? expiresAt,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await documentRepository.uploadDocument(
        userId: userId,
        memberId: memberId,
        imageFile: imageFile,
        type: type,
        customType: customType,
        expiresAt: expiresAt,
        cloudBackupEnabled: await _cloudBackupEnabled(),
      );

      _isLoading = false;
      notifyListeners();

      // Scheduling is handled on stream update in loadDocuments

      // Show success notification
      await notificationService.showNotification(
        title: 'Document Uploaded',
        body: 'Your document has been uploaded successfully',
      );

      return true;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Upload document from file path
  Future<bool> uploadDocumentFromPath({
    required String memberId,
    required String filePath,
    required DocumentType type,
    String? customType,
    DateTime? expiresAt,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await documentRepository.uploadDocumentFromPath(
        userId: userId,
        memberId: memberId,
        filePath: filePath,
        type: type,
        customType: customType,
        expiresAt: expiresAt,
        cloudBackupEnabled: await _cloudBackupEnabled(),
      );

      _isLoading = false;
      notifyListeners();

      // Scheduling is handled on stream update in loadDocuments

      // Show success notification
      await notificationService.showNotification(
        title: 'Document Uploaded',
        body: 'Your document has been uploaded successfully',
      );

      return true;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Download and decrypt document
  Future<bool> downloadDocument({
    required String memberId,
    required DocumentModel document,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final data = await documentRepository.downloadDocument(
        userId: userId,
        memberId: memberId,
        document: document,
      );

      _downloadedDocuments[document.id] = data;
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Delete document
  Future<bool> deleteDocument({
    required String memberId,
    required DocumentModel document,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await documentRepository.deleteDocument(
        userId: userId,
        memberId: memberId,
        document: document,
      );

      // Remove from downloaded cache
      _downloadedDocuments.remove(document.id);

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Relink a missing document to a new local file selected by the user
  Future<bool> relinkDocument({
    required String memberId,
    required DocumentModel document,
    required String newFilePath,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final updated = await documentRepository.relinkDocumentFile(
        userId: userId,
        memberId: memberId,
        document: document,
        newFilePath: newFilePath,
        cloudBackupEnabled: await _cloudBackupEnabled(),
      );

      // Update in-memory list
      final list = _documentsMap[memberId] ?? [];
      final idx = list.indexWhere((d) => d.id == document.id);
      if (idx != -1) {
        list[idx] = updated;
        _documentsMap[memberId] = List.from(list);
      }

      // Refresh downloaded cache for this doc
      final data = await documentRepository.downloadDocument(
        userId: userId,
        memberId: memberId,
        document: updated,
      );
      _downloadedDocuments[updated.id] = data;

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // Reads the persisted cloud backup toggle without requiring another ViewModel
  Future<bool> _cloudBackupEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Default ON if unset, aligned with ThemeViewModel defaults
      return prefs.getBool('cloud_backup_enabled') ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Search documents
  Future<void> searchDocuments(String query) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      if (query.trim().isEmpty) {
        _searchResults = [];
        _isLoading = false;
        notifyListeners();
        return;
      }

      _searchResults = await documentRepository.searchDocuments(userId, query.trim());

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Get expiring documents
  Future<List<Map<String, dynamic>>> getExpiringDocuments({int days = 30}) async {
    try {
      return await documentRepository.getExpiringDocuments(userId, days);
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return [];
    }
  }

  /// Prepare document for sharing
  Future<Map<String, dynamic>?> prepareForSharing({
    required DocumentModel document,
    required String memberId,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final result = await documentRepository.prepareForSharing(
        userId: userId,
        memberId: memberId,
        document: document,
      );

      _isLoading = false;
      notifyListeners();
      return result;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return null;
    }
  }

  /// Clear downloaded document from cache
  void clearDownloadedDocument(String documentId) {
    _downloadedDocuments.remove(documentId);
    notifyListeners();
  }

  /// Clear all downloaded documents
  void clearAllDownloadedDocuments() {
    _downloadedDocuments.clear();
    notifyListeners();
  }

  /// Clear error
  void clearError() {
    _error = null;
    notifyListeners();
  }

  /// Clear search results
  void clearSearch() {
    _searchResults = [];
    notifyListeners();
  }

  /// Backup all documents that currently lack a cloud backup but still have a local file
  /// Returns a map with counts for reporting
  Future<Map<String, dynamic>> backupAllExistingDocuments() async {
    int attempted = 0;
    int backedUp = 0;
    int skippedMissing = 0;
    int errors = 0;
    String? lastError;
    for (final entry in _documentsMap.entries) {
      final memberId = entry.key;
      for (final doc in entry.value) {
        // Only attempt for documents that don't already have a cloud backup
        if (doc.backupPath == null || doc.backupPath!.isEmpty) {
          // Skip if the local encrypted file is missing (likely after reinstall)
          final exists = await documentRepository.localFileExists(doc.storagePath);
          if (!exists) {
            skippedMissing++;
            continue;
          }
          attempted++;
          try {
            final backupPath = await documentRepository.backupExistingDocument(
              userId: userId,
              memberId: memberId,
              document: doc,
            );
            if (backupPath != null && backupPath.isNotEmpty) {
              backedUp++;
              // Update in-memory map with new backupPath so UI reflects immediately
              final list = _documentsMap[memberId] ?? [];
              final idx = list.indexWhere((d) => d.id == doc.id);
              if (idx != -1) {
                list[idx] = doc.copyWith(backupPath: backupPath);
                _documentsMap[memberId] = List.from(list);
              }
            }
          } catch (e) {
            errors++;
            lastError = e.toString();
          }
        }
      }
    }
    notifyListeners();
    return {
      'attempted': attempted,
      'backedUp': backedUp,
      'skippedMissing': skippedMissing,
      'errors': errors,
      'lastError': lastError,
    };
  }

  /// For documents that are missing locally and have no backup yet, prompt the user
  /// to relink from gallery and create a backup in the same step. Returns a summary map.
  /// Keys: attemptedRelink, relinkedBackedUp, canceled, errors
  Future<Map<String, int>> relinkMissingDocumentsWithPicker() async {
    int attemptedRelink = 0;
    int relinkedBackedUp = 0;
    int canceled = 0;
    int errors = 0;

  final picker = ImagePicker();

    for (final entry in _documentsMap.entries) {
      final memberId = entry.key;
      for (final doc in entry.value) {
        final hasBackup = (doc.backupPath != null && doc.backupPath!.isNotEmpty);
        if (hasBackup) continue; // nothing to do

        final exists = await documentRepository.localFileExists(doc.storagePath);
        if (exists) continue; // will be handled by normal backup path

        // Ask user to pick a replacement file for this document
        attemptedRelink++;
        String? newPath;
        try {
          final result = await FilePicker.platform.pickFiles(type: FileType.any);
          newPath = result?.files.single.path;
        } catch (_) {}
        if (newPath == null) {
          final picked = await picker.pickImage(source: ImageSource.gallery);
          newPath = picked?.path;
        }
        if (newPath == null) { canceled++; continue; }

        try {
          final updated = await documentRepository.relinkDocumentFile(
            userId: userId,
            memberId: memberId,
            document: doc,
            newFilePath: newPath,
            cloudBackupEnabled: true, // ensure backup is created on relink
          );

          // Update in-memory map
          final list = _documentsMap[memberId] ?? [];
          final idx = list.indexWhere((d) => d.id == doc.id);
          if (idx != -1) {
            list[idx] = updated;
            _documentsMap[memberId] = List.from(list);
          }

          if (updated.backupPath != null && updated.backupPath!.isNotEmpty) {
            relinkedBackedUp++;
          }
        } catch (_) {
          errors++;
        }
      }
    }

    notifyListeners();
    return {
      'attemptedRelink': attemptedRelink,
      'relinkedBackedUp': relinkedBackedUp,
      'canceled': canceled,
      'errors': errors,
    };
  }
}
