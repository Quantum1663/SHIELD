/// A named group of trusted contacts (family, hostel, campus, workplace...)
/// that decides who receives which kind of alert.
class SafetyCircle {
  const SafetyCircle({
    this.id,
    required this.name,
    required this.memberContactIds,
    required this.useForFullPanic,
    required this.useForAlertFamily,
    required this.useForJourneyUpdates,
  });

  final int? id;
  final String name;
  final List<int> memberContactIds;
  final bool useForFullPanic;
  final bool useForAlertFamily;
  final bool useForJourneyUpdates;

  bool usedFor(AlertKind kind) => switch (kind) {
        AlertKind.fullPanic => useForFullPanic,
        AlertKind.alertFamily => useForAlertFamily,
        AlertKind.journeyUpdate => useForJourneyUpdates,
      };

  SafetyCircle copyWith({
    int? id,
    String? name,
    List<int>? memberContactIds,
    bool? useForFullPanic,
    bool? useForAlertFamily,
    bool? useForJourneyUpdates,
  }) {
    return SafetyCircle(
      id: id ?? this.id,
      name: name ?? this.name,
      memberContactIds: memberContactIds ?? this.memberContactIds,
      useForFullPanic: useForFullPanic ?? this.useForFullPanic,
      useForAlertFamily: useForAlertFamily ?? this.useForAlertFamily,
      useForJourneyUpdates: useForJourneyUpdates ?? this.useForJourneyUpdates,
    );
  }

  /// Row for the `safety_circles` table. Members live in `circle_members`.
  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'use_full_panic': useForFullPanic ? 1 : 0,
      'use_alert_family': useForAlertFamily ? 1 : 0,
      'use_journey': useForJourneyUpdates ? 1 : 0,
    };
  }

  factory SafetyCircle.fromMap(
    Map<String, Object?> map, {
    List<int> memberContactIds = const [],
  }) {
    return SafetyCircle(
      id: map['id'] as int?,
      name: map['name'] as String? ?? '',
      memberContactIds: memberContactIds,
      useForFullPanic: (map['use_full_panic'] as int? ?? 0) == 1,
      useForAlertFamily: (map['use_alert_family'] as int? ?? 0) == 1,
      useForJourneyUpdates: (map['use_journey'] as int? ?? 0) == 1,
    );
  }
}

/// The three kinds of outgoing alert that can be routed to circles.
enum AlertKind {
  fullPanic('Full Panic'),
  alertFamily('Alert Family'),
  journeyUpdate('Journey updates');

  const AlertKind(this.label);

  final String label;
}
