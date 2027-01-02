import 'package:flutter/material.dart';

import '../core/saved_value.dart';
import '../main.dart';
import 'sample_api.dart';

/// Runs the app on made-up data, without a server:
///
///   flutter run -d chrome -t lib/dev/main_sample.dart --dart-define=SCENE=fault
///
/// SCENE is running (the default), standby, fault or offline.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  const name = String.fromEnvironment('SCENE', defaultValue: 'running');
  runApp(
    FireApp(
      api: SamplePanelApi(SampleScene.values.byName(name)),
      savedToken: const SecureValue('sample_token'),
      savedTheme: const SecureValue('theme'),
    ),
  );
}
