import 'dart:convert';

import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:test/test.dart';

import '../support/career_season_fixtures.dart';

GmCareer _marketCareer({
  required int seed,
  required FranchiseSituation situation,
  int completedRounds = 10,
}) {
  final opening = preFreeAgencyOffseason(seed: seed, situation: situation);
  final scheduled = scheduledSeason(clearOffseason(opening));
  return completedRegularSeasonThrough(
    scheduled,
    completedRounds: completedRounds,
  );
}

AutonomousTradeCandidateGenerationResult _generate(GmCareer career) =>
    AutonomousTradeCandidateGenerator.generate(
      career: career,
      market: AutonomousTradeMarketContext(
        seasonYear: career.currentYear,
        completedRound: career.regularSeasonState!.completedRounds,
      ),
      assessments: TradeFranchiseAssessmentService.assessLeague(career),
      budget: const AutonomousTradeCandidateBudget(),
    );

Map<String, Object?> _playerSummary(
  GmCareer career,
  PlayerId playerId,
  String contractId,
) {
  final player = career.league.teams
      .expand((team) => team.players)
      .firstWhere((entry) => entry.id == playerId);
  final contract = career.finances.contractForPlayer(playerId);
  final schedule = contract == null
      ? null
      : career.finances.scheduleFor(contract.id);
  return {
    'id': playerId.value,
    'name': player.fullName,
    'age': career.careerProfiles.forPlayer(playerId)?.age,
    'position': player.position.shortName,
    'overall': player.attributes.overallRating,
    'contractId': contractId,
    'contractTeam': contract?.teamId.value,
    'salary': schedule?.salaryForYear(career.currentYear),
    'contractYears': contract?.durationYears,
  };
}

Map<String, Object?> _evaluationSummary(TradeValuationV2Result? result) {
  if (result == null) return const {};
  final value = result.valuation;
  return {
    'strategy': value.strategy.name,
    'accepted': value.accepted,
    'reason': value.reason.name,
    'score': value.score,
    'threshold': value.threshold,
    'basketball': value.basketball,
    'control': value.control,
    'finance': value.finance,
    'draft': value.draft,
  };
}

GmCareer _rosterSurplusCareer() {
  final opening = preFreeAgencyOffseason(
    seed: 41022,
    situation: FranchiseSituation.tanking,
  );
  final rebuilding =
      TradeFranchiseAssessmentService.assessLeague(opening)
          .where(
            (assessment) =>
                assessment.strategy == FranchiseTradeStrategy.rebuilding,
          )
          .toList()
        ..sort((a, b) => a.rosterOverall.compareTo(b.rosterOverall));
  final freeAgents = opening.freeAgentPool.entries.toList()
    ..sort(
      (a, b) => a.player.attributes.overallRating.compareTo(
        b.player.attributes.overallRating,
      ),
    );
  final acquired = const FreeAgentAcquisitionService().acquire(
    career: opening,
    teamId: rebuilding.first.teamId,
    freeAgentId: freeAgents.first.id,
    category: RosterCategory.standard,
    durationYears: 1,
    agreedFirstYearSalary: FinancialRules.minimumSalary,
  );
  return completedRegularSeasonThrough(
    scheduledSeason(clearOffseason(acquired)),
    completedRounds: 10,
  );
}

void main() {
  test('generated candidates receive independent v2 decisions', () {
    var acceptedCount = 0;
    var structuralChecks = 0;
    var valuationCalls = 0;
    final strategyPairs = <String, int>{};
    final outcomes = <String, int>{};
    final templateCounts = <String, int>{};
    final structuralRejections = <String, int>{};
    final valuationRejections = <String, int>{};
    final marketResults = <Map<String, Object?>>[];
    Map<String, Object?>? acceptedExample;
    Map<String, Object?>? rejectedExample;

    const cohorts = [
      (20261028, FranchiseSituation.tanking, 10),
      (20261030, FranchiseSituation.playIn, 20),
      (20261032, FranchiseSituation.playoff, 40),
      (20261031, FranchiseSituation.contender, 55),
    ];
    for (final (seed, situation, completedRounds) in cohorts) {
      final career = _marketCareer(
        seed: seed,
        situation: situation,
        completedRounds: completedRounds,
      );
      final beforeJson = GmCareerCodec.encode(career);
      final generation = _generate(career);
      final marketOutcomes = <String, int>{};
      var marketStructuralChecks = 0;
      var marketValuationCalls = 0;
      expect(generation.shortlist.length, lessThanOrEqualTo(12));
      expect(
        generation.shortlist.every(
          (candidate) =>
              candidate.initiatingTeamId != career.userFranchiseId &&
              candidate.counterpartyTeamId != career.userFranchiseId,
        ),
        isTrue,
      );
      final assessments = {
        for (final assessment in TradeFranchiseAssessmentService.assessLeague(
          career,
        ))
          assessment.teamId: assessment,
      };
      for (final candidate in generation.shortlist) {
        final decision = AutonomousTradeService.evaluate(career, candidate);
        structuralChecks += decision.structuralValidationCount;
        valuationCalls += decision.valuationInvocationCount;
        marketStructuralChecks += decision.structuralValidationCount;
        marketValuationCalls += decision.valuationInvocationCount;
        final structuralReason = decision.structuralRejection;
        if (structuralReason != null) {
          structuralRejections.update(
            structuralReason,
            (count) => count + 1,
            ifAbsent: () => 1,
          );
        }
        for (final evaluation in [
          decision.initiatingEvaluation,
          decision.counterpartyEvaluation,
        ]) {
          if (evaluation == null || evaluation.valuation.accepted) continue;
          final reason = evaluation.valuation.reason.name;
          valuationRejections.update(
            reason,
            (count) => count + 1,
            ifAbsent: () => 1,
          );
        }
        expect(decision.valuationVersion, 2);
        expect(decision.balancingRevision, 2);
        expect(decision.market, candidate.market);
        final pair =
            '${assessments[candidate.initiatingTeamId]!.strategy.name}:'
            '${assessments[candidate.counterpartyTeamId]!.strategy.name}';
        strategyPairs.update(pair, (count) => count + 1, ifAbsent: () => 1);
        templateCounts.update(
          candidate.template.name,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
        final outcome = !decision.structuralValidationPassed
            ? 'structuralRejected'
            : decision.initiatingEvaluation!.valuation.accepted
            ? decision.counterpartyEvaluation!.valuation.accepted
                  ? 'bothAccepted'
                  : 'initiatorOnlyAccepted'
            : decision.counterpartyEvaluation!.valuation.accepted
            ? 'counterpartyOnlyAccepted'
            : 'bothRejected';
        outcomes.update(outcome, (count) => count + 1, ifAbsent: () => 1);
        marketOutcomes.update(outcome, (count) => count + 1, ifAbsent: () => 1);
        if (rejectedExample == null && outcome == 'counterpartyOnlyAccepted') {
          final proposal = candidate.proposal;
          String futurePickKey(FutureDraftPickTradeAsset pick) =>
              '${pick.draftYear}:R${pick.round}:'
              'original=${pick.originalOwner.value}:'
              'current=${pick.expectedOwner.value}';
          rejectedExample = {
            'market': candidate.market.key,
            'initiator': candidate.initiatingTeamId.value,
            'counterparty': candidate.counterpartyTeamId.value,
            'initiatorStrategy':
                assessments[candidate.initiatingTeamId]!.strategy.name,
            'counterpartyStrategy':
                assessments[candidate.counterpartyTeamId]!.strategy.name,
            'source': candidate.source.name,
            'objective': candidate.managementObjective?.name,
            'template': candidate.template.name,
            'canonicalId': candidate.canonicalId,
            'firstTeam': proposal.firstTeam.value,
            'secondTeam': proposal.secondTeam.value,
            'assetsFromFirst': [
              for (final asset in proposal.fromFirst)
                {
                  'type': 'player',
                  ..._playerSummary(career, asset.playerId, asset.contractId),
                },
              for (final pick in proposal.futurePicksFromFirst)
                {'type': 'futurePick', 'identity': futurePickKey(pick)},
            ],
            'assetsFromSecond': [
              for (final asset in proposal.fromSecond)
                {
                  'type': 'player',
                  ..._playerSummary(career, asset.playerId, asset.contractId),
                },
              for (final pick in proposal.futurePicksFromSecond)
                {'type': 'futurePick', 'identity': futurePickKey(pick)},
            ],
            'initiatingEvaluation': _evaluationSummary(
              decision.initiatingEvaluation,
            ),
            'counterpartyEvaluation': _evaluationSummary(
              decision.counterpartyEvaluation,
            ),
          };
        }
        if (decision.structuralValidationPassed) {
          expect(decision.valuationInvocationCount, 2);
          expect(decision.initiatingEvaluation, isNotNull);
          expect(decision.counterpartyEvaluation, isNotNull);
        } else {
          expect(decision.valuationInvocationCount, 0);
          expect(decision.structuralRejection, isNotNull);
        }
        if (!decision.accepted) {
          expect(
            () => AutonomousTradeService.executeAccepted(
              career,
              candidate,
              decision,
            ),
            throwsA(isA<PlayerTradeRejected>()),
          );
          continue;
        }

        acceptedCount++;
        expect(decision.proposal, same(candidate.proposal));
        final updated = AutonomousTradeService.executeAccepted(
          career,
          candidate,
          decision,
        );
        expect(GmCareerCodec.encode(career), beforeJson);
        expect(updated.tradeHistory, hasLength(career.tradeHistory.length + 1));
        final receipt = updated.tradeHistory.last;
        expect(receipt.origin, TradeRecordOrigin.autonomous);
        expect(receipt.initiatingTeamId, candidate.initiatingTeamId);
        expect(receipt.marketContext, candidate.market);
        expect(
          {
            for (final team in updated.league.teams)
              ...team.players.map((p) => p.id),
          },
          {
            for (final team in career.league.teams)
              ...team.players.map((p) => p.id),
          },
        );
        expect(
          updated.finances.contracts.keys.toSet(),
          career.finances.contracts.keys.toSet(),
        );
        expect(
          updated.futureDraftPicks.picks.map((pick) => pick.logicalId).toSet(),
          career.futureDraftPicks.picks.map((pick) => pick.logicalId).toSet(),
        );
        expect(
          () => AutonomousTradeService.executeAccepted(
            updated,
            candidate,
            decision,
          ),
          throwsA(isA<PlayerTradeRejected>()),
        );
        acceptedExample ??= {
          'situation': situation.name,
          'initiator': candidate.initiatingTeamId.value,
          'counterparty': candidate.counterpartyTeamId.value,
          'template': candidate.template.name,
          'candidateId': candidate.canonicalId,
          'initiatorScore': decision.initiatingEvaluation!.valuation.score,
          'initiatorThreshold':
              decision.initiatingEvaluation!.valuation.threshold,
          'initiatorReason':
              decision.initiatingEvaluation!.valuation.reason.name,
          'counterpartyScore': decision.counterpartyEvaluation!.valuation.score,
          'counterpartyThreshold':
              decision.counterpartyEvaluation!.valuation.threshold,
          'counterpartyReason':
              decision.counterpartyEvaluation!.valuation.reason.name,
        };
      }
      marketResults.add({
        'seed': seed,
        'situation': situation.name,
        'market': 'season-${career.currentYear}-round-$completedRounds',
        'packagesGenerated': generation.diagnostics.packagesGenerated,
        'uniqueCandidates': generation.candidates.length,
        'shortlisted': generation.shortlist.length,
        'structuralChecks': marketStructuralChecks,
        'valuationCalls': marketValuationCalls,
        'outcomes': marketOutcomes,
      });
      expect(GmCareerCodec.encode(career), beforeJson);
    }

    final surplusCareer = _rosterSurplusCareer();
    final surplusBefore = GmCareerCodec.encode(surplusCareer);
    final surplusGeneration = _generate(surplusCareer);
    final surplusOutcomes = <String, int>{};
    var surplusStructuralChecks = 0;
    var surplusValuationCalls = 0;
    for (final candidate in surplusGeneration.shortlist) {
      final decision = AutonomousTradeService.evaluate(
        surplusCareer,
        candidate,
      );
      surplusStructuralChecks += decision.structuralValidationCount;
      surplusValuationCalls += decision.valuationInvocationCount;
      structuralChecks += decision.structuralValidationCount;
      valuationCalls += decision.valuationInvocationCount;
      if (decision.structuralRejection case final reason?) {
        structuralRejections.update(
          reason,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }
      for (final evaluation in [
        decision.initiatingEvaluation,
        decision.counterpartyEvaluation,
      ]) {
        if (evaluation == null || evaluation.valuation.accepted) continue;
        final reason = evaluation.valuation.reason.name;
        valuationRejections.update(
          reason,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }
      final outcome = !decision.structuralValidationPassed
          ? 'structuralRejected'
          : decision.initiatingEvaluation!.valuation.accepted
          ? decision.counterpartyEvaluation!.valuation.accepted
                ? 'bothAccepted'
                : 'initiatorOnlyAccepted'
          : decision.counterpartyEvaluation!.valuation.accepted
          ? 'counterpartyOnlyAccepted'
          : 'bothRejected';
      outcomes.update(outcome, (count) => count + 1, ifAbsent: () => 1);
      surplusOutcomes.update(outcome, (count) => count + 1, ifAbsent: () => 1);
      templateCounts.update(
        candidate.template.name,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
      if (!decision.accepted) continue;
      acceptedCount++;
      final updated = AutonomousTradeService.executeAccepted(
        surplusCareer,
        candidate,
        decision,
      );
      expect(GmCareerCodec.encode(surplusCareer), surplusBefore);
      expect(updated.tradeHistory.last.origin, TradeRecordOrigin.autonomous);
      acceptedExample ??= {
        'situation': 'controlledRosterSurplus',
        'initiator': candidate.initiatingTeamId.value,
        'counterparty': candidate.counterpartyTeamId.value,
        'template': candidate.template.name,
        'candidateId': candidate.canonicalId,
        'initiatorScore': decision.initiatingEvaluation!.valuation.score,
        'initiatorThreshold':
            decision.initiatingEvaluation!.valuation.threshold,
        'counterpartyScore': decision.counterpartyEvaluation!.valuation.score,
        'counterpartyThreshold':
            decision.counterpartyEvaluation!.valuation.threshold,
      };
    }
    marketResults.add({
      'seed': 'controlled-seed-41022',
      'situation': 'tankingRosterSurplus',
      'market': 'season-${surplusCareer.currentYear}-round-10',
      'packagesGenerated': surplusGeneration.diagnostics.packagesGenerated,
      'uniqueCandidates': surplusGeneration.candidates.length,
      'shortlisted': surplusGeneration.shortlist.length,
      'structuralChecks': surplusStructuralChecks,
      'valuationCalls': surplusValuationCalls,
      'outcomes': surplusOutcomes,
    });
    expect(GmCareerCodec.encode(surplusCareer), surplusBefore);

    final matrix = {
      'marketResults': marketResults,
      'strategyPairs': strategyPairs,
      'outcomes': outcomes,
      'templates': templateCounts,
      'structuralRejections': structuralRejections,
      'valuationRejections': valuationRejections,
      'structuralChecks': structuralChecks,
      'valuationCalls': valuationCalls,
      'acceptedCount': acceptedCount,
      'acceptedExample': acceptedExample,
      'rejectedExample': rejectedExample,
    };
    print('T03_CANDIDATE_MATRIX ${jsonEncode(matrix)}');
    expect(outcomes['counterpartyOnlyAccepted'], greaterThan(0));
    expect(outcomes['initiatorOnlyAccepted'], greaterThan(0));
    expect(outcomes['bothRejected'], greaterThan(0));
    expect(outcomes['structuralRejected'], greaterThan(0));
    expect(marketResults, hasLength(5));
    expect(rejectedExample, isNotNull);
  });

  test('rejects processed, closed-window, and stale candidate contexts', () {
    final career = _marketCareer(
      seed: 20261028,
      situation: FranchiseSituation.tanking,
    );
    final candidate = _generate(career).shortlist.first;
    final completed = career.completeAutonomousTradeMarket(candidate.market);
    expect(
      AutonomousTradeService.evaluate(completed, candidate).rejection,
      AutonomousTradeDecisionRejection.marketAlreadyProcessed,
    );

    final atRound55 = _marketCareer(
      seed: 20261028,
      situation: FranchiseSituation.tanking,
      completedRounds: 55,
    );
    final deadlineCandidate = _generate(atRound55).shortlist.first;
    final afterDeadline = _marketCareer(
      seed: 20261028,
      situation: FranchiseSituation.tanking,
      completedRounds: 56,
    );
    expect(
      AutonomousTradeService.evaluate(
        afterDeadline,
        deadlineCandidate,
      ).rejection,
      AutonomousTradeDecisionRejection.closedTradeWindow,
    );

    final decision = AutonomousTradeService.evaluate(career, candidate);
    expect(
      () => AutonomousTradeService.executeAccepted(
        career.copyWith(),
        candidate,
        decision,
      ),
      throwsA(isA<PlayerTradeRejected>()),
    );
  });

  test(
    'v31 migration skips only passed checkpoints and preserves identity',
    () {
      final career = _marketCareer(
        seed: 20261028,
        situation: FranchiseSituation.tanking,
      );
      final raw =
          jsonDecode(GmCareerCodec.encode(career)) as Map<String, dynamic>;
      raw['schemaVersion'] = 31;
      raw.remove('autonomousTradeMarketCheckpoints');
      raw.remove('incomingTradeOffers');
      raw.remove('incomingTradeOfferCheckpoints');
      raw.remove('developmentPolicyVersion');
      raw.remove('developmentHistory');
      raw.remove('extensionOfferLedger');
      raw.remove('releaseLedger');
      raw.remove('aiContractCheckpoints');
      for (final receipt in raw['tradeHistory'] as List) {
        receipt
          ..remove('origin')
          ..remove('initiatingTeamId')
          ..remove('marketContext');
      }
      final migrated = GmCareerCodec.decode(jsonEncode(raw));
      final historicalCandidate = _generate(career).shortlist.first;
      expect(
        AutonomousTradeService.evaluate(
          migrated,
          historicalCandidate,
        ).rejection,
        AutonomousTradeDecisionRejection.marketAlreadyProcessed,
      );

      final missingCurrentMarker =
          jsonDecode(GmCareerCodec.encode(career)) as Map<String, dynamic>
            ..remove('autonomousTradeMarketCheckpoints');
      expect(
        () => GmCareerCodec.decode(jsonEncode(missingCurrentMarker)),
        throwsA(isA<FormatException>()),
      );
      final preV32WithMarker =
          jsonDecode(GmCareerCodec.encode(career)) as Map<String, dynamic>
            ..['schemaVersion'] = 31
            ..remove('incomingTradeOffers')
            ..remove('incomingTradeOfferCheckpoints')
            ..remove('developmentPolicyVersion')
            ..remove('developmentHistory')
            ..remove('extensionOfferLedger')
            ..remove('releaseLedger')
            ..remove('aiContractCheckpoints');
      expect(
        () => GmCareerCodec.decode(jsonEncode(preV32WithMarker)),
        throwsA(isA<FormatException>()),
      );
      expect(
        migrated.autonomousTradeMarketCheckpoints
            .map((entry) => '${entry.key}:${entry.disposition.name}')
            .toList(),
        ['season-1-round-10:skippedByMigration'],
      );
      expect(
        GmCareerCodec.decode(GmCareerCodec.encode(migrated))
            .autonomousTradeMarketCheckpoints
            .map((entry) => entry.toJson())
            .toList(),
        migrated.autonomousTradeMarketCheckpoints
            .map((entry) => entry.toJson())
            .toList(),
      );

      final beforeCheckpoint = _marketCareer(
        seed: 20261028,
        situation: FranchiseSituation.tanking,
        completedRounds: 5,
      );
      final beforeRaw =
          jsonDecode(GmCareerCodec.encode(beforeCheckpoint))
              as Map<String, dynamic>;
      beforeRaw['schemaVersion'] = 31;
      beforeRaw.remove('autonomousTradeMarketCheckpoints');
      beforeRaw.remove('incomingTradeOffers');
      beforeRaw.remove('incomingTradeOfferCheckpoints');
      beforeRaw.remove('developmentPolicyVersion');
      beforeRaw.remove('developmentHistory');
      beforeRaw.remove('extensionOfferLedger');
      beforeRaw.remove('releaseLedger');
      beforeRaw.remove('aiContractCheckpoints');
      final beforeMigration = GmCareerCodec.decode(jsonEncode(beforeRaw));
      expect(beforeMigration.autonomousTradeMarketCheckpoints, isEmpty);
    },
  );

  test(
    'market checkpoint history rejects duplicates and remains append-only',
    () {
      final career = _marketCareer(
        seed: 20261028,
        situation: FranchiseSituation.tanking,
      );
      final completed = career.completeAutonomousTradeMarket(
        const AutonomousTradeMarketContext(seasonYear: 1, completedRound: 10),
      );
      final raw =
          jsonDecode(GmCareerCodec.encode(completed)) as Map<String, dynamic>;
      final markers = raw['autonomousTradeMarketCheckpoints'] as List;
      raw['autonomousTradeMarketCheckpoints'] = [...markers, markers.single];
      expect(
        () => GmCareerCodec.decode(jsonEncode(raw)),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => completed.copyWith(autonomousTradeMarketCheckpoints: const []),
        throwsA(isA<FormatException>()),
      );
    },
  );
  test(
    'v32 receipt provenance preserves legacy origin and rejects invalid combinations',
    () {
      final firstTeam = TeamId('team-1');
      final secondTeam = TeamId('team-2');
      List<TradeAssetTransfer> assets() => [
        TradeAssetTransfer.player(
          playerId: PlayerId('player-1'),
          contractId: 'contract-1',
          from: firstTeam,
          to: secondTeam,
          startYear: 1,
          endYear: 1,
          termsDigest: List.filled(64, '0').join(),
        ),
        TradeAssetTransfer.player(
          playerId: PlayerId('player-2'),
          contractId: 'contract-2',
          from: secondTeam,
          to: firstTeam,
          startYear: 1,
          endYear: 1,
          termsDigest: List.filled(64, '0').join(),
        ),
      ];
      const impact = (capPayrollDelta: 0, cashPayrollDelta: 0);
      final human = TradeRecord(
        seasonYear: 1,
        sequence: 1,
        firstTeam: firstTeam,
        secondTeam: secondTeam,
        assets: assets(),
        firstTeamImpact: impact,
        origin: TradeRecordOrigin.human,
        initiatingTeamId: firstTeam,
      );
      expect(
        TradeRecord.fromJson(human.toJson()).origin,
        TradeRecordOrigin.human,
      );
      final v31Receipt = Map<String, dynamic>.of(human.toJson())
        ..remove('origin')
        ..remove('initiatingTeamId')
        ..remove('marketContext');
      expect(
        TradeRecord.fromJson(v31Receipt, schemaVersion: 31).origin,
        TradeRecordOrigin.legacyUnknown,
      );
      final autonomous = TradeRecord(
        seasonYear: 1,
        sequence: 1,
        phase: CareerPhase.regularSeason,
        completedRounds: 10,
        firstTeam: firstTeam,
        secondTeam: secondTeam,
        assets: assets(),
        firstTeamImpact: impact,
        origin: TradeRecordOrigin.autonomous,
        initiatingTeamId: firstTeam,
        marketContext: const AutonomousTradeMarketContext(
          seasonYear: 1,
          completedRound: 10,
        ),
      );
      expect(
        TradeRecord.fromJson(autonomous.toJson()).origin,
        TradeRecordOrigin.autonomous,
      );
      expect(
        () => TradeRecord(
          seasonYear: 1,
          sequence: 1,
          firstTeam: firstTeam,
          secondTeam: secondTeam,
          assets: assets(),
          firstTeamImpact: impact,
          origin: TradeRecordOrigin.human,
        ),
        throwsA(isA<FormatException>()),
      );
    },
  );

  test(
    'T03R2 genuine bilateral acceptance executes with full provenance and replay rejection',
    () {
      final surplusCareer = _rosterSurplusCareer();
      final team27Assess = TradeFranchiseAssessmentService.assessTeam(
        surplusCareer,
        const TeamId('team-27'),
      );
      final kestrel = team27Assess.players.firstWhere(
        (p) => p.playerId == const PlayerId('prospect-y1-23'),
      );
      expect(kestrel.youngProductive, isTrue);
      expect(kestrel.positionalSurplus, isFalse);

      final career = _marketCareer(
        seed: 20261028,
        situation: FranchiseSituation.tanking,
        completedRounds: 10,
      );
      final beforeEncoded = GmCareerCodec.encode(career);
      final generation = _generate(career);
      final acceptedDecisions = [
        for (final candidate in generation.shortlist)
          AutonomousTradeService.evaluate(career, candidate),
      ].where((decision) => decision.accepted).toList();
      expect(acceptedDecisions, isNotEmpty);

      final decision = acceptedDecisions.first;
      final candidate = generation.shortlist.firstWhere(
        (c) => c.canonicalId == decision.candidateId,
      );
      expect(
        candidate.canonicalId,
        '39f03c35e72f5ccc1b830dafc06a2ab67bb593de1069f9458877bc8543222519',
      );
      expect(decision.initiatingEvaluation!.valuation.score, 10);
      expect(decision.initiatingEvaluation!.valuation.threshold, 6);
      expect(decision.counterpartyEvaluation!.valuation.score, 10);
      expect(decision.counterpartyEvaluation!.valuation.threshold, 5);

      // Public human preparation path cannot bypass autonomous authorization.
      expect(
        () => PlayerTradeService.buildCandidate(career, candidate.proposal),
        throwsA(
          isA<PlayerTradeRejected>().having(
            (e) => e.reason,
            'reason',
            PlayerTradeRejection.invalidFranchises,
          ),
        ),
      );

      // Save/reload invalidates an old authorization.
      final reloadedBefore = GmCareerCodec.decode(beforeEncoded);
      expect(
        () => AutonomousTradeService.executeAccepted(
          reloadedBefore,
          candidate,
          decision,
        ),
        throwsA(
          isA<PlayerTradeRejected>().having(
            (e) => e.reason,
            'reason',
            PlayerTradeRejection.staleProposal,
          ),
        ),
      );

      final after = AutonomousTradeService.executeAccepted(
        career,
        candidate,
        decision,
      );
      expect(GmCareerCodec.encode(career), beforeEncoded);
      expect(after.tradeHistory.length, career.tradeHistory.length + 1);
      final receipt = after.tradeHistory.last;
      expect(receipt.origin, TradeRecordOrigin.autonomous);
      expect(receipt.initiatingTeamId, candidate.initiatingTeamId);
      expect(receipt.marketContext?.seasonYear, career.currentYear);
      expect(receipt.marketContext?.completedRound, 10);

      for (final asset in candidate.proposal.fromFirst) {
        final onCounterparty = after.league.teams
            .firstWhere((t) => t.id == candidate.counterpartyTeamId)
            .players
            .any((p) => p.id == asset.playerId);
        expect(onCounterparty, isTrue);
        expect(
          after.finances.contractForPlayer(asset.playerId)?.teamId,
          candidate.counterpartyTeamId,
        );
      }
      for (final asset in candidate.proposal.fromSecond) {
        final onInitiator = after.league.teams
            .firstWhere((t) => t.id == candidate.initiatingTeamId)
            .players
            .any((p) => p.id == asset.playerId);
        expect(onInitiator, isTrue);
        expect(
          after.finances.contractForPlayer(asset.playerId)?.teamId,
          candidate.initiatingTeamId,
        );
      }
      for (final pick in candidate.proposal.futurePicksFromFirst) {
        final updated = after.futureDraftPicks.pickFor(
          draftYear: pick.draftYear,
          round: pick.round,
          originalOwnerTeamId: pick.originalOwner,
        );
        expect(updated?.currentOwnerTeamId, candidate.counterpartyTeamId);
      }

      final beforeCap = career.league.teams.fold<int>(
        0,
        (sum, t) =>
            sum + career.finances.capPayrollFor(t.id, career.currentYear),
      );
      final afterCap = after.league.teams.fold<int>(
        0,
        (sum, t) => sum + after.finances.capPayrollFor(t.id, after.currentYear),
      );
      expect(afterCap, beforeCap);

      // Guaranteed liabilities, player stints, and roster/rotation invariants.
      final beforeGuaranteed = career.league.teams.fold<int>(
        0,
        (sum, t) =>
            sum +
            career.finances.guaranteedLiabilityCashFor(
              t.id,
              career.currentYear,
            ),
      );
      final afterGuaranteed = after.league.teams.fold<int>(
        0,
        (sum, t) =>
            sum +
            after.finances.guaranteedLiabilityCashFor(t.id, after.currentYear),
      );
      expect(afterGuaranteed, beforeGuaranteed);
      for (final tid in [
        candidate.initiatingTeamId,
        candidate.counterpartyTeamId,
      ]) {
        final teamAfter = after.league.teams.firstWhere((t) => t.id == tid);
        expect(teamAfter.roster.standardCount, greaterThanOrEqualTo(14));
        expect(
          () => CareerRotationService.autoDecisionFor(
            after,
            RegularSeasonGameAdapter.standardTeamFor(teamAfter),
          ),
          returnsNormally,
        );
      }
      expect(
        after.regularSeasonState!.gameResults.length,
        career.regularSeasonState!.gameResults.length,
      );

      final encodedAfter = GmCareerCodec.encode(after);
      expect(
        GmCareerCodec.encode(GmCareerCodec.decode(encodedAfter)),
        encodedAfter,
      );

      expect(
        () =>
            AutonomousTradeService.executeAccepted(after, candidate, decision),
        throwsA(
          isA<PlayerTradeRejected>().having(
            (e) => e.reason,
            'reason',
            PlayerTradeRejection.staleProposal,
          ),
        ),
      );
      expect(
        AutonomousTradeService.evaluate(
          career,
          candidate,
          commandInProgress: true,
        ).rejection,
        AutonomousTradeDecisionRejection.closedTradeWindow,
      );
      expect(
        AutonomousTradeService.evaluate(
          career,
          candidate,
          recoveryRequired: true,
        ).rejection,
        AutonomousTradeDecisionRejection.closedTradeWindow,
      );

      // Even if a rejected decision is forced via copyWithAcceptedForTesting,
      // executeAccepted re-evaluates live and rejects execution.
      final rejectedDecision = AutonomousTradeService.evaluate(
        career,
        candidate,
        commandInProgress: true,
      );
      expect(rejectedDecision.accepted, isFalse);
      final forged = rejectedDecision.copyWithAcceptedForTesting(true);
      expect(
        () => AutonomousTradeService.executeAccepted(career, candidate, forged),
        throwsA(
          isA<PlayerTradeRejected>().having(
            (e) => e.reason,
            'reason',
            PlayerTradeRejection.staleProposal,
          ),
        ),
      );
    },
  );
}
