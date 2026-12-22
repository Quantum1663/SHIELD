import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shield_app/features/sos/application/safety_dashboard_controller.dart';
import 'package:shield_app/features/sos/domain/safety_circle.dart';
import 'package:shield_app/features/sos/domain/trusted_contact.dart';
import 'package:shield_app/main.dart';

import 'support/fakes.dart';

void main() {
  setUp(mockPlatformChannels);

  testWidgets('renders the SOS home screen', (WidgetTester tester) async {
    // Tall phone-shaped viewport so the lazily built Safety tab shows the
    // emergency action cards without scrolling.
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          safetyRepositoryProvider.overrideWithValue(
            InMemorySafetyRepository(
              contacts: const [
                TrustedContact(
                  id: 1,
                  name: 'Asha',
                  phone: '9999999999',
                  relationship: 'Friend',
                  priority: 1,
                  prefersCall: true,
                ),
              ],
            ),
          ),
        ],
        child: const ShieldApp(),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('SHIELD'), findsOneWidget);
    expect(find.text('India-first SOS safety center'), findsOneWidget);
    expect(find.text('Trigger Full Panic'), findsOneWidget);
    expect(find.text('Alert Family'), findsWidgets);
    expect(find.text('Contacts'), findsOneWidget);
  });

  testWidgets('Circles tab shows responder overview and runs a dry run',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final gateway = FakeAlertGateway();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          safetyRepositoryProvider.overrideWithValue(
            InMemorySafetyRepository(
              contacts: const [
                TrustedContact(
                  id: 1,
                  name: 'Asha',
                  phone: '9999999999',
                  relationship: 'Sister',
                  priority: 1,
                  prefersCall: true,
                ),
              ],
              circles: const [
                SafetyCircle(
                  id: 5,
                  name: 'Family',
                  memberContactIds: [1],
                  useForFullPanic: true,
                  useForAlertFamily: true,
                  useForJourneyUpdates: false,
                ),
              ],
            ),
          ),
          alertGatewayProvider.overrideWithValue(gateway),
        ],
        child: const ShieldApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.text('Circles'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Safety Circles'), findsOneWidget);
    expect(find.text('Family'), findsOneWidget);
    expect(find.text('Responder overview'), findsOneWidget);
    expect(find.text('Calls back first: Asha'), findsNWidgets(2));

    await tester.tap(find.text('Dry run').first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Full Panic dry run'), findsOneWidget);
    expect(find.text('Nothing was sent. Saved to History.'), findsOneWidget);
    expect(gateway.sentSms, isEmpty);
    expect(gateway.calls, isEmpty);
  });
}
