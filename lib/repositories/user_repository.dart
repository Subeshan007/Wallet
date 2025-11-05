import '../models/user_model.dart';
import '../models/family_member_model.dart';
import '../services/firestore_service.dart';
import '../services/auth_service.dart';

/// Repository for user and family member data access
class UserRepository {
  final FirestoreService firestoreService;
  final AuthService authService;

  UserRepository({
    required this.firestoreService,
    required this.authService,
  });

  // ==================== USER OPERATIONS ====================

  /// Create or update user
  Future<void> saveUser(UserModel user) async {
    try {
      await firestoreService.setUser(user);
    } catch (e) {
      throw Exception('Failed to save user: $e');
    }
  }

  /// Get user by ID
  Future<UserModel?> getUser(String uid) async {
    try {
      return await firestoreService.getUser(uid);
    } catch (e) {
      throw Exception('Failed to get user: $e');
    }
  }

  /// Get current logged-in user
  Future<UserModel?> getCurrentUser() async {
    try {
      final firebaseUser = authService.currentUser;
      if (firebaseUser == null) return null;
      
      return await getUser(firebaseUser.uid);
    } catch (e) {
      throw Exception('Failed to get current user: $e');
    }
  }

  /// Create user from Firebase Auth user
  Future<void> createUserFromAuth() async {
    try {
      final firebaseUser = authService.currentUser;
      if (firebaseUser == null) {
        throw Exception('No authenticated user found');
      }

      final user = UserModel(
        uid: firebaseUser.uid,
        displayName: firebaseUser.displayName ?? 'User',
        email: firebaseUser.email ?? '',
        photoURL: firebaseUser.photoURL,
        createdAt: DateTime.now(),
      );

      await saveUser(user);
    } catch (e) {
      throw Exception('Failed to create user from auth: $e');
    }
  }

  /// Delete user
  Future<void> deleteUser(String uid) async {
    try {
      await firestoreService.deleteUserCascade(uid);
    } catch (e) {
      throw Exception('Failed to delete user: $e');
    }
  }

  // ==================== FAMILY MEMBER OPERATIONS ====================

  /// Add family member
  Future<String> addFamilyMember({
    required String userId,
    required String name,
    required String relationship,
    String? photoPath,
  }) async {
    try {
      final member = FamilyMemberModel(
        id: '', // Will be set by Firestore
        name: name,
        relationship: relationship,
        createdAt: DateTime.now(),
        photoPath: photoPath,
      );

      return await firestoreService.addFamilyMember(userId, member);
    } catch (e) {
      throw Exception('Failed to add family member: $e');
    }
  }

  /// Get all family members
  Stream<List<FamilyMemberModel>> getFamilyMembers(String userId) {
    try {
      return firestoreService.getFamilyMembers(userId);
    } catch (e) {
      throw Exception('Failed to get family members: $e');
    }
  }

  /// Get single family member
  Future<FamilyMemberModel?> getFamilyMember(String userId, String memberId) async {
    try {
      return await firestoreService.getFamilyMember(userId, memberId);
    } catch (e) {
      throw Exception('Failed to get family member: $e');
    }
  }

  /// Update family member
  Future<void> updateFamilyMember({
    required String userId,
    required FamilyMemberModel member,
  }) async {
    try {
      await firestoreService.updateFamilyMember(userId, member);
    } catch (e) {
      throw Exception('Failed to update family member: $e');
    }
  }

  /// Delete family member
  Future<void> deleteFamilyMember(String userId, String memberId) async {
    try {
      await firestoreService.deleteFamilyMember(userId, memberId);
    } catch (e) {
      throw Exception('Failed to delete family member: $e');
    }
  }

  /// Get family member count
  Future<int> getFamilyMemberCount(String userId) async {
    try {
      final stream = getFamilyMembers(userId);
      final members = await stream.first;
      return members.length;
    } catch (e) {
      return 0;
    }
  }
}
