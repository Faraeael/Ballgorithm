import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

import '../packages/simulation_core/test/support/career_season_fixtures.dart';
import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_storage.dart';

final class _Storage extends InMemoryGmCareerStorage {
  _Storage(String initial) : super({'default': initial});

  int writes = 0;
  bool fail = false;
  bool persistBeforeFailure = false;

  @override
  Future<void> write(String data, {String slot = 'default'}) async {
    writes++;
    if (!fail || persistBeforeFailure) await super.write(data, slot: slot);
    if (fail) throw StateError('write failed');
  }
}

GmCareer _careerWithIncomingOffers() {
  final scheduled = scheduledSeason(
    clearOffseason(
      preFreeAgencyOffseason(
        seed: 20261028,
        situation: FranchiseSituation.tanking,
      ),
    ),
  );
  final atRound10 = completedRegularSeasonThrough(
    scheduled,
    completedRounds: 10,
  );
  final afterAiMarket =
      AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
        atRound10,
        maxTransactionsPerMarket: 0,
      ).career;
  return IncomingTradeOfferCoordinator.processCompletedRound(
    afterAiMarket,
  ).career;
}

void main() {
  late String initial;
  late String offerId;

  setUpAll(() {
    final career = _careerWithIncomingOffers();
    initial = GmCareerCodec.encode(career);
    offerId = career.incomingTradeOffers.first.id;
  });

  Future<(GmCareerController, _Storage)> open() async {
    final storage = _Storage(initial);
    final controller = GmCareerController(storage: storage);
    await controller.loadCareer();
    addTearDown(controller.dispose);
    return (controller, storage);
  }

  test('accept saves receipt and offer status in one write', () async {
    final (controller, storage) = await open();
    await controller.acceptIncomingTradeOffer(offerId);
    expect(storage.writes, 1);
    expect(
      controller.career!.incomingTradeOffers
          .singleWhere((offer) => offer.id == offerId)
          .status,
      IncomingTradeOfferStatus.accepted,
    );
    expect(controller.career!.tradeHistory, hasLength(1));
    final persisted = GmCareerCodec.decode((await storage.read())!);
    expect(
      GmCareerCodec.encode(persisted),
      GmCareerCodec.encode(controller.career!),
    );
    await expectLater(
      controller.acceptIncomingTradeOffer(offerId),
      throwsA(isA<StateError>()),
    );
    expect(storage.writes, 1);
  });

  test('decline persists without transaction receipt', () async {
    final (controller, storage) = await open();
    await controller.declineIncomingTradeOffer(offerId);
    expect(storage.writes, 1);
    expect(controller.career!.tradeHistory, isEmpty);
    expect(
      controller.career!.incomingTradeOffers
          .singleWhere((offer) => offer.id == offerId)
          .status,
      IncomingTradeOfferStatus.declined,
    );
    expect(GmCareerCodec.decode((await storage.read())!).tradeHistory, isEmpty);
  });

  for (final persistBeforeFailure in [false, true]) {
    test(
      'failed accept save requires reload ($persistBeforeFailure)',
      () async {
        final (controller, storage) = await open();
        final before = controller.career;
        storage.fail = true;
        storage.persistBeforeFailure = persistBeforeFailure;
        await expectLater(
          controller.acceptIncomingTradeOffer(offerId),
          throwsA(isA<StateError>()),
        );
        expect(identical(controller.career, before), isTrue);
        expect(controller.draftRecoveryRequired, isTrue);
        await expectLater(
          controller.declineIncomingTradeOffer(offerId),
          throwsA(isA<StateError>()),
        );
        expect(storage.writes, 1);
        storage.fail = false;
        await controller.loadCareer();
        expect(controller.draftRecoveryRequired, isFalse);
        final recoveredOffer = controller.career!.incomingTradeOffers
            .singleWhere((offer) => offer.id == offerId);
        expect(
          recoveredOffer.status,
          persistBeforeFailure
              ? IncomingTradeOfferStatus.accepted
              : IncomingTradeOfferStatus.pending,
        );
        expect(
          controller.career!.tradeHistory.length,
          persistBeforeFailure ? 1 : 0,
        );
      },
    );
  }
}
