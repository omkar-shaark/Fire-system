import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/providers.dart';
import '../../shared/models/session.dart';

sealed class AuthState {
  const AuthState();
}

/// Asking the server whether this browser already has a session.
class AuthRestoring extends AuthState {
  const AuthRestoring();
}

/// The server could not be asked. This is not the same as being signed out.
class AuthUnavailable extends AuthState {
  const AuthUnavailable(this.message);

  final String message;
}

class SignedOut extends AuthState {
  const SignedOut({this.expired = false});

  final bool expired;
}

class SignedIn extends AuthState {
  const SignedIn(this.profile);

  final UserProfile profile;
}

final authProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

class AuthController extends Notifier<AuthState> {
  late ApiClient _api;

  @override
  AuthState build() {
    _api = ref.watch(apiClientProvider);
    _api.onUnauthorized = expire;
    Future.microtask(restore);
    return const AuthRestoring();
  }

  /// The session lives in an HttpOnly cookie, so after a page refresh only the
  /// server can say whether it is still valid.
  Future<void> restore() async {
    final wasSignedIn = state is SignedIn;
    state = const AuthRestoring();
    try {
      final profile = UserProfile.fromJson(await _api.get('me'));
      state = SignedIn(profile);
    } on ApiException catch (error) {
      state = error.isUnauthorized
          ? SignedOut(expired: wasSignedIn)
          : AuthUnavailable(error.message);
    }
  }

  /// Throws an [ApiException] with a message to show when sign-in fails.
  Future<void> signIn(String userId, String password) async {
    await _api.post('auth/login', {'userId': userId, 'password': password});
    state = SignedIn(UserProfile.fromJson(await _api.get('me')));
  }

  /// Throws an [ApiException] if the server could not end the session.
  Future<void> signOut() async {
    await _api.post('auth/logout');
    state = const SignedOut();
  }

  void expire() {
    if (state is SignedIn) state = const SignedOut(expired: true);
  }
}

final currentSiteProvider = NotifierProvider<CurrentSite, SiteInfo?>(CurrentSite.new);

class CurrentSite extends Notifier<SiteInfo?> {
  @override
  SiteInfo? build() => switch (ref.watch(authProvider)) {
    SignedIn(:final profile) => profile.sites.firstOrNull,
    _ => null,
  };

  void select(SiteInfo site) => state = site;
}
