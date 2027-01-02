import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/api.dart';
import 'core/config.dart';
import 'core/panel_controller.dart';
import 'core/saved_value.dart';
import 'core/session.dart';
import 'core/theme_choice.dart';
import 'desktop/desktop_login.dart';
import 'desktop/desktop_panel.dart';
import 'mobile/mobile_login.dart';
import 'mobile/mobile_panel.dart';
import 'shared/sign_in_form.dart';
import 'shared/status.dart';
import 'shared/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    FireApp(
      api: HttpPanelApi(AppConfig.apiBaseUrl),
      savedToken: const SecureValue('access_token'),
      savedTheme: const SecureValue('theme'),
    ),
  );
}

/// Whether there is room for the desktop interface. Large text needs more room.
bool isDesktop(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= MediaQuery.textScalerOf(context).scale(1100);

class FireApp extends StatefulWidget {
  const FireApp({super.key, required this.api, required this.savedToken, required this.savedTheme});

  final PanelApi api;
  final SavedValue savedToken;
  final SavedValue savedTheme;

  @override
  State<FireApp> createState() => _FireAppState();
}

class _FireAppState extends State<FireApp> {
  late final Session _session = Session(widget.api, widget.savedToken);
  late final ThemeChoice _theme = ThemeChoice(widget.savedTheme);

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  /// The theme first, so that no screen is ever shown in the wrong one.
  Future<void> _open() async {
    await _theme.load();
    await _session.open();
  }

  @override
  void dispose() {
    _session.dispose();
    _theme.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _theme,
    builder: (context, home) => MaterialApp(
      title: 'SAARK Fire',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: _theme.dark ? ThemeMode.dark : ThemeMode.light,
      home: home,
    ),
    child: AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ListenableBuilder(
        listenable: _session,
        builder: (context, _) => switch (_session.status) {
          SessionStatus.opening => const Scaffold(backgroundColor: Tones.bandNormal),
          SessionStatus.signedOut => LoginView(session: _session),
          SessionStatus.signedIn => PanelView(
            api: widget.api,
            session: _session,
            theme: _theme,
          ),
        },
      ),
    ),
  );
}

/// Picks the sign-in screen that fits. What has been typed survives a resize.
class LoginView extends StatefulWidget {
  const LoginView({super.key, required this.session});

  final Session session;

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _formKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final form = SignInForm(key: _formKey, session: widget.session);
    return isDesktop(context) ? DesktopLogin(form: form) : MobileLogin(form: form);
  }
}

/// Fetches the panel's status and hands it to the interface that fits.
class PanelView extends StatefulWidget {
  const PanelView({
    super.key,
    required this.api,
    required this.session,
    required this.theme,
  });

  final PanelApi api;
  final Session session;
  final ThemeChoice theme;

  @override
  State<PanelView> createState() => _PanelViewState();
}

class _PanelViewState extends State<PanelView> {
  late final PanelController _controller = PanelController(
    load: () => widget.api.panel(widget.session.token),
    onSignedOut: (message) => unawaited(widget.session.expire(message)),
  );
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onShow: () => _controller.setVisible(true),
      onHide: () => _controller.setVisible(false),
    );
    unawaited(_controller.refresh());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('You will need your user ID and password to sign in again.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirmed == true) await widget.session.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final desktop = isDesktop(context);
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final panel = _controller.panel;
        final status = PanelStatus.of(panel, _controller.link, _controller.error);
        return desktop
            ? DesktopPanel(
                panel: panel,
                status: status,
                onSignOut: _signOut,
                onToggleTheme: widget.theme.toggle,
              )
            : MobilePanel(
                panel: panel,
                status: status,
                onRefresh: _controller.refresh,
                onSignOut: _signOut,
                onToggleTheme: widget.theme.toggle,
              );
      },
    );
  }
}
