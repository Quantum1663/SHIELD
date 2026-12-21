import 'package:flutter_test/flutter_test.dart';
import 'package:shield_app/features/sos/domain/incident_log.dart';
import 'package:shield_app/features/sos/domain/journey_plan.dart';
import 'package:shield_app/features/sos/domain/safety_settings.dart';
import 'package:shield_app/features/sos/domain/trusted_contact.dart';
import 'package:shield_app/services/shortcut_service.dart';

void main() {
  group('TrustedContact', () {
    const contact = TrustedContact(
      id: 7,
      name: 'Asha',
      phone: '9999999999',
      relationship: 'Sister',
      priority: 2,
      prefersCall: true,
    );

    test('round-trips through a SQLite row map', () {
      final map = contact.toMap();
      expect(map['prefers_call'], 1);

      final restored = TrustedContact.fromMap(map);
      expect(restored.id, contact.id);
      expect(restored.name, contact.name);
      expect(restored.phone, contact.phone);
      expect(restored.relationship, contact.relationship);
      expect(restored.priority, contact.priority);
      expect(restored.prefersCall, isTrue);
    });

    test('fromMap falls back to safe defaults for missing columns', () {
      final restored = TrustedContact.fromMap(const {});
      expect(restored.id, isNull);
      expect(restored.name, isEmpty);
      expect(restored.priority, 1);
      expect(restored.prefersCall, isFalse);
    });

    test('copyWith changes only the given fields', () {
      final updated = contact.copyWith(priority: 1, prefersCall: false);
      expect(updated.priority, 1);
      expect(updated.prefersCall, isFalse);
      expect(updated.name, contact.name);
      expect(updated.id, contact.id);
    });
  });

  group('IncidentLog', () {
    test('round-trips through a SQLite row map', () {
      final createdAt = DateTime(2026, 3, 14, 21, 5);
      final log = IncidentLog(
        id: 3,
        mode: 'Full Panic',
        summary: 'Full panic activated.',
        locationText: 'Maps: https://maps.google.com/?q=19.0,72.8',
        createdAt: createdAt,
      );

      final restored = IncidentLog.fromMap(log.toMap());
      expect(restored.id, 3);
      expect(restored.mode, 'Full Panic');
      expect(restored.summary, log.summary);
      expect(restored.locationText, log.locationText);
      expect(restored.createdAt, createdAt);
    });

    test('fromMap tolerates a corrupt timestamp', () {
      final before = DateTime.now();
      final restored = IncidentLog.fromMap(const {'created_at': 'not-a-date'});
      expect(restored.mode, isEmpty);
      expect(restored.createdAt.isBefore(before), isFalse);
    });
  });

  group('SafetySettings', () {
    test('defaults use Indian emergency numbers', () {
      final defaults = SafetySettings.defaults();
      expect(defaults.primaryEmergencyNumber, '112');
      expect(defaults.womenHelplineNumber, '181');
      expect(defaults.checkInMinutes, 30);
      expect(defaults.appLockEnabled, isFalse);
    });

    test('round-trips through secure storage strings', () {
      final custom = SafetySettings.defaults().copyWith(
        primaryEmergencyNumber: '100',
        disguiseModeEnabled: true,
        autoCallPrimaryContact: false,
        checkInMinutes: 45,
        appLockEnabled: true,
        stealthNotificationsEnabled: true,
      );

      final restored = SafetySettings.fromStorage(custom.toStorage());
      expect(restored.primaryEmergencyNumber, '100');
      expect(restored.womenHelplineNumber, '181');
      expect(restored.disguiseModeEnabled, isTrue);
      expect(restored.autoCallPrimaryContact, isFalse);
      expect(restored.sendWomenHelplinePrompt, isTrue);
      expect(restored.checkInMinutes, 45);
      expect(restored.appLockEnabled, isTrue);
      expect(restored.stealthNotificationsEnabled, isTrue);
    });

    test('fromStorage falls back to defaults for missing or bad values', () {
      final restored = SafetySettings.fromStorage(const {
        'checkInMinutes': 'soon',
        'disguiseModeEnabled': 'yes',
      });
      final defaults = SafetySettings.defaults();
      expect(restored.checkInMinutes, defaults.checkInMinutes);
      expect(restored.disguiseModeEnabled, isFalse);
      expect(restored.autoCallPrimaryContact, defaults.autoCallPrimaryContact);
      expect(restored.primaryEmergencyNumber, defaults.primaryEmergencyNumber);
    });
  });

  group('JourneyPlan', () {
    JourneyPlan plan({
      String destination = '',
      String routeNote = '',
      String vehicleDetails = '',
    }) {
      final now = DateTime(2026, 1, 1, 22);
      return JourneyPlan(
        destination: destination,
        routeNote: routeNote,
        vehicleDetails: vehicleDetails,
        startedAt: now,
        expectedArrival: now.add(const Duration(minutes: 30)),
      );
    }

    test('hasDetails ignores whitespace-only fields', () {
      expect(plan().hasDetails, isFalse);
      expect(plan(destination: '   ', routeNote: '\n').hasDetails, isFalse);
    });

    test('hasDetails is true when any field is filled', () {
      expect(plan(destination: 'Hostel').hasDetails, isTrue);
      expect(plan(routeNote: 'Via highway').hasDetails, isTrue);
      expect(plan(vehicleDetails: 'MH 01 AB 1234').hasDetails, isTrue);
    });
  });

  group('ShortcutAction.fromValue', () {
    test('maps every native action string', () {
      for (final action in ShortcutAction.values) {
        expect(ShortcutAction.fromValue(action.value), action);
      }
    });

    test('returns null for unknown or missing values', () {
      expect(ShortcutAction.fromValue('self_destruct'), isNull);
      expect(ShortcutAction.fromValue(null), isNull);
    });
  });
}
