import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Common page transition used across the app: a subtle fade + slide-in
CustomTransitionPage<T> buildPageWithDefaultTransition<T>({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curve = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      final offsetTween = Tween<Offset>(begin: const Offset(0.03, 0), end: Offset.zero)
          .chain(CurveTween(curve: Curves.easeOutCubic));
      return FadeTransition(
        opacity: curve,
        child: SlideTransition(position: animation.drive(offsetTween), child: child),
      );
    },
  );
}

/// A pure fade transition for cases like Splash
CustomTransitionPage<T> buildPageWithFade<T>({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curve = CurvedAnimation(parent: animation, curve: Curves.easeOut);
      return FadeTransition(opacity: curve, child: child);
    },
  );
}
