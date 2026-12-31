import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/providers.dart';
import '../../core/theme/tokens.dart';
import '../../shared/widgets/detail_row.dart';
import '../../shared/widgets/page_body.dart';
import '../../shared/widgets/panel.dart';
import '../../shared/widgets/support_contact.dart';
import '../auth/auth_controller.dart';

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  bool _busy = false;

  Future<void> _signOut() async {
    setState(() => _busy = true);
    try {
      await ref.read(authProvider.notifier).signOut();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('You are still signed in. ${error.message}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    if (auth is! SignedIn) return const SizedBox.shrink();
    final site = ref.watch(currentSiteProvider);
    final info = ref.watch(appInfoProvider).value;
    return PageBody(
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Account',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      DetailRow('User ID', auth.profile.userId),
                      DetailRow('Assigned site', site?.name ?? 'None'),
                      if (site?.location case final location?) DetailRow('Location', location),
                      DetailRow('Role', switch (site?.role) {
                        'SAARK_ADMIN' => 'SAARK administrator',
                        'CLIENT_VIEWER' => 'Client viewer',
                        _ => 'None',
                      }),
                      if (site != null) DetailRow('Times shown in', site.timezone),
                      DetailRow('Application version', info?.version ?? 'Unavailable'),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Panel(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.visibility_outlined, color: Tokens.accent),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'You have read-only access. This application shows what the fire '
                          'controller reports. It cannot operate or reset equipment, which is '
                          'done at the local fire control panel. It supplements that panel and '
                          'is not a certified fire safety system.',
                          style: TextStyle(height: 1.5),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Help',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      SupportContact(info: info),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _signOut,
                  icon: const Icon(Icons.logout, size: 18),
                  label: Text(_busy ? 'Signing out' : 'Log out'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
