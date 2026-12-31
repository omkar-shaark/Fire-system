import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saark_fire/features/equipment/equipment_sheet.dart';

import 'support/fixtures.dart';

Finder richText(String text) => find.textContaining(text, findRichText: true);

void main() {
  // Any layout overflow raises an exception and so fails these tests.
  for (final (name, size) in [('desktop', desktop), ('tablet', tablet), ('mobile', mobile)]) {
    group('on $name', () {
      testWidgets('the dashboard shows every group, pump and reading', (tester) async {
        await tester.open(FakeServer(), size: size);
        for (final text in [
          'Hydrant System',
          'Sprinkler System',
          'Terrace Booster System',
          'Diesel System',
          'Hydrant Jockey Pump',
          'Hydrant Pump',
          'Sprinkler Jockey Pump',
          'Sprinkler Pump',
          'Terrace Booster Pump',
          'Diesel Equipment',
        ]) {
          expect(find.text(text), findsOneWidget, reason: text);
        }
        for (final value in ['8.2 bar', '8.4 bar', '7.8 bar', '8.0 bar', '24.6 V']) {
          expect(richText(value), findsWidgets, reason: value);
        }
        expect(find.text('Mode: Auto'), findsNWidgets(6));
        expect(find.text('Stopped'), findsNWidgets(6));
        expect(find.textContaining('SIMULATION'), findsOneWidget);
        expect(find.text('No faults reported'), findsOneWidget);
        await tester.close();
      });

      testWidgets('every page lays out, in normal and fault conditions', (tester) async {
        final server = FakeServer()
          ..dashboard = dashboardJson(tripped: true, offline: true, battery: null)
          ..faults = {
            'data': [
              {
                'id': 'f1',
                'faultType': 'PUMP_TRIP',
                'severity': 'CRITICAL',
                'status': 'ACTIVE',
                'affected': 'Hydrant Pump',
                'group': {'id': 'HYDRANT', 'name': 'Hydrant System', 'type': 'HYDRANT'},
                'occurredAt': reportedAt,
                'lastReportedAt': reportedAt,
                'dataQuality': 'STALE',
              },
            ],
            'page': 1,
            'pageSize': 25,
            'total': 1,
            'activeSummary': {
              'total': 2,
              'site': 1,
              'groups': [
                {'name': 'Hydrant System', 'type': 'HYDRANT', 'active': 1},
              ],
            },
          }
          ..telemetry = {
            'from': '2026-12-30T10:00:00Z',
            'to': '2026-12-31T10:00:00Z',
            'stepSeconds': 300,
            'series': [
              {
                'sensorId': 'HYD-P-UP',
                'displayName': 'Hydrant Upper Zone Pressure',
                'unit': 'bar',
                'points': [
                  {'t': '2026-12-31T08:00:00Z', 'avg': 8.1, 'min': 8, 'max': 8.2},
                  {'t': '2026-12-31T08:05:00Z', 'avg': 8.2, 'min': 8, 'max': 8.3},
                ],
              },
            ],
          };
        await tester.open(server, size: size);
        expect(find.text('Unknown'), findsWidgets);

        await tester.tap(find.text('Faults').first);
        await tester.settle();
        expect(find.text('Pump trip'), findsOneWidget);
        expect(find.textContaining('not confirmed clear'), findsOneWidget);

        await tester.tap(find.text('History').first);
        await tester.settle();
        expect(find.text('Last 24 hours'), findsOneWidget);
        await tester.tap(find.text('Equipment events'));
        await tester.settle();
        expect(find.text('No events match these filters'), findsOneWidget);

        await tester.tap(find.text('Profile').last);
        await tester.settle();
        expect(find.text('mumbai_fire'), findsOneWidget);
        expect(find.textContaining('read-only access'), findsOneWidget);
        await tester.close();
      });

      testWidgets('the sign-in page fits', (tester) async {
        await tester.open(FakeServer()..signedIn = false, size: size);
        expect(find.text('Fire Management System'), findsOneWidget);
        await tester.close();
      });
    });
  }

  group('session', () {
    testWidgets('rejects wrong credentials, then signs in', (tester) async {
      await tester.open(FakeServer()..signedIn = false);
      await tester.enterText(find.byType(TextFormField).first, 'mumbai_fire');
      await tester.enterText(find.byType(TextFormField).last, 'wrong');
      await tester.tap(find.text('Sign in'));
      await tester.settle();
      expect(find.text('The user ID or password is incorrect.'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).last, 'right');
      await tester.tap(find.text('Sign in'));
      await tester.settle();
      expect(find.text('Mumbai Fire Installation'), findsOneWidget);
      await tester.close();
    });

    testWidgets('offers no registration, reset or social sign-in', (tester) async {
      await tester.open(FakeServer()..signedIn = false);
      expect(find.byType(TextFormField), findsNWidgets(2));
      for (final text in ['Sign up', 'Register', 'Forgot', 'Google', 'OTP']) {
        expect(find.textContaining(text), findsNothing);
      }
      await tester.close();
    });

    testWidgets('an unreachable server is not mistaken for being signed out', (tester) async {
      final server = FakeServer()..reachable = false;
      await tester.open(server);
      expect(find.text('Sign in'), findsNothing);
      server.reachable = true;
      await tester.tap(find.text('Try again'));
      await tester.settle();
      expect(find.text('Mumbai Fire Installation'), findsOneWidget);
      await tester.close();
    });

    testWidgets('returns to sign-in when the session ends', (tester) async {
      final server = FakeServer();
      await tester.open(server);
      server.signedIn = false;
      server.live!.onExpired();
      await tester.settle();
      expect(find.textContaining('Your session has ended'), findsOneWidget);
      await tester.close();
    });

    testWidgets('logs out', (tester) async {
      await tester.open(FakeServer());
      await tester.tap(find.text('Profile'));
      await tester.settle();
      await tester.ensureVisible(find.text('Log out'));
      await tester.tap(find.text('Log out'));
      await tester.settle();
      expect(find.text('Sign in'), findsOneWidget);
      await tester.close();
    });
  });

  group('live state', () {
    testWidgets('follows running feedback and trips', (tester) async {
      final server = FakeServer();
      await tester.open(server);
      server.push(dashboardJson(running: true));
      await tester.settle();
      expect(find.text('Running'), findsOneWidget);
      expect(find.text('1 of 6 running'), findsOneWidget);
      server.push(dashboardJson(running: true, tripped: true));
      await tester.settle();
      expect(find.text('Running'), findsOneWidget);
      expect(find.text('Tripped'), findsOneWidget);
      expect(find.text('1 active fault'), findsOneWidget);
      await tester.close();
    });

    testWidgets('an offline controller reads unknown and keeps the open trip', (tester) async {
      final server = FakeServer()..dashboard = dashboardJson(tripped: true, offline: true);
      await tester.open(server);
      expect(find.text('Stopped'), findsNothing);
      expect(find.text('No faults reported'), findsNothing);
      expect(find.text('Trip reported, not confirmed'), findsOneWidget);
      expect(find.text('Controller offline'), findsOneWidget);
      expect(find.textContaining('Was Auto, Stopped'), findsNWidgets(6));
      await tester.close();
    });

    testWidgets('a missing battery reading shows a dash and the reason', (tester) async {
      await tester.open(FakeServer()..dashboard = dashboardJson(battery: null));
      expect(find.textContaining('No data'), findsOneWidget);
      expect(richText('NaN'), findsNothing);
      expect(richText('null'), findsNothing);
      await tester.close();
    });

    testWidgets('reconnects and recovers after losing the server', (tester) async {
      final server = FakeServer();
      await tester.open(server);
      server.reachable = false;
      server.live!.onLost();
      await tester.settle();
      expect(find.textContaining('Reconnecting'), findsWidgets);

      server.reachable = true;
      server.dashboard = dashboardJson(running: true);
      await tester.tap(find.text('Retry'));
      await tester.settle();
      server.push();
      await tester.settle();
      expect(find.textContaining('Reconnecting'), findsNothing);
      expect(find.text('Running'), findsOneWidget);
      await tester.close();
    });
  });

  testWidgets('nothing on any page offers to control equipment', (tester) async {
    await tester.open(FakeServer());
    for (final text in ['Start', 'Stop', 'Reset', 'Acknowledge', 'Edit', 'Change password']) {
      expect(find.text(text), findsNothing);
    }
    await tester.tap(find.text('Hydrant Pump'));
    await tester.settle();
    expect(find.byType(EquipmentSheet), findsOneWidget);
    expect(find.text('Recent events'), findsOneWidget);
    expect(find.descendant(of: find.byType(EquipmentSheet), matching: find.byType(FilledButton)), findsNothing);
    await tester.close();
  });
}
