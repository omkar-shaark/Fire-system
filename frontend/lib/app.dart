import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/motion.dart';
import 'core/theme/palette.dart';
import 'core/theme/preferences.dart';
import 'features/auth/auth_controller.dart';
import 'shared/widgets/state_views.dart';

class SaarkFireApp extends ConsumerWidget {
  const SaarkFireApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    return MaterialApp.router(
      title: 'SAARK Fire Management',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Palette.light),
      darkTheme: buildAppTheme(Palette.dark),
      themeMode: ref.watch(preferencesProvider).theme,
      themeAnimationDuration: Motion.quick,
      routerConfig: ref.watch(routerProvider),
      // While it is unknown whether there is a session, show neither the
      // sign-in page nor an empty dashboard.
      builder:
          (context, child) => switch (auth) {
            AuthRestoring() => const Scaffold(body: LoadingView(label: 'Checking your session')),
            AuthUnavailable(:final message) => Scaffold(
              body: MessageView.error(
                message: message,
                onRetry: ref.read(authProvider.notifier).restore,
              ),
            ),
            _ => child ?? const SizedBox.shrink(),
          },
    );
  }
}
