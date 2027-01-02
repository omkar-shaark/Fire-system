import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saark_fire/core/api.dart';
import 'package:saark_fire/core/models.dart';
import 'package:saark_fire/core/panel_controller.dart';
import 'package:saark_fire/core/saved_value.dart';
import 'package:saark_fire/desktop/desktop_login.dart';
import 'package:saark_fire/desktop/desktop_panel.dart';
import 'package:saark_fire/dev/sample_api.dart';
import 'package:saark_fire/main.dart';
import 'package:saark_fire/mobile/mobile_login.dart';
import 'package:saark_fire/mobile/mobile_panel.dart';

class MemoryStore implements SavedValue {
  MemoryStore([this.value]);

  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String next) async => value = next;

  @override
  Future<void> clear() async => value = null;
}

/// The sample data, with a switch for failures.
class FlakyApi extends SamplePanelApi {
  ApiException? failure;

  @override
  Future<Panel> panel(String token) async {
    if (failure != null) throw failure!;
    return super.panel(token);
  }
}

Future<void> open(
  WidgetTester tester,
  PanelApi api,
  SavedValue store, {
  Size size = const Size(390, 844),
  double textScale = 1,
  SavedValue? theme,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(
    FireApp(api: api, savedToken: store, savedTheme: theme ?? MemoryStore()),
  );
  await settle(tester);
}

/// pumpAndSettle would wait forever for a turning impeller.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> close(WidgetTester tester) => tester.pumpWidget(const SizedBox());

void main() {
  testWidgets('signs in, and stays signed in after a restart', (tester) async {
    final store = MemoryStore();
    await open(tester, SamplePanelApi(), store);
    await tester.tap(find.text('Sign in'));
    await settle(tester);
    expect(find.text('Enter your user ID and password.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, SamplePanelApi.userId);
    await tester.enterText(find.byType(TextField).last, 'wrong');
    await tester.tap(find.text('Sign in'));
    await settle(tester);
    expect(find.text('The user ID or password is incorrect.'), findsOneWidget);
    expect(store.value, isNull);

    await tester.enterText(find.byType(TextField).last, SamplePanelApi.password);
    await tester.tap(find.text('Sign in'));
    await settle(tester);
    expect(find.text('No active faults'), findsOneWidget);
    expect(find.text('1 of 6 pumps running'), findsOneWidget);
    await close(tester);

    await open(tester, SamplePanelApi(), store);
    expect(find.text('No active faults'), findsOneWidget);
    await close(tester);
  });

  // Any overflow raises an exception and so fails these tests.
  for (final size in const [
    Size(320, 568),
    Size(390, 844),
    Size(844, 390),
    Size(820, 1180),
    Size(1100, 640),
    Size(1440, 900),
    Size(1920, 1080),
  ]) {
    for (final textScale in [1.0, 1.3, 2.0]) {
      testWidgets('every state fits $size at text size $textScale', (tester) async {
        final api = SamplePanelApi();
        for (final scene in SampleScene.values) {
          api.scene = scene;
          await open(tester, api, MemoryStore('sample'), size: size, textScale: textScale);
          expect(find.textContaining('NaN'), findsNothing);
          await close(tester);
        }
        await open(tester, api, MemoryStore(), size: size, textScale: textScale);
        expect(find.text('Sign in'), findsOneWidget);
        await close(tester);
      });
    }
  }

  testWidgets('phone and computer each get their own interface', (tester) async {
    await open(tester, SamplePanelApi(), MemoryStore());
    expect(find.byType(MobileLogin), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, SamplePanelApi.userId);

    tester.view.physicalSize = const Size(1440, 900);
    await settle(tester);
    expect(find.byType(DesktopLogin), findsOneWidget);
    expect(find.text(SamplePanelApi.userId), findsOneWidget, reason: 'typing survives a resize');

    await tester.enterText(find.byType(TextField).last, SamplePanelApi.password);
    await tester.tap(find.text('Sign in'));
    await settle(tester);
    expect(find.byType(DesktopPanel), findsOneWidget);
    expect(find.text('No active faults'), findsOneWidget);

    tester.view.physicalSize = const Size(390, 844);
    await settle(tester);
    expect(find.byType(MobilePanel), findsOneWidget);
    await close(tester);
  });

  testWidgets('starts dark, and remembers a switch to light', (tester) async {
    Brightness brightness() => Theme.of(tester.element(find.byType(Scaffold).first)).brightness;
    for (final size in const [Size(390, 844), Size(1440, 900)]) {
      final theme = MemoryStore();
      await open(tester, SamplePanelApi(), MemoryStore('sample'), size: size, theme: theme);
      expect(brightness(), Brightness.dark);
      await tester.tap(find.byIcon(Icons.light_mode_outlined));
      await settle(tester);
      expect(brightness(), Brightness.light);
      await close(tester);

      await open(tester, SamplePanelApi(), MemoryStore('sample'), size: size, theme: theme);
      expect(brightness(), Brightness.light);
      await close(tester);
    }
  });

  testWidgets('shows a trip, an off mode and a missing reading', (tester) async {
    final api = SamplePanelApi()..scene = SampleScene.fault;
    await open(tester, api, MemoryStore('sample'), size: const Size(390, 2000));
    for (final text in [
      '1 active fault',
      'Sprinkler pump tripped',
      'Tripped',
      'Switched off',
      'No reading',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    await close(tester);
  });

  testWidgets('an offline panel never shows pumps as stopped', (tester) async {
    final api = SamplePanelApi()..scene = SampleScene.offline;
    await open(tester, api, MemoryStore('sample'), size: const Size(390, 2000));
    expect(find.text('Fire panel offline'), findsOneWidget);
    expect(find.text('Unknown'), findsNWidgets(6));
    expect(find.text('Stopped'), findsNothing);
    await close(tester);
  });

  testWidgets('an ended session returns to sign-in with the reason', (tester) async {
    final api = FlakyApi()..failure = const ApiException('Session ended.', signedOut: true);
    final store = MemoryStore('old');
    await open(tester, api, store);
    expect(find.text('Session ended.'), findsOneWidget);
    expect(store.value, isNull);
    await close(tester);
  });

  testWidgets('signs out after confirmation', (tester) async {
    final store = MemoryStore('sample');
    await open(tester, SamplePanelApi(), store);
    await tester.tap(find.byTooltip('Sign out'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await settle(tester);
    expect(find.text('User ID'), findsOneWidget);
    expect(store.value, isNull);
    await close(tester);
  });

  test('readings are withdrawn once the connection has been lost too long', () async {
    final api = FlakyApi();
    var now = DateTime(2027);
    final controller = PanelController(
      load: () => api.panel(''),
      onSignedOut: (_) {},
      now: () => now,
    );
    addTearDown(controller.dispose);
    await controller.refresh();
    expect(controller.link, LinkStatus.live);

    api.failure = const ApiException('offline');
    now = now.add(const Duration(seconds: 5));
    await controller.refresh();
    expect(controller.link, LinkStatus.live, reason: 'one missed update is normal');

    now = now.add(const Duration(seconds: 15));
    await controller.refresh();
    expect(controller.link, LinkStatus.lost);
    expect(controller.panel!.count(PumpState.unknown), 6);

    api.failure = null;
    await controller.refresh();
    expect(controller.link, LinkStatus.live);
  });

  test('a broken answer is never read as healthy', () {
    expect(() => Panel.fromJson({'online': true, 'systems': <Json>[]}), throwsFormatException);
    final pump = Pump.fromJson({'name': 'Pump', 'state': 'SOMETHING'});
    expect(pump.state, PumpState.unknown);
    expect(Reading.fromJson({'value': double.nan}).value, isNull);
  });

  test('a tripped pump counts as a fault even when the server lists none', () {
    final panel = Panel.fromJson({
      'online': true,
      'faults': <Json>[],
      'systems': [
        {
          'name': 'Hydrant',
          'pumps': [
            {'id': 'a', 'name': 'Hydrant pump', 'state': 'tripped'},
          ],
        },
      ],
    });
    expect(panel.faults.single.title, 'Hydrant pump tripped');
  });
}
