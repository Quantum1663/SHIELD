import 'package:flutter_test/flutter_test.dart';
import 'package:shield_app/features/sos/domain/alert_routing.dart';
import 'package:shield_app/features/sos/domain/safety_circle.dart';
import 'package:shield_app/features/sos/domain/trusted_contact.dart';

TrustedContact contact(int id, String name, int priority,
    {bool prefersCall = false}) {
  return TrustedContact(
    id: id,
    name: name,
    phone: '90000000$id',
    relationship: 'Friend',
    priority: priority,
    prefersCall: prefersCall,
  );
}

SafetyCircle circle(
  String name,
  List<int> members, {
  bool panic = false,
  bool family = false,
  bool journey = false,
}) {
  return SafetyCircle(
    id: name.hashCode,
    name: name,
    memberContactIds: members,
    useForFullPanic: panic,
    useForAlertFamily: family,
    useForJourneyUpdates: journey,
  );
}

void main() {
  final mom = contact(1, 'Mom', 1, prefersCall: true);
  final riya = contact(2, 'Riya', 2);
  final warden = contact(3, 'Warden', 3);
  final dad = contact(4, 'Dad', 1);
  final contacts = [riya, mom, warden, dad];

  test('with no circles every contact is alerted, in priority order', () {
    final audience = resolveAudience(
      kind: AlertKind.fullPanic,
      contacts: contacts,
      circles: const [],
    );

    expect(audience.usesAllContacts, isTrue);
    expect(audience.recipients.map((c) => c.name),
        ['Mom', 'Dad', 'Riya', 'Warden']);
  });

  test('only members of circles enabled for the alert type are alerted', () {
    final circles = [
      circle('Family', [1, 4], panic: true, family: true),
      circle('Hostel', [3], journey: true),
    ];

    final panic = resolveAudience(
        kind: AlertKind.fullPanic, contacts: contacts, circles: circles);
    final journey = resolveAudience(
        kind: AlertKind.journeyUpdate, contacts: contacts, circles: circles);

    expect(panic.usesAllContacts, isFalse);
    expect(panic.circleNames, ['Family']);
    expect(panic.recipients.map((c) => c.name), ['Mom', 'Dad']);
    expect(journey.recipients.map((c) => c.name), ['Warden']);
  });

  test('a contact in several active circles is alerted once', () {
    final circles = [
      circle('Family', [1, 2], family: true),
      circle('Campus', [2, 3], family: true),
    ];

    final audience = resolveAudience(
        kind: AlertKind.alertFamily, contacts: contacts, circles: circles);

    expect(audience.recipients.map((c) => c.id), [1, 2, 3]);
    expect(audience.circleNames, ['Family', 'Campus']);
  });

  test('a circle with no members falls back to everyone', () {
    final audience = resolveAudience(
      kind: AlertKind.fullPanic,
      contacts: contacts,
      circles: [circle('Empty', const [], panic: true)],
    );

    expect(audience.usesAllContacts, isTrue);
    expect(audience.recipients, hasLength(4));
  });

  test('first caller is the top "prefers call" contact, others back up', () {
    final audience = resolveAudience(
      kind: AlertKind.fullPanic,
      contacts: contacts,
      circles: const [],
    );

    expect(audience.firstCaller?.name, 'Mom');
    expect(audience.backups.map((c) => c.name), ['Dad', 'Riya', 'Warden']);
  });

  test('first caller falls back to highest priority when nobody prefers call',
      () {
    final audience = resolveAudience(
      kind: AlertKind.alertFamily,
      contacts: [riya, warden],
      circles: const [],
    );

    expect(audience.firstCaller?.name, 'Riya');
  });

  test('empty contact list gives an empty audience', () {
    final audience = resolveAudience(
      kind: AlertKind.alertFamily,
      contacts: const [],
      circles: const [],
    );

    expect(audience.isEmpty, isTrue);
    expect(audience.firstCaller, isNull);
  });

  test('SafetyCircle round-trips through its table row', () {
    final original = circle('Family', [1, 4], panic: true, journey: true);
    final restored =
        SafetyCircle.fromMap(original.toMap(), memberContactIds: [1, 4]);

    expect(restored.name, 'Family');
    expect(restored.useForFullPanic, isTrue);
    expect(restored.useForAlertFamily, isFalse);
    expect(restored.useForJourneyUpdates, isTrue);
    expect(restored.memberContactIds, [1, 4]);
  });
}
