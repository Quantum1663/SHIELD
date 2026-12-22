import 'safety_circle.dart';
import 'trusted_contact.dart';

/// Who receives an alert, and who is expected to call back first.
class AlertAudience {
  const AlertAudience({
    required this.kind,
    required this.recipients,
    required this.circleNames,
    required this.usesAllContacts,
  });

  final AlertKind kind;

  /// SMS recipients in response order (priority, then the order they were added).
  final List<TrustedContact> recipients;

  /// Names of the circles that selected these recipients.
  final List<String> circleNames;

  /// True when no circle is set up for [kind], so every contact is alerted.
  final bool usesAllContacts;

  bool get isEmpty => recipients.isEmpty;

  /// The person who should call first: the highest-priority recipient marked
  /// "prefers call", otherwise simply the highest-priority recipient.
  TrustedContact? get firstCaller {
    for (final contact in recipients) {
      if (contact.prefersCall) {
        return contact;
      }
    }
    return recipients.isEmpty ? null : recipients.first;
  }

  /// Everyone after the first caller, in the order they should escalate.
  List<TrustedContact> get backups {
    final first = firstCaller;
    return recipients.where((contact) => contact.id != first?.id).toList();
  }
}

/// Picks the recipients for [kind].
///
/// If at least one circle is enabled for [kind], only members of those
/// circles are alerted (each person once, even if they are in several
/// circles). If no circle covers [kind], every trusted contact is alerted, so
/// the app behaves exactly as it did before circles existed.
AlertAudience resolveAudience({
  required AlertKind kind,
  required List<TrustedContact> contacts,
  required List<SafetyCircle> circles,
}) {
  final activeCircles = circles
      .where((circle) =>
          circle.usedFor(kind) && circle.memberContactIds.isNotEmpty)
      .toList();

  if (activeCircles.isEmpty) {
    return AlertAudience(
      kind: kind,
      recipients: _sorted(contacts),
      circleNames: const [],
      usesAllContacts: true,
    );
  }

  final memberIds = <int>{
    for (final circle in activeCircles) ...circle.memberContactIds,
  };
  final recipients =
      contacts.where((contact) => memberIds.contains(contact.id)).toList();

  return AlertAudience(
    kind: kind,
    recipients: _sorted(recipients),
    circleNames: [for (final circle in activeCircles) circle.name],
    usesAllContacts: false,
  );
}

List<TrustedContact> _sorted(List<TrustedContact> contacts) {
  final indexed = contacts.asMap().entries.toList()
    ..sort((a, b) {
      final byPriority = a.value.priority.compareTo(b.value.priority);
      return byPriority != 0 ? byPriority : a.key.compareTo(b.key);
    });
  return [for (final entry in indexed) entry.value];
}
