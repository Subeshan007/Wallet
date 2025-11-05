/// Family member model
class FamilyMemberModel {
  final String id;
  final String name;
  final String relationship;
  final DateTime createdAt;
  final String? photoPath; // Local path to avatar image (optional)

  FamilyMemberModel({
    required this.id,
    required this.name,
    required this.relationship,
    required this.createdAt,
    this.photoPath,
  });

  /// Convert from Firestore document
  factory FamilyMemberModel.fromMap(Map<String, dynamic> map, String id) {
    return FamilyMemberModel(
      id: id,
      name: map['name'] ?? '',
      relationship: map['relationship'] ?? '',
      createdAt: map['createdAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['createdAt'])
          : DateTime.now(),
      photoPath: map['photoPath'] as String?,
    );
  }

  /// Convert to Firestore document
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'relationship': relationship,
      'createdAt': createdAt.millisecondsSinceEpoch,
      if (photoPath != null) 'photoPath': photoPath,
    };
  }

  FamilyMemberModel copyWith({
    String? id,
    String? name,
    String? relationship,
    DateTime? createdAt,
    String? photoPath,
  }) {
    return FamilyMemberModel(
      id: id ?? this.id,
      name: name ?? this.name,
      relationship: relationship ?? this.relationship,
      createdAt: createdAt ?? this.createdAt,
      photoPath: photoPath ?? this.photoPath,
    );
  }
}
