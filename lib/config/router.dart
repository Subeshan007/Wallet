import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../screens/splash_screen.dart';
import '../screens/signin_screen.dart';
import '../screens/terms_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/add_family_member_screen.dart';
import '../screens/family_member_details_screen.dart';
import '../screens/add_document_screen.dart';
import '../screens/document_preview_screen.dart';
import '../screens/settings_screen.dart';
import 'transitions.dart';

/// Create router configuration
GoRouter createRouter(AuthViewModel authViewModel) {
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: authViewModel, // This makes the router refresh when auth state changes
    redirect: (BuildContext context, GoRouterState state) {
      final isAuthenticated = authViewModel.isAuthenticated;
      final forceSignIn = authViewModel.forceSignIn;
      // Debug trace to diagnose unexpected redirects
      assert(() {
        // ignore: avoid_print
        print('[ROUTER] loc=${state.matchedLocation} isAuth=$isAuthenticated forceSignIn=$forceSignIn');
        return true;
      }());
      final isGoingToSplash = state.matchedLocation == '/splash';
      final isGoingToSignIn = state.matchedLocation == '/signin';
  final isGoingToTerms = state.matchedLocation == '/terms';

      // If we must stay on sign-in (post-account-deletion), always go to /signin
      if (forceSignIn && !isGoingToSignIn && !isGoingToTerms) {
        assert(() { print('[ROUTER] forcing /signin'); return true; }());
        return '/signin';
      }

      // If not authenticated and not going to splash or signin (or terms), redirect to signin
      if (!isAuthenticated && !isGoingToSplash && !isGoingToSignIn && !isGoingToTerms) {
        return '/signin';
      }

      // If authenticated and going to splash or signin, redirect to dashboard
      if (!forceSignIn && isAuthenticated && (isGoingToSplash || isGoingToSignIn)) {
        assert(() { print('[ROUTER] redirecting to /dashboard'); return true; }());
        return '/dashboard';
      }

      return null; // No redirect
    },
    routes: [
      GoRoute(
        path: '/splash',
        name: 'splash',
        pageBuilder: (context, state) => buildPageWithFade(
          state: state,
          child: const SplashScreen(),
        ),
      ),
      GoRoute(
        path: '/signin',
        name: 'signin',
        pageBuilder: (context, state) => buildPageWithDefaultTransition(
          state: state,
          child: const SignInScreen(),
        ),
      ),
      GoRoute(
        path: '/terms',
        name: 'terms',
        pageBuilder: (context, state) => buildPageWithDefaultTransition(
          state: state,
          child: const TermsScreen(),
        ),
      ),
      GoRoute(
        path: '/dashboard',
        name: 'dashboard',
        pageBuilder: (context, state) => buildPageWithDefaultTransition(
          state: state,
          child: const DashboardScreen(),
        ),
      ),
      GoRoute(
        path: '/add-family-member',
        name: 'add-family-member',
        pageBuilder: (context, state) => buildPageWithDefaultTransition(
          state: state,
          child: const AddFamilyMemberScreen(),
        ),
      ),
      GoRoute(
        path: '/family-member/:memberId',
        name: 'family-member-details',
        pageBuilder: (context, state) {
          final memberId = state.pathParameters['memberId']!;
          return buildPageWithDefaultTransition(
            state: state,
            child: FamilyMemberDetailsScreen(memberId: memberId),
          );
        },
      ),
      GoRoute(
        path: '/add-document/:memberId',
        name: 'add-document',
        pageBuilder: (context, state) {
          final memberId = state.pathParameters['memberId']!;
          return buildPageWithDefaultTransition(
            state: state,
            child: AddDocumentScreen(memberId: memberId),
          );
        },
      ),
      GoRoute(
        path: '/document-preview/:memberId/:documentId',
        name: 'document-preview',
        pageBuilder: (context, state) {
          final memberId = state.pathParameters['memberId']!;
          final documentId = state.pathParameters['documentId']!;
          return buildPageWithDefaultTransition(
            state: state,
            child: DocumentPreviewScreen(
              memberId: memberId,
              documentId: documentId,
            ),
          );
        },
      ),
      GoRoute(
        path: '/settings',
        name: 'settings',
        pageBuilder: (context, state) => buildPageWithDefaultTransition(
          state: state,
          child: const SettingsScreen(),
        ),
      ),
    ],
  );
}
