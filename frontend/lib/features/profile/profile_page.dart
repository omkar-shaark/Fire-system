import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/providers.dart';
import '../../core/theme/layout.dart';
import '../../core/theme/preferences.dart';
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('You are still signed in. ${error.message}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    if (auth is! SignedIn) return const SizedBox.shrink();
    final site = ref.watch(currentSiteProvider);
    final info = ref.watch(appInfoProvider).value;
    final layout = AppLayout.of(context);
    final account = Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PanelTitle('Account'),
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
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _signOut,
              icon: const Icon(Icons.logout, size: 18),
              label: Text(_busy ? 'Signing out' : 'Log out'),
            ),
          ),
        ],
      ),
    );
    final about = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PanelTitle('What you can do here'),
              SizedBox(height: 10),
              Text(
                'You have read-only access. This application shows what the fire '
                'controller reports. It cannot operate or reset equipment, which is '
                'done at the local fire control panel. It supplements that panel and '
                'is not a certified fire safety system.',
                style: TextStyle(height: 1.5),
              ),
            ],
          ),
        ),
        SizedBox(height: layout.gutter),
        Panel(
          child: PanelTitle(
            'Appearance',
            trailing: SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                ButtonSegment(value: ThemeMode.light, label: Text('Light')),
              ],
              selected: {ref.watch(preferencesProvider).theme},
              onSelectionChanged:
                  (selection) => ref.read(preferencesProvider.notifier).setTheme(selection.first),
            ),
          ),
        ),
        SizedBox(height: layout.gutter),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PanelTitle('Help'),
              const SizedBox(height: 10),
              SupportContact(info: info),
            ],
          ),
        ),
      ],
    );
    return PageBody(
      maxWidth: 1080,
      children: [
        const PageHeading('Profile', detail: 'Your account and this application'),
        const SizedBox(height: 16),
        SplitRow(
          columns: layout.isWide ? 2 : 1,
          gap: layout.gutter,
          equalHeight: false,
          children: [account, about],
        ),
      ],
    );
  }
}
