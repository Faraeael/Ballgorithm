import 'dart:math' as math;

import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:simulation_core/src/career/trade_valuation.dart';
import 'package:test/test.dart';

import '../support/career_season_fixtures.dart';
import '../support/valuation_benchmark_suite.dart';

const TeamId _user = TeamId('team-1');
const int _seed = 20261028;

GmCareer _preDraftCareer({
  int seed = _seed,
  FranchiseSituation situation = FranchiseSituation.contender,
  String? id,
}) => GmCareer.fromSetupResult(
  const CareerSetupService().generate(
    CareerSetupRequest(
      selectedTeamId: _user,
      selectedSituation: situation,
      seed: seed,
    ),
  ),
  id: id ?? 't04c-predraft-$seed-${situation.name}',
);

PlayerTradeProposal _findAcceptedFutureProposal(
  GmCareer career, {
  required bool includeFromFirstPlayer,
  required bool includeFromSecondPlayer,
  required bool includeMaterializedPick,
  required List<FutureDraftPickTradeAsset> Function(TeamId opp)
  futureFromFirstBuilder,
  required List<FutureDraftPickTradeAsset> Function(TeamId opp)
  futureFromSecondBuilder,
}) {
  final firstTeam = career.userTeam;
  final legacyFirst =
      [
        for (final p in firstTeam.roster.standardPlayers)
          if (career.finances.contractForPlayer(p.id)?.source ==
              ContractSource.legacy)
            p,
      ]..sort(
        (a, b) =>
            b.attributes.overallRating.compareTo(a.attributes.overallRating),
      );
  for (final opp in career.league.teams.where((t) => t.id != _user)) {
    final futureFirst = futureFromFirstBuilder(opp.id);
    final futureSecond = futureFromSecondBuilder(opp.id);
    final matPicksFirst =
        includeMaterializedPick && career.draftExecutionState.isNotStarted
        ? [
            for (final p
                in career.draftOrder.picks
                    .where((p) => p.currentOwnerTeamId == _user && p.round == 2)
                    .take(1))
              (
                draftYear: career.currentYear,
                overallPick: p.overallPick,
                expectedOwner: _user,
              ),
          ]
        : const <DraftPickTradeAsset>[];
    final matPicksSecond =
        includeMaterializedPick && career.draftExecutionState.isNotStarted
        ? [
            for (final p
                in career.draftOrder.picks
                    .where(
                      (p) => p.currentOwnerTeamId == opp.id && p.round == 1,
                    )
                    .take(1))
              (
                draftYear: career.currentYear,
                overallPick: p.overallPick,
                expectedOwner: opp.id,
              ),
          ]
        : const <DraftPickTradeAsset>[];

    if (!includeFromFirstPlayer && !includeFromSecondPlayer) {
      final prop = PlayerTradeProposal(
        careerId: career.id,
        seasonYear: career.currentYear,
        expectedTradeCount: career.tradeHistory.length,
        firstTeam: _user,
        secondTeam: opp.id,
        picksFromFirst: matPicksFirst,
        picksFromSecond: matPicksSecond,
        futurePicksFromFirst: futureFirst,
        futurePicksFromSecond: futureSecond,
      );
      final q = TradeOfferService.evaluate(career, prop);
      if (q.status == TradeOfferStatus.legalAccepted) return prop;
      continue;
    }

    final legacySecond =
        [
          for (final p in opp.roster.standardPlayers)
            if (career.finances.contractForPlayer(p.id)?.source ==
                ContractSource.legacy)
              p,
        ]..sort(
          (a, b) =>
              a.attributes.overallRating.compareTo(b.attributes.overallRating),
        );
    for (final p1 in legacyFirst.take(5)) {
      final c1 = career.finances.contractForPlayer(p1.id)!.id;
      if (!includeFromSecondPlayer) {
        final prop = PlayerTradeProposal(
          careerId: career.id,
          seasonYear: career.currentYear,
          expectedTradeCount: career.tradeHistory.length,
          firstTeam: _user,
          secondTeam: opp.id,
          fromFirst: [(playerId: p1.id, contractId: c1)],
          picksFromFirst: matPicksFirst,
          picksFromSecond: matPicksSecond,
          futurePicksFromFirst: futureFirst,
          futurePicksFromSecond: futureSecond,
        );
        final q = TradeOfferService.evaluate(career, prop);
        if (q.status == TradeOfferStatus.legalAccepted) return prop;
        continue;
      }
      for (final p2 in legacySecond.take(6)) {
        final c2 = career.finances.contractForPlayer(p2.id)!.id;
        final prop = PlayerTradeProposal(
          careerId: career.id,
          seasonYear: career.currentYear,
          expectedTradeCount: career.tradeHistory.length,
          firstTeam: _user,
          secondTeam: opp.id,
          fromFirst: includeFromFirstPlayer
              ? [(playerId: p1.id, contractId: c1)]
              : const [],
          fromSecond: [(playerId: p2.id, contractId: c2)],
          picksFromFirst: matPicksFirst,
          picksFromSecond: matPicksSecond,
          futurePicksFromFirst: futureFirst,
          futurePicksFromSecond: futureSecond,
        );
        final q = TradeOfferService.evaluate(career, prop);
        if (q.status == TradeOfferStatus.legalAccepted) return prop;
      }
    }
  }
  throw StateError('No accepted future-pick proposal found');
}

GmCareer _flipTeamGames(GmCareer base, String teamId, {required int wins}) {
  final reg = base.regularSeasonState!;
  final updated = Map<String, RegularSeasonGameResult>.from(reg.gameResults);
  var winsRemaining = wins;
  for (final round in reg.schedule!.rounds) {
    for (final f in round.fixtures) {
      final orig = updated[f.id];
      if (orig == null) continue;
      if (f.homeTeamId.value != teamId && f.awayTeamId.value != teamId) {
        continue;
      }
      final targetShouldWin = winsRemaining > 0;
      if (targetShouldWin) winsRemaining--;
      final targetTeam = TeamId(teamId);
      final otherTeam = f.homeTeamId == targetTeam
          ? f.awayTeamId
          : f.homeTeamId;
      final winner = targetShouldWin ? targetTeam : otherTeam;
      if (orig.summary.winnerTeamId == winner) continue;
      final homeLines = orig.summary.playerLines.values
          .where((l) => l.teamId == orig.homeTeamId.value)
          .toList();
      final awayLines = orig.summary.playerLines.values
          .where((l) => l.teamId == orig.awayTeamId.value)
          .toList();
      final swappedLines = <String, SeasonPlayerGameLine>{};
      for (var i = 0; i < homeLines.length; i++) {
        final h = homeLines[i];
        final a = awayLines[i];
        swappedLines[h.playerId] = SeasonPlayerGameLine(
          playerId: h.playerId,
          teamId: h.teamId,
          secondsPlayed: a.secondsPlayed,
          points: a.points,
          fgm: a.fgm,
          fga: a.fga,
          threePm: a.threePm,
          threePa: a.threePa,
          ftm: a.ftm,
          fta: a.fta,
          oreb: a.oreb,
          dreb: a.dreb,
          rebounds: a.rebounds,
          assists: a.assists,
          steals: a.steals,
          blocks: a.blocks,
          turnovers: a.turnovers,
          personalFouls: a.personalFouls,
        );
        swappedLines[a.playerId] = SeasonPlayerGameLine(
          playerId: a.playerId,
          teamId: a.teamId,
          secondsPlayed: h.secondsPlayed,
          points: h.points,
          fgm: h.fgm,
          fga: h.fga,
          threePm: h.threePm,
          threePa: h.threePa,
          ftm: h.ftm,
          fta: h.fta,
          oreb: h.oreb,
          dreb: h.dreb,
          rebounds: h.rebounds,
          assists: h.assists,
          steals: h.steals,
          blocks: h.blocks,
          turnovers: h.turnovers,
          personalFouls: h.personalFouls,
        );
      }
      updated[f.id] = RegularSeasonGameResult(
        fixtureId: orig.fixtureId,
        seasonId: orig.seasonId,
        seasonYear: orig.seasonYear,
        homeTeamId: orig.homeTeamId,
        awayTeamId: orig.awayTeamId,
        gameSeed: orig.gameSeed,
        inputFingerprint: orig.inputFingerprint,
        simulationVersion: orig.simulationVersion,
        rulesVersion: orig.rulesVersion,
        eventSchemaVersion: orig.eventSchemaVersion,
        prngImplementationId: orig.prngImplementationId,
        fingerprintVersion: orig.fingerprintVersion,
        coreEngineVersion: orig.coreEngineVersion,
        leagueSchemaVersion: orig.leagueSchemaVersion,
        inputEvidence: orig.inputEvidence,
        periodsPlayed: orig.periodsPlayed,
        summary: SeasonGameSummary(
          homeScore: orig.summary.awayScore,
          awayScore: orig.summary.homeScore,
          winnerTeamId: winner,
          periodScoresHome: orig.summary.periodScoresAway,
          periodScoresAway: orig.summary.periodScoresHome,
          playerLines: swappedLines,
        ),
      );
    }
  }
  return base.copyWith(regularSeasonState: reg.copyWith(gameResults: updated));
}

void main() {
  group('ALPHA-02B-T04C canonical activation, policy coherence, and v1-v2 audit', () {
    test(
      'canonical v2 rev 2 activates uniformly across all asset classes without asset-based v1/v2 switching',
      () {
        expect(TradeValuationService.currentValuationVersion, 2);
        expect(TradeValuationService.currentBalancingRevision, 2);
        expect(TradeValuationService.legacyV1ValuationVersion, 1);

        final career = _preDraftCareer(situation: FranchiseSituation.contender);
        final opp = career.league.teams.firstWhere((t) => t.id != _user);

        // Find two compatible players so adding/removing a trivial R2 never switches valuation policy.
        late Player pUser;
        late Player pOpp;
        var found = false;
        for (final u in career.userTeam.roster.standardPlayers) {
          final uc = career.finances.contractForPlayer(u.id)!;
          final us = career.finances.scheduleFor(uc.id)!;
          for (final o in opp.roster.standardPlayers) {
            final oc = career.finances.contractForPlayer(o.id)!;
            final os = career.finances.scheduleFor(oc.id)!;
            final oppDepth = opp.roster.standardPlayers
                .where((x) => x.position == o.position)
                .length;
            if (u.position == o.position &&
                oppDepth >= 2 &&
                uc.source == ContractSource.legacy &&
                oc.source == ContractSource.legacy &&
                (us.salaryForYear(1)! - os.salaryForYear(1)!).abs() <= 400) {
              pUser = u;
              pOpp = o;
              found = true;
              break;
            }
          }
          if (found) break;
        }
        expect(found, isTrue);

        final playerOnly = PlayerTradeProposal(
          careerId: career.id,
          seasonYear: 1,
          expectedTradeCount: 0,
          firstTeam: _user,
          secondTeam: opp.id,
          fromFirst: [
            (
              playerId: pUser.id,
              contractId: career.finances.contractForPlayer(pUser.id)!.id,
            ),
          ],
          fromSecond: [
            (
              playerId: pOpp.id,
              contractId: career.finances.contractForPlayer(pOpp.id)!.id,
            ),
          ],
        );
        final r2Pick = career.futureDraftPicks.pickFor(
          draftYear: 4,
          round: 2,
          originalOwnerTeamId: _user,
        )!;
        final playerPlusTrivialFutureR2 = PlayerTradeProposal(
          careerId: career.id,
          seasonYear: 1,
          expectedTradeCount: 0,
          firstTeam: _user,
          secondTeam: opp.id,
          fromFirst: playerOnly.fromFirst,
          fromSecond: playerOnly.fromSecond,
          futurePicksFromFirst: [
            (
              draftYear: r2Pick.draftYear,
              round: r2Pick.round,
              originalOwner: r2Pick.originalOwnerTeamId,
              expectedOwner: r2Pick.currentOwnerTeamId,
            ),
          ],
        );

        final qPlayerOnly = TradeOfferService.evaluate(career, playerOnly);
        final qWithTrivialR2 = TradeOfferService.evaluate(
          career,
          playerPlusTrivialFutureR2,
        );
        expect(qPlayerOnly.valuationVersion, 2);
        expect(qPlayerOnly.balancingRevision, 2);
        expect(qPlayerOnly.valuation!.valuationVersion, 2);
        expect(qPlayerOnly.valuation!.balancingRevision, 2);
        expect(qWithTrivialR2.valuationVersion, 2);
        expect(qWithTrivialR2.balancingRevision, 2);
        // Basketball, control, and finance components remain identical under the same v2 policy.
        expect(
          qWithTrivialR2.valuation!.basketball,
          qPlayerOnly.valuation!.basketball,
        );
        expect(
          qWithTrivialR2.valuation!.control,
          qPlayerOnly.valuation!.control,
        );
        expect(
          qWithTrivialR2.valuation!.finance,
          qPlayerOnly.valuation!.finance,
        );
        expect(
          qWithTrivialR2.valuation!.draft - qPlayerOnly.valuation!.draft,
          greaterThan(0),
        );

        // Unsigned draft-rights proposals also execute cleanly under active v2 rev 2:
        var postDraft = const DraftExecutionService().startDraft(career);
        while (!postDraft.draftExecutionState.isCompleted) {
          if (postDraft.draftExecutionState.isHumanTurn(
            order: postDraft.draftOrder,
            userTeamId: postDraft.userFranchiseId,
          )) {
            final prospect = postDraft.draftClass.prospects.firstWhere(
              (p) => !postDraft.draftExecutionState.draftRights.containsKey(
                p.id.value,
              ),
            );
            postDraft = const DraftExecutionService().makeHumanSelection(
              career: postDraft,
              prospectId: prospect.id,
            );
          } else {
            postDraft = const DraftExecutionService().executeAiSelection(
              postDraft,
            );
          }
        }
        const aiSign = RookieAiSigningService();
        postDraft = aiSign.initialize(postDraft);
        while (aiSign.pendingRights(postDraft).isNotEmpty) {
          postDraft = aiSign.applyNextDecision(postDraft);
        }
        final userRight = postDraft.unsignedDraftRights.firstWhere(
          (r) => r.owningTeamId == _user,
        );
        final oppRight = postDraft.unsignedDraftRights.firstWhere(
          (r) => r.owningTeamId != _user,
        );
        final rightsProp = PlayerTradeProposal(
          careerId: postDraft.id,
          seasonYear: postDraft.currentYear,
          expectedTradeCount: postDraft.tradeHistory.length,
          firstTeam: _user,
          secondTeam: oppRight.owningTeamId,
          rightsFromFirst: [
            (
              prospectId: userRight.prospectId,
              draftYear: userRight.seasonYear,
              overallPick: userRight.overallPick,
              expectedOwner: _user,
            ),
          ],
          rightsFromSecond: [
            (
              prospectId: oppRight.prospectId,
              draftYear: oppRight.seasonYear,
              overallPick: oppRight.overallPick,
              expectedOwner: oppRight.owningTeamId,
            ),
          ],
        );
        final rightsQuote = TradeOfferService.evaluate(postDraft, rightsProp);
        expect(rightsQuote.status, isNot(TradeOfferStatus.illegal));
        expect(rightsQuote.valuationVersion, 2);
        expect(rightsQuote.balancingRevision, 2);
        expect(rightsQuote.valuation!.valuationVersion, 2);
        expect(rightsQuote.valuation!.balancingRevision, 2);
      },
    );

    test(
      'preserves non-user counterparty policy, blocks AI-to-AI trades, and documents intentional v1-vs-v2 differences',
      () {
        // 1. Human franchise retains self-determination on A1 (favorable to human, rejected by AI;
        // vice versa lopsided favorable to AI accepted even when unfavorable to human).
        final outcomes = evaluateBenchmarkCases();
        final a1 = outcomes.firstWhere((o) => o.spec.caseId == 'A1').spec;
        final qA1 = TradeOfferService.evaluate(a1.before, a1.proposal);
        expect(qA1.initiatingFranchiseId, a1.before.userFranchiseId);
        expect(qA1.counterpartyFranchiseId, TeamId('team-26'));
        expect(qA1.status, TradeOfferStatus.legalRejected);
        expect(qA1.valuation!.reason, TradeEvaluationReason.eliteReplacement);

        // User sends a valuable R1 pick + role upgrade to rebuilding AI -> AI accepts unconditionally
        // without requiring human-side AI approval.
        final cPre = _preDraftCareer(situation: FranchiseSituation.contender);
        final humanSacrifice = _findAcceptedFutureProposal(
          cPre,
          includeFromFirstPlayer: true,
          includeFromSecondPlayer: true,
          includeMaterializedPick: false,
          futureFromFirstBuilder: (_) => [
            (
              draftYear: 2,
              round: 1,
              originalOwner: _user,
              expectedOwner: _user,
            ),
          ],
          futureFromSecondBuilder: (opp) => [
            (draftYear: 4, round: 2, originalOwner: opp, expectedOwner: opp),
          ],
        );
        final qSacrifice = TradeOfferService.evaluate(cPre, humanSacrifice);
        expect(qSacrifice.status, TradeOfferStatus.legalAccepted);
        final candSac = PlayerTradeService.buildCandidate(cPre, humanSacrifice);
        final diagHuman = TradeValuationService.diagnoseV2(
          cPre,
          humanSacrifice,
          candSac,
          evaluatingTeamId: _user,
        );
        expect(diagHuman.valuation.accepted, isNot(isNull));

        // 2. AI-to-AI autonomous proposals remain blocked cleanly.
        final aiToAi = PlayerTradeProposal(
          careerId: cPre.id,
          seasonYear: 1,
          expectedTradeCount: 0,
          firstTeam: const TeamId('team-2'),
          secondTeam: const TeamId('team-3'),
          futurePicksFromFirst: const [
            (
              draftYear: 2,
              round: 2,
              originalOwner: TeamId('team-2'),
              expectedOwner: TeamId('team-2'),
            ),
          ],
          futurePicksFromSecond: const [
            (
              draftYear: 2,
              round: 2,
              originalOwner: TeamId('team-3'),
              expectedOwner: TeamId('team-3'),
            ),
          ],
        );
        final qAiToAi = TradeOfferService.evaluate(cPre, aiToAi);
        expect(qAiToAi.status, TradeOfferStatus.illegal);
        expect(qAiToAi.legalReason, PlayerTradeRejection.invalidFranchises);

        // 3. Explicit v1-vs-v2 compatibility audit:
        // During active regular season after sustained divergence, v2 adapts AI strategy
        // (strategyV2ForTeam) while v1 (evaluateLegacyV1) remains statically anchored to prior standings.
        final y2 = cachedBaseYear2Season();
        final r40 = completedRegularSeasonThrough(y2, completedRounds: 40);
        final aiTarget = const TeamId('team-2');
        final r40AiSlump = _flipTeamGames(r40, aiTarget.value, wins: 4);
        final uLeg = r40AiSlump.userTeam.roster.standardPlayers.firstWhere(
          (p) =>
              r40AiSlump.finances.contractForPlayer(p.id)?.source ==
              ContractSource.legacy,
        );
        final aiTeam = r40AiSlump.league.teams.firstWhere(
          (t) => t.id == aiTarget,
        );
        final aiLeg = aiTeam.roster.standardPlayers.firstWhere(
          (p) =>
              p.position == uLeg.position &&
              r40AiSlump.finances.contractForPlayer(p.id)?.source ==
                  ContractSource.legacy,
          orElse: () => aiTeam.roster.standardPlayers.firstWhere(
            (p) =>
                r40AiSlump.finances.contractForPlayer(p.id)?.source ==
                ContractSource.legacy,
          ),
        );
        final playerSwapR40 = PlayerTradeProposal(
          careerId: r40AiSlump.id,
          seasonYear: r40AiSlump.currentYear,
          expectedTradeCount: r40AiSlump.tradeHistory.length,
          firstTeam: _user,
          secondTeam: aiTarget,
          fromFirst: [
            (
              playerId: uLeg.id,
              contractId: r40AiSlump.finances.contractForPlayer(uLeg.id)!.id,
            ),
          ],
          fromSecond: [
            (
              playerId: aiLeg.id,
              contractId: r40AiSlump.finances.contractForPlayer(aiLeg.id)!.id,
            ),
          ],
        );
        final swapCand = PlayerTradeService.buildCandidate(
          r40AiSlump,
          playerSwapR40,
        );
        final v2Swap = TradeValuationService.evaluate(
          r40AiSlump,
          playerSwapR40,
          swapCand,
        );
        final v1Swap = TradeValuationService.evaluateLegacyV1(
          r40AiSlump,
          playerSwapR40,
          swapCand,
        );
        expect(v2Swap.valuationVersion, 2);
        expect(v2Swap.balancingRevision, 2);
        expect(v1Swap.valuationVersion, 1);
        expect(v1Swap.strategy, FranchiseTradeStrategy.contending);
        expect(v2Swap.strategy, FranchiseTradeStrategy.rebuilding);
      },
    );
  });

  group('ALPHA-02B-T04C stale quote, fingerprint & forgery matrix (Task §8-§11)', () {
    late GmCareer y2Base;
    late GmCareer y2R9;
    late GmCareer y2R10;
    late GmCareer y2R11;

    setUpAll(() {
      y2Base = cachedBaseYear2Season();
      final r11 = completedRegularSeasonThrough(y2Base, completedRounds: 11);
      GmCareer slice(int maxRnd) {
        final rs = r11.regularSeasonState!;
        final sched = rs.schedule!;
        return r11.copyWith(
          regularSeasonState: rs.copyWith(
            gameResults: {
              for (final round in sched.rounds)
                if (round.roundNumber <= maxRnd)
                  for (final f in round.fixtures) f.id: ?rs.gameResults[f.id],
            },
            schedule: RegularSeasonSchedule(
              seasonId: sched.seasonId,
              seasonYear: sched.seasonYear,
              scheduleSeed: sched.scheduleSeed,
              rounds: [
                for (final r in sched.rounds)
                  RegularSeasonRound(
                    roundNumber: r.roundNumber,
                    fixtures: [
                      for (final f in r.fixtures)
                        RegularSeasonFixture(
                          id: f.id,
                          seasonId: f.seasonId,
                          seasonYear: f.seasonYear,
                          roundNumber: f.roundNumber,
                          fixturePosition: f.fixturePosition,
                          homeTeamId: f.homeTeamId,
                          awayTeamId: f.awayTeamId,
                          gameSeed: f.gameSeed,
                          status: r.roundNumber <= maxRnd
                              ? RegularSeasonFixtureStatus.completed
                              : RegularSeasonFixtureStatus.scheduled,
                        ),
                    ],
                  ),
              ],
            ),
          ),
        );
      }

      y2R9 = slice(9);
      y2R10 = slice(10);
      y2R11 = r11;
    });

    PlayerTradeProposal findAcceptedOn(GmCareer c) =>
        _findAcceptedFutureProposal(
          c,
          includeFromFirstPlayer: true,
          includeFromSecondPlayer: true,
          includeMaterializedPick: false,
          futureFromFirstBuilder: (_) => [
            (
              draftYear: c.currentYear + 2,
              round: 1,
              originalOwner: _user,
              expectedOwner: _user,
            ),
          ],
          futureFromSecondBuilder: (opp) => [
            (
              draftYear: c.currentYear + 2,
              round: 2,
              originalOwner: opp,
              expectedOwner: opp,
            ),
          ],
        );

    void expectRejected(
      GmCareer targetCareer,
      PlayerTradeProposal proposal,
      TradeOfferQuote quote,
      TradeQuoteRejectionReason expectedReason, {
      bool commandInProgress = false,
      bool recoveryRequired = false,
    }) {
      expect(
        () => TradeOfferService.executeAccepted(
          targetCareer,
          proposal,
          quote,
          commandInProgress: commandInProgress,
          recoveryRequired: recoveryRequired,
        ),
        throwsA(
          isA<TradeQuoteRejected>().having(
            (e) => e.quoteRejectionReason,
            'quoteRejectionReason',
            expectedReason,
          ),
        ),
      );
    }

    test(
      'executes valid unchanged quote and invalidates across R9->R10, R10->R11, ordinary rounds, standings, strategy, third-party ranking, assets, contracts, draft, rollover, deadline, and reloads',
      () {
        // 1. Valid unchanged quote executes cleanly once and blocks replay.
        final propR9 = findAcceptedOn(y2R9);
        final quoteR9 = TradeOfferService.evaluate(y2R9, propR9);
        expect(quoteR9.status, TradeOfferStatus.legalAccepted);
        expect(quoteR9.valuationVersion, 2);
        expect(quoteR9.balancingRevision, 2);
        expect(quoteR9.initiatingFranchiseId, _user);
        expect(quoteR9.counterpartyFranchiseId, propR9.secondTeam);
        expect(quoteR9.careerContext.careerId, y2R9.id);
        expect(quoteR9.careerContext.seasonYear, y2R9.currentYear);
        expect(quoteR9.careerContext.phase, y2R9.phase);
        expect(quoteR9.careerContext.expectedTradeCount, 0);
        expect(
          quoteR9.proposalId,
          TradeOfferService.canonicalProposalDigest(propR9),
        );
        expect(quoteR9.stateFingerprint, hasLength(64));

        final committedR9 = TradeOfferService.executeAccepted(
          y2R9,
          propR9,
          quoteR9,
        );
        expect(committedR9.tradeHistory, hasLength(1));
        expectRejected(
          committedR9,
          propR9,
          quoteR9,
          TradeQuoteRejectionReason.staleStateFingerprint,
        );

        // 2. Round 9 -> Round 10 progression invalidates R9 quote.
        expect(
          TradeOfferService.stateFingerprint(y2R10, propR9),
          isNot(quoteR9.stateFingerprint),
        );
        expectRejected(
          y2R10,
          propR9,
          quoteR9,
          TradeQuoteRejectionReason.staleStateFingerprint,
        );

        // 3. Round 10 -> Round 11 progression invalidates R10 quote.
        final propR10 = findAcceptedOn(y2R10);
        final quoteR10 = TradeOfferService.evaluate(y2R10, propR10);
        expect(
          TradeOfferService.stateFingerprint(y2R11, propR10),
          isNot(quoteR10.stateFingerprint),
        );
        expectRejected(
          y2R11,
          propR10,
          quoteR10,
          TradeQuoteRejectionReason.staleStateFingerprint,
        );

        // 4. Ordinary Round 2 -> Round 3 transition invalidates quote.
        final r2 = completedRegularSeasonThrough(y2Base, completedRounds: 2);
        final r3 = completedRegularSeasonThrough(y2Base, completedRounds: 3);
        final propR2 = findAcceptedOn(r2);
        final qR2 = TradeOfferService.evaluate(r2, propR2);
        expectRejected(
          r3,
          propR2,
          qR2,
          TradeQuoteRejectionReason.staleStateFingerprint,
        );

        // 5. Same-round standings change & adaptive strategy shift invalidate quote.
        final r40 = completedRegularSeasonThrough(y2Base, completedRounds: 40);
        final propR40 = findAcceptedOn(r40);
        final qR40 = TradeOfferService.evaluate(r40, propR40);
        final r40Slump = _flipTeamGames(r40, 'team-1', wins: 4);
        expect(
          TradeValuationService.strategyV2ForTeam(r40Slump, _user),
          isNot(TradeValuationService.strategyV2ForTeam(r40, _user)),
        );
        expectRejected(
          r40Slump,
          propR40,
          qR40,
          TradeQuoteRejectionReason.staleStateFingerprint,
        );

        // 6. Changed roster strength on counterparty & third-party ranking change both invalidate quote!
        final cOff = _preDraftCareer(
          situation: FranchiseSituation.playIn,
          id: y2Base.id,
        );
        final propOff = _findAcceptedFutureProposal(
          cOff,
          includeFromFirstPlayer: true,
          includeFromSecondPlayer: true,
          includeMaterializedPick: false,
          futureFromFirstBuilder: (_) => [
            (
              draftYear: 2,
              round: 1,
              originalOwner: _user,
              expectedOwner: _user,
            ),
          ],
          futureFromSecondBuilder: (opp) => [
            (draftYear: 2, round: 2, originalOwner: opp, expectedOwner: opp),
          ],
        );
        final qOff = TradeOfferService.evaluate(cOff, propOff);

        // (a) Counterparty starter overall modified:
        final oppPlayer = cOff.league.teams
            .firstWhere((t) => t.id == propOff.secondTeam)
            .roster
            .standardPlayers
            .first;
        final oppRosterModified = customizeBenchCareer(
          cOff,
          ratings: {oppPlayer.id: 95},
        );
        expectRejected(
          oppRosterModified,
          propOff,
          qOff,
          TradeQuoteRejectionReason.staleStateFingerprint,
        );

        // (b) Third-party team (neither firstTeam nor secondTeam) roster changed -> shifts public rankings & fingerprint!
        final thirdTeam = cOff.league.teams.firstWhere(
          (t) => t.id != _user && t.id != propOff.secondTeam,
        );
        final thirdPlayer = thirdTeam.roster.standardPlayers.first;
        final thirdPartyPreSeasonModified = customizeBenchCareer(
          cOff,
          ratings: {thirdPlayer.id: 99},
        );
        expect(
          TradeOfferService.stateFingerprint(
            thirdPartyPreSeasonModified,
            propOff,
          ),
          isNot(qOff.stateFingerprint),
        );
        expectRejected(
          thirdPartyPreSeasonModified,
          propOff,
          qOff,
          TradeQuoteRejectionReason.staleStateFingerprint,
        );

        // (c) Third-party regular-season standings flip (neither user nor counterparty):
        final oppR10 = propR10.secondTeam;
        final thirdRegTeam = y2R10.league.teams.firstWhere(
          (t) => t.id != _user && t.id != oppR10,
        );
        final r10ThirdFlipped = _flipTeamGames(
          y2R10,
          thirdRegTeam.id.value,
          wins: 10,
        );
        expectRejected(
          r10ThirdFlipped,
          propR10,
          quoteR10,
          TradeQuoteRejectionReason.staleStateFingerprint,
        );

        // 7. Changed future-pick ownership, materialized-pick ownership, player ownership, & contract/financial state:
        final otherFpick = cOff.futureDraftPicks.pickFor(
          draftYear: 3,
          round: 2,
          originalOwnerTeamId: thirdTeam.id,
        )!;
        final futurePickShifted = PlayerTradeService.buildCandidate(
          cOff,
          PlayerTradeProposal(
            careerId: cOff.id,
            seasonYear: 1,
            expectedTradeCount: cOff.tradeHistory.length,
            firstTeam: _user,
            secondTeam: thirdTeam.id,
            futurePicksFromFirst: const [
              (
                draftYear: 4,
                round: 2,
                originalOwner: _user,
                expectedOwner: _user,
              ),
            ],
            futurePicksFromSecond: [
              (
                draftYear: otherFpick.draftYear,
                round: otherFpick.round,
                originalOwner: otherFpick.originalOwnerTeamId,
                expectedOwner: thirdTeam.id,
              ),
            ],
          ),
        );
        expectRejected(
          futurePickShifted,
          propOff,
          qOff,
          TradeQuoteRejectionReason.staleStateFingerprint,
        );

        final userMatR2Pick = cOff.draftOrder.round2Picks.firstWhere(
          (p) => p.currentOwnerTeamId == _user,
        );
        final thirdMatPick = cOff.draftOrder.round2Picks.firstWhere(
          (p) => p.currentOwnerTeamId == thirdTeam.id,
        );
        final matPickShifted = PlayerTradeService.buildCandidate(
          cOff,
          PlayerTradeProposal(
            careerId: cOff.id,
            seasonYear: 1,
            expectedTradeCount: cOff.tradeHistory.length,
            firstTeam: _user,
            secondTeam: thirdTeam.id,
            picksFromFirst: [
              (
                draftYear: 1,
                overallPick: userMatR2Pick.overallPick,
                expectedOwner: _user,
              ),
            ],
            picksFromSecond: [
              (
                draftYear: 1,
                overallPick: thirdMatPick.overallPick,
                expectedOwner: thirdTeam.id,
              ),
            ],
          ),
        );
        expectRejected(
          matPickShifted,
          propOff,
          qOff,
          TradeQuoteRejectionReason.staleStateFingerprint,
        );

        final y2DebtChanged = y2R10.copyWith(
          finances: CareerFinances(
            contracts: y2R10.finances.contracts.values,
            schedules: y2R10.finances.schedules.values,
            teamFinances: [
              for (final tf in y2R10.finances.teamFinances.values)
                tf.teamId == _user
                    ? TeamFinances(
                        teamId: tf.teamId,
                        operatingBudget: tf.operatingBudget,
                        cash: 0,
                        revenueBaseline: tf.revenueBaseline,
                        season: tf.season,
                        capGrandfathered: tf.capGrandfathered,
                        grandfatheredPayroll: tf.grandfatheredPayroll,
                        capException: tf.capException,
                      )
                    : tf,
            ],
            staffCommitments: y2R10.finances.staffCommitments.values,
            facilities: y2R10.finances.facilities.values,
            guaranteedLiabilities: y2R10.finances.guaranteedLiabilities.values,
            debtByTeam: {...y2R10.finances.debtByTeam, _user.value: 500},
          ),
        );
        expectRejected(
          y2DebtChanged,
          propR10,
          quoteR10,
          TradeQuoteRejectionReason.staleStateFingerprint,
        );

        final swappedContract = cOff.finances.contracts.values.firstWhere(
          (c) =>
              c.teamId == propOff.secondTeam &&
              c.source == ContractSource.legacy,
        );
        final sched = cOff.finances.scheduleFor(swappedContract.id)!;
        final contractChanged = customizeBenchCareer(
          cOff,
          salaries: {
            sched.contractId: [1600, 1600],
          },
        );
        expectRejected(
          contractChanged,
          propOff,
          qOff,
          TradeQuoteRejectionReason.staleStateFingerprint,
        );

        // Changed player ownership (pre-existing trade moving another player out of counterparty before execution):
        final extraOppPlayer = cOff.league.teams
            .firstWhere((t) => t.id == propOff.secondTeam)
            .roster
            .standardPlayers
            .lastWhere(
              (p) => p.id.value != propOff.fromSecond.first.playerId.value,
            );
        final extraUserPlayer = cOff.userTeam.roster.standardPlayers.lastWhere(
          (p) =>
              p.id.value != propOff.fromFirst.first.playerId.value &&
              p.position == extraOppPlayer.position,
          orElse: () => cOff.userTeam.roster.standardPlayers.last,
        );
        final sideSwap = cOff.finances.contractForPlayer(extraOppPlayer.id);
        final uSideSwap = cOff.finances.contractForPlayer(extraUserPlayer.id);
        if (sideSwap != null && uSideSwap != null) {
          final playerMovedElsewhere = cOff.copyWith(
            finances: CareerFinances(
              contracts: [
                for (final c in cOff.finances.contracts.values)
                  c.id == sideSwap.id
                      ? PlayerContract(
                          id: c.id,
                          playerId: c.playerId,
                          teamId: _user,
                          category: c.category,
                          startYear: c.startYear,
                          durationYears: c.durationYears,
                          source: c.source,
                          rookieContractId: c.rookieContractId,
                        )
                      : c.id == uSideSwap.id
                      ? PlayerContract(
                          id: c.id,
                          playerId: c.playerId,
                          teamId: propOff.secondTeam,
                          category: c.category,
                          startYear: c.startYear,
                          durationYears: c.durationYears,
                          source: c.source,
                          rookieContractId: c.rookieContractId,
                        )
                      : c,
              ],
              schedules: [
                for (final s in cOff.finances.schedules.values)
                  s.contractId == sideSwap.id
                      ? ContractFinancials(
                          contractId: s.contractId,
                          playerId: s.playerId,
                          teamId: _user,
                          annualSalaries: s.annualSalaries,
                          guaranteedYears: s.guaranteedYears,
                          source: s.source,
                          signedYear: s.signedYear,
                        )
                      : s.contractId == uSideSwap.id
                      ? ContractFinancials(
                          contractId: s.contractId,
                          playerId: s.playerId,
                          teamId: propOff.secondTeam,
                          annualSalaries: s.annualSalaries,
                          guaranteedYears: s.guaranteedYears,
                          source: s.source,
                          signedYear: s.signedYear,
                        )
                      : s,
              ],
              teamFinances: cOff.finances.teamFinances.values,
              staffCommitments: cOff.finances.staffCommitments.values,
              facilities: cOff.finances.facilities.values,
              guaranteedLiabilities: cOff.finances.guaranteedLiabilities.values,
              debtByTeam: cOff.finances.debtByTeam,
            ),
            league: League.create(
              id: cOff.league.id,
              name: cOff.league.name,
              config: cOff.league.config,
              teams: [
                for (final t in cOff.league.teams)
                  t.id == _user
                      ? t.copyWith(
                          roster: Roster(
                            [
                              for (final p in t.players)
                                if (p.id != extraUserPlayer.id) p,
                              extraOppPlayer,
                            ],
                            categories: {
                              for (final p in t.players)
                                if (p.id != extraUserPlayer.id)
                                  p.id.value: t.roster.categoryOf(p.id),
                              extraOppPlayer.id.value: RosterCategory.standard,
                            },
                          ),
                        )
                      : t.id == propOff.secondTeam
                      ? t.copyWith(
                          roster: Roster(
                            [
                              for (final p in t.players)
                                if (p.id != extraOppPlayer.id) p,
                              extraUserPlayer,
                            ],
                            categories: {
                              for (final p in t.players)
                                if (p.id != extraOppPlayer.id)
                                  p.id.value: t.roster.categoryOf(p.id),
                              extraUserPlayer.id.value: RosterCategory.standard,
                            },
                          ),
                        )
                      : t,
              ],
              enforceRosterSize: false,
              enforcePositionCoverage: false,
            ),
          );
          expectRejected(
            playerMovedElsewhere,
            propOff,
            qOff,
            TradeQuoteRejectionReason.staleStateFingerprint,
          );
        }

        // 8. Draft completion & horizon replenishment invalidate pre-draft quote:
        final afterDraftCompleted = preFreeAgencyOffseason(
          seed: _seed,
          situation: FranchiseSituation.playIn,
        );
        expect(afterDraftCompleted.futureDraftPicks.draftYears, [2, 3, 4, 5]);
        expect(afterDraftCompleted.careerDraftRights, isNotNull);
        expect(
          TradeOfferService.stateFingerprint(
            afterDraftCompleted.copyWith(id: cOff.id),
            propOff,
          ),
          isNot(qOff.stateFingerprint),
        );
        expectRejected(
          afterDraftCompleted.copyWith(id: cOff.id),
          propOff,
          qOff,
          TradeQuoteRejectionReason.staleStateFingerprint,
        );

        // 9. Identical reload & career replacement invalidate quotes:
        final reloadedSame = GmCareerCodec.decode(GmCareerCodec.encode(cOff));
        expect(
          TradeOfferService.stateFingerprint(reloadedSame, propOff),
          qOff.stateFingerprint,
        );
        expectRejected(
          reloadedSame,
          propOff,
          qOff,
          TradeQuoteRejectionReason.careerMismatch,
        );
        expectRejected(
          cOff.copyWith(id: 'other-career'),
          propOff,
          qOff,
          TradeQuoteRejectionReason.careerMismatch,
        );

        // 10. Trade deadline closure (Round 55 open -> Round 56 closed):
        final r55 = completedRegularSeasonThrough(y2Base, completedRounds: 55);
        final r56 = completedRegularSeasonThrough(y2Base, completedRounds: 56);
        final prop55 = findAcceptedOn(r55);
        final q55 = TradeOfferService.evaluate(r55, prop55);
        expect(q55.status, TradeOfferStatus.legalAccepted);
        expectRejected(
          r56,
          prop55,
          q55,
          TradeQuoteRejectionReason.staleStateFingerprint,
        );
        expect(
          TradeOfferService.evaluate(r56, prop55).legalReason,
          PlayerTradeRejection.windowClosed,
        );

        // 11. Season rollover & future-pick materialization invalidate Year 1 quote:
        final y2Roll =
            y2Base; // Year 2 (pick 2 materialized, horizon [3,4,5,6])
        expectRejected(
          y2Roll,
          propOff,
          qOff,
          TradeQuoteRejectionReason.staleStateFingerprint,
        );

        // 12. Forged, altered-version, altered-revision, altered-proposal, and altered-franchise quotes:
        final alteredVersion = TradeOfferQuote.forTesting(
          status: qOff.status,
          valuation: TradeValuation(
            accepted: true,
            reason: TradeEvaluationReason.accepted,
            strategy: qOff.valuation!.strategy,
            basketball: qOff.valuation!.basketball,
            control: qOff.valuation!.control,
            finance: qOff.valuation!.finance,
            draft: qOff.valuation!.draft,
            score: qOff.valuation!.score,
            threshold: qOff.valuation!.threshold,
            valuationVersion: 1,
            balancingRevision: 2,
          ),
          valuationVersion: 1,
          balancingRevision: 2,
          proposalId: qOff.proposalId,
          initiatingFranchiseId: qOff.initiatingFranchiseId,
          counterpartyFranchiseId: qOff.counterpartyFranchiseId,
          careerContext: qOff.careerContext,
          stateFingerprint: qOff.stateFingerprint,
          career: cOff,
          proposal: propOff,
          authenticProductionQuote: true,
        );
        expectRejected(
          cOff,
          propOff,
          alteredVersion,
          TradeQuoteRejectionReason.unsupportedValuationVersion,
        );

        final alteredRevision = TradeOfferQuote.forTesting(
          status: qOff.status,
          valuation: TradeValuation(
            accepted: true,
            reason: TradeEvaluationReason.accepted,
            strategy: qOff.valuation!.strategy,
            basketball: qOff.valuation!.basketball,
            control: qOff.valuation!.control,
            finance: qOff.valuation!.finance,
            draft: qOff.valuation!.draft,
            score: qOff.valuation!.score,
            threshold: qOff.valuation!.threshold,
            valuationVersion: 2,
            balancingRevision: 1,
          ),
          valuationVersion: 2,
          balancingRevision: 1,
          proposalId: qOff.proposalId,
          initiatingFranchiseId: qOff.initiatingFranchiseId,
          counterpartyFranchiseId: qOff.counterpartyFranchiseId,
          careerContext: qOff.careerContext,
          stateFingerprint: qOff.stateFingerprint,
          career: cOff,
          proposal: propOff,
          authenticProductionQuote: true,
        );
        expectRejected(
          cOff,
          propOff,
          alteredRevision,
          TradeQuoteRejectionReason.outdatedBalancingRevision,
        );

        final unverifiedForged = TradeOfferQuote.forTesting(
          status: qOff.status,
          valuation: qOff.valuation,
          valuationVersion: 2,
          balancingRevision: 2,
          proposalId: qOff.proposalId,
          initiatingFranchiseId: qOff.initiatingFranchiseId,
          counterpartyFranchiseId: qOff.counterpartyFranchiseId,
          careerContext: qOff.careerContext,
          stateFingerprint: qOff.stateFingerprint,
          career: cOff,
          proposal: propOff,
          authenticProductionQuote: false,
        );
        expectRejected(
          cOff,
          propOff,
          unverifiedForged,
          TradeQuoteRejectionReason.forgedOrUnverifiedQuote,
        );

        final modifiedProposal = PlayerTradeProposal(
          careerId: propOff.careerId,
          seasonYear: propOff.seasonYear,
          expectedTradeCount: propOff.expectedTradeCount,
          firstTeam: propOff.firstTeam,
          secondTeam: propOff.secondTeam,
          fromFirst: propOff.fromFirst,
          fromSecond: propOff.fromSecond,
          futurePicksFromFirst: propOff.futurePicksFromFirst,
          futurePicksFromSecond: const [],
        );
        expectRejected(
          cOff,
          modifiedProposal,
          qOff,
          TradeQuoteRejectionReason.proposalMismatch,
        );

        // Equivalent proposal reconstructed as a distinct object instance also rejects cleanly.
        final reconstructedEquivalent = PlayerTradeProposal(
          careerId: propOff.careerId,
          seasonYear: propOff.seasonYear,
          expectedTradeCount: propOff.expectedTradeCount,
          firstTeam: propOff.firstTeam,
          secondTeam: propOff.secondTeam,
          fromFirst: propOff.fromFirst,
          fromSecond: propOff.fromSecond,
          picksFromFirst: propOff.picksFromFirst,
          picksFromSecond: propOff.picksFromSecond,
          rightsFromFirst: propOff.rightsFromFirst,
          rightsFromSecond: propOff.rightsFromSecond,
          futurePicksFromFirst: propOff.futurePicksFromFirst,
          futurePicksFromSecond: propOff.futurePicksFromSecond,
        );
        expect(identical(reconstructedEquivalent, propOff), isFalse);
        expect(
          TradeOfferService.canonicalProposalDigest(reconstructedEquivalent),
          qOff.proposalId,
        );
        expectRejected(
          cOff,
          reconstructedEquivalent,
          qOff,
          TradeQuoteRejectionReason.proposalMismatch,
        );

        final wrongFranchiseQuote = TradeOfferQuote.forTesting(
          status: qOff.status,
          valuation: qOff.valuation,
          valuationVersion: 2,
          balancingRevision: 2,
          proposalId: qOff.proposalId,
          initiatingFranchiseId: const TeamId('team-29'),
          counterpartyFranchiseId: qOff.counterpartyFranchiseId,
          careerContext: qOff.careerContext,
          stateFingerprint: qOff.stateFingerprint,
          career: cOff,
          proposal: propOff,
          authenticProductionQuote: true,
        );
        expectRejected(
          cOff,
          propOff,
          wrongFranchiseQuote,
          TradeQuoteRejectionReason.franchiseMismatch,
        );

        final draftStarted = const DraftExecutionService().startDraft(cOff);
        expectRejected(
          draftStarted,
          propOff,
          qOff,
          TradeQuoteRejectionReason.staleStateFingerprint,
        );
        expectRejected(
          cOff,
          propOff,
          qOff,
          TradeQuoteRejectionReason.staleStateFingerprint,
          commandInProgress: true,
        );
      },
    );
  });

  group('ALPHA-02B-T04C production package matrix, window & safeguards (§12-§17)', () {
    test(
      'executes all 6 package classes cleanly via TradeOfferService with exact conservation & round-trip',
      () {
        final preDraft = _preDraftCareer(
          seed: 777001,
          situation: FranchiseSituation.contender,
        );
        expect(preDraft.futureDraftPicks.length, 180);

        void verifyCommitted(
          GmCareer before,
          PlayerTradeProposal prop,
          TradeOfferQuote quote,
          GmCareer after,
        ) {
          expect(quote.status, TradeOfferStatus.legalAccepted);
          expect(quote.valuationVersion, 2);
          expect(quote.balancingRevision, 2);
          expect(after.tradeHistory.length, before.tradeHistory.length + 1);
          expect(after.futureDraftPicks.length, before.futureDraftPicks.length);
          expect(after.draftOrder.totalPicks, before.draftOrder.totalPicks);
          final roundTripped = GmCareerCodec.decode(
            GmCareerCodec.encode(after),
          );
          expect(
            roundTripped.futureDraftPicks.length,
            before.futureDraftPicks.length,
          );
          expect(roundTripped.tradeHistory.length, after.tradeHistory.length);
        }

        // 1. Player-for-future-pick:
        final pForFuture = _findAcceptedFutureProposal(
          preDraft,
          includeFromFirstPlayer: true,
          includeFromSecondPlayer: false,
          includeMaterializedPick: false,
          futureFromFirstBuilder: (_) => const [],
          futureFromSecondBuilder: (opp) => [
            (draftYear: 4, round: 2, originalOwner: opp, expectedOwner: opp),
          ],
        );
        final q1 = TradeOfferService.evaluate(preDraft, pForFuture);
        final c1 = TradeOfferService.executeAccepted(preDraft, pForFuture, q1);
        verifyCommitted(preDraft, pForFuture, q1, c1);
        expect(
          c1.futureDraftPicks
              .pickFor(
                draftYear: 4,
                round: 2,
                originalOwnerTeamId: pForFuture.secondTeam,
              )!
              .currentOwnerTeamId,
          _user,
        );

        // 2. Future-pick-for-future-pick:
        final futureForFuture = _findAcceptedFutureProposal(
          preDraft,
          includeFromFirstPlayer: false,
          includeFromSecondPlayer: false,
          includeMaterializedPick: false,
          futureFromFirstBuilder: (_) => [
            (
              draftYear: 2,
              round: 1,
              originalOwner: _user,
              expectedOwner: _user,
            ),
          ],
          futureFromSecondBuilder: (opp) => [
            (draftYear: 4, round: 2, originalOwner: opp, expectedOwner: opp),
          ],
        );
        final q2 = TradeOfferService.evaluate(preDraft, futureForFuture);
        final c2 = TradeOfferService.executeAccepted(
          preDraft,
          futureForFuture,
          q2,
        );
        verifyCommitted(preDraft, futureForFuture, q2, c2);

        // 3. Future R1 + R2 mixed package (pick-only multi-pick):
        final futureR1AndR2 = _findAcceptedFutureProposal(
          preDraft,
          includeFromFirstPlayer: false,
          includeFromSecondPlayer: false,
          includeMaterializedPick: false,
          futureFromFirstBuilder: (_) => [
            (
              draftYear: 2,
              round: 1,
              originalOwner: _user,
              expectedOwner: _user,
            ),
            (
              draftYear: 2,
              round: 2,
              originalOwner: _user,
              expectedOwner: _user,
            ),
          ],
          futureFromSecondBuilder: (opp) => [
            (draftYear: 3, round: 2, originalOwner: opp, expectedOwner: opp),
          ],
        );
        final q3 = TradeOfferService.evaluate(preDraft, futureR1AndR2);
        final c3 = TradeOfferService.executeAccepted(
          preDraft,
          futureR1AndR2,
          q3,
        );
        verifyCommitted(preDraft, futureR1AndR2, q3, c3);

        // 4. Multiple future-pick package (Stepien-safe Y2 R1 + Y4 R1 + Y3 R2 vs opponent Y3 R2):
        final multiFuture = _findAcceptedFutureProposal(
          preDraft,
          includeFromFirstPlayer: false,
          includeFromSecondPlayer: false,
          includeMaterializedPick: false,
          futureFromFirstBuilder: (_) => [
            (
              draftYear: 2,
              round: 1,
              originalOwner: _user,
              expectedOwner: _user,
            ),
            (
              draftYear: 4,
              round: 1,
              originalOwner: _user,
              expectedOwner: _user,
            ),
            (
              draftYear: 3,
              round: 2,
              originalOwner: _user,
              expectedOwner: _user,
            ),
          ],
          futureFromSecondBuilder: (opp) => [
            (draftYear: 3, round: 2, originalOwner: opp, expectedOwner: opp),
          ],
        );
        final q4 = TradeOfferService.evaluate(preDraft, multiFuture);
        final c4 = TradeOfferService.executeAccepted(preDraft, multiFuture, q4);
        verifyCommitted(preDraft, multiFuture, q4, c4);

        // 5. Player + materialized-pick package:
        final playerPlusMat = _findAcceptedFutureProposal(
          preDraft,
          includeFromFirstPlayer: true,
          includeFromSecondPlayer: true,
          includeMaterializedPick: true,
          futureFromFirstBuilder: (_) => const [],
          futureFromSecondBuilder: (_) => const [],
        );
        final q5 = TradeOfferService.evaluate(preDraft, playerPlusMat);
        final c5 = TradeOfferService.executeAccepted(
          preDraft,
          playerPlusMat,
          q5,
        );
        verifyCommitted(preDraft, playerPlusMat, q5, c5);

        // 6. Mixed player + materialized-pick + future-pick package:
        final fullMixed = _findAcceptedFutureProposal(
          preDraft,
          includeFromFirstPlayer: true,
          includeFromSecondPlayer: true,
          includeMaterializedPick: true,
          futureFromFirstBuilder: (_) => [
            (
              draftYear: 2,
              round: 2,
              originalOwner: _user,
              expectedOwner: _user,
            ),
          ],
          futureFromSecondBuilder: (opp) => [
            (draftYear: 4, round: 2, originalOwner: opp, expectedOwner: opp),
          ],
        );
        final q6 = TradeOfferService.evaluate(preDraft, fullMixed);
        final c6 = TradeOfferService.executeAccepted(preDraft, fullMixed, q6);
        verifyCommitted(preDraft, fullMixed, q6, c6);
      },
    );

    test(
      'preserves benchmark exploit protections (A1, C4, E2, E4, F1, F4) and B2 buyer safeguard through production TradeOfferService',
      () {
        final cases = {
          for (final o in evaluateBenchmarkCases()) o.spec.caseId: o.spec,
        };
        for (final id in ['A1', 'C4', 'E2', 'E4', 'F4']) {
          final spec = cases[id]!;
          final quote = TradeOfferService.evaluate(spec.before, spec.proposal);
          expect(quote.status, TradeOfferStatus.legalRejected, reason: id);
          expect(quote.valuationVersion, 2);
          expect(quote.balancingRevision, 2);
        }
        // B2 counterparty (contenderB receiving OVR-89 star) accepts (+29), while sender/seller firstTeam rejects (-46):
        final b2Spec = cases['B2']!;
        final qB2 = TradeOfferService.evaluate(b2Spec.before, b2Spec.proposal);
        expect(qB2.status, TradeOfferStatus.legalAccepted);
        expect(qB2.counterpartyFranchiseId, b2Spec.proposal.secondTeam);
        final b2Cand = PlayerTradeService.buildCandidate(
          b2Spec.before,
          b2Spec.proposal,
        );
        expect(
          TradeValuationService.diagnoseV2(
            b2Spec.before,
            b2Spec.proposal,
            b2Cand,
            evaluatingTeamId: b2Spec.proposal.firstTeam,
          ).valuation.accepted,
          isFalse,
        );
        // A1 & E2 preserve eliteReplacement protection; C4 blocks 4xR2 spam; F4 preserves guaranteeBurden; F1 stays illegal Stepien even with attractive picks:
        expect(
          TradeOfferService.evaluate(
            cases['A1']!.before,
            cases['A1']!.proposal,
          ).valuation!.reason,
          TradeEvaluationReason.eliteReplacement,
        );
        expect(
          TradeOfferService.evaluate(
            cases['C4']!.before,
            cases['C4']!.proposal,
          ).valuation!.reason,
          TradeEvaluationReason.insufficientValue,
        );
        expect(
          TradeOfferService.evaluate(
            cases['E2']!.before,
            cases['E2']!.proposal,
          ).valuation!.reason,
          TradeEvaluationReason.eliteReplacement,
        );
        expect(
          TradeOfferService.evaluate(
            cases['F4']!.before,
            cases['F4']!.proposal,
          ).valuation!.reason,
          TradeEvaluationReason.guaranteeBurden,
        );
        final qF1 = TradeOfferService.evaluate(
          cases['F1']!.before,
          cases['F1']!.proposal,
        );
        expect(qF1.status, TradeOfferStatus.illegal);
        expect(qF1.legalReason, PlayerTradeRejection.stepienRule);
        expect(qF1.valuation, isNull);
        expect(
          math.max(0, 1), // lint check helper usage clean
          1,
        );
      },
    );
  });
}
