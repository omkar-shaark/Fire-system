import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/providers.dart';
import '../../core/theme/layout.dart';
import '../../core/theme/palette.dart';
import '../../shared/widgets/brand.dart';
import '../../shared/widgets/support_contact.dart';
import 'auth_controller.dart';
import 'building_diagram.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _userId = TextEditingController();
  final _password = TextEditingController();
  bool _hidden = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _userId.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authProvider.notifier).signIn(_userId.text.trim(), _password.text);
      TextInput.finishAutofillContext();
      // The router leaves this page once the state is SignedIn.
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final expired = auth is SignedOut && auth.expired;
    final split = AppLayout.of(context).isWide;
    final form = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: AutofillGroup(
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!split) ...[const _Brand(), const SizedBox(height: 32)],
                  const Text(
                    'Sign in to your site',
                    style: TextStyle(fontSize: 26, height: 1.2, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 24),
                  if (_error != null || expired) ...[
                    _Notice(
                      text: _error ?? 'Your session has ended. Please sign in again.',
                      isError: _error != null,
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextFormField(
                    controller: _userId,
                    enabled: !_busy,
                    autofocus: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    autofillHints: const [AutofillHints.username],
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'User ID'),
                    validator:
                        (value) => (value ?? '').trim().isEmpty ? 'Enter your user ID' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _password,
                    enabled: !_busy,
                    obscureText: _hidden,
                    autofillHints: const [AutofillHints.password],
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      suffixIcon: IconButton(
                        tooltip: _hidden ? 'Show password' : 'Hide password',
                        onPressed: () => setState(() => _hidden = !_hidden),
                        icon: Icon(
                          _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    validator: (value) => (value ?? '').isEmpty ? 'Enter your password' : null,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child:
                        _busy
                            ? Semantics(
                              label: 'Signing in',
                              child: const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(strokeWidth: 2.5),
                              ),
                            )
                            : const Text('Sign in'),
                  ),
                  const SizedBox(height: 24),
                  const Divider(height: 1),
                  const SizedBox(height: 16),
                  Text(
                    'Need an account or help signing in?',
                    style: TextStyle(color: context.palette.textSecondary, fontSize: 14),
                  ),
                  const SizedBox(height: 4),
                  SupportContact(info: ref.watch(appInfoProvider).value),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: split ? context.palette.surface : context.palette.background,
      body: SafeArea(
        child:
            split
                ? Row(
                  children: [
                    const Expanded(flex: 6, child: _Welcome()),
                    Expanded(flex: 5, child: form),
                  ],
                )
                : form,
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const BrandMark(size: 44),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'SAARK',
              style: TextStyle(fontSize: 20, height: 1.2, fontWeight: FontWeight.w700),
            ),
            Text('Fire Management System', style: TextStyle(color: context.palette.textSecondary)),
          ],
        ),
      ),
    ],
  );
}

/// What the product does, beside a drawing of the system it watches.
class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.palette.background,
    child: const Padding(
      padding: EdgeInsets.all(48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Brand(),
          SizedBox(height: 32),
          Expanded(child: BuildingDiagram()),
          SizedBox(height: 32),
          Text(
            'Every pump, zone pressure and fault at your site.',
            style: TextStyle(fontSize: 24, height: 1.3, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.isError});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? context.palette.criticalText : context.palette.warning;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(Palette.radiusSmall),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            Icon(isError ? Icons.error_outline : Icons.schedule, color: color, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: TextStyle(color: color))),
          ],
        ),
      ),
    );
  }
}
