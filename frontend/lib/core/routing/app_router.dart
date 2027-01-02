import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_controller.dart';
import '../../features/auth/login_page.dart';
import '../../features/dashboard/app_shell.dart';
import '../../features/dashboard/dashboard_page.dart';
import '../../features/faults/faults_page.dart';
import '../../features/history/history_page.dart';
import '../../features/profile/profile_page.dart';
import '../theme/motion.dart';

const _home = '/dashboard';
const _login = '/login';

/// Navigation only. The backend authorizes every request by itself.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(authProvider, (_, _) => refresh.value += 1);

  GoRoute page(String path, Widget child) => GoRoute(
    path: path,
    pageBuilder:
        (context, state) => CustomTransitionPage(
          key: state.pageKey,
          transitionDuration: Motion.of(context, Motion.quick),
          reverseTransitionDuration: Motion.of(context, Motion.quick),
          transitionsBuilder:
              (_, animation, _, page) => FadeTransition(opacity: animation, child: page),
          child: child,
        ),
  );

  final router = GoRouter(
    initialLocation: _home,
    refreshListenable: refresh,
    redirect: (_, state) {
      final atLogin = state.matchedLocation == _login;
      final target = state.uri.queryParameters['from'];
      return switch (ref.read(authProvider)) {
        // The app shows a full-screen state for these, so keep the address.
        AuthRestoring() || AuthUnavailable() => null,
        SignedOut() when atLogin => null,
        SignedOut() =>
          Uri(
            path: _login,
            queryParameters:
                state.uri.path == _home || state.uri.path == '/' ? null : {'from': state.uri.path},
          ).toString(),
        // Only paths of our own, never an address smuggled into the link.
        SignedIn() when atLogin =>
          target != null && target.startsWith('/') && !target.startsWith('//') ? target : _home,
        SignedIn() => null,
      };
    },
    errorBuilder:
        (context, _) => Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('This page does not exist.'),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () => context.go(_home),
                  child: const Text('Go to the dashboard'),
                ),
              ],
            ),
          ),
        ),
    routes: [
      GoRoute(path: '/', redirect: (_, _) => _home),
      page(_login, const LoginPage()),
      ShellRoute(
        builder: (_, state, child) => AppShell(location: state.uri.path, child: child),
        routes: [
          page(_home, const DashboardPage()),
          page('/faults', const FaultsPage()),
          page('/history', const HistoryPage()),
          page('/profile', const ProfilePage()),
        ],
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
