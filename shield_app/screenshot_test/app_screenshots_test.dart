// Renders real app screens to docs/screenshots/*.png.
//
// Not part of the normal test run. Regenerate after UI changes with:
//   flutter test screenshot_test --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shield_app/features/sos/application/safety_dashboard_controller.dart';
import 'package:shield_app/features/sos/domain/incident_log.dart';
import 'package:shield_app/features/sos/domain/journey_plan.dart';
import 'package:shield_app/features/sos/domain/safety_circle.dart';
import 'package:shield_app/features/sos/domain/safety_settings.dart';
import 'package:shield_app/features/sos/domain/trusted_contact.dart';
import 'package:shield_app/main.dart';

import '../test/support/fakes.dart';

const _out = '../../docs/screenshots';

Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String name) async =>
      ByteData.sublistView(await File('$dir/$name').readAsBytes());

  // 'FlutterTest' is the test default for text with no font family (such as
  // RichText), which otherwise renders as solid boxes.
  for (final family in ['Roboto', 'FlutterTest']) {
    final loader = FontLoader(family)
      ..addFont(read('Roboto-Regular.ttf'))
      ..addFont(read('Roboto-Medium.ttf'))
      ..addFont(read('Roboto-Bold.ttf'));
    await loader.load();
  }
  final icons = FontLoader('MaterialIcons')
    ..addFont(read('MaterialIcons-Regular.otf'));
  await icons.load();
}

const _contacts = [
  TrustedContact(
    id: 1,
    name: 'Mom',
    phone: '98200 11223',
    relationship: 'Mother',
    priority: 1,
    prefersCall: true,
  ),
  TrustedContact(
    id: 2,
    name: 'Riya Sharma',
    phone: '98765 43210',
    relationship: 'Roommate',
    priority: 2,
    prefersCall: false,
  ),
  TrustedContact(
    id: 3,
    name: 'Mrs. Kulkarni',
    phone: '99300 55667',
    relationship: 'Hostel warden',
    priority: 3,
    prefersCall: false,
  ),
];

const _circles = [
  SafetyCircle(
    id: 10,
    name: 'Family',
    memberContactIds: [1],
    useForFullPanic: true,
    useForAlertFamily: true,
    useForJourneyUpdates: false,
  ),
  SafetyCircle(
    id: 11,
    name: 'Hostel',
    memberContactIds: [2, 3],
    useForFullPanic: false,
    useForAlertFamily: true,
    useForJourneyUpdates: true,
  ),
];

InMemorySafetyRepository _repository({
  bool disguise = false,
  bool journey = false,
}) {
  final now = DateTime.now();
  return InMemorySafetyRepository(
    contacts: _contacts,
    circles: _circles,
    settings: SafetySettings.defaults().copyWith(
      disguiseModeEnabled: disguise,
      liveLocationMinutes: 10,
    ),
    checkInDeadline: journey ? now.add(const Duration(minutes: 24)) : null,
    journey: journey
        ? JourneyPlan(
            destination: 'Hostel, Gate 2',
            routeNote: 'Via Western Express Highway',
            vehicleDetails: 'Auto MH 02 AB 4821',
            startedAt: now.subtract(const Duration(minutes: 6)),
            expectedArrival: now.add(const Duration(minutes: 24)),
          )
        : null,
    incidents: [
      IncidentLog(
        mode: 'Dry Run',
        summary: 'Full Panic rehearsal: would alert Mom. Nothing was sent.',
        locationText: null,
        createdAt: DateTime(2026, 4, 18, 21, 42),
      ),
      IncidentLog(
        mode: 'Reached Safely',
        summary: 'Reached safely at Hostel, Gate 2 and closed Get Home Safe.',
        locationText: 'Ride details: Auto MH 02 AB 4821',
        createdAt: DateTime(2026, 4, 17, 22, 10),
      ),
      IncidentLog(
        mode: 'Live Location',
        summary: 'Live location shared with 2 contacts.',
        locationText:
            'Latitude: 19.0760\nLongitude: 72.8777\nMaps: https://maps.google.com/?q=19.0760,72.8777',
        createdAt: DateTime(2026, 4, 17, 21, 58),
      ),
    ],
  );
}

Future<void> _pumpApp(
  WidgetTester tester,
  InMemorySafetyRepository repository,
) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        safetyRepositoryProvider.overrideWithValue(repository),
        alertGatewayProvider.overrideWithValue(FakeAlertGateway()),
      ],
      child: const ShieldApp(),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

/// The vertical list of the tab that is currently on screen.
Finder _visibleList() => find
    .descendant(
      of: find.byType(ListView).hitTestable().first,
      matching: find.byType(Scrollable),
    )
    .first;

Future<void> _snap(String name) {
  return expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('$_out/$name.png'),
  );
}

void main() {
  setUpAll(_loadFonts);
  setUp(mockPlatformChannels);

  testWidgets('safety', (tester) async {
    await _pumpApp(tester, _repository());
    await _snap('safety');
  });

  testWidgets('get home safe', (tester) async {
    await _pumpApp(tester, _repository(journey: true));
    await tester.scrollUntilVisible(
      find.text('Active journey'),
      300,
      scrollable: _visibleList(),
    );
    await tester.drag(_visibleList(), const Offset(0, -120));
    await tester.pump(const Duration(milliseconds: 500));
    await _snap('journey');
  });

  testWidgets('prepare', (tester) async {
    await _pumpApp(tester, _repository());
    await _openTab(tester, 'Prepare');
    await _snap('prepare');
  });

  testWidgets('circles and responder overview', (tester) async {
    await _pumpApp(tester, _repository());
    await _openTab(tester, 'Circles');
    await _snap('circles');

    await tester.scrollUntilVisible(
      find.text('Responder overview'),
      300,
      scrollable: _visibleList(),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await _snap('responder-overview');

    await tester.tap(find.text('Dry run').first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await _snap('dry-run');
  });

  testWidgets('contacts', (tester) async {
    await _pumpApp(tester, _repository());
    await _openTab(tester, 'Contacts');
    await tester.drag(find.byType(ListView).last, const Offset(0, -620));
    await tester.pump(const Duration(milliseconds: 500));
    await _snap('contacts');
  });

  testWidgets('history', (tester) async {
    await _pumpApp(tester, _repository());
    await _openTab(tester, 'History');
    await _snap('history');
  });

  testWidgets('camouflage', (tester) async {
    await _pumpApp(tester, _repository(disguise: true));
    await _snap('camouflage');
  });
}
