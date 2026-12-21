import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shield_app/features/sos/data/safety_repository.dart';
import 'package:shield_app/features/sos/domain/incident_log.dart';
import 'package:shield_app/features/sos/domain/journey_plan.dart';
import 'package:shield_app/features/sos/domain/safety_settings.dart';
import 'package:shield_app/features/sos/domain/trusted_contact.dart';

/// In-memory stand-in for [SafetyRepository] so tests never touch SQLite.
class InMemorySafetyRepository extends SafetyRepository {
  InMemorySafetyRepository({
    List<TrustedContact> contacts = const [],
    List<IncidentLog> incidents = const [],
    SafetySettings? settings,
    this.checkInDeadline,
    this.journey,
  })  : contacts = [...contacts],
        incidents = [...incidents],
        settings = settings ?? SafetySettings.defaults();

  final List<TrustedContact> contacts;
  final List<IncidentLog> incidents;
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
    settings = SafetySettings.defaults();
    checkInDeadline = null;
    journey = null;
  }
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
