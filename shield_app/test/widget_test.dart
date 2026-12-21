import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shield_app/features/sos/application/safety_dashboard_controller.dart';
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
}
