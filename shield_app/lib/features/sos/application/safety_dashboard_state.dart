import '../domain/incident_log.dart';
import '../domain/journey_plan.dart';
import '../domain/safety_circle.dart';
import '../domain/safety_settings.dart';
import '../domain/trusted_contact.dart';

enum SafetyMode {
  idle,
  silent,
  fullPanic,
  checkIn,
}

class SafetyDashboardState {
  const SafetyDashboardState({
    required this.contacts,
    required this.incidents,
    required this.settings,
    required this.activeMode,
    required this.isPerformingAction,
    required this.statusMessage,
    required this.checkInDeadline,
    required this.activeJourney,
    this.circles = const [],
    this.lastLiveUpdateAt,
  });

  final List<TrustedContact> contacts;
  final List<IncidentLog> incidents;
  final SafetySettings settings;
  final SafetyMode activeMode;
  final bool isPerformingAction;
  final String? statusMessage;
  final DateTime? checkInDeadline;
  final JourneyPlan? activeJourney;
  final List<SafetyCircle> circles;

  /// When the last live location text went out during Get Home Safe.
  final DateTime? lastLiveUpdateAt;

  factory SafetyDashboardState.initial() {
    return SafetyDashboardState(
      contacts: const [],
      incidents: const [],
      settings: SafetySettings.defaults(),
      activeMode: SafetyMode.idle,
      isPerformingAction: false,
      statusMessage: null,
      checkInDeadline: null,
      activeJourney: null,
    );
  }

  SafetyDashboardState copyWith({
    List<TrustedContact>? contacts,
    List<IncidentLog>? incidents,
    SafetySettings? settings,
    SafetyMode? activeMode,
    bool? isPerformingAction,
    String? statusMessage,
    bool clearStatusMessage = false,
    DateTime? checkInDeadline,
    bool clearCheckIn = false,
    JourneyPlan? activeJourney,
    bool clearActiveJourney = false,
    List<SafetyCircle>? circles,
    DateTime? lastLiveUpdateAt,
    bool clearLastLiveUpdate = false,
  }) {
    return SafetyDashboardState(
      contacts: contacts ?? this.contacts,
      incidents: incidents ?? this.incidents,
      settings: settings ?? this.settings,
      activeMode: activeMode ?? this.activeMode,
      isPerformingAction: isPerformingAction ?? this.isPerformingAction,
      statusMessage:
          clearStatusMessage ? null : statusMessage ?? this.statusMessage,
      checkInDeadline:
          clearCheckIn ? null : checkInDeadline ?? this.checkInDeadline,
      activeJourney:
          clearActiveJourney ? null : activeJourney ?? this.activeJourney,
      circles: circles ?? this.circles,
      lastLiveUpdateAt: clearLastLiveUpdate
          ? null
          : lastLiveUpdateAt ?? this.lastLiveUpdateAt,
    );
  }
}
