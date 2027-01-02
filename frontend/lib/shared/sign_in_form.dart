import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api.dart';
import '../core/session.dart';
import 'theme.dart';

/// The user ID and password fields, used by both sign-in screens.
class SignInForm extends StatefulWidget {
  const SignInForm({super.key, required this.session});

  final Session session;

  @override
  State<SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends State<SignInForm> {
  final _userId = TextEditingController();
  final _password = TextEditingController();
  late String? _message = widget.session.notice;
  bool _hidden = true;
  bool _busy = false;

  @override
  void dispose() {
    _userId.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_busy) return;
    final userId = _userId.text.trim();
    if (userId.isEmpty || _password.text.isEmpty) {
      setState(() => _message = 'Enter your user ID and password.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _message = null;
    });
    String? failure;
    try {
      await widget.session.signIn(userId, _password.text);
      TextInput.finishAutofillContext();
    } on ApiException catch (error) {
      failure = error.message;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = failure;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tones = context.tones;
    return AutofillGroup(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _userId,
            autocorrect: false,
            enableSuggestions: false,
            autofillHints: const [AutofillHints.username],
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: 'User ID'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _password,
            obscureText: _hidden,
            autocorrect: false,
            enableSuggestions: false,
            autofillHints: const [AutofillHints.password],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _signIn(),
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
          ),
          if (_message != null) ...[
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: Text(
                _message!,
                style: TextStyle(color: tones.fault, fontWeight: FontWeight.w500),
              ),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy ? null : _signIn,
            child: Text(_busy ? 'Signing in…' : 'Sign in'),
          ),
          const SizedBox(height: 20),
          Text(
            'SAARK gives you your user ID and password.',
            style: TextStyle(color: tones.muted),
          ),
        ],
      ),
    );
  }
}
