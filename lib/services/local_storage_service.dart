import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;

/// Service for managing file storage locally on device
/// 
/// Stores encrypted documents in the app's local storage directory
class LocalStorageService {
  static const String _storageFolder = 'encrypted_documents';
  static const String _avatarsFolder = 'avatars';
  
  /// Get the documents directory for the app
  Future<Directory> _getStorageDirectory() async {
    final appDir = await getApplicationDocumentsDirectory();
    final storageDir = Directory(path.join(appDir.path, _storageFolder));
    
    // Create directory if it doesn't exist
    if (!await storageDir.exists()) {
      await storageDir.create(recursive: true);
    }
    
    return storageDir;
  }

  /// Get the avatars directory for the app (for member photos)
  Future<Directory> _getAvatarsDirectory() async {
    final appDir = await getApplicationDocumentsDirectory();
    final dir = Directory(path.join(appDir.path, _avatarsFolder));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Save an avatar image to local storage and return its path
  Future<String> saveAvatar({required String fileName, required Uint8List data}) async {
    try {
      final dir = await _getAvatarsDirectory();
      final filePath = path.join(dir.path, fileName);
      final file = File(filePath);
      await file.writeAsBytes(data);
      return filePath;
    } catch (e) {
      throw Exception('Failed to save avatar: $e');
    }
  }

  /// Upload (save) a document to local storage
  /// 
  /// [fileName] - Relative path for the file (e.g., "userId/memberId/doc.enc")
  /// [data] - Encrypted file data as bytes
  /// 
  /// Returns the local file path
  Future<String> uploadDocument(String fileName, Uint8List data) async {
    try {
      final storageDir = await _getStorageDirectory();
      final filePath = path.join(storageDir.path, fileName);
      
      // Create subdirectories if needed
      final file = File(filePath);
      await file.parent.create(recursive: true);
      
      // Write encrypted data to file
      await file.writeAsBytes(data);
      
      return filePath;
    } catch (e) {
      throw Exception('Failed to save document locally: $e');
    }
  }

  /// Download (read) a document from local storage
  /// 
  /// [filePath] - Full path to the file
  /// 
  /// Returns the file data as bytes
  Future<Uint8List> downloadDocument(String filePath) async {
    try {
      final file = File(filePath);
      
      if (!await file.exists()) {
        throw Exception('File not found: $filePath');
      }
      
      return await file.readAsBytes();
    } catch (e) {
      throw Exception('Failed to read document: $e');
    }
  }

  /// Delete a document from local storage
  /// 
  /// [filePath] - Full path to the file to delete
  Future<void> deleteDocument(String filePath) async {
    try {
      final file = File(filePath);
      
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      throw Exception('Failed to delete document: $e');
    }
  }

  /// Get the total size of all stored documents in bytes
  Future<int> getTotalStorageSize() async {
    try {
      final storageDir = await _getStorageDirectory();
      int totalSize = 0;
      
      if (await storageDir.exists()) {
        await for (var entity in storageDir.list(recursive: true)) {
          if (entity is File) {
            totalSize += await entity.length();
          }
        }
      }
      
      return totalSize;
    } catch (e) {
      return 0;
    }
  }

  /// Get storage size in human-readable format
  Future<String> getStorageSizeFormatted() async {
    final bytes = await getTotalStorageSize();
    
    if (bytes < 1024) {
      return '$bytes B';
    } else if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(2)} KB';
    } else if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
    } else {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
    }
  }

  /// Clear all stored documents (use with caution!)
  Future<void> clearAllDocuments() async {
    try {
      final storageDir = await _getStorageDirectory();
      
      if (await storageDir.exists()) {
        await storageDir.delete(recursive: true);
        await storageDir.create();
      }
    } catch (e) {
      throw Exception('Failed to clear storage: $e');
    }
  }

  /// Check if a file exists
  Future<bool> fileExists(String filePath) async {
    final file = File(filePath);
    return await file.exists();
  }
}
