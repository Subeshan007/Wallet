import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Service handling Firebase Authentication with Google Sign-In
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: [
      'email',
      'profile',
      'https://www.googleapis.com/auth/drive.appdata', // for Google Drive AppData backups
    ],
  );

  /// Get current user stream
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Get current user
  User? get currentUser => _auth.currentUser;

  /// Sign in with Google
  Future<UserCredential?> signInWithGoogle() async {
    try {
      print('AuthService: Starting Google Sign-In...');
      
      // Trigger the authentication flow
      GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      // If the user backed out or the picker returned null, try a silent sign-in once
      googleUser ??= await _googleSignIn.signInSilently();
      
      print('AuthService: Google user result: $googleUser');
      
      if (googleUser == null) {
        // User canceled the sign-in
        print('AuthService: User canceled sign-in');
        return null;
      }

      print('AuthService: Getting authentication details...');
      // Obtain the auth details from the request
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      print('AuthService: Creating credential...');
      print('AuthService: Access Token: ${googleAuth.accessToken != null ? "Present" : "Null"}');
      print('AuthService: ID Token: ${googleAuth.idToken != null ? "Present" : "Null"}');
      
      // Create a new credential
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      print('AuthService: Signing in to Firebase...');
      // Sign in to Firebase with the Google credentials
      final result = await _auth.signInWithCredential(credential);
      print('AuthService: Firebase sign-in successful! User: ${result.user?.email}');
      return result;
    } catch (e, stackTrace) {
      print('AuthService: Error during sign-in: $e');
      print('AuthService: Stack trace: $stackTrace');
      throw Exception('Failed to sign in with Google: $e');
    }
  }

  /// Sign out
  Future<void> signOut() async {
    try {
      // Sign out of Firebase and fully disconnect Google so the account picker appears next time
      await _auth.signOut();
      try {
        await _googleSignIn.disconnect(); // revoke and clear cached account
      } catch (_) {
        // disconnect can fail if there is no account; fall back to signOut
        await _googleSignIn.signOut();
      }
    } catch (e) {
      throw Exception('Failed to sign out: $e');
    }
  }

  /// Delete user account
  Future<void> deleteAccount() async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        // Ensure the user object is fresh
        await user.reload();
        // Delete Firebase Auth account
        await user.delete();
        // Explicitly sign out from Firebase to clear any cached state
        await _auth.signOut();
        // Also clear Google session completely so no automatic re-login occurs
        try {
          await _googleSignIn.disconnect();
        } catch (_) {
          await _googleSignIn.signOut();
        }
        // Wait until auth state is fully cleared
        await _auth.authStateChanges().firstWhere((u) => u == null);
      }
    } catch (e) {
      throw Exception('Failed to delete account: $e');
    }
  }

  /// Re-authenticate user (required for sensitive operations)
  Future<void> reauthenticate() async {
    try {
      GoogleSignInAccount? googleUser = await _googleSignIn.signInSilently();
      googleUser ??= await _googleSignIn.signIn();
      
      if (googleUser == null) {
        throw Exception('Re-authentication canceled');
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      await _auth.currentUser?.reauthenticateWithCredential(credential);
    } catch (e) {
      throw Exception('Failed to re-authenticate: $e');
    }
  }

  /// Returns an OAuth access token suitable for calling Google APIs (Drive)
  Future<String?> getAccessToken() async {
    try {
      // Do NOT auto sign-in here. Only return a token if the user is already signed in.
      if (_auth.currentUser == null) return null;
      final account = _googleSignIn.currentUser;
      if (account == null) return null;
      final auth = await account.authentication;
      return auth.accessToken;
    } catch (e) {
      return null;
    }
  }

  /// Ensure the Drive AppData scope is granted for the current Google account
  Future<bool> ensureDriveAppDataScope() async {
    try {
      // Only attempt to request scopes if user is already signed in
      if (_auth.currentUser == null) return false;
      final account = _googleSignIn.currentUser;
      if (account == null) return false;
      final granted = await _googleSignIn.requestScopes(
        const ['https://www.googleapis.com/auth/drive.appdata'],
      );
      return granted;
    } catch (_) {
      return false;
    }
  }
}
