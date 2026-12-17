import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

import '../packages/simulation_core/test/support/career_season_fixtures.dart';

void main() {
  test(
    'PLAYTEST-FIX-01: controller recovers stuck post-entry career with failing seed and simulates rounds 1-2',
    () async {
      final cleared = clearOffseason(
        preFreeAgencyOffseason(seed: 4, situation: FranchiseSituation.tanking),
      );
      final stuck = const RegularSeasonEntryService().start(cleared);

      final storage = InMemoryGmCareerStorage({
        'default': GmCareerCodec.encode(stuck),
      });
      final controller = GmCareerController(storage: storage);
      await controller.loadCareer();
      expect(controller.career?.phase, CareerPhase.regularSeason);
      expect(controller.career?.regularSeasonState?.schedule, isNull);
      final financesBefore = controller.career!.finances.toJson();
      final rotationBefore = controller.career!.userRotation.toJson();
      final rightsBefore = controller.career!.unsignedDraftRights.length;

      await controller.generateRegularSeasonSchedule();
      expect(controller.career?.regularSeasonState?.schedule, isNotNull);
      expect(controller.career!.finances.toJson(), financesBefore);
      expect(controller.career!.userRotation.toJson(), rotationBefore);
      expect(controller.career!.unsignedDraftRights.length, rightsBefore);

      await controller.simulateNextRegularSeasonRound(
        expectedRoundNumber: 1,
        confirmed: true,
      );
      expect(controller.career!.regularSeasonState!.gameResults.length, 15);

      // Reload from storage and continue into Round 2.
      final reloadedController = GmCareerController(storage: storage);
      await reloadedController.loadCareer();
      expect(
        reloadedController.career!.regularSeasonState!.gameResults.length,
        15,
      );
      await reloadedController.simulateNextRegularSeasonRound(
        expectedRoundNumber: 2,
        confirmed: true,
      );
      expect(
        reloadedController.career!.regularSeasonState!.gameResults.length,
        30,
      );
    },
  );

  test(
    'PLAYTEST-FIX-01: failed schedule generation in prepareAndStartSeason does not persist a partial regular-season transition',
    () async {
      final cleared = clearOffseason(
        preFreeAgencyOffseason(
          seed: 20261028,
          situation: FranchiseSituation.tanking,
        ),
      );
      final storage = InMemoryGmCareerStorage({
        'default': GmCareerCodec.encode(cleared),
      });
      final failingController = GmCareerController(
        storage: storage,
        regularSeasonScheduleWorker: (_) =>
            throw StateError('Injected schedule failure'),
      );
      await failingController.loadCareer();
      final financesBefore = failingController.career!.finances.toJson();

      await expectLater(
        failingController.prepareAndStartSeason(confirmed: true),
        throwsA(isA<StateError>()),
      );

      // Verify persisted save was NOT partially advanced to regularSeason.
      final persisted = GmCareerCodec.decode((await storage.read())!);
      expect(persisted.phase, CareerPhase.openingOffseason);
      expect(persisted.regularSeasonState, isNull);
      expect(persisted.finances.toJson(), financesBefore);
    },
  );
}
