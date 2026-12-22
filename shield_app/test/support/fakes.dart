import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shield_app/features/sos/data/safety_repository.dart';
import 'package:shield_app/features/sos/domain/incident_log.dart';
import 'package:shield_app/features/sos/domain/journey_plan.dart';
import 'package:shield_app/features/sos/domain/safety_circle.dart';
import 'package:shield_app/features/sos/domain/safety_settings.dart';
import 'package:shield_app/features/sos/domain/trusted_contact.dart';
import 'package:shield_app/services/alert_gateway.dart';

/// In-memory stand-in for [SafetyRepository] so tests never touch SQLite.
class InMemorySafetyRepository extends SafetyRepository {
  InMemorySafetyRepository({
    List<TrustedContact> contacts = const [],
    List<IncidentLog> incidents = const [],
    List<SafetyCircle> circles = const [],
    SafetySettings? settings,
    this.checkInDeadline,
    this.journey,
  })  : contacts = [...contacts],
        incidents = [...incidents],
        circles = [...circles],
        settings = settings ?? SafetySettings.defaults();

  final List<TrustedContact> contacts;
  final List<IncidentLog> incidents;
  final List<SafetyCircle> circles;
  SafetySettings settings;
  DateTime? checkInDeadline;
  JourneyPlan? journey;
  int _nextId = 100;

  @override
  Future<List<TrustedContact>> getContacts() async => [...contacts];

  @override
  Future<TrustedContact> saveContact(TrustedContact contact) async {
    if (contact.id == null) {
      final saved = contact.copyWith(id: _nextId++);
      contacts.add(saved);
      return saved;
    }
    final index = contacts.indexWhere((item) => item.id == contact.id);
    if (index >= 0) {
      contacts[index] = contact;
    } else {
      contacts.add(contact);
    }
    return contact;
  }

  @override
  Future<void> deleteContact(int id) async {
    contacts.removeWhere((item) => item.id == id);
    for (var i = 0; i < circles.length; i++) {
      circles[i] = circles[i].copyWith(
        memberContactIds:
            circles[i].memberContactIds.where((m) => m != id).toList(),
      );
    }
  }

  @override
  Future<List<SafetyCircle>> getCircles() async => [...circles];

  @override
  Future<SafetyCircle> saveCircle(SafetyCircle circle) async {
    final saved = circle.id == null ? circle.copyWith(id: _nextId++) : circle;
    final index = circles.indexWhere((item) => item.id == saved.id);
    if (index >= 0) {
      circles[index] = saved;
    } else {
      circles.add(saved);
    }
    return saved;
  }

  @override
  Future<void> deleteCircle(int id) async {
    circles.removeWhere((item) => item.id == id);
  }

  @override
  Future<List<IncidentLog>> getIncidents() async => [...incidents];

  @override
  Future<void> saveIncident(IncidentLog incident) async {
    incidents.insert(0, incident);
  }

  @override
  Future<void> clearIncidentHistory() async => incidents.clear();

  @override
  Future<SafetySettings> getSettings() async => settings;

  @override
  Future<void> saveSettings(SafetySettings settings) async {
    this.settings = settings;
  }

  @override
  Future<DateTime?> getActiveCheckInDeadline() async => checkInDeadline;

  @override
  Future<bool> claimActiveCheckIn() async {
    final hadDeadline = checkInDeadline != null;
    checkInDeadline = null;
    return hadDeadline;
  }

  @override
  Future<void> saveActiveCheckInDeadline(DateTime? deadline) async {
    checkInDeadline = deadline;
  }

  @override
  Future<JourneyPlan?> getActiveJourney() async => journey;

  @override
  Future<void> saveActiveJourney(JourneyPlan? journey) async {
    this.journey = journey;
  }

  @override
  Future<void> deleteAllSafetyData() async {
    contacts.clear();
    incidents.clear();
    circles.clear();
    settings = SafetySettings.defaults();
    checkInDeadline = null;
    journey = null;
  }
}

/// Records texts and calls instead of sending them.
class FakeAlertGateway extends AlertGateway {
  FakeAlertGateway({
    this.canSendSms = true,
    this.failingNumbers = const {},
    this.callFails = false,
  });

  @override
  final bool canSendSms;
  final Set<String> failingNumbers;
  final bool callFails;

  final List<({String number, String message})> sentSms = [];
  final List<String> calls = [];
  String location = 'Maps: https://maps.google.com/?q=19.07,72.87';

  @override
  Future<void> sendSms({
    required String number,
    required String message,
  }) async {
    if (failingNumbers.contains(number)) {
      throw Exception('SMS failed');
    }
    sentSms.add((number: number, message: message));
  }

  @override
  Future<void> placeCall(String number) async {
    if (callFails) {
      throw Exception('Call failed');
    }
    calls.add(number);
  }

  @override
  Future<String> resolveLocationText() async => location;
}

/// Answers the app's Android platform channels so tests run on the host VM.
/// Returns the list of method calls made on the shortcuts channel.
List<MethodCall> mockPlatformChannels() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlutterSecureStorage.setMockInitialValues({});
  final shortcutCalls = <MethodCall>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    const MethodChannel('shield.emergency.shortcuts'),
    (call) async {
      shortcutCalls.add(call);
      return null;
    },
  );
  return shortcutCalls;
}
