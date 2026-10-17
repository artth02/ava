/// Wires the pilot profile (`lib/game/domain/profile/`,
/// `lib/game/data/profile/`) into the app.
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../game/data/profile/drift_pilot_profile_repository.dart';
import '../../game/data/profile/drift_profile_catalog.dart';
import '../../game/data/profile/pilot_database.dart';
import '../../game/domain/profile/pilot_profile.dart';
import '../../game/domain/profile/profile_catalog.dart';
import '../../game/domain/profile/profile_questions.dart';
import '../../game/domain/usecases/learn_from_pilot.dart';
import 'lore_providers.dart';

/// `<app-support>/pilot/pilot.sqlite`: what the pilot told A.V.A about their
/// ships, cargo and blueprints. Kept across updates (migrated, never
/// rebuilt); the uninstaller asks before deleting it.
final pilotDbProvider = FutureProvider<PilotDatabase>((ref) async {
  final dir = (await getApplicationSupportDirectory()).path;
  final file = File(p.join(dir, 'pilot', 'pilot.sqlite'));
  file.parent.createSync(recursive: true);
  final db = PilotDatabase(NativeDatabase(file));
  ref.onDispose(db.close);
  return db;
});

final pilotProfileRepositoryProvider = FutureProvider<PilotProfileRepository>(
  (ref) async => DriftPilotProfileRepository(await ref.watch(pilotDbProvider.future)),
);

/// The pilot's profile, live: every learned fact and undo shows at once.
final pilotSnapshotProvider = StreamProvider<PilotSnapshot>((ref) async* {
  final repo = await ref.watch(pilotProfileRepositoryProvider.future);
  yield* repo.watch();
});

/// Every recorded change, newest first (the chat's Undo buttons, the
/// Hangar's History).
final profileHistoryProvider = StreamProvider<List<ProfileChange>>((ref) async* {
  final repo = await ref.watch(pilotProfileRepositoryProvider.future);
  yield* repo.watchHistory();
});

/// Null without an installed corpus: names can't be resolved to parts,
/// ports or blueprints.
final profileCatalogProvider = FutureProvider<ProfileCatalog?>((ref) async {
  final db = await ref.watch(universeDbProvider.future);
  return db == null ? null : DriftProfileCatalog(db);
});

final learnFromPilotProvider = FutureProvider<LearnFromPilot>((ref) async => LearnFromPilot(
      repository: await ref.watch(pilotProfileRepositoryProvider.future),
      catalog: await ref.watch(profileCatalogProvider.future),
    ));

final profileQuestionsProvider = FutureProvider<ProfileQuestions?>((ref) async {
  final catalog = await ref.watch(profileCatalogProvider.future);
  return catalog == null ? null : ProfileQuestions(catalog);
});
