import 'package:flutter/foundation.dart';
import '../models/family_member_model.dart';
import 'dart:async';
import '../repositories/user_repository.dart';

/// ViewModel for dashboard and family member management
class DashboardViewModel extends ChangeNotifier {
  final UserRepository userRepository;
  final String userId;

  List<FamilyMemberModel> _familyMembers = [];
  bool _isLoading = false;
  String? _error;
  StreamSubscription<List<FamilyMemberModel>>? _membersSub;
  bool _disposed = false;

  DashboardViewModel({
    required this.userRepository,
    required this.userId,
  }) {
    if (userId.isNotEmpty) {
      _loadFamilyMembers();
    }
  }

  // Getters
  List<FamilyMemberModel> get familyMembers => _familyMembers;
  bool get isLoading => _isLoading;
  String? get error => _error;
  int get familyMemberCount => _familyMembers.length;

  /// Load family members
  void _loadFamilyMembers() {
    if (userId.isEmpty) return;

    _membersSub?.cancel();
    _membersSub = userRepository.getFamilyMembers(userId).listen(
      (members) {
        if (_disposed) return;
        _familyMembers = members;
        _isLoading = false;
        notifyListeners();
      },
      onError: (error) {
        if (_disposed) return;
        _error = error.toString();
        _isLoading = false;
        notifyListeners();
      },
      cancelOnError: false,
    );
  }

  /// Add family member
  Future<bool> addFamilyMember({
    required String name,
    required String relationship,
    String? photoPath,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      if (name.trim().isEmpty) {
        _error = 'Name cannot be empty';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      if (relationship.trim().isEmpty) {
        _error = 'Relationship cannot be empty';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      await userRepository.addFamilyMember(
        userId: userId,
        name: name.trim(),
        relationship: relationship.trim(),
        photoPath: photoPath,
      );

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

  /// Update family member
  Future<bool> updateFamilyMember({
    required FamilyMemberModel member,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      if (member.name.trim().isEmpty) {
        _error = 'Name cannot be empty';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      if (member.relationship.trim().isEmpty) {
        _error = 'Relationship cannot be empty';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      await userRepository.updateFamilyMember(
        userId: userId,
        member: member,
      );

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

  /// Delete family member
  Future<bool> deleteFamilyMember(String memberId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await userRepository.deleteFamilyMember(userId, memberId);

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

  /// Get family member by ID
  FamilyMemberModel? getFamilyMemberById(String memberId) {
    try {
      return _familyMembers.firstWhere((m) => m.id == memberId);
    } catch (e) {
      return null;
    }
  }

  /// Clear error
  void clearError() {
    _error = null;
    notifyListeners();
  }

  /// Refresh data
  Future<void> refresh() async {
    _loadFamilyMembers();
  }

  @override
  void dispose() {
    _disposed = true;
    _membersSub?.cancel();
    _membersSub = null;
    super.dispose();
  }
}
