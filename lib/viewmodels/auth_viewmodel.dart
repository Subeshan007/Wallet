import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/encryption_service.dart';
import '../repositories/user_repository.dart';

/// ViewModel for authentication state and operations
class AuthViewModel extends ChangeNotifier {
  final AuthService authService;
  final UserRepository userRepository;
  final EncryptionService encryptionService;

  UserModel? _currentUser;
  bool _isLoading = false;
  String? _error;
  bool _termsAccepted = false;
  bool _forceSignIn = false; // When true, router must stay on /signin even if auth appears briefly

  AuthViewModel({
    required this.authService,
    required this.userRepository,
    required this.encryptionService,
  }) {
    // Listen to auth state changes
    authService.authStateChanges.listen(_onAuthStateChanged);
    _loadTermsAcceptance();
  }

  // Getters
  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isAuthenticated => _currentUser != null;
  bool get termsAccepted => _termsAccepted;
  bool get forceSignIn => _forceSignIn;

  /// Handle auth state changes
  Future<void> _onAuthStateChanged(User? firebaseUser) async {
    if (firebaseUser == null) {
      _currentUser = null;
      // Once signed out, keep forceSignIn as-is (used to hold user on /signin)
      notifyListeners();
      return;
    }

    // Immediately reflect authenticated state from Firebase user so routing can proceed
    _currentUser = UserModel(
      uid: firebaseUser.uid,
      displayName: firebaseUser.displayName ?? 'User',
      email: firebaseUser.email ?? '',
      photoURL: firebaseUser.photoURL,
      createdAt: DateTime.now(),
    );
    notifyListeners();
    // Authenticated: clear any forced sign-in flag
    if (_forceSignIn) {
      _forceSignIn = false;
      notifyListeners();
    }

    // In the background, ensure user document exists in Firestore and initialize encryption
    try {
      final existing = await userRepository.getUser(firebaseUser.uid);
      if (existing == null) {
        await userRepository.createUserFromAuth();
      }

      await encryptionService.initializeKey(firebaseUser.uid);
    } catch (e) {
      // Don't block login on Firestore/network errors; just surface the error for UI/debugging
      _error = e.toString();
      notifyListeners();
    }
  }

  /// Sign in with Google
  Future<bool> signInWithGoogle() async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final result = await authService.signInWithGoogle();
      
      if (result == null) {
        _error = 'Sign-in was canceled';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      // Proactively update auth state immediately to avoid router race conditions
      if (result.user != null) {
        _currentUser = UserModel(
          uid: result.user!.uid,
          displayName: result.user!.displayName ?? 'User',
          email: result.user!.email ?? '',
          photoURL: result.user!.photoURL,
          createdAt: DateTime.now(),
        );
        notifyListeners();
        // Initialize encryption key in the background
        await encryptionService.initializeKey(result.user!.uid);
      }

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      // Deletion failed; release forced sign-in so user can continue using the app
      _forceSignIn = false;
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Sign out
  Future<void> signOut() async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await authService.signOut();
      _currentUser = null;

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Delete account
  Future<bool> deleteAccount() async {
    try {
      _isLoading = true;
      _error = null;
      // Preflight: force router to remain on /signin during the entire deletion flow
      _forceSignIn = true;
      notifyListeners();

      if (_currentUser == null) {
        _error = 'No user logged in';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      // Re-authenticate before deleting
      await authService.reauthenticate();

      // Delete user data from Firestore
      await userRepository.deleteUser(_currentUser!.uid);

      // Delete encryption key
      await encryptionService.deleteKey(_currentUser!.uid);

      // Delete Firebase Auth account
      await authService.deleteAccount();

      _currentUser = null;
      // Keep forceSignIn=true until the next successful sign-in clears it in _onAuthStateChanged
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

  /// Clear error
  void clearError() {
    _error = null;
    notifyListeners();
  }

  Future<void> _loadTermsAcceptance() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _termsAccepted = prefs.getBool('terms_v1_accepted') ?? false;
    } catch (_) {
      _termsAccepted = false;
    } finally {
      notifyListeners();
    }
  }

  Future<void> acceptTerms() async {
    _termsAccepted = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('terms_v1_accepted', true);
    } catch (_) {}
  }

  /// Refresh current user data
  Future<void> refreshUser() async {
    if (_currentUser == null) return;

    try {
      final user = await userRepository.getUser(_currentUser!.uid);
      if (user != null) {
        _currentUser = user;
        notifyListeners();
      }
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }
}
