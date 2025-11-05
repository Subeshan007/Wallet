import 'dart:convert';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cloud_backup_service.dart';

/// Service handling AES encryption and decryption
class EncryptionService {
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  static const String _keyStorageKey = 'aes_encryption_key';
  static const String _keyIdStorageKey = 'encryption_key_id';
  static const String _cloudProtectedKeyPref = 'cloud_protected_key_enabled';
  static const String _cloudKeyFileName = 'wallet-key-v1.bin';

  final CloudBackupService? cloudBackupService;

  EncryptionService({this.cloudBackupService});

  Future<encrypt.Key> _regenerateAndStoreKey(String userId) async {
    // Generate new 256-bit AES key
    final key = encrypt.Key.fromSecureRandom(32);
    final keyId = userId;

    // Best-effort cleanup
    try { await _secureStorage.delete(key: '${_keyStorageKey}_$userId'); } catch (_) {}
    try { await _secureStorage.delete(key: '${_keyIdStorageKey}_$userId'); } catch (_) {}

    await _secureStorage.write(
      key: '${_keyStorageKey}_$userId',
      value: base64.encode(key.bytes),
    );
    await _secureStorage.write(
      key: '${_keyIdStorageKey}_$userId',
      value: keyId,
    );

    // Note: Existing locally encrypted documents may not be decryptable after a key reset.
    return key;
  }

  /// Initialize encryption key for a user
  Future<String> initializeKey(String userId) async {
    try {
      // Check if key already exists (handle possible PlatformException BAD_DECRYPT)
      String? existingKey;
      try {
        existingKey = await _secureStorage.read(key: '${_keyStorageKey}_$userId');
      } catch (e) {
        // If secure storage can't decrypt existing value, regenerate key material
        if (e is PlatformException) {
          // Reset and return
          await _restoreFromCloudOrGenerate(userId);
          return userId;
        }
        rethrow;
      }

      if (existingKey != null) {
        // Return existing key ID
        String? keyId = await _secureStorage.read(key: '${_keyIdStorageKey}_$userId');
        // Ensure cloud copy exists if feature is enabled
        await _ensureCloudKeyIfEnabled(userId, existingKey);
        return keyId ?? userId;
      }

      // No key stored; try cloud, else generate and persist one
      await _restoreFromCloudOrGenerate(userId);
      return userId;
    } catch (e) {
      throw Exception('Failed to initialize encryption key: $e');
    }
  }

  Future<void> _ensureCloudKeyIfEnabled(String userId, String base64Key) async {
    try {
      final enabled = await _cloudProtectedKeyEnabled();
      if (!enabled || cloudBackupService == null) return;
      // Upload or update the key in AppData (stored as raw key bytes)
      await cloudBackupService!.uploadOrUpdateAppDataFile(
        name: _cloudKeyFileName,
        data: Uint8List.fromList(base64.decode(base64Key)),
      );
    } catch (_) {
      // best-effort; don't block
    }
  }

  Future<encrypt.Key> _restoreFromCloudOrGenerate(String userId) async {
    final enabled = await _cloudProtectedKeyEnabled();
    if (enabled && cloudBackupService != null) {
      try {
        final data = await cloudBackupService!.downloadAppDataFileByName(_cloudKeyFileName);
        if (data != null && data.isNotEmpty) {
          final key = encrypt.Key(data);
          // Persist locally
          await _secureStorage.write(key: '${_keyStorageKey}_$userId', value: base64.encode(key.bytes));
          await _secureStorage.write(key: '${_keyIdStorageKey}_$userId', value: userId);
          return key;
        }
      } catch (_) {
        // proceed to generate
      }
    }
    final key = await _regenerateAndStoreKey(userId);
    // Best-effort upload to cloud
    await _ensureCloudKeyIfEnabled(userId, base64.encode(key.bytes));
    return key;
  }

  /// Get encryption key for a user
  Future<encrypt.Key> _getKey(String userId) async {
    try {
      String? keyString;
      try {
        keyString = await _secureStorage.read(key: '${_keyStorageKey}_$userId');
      } catch (e) {
        // Handle keystore rotation/corruption by regenerating key
        if (e is PlatformException) {
          final newKey = await _restoreFromCloudOrGenerate(userId);
          return newKey;
        }
        rethrow;
      }

      if (keyString == null) {
        // No key present; try cloud before generating
        final newKey = await _restoreFromCloudOrGenerate(userId);
        return newKey;
      }

      try {
        return encrypt.Key(base64.decode(keyString));
      } catch (_) {
        // Corrupted value in storage; reset
        final newKey = await _restoreFromCloudOrGenerate(userId);
        return newKey;
      }
    } catch (e) {
      throw Exception('Failed to get encryption key: $e');
    }
  }

  Future<bool> _cloudProtectedKeyEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Default ON
      return prefs.getBool(_cloudProtectedKeyPref) ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Encrypt data
  Future<Map<String, dynamic>> encryptData({
    required Uint8List data,
    required String userId,
  }) async {
    try {
      final key = await _getKey(userId);
      
      // Generate random IV (Initialization Vector)
      final iv = encrypt.IV.fromSecureRandom(16); // 16 bytes for AES
      
      // Create encrypter with AES CBC mode
      final encrypter = encrypt.Encrypter(
        encrypt.AES(key, mode: encrypt.AESMode.cbc),
      );
      
      // Encrypt data
      final encrypted = encrypter.encryptBytes(data, iv: iv);
      
      return {
        'encryptedData': encrypted.bytes,
        'iv': base64.encode(iv.bytes),
        'keyId': userId,
      };
    } catch (e) {
      throw Exception('Failed to encrypt data: $e');
    }
  }

  /// Decrypt data
  Future<Uint8List> decryptData({
    required Uint8List encryptedData,
    required String ivString,
    required String userId,
  }) async {
    try {
      final key = await _getKey(userId);
      final iv = encrypt.IV(base64.decode(ivString));
      
      // Create encrypter with AES CBC mode
      final encrypter = encrypt.Encrypter(
        encrypt.AES(key, mode: encrypt.AESMode.cbc),
      );
      
      // Decrypt data
      final encrypted = encrypt.Encrypted(encryptedData);
      final decrypted = encrypter.decryptBytes(encrypted, iv: iv);
      
      return Uint8List.fromList(decrypted);
    } catch (e) {
      throw Exception('Failed to decrypt data: $e');
    }
  }

  /// Generate one-time encryption key for sharing
  Future<Map<String, dynamic>> generateOneTimeKey(Uint8List data) async {
    try {
      // Generate one-time key
      final key = encrypt.Key.fromSecureRandom(32);
      final iv = encrypt.IV.fromSecureRandom(16);
      
      // Create encrypter
      final encrypter = encrypt.Encrypter(
        encrypt.AES(key, mode: encrypt.AESMode.cbc),
      );
      
      // Encrypt data
      final encrypted = encrypter.encryptBytes(data, iv: iv);
      
      return {
        'encryptedData': encrypted.bytes,
        'key': base64.encode(key.bytes),
        'iv': base64.encode(iv.bytes),
      };
    } catch (e) {
      throw Exception('Failed to generate one-time key: $e');
    }
  }

  /// Decrypt with one-time key
  Future<Uint8List> decryptWithOneTimeKey({
    required Uint8List encryptedData,
    required String keyString,
    required String ivString,
  }) async {
    try {
      final key = encrypt.Key(base64.decode(keyString));
      final iv = encrypt.IV(base64.decode(ivString));
      
      final encrypter = encrypt.Encrypter(
        encrypt.AES(key, mode: encrypt.AESMode.cbc),
      );
      
      final encrypted = encrypt.Encrypted(encryptedData);
      final decrypted = encrypter.decryptBytes(encrypted, iv: iv);
      
      return Uint8List.fromList(decrypted);
    } catch (e) {
      throw Exception('Failed to decrypt with one-time key: $e');
    }
  }

  /// Delete encryption key (when deleting account)
  Future<void> deleteKey(String userId) async {
    try {
      await _secureStorage.delete(key: '${_keyStorageKey}_$userId');
      await _secureStorage.delete(key: '${_keyIdStorageKey}_$userId');
    } catch (e) {
      throw Exception('Failed to delete encryption key: $e');
    }
  }
}
