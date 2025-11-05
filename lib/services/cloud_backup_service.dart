import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'auth_service.dart';

/// Service to manage optional encrypted cloud backups using Google Drive AppData
/// - Backups are stored in the user's hidden AppData folder in Google Drive
/// - backupPath is the Drive fileId string
class CloudBackupService {
  final AuthService authService;
  CloudBackupService({required this.authService});

  Future<Map<String, String>> _authHeader() async {
    String? token = await authService.getAccessToken();
    if (token == null || token.isEmpty) {
      // Try to request scope and retry fetching token
      final granted = await authService.ensureDriveAppDataScope();
      if (granted) {
        token = await authService.getAccessToken();
      }
    }
    if (token == null || token.isEmpty) {
      throw Exception('Missing Google access token for Drive');
    }
    return {'Authorization': 'Bearer $token'};
  }

  /// Upload encrypted bytes as backup; returns the Drive fileId
  Future<String> uploadBackup({
    required String userId,
    required String memberId,
    required String documentId,
    required Uint8List data,
  }) async {
    final headers = await _authHeader();

    final metadata = {
      'name': '$userId-$memberId-$documentId.enc',
      'parents': ['appDataFolder'],
      'mimeType': 'application/octet-stream',
    };

    final boundary = 'drive-boundary-${DateTime.now().millisecondsSinceEpoch}';
    final bytesBuilder = BytesBuilder();
    void add(String s) => bytesBuilder.add(utf8.encode(s));

    add('--$boundary\r\n');
    add('Content-Type: application/json; charset=UTF-8\r\n\r\n');
    add('${jsonEncode(metadata)}\r\n');

    add('--$boundary\r\n');
    add('Content-Type: application/octet-stream\r\n\r\n');
    bytesBuilder.add(data);
    add('\r\n--$boundary--\r\n');

    final uri = Uri.parse('https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart');
    Future<http.Response> doUpload() {
      return http.post(
      uri,
      headers: {
        ...headers,
        'Content-Type': 'multipart/related; boundary=$boundary',
      },
      body: bytesBuilder.toBytes(),
    );
    }
    var res = await doUpload();
    if (res.statusCode == 401 || res.statusCode == 403) {
      // Attempt to request scope and retry once
      final granted = await authService.ensureDriveAppDataScope();
      if (granted) {
        final retryHeaders = await _authHeader();
        res = await http.post(
          uri,
          headers: {
            ...retryHeaders,
            'Content-Type': 'multipart/related; boundary=$boundary',
          },
          body: bytesBuilder.toBytes(),
        );
      }
    }
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      return json['id'] as String;
    }
    throw Exception('Drive upload failed: ${res.statusCode} ${res.body}');
  }

  /// Download encrypted backup bytes by Drive fileId
  Future<Uint8List> downloadBackup(String fileId) async {
    final headers = await _authHeader();
    final uri = Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId?alt=media');
    final res = await http.get(uri, headers: headers);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return Uint8List.fromList(res.bodyBytes);
    }
    throw Exception('Drive download failed: ${res.statusCode} ${res.body}');
  }

  /// Delete backup object by Drive fileId
  Future<void> deleteBackup(String fileId) async {
    final headers = await _authHeader();
    final uri = Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId');
    final res = await http.delete(uri, headers: headers);
    if (res.statusCode == 404) return; // already gone
    if (res.statusCode >= 200 && res.statusCode < 300) return;
    throw Exception('Drive delete failed: ${res.statusCode} ${res.body}');
  }

  // ==================== APP DATA GENERIC FILE HELPERS ====================

  Future<String?> _findAppDataFileIdByName(String name) async {
    final headers = await _authHeader();
    final q = "name='" + name.replaceAll("'", "\\'") + "' and 'appDataFolder' in parents";
    final uri = Uri.parse('https://www.googleapis.com/drive/v3/files?q=${Uri.encodeQueryComponent(q)}&spaces=appDataFolder&fields=files(id,name)');
    final res = await http.get(uri, headers: headers);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      final files = (json['files'] as List<dynamic>? ?? []);
      if (files.isNotEmpty) {
        return (files.first as Map<String, dynamic>)['id'] as String?;
      }
      return null;
    }
    throw Exception('Drive list failed: ${res.statusCode} ${res.body}');
  }

  Future<String> uploadOrUpdateAppDataFile({
    required String name,
    required Uint8List data,
    String mimeType = 'application/octet-stream',
  }) async {
    final headers = await _authHeader();
    final existingId = await _findAppDataFileIdByName(name);
    if (existingId != null) {
      // Update existing file content
      final uri = Uri.parse('https://www.googleapis.com/upload/drive/v3/files/$existingId?uploadType=media');
      var res = await http.patch(uri, headers: {
        ...headers,
        'Content-Type': mimeType,
      }, body: data);
      if (res.statusCode == 401 || res.statusCode == 403) {
        final granted = await authService.ensureDriveAppDataScope();
        if (granted) {
          final retryHeaders = await _authHeader();
          res = await http.patch(uri, headers: {
            ...retryHeaders,
            'Content-Type': mimeType,
          }, body: data);
        }
      }
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return existingId;
      }
      throw Exception('Drive update failed: ${res.statusCode} ${res.body}');
    }

    // Create new file
    final metadata = {
      'name': name,
      'parents': ['appDataFolder'],
      'mimeType': mimeType,
    };
    final boundary = 'drive-boundary-${DateTime.now().millisecondsSinceEpoch}';
    final bytesBuilder = BytesBuilder();
    void add(String s) => bytesBuilder.add(utf8.encode(s));
    add('--$boundary\r\n');
    add('Content-Type: application/json; charset=UTF-8\r\n\r\n');
    add('${jsonEncode(metadata)}\r\n');
    add('--$boundary\r\n');
    add('Content-Type: $mimeType\r\n\r\n');
    bytesBuilder.add(data);
    add('\r\n--$boundary--\r\n');
    final uri = Uri.parse('https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart');
    var res = await http.post(uri, headers: {
      ...headers,
      'Content-Type': 'multipart/related; boundary=$boundary',
    }, body: bytesBuilder.toBytes());
    if (res.statusCode == 401 || res.statusCode == 403) {
      final granted = await authService.ensureDriveAppDataScope();
      if (granted) {
        final retryHeaders = await _authHeader();
        res = await http.post(uri, headers: {
          ...retryHeaders,
          'Content-Type': 'multipart/related; boundary=$boundary',
        }, body: bytesBuilder.toBytes());
      }
    }
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      return json['id'] as String;
    }
    throw Exception('Drive create failed: ${res.statusCode} ${res.body}');
  }

  Future<Uint8List?> downloadAppDataFileByName(String name) async {
    final headers = await _authHeader();
    final id = await _findAppDataFileIdByName(name);
    if (id == null) return null;
    final uri = Uri.parse('https://www.googleapis.com/drive/v3/files/$id?alt=media');
    final res = await http.get(uri, headers: headers);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return Uint8List.fromList(res.bodyBytes);
    }
    throw Exception('Drive download failed: ${res.statusCode} ${res.body}');
  }
}
