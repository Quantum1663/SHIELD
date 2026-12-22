import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shield_app/features/sos/application/safety_dashboard_controller.dart';
import 'package:shield_app/features/sos/application/safety_dashboard_state.dart';
import 'package:shield_app/features/sos/domain/journey_plan.dart';
import 'package:shield_app/features/sos/domain/safety_circle.dart';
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

const _riya = TrustedContact(
  id: 2,
  name: 'Riya',
  phone: '8888888888',
  relationship: 'Roommate',
  priority: 2,
  prefersCall: false,
);

const _warden = TrustedContact(
  id: 3,
  name: 'Warden',
  phone: '7777777777',
  relationship: 'Hostel warden',
  priority: 3,
  prefersCall: false,
);

const _familyCircle = SafetyCircle(
  id: 10,
  name: 'Family',
  memberContactIds: [1],
  useForFullPanic: true,
  useForAlertFamily: false,
  useForJourneyUpdates: false,
);

const _hostelCircle = SafetyCircle(
  id: 11,
  name: 'Hostel',
  memberContactIds: [2, 3],
  useForFullPanic: false,
  useForAlertFamily: true,
  useForJourneyUpdates: true,
);

void main() {
  late List<MethodCall> shortcutCalls;
  late InMemorySafetyRepository repository;
  late SafetyDashboardController controller;
  late FakeAlertGateway gateway;

  SafetyDashboardState current() => controller.state.value!;

  Future<void> createController(InMemorySafetyRepository repo) async {
    repository = repo;
    gateway = FakeAlertGateway();
    controller = SafetyDashboardController(repository, gateway: gateway);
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

  group('Safety Circles', () {
    setUp(
      () => createController(
        InMemorySafetyRepository(
          contacts: [_asha, _riya, _warden],
          circles: [_familyCircle, _hostelCircle],
        ),
      ),
    );

    test('load restores saved circles', () {
      expect(current().circles.map((c) => c.name), ['Family', 'Hostel']);
    });

    test('rejects a circle without a name or members', () async {
      await controller.saveCircle(
        name: ' ',
        memberContactIds: [1],
        useForFullPanic: true,
        useForAlertFamily: false,
        useForJourneyUpdates: false,
      );
      expect(current().statusMessage, 'Give the circle a name.');

      await controller.saveCircle(
        name: 'Campus',
        memberContactIds: const [],
        useForFullPanic: true,
        useForAlertFamily: false,
        useForJourneyUpdates: false,
      );
      expect(
        current().statusMessage,
        'Pick at least one trusted contact for the circle.',
      );
      expect(repository.circles, hasLength(2));
    });

    test('saves a new circle and edits it in place', () async {
      await controller.saveCircle(
        name: ' Campus ',
        memberContactIds: [2, 2, 3],
        useForFullPanic: false,
        useForAlertFamily: true,
        useForJourneyUpdates: false,
      );
      final campus = current().circles.last;
      expect(campus.name, 'Campus');
      expect(campus.memberContactIds, [2, 3]);

      await controller.saveCircle(
        id: campus.id,
        name: 'Campus',
        memberContactIds: [3],
        useForFullPanic: true,
        useForAlertFamily: true,
        useForJourneyUpdates: false,
      );
      expect(current().circles, hasLength(3));
      expect(current().circles.last.memberContactIds, [3]);
      expect(current().circles.last.useForFullPanic, isTrue);
    });

    test('removing a contact drops it from circles', () async {
      await controller.removeContact(2);

      final hostel = current().circles.firstWhere((c) => c.name == 'Hostel');
      expect(hostel.memberContactIds, [3]);
    });

    test('deleteCircle removes it', () async {
      await controller.deleteCircle(10);

      expect(current().circles.map((c) => c.name), ['Hostel']);
      expect(repository.circles, hasLength(1));
    });

    test('Full Panic texts only the Full Panic circle and calls 112', () async {
      await controller.triggerFullPanic();

      expect(gateway.sentSms.map((sms) => sms.number), [_asha.phone]);
      expect(gateway.sentSms.single.message, startsWith('FULL PANIC ALERT'));
      expect(gateway.sentSms.single.message, contains(gateway.location));
      expect(gateway.calls, ['112']);
      expect(current().incidents.first.mode, 'Full Panic');
      expect(current().statusMessage, contains('call Asha'));
    });

    test('Alert Family texts only the Alert Family circle, no call', () async {
      await controller.triggerSilentSos();

      expect(
        gateway.sentSms.map((sms) => sms.number),
        [_riya.phone, _warden.phone],
      );
      expect(gateway.calls, isEmpty);
      expect(current().incidents.first.mode, 'Alert Family');
    });

    test('reports contacts that could not be reached', () async {
      gateway = FakeAlertGateway(failingNumbers: {_warden.phone});
      controller.dispose();
      controller = SafetyDashboardController(repository, gateway: gateway);
      await controller.load();

      await controller.triggerSilentSos();

      expect(gateway.sentSms, hasLength(1));
      expect(current().statusMessage, contains('Could not reach Warden.'));
    });

    test('dry run previews recipients and sends nothing', () async {
      final result = await controller.dryRun(AlertKind.fullPanic);

      expect(result.audience.recipients.map((c) => c.name), ['Asha']);
      expect(result.audience.circleNames, ['Family']);
      expect(result.message, startsWith('[DRY RUN] FULL PANIC ALERT'));
      expect(gateway.sentSms, isEmpty);
      expect(gateway.calls, isEmpty);
      expect(current().incidents.first.mode, 'Dry Run');
      expect(current().incidents.first.summary, contains('would alert Asha'));
    });
  });

  group('live location during Get Home Safe', () {
    test('texts location to the journey circle', () async {
      await createController(
        InMemorySafetyRepository(
          contacts: [_asha, _riya, _warden],
          circles: [_familyCircle, _hostelCircle],
        ),
      );
      controller.startCheckIn(30);
      await pumpEventQueue();

      await controller.sendLiveLocationUpdate();

      expect(
        gateway.sentSms.map((sms) => sms.number),
        [_riya.phone, _warden.phone],
      );
      expect(gateway.sentSms.first.message, startsWith('LIVE TRIP UPDATE'));
      expect(gateway.sentSms.first.message, contains(gateway.location));
      expect(current().lastLiveUpdateAt, isNotNull);
      expect(current().incidents.first.mode, 'Live Location');
    });

    test('does nothing when no check-in is active', () async {
      await createController(InMemorySafetyRepository(contacts: [_asha]));

      await controller.sendLiveLocationUpdate();

      expect(gateway.sentSms, isEmpty);
    });

    test('repeats on the chosen interval and stops on arrival', () {
      fakeAsync((async) {
        createController(
          InMemorySafetyRepository(
            contacts: [_asha],
            settings:
                SafetySettings.defaults().copyWith(liveLocationMinutes: 10),
          ),
        );
        async.flushMicrotasks();
        controller.startCheckIn(60);
        async.flushMicrotasks();

        async.elapse(const Duration(minutes: 25));
        expect(gateway.sentSms, hasLength(2));

        controller.markArrivedSafely();
        async.flushMicrotasks();
        async.elapse(const Duration(minutes: 30));
        expect(gateway.sentSms, hasLength(2));
      });
    });
  });

  group('missed check-in claimed by the native alarm', () {
    test('does not text the circle a second time', () async {
      await createController(
        InMemorySafetyRepository(
          contacts: [_asha],
          checkInDeadline: DateTime.now().add(const Duration(minutes: 5)),
        ),
      );
      expect(current().activeMode, SafetyMode.checkIn);

      // The alarm receiver deleted the deadline and logged its own incident.
      repository.checkInDeadline = null;
      await controller.handleExpiredCheckIn();

      expect(gateway.sentSms, isEmpty);
      expect(current().activeMode, SafetyMode.idle);
      expect(current().checkInDeadline, isNull);
    });
  });
}
