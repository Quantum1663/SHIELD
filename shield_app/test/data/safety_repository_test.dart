import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shield_app/core/storage/app_database.dart';
import 'package:shield_app/features/sos/data/safety_repository.dart';
import 'package:shield_app/features/sos/domain/safety_circle.dart';
import 'package:shield_app/features/sos/domain/safety_settings.dart';
import 'package:shield_app/features/sos/domain/trusted_contact.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Runs the real SQLite repository against an in-memory database.
void main() {
  late AppDatabase database;
  late SafetyRepository repository;

  setUpAll(sqfliteFfiInit);

  setUp(() {
    database =
        AppDatabase.withFactory(databaseFactoryFfi, inMemoryDatabasePath);
    repository = SafetyRepository(database: database);
  });

  tearDown(() => database.close());

  Future<TrustedContact> addContact(String name, int priority) {
    return repository.saveContact(
      TrustedContact(
        name: name,
        phone: '9$priority$priority$priority',
        relationship: 'Friend',
        priority: priority,
        prefersCall: false,
      ),
    );
  }

  test('contacts come back ordered by priority', () async {
    await addContact('Backup', 2);
    await addContact('First', 1);

    final contacts = await repository.getContacts();
    expect(contacts.map((c) => c.name), ['First', 'Backup']);
  });

  test('settings persist, including live location interval', () async {
    await repository.saveSettings(
      SafetySettings.defaults().copyWith(liveLocationMinutes: 10),
    );

    final settings = await repository.getSettings();
    expect(settings.liveLocationMinutes, 10);
  });

  test('saves, updates and deletes a circle with its members', () async {
    final mom = await addContact('Mom', 1);
    final riya = await addContact('Riya', 2);

    final saved = await repository.saveCircle(
      SafetyCircle(
        name: 'Family',
        memberContactIds: [mom.id!, riya.id!],
        useForFullPanic: true,
        useForAlertFamily: true,
        useForJourneyUpdates: false,
      ),
    );
    expect(saved.id, isNotNull);

    await repository.saveCircle(
      saved.copyWith(memberContactIds: [mom.id!], useForJourneyUpdates: true),
    );
    final circles = await repository.getCircles();
    expect(circles, hasLength(1));
    expect(circles.single.memberContactIds, [mom.id]);
    expect(circles.single.useForJourneyUpdates, isTrue);

    await repository.deleteCircle(saved.id!);
    expect(await repository.getCircles(), isEmpty);
  });

  test('deleting a contact removes it from every circle', () async {
    final mom = await addContact('Mom', 1);
    final riya = await addContact('Riya', 2);
    await repository.saveCircle(
      SafetyCircle(
        name: 'Family',
        memberContactIds: [mom.id!, riya.id!],
        useForFullPanic: true,
        useForAlertFamily: false,
        useForJourneyUpdates: false,
      ),
    );

    await repository.deleteContact(riya.id!);

    final circle = (await repository.getCircles()).single;
    expect(circle.memberContactIds, [mom.id]);
  });

  test('deleteAllSafetyData clears circles too', () async {
    final mom = await addContact('Mom', 1);
    await repository.saveCircle(
      SafetyCircle(
        name: 'Family',
        memberContactIds: [mom.id!],
        useForFullPanic: true,
        useForAlertFamily: true,
        useForJourneyUpdates: true,
      ),
    );

    await repository.deleteAllSafetyData();

    expect(await repository.getCircles(), isEmpty);
    expect(await repository.getContacts(), isEmpty);
  });

  test('upgrading a version 1 database adds the circle tables', () async {
    final factory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('shield_db');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/shield_app.db';
    final v1 = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) => AppDatabase.createCoreTables(db),
      ),
    );
    await v1.insert('trusted_contacts', {
      'name': 'Mom',
      'phone': '9000',
      'relationship': 'Mother',
      'priority': 1,
      'prefers_call': 1,
    });
    await v1.close();

    final upgraded = AppDatabase.withFactory(factory, path);
    final repo = SafetyRepository(database: upgraded);

    expect((await repo.getContacts()).single.name, 'Mom');
    expect(await repo.getCircles(), isEmpty);
    expect((await upgraded.database).getVersion(), completion(2));

    await upgraded.close();
  });
}
