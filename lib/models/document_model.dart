/// Document type enumeration
enum DocumentType {
  aadhaarCard('Aadhaar Card'),
  birthCertificate('Birth Certificate'),
  other('Other');

  final String displayName;
  const DocumentType(this.displayName);

  static DocumentType fromString(String value) {
    switch (value) {
      case 'Aadhaar Card':
        return DocumentType.aadhaarCard;
      case 'Birth Certificate':
        return DocumentType.birthCertificate;
      default:
        return DocumentType.other;
    }
  }
}

/// Document model representing an encrypted document
class DocumentModel {
  final String id;
  final DocumentType type;
  final String customType; // Used when type is 'other'
  final String filename;
  final String storagePath;
  final String? backupPath; // Optional cloud backup path in Firebase Storage
  final DateTime uploadedAt;
  final DateTime? expiresAt;
  final bool encrypted;
  final String? iv; // Initialization vector for AES encryption
  final String? keyId; // Reference to encryption key

  DocumentModel({
    required this.id,
    required this.type,
    this.customType = '',
    required this.filename,
    required this.storagePath,
  this.backupPath,
    required this.uploadedAt,
    this.expiresAt,
    this.encrypted = true,
    this.iv,
    this.keyId,
  });

  /// Convert from Firestore document
  factory DocumentModel.fromMap(Map<String, dynamic> map, String id) {
    return DocumentModel(
      id: id,
      type: DocumentType.fromString(map['type'] ?? 'Other'),
      customType: map['customType'] ?? '',
      filename: map['filename'] ?? '',
      storagePath: map['storagePath'] ?? '',
    backupPath: map['backupPath'],
      uploadedAt: map['uploadedAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['uploadedAt'])
          : DateTime.now(),
      expiresAt: map['expiresAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['expiresAt'])
          : null,
      encrypted: map['encrypted'] ?? true,
      iv: map['iv'],
      keyId: map['keyId'],
    );
  }

  /// Convert to Firestore document
  Map<String, dynamic> toMap() {
    return {
      'type': type.displayName,
      'customType': customType,
      'filename': filename,
      'storagePath': storagePath,
  'backupPath': backupPath,
      'uploadedAt': uploadedAt.millisecondsSinceEpoch,
      'expiresAt': expiresAt?.millisecondsSinceEpoch,
      'encrypted': encrypted,
      'iv': iv,
      'keyId': keyId,
    };
  }

  /// Get display name for the document
  String get displayType {
    return type == DocumentType.other && customType.isNotEmpty
        ? customType
        : type.displayName;
  }

  /// Check if document is expiring soon (within 30 days)
  bool get isExpiringSoon {
    if (expiresAt == null) return false;
    final daysUntilExpiry = expiresAt!.difference(DateTime.now()).inDays;
    return daysUntilExpiry > 0 && daysUntilExpiry <= 30;
  }

  /// Check if document is expired
  bool get isExpired {
    if (expiresAt == null) return false;
    return expiresAt!.isBefore(DateTime.now());
  }

  DocumentModel copyWith({
    String? id,
    DocumentType? type,
    String? customType,
    String? filename,
    String? storagePath,
    String? backupPath,
    DateTime? uploadedAt,
    DateTime? expiresAt,
    bool? encrypted,
    String? iv,
    String? keyId,
  }) {
    return DocumentModel(
      id: id ?? this.id,
      type: type ?? this.type,
      customType: customType ?? this.customType,
      filename: filename ?? this.filename,
      storagePath: storagePath ?? this.storagePath,
      backupPath: backupPath ?? this.backupPath,
      uploadedAt: uploadedAt ?? this.uploadedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      encrypted: encrypted ?? this.encrypted,
      iv: iv ?? this.iv,
      keyId: keyId ?? this.keyId,
    );
  }
}
