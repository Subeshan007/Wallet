import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';
import '../models/family_member_model.dart';
import '../models/document_model.dart';

/// Service handling Firestore database operations
class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ==================== USER OPERATIONS ====================

  /// Create or update user document
  Future<void> setUser(UserModel user) async {
    try {
      await _firestore.collection('users').doc(user.uid).set(user.toMap());
    } catch (e) {
      throw Exception('Failed to save user: $e');
    }
  }

  /// Get user by ID
  Future<UserModel?> getUser(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      if (doc.exists && doc.data() != null) {
        return UserModel.fromMap(doc.data()!, doc.id);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get user: $e');
    }
  }

  /// Delete user document
  Future<void> deleteUser(String uid) async {
    try {
      await _firestore.collection('users').doc(uid).delete();
    } catch (e) {
      throw Exception('Failed to delete user: $e');
    }
  }

  /// Delete a user and all nested data (family members and their documents)
  /// Firestore doesn't cascade deletes; this performs a best-effort deep delete.
  Future<void> deleteUserCascade(String uid) async {
    try {
      final userRef = _firestore.collection('users').doc(uid);

      // Fetch all family members
      final familySnapshot = await userRef.collection('family').get();
      for (final familyDoc in familySnapshot.docs) {
        final memberRef = userRef.collection('family').doc(familyDoc.id);
        // Delete all documents under this family member
        final docsSnapshot = await memberRef.collection('documents').get();
        for (final doc in docsSnapshot.docs) {
          await memberRef.collection('documents').doc(doc.id).delete();
        }
        // Delete the family member document
        await memberRef.delete();
      }

      // Finally delete the user document
      await userRef.delete();
    } catch (e) {
      throw Exception('Failed to delete user data: $e');
    }
  }

  // ==================== FAMILY MEMBER OPERATIONS ====================

  /// Add family member
  Future<String> addFamilyMember(String userId, FamilyMemberModel member) async {
    try {
      final docRef = await _firestore
          .collection('users')
          .doc(userId)
          .collection('family')
          .add(member.toMap());
      return docRef.id;
    } catch (e) {
      throw Exception('Failed to add family member: $e');
    }
  }

  /// Get all family members
  Stream<List<FamilyMemberModel>> getFamilyMembers(String userId) {
    try {
      return _firestore
          .collection('users')
          .doc(userId)
          .collection('family')
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map((snapshot) => snapshot.docs
              .map((doc) => FamilyMemberModel.fromMap(doc.data(), doc.id))
              .toList());
    } catch (e) {
      throw Exception('Failed to get family members: $e');
    }
  }

  /// Get single family member
  Future<FamilyMemberModel?> getFamilyMember(String userId, String memberId) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(userId)
          .collection('family')
          .doc(memberId)
          .get();
      if (doc.exists && doc.data() != null) {
        return FamilyMemberModel.fromMap(doc.data()!, doc.id);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get family member: $e');
    }
  }

  /// Update family member
  Future<void> updateFamilyMember(String userId, FamilyMemberModel member) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('family')
          .doc(member.id)
          .update(member.toMap());
    } catch (e) {
      throw Exception('Failed to update family member: $e');
    }
  }

  /// Delete family member
  Future<void> deleteFamilyMember(String userId, String memberId) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('family')
          .doc(memberId)
          .delete();
    } catch (e) {
      throw Exception('Failed to delete family member: $e');
    }
  }

  // ==================== DOCUMENT OPERATIONS ====================

  /// Add document
  Future<String> addDocument(String userId, String memberId, DocumentModel document) async {
    try {
      final docRef = await _firestore
          .collection('users')
          .doc(userId)
          .collection('family')
          .doc(memberId)
          .collection('documents')
          .add(document.toMap());
      return docRef.id;
    } catch (e) {
      throw Exception('Failed to add document: $e');
    }
  }

  /// Get all documents for a family member
  Stream<List<DocumentModel>> getDocuments(String userId, String memberId) {
    try {
      return _firestore
          .collection('users')
          .doc(userId)
          .collection('family')
          .doc(memberId)
          .collection('documents')
          .orderBy('uploadedAt', descending: true)
          .snapshots()
          .map((snapshot) => snapshot.docs
              .map((doc) => DocumentModel.fromMap(doc.data(), doc.id))
              .toList());
    } catch (e) {
      throw Exception('Failed to get documents: $e');
    }
  }

  /// Get single document
  Future<DocumentModel?> getDocument(String userId, String memberId, String documentId) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(userId)
          .collection('family')
          .doc(memberId)
          .collection('documents')
          .doc(documentId)
          .get();
      if (doc.exists && doc.data() != null) {
        return DocumentModel.fromMap(doc.data()!, doc.id);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get document: $e');
    }
  }

  /// Update document
  Future<void> updateDocument(String userId, String memberId, DocumentModel document) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('family')
          .doc(memberId)
          .collection('documents')
          .doc(document.id)
          .update(document.toMap());
    } catch (e) {
      throw Exception('Failed to update document: $e');
    }
  }

  /// Delete document
  Future<void> deleteDocument(String userId, String memberId, String documentId) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('family')
          .doc(memberId)
          .collection('documents')
          .doc(documentId)
          .delete();
    } catch (e) {
      throw Exception('Failed to delete document: $e');
    }
  }

  /// Search documents across all family members
  Future<List<Map<String, dynamic>>> searchDocuments(String userId, String query) async {
    try {
      final familySnapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('family')
          .get();

      List<Map<String, dynamic>> results = [];

      for (var familyDoc in familySnapshot.docs) {
        final documentsSnapshot = await _firestore
            .collection('users')
            .doc(userId)
            .collection('family')
            .doc(familyDoc.id)
            .collection('documents')
            .get();

        for (var docSnapshot in documentsSnapshot.docs) {
          final document = DocumentModel.fromMap(docSnapshot.data(), docSnapshot.id);
          final member = FamilyMemberModel.fromMap(familyDoc.data(), familyDoc.id);
          
          // Simple search on filename and type
          if (document.filename.toLowerCase().contains(query.toLowerCase()) ||
              document.displayType.toLowerCase().contains(query.toLowerCase()) ||
              member.name.toLowerCase().contains(query.toLowerCase())) {
            results.add({
              'document': document,
              'member': member,
            });
          }
        }
      }

      return results;
    } catch (e) {
      throw Exception('Failed to search documents: $e');
    }
  }

  /// Get all documents expiring within the specified days
  Future<List<Map<String, dynamic>>> getExpiringDocuments(String userId, int daysThreshold) async {
    try {
      final familySnapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('family')
          .get();

      List<Map<String, dynamic>> expiringDocs = [];
      final now = DateTime.now();
      final thresholdDate = now.add(Duration(days: daysThreshold));

      for (var familyDoc in familySnapshot.docs) {
        final documentsSnapshot = await _firestore
            .collection('users')
            .doc(userId)
            .collection('family')
            .doc(familyDoc.id)
            .collection('documents')
            .get();

        for (var docSnapshot in documentsSnapshot.docs) {
          final document = DocumentModel.fromMap(docSnapshot.data(), docSnapshot.id);
          final member = FamilyMemberModel.fromMap(familyDoc.data(), familyDoc.id);
          
          if (document.expiresAt != null &&
              document.expiresAt!.isAfter(now) &&
              document.expiresAt!.isBefore(thresholdDate)) {
            expiringDocs.add({
              'document': document,
              'member': member,
            });
          }
        }
      }

      return expiringDocs;
    } catch (e) {
      throw Exception('Failed to get expiring documents: $e');
    }
  }
}
