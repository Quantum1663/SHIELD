import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shield_app/features/sos/application/safety_dashboard_controller.dart';
import 'package:shield_app/features/sos/application/safety_dashboard_state.dart';
import 'package:shield_app/features/sos/domain/journey_plan.dart';
import 'package:shield_app/features/sos/domain/safety_settings.dart';
import 'package:shield_app/features/sos/domain/trusted_contact.dart';

import '../support/fakes.dart';

const _asha = TrustedContact(
  id: 1,
  name: 'Asha',
  phone: '9999999999',
  relationship: 'Sister',
  priority: 1,
  prefersCall: true,
);

void main() {
  late List<MethodCall> shortcutCalls;
  late InMemorySafetyRepository repository;
  late SafetyDashboardController controller;

  SafetyDashboardState current() => controller.state.value!;

  Future<void> createController(InMemorySafetyRepository repo) async {
    repository = repo;
    controller = SafetyDashboardController(repository);
    await controller.load();
  }

  setUp(() {
    shortcutCalls = mockPlatformChannels();
  });

  tearDown(() => controller.dispose());

  group('load', () {
    test('asks for trusted contacts when none are saved', () async {
      await createController(InMemorySafetyRepository());

      expect(current().contacts, isEmpty);
      expect(current().activeMode, SafetyMode.idle);
      expect(
        current().statusMessage,
        'Add trusted contacts before relying on discreet alerts.',
      );
    });

    test('is ready when contacts exist and no check-in is active', () async {
      await createController(InMemorySafetyRepository(contacts: [_asha]));

      expect(current().contacts.single.name, 'Asha');
      expect(current().statusMessage, 'Safety center ready.');
    });

    test('restores an active Get Home Safe check-in', () async {
      final deadline = DateTime.now().add(const Duration(minutes: 20));
      await createController(
        InMemorySafetyRepository(
          contacts: [_asha],
          checkInDeadline: deadline,
        ),
      );

      expect(current().activeMode, SafetyMode.checkIn);
      expect(current().checkInDeadline, deadline);
      expect(
        shortcutCalls.map((call) => call.method),
        contains('scheduleCheckInAlarm'),
      );
    });

    test('clears an expired check-in when nobody can be alerted', () async {
      await createController(
        InMemorySafetyRepository(
          checkInDeadline: DateTime.now().subtract(const Duration(minutes: 1)),
        ),
      );

      expect(current().activeMode, SafetyMode.idle);
      expect(current().checkInDeadline, isNull);
      expect(repository.checkInDeadline, isNull);
      expect(current().statusMessage, contains('no trusted contact'));
    });
  });

  group('contacts', () {
    setUp(() => createController(InMemorySafetyRepository(contacts: [_asha])));

    test('rejects a contact with blank required fields', () async {
      await controller.saveContact(
        name: '  ',
        phone: '123',
        relationship: 'Friend',
        priority: 2,
        prefersCall: false,
      );

      expect(current().contacts, hasLength(1));
      expect(repository.contacts, hasLength(1));
      expect(
        current().statusMessage,
        'Name, phone, and relationship are all required.',
      );
    });

    test('trims input and keeps contacts sorted by priority', () async {
      await controller.saveContact(
        name: '  Riya ',
        phone: ' 8888888888 ',
        relationship: 'Roommate',
        priority: 0,
        prefersCall: false,
      );

      expect(current().contacts.map((c) => c.name), ['Riya', 'Asha']);
      expect(current().contacts.first.phone, '8888888888');
      expect(current().statusMessage, 'Trusted contact saved.');
    });

    test('updates an existing contact in place', () async {
      await controller.saveContact(
        id: 1,
        name: 'Asha',
        phone: '7777777777',
        relationship: 'Sister',
        priority: 1,
        prefersCall: true,
      );

      expect(current().contacts, hasLength(1));
      expect(current().contacts.single.phone, '7777777777');
    });

    test('removes a contact from state and storage', () async {
      await controller.removeContact(1);

      expect(current().contacts, isEmpty);
      expect(repository.contacts, isEmpty);
      expect(current().statusMessage, 'Trusted contact removed.');
    });
  });

  group('settings and data', () {
    setUp(() => createController(InMemorySafetyRepository(contacts: [_asha])));

    test('updateSettings persists the new settings', () async {
      final updated =
          SafetySettings.defaults().copyWith(disguiseModeEnabled: true);
      await controller.updateSettings(updated);

      expect(current().settings.disguiseModeEnabled, isTrue);
      expect(repository.settings.disguiseModeEnabled, isTrue);
    });

    test('deleteAllSafetyData wipes contacts and cancels alarms', () async {
      await controller.deleteAllSafetyData();

      expect(current().contacts, isEmpty);
      expect(repository.contacts, isEmpty);
      expect(
        shortcutCalls.map((call) => call.method),
        contains('cancelCheckInAlarm'),
      );
    });
  });

  group('Get Home Safe', () {
    test('will not start without a trusted contact', () async {
      await createController(InMemorySafetyRepository());

      controller.startCheckIn(15);
      await pumpEventQueue();

      expect(current().activeMode, SafetyMode.idle);
      expect(repository.checkInDeadline, isNull);
      expect(
        current().statusMessage,
        'Add a trusted contact before using Get Home Safe.',
      );
    });

    test('start, extend and arrive safely', () async {
      await createController(InMemorySafetyRepository(contacts: [_asha]));
      final now = DateTime.now();

      controller.startCheckIn(
        15,
        JourneyPlan(
          destination: 'Hostel',
          routeNote: '',
          vehicleDetails: 'Auto MH 01 AB 1234',
          startedAt: now,
          expectedArrival: now,
        ),
      );
      await pumpEventQueue();

      final deadline = current().checkInDeadline!;
      expect(current().activeMode, SafetyMode.checkIn);
      expect(deadline.difference(now).inMinutes, closeTo(15, 1));
      expect(current().activeJourney!.expectedArrival, deadline);
      expect(
        current().statusMessage,
        'Get Home Safe armed for 15 minutes toward Hostel.',
      );

      await controller.extendCheckIn(10);
      expect(
        current().checkInDeadline,
        deadline.add(const Duration(minutes: 10)),
      );
      expect(repository.checkInDeadline, current().checkInDeadline);

      await controller.markArrivedSafely();
      expect(current().activeMode, SafetyMode.idle);
      expect(current().checkInDeadline, isNull);
      expect(current().activeJourney, isNull);
      expect(repository.checkInDeadline, isNull);
      expect(
        current().incidents.first.summary,
        'Reached safely at Hostel and closed Get Home Safe.',
      );
      expect(
        current().incidents.first.locationText,
        'Ride details: Auto MH 01 AB 1234',
      );
    });

    test('cancel clears the deadline and the native alarm', () async {
      await createController(InMemorySafetyRepository(contacts: [_asha]));
      controller.startCheckIn(5);
      await pumpEventQueue();

      controller.cancelCheckIn();
      await pumpEventQueue();

      expect(current().activeMode, SafetyMode.idle);
      expect(repository.checkInDeadline, isNull);
      expect(current().statusMessage, 'Get Home Safe cancelled.');
      expect(shortcutCalls.last.method, 'cancelCheckInAlarm');
    });
  });
}
