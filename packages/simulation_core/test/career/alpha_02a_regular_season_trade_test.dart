import 'dart:convert';

import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:test/test.dart';

import '../support/career_season_fixtures.dart';

final _roundService = RegularSeasonRoundService();

PlayerTradeProposal _proposal(
  GmCareer career,
  Team first,
  Team second,
  Player outgoing,
  Player incoming,
) => PlayerTradeProposal(
  careerId: career.id,
  seasonYear: career.currentYear,
  expectedTradeCount: career.tradeHistory.length,
  firstTeam: first.id,
  secondTeam: second.id,
  fromFirst: [
    (
      playerId: outgoing.id,
      contractId: career.finances.contractForPlayer(outgoing.id)!.id,
    ),
  ],
  fromSecond: [
    (
      playerId: incoming.id,
      contractId: career.finances.contractForPlayer(incoming.id)!.id,
    ),
  ],
);

(GmCareer, PlayerTradeProposal) _legalTrade(GmCareer career) {
  final first = career.userTeam;
  for (final second in career.league.teams.where(
    (team) => team.id != first.id,
  )) {
    for (final outgoing in first.roster.standardPlayers) {
      for (final incoming in second.roster.standardPlayers) {
        final proposal = _proposal(career, first, second, outgoing, incoming);
        try {
          return (
            PlayerTradeService.buildCandidate(career, proposal),
            proposal,
          );
        } on PlayerTradeRejected catch (error) {
          if (error.reason == PlayerTradeRejection.invalidCareer) rethrow;
        }
      }
    }
  }
  throw StateError('No legal regular-season player exchange in fixture');
}

void main() {
  late GmCareer scheduled;
  setUpAll(() {
    scheduled = scheduledSeason(clearOffseason(preFreeAgencyOffseason()));
  });

  test(
    'window opens before round one even without schedule, and after each completed round',
    () {
      final preSchedule = const RegularSeasonEntryService().start(
        clearOffseason(preFreeAgencyOffseason()),
      );
      expect(preSchedule.regularSeasonState!.schedule, isNull);
      final preScheduleWindow = CareerTradeWindowPolicy.evaluate(preSchedule);
      expect(preScheduleWindow.isOpen, isTrue);
      expect(preScheduleWindow.completedRounds, 0);
      expect(preScheduleWindow.roundsRemaining, 55);
      final (preScheduleTraded, _) = _legalTrade(preSchedule);
      expect(
        preScheduleTraded.tradeHistory.last.phase,
        CareerPhase.regularSeason,
      );
      expect(preScheduleTraded.tradeHistory.last.completedRounds, 0);
      final withSchedule = const RegularSeasonScheduleService().generate(
        preScheduleTraded,
      );
      expect(withSchedule.regularSeasonState!.schedule, isNotNull);

      final beforeRoundOne = CareerTradeWindowPolicy.evaluate(scheduled);
      expect(beforeRoundOne.isOpen, isTrue);
      expect(beforeRoundOne.completedRounds, 0);
      expect(beforeRoundOne.roundsRemaining, 55);
      final (beforeRoundOneTrade, _) = _legalTrade(scheduled);
      expect(beforeRoundOneTrade.tradeHistory.last.completedRounds, 0);

      final afterRoundOne = _roundService.simulateNextRound(
        scheduled,
        expectedRoundNumber: 1,
      );
      final status = CareerTradeWindowPolicy.evaluate(afterRoundOne);
      expect(status.isOpen, isTrue);
      expect(status.completedRounds, 1);
      expect(status.roundsRemaining, 54);
      final (traded, _) = _legalTrade(afterRoundOne);
      expect(traded.tradeHistory.last.phase, CareerPhase.regularSeason);
      expect(traded.tradeHistory.last.completedRounds, 1);
      expect(traded.userRotation, same(scheduled.userRotation));

      final reloaded = GmCareerCodec.decode(GmCareerCodec.encode(traded));
      expect(reloaded.schemaVersion, 35);
      expect(reloaded.tradeHistory.last.completedRounds, 1);
      expect(reloaded.tradeHistory.last.phase, CareerPhase.regularSeason);
    },
  );
  test(
    'manual player targets require repair before departure, then succeed',
    () {
      final standardTeam = RegularSeasonGameAdapter.standardTeamFor(
        scheduled.userTeam,
      );
      final starters = CourtLineup.defaultFor(
        standardTeam,
      ).playerIds.map(PlayerId.new).toList();
      final manual = CareerRotationSettings.manual(
        starters: starters,
        preset: RotationPreset.balanced,
      );
      final manualCareer = scheduled.copyWith(userRotation: manual);
      final (_, proposal) = _legalTrade(scheduled);
      expect(
        () => PlayerTradeService.buildCandidate(manualCareer, proposal),
        throwsA(
          isA<PlayerTradeRejected>().having(
            (error) => error.reason,
            'reason',
            PlayerTradeRejection.manualRotationConflict,
          ),
        ),
      );

      // Explicit repair against a roster without the outgoing starter unblocks.
      final withoutStarter = Team(
        id: scheduled.userTeam.id,
        name: scheduled.userTeam.name,
        abbreviation: scheduled.userTeam.abbreviation,
        roster: Roster(
          scheduled.userTeam.players
              .where((p) => p.id != proposal.fromFirst.single.playerId)
              .toList(),
          categories: {
            for (final p in scheduled.userTeam.players)
              if (p.id != proposal.fromFirst.single.playerId)
                p.id.value: scheduled.userTeam.roster.categoryOf(p.id),
          },
        ),
      );
      final repair = CareerRotationService.proposeRepair(
        manual,
        RegularSeasonGameAdapter.standardTeamFor(withoutStarter),
      )!;
      expect(repair.isApplicable, isTrue);
      final repairedCareer = manualCareer.copyWith(
        userRotation: repair.settings,
      );
      final traded = PlayerTradeService.buildCandidate(
        repairedCareer,
        proposal,
      );
      expect(
        _roundService
            .simulateNextRound(traded, expectedRoundNumber: 1)
            .regularSeasonState!
            .completedRounds,
        1,
      );
    },
  );
  test('coach rotation resolves against the traded roster', () {
    const staff = StaffMarketService();
    final coached = staff.enableCoaching(preFreeAgencyOffseason());
    expect(coached.staff.employedHeadCoach(coached.userFranchiseId), isNotNull);
    final season = scheduledSeason(clearOffseason(coached));
    final (traded, _) = _legalTrade(season);
    final standardTeam = RegularSeasonGameAdapter.standardTeamFor(
      traded.userTeam,
    );
    final decision = CareerRotationService.decisionFor(traded, standardTeam);
    expect(decision.coach, isNotNull);
    expect(
      decision.lineup.playerIds.every(
        (id) => standardTeam.players.any((player) => player.id.value == id),
      ),
      isTrue,
    );
    expect(
      _roundService
          .simulateNextRound(traded, expectedRoundNumber: 1)
          .regularSeasonState!
          .completedRounds,
      1,
    );
  });

  test('round 55 is final window; round 56 start and completion close it', () {
    final through55 = completedRegularSeasonThrough(
      scheduled,
      completedRounds: 55,
    );
    final status = CareerTradeWindowPolicy.evaluate(through55);
    expect(status.isOpen, isTrue);
    expect(status.completedRounds, 55);
    expect(status.roundsRemaining, 0);

    final (traded, proposal) = _legalTrade(through55);
    final receipt = traded.tradeHistory.last;
    expect(receipt.phase, CareerPhase.regularSeason);
    expect(receipt.completedRounds, 55);
    expect(
      () => TradeRecord(
        seasonYear: receipt.seasonYear,
        sequence: receipt.sequence,
        phase: CareerPhase.regularSeason,
        completedRounds: 56,
        firstTeam: receipt.firstTeam,
        secondTeam: receipt.secondTeam,
        assets: receipt.assets,
        firstTeamImpact: receipt.firstTeamImpact,
      ),
      throwsFormatException,
    );
    final beforeRound56 = {
      for (final entry in traded.regularSeasonState!.gameResults.entries)
        entry.key: entry.value.toJson(),
    };

    expect(
      CareerTradeWindowPolicy.evaluate(traded, commandInProgress: true).reason,
      TradeWindowClosureReason.commandInProgress,
    );
    expect(
      () => PlayerTradeService.buildCandidate(
        traded,
        proposal,
        commandInProgress: true,
      ),
      throwsA(
        isA<PlayerTradeRejected>().having(
          (error) => error.reason,
          'reason',
          PlayerTradeRejection.windowClosed,
        ),
      ),
    );

    final afterRound56 = _roundService.simulateNextRound(
      traded,
      expectedRoundNumber: 56,
    );
    expect(CareerTradeWindowPolicy.evaluate(afterRound56).isOpen, isFalse);
    expect(
      CareerTradeWindowPolicy.evaluate(afterRound56).reason,
      TradeWindowClosureReason.deadlinePassed,
    );
    for (final entry in beforeRound56.entries) {
      expect(
        afterRound56.regularSeasonState!.gameResults[entry.key]!.toJson(),
        entry.value,
      );
    }
    final closedProposal = PlayerTradeProposal(
      careerId: afterRound56.id,
      seasonYear: afterRound56.currentYear,
      expectedTradeCount: afterRound56.tradeHistory.length,
      firstTeam: afterRound56.userFranchiseId,
      secondTeam: afterRound56.league.teams
          .firstWhere((team) => team.id != afterRound56.userFranchiseId)
          .id,
    );
    expect(
      () => PlayerTradeService.buildCandidate(afterRound56, closedProposal),
      throwsA(
        isA<PlayerTradeRejected>().having(
          (error) => error.reason,
          'reason',
          PlayerTradeRejection.windowClosed,
        ),
      ),
    );

    final incomingId = proposal.fromSecond.single.playerId.value;
    final postTradeLines = [
      for (final entry in afterRound56.regularSeasonState!.gameResults.entries)
        if (afterRound56.regularSeasonState!.schedule!.allFixtures
                .firstWhere((fixture) => fixture.id == entry.key)
                .roundNumber ==
            56)
          entry.value.summary.playerLines[incomingId],
    ].whereType<SeasonPlayerGameLine>();
    expect(postTradeLines, isNotEmpty);
    expect(
      postTradeLines.every(
        (line) => line.teamId == traded.userFranchiseId.value,
      ),
      isTrue,
    );
  });

  test('offseason reopens; Play-In and playoffs remain closed', () {
    void expectTradeRejected(GmCareer career) {
      final proposal = PlayerTradeProposal(
        careerId: career.id,
        seasonYear: career.currentYear,
        expectedTradeCount: career.tradeHistory.length,
        firstTeam: career.userFranchiseId,
        secondTeam: career.league.teams
            .firstWhere((team) => team.id != career.userFranchiseId)
            .id,
        fromFirst: const [],
        fromSecond: const [],
      );
      expect(
        () => PlayerTradeService.buildCandidate(career, proposal),
        throwsA(
          isA<PlayerTradeRejected>().having(
            (error) => error.reason,
            'reason',
            PlayerTradeRejection.windowClosed,
          ),
        ),
      );
    }

    expect(
      CareerTradeWindowPolicy.evaluate(preFreeAgencyOffseason()).isOpen,
      isTrue,
    );
    final fullRegularSeason = completedRegularSeasonThrough(
      scheduled,
      completedRounds: 82,
    );
    final playIn = const PlayInEntryService().enter(fullRegularSeason);
    expect(CareerTradeWindowPolicy.evaluate(playIn).isOpen, isFalse);
    expectTradeRejected(playIn);
    var completedPlayIn = playIn;
    for (var game = 1; game <= 3; game++) {
      completedPlayIn = const PlayInGameService().simulateGame(
        completedPlayIn,
        expectedGameId:
            '${completedPlayIn.regularSeasonState!.seasonId}-playin-g$game',
      );
    }
    final playoffs = const PlayoffEntryService().enter(completedPlayIn);
    expect(CareerTradeWindowPolicy.evaluate(playoffs).isOpen, isFalse);
    expectTradeRejected(playoffs);
  });

  test('schema v30 strict validation and v28/v29 legacy migration', () {
    final offseason = preFreeAgencyOffseason();
    final (offseasonTraded, _) = _legalTrade(offseason);
    final v30Json =
        jsonDecode(GmCareerCodec.encode(offseasonTraded))
            as Map<String, dynamic>;
    final baseReceipt =
        (v30Json['tradeHistory'] as List<dynamic>).single
            as Map<String, dynamic>;

    // Legacy v28 and v29 receipts migrate as openingOffseason with null round.
    for (final legacyVersion in [28, 29]) {
      final legacyPayload = Map<String, dynamic>.of(v30Json)
        ..['schemaVersion'] = legacyVersion
        ..remove('futureDraftPicks')
        ..remove('autonomousTradeMarketCheckpoints')
        ..remove('incomingTradeOffers')
        ..remove('incomingTradeOfferCheckpoints')
        ..remove('developmentPolicyVersion')
        ..remove('developmentHistory')
        ..remove('extensionOfferLedger')
        ..remove('releaseLedger')
        ..remove('aiContractCheckpoints')
        ..['tradeHistory'] = [
          Map<String, dynamic>.of(baseReceipt)
            ..remove('phase')
            ..remove('completedRounds')
            ..remove('origin')
            ..remove('initiatingTeamId')
            ..remove('marketContext'),
        ];
      if (legacyVersion < 29) {
        legacyPayload.remove('emergencySettlement');
      }
      final migrated = GmCareerCodec.decode(jsonEncode(legacyPayload));
      expect(migrated.schemaVersion, 35);
      expect(migrated.tradeHistory.single.phase, CareerPhase.openingOffseason);
      expect(migrated.tradeHistory.single.completedRounds, isNull);

      // Legacy receipt must not already contain v30 context fields.
      final badLegacy = Map<String, dynamic>.of(v30Json)
        ..['schemaVersion'] = legacyVersion
        ..remove('futureDraftPicks')
        ..remove('autonomousTradeMarketCheckpoints')
        ..remove('incomingTradeOffers')
        ..remove('incomingTradeOfferCheckpoints')
        ..remove('developmentPolicyVersion')
        ..remove('developmentHistory')
        ..remove('extensionOfferLedger')
        ..remove('releaseLedger')
        ..remove('aiContractCheckpoints')
        ..['tradeHistory'] = [
          Map<String, dynamic>.of(baseReceipt)
            ..remove('origin')
            ..remove('initiatingTeamId')
            ..remove('marketContext'),
        ];
      if (legacyVersion < 29) {
        badLegacy.remove('emergencySettlement');
      }
      expect(
        () => GmCareerCodec.decode(jsonEncode(badLegacy)),
        throwsFormatException,
      );
    }

    // Impossible phases and invalid phase/round pairs in v30.
    for (final badReceipt in [
      Map<String, dynamic>.of(baseReceipt)..['phase'] = 'playIn',
      Map<String, dynamic>.of(baseReceipt)..['phase'] = 'playoffs',
      Map<String, dynamic>.of(baseReceipt)..['completedRounds'] = 0,
      Map<String, dynamic>.of(baseReceipt)
        ..['phase'] = 'regularSeason'
        ..['completedRounds'] = null,
      Map<String, dynamic>.of(baseReceipt)
        ..['phase'] = 'regularSeason'
        ..['completedRounds'] = 56,
    ]) {
      expect(
        () => TradeRecord.fromJson(badReceipt, schemaVersion: 30),
        throwsFormatException,
      );
    }

    // Future-dated receipt (year > currentYear, or round > completedRounds, or regularSeason receipt in openingOffseason).
    final futureYear = Map<String, dynamic>.of(v30Json)
      ..['tradeHistory'] = [
        Map<String, dynamic>.of(baseReceipt)
          ..['seasonYear'] = offseasonTraded.currentYear + 1
          ..['id'] = 'trade-${offseasonTraded.currentYear + 1}-1',
      ];
    expect(
      () => GmCareerCodec.decode(jsonEncode(futureYear)),
      throwsFormatException,
    );

    final regSeasonInOffseason = Map<String, dynamic>.of(v30Json)
      ..['tradeHistory'] = [
        Map<String, dynamic>.of(baseReceipt)
          ..['phase'] = 'regularSeason'
          ..['completedRounds'] = 0,
      ];
    expect(
      () => GmCareerCodec.decode(jsonEncode(regSeasonInOffseason)),
      throwsFormatException,
    );

    final (regTraded, _) = _legalTrade(scheduled);
    final regJson =
        jsonDecode(GmCareerCodec.encode(regTraded)) as Map<String, dynamic>;
    final regReceipt =
        (regJson['tradeHistory'] as List<dynamic>).single
            as Map<String, dynamic>;
    final futureRound = Map<String, dynamic>.of(regJson)
      ..['tradeHistory'] = [
        Map<String, dynamic>.of(regReceipt)..['completedRounds'] = 1,
      ];
    expect(
      () => GmCareerCodec.decode(jsonEncode(futureRound)),
      throwsFormatException,
    );

    // Non-canonical ordering: offseason after regularSeason in same year.
    final outOfOrder = Map<String, dynamic>.of(regJson)
      ..['tradeHistory'] = [
        regReceipt,
        Map<String, dynamic>.of(baseReceipt)
          ..['sequence'] = 2
          ..['id'] = 'trade-${regTraded.currentYear}-2',
      ];
    expect(
      () => GmCareerCodec.decode(jsonEncode(outOfOrder)),
      throwsFormatException,
    );
  });
}
