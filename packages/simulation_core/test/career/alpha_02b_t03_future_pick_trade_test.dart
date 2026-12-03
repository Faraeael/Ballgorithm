import 'dart:convert';

import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_record.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:simulation_core/src/career/trade_valuation.dart';
import 'package:test/test.dart';

import '../support/career_season_fixtures.dart';

const _teamA = TeamId('team-1'); // User franchise in test fixtures
const _teamB = TeamId('team-2');
const _teamC = TeamId('team-3');
const _teamD = TeamId('team-4');

void _expectGlobalConservation(GmCareer career) {
  final isCompleted = career.draftExecutionState.isCompleted;
  final expectedFutureYears = isCompleted
      ? [
          career.currentYear + 1,
          career.currentYear + 2,
          career.currentYear + 3,
          career.currentYear + 4,
        ]
      : [
          career.currentYear + 1,
          career.currentYear + 2,
          career.currentYear + 3,
        ];
  expect(career.draftOrder.picks, hasLength(60));
  expect(career.draftOrder.round1Picks, hasLength(30));
  expect(career.draftOrder.round2Picks, hasLength(30));
  expect(career.futureDraftPicks.draftYears, equals(expectedFutureYears));
  expect(career.futureDraftPicks.length, expectedFutureYears.length * 60);
  final seen = <String>{
    for (final p in career.draftOrder.picks)
      '${career.currentYear}:r${p.round}:${p.originalOwnerTeamId.value}',
  };
  for (final y in expectedFutureYears) {
    final yearPicks = career.futureDraftPicks.forDraftYear(y);
    expect(yearPicks, hasLength(60));
    expect(yearPicks.where((p) => p.round == 1), hasLength(30));
    expect(yearPicks.where((p) => p.round == 2), hasLength(30));
    for (final p in yearPicks) {
      expect(seen.add(p.logicalId), isTrue);
    }
  }
}

FutureDraftPickTradeAsset _futurePick(
  GmCareer career, {
  required int draftYear,
  required int round,
  required TeamId originalOwner,
  TeamId? expectedOwner,
}) {
  final pick = career.futureDraftPicks.pickFor(
    draftYear: draftYear,
    round: round,
    originalOwnerTeamId: originalOwner,
  )!;
  return (
    draftYear: draftYear,
    round: round,
    originalOwner: originalOwner,
    expectedOwner: expectedOwner ?? pick.currentOwnerTeamId,
  );
}

List<int> _round1YearsForTeam(GmCareer career, TeamId teamId) {
  final years = <int>[];
  if (!career.draftExecutionState.isCompleted) {
    final currentCount = career.draftOrder.round1Picks
        .where((p) => p.currentOwnerTeamId == teamId)
        .length;
    for (var i = 0; i < currentCount; i++) {
      years.add(career.currentYear);
    }
  }
  for (final pick in career.futureDraftPicks.picks) {
    if (pick.round == 1 && pick.currentOwnerTeamId == teamId) {
      years.add(pick.draftYear);
    }
  }
  return years..sort();
}

GmCareer _completeDraft(GmCareer career) {
  const draft = DraftExecutionService();
  var current = career.draftExecutionState.isNotStarted
      ? draft.startDraft(career)
      : career;
  while (!current.draftExecutionState.isCompleted) {
    if (current.draftExecutionState.isHumanTurn(
      order: current.draftOrder,
      userTeamId: current.userFranchiseId,
    )) {
      final prospect = current.draftExecutionState
          .availableProspects(current.draftClass)
          .first;
      current = draft.makeHumanSelection(
        career: current,
        prospectId: prospect.id,
      );
    } else {
      current = draft.executeAiSelection(current);
    }
  }
  return current;
}

GmCareer _draftThroughCount(GmCareer career, int count) {
  const draft = DraftExecutionService();
  var current = career.draftExecutionState.isNotStarted
      ? draft.startDraft(career)
      : career;
  while (current.draftExecutionState.completedSelectionsCount < count) {
    if (current.draftExecutionState.isHumanTurn(
      order: current.draftOrder,
      userTeamId: current.userFranchiseId,
    )) {
      final prospect = current.draftExecutionState
          .availableProspects(current.draftClass)
          .first;
      current = draft.makeHumanSelection(
        career: current,
        prospectId: prospect.id,
      );
    } else {
      current = draft.executeAiSelection(current);
    }
  }
  return current;
}

GmCareer _signCompletedRookies(GmCareer career) {
  const aiSigning = RookieAiSigningService();
  const signing = RookieSigningService();
  var next = aiSigning.initialize(career);
  while (aiSigning.pendingRights(next).isNotEmpty) {
    next = aiSigning.applyNextDecision(next);
  }
  for (final rights in next.unsignedDraftRights) {
    if (rights.owningTeamId != next.userFranchiseId) continue;
    if (next.userTeam.roster.standardCount < RosterRules.maxOffseasonStandard) {
      next = signing.signDraftedRookie(
        career: next,
        teamId: next.userFranchiseId,
        prospectId: rights.prospectId,
        category: RosterCategory.standard,
        durationYears: 2,
      );
    }
  }
  return next;
}

(PlayerTradeProposal, GmCareer)? _findMixedPlayerAndFuturePickTrade(
  GmCareer career, {
  required TeamId secondTeam,
  List<FutureDraftPickTradeAsset> futureFromFirst = const [],
  List<FutureDraftPickTradeAsset> futureFromSecond = const [],
  List<DraftPickTradeAsset> picksFromFirst = const [],
  List<DraftPickTradeAsset> picksFromSecond = const [],
}) {
  final first = career.league.teams.firstWhere(
    (t) => t.id == career.userFranchiseId,
  );
  final second = career.league.teams.firstWhere((t) => t.id == secondTeam);
  for (final outPlayer in first.roster.standardPlayers) {
    for (final inPlayer in second.roster.standardPlayers) {
      final proposal = PlayerTradeProposal(
        careerId: career.id,
        seasonYear: career.currentYear,
        expectedTradeCount: career.tradeHistory.length,
        firstTeam: first.id,
        secondTeam: second.id,
        fromFirst: [
          (
            playerId: outPlayer.id,
            contractId: career.finances.contractForPlayer(outPlayer.id)!.id,
          ),
        ],
        fromSecond: [
          (
            playerId: inPlayer.id,
            contractId: career.finances.contractForPlayer(inPlayer.id)!.id,
          ),
        ],
        picksFromFirst: picksFromFirst,
        picksFromSecond: picksFromSecond,
        futurePicksFromFirst: futureFromFirst,
        futurePicksFromSecond: futureFromSecond,
      );
      try {
        final candidate = PlayerTradeService.buildCandidate(career, proposal);
        return (proposal, candidate);
      } on PlayerTradeRejected {
        continue;
      }
    }
  }
  return null;
}

void main() {
  late GmCareer y1PreDraft;
  late GmCareer y1PostDraft;
  late GmCareer y1PreFaOffseason;
  late GmCareer y1RegularSeason;
  late GmCareer y2PreDraft;
  late GmCareer y2PostDraft;

  setUpAll(() {
    final setup = const CareerSetupService().generate(
      const CareerSetupRequest(
        selectedTeamId: _teamA,
        selectedSituation: FranchiseSituation.tanking,
        seed: 20261028,
      ),
    );
    y1PreDraft = GmCareer.fromSetupResult(setup, id: 'alpha-02b-t03');
    y1PreFaOffseason = preFreeAgencyOffseason();
    // Close FA market so post-draft openingOffseason trade window is open (completed=true, H=[2,3,4,5]).
    y1PostDraft = _completePostDraftMarket(
      _signCompletedRookies(_completeDraft(y1PreDraft)),
    );
    y1RegularSeason = scheduledSeason(clearOffseason(y1PreFaOffseason));
    final y1Done = completeSeason(
      scheduledSeason(_clearFromMarketComplete(y1PostDraft)),
    );
    y2PreDraft = const SeasonRolloverService()
        .prepareArchiveAndRollover(current: y1Done)
        .rolloverResult
        .nextCareer;
    y2PostDraft = _completePostDraftMarket(
      _signCompletedRookies(_completeDraft(y2PreDraft)),
    );
  });

  group('ALPHA-02B-T03 proposal representation & package combinations', () {
    test(
      'supports pick-only, player-for-future, multi-future, mixed pick, and full mixed packages with canonical receipts',
      () {
        final encodedBefore = GmCareerCodec.encode(y1PreDraft);

        // 1. Future-pick-for-future-pick with canonical sorting regardless of input order.
        final fpOnly = PlayerTradeService.buildCandidate(
          y1PreDraft,
          PlayerTradeProposal(
            careerId: y1PreDraft.id,
            seasonYear: y1PreDraft.currentYear,
            expectedTradeCount: 0,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: const [
              (
                draftYear: 4,
                round: 2,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 3,
                round: 2,
                originalOwner: _teamB,
                expectedOwner: _teamB,
              ),
            ],
          ),
        );
        expect(
          fpOnly.tradeHistory.single.assets.map((a) => a.canonicalKey).toList(),
          [
            'futurePick:2:r2:team-1',
            'futurePick:3:r2:team-2',
            'futurePick:4:r2:team-1',
          ],
        );
        final fpJson = fpOnly.tradeHistory.single.toJson()['assets'] as List;
        expect(fpJson.first, {
          'kind': 'futurePick',
          'from': 'team-1',
          'to': 'team-2',
          'draftYear': 2,
          'round': 2,
          'originalOwner': 'team-1',
        });
        expect((fpJson.first as Map).containsKey('overallPick'), isFalse);
        _expectGlobalConservation(fpOnly);
        expect(GmCareerCodec.encode(y1PreDraft), encodedBefore);

        // 2. Player-for-future-pick (teamB sends future pick only for teamA player + cap room, or swap player+future).
        final foundPlayerOnlyForFuture = _findPlayerForFuturePick(y1PreDraft);
        expect(foundPlayerOnlyForFuture, isNotNull);
        final p4f = foundPlayerOnlyForFuture!.$2;
        expect(
          p4f.tradeHistory.single.assets.map((a) => a.kind),
          unorderedEquals([TradeAssetKind.player, TradeAssetKind.futurePick]),
        );
        _expectGlobalConservation(p4f);

        // 3. Mixed materialized pick + future pick package.
        final pickA1 = y1PreDraft.draftOrder.round1Picks.firstWhere(
          (p) => p.currentOwnerTeamId == _teamA,
        );
        final mixedPickPkg = PlayerTradeService.buildCandidate(
          y1PreDraft,
          PlayerTradeProposal(
            careerId: y1PreDraft.id,
            seasonYear: y1PreDraft.currentYear,
            expectedTradeCount: 0,
            firstTeam: _teamA,
            secondTeam: _teamB,
            picksFromFirst: [
              (
                draftYear: 1,
                overallPick: pickA1.overallPick,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: [
              _futurePick(
                y1PreDraft,
                draftYear: 2,
                round: 1,
                originalOwner: _teamB,
              ),
            ],
          ),
        );
        expect(mixedPickPkg.tradeHistory.single.assets.map((a) => a.kind), [
          TradeAssetKind.pick,
          TradeAssetKind.futurePick,
        ]);
        _expectGlobalConservation(mixedPickPkg);

        // 4. Full mixed: players + materialized pick + future pick.
        final pickB2 = y1PreDraft.draftOrder.round2Picks.firstWhere(
          (p) => p.currentOwnerTeamId == _teamB,
        );
        final fullMixed = _findMixedPlayerAndFuturePickTrade(
          y1PreDraft,
          secondTeam: _teamB,
          picksFromFirst: [
            (
              draftYear: 1,
              overallPick: pickA1.overallPick,
              expectedOwner: _teamA,
            ),
          ],
          picksFromSecond: [
            (
              draftYear: 1,
              overallPick: pickB2.overallPick,
              expectedOwner: _teamB,
            ),
          ],
          futureFromFirst: [
            _futurePick(
              y1PreDraft,
              draftYear: 3,
              round: 2,
              originalOwner: _teamA,
            ),
          ],
          futureFromSecond: [
            _futurePick(
              y1PreDraft,
              draftYear: 2,
              round: 1,
              originalOwner: _teamB,
            ),
          ],
        );
        expect(fullMixed, isNotNull);
        final fullAfter = fullMixed!.$2;
        expect(
          fullAfter.tradeHistory.single.assets.map((a) => a.kind).toList(),
          [
            TradeAssetKind.player,
            TradeAssetKind.player,
            TradeAssetKind.pick,
            TradeAssetKind.pick,
            TradeAssetKind.futurePick,
            TradeAssetKind.futurePick,
          ],
        );
        expect(
          GmCareerCodec.encode(
            GmCareerCodec.decode(GmCareerCodec.encode(fullAfter)),
          ),
          GmCareerCodec.encode(fullAfter),
        );
        _expectGlobalConservation(fullAfter);
      },
    );
  });

  group('ALPHA-02B-T03 Simplified Stepien Rule scenarios', () {
    test(
      'covers consecutive rejection, nonconsecutive allowance, replacement, multi-R1, reciprocal, counterparty violation, R2-only, mixed packages, preexisting acquired picks, and last-two-years boundary',
      () {
        // Pre-draft baseline (Y=1, H=[1,2,3,4]) & post-draft baseline (Y=2, H=[3,4,5,6]).
        final base = y2PostDraft;
        expect(base.futureDraftPicks.draftYears, [3, 4, 5, 6]);
        expect(_round1YearsForTeam(base, _teamA), [3, 4, 5, 6]);
        expect(_round1YearsForTeam(base, _teamB), [3, 4, 5, 6]);

        void expectStepienReject(
          GmCareer career,
          PlayerTradeProposal proposal, {
          required TeamId expectedTeam,
          required String expectedYearsDetail,
        }) {
          final snapshot = GmCareerCodec.encode(career);
          expect(
            () => PlayerTradeService.buildCandidate(career, proposal),
            throwsA(
              isA<PlayerTradeRejected>()
                  .having(
                    (e) => e.reason,
                    'reason',
                    PlayerTradeRejection.stepienRule,
                  )
                  .having((e) => e.teamId, 'teamId', expectedTeam)
                  .having(
                    (e) => e.detail.toString(),
                    'detail',
                    contains(expectedYearsDetail),
                  ),
            ),
          );
          expect(GmCareerCodec.encode(career), snapshot);
        }

        // 1. Consecutive first-round picks -> REJECTED (first team loses 3 and 4).
        expectStepienReject(
          base,
          PlayerTradeProposal(
            careerId: base.id,
            seasonYear: 2,
            expectedTradeCount: base.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: [
              _futurePick(base, draftYear: 3, round: 1, originalOwner: _teamA),
              _futurePick(base, draftYear: 4, round: 1, originalOwner: _teamA),
            ],
            futurePicksFromSecond: [
              _futurePick(base, draftYear: 3, round: 2, originalOwner: _teamB),
            ],
          ),
          expectedTeam: _teamA,
          expectedYearsDetail: '3 and 4',
        );

        // 2. Last two years in horizon (5 and 6 in H=[3,4,5,6]) -> REJECTED!
        expectStepienReject(
          base,
          PlayerTradeProposal(
            careerId: base.id,
            seasonYear: 2,
            expectedTradeCount: base.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: [
              _futurePick(base, draftYear: 5, round: 1, originalOwner: _teamA),
              _futurePick(base, draftYear: 6, round: 1, originalOwner: _teamA),
            ],
            futurePicksFromSecond: [
              _futurePick(base, draftYear: 3, round: 2, originalOwner: _teamB),
            ],
          ),
          expectedTeam: _teamA,
          expectedYearsDetail: '5 and 6',
        );

        // 3. Last two years in pre-draft horizon (3 and 4 in H=[1,2,3,4]) -> REJECTED!
        expectStepienReject(
          y1PreDraft,
          PlayerTradeProposal(
            careerId: y1PreDraft.id,
            seasonYear: 1,
            expectedTradeCount: 0,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: const [
              (
                draftYear: 3,
                round: 1,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
              (
                draftYear: 4,
                round: 1,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamB,
                expectedOwner: _teamB,
              ),
            ],
          ),
          expectedTeam: _teamA,
          expectedYearsDetail: '3 and 4',
        );

        // 4. Nonconsecutive R1 picks (send Y3 + Y5, retain {4, 6}) -> ALLOWED.
        final nonConsecutive = PlayerTradeService.buildCandidate(
          base,
          PlayerTradeProposal(
            careerId: base.id,
            seasonYear: 2,
            expectedTradeCount: base.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: [
              _futurePick(base, draftYear: 3, round: 1, originalOwner: _teamA),
              _futurePick(base, draftYear: 5, round: 1, originalOwner: _teamA),
            ],
            futurePicksFromSecond: [
              _futurePick(base, draftYear: 3, round: 2, originalOwner: _teamB),
            ],
          ),
        );
        expect(_round1YearsForTeam(nonConsecutive, _teamA), [4, 6]);
        expect(_round1YearsForTeam(nonConsecutive, _teamB), [3, 3, 4, 5, 5, 6]);
        _expectGlobalConservation(nonConsecutive);

        // 5. Acquiring replacement R1 enables sending consecutive original R1s -> ALLOWED (and proves own original R1 is NOT required).
        final withAcquired = PlayerTradeService.buildCandidate(
          base,
          PlayerTradeProposal(
            careerId: base.id,
            seasonYear: 2,
            expectedTradeCount: base.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamC,
            futurePicksFromFirst: [
              _futurePick(base, draftYear: 4, round: 2, originalOwner: _teamA),
            ],
            futurePicksFromSecond: [
              _futurePick(base, draftYear: 4, round: 1, originalOwner: _teamC),
            ],
          ),
        );
        expect(_round1YearsForTeam(withAcquired, _teamA), [3, 4, 4, 5, 6]);
        expect(_round1YearsForTeam(withAcquired, _teamC), [3, 5, 6]);

        // Now roll forward / complete trade: teamA trades BOTH 3(A) and 4(A) to teamD!
        // teamA keeps {4(C), 5(A), 6(A)} -> even without 4(A), acquired 4(C) covers year 4!
        final replacedOk = PlayerTradeService.buildCandidate(
          withAcquired,
          PlayerTradeProposal(
            careerId: withAcquired.id,
            seasonYear: 2,
            expectedTradeCount: withAcquired.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamD,
            futurePicksFromFirst: [
              _futurePick(
                withAcquired,
                draftYear: 3,
                round: 1,
                originalOwner: _teamA,
              ),
              _futurePick(
                withAcquired,
                draftYear: 4,
                round: 1,
                originalOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: [
              _futurePick(
                withAcquired,
                draftYear: 5,
                round: 2,
                originalOwner: _teamD,
              ),
            ],
          ),
        );
        expect(_round1YearsForTeam(replacedOk, _teamA), [4, 5, 6]);
        _expectGlobalConservation(replacedOk);

        // 6. Trading one of multiple R1s in same year (sending 4(A) away while keeping 4(C), 3, 5, 6) -> ALLOWED.
        final sendOneOfTwo = PlayerTradeService.buildCandidate(
          withAcquired,
          PlayerTradeProposal(
            careerId: withAcquired.id,
            seasonYear: 2,
            expectedTradeCount: withAcquired.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: [
              _futurePick(
                withAcquired,
                draftYear: 4,
                round: 1,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: [
              _futurePick(
                withAcquired,
                draftYear: 4,
                round: 2,
                originalOwner: _teamB,
              ),
            ],
          ),
        );
        expect(_round1YearsForTeam(sendOneOfTwo, _teamA), [3, 4, 5, 6]);
        expect(
          sendOneOfTwo.futureDraftPicks
              .byLogicalId('logicalPick:4:r1:${_teamC.value}')!
              .currentOwnerTeamId,
          _teamA,
        );
        _expectGlobalConservation(sendOneOfTwo);

        // 7. Reciprocal R1 swap: A lacks 3 (has {4,5,6}), B has {3,4,5,6}; A sends 4(A), B sends 3(B) -> both pass!
        final aMissing3 = PlayerTradeService.buildCandidate(
          base,
          PlayerTradeProposal(
            careerId: base.id,
            seasonYear: 2,
            expectedTradeCount: base.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamD,
            futurePicksFromFirst: [
              _futurePick(base, draftYear: 3, round: 1, originalOwner: _teamA),
            ],
            futurePicksFromSecond: [
              _futurePick(base, draftYear: 3, round: 2, originalOwner: _teamD),
            ],
          ),
        );
        expect(_round1YearsForTeam(aMissing3, _teamA), [4, 5, 6]);

        final reciprocal = PlayerTradeService.buildCandidate(
          aMissing3,
          PlayerTradeProposal(
            careerId: aMissing3.id,
            seasonYear: 2,
            expectedTradeCount: aMissing3.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: [
              _futurePick(
                aMissing3,
                draftYear: 4,
                round: 1,
                originalOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: [
              _futurePick(
                aMissing3,
                draftYear: 3,
                round: 1,
                originalOwner: _teamB,
              ),
            ],
          ),
        );
        // teamA ends with {3(B), 5(A), 6(A)}; teamB ends with {4(A), 4(B), 5(B), 6(B)}.
        expect(_round1YearsForTeam(reciprocal, _teamA), [3, 5, 6]);
        expect(_round1YearsForTeam(reciprocal, _teamB), [4, 4, 5, 6]);
        _expectGlobalConservation(reciprocal);

        // 8. Counterparty violation: A passes ({4,5,6} sends Y4 R2), B (secondTeam) sends BOTH 3(B) & 4(B) -> REJECTED with teamId == B!
        expectStepienReject(
          base,
          PlayerTradeProposal(
            careerId: base.id,
            seasonYear: 2,
            expectedTradeCount: base.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: [
              _futurePick(base, draftYear: 4, round: 2, originalOwner: _teamA),
            ],
            futurePicksFromSecond: [
              _futurePick(base, draftYear: 3, round: 1, originalOwner: _teamB),
              _futurePick(base, draftYear: 4, round: 1, originalOwner: _teamB),
            ],
          ),
          expectedTeam: _teamB,
          expectedYearsDetail: '3 and 4',
        );

        // 9. Second-round-only trade even when A already lacks year 3 R1 -> ALLOWED.
        final r2Only = PlayerTradeService.buildCandidate(
          aMissing3,
          PlayerTradeProposal(
            careerId: aMissing3.id,
            seasonYear: 2,
            expectedTradeCount: aMissing3.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: [
              _futurePick(
                aMissing3,
                draftYear: 3,
                round: 2,
                originalOwner: _teamA,
              ),
              _futurePick(
                aMissing3,
                draftYear: 4,
                round: 2,
                originalOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: [
              _futurePick(
                aMissing3,
                draftYear: 4,
                round: 2,
                originalOwner: _teamB,
              ),
            ],
          ),
        );
        expect(_round1YearsForTeam(r2Only, _teamA), [4, 5, 6]);
        _expectGlobalConservation(r2Only);

        // 10. Mixed player + future-pick packages (allowed & rejected).
        final mixedOk = _findMixedPlayerAndFuturePickTrade(
          base,
          secondTeam: _teamB,
          futureFromFirst: [
            _futurePick(base, draftYear: 3, round: 1, originalOwner: _teamA),
          ],
          futureFromSecond: [
            _futurePick(base, draftYear: 3, round: 2, originalOwner: _teamB),
          ],
        );
        expect(mixedOk, isNotNull);
        _expectGlobalConservation(mixedOk!.$2);

        final first = base.league.teams.firstWhere((t) => t.id == _teamA);
        final second = base.league.teams.firstWhere((t) => t.id == _teamB);
        expectStepienReject(
          base,
          PlayerTradeProposal(
            careerId: base.id,
            seasonYear: 2,
            expectedTradeCount: base.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamB,
            fromFirst: [
              (
                playerId: first.roster.standardPlayers.first.id,
                contractId: base.finances
                    .contractForPlayer(first.roster.standardPlayers.first.id)!
                    .id,
              ),
            ],
            fromSecond: [
              (
                playerId: second.roster.standardPlayers.first.id,
                contractId: base.finances
                    .contractForPlayer(second.roster.standardPlayers.first.id)!
                    .id,
              ),
            ],
            futurePicksFromFirst: [
              _futurePick(base, draftYear: 3, round: 1, originalOwner: _teamA),
              _futurePick(base, draftYear: 4, round: 1, originalOwner: _teamA),
            ],
            futurePicksFromSecond: [
              _futurePick(base, draftYear: 3, round: 2, originalOwner: _teamB),
            ],
          ),
          expectedTeam: _teamA,
          expectedYearsDetail: '3 and 4',
        );

        // 11. Pre-draft horizon advancement & rollover horizon advancement + mixed materialized (Y1) and future (Y2) R1s:
        // In Y1 pre-draft (H=[1,2,3,4]), trading BOTH materialized Y1 R1 and future Y2 R1 fails Stepien on "1 and 2".
        final y1Pick = y1PreDraft.draftOrder.round1Picks.firstWhere(
          (p) => p.currentOwnerTeamId == _teamA,
        );
        expectStepienReject(
          y1PreDraft,
          PlayerTradeProposal(
            careerId: y1PreDraft.id,
            seasonYear: 1,
            expectedTradeCount: 0,
            firstTeam: _teamA,
            secondTeam: _teamB,
            picksFromFirst: [
              (
                draftYear: 1,
                overallPick: y1Pick.overallPick,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromFirst: [
              _futurePick(
                y1PreDraft,
                draftYear: 2,
                round: 1,
                originalOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: [
              _futurePick(
                y1PreDraft,
                draftYear: 2,
                round: 2,
                originalOwner: _teamB,
              ),
            ],
          ),
          expectedTeam: _teamA,
          expectedYearsDetail: '1 and 2',
        );

        // Trading materialized Y1 R1 + future Y3 R1 leaves {2, 4} -> ALLOWED!
        final tradedY1 = PlayerTradeService.buildCandidate(
          y1PreDraft,
          PlayerTradeProposal(
            careerId: y1PreDraft.id,
            seasonYear: 1,
            expectedTradeCount: 0,
            firstTeam: _teamA,
            secondTeam: _teamB,
            picksFromFirst: [
              (
                draftYear: 1,
                overallPick: y1Pick.overallPick,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: [
              _futurePick(
                y1PreDraft,
                draftYear: 2,
                round: 2,
                originalOwner: _teamB,
              ),
            ],
          ),
        );
        expect(_round1YearsForTeam(tradedY1, _teamA), [2, 3, 4]);

        // While Draft 1 is still unstarted, trying to trade Y2 R1 (leaving Y1=0, Y2=0) is REJECTED ("1 and 2").
        expectStepienReject(
          tradedY1,
          PlayerTradeProposal(
            careerId: tradedY1.id,
            seasonYear: 1,
            expectedTradeCount: tradedY1.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: [
              _futurePick(
                tradedY1,
                draftYear: 2,
                round: 1,
                originalOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: [
              _futurePick(
                tradedY1,
                draftYear: 3,
                round: 2,
                originalOwner: _teamB,
              ),
            ],
          ),
          expectedTeam: _teamA,
          expectedYearsDetail: '1 and 2',
        );

        // Once Draft 1 completes and FA closes, H advances to [2,3,4,5] -> Year 1 exits, Year 5 enters -> trading Y2 R1 is ALLOWED!
        final afterDraft1Done = _completePostDraftMarket(
          _signCompletedRookies(_completeDraft(tradedY1)),
        );
        final y2AllowedAfterDraft1 = PlayerTradeService.buildCandidate(
          afterDraft1Done,
          PlayerTradeProposal(
            careerId: afterDraft1Done.id,
            seasonYear: 1,
            expectedTradeCount: afterDraft1Done.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: [
              _futurePick(
                afterDraft1Done,
                draftYear: 2,
                round: 1,
                originalOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: [
              _futurePick(
                afterDraft1Done,
                draftYear: 3,
                round: 2,
                originalOwner: _teamB,
              ),
            ],
          ),
        );
        expect(_round1YearsForTeam(y2AllowedAfterDraft1, _teamA), [3, 4, 5]);
        _expectGlobalConservation(y2AllowedAfterDraft1);

        // After Season 1->2 rollover (Y=2 pre-draft, H=[2,3,4,5]), materialized Y2 R1(B) is in draftOrder
        // while future Y3 R1(B) is in futureDraftPicks; trading both in Y2 pre-draft triggers "2 and 3".
        expectStepienReject(
          y2PreDraft,
          PlayerTradeProposal(
            careerId: y2PreDraft.id,
            seasonYear: 2,
            expectedTradeCount: y2PreDraft.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamB,
            picksFromSecond: [
              (
                draftYear: 2,
                overallPick: y2PreDraft.draftOrder.round1Picks
                    .firstWhere((p) => p.currentOwnerTeamId == _teamB)
                    .overallPick,
                expectedOwner: _teamB,
              ),
            ],
            futurePicksFromFirst: [
              _futurePick(
                y2PreDraft,
                draftYear: 3,
                round: 2,
                originalOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: [
              _futurePick(
                y2PreDraft,
                draftYear: 3,
                round: 1,
                originalOwner: _teamB,
              ),
            ],
          ),
          expectedTeam: _teamB,
          expectedYearsDetail: '2 and 3',
        );

        // 12. Partially completed draft locks trading cleanly (`windowClosed`).
        final partialDraft = _draftThroughCount(y1PreDraft, 15);
        expect(
          () => PlayerTradeService.buildCandidate(
            partialDraft,
            PlayerTradeProposal(
              careerId: partialDraft.id,
              seasonYear: 1,
              expectedTradeCount: partialDraft.tradeHistory.length,
              firstTeam: _teamA,
              secondTeam: _teamB,
              futurePicksFromFirst: [
                _futurePick(
                  partialDraft,
                  draftYear: 2,
                  round: 2,
                  originalOwner: _teamA,
                ),
              ],
              futurePicksFromSecond: [
                _futurePick(
                  partialDraft,
                  draftYear: 2,
                  round: 2,
                  originalOwner: _teamB,
                ),
              ],
            ),
          ),
          throwsA(
            isA<PlayerTradeRejected>().having(
              (e) => e.reason,
              'reason',
              PlayerTradeRejection.windowClosed,
            ),
          ),
        );
      },
      timeout: const Timeout(Duration(minutes: 4)),
    );
  });

  group('ALPHA-02B-T03 valuation gate & trade-window integration', () {
    test(
      'evaluates future-pick proposals via active TradeValuation v2 while preserving legacy v1 gate and structural checks',
      () {
        final validFutureProposal = PlayerTradeProposal(
          careerId: y1PreDraft.id,
          seasonYear: 1,
          expectedTradeCount: 0,
          firstTeam: _teamA,
          secondTeam: _teamB,
          futurePicksFromFirst: [
            _futurePick(
              y1PreDraft,
              draftYear: 2,
              round: 2,
              originalOwner: _teamA,
            ),
          ],
          futurePicksFromSecond: [
            _futurePick(
              y1PreDraft,
              draftYear: 2,
              round: 2,
              originalOwner: _teamB,
            ),
          ],
        );
        final candidate = PlayerTradeService.buildCandidate(
          y1PreDraft,
          validFutureProposal,
        );
        final v2Eval = TradeValuationService.evaluate(
          y1PreDraft,
          validFutureProposal,
          candidate,
        );
        expect(v2Eval.valuationVersion, 2);
        expect(v2Eval.balancingRevision, 2);
        final v2Quote = TradeOfferService.evaluate(
          y1PreDraft,
          validFutureProposal,
        );
        expect(v2Quote.status, isNot(TradeOfferStatus.illegal));
        expect(v2Quote.valuationVersion, 2);
        expect(v2Quote.balancingRevision, 2);
        expect(v2Quote.valuation?.score, v2Eval.score);
        expect(
          () => TradeValuationService.evaluateLegacyV1(
            y1PreDraft,
            validFutureProposal,
            candidate,
          ),
          throwsUnsupportedError,
        );

        // Illegal Stepien future-pick proposal still returns TradeOfferStatus.illegal cleanly before valuation.
        final illegalStepienProposal = PlayerTradeProposal(
          careerId: y1PreDraft.id,
          seasonYear: 1,
          expectedTradeCount: 0,
          firstTeam: _teamA,
          secondTeam: _teamB,
          futurePicksFromFirst: [
            _futurePick(
              y1PreDraft,
              draftYear: 2,
              round: 1,
              originalOwner: _teamA,
            ),
            _futurePick(
              y1PreDraft,
              draftYear: 3,
              round: 1,
              originalOwner: _teamA,
            ),
          ],
          futurePicksFromSecond: [
            _futurePick(
              y1PreDraft,
              draftYear: 2,
              round: 2,
              originalOwner: _teamB,
            ),
          ],
        );
        final illegalQuote = TradeOfferService.evaluate(
          y1PreDraft,
          illegalStepienProposal,
        );
        expect(illegalQuote.status, TradeOfferStatus.illegal);
        expect(illegalQuote.legalReason, PlayerTradeRejection.stepienRule);
      },
    );

    test(
      'regular-season Round 55 open, Round 56 closed, and mixed player+future-pick preserves stats and stints',
      () {
        final r55 = completedRegularSeasonThrough(
          y1RegularSeason,
          completedRounds: 55,
        );
        expect(CareerTradeWindowPolicy.evaluate(r55).isOpen, isTrue);

        final found = _findMixedPlayerAndFuturePickTrade(
          r55,
          secondTeam: _teamB,
          futureFromFirst: [
            _futurePick(r55, draftYear: 5, round: 2, originalOwner: _teamA),
          ],
          futureFromSecond: [
            _futurePick(r55, draftYear: 5, round: 2, originalOwner: _teamB),
          ],
        );
        expect(found, isNotNull);
        final tradedR55 = found!.$2;
        expect(tradedR55.tradeHistory.last.phase, CareerPhase.regularSeason);
        expect(tradedR55.tradeHistory.last.completedRounds, 55);
        // Historical game results & player stints remain untouched after mixed trade at Round 55.
        expect(
          identical(tradedR55.regularSeasonState, r55.regularSeasonState),
          isTrue,
        );
        expect(
          tradedR55.regularSeasonState!.gameResults.map(
            (k, v) => MapEntry(k, v.toJson()),
          ),
          equals(
            r55.regularSeasonState!.gameResults.map(
              (k, v) => MapEntry(k, v.toJson()),
            ),
          ),
        );

        final r56 = const RegularSeasonRoundService().simulateNextRound(
          tradedR55,
          expectedRoundNumber: 56,
        );
        expect(
          CareerTradeWindowPolicy.evaluate(r56).reason,
          TradeWindowClosureReason.deadlinePassed,
        );
        expect(
          () => PlayerTradeService.buildCandidate(
            r56,
            PlayerTradeProposal(
              careerId: r56.id,
              seasonYear: 1,
              expectedTradeCount: r56.tradeHistory.length,
              firstTeam: _teamA,
              secondTeam: _teamB,
              futurePicksFromFirst: [
                _futurePick(r56, draftYear: 4, round: 2, originalOwner: _teamA),
              ],
              futurePicksFromSecond: [
                _futurePick(r56, draftYear: 4, round: 2, originalOwner: _teamB),
              ],
            ),
          ),
          throwsA(
            isA<PlayerTradeRejected>().having(
              (e) => e.reason,
              'reason',
              PlayerTradeRejection.windowClosed,
            ),
          ),
        );
      },
    );
  });

  group('ALPHA-02B-T03 multi-season cross-season lineage lifecycle', () {
    test(
      'traces Y3 R1 from Y1 futurePick -> save/reload -> Y1 draft -> Y2 retransfer -> Y3 materialization -> Y3 pick trade -> draft selection -> rights -> Y4 archive',
      () {
        const origin = TeamId('team-5');
        // Year 1 pre-draft: origin trades Y3 R1(origin) to user (_teamA) for _teamA Y3 R2.
        var y1 = PlayerTradeService.buildCandidate(
          y1PreDraft,
          PlayerTradeProposal(
            careerId: y1PreDraft.id,
            seasonYear: 1,
            expectedTradeCount: 0,
            firstTeam: _teamA,
            secondTeam: origin,
            futurePicksFromFirst: const [
              (
                draftYear: 3,
                round: 2,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 3,
                round: 1,
                originalOwner: origin,
                expectedOwner: origin,
              ),
            ],
          ),
        );
        expect(
          y1.futureDraftPicks
              .byLogicalId('logicalPick:3:r1:${origin.value}')!
              .currentOwnerTeamId,
          _teamA,
        );

        // Year 1 save/reload round-trip + draft completion (+Y5 replenishment).
        y1 = GmCareerCodec.decode(GmCareerCodec.encode(y1));
        y1 = _completePostDraftMarket(
          _signCompletedRookies(_completeDraft(y1)),
        );
        _expectGlobalConservation(y1);

        // Year 1 season completion -> Year 2 rollover.
        final y1Roll = const SeasonRolloverService().prepareArchiveAndRollover(
          current: completeSeason(
            scheduledSeason(_clearFromMarketComplete(y1)),
          ),
        );
        var y2 = y1Roll.rolloverResult.nextCareer;
        expect(y2.currentYear, 2);
        expect(
          y2.futureDraftPicks
              .byLogicalId('logicalPick:3:r1:${origin.value}')!
              .currentOwnerTeamId,
          _teamA,
        );

        // Year 2 regular season (Round 0): user (_teamA) re-trades Y3 R1(origin) -> _teamB as futurePick!
        y2 = scheduledSeason(
          clearOffseason(_signCompletedRookies(_completeDraft(y2))),
        );
        y2 = PlayerTradeService.buildCandidate(
          y2,
          PlayerTradeProposal(
            careerId: y2.id,
            seasonYear: 2,
            expectedTradeCount: y2.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: const [
              (
                draftYear: 3,
                round: 1,
                originalOwner: origin,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 4,
                round: 2,
                originalOwner: _teamB,
                expectedOwner: _teamB,
              ),
            ],
          ),
        );
        expect(
          y2.futureDraftPicks
              .byLogicalId('logicalPick:3:r1:${origin.value}')!
              .currentOwnerTeamId,
          _teamB,
        );

        // Finish Year 2 and roll over to Year 3 -> Y3 R1(origin) materializes owned by _teamB!
        final y2Roll = const SeasonRolloverService().prepareArchiveAndRollover(
          current: completeSeason(y2),
        );
        var y3 = y2Roll.rolloverResult.nextCareer;
        expect(y3.currentYear, 3);
        _expectGlobalConservation(y3);
        final y3Pick = y3.draftOrder.round1Picks.singleWhere(
          (p) => p.originalOwnerTeamId == origin,
        );
        expect(y3Pick.currentOwnerTeamId, _teamB);

        // Year 3 pre-draft: materialized pick trade _teamB -> _teamC? Must involve user (_teamA), so _teamB -> _teamA!
        y3 = PlayerTradeService.buildCandidate(
          y3,
          PlayerTradeProposal(
            careerId: y3.id,
            seasonYear: 3,
            expectedTradeCount: y3.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: const [
              (
                draftYear: 4,
                round: 2,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
            ],
            picksFromSecond: [
              (
                draftYear: 3,
                overallPick: y3Pick.overallPick,
                expectedOwner: _teamB,
              ),
            ],
          ),
        );
        expect(
          y3.draftOrder.pickAt(y3Pick.overallPick).currentOwnerTeamId,
          _teamA,
        );
        final y3ReceiptAsset = y3.tradeHistory.last.assets.singleWhere(
          (a) => a.logicalPickId == 'logicalPick:3:r1:${origin.value}',
        );
        expect(y3ReceiptAsset.kind, TradeAssetKind.pick);
        // Save/reload right before Draft 3 confirms futurePick -> pick lineage round-trips deterministically.
        final encodedY3PreDraft = GmCareerCodec.encode(y3);
        y3 = GmCareerCodec.decode(encodedY3PreDraft);
        expect(GmCareerCodec.encode(y3), encodedY3PreDraft);

        // Draft 3 completes; _teamA selects at origin's Y3 R1 slot and receives DraftRights.
        y3 = _signCompletedRookies(_completeDraft(y3));
        final y3Selection =
            y3.draftExecutionState.selections[y3Pick.overallPick - 1];
        expect(y3Selection.originalOwnerTeamId, origin);
        expect(y3Selection.selectingTeamId, _teamA);
        expect(
          y3.rookieSigningLedger.forPlayer(y3Selection.prospectId)?.teamId ??
              y3
                  .draftExecutionState
                  .draftRights[y3Selection.prospectId.value]!
                  .owningTeamId,
          _teamA,
        );

        // Roll over to Year 4 -> historical marketHistory[3] & SeasonHistoryRecord preserved cleanly!
        y3 = _clearOffseasonWithUserFAs(y3);
        final y3Roll = const SeasonRolloverService().prepareArchiveAndRollover(
          current: completeSeason(scheduledSeason(y3)),
        );
        final y4 = y3Roll.rolloverResult.nextCareer;
        expect(y4.currentYear, 4);
        _expectGlobalConservation(y4);
        final mh3 = y4.marketHistory.singleWhere((m) => m.seasonYear == 3);
        expect(
          mh3.draftOrder.pickAt(y3Pick.overallPick).originalOwnerTeamId,
          origin,
        );
        expect(
          mh3.draftOrder.pickAt(y3Pick.overallPick).currentOwnerTeamId,
          _teamA,
        );
        expect(
          mh3
              .draftExecutionState
              .selections[y3Pick.overallPick - 1]
              .selectingTeamId,
          _teamA,
        );
        expect(
          GmCareerCodec.encode(GmCareerCodec.decode(GmCareerCodec.encode(y4))),
          GmCareerCodec.encode(y4),
        );
      },
      timeout: const Timeout(Duration(minutes: 4)),
    );
  });

  group('ALPHA-02B-T03 negative & provenance fail-closed suite', () {
    test(
      'rejects every invalid proposal, stale/mixed/obsolete asset, broken chain, and unexplained ownership preserving prior state',
      () {
        final baselineEncoded = GmCareerCodec.encode(y1PreDraft);

        void expectRejected(
          GmCareer career,
          PlayerTradeProposal proposal,
          PlayerTradeRejection expectedReason,
        ) {
          final before = GmCareerCodec.encode(career);
          expect(
            () => PlayerTradeService.buildCandidate(career, proposal),
            throwsA(
              isA<PlayerTradeRejected>().having(
                (e) => e.reason,
                'reason',
                expectedReason,
              ),
            ),
          );
          expect(GmCareerCodec.encode(career), before);
        }

        // 1. Unknown future pick (year outside horizon).
        expectRejected(
          y1PreDraft,
          PlayerTradeProposal(
            careerId: y1PreDraft.id,
            seasonYear: 1,
            expectedTradeCount: 0,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: const [
              (
                draftYear: 5,
                round: 2,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamB,
                expectedOwner: _teamB,
              ),
            ],
          ),
          PlayerTradeRejection.unavailableAsset,
        );

        // 2. Obsolete current-year future pick / draftYear <= currentYear.
        expectRejected(
          y1PreDraft,
          PlayerTradeProposal(
            careerId: y1PreDraft.id,
            seasonYear: 1,
            expectedTradeCount: 0,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: const [
              (
                draftYear: 1,
                round: 2,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamB,
                expectedOwner: _teamB,
              ),
            ],
          ),
          PlayerTradeRejection.unavailableAsset,
        );

        // 3. Unsupported round.
        expectRejected(
          y1PreDraft,
          PlayerTradeProposal(
            careerId: y1PreDraft.id,
            seasonYear: 1,
            expectedTradeCount: 0,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: const [
              (
                draftYear: 2,
                round: 3,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamB,
                expectedOwner: _teamB,
              ),
            ],
          ),
          PlayerTradeRejection.unavailableAsset,
        );

        // 4. Wrong sending franchise / stale expectedOwner.
        expectRejected(
          y1PreDraft,
          PlayerTradeProposal(
            careerId: y1PreDraft.id,
            seasonYear: 1,
            expectedTradeCount: 0,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamB,
                expectedOwner: _teamB,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamB,
                expectedOwner: _teamB,
              ),
            ],
          ),
          PlayerTradeRejection.duplicateAsset,
        );
        expectRejected(
          y1PreDraft,
          PlayerTradeProposal(
            careerId: y1PreDraft.id,
            seasonYear: 1,
            expectedTradeCount: 0,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamC,
                expectedOwner: _teamC,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamB,
                expectedOwner: _teamB,
              ),
            ],
          ),
          PlayerTradeRejection.staleOwnership,
        );

        // 5. Invalid recipient (unknown team / same team).
        expectRejected(
          y1PreDraft,
          PlayerTradeProposal(
            careerId: y1PreDraft.id,
            seasonYear: 1,
            expectedTradeCount: 0,
            firstTeam: _teamA,
            secondTeam: const TeamId('team-99'),
            futurePicksFromFirst: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: TeamId('team-99'),
                expectedOwner: TeamId('team-99'),
              ),
            ],
          ),
          PlayerTradeRejection.invalidFranchises,
        );
        expectRejected(
          y1PreDraft,
          PlayerTradeProposal(
            careerId: y1PreDraft.id,
            seasonYear: 1,
            expectedTradeCount: 0,
            firstTeam: _teamA,
            secondTeam: _teamA,
            futurePicksFromFirst: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 3,
                round: 2,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
            ],
          ),
          PlayerTradeRejection.invalidFranchises,
        );

        // 6. Duplicate outgoing pick & same asset on both sides.
        expectRejected(
          y1PreDraft,
          PlayerTradeProposal(
            careerId: y1PreDraft.id,
            seasonYear: 1,
            expectedTradeCount: 0,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamB,
                expectedOwner: _teamB,
              ),
            ],
          ),
          PlayerTradeRejection.duplicateAsset,
        );

        // 7. Mixed representation of one logical pick (DraftPick + FutureDraftPick).
        final y1Slot1 = y1PreDraft.draftOrder.round1Picks.firstWhere(
          (p) => p.currentOwnerTeamId == _teamA,
        );
        expectRejected(
          y1PreDraft,
          PlayerTradeProposal(
            careerId: y1PreDraft.id,
            seasonYear: 1,
            expectedTradeCount: 0,
            firstTeam: _teamA,
            secondTeam: _teamB,
            picksFromFirst: [
              (
                draftYear: 1,
                overallPick: y1Slot1.overallPick,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromFirst: [
              (
                draftYear: 1,
                round: 1,
                originalOwner: y1Slot1.originalOwnerTeamId,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamB,
                expectedOwner: _teamB,
              ),
            ],
          ),
          PlayerTradeRejection.duplicateAsset,
        );

        // 8. Consumed materialized draft pick after completion.
        expectRejected(
          y1PostDraft,
          PlayerTradeProposal(
            careerId: y1PostDraft.id,
            seasonYear: 1,
            expectedTradeCount: y1PostDraft.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamB,
            picksFromFirst: [
              (
                draftYear: 1,
                overallPick: y1Slot1.overallPick,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamB,
                expectedOwner: _teamB,
              ),
            ],
          ),
          PlayerTradeRejection.unavailableAsset,
        );

        // 9. Stale proposal after ownership change, duplicate replay (`alreadyTraded`), and stale materialization.
        final validProposal = PlayerTradeProposal(
          careerId: y1PreDraft.id,
          seasonYear: 1,
          expectedTradeCount: 0,
          firstTeam: _teamA,
          secondTeam: _teamB,
          futurePicksFromFirst: const [
            (
              draftYear: 2,
              round: 2,
              originalOwner: _teamA,
              expectedOwner: _teamA,
            ),
          ],
          futurePicksFromSecond: const [
            (
              draftYear: 2,
              round: 2,
              originalOwner: _teamB,
              expectedOwner: _teamB,
            ),
          ],
        );
        final afterFirst = PlayerTradeService.buildCandidate(
          y1PreDraft,
          validProposal,
        );
        // Duplicate replay of same proposal.
        expectRejected(
          afterFirst,
          validProposal,
          PlayerTradeRejection.staleProposal,
        );
        // Updated tradeCount still blocks same-season re-trade (`alreadyTraded`).
        expectRejected(
          afterFirst,
          PlayerTradeProposal(
            careerId: afterFirst.id,
            seasonYear: 1,
            expectedTradeCount: 1,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamB,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamA,
                expectedOwner: _teamB,
              ),
            ],
          ),
          PlayerTradeRejection.alreadyTraded,
        );
        // Stale proposal following materialization (trying to use Y1-time futurePick for draftYear: 2 on Y2 pre-draft).
        expectRejected(
          y2PreDraft,
          PlayerTradeProposal(
            careerId: y2PreDraft.id,
            seasonYear: 2,
            expectedTradeCount: y2PreDraft.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 3,
                round: 2,
                originalOwner: _teamB,
                expectedOwner: _teamB,
              ),
            ],
          ),
          PlayerTradeRejection.unavailableAsset,
        );

        // 10. Invalid mixed player/pick trade rolls back atomically (roster overflow or cap overage).
        final overloadedFirst = y1PreDraft.userTeam.roster.standardPlayers
            .take(7)
            .toList();
        final oneSecond = y1PreDraft.league.teams
            .firstWhere((t) => t.id == _teamB)
            .roster
            .standardPlayers
            .first;
        expectRejected(
          y1PreDraft,
          PlayerTradeProposal(
            careerId: y1PreDraft.id,
            seasonYear: 1,
            expectedTradeCount: 0,
            firstTeam: _teamA,
            secondTeam: _teamB,
            fromFirst: [
              for (final p in overloadedFirst)
                (
                  playerId: p.id,
                  contractId: y1PreDraft.finances.contractForPlayer(p.id)!.id,
                ),
            ],
            fromSecond: [
              (
                playerId: oneSecond.id,
                contractId: y1PreDraft.finances
                    .contractForPlayer(oneSecond.id)!
                    .id,
              ),
            ],
            futurePicksFromFirst: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamB,
                expectedOwner: _teamB,
              ),
            ],
          ),
          PlayerTradeRejection.rosterLimit,
        );

        // 11. Malformed receipt, broken ownership chains, contradictory materialized ownership, & unexplained ownership fail closed.
        final validJson =
            jsonDecode(GmCareerCodec.encode(afterFirst))
                as Map<String, dynamic>;
        // Malformed futurePick receipt containing speculative overallPick.
        final malformedReceipt = Map<String, dynamic>.of(validJson);
        final brokenTrades = List<Map<String, dynamic>>.from(
          (malformedReceipt['tradeHistory'] as List)
              .cast<Map<String, dynamic>>(),
        );
        final brokenAssets = List<Map<String, dynamic>>.from(
          (brokenTrades.first['assets'] as List).cast<Map<String, dynamic>>(),
        );
        brokenAssets[0] = Map<String, dynamic>.of(brokenAssets[0])
          ..['overallPick'] = 1;
        brokenTrades[0] = Map<String, dynamic>.of(brokenTrades[0])
          ..['assets'] = brokenAssets;
        malformedReceipt['tradeHistory'] = brokenTrades;
        expect(
          () => GmCareerCodec.decode(jsonEncode(malformedReceipt)),
          throwsFormatException,
        );

        // Unexplained ownership in futureDraftPicks (empty tradeHistory, mutated owner).
        final emptyBaselineMap =
            jsonDecode(baselineEncoded) as Map<String, dynamic>;
        final tamperedFuture = Map<String, dynamic>.of(emptyBaselineMap);
        final fPicks = List<Map<String, dynamic>>.from(
          (tamperedFuture['futureDraftPicks'] as List)
              .cast<Map<String, dynamic>>(),
        );
        fPicks[0] = Map<String, dynamic>.of(fPicks[0])
          ..['currentOwnerTeamId'] = 'team-9';
        tamperedFuture['futureDraftPicks'] = fPicks;
        expect(
          () => GmCareerCodec.decode(jsonEncode(tamperedFuture)),
          throwsFormatException,
        );

        // Unexplained ownership in draftOrder (empty tradeHistory, mutated owner).
        final tamperedDraftOrder = Map<String, dynamic>.of(emptyBaselineMap);
        final doMap = Map<String, dynamic>.of(
          tamperedDraftOrder['draftOrder'] as Map<String, dynamic>,
        );
        final doPicks = List<Map<String, dynamic>>.from(
          (doMap['picks'] as List).cast<Map<String, dynamic>>(),
        );
        doPicks[0] = Map<String, dynamic>.of(doPicks[0])
          ..['currentOwnerTeamId'] = 'team-9';
        doMap['picks'] = doPicks;
        tamperedDraftOrder['draftOrder'] = doMap;
        expect(
          () => GmCareerCodec.decode(jsonEncode(tamperedDraftOrder)),
          throwsFormatException,
        );

        // Broken ownership chain on cross-season futurePick -> pick (B owns after Y1, receipt claims C sent without acquiring!).
        final rollBase = y2PreDraft;
        final rollJson =
            jsonDecode(GmCareerCodec.encode(rollBase)) as Map<String, dynamic>;
        final slotForC = rollBase.draftOrder.round1Picks.firstWhere(
          (p) => p.originalOwnerTeamId == _teamC,
        );
        final brokenChainTrade = TradeRecord(
          seasonYear: 2,
          sequence: rollBase.tradeHistory.length + 1,
          phase: CareerPhase.openingOffseason,
          firstTeam: _teamA,
          secondTeam: _teamB,
          assets: [
            // _teamB tries to trade _teamC's R1 without ever acquiring it!
            TradeAssetTransfer.pick(
              draftYear: 2,
              overallPick: slotForC.overallPick,
              originalOwner: _teamC,
              from: _teamB,
              to: _teamA,
            ),
            const TradeAssetTransfer.futurePick(
              draftYear: 3,
              round: 2,
              originalOwner: _teamA,
              from: _teamA,
              to: _teamB,
            ),
          ],
          firstTeamImpact: (capPayrollDelta: 0, cashPayrollDelta: 0),
        );
        rollJson['tradeHistory'] = [
          ...(rollJson['tradeHistory'] as List),
          brokenChainTrade.toJson(),
        ];
        expect(
          () => GmCareerCodec.decode(jsonEncode(rollJson)),
          throwsFormatException,
        );
      },
    );
  });

  group('ALPHA-02B-T03-F final audit guarantees', () {
    test(
      'enforces career-season anti-retrade across phases while allowing next-season and materialized re-trades',
      () {
        // Example 1: TeamB (team-2) trades Y3 R2 -> TeamA (user, team-1) in Year 1 openingOffseason.
        final y1OpeningTraded = PlayerTradeService.buildCandidate(
          y1PreDraft,
          PlayerTradeProposal(
            careerId: y1PreDraft.id,
            seasonYear: 1,
            expectedTradeCount: 0,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: const [
              (
                draftYear: 3,
                round: 2,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 3,
                round: 2,
                originalOwner: _teamB,
                expectedOwner: _teamB,
              ),
            ],
          ),
        );

        // Example 2a: TeamA (now owning teamB's Y3 R2) cannot trade it to TeamC in same Year 1 openingOffseason.
        expect(
          () => PlayerTradeService.buildCandidate(
            y1OpeningTraded,
            PlayerTradeProposal(
              careerId: y1OpeningTraded.id,
              seasonYear: 1,
              expectedTradeCount: 1,
              firstTeam: _teamA,
              secondTeam: _teamC,
              futurePicksFromFirst: const [
                (
                  draftYear: 3,
                  round: 2,
                  originalOwner: _teamB,
                  expectedOwner: _teamA,
                ),
              ],
              futurePicksFromSecond: const [
                (
                  draftYear: 3,
                  round: 2,
                  originalOwner: _teamC,
                  expectedOwner: _teamC,
                ),
              ],
            ),
          ),
          throwsA(
            isA<PlayerTradeRejected>().having(
              (e) => e.reason,
              'reason',
              PlayerTradeRejection.alreadyTraded,
            ),
          ),
        );

        // Example 2b & 4: Advancing to Year 1 regularSeason (new phase, SAME seasonYear == 1):
        // TeamA still cannot trade to TeamC OR back to TeamB (`alreadyTraded`).
        final y1SameYearSeason = scheduledSeason(
          clearOffseason(
            _signCompletedRookies(_completeDraft(y1OpeningTraded)),
          ),
        );
        expect(
          () => PlayerTradeService.buildCandidate(
            y1SameYearSeason,
            PlayerTradeProposal(
              careerId: y1SameYearSeason.id,
              seasonYear: 1,
              expectedTradeCount: 1,
              firstTeam: _teamA,
              secondTeam: _teamB,
              futurePicksFromFirst: const [
                (
                  draftYear: 3,
                  round: 2,
                  originalOwner: _teamB,
                  expectedOwner: _teamA,
                ),
              ],
              futurePicksFromSecond: const [
                (
                  draftYear: 4,
                  round: 2,
                  originalOwner: _teamB,
                  expectedOwner: _teamB,
                ),
              ],
            ),
          ),
          throwsA(
            isA<PlayerTradeRejected>().having(
              (e) => e.reason,
              'reason',
              PlayerTradeRejection.alreadyTraded,
            ),
          ),
        );

        // Example 3 & 5: Roll over to Year 2 -> same-season restriction clears cleanly!
        // TeamA can trade both acquired Y3 R2 (as futurePick) AND materialized Y2 pick (acquired in Y1!).
        var y1AcquiredY2AndY3 = PlayerTradeService.buildCandidate(
          y1PreDraft,
          PlayerTradeProposal(
            careerId: y1PreDraft.id,
            seasonYear: 1,
            expectedTradeCount: 0,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
              (
                draftYear: 3,
                round: 2,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 2,
                round: 1,
                originalOwner: _teamB,
                expectedOwner: _teamB,
              ),
              (
                draftYear: 3,
                round: 2,
                originalOwner: _teamB,
                expectedOwner: _teamB,
              ),
            ],
          ),
        );
        final y2NextSeason = const SeasonRolloverService()
            .prepareArchiveAndRollover(
              current: completeSeason(
                scheduledSeason(
                  clearOffseason(
                    _signCompletedRookies(_completeDraft(y1AcquiredY2AndY3)),
                  ),
                ),
              ),
            )
            .rolloverResult
            .nextCareer;
        final materializedFromB = y2NextSeason.draftOrder.round1Picks
            .singleWhere((p) => p.originalOwnerTeamId == _teamB);
        expect(materializedFromB.currentOwnerTeamId, _teamA);
        final y2RetradedToC = PlayerTradeService.buildCandidate(
          y2NextSeason,
          PlayerTradeProposal(
            careerId: y2NextSeason.id,
            seasonYear: 2,
            expectedTradeCount: y2NextSeason.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamC,
            picksFromFirst: [
              (
                draftYear: 2,
                overallPick: materializedFromB.overallPick,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromFirst: const [
              (
                draftYear: 3,
                round: 2,
                originalOwner: _teamB,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 3,
                round: 2,
                originalOwner: _teamC,
                expectedOwner: _teamC,
              ),
            ],
          ),
        );
        expect(
          y2RetradedToC.draftOrder
              .pickAt(materializedFromB.overallPick)
              .currentOwnerTeamId,
          _teamC,
        );
        expect(
          y2RetradedToC.futureDraftPicks
              .byLogicalId('logicalPick:3:r2:${_teamB.value}')!
              .currentOwnerTeamId,
          _teamC,
        );
      },
      timeout: const Timeout(Duration(minutes: 4)),
    );

    test(
      'farthest Y+4 post-draft pick trade survives save/reload and pre-draft Year 2 rollover, and rejects in-season TradeAssetKind.pick receipts and mismatched quotes',
      () {
        // Trade Y+4 (draftYear 5) immediately after Draft 1 completion & FA market close.
        expect(y1PostDraft.draftExecutionState.isCompleted, isTrue);
        expect(y1PostDraft.futureDraftPicks.draftYears, [2, 3, 4, 5]);
        final y1WithY5Trade = PlayerTradeService.buildCandidate(
          y1PostDraft,
          PlayerTradeProposal(
            careerId: y1PostDraft.id,
            seasonYear: 1,
            expectedTradeCount: y1PostDraft.tradeHistory.length,
            firstTeam: _teamA,
            secondTeam: _teamB,
            futurePicksFromFirst: const [
              (
                draftYear: 5,
                round: 1,
                originalOwner: _teamA,
                expectedOwner: _teamA,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 5,
                round: 1,
                originalOwner: _teamB,
                expectedOwner: _teamB,
              ),
            ],
          ),
        );
        final y1Reloaded = GmCareerCodec.decode(
          GmCareerCodec.encode(y1WithY5Trade),
        );
        expect(
          y1Reloaded.futureDraftPicks
              .byLogicalId('logicalPick:5:r1:${_teamA.value}')!
              .currentOwnerTeamId,
          _teamB,
        );

        // Roll over to Year 2 pre-draft (draftExecutionState.isCompleted == false):
        // Year 1 receipt with draftYear 5 remains valid even though Year 2 draft is unstarted.
        final y2AfterY5Trade = const SeasonRolloverService()
            .prepareArchiveAndRollover(
              current: completeSeason(
                scheduledSeason(_clearFromMarketComplete(y1Reloaded)),
              ),
            )
            .rolloverResult
            .nextCareer;
        expect(y2AfterY5Trade.currentYear, 2);
        expect(y2AfterY5Trade.draftExecutionState.isCompleted, isFalse);
        expect(
          GmCareerCodec.decode(GmCareerCodec.encode(y2AfterY5Trade))
              .futureDraftPicks
              .byLogicalId('logicalPick:5:r1:${_teamA.value}')!
              .currentOwnerTeamId,
          _teamB,
        );

        // Baseline T02 v31 compatibility: empty history, materialized pick receipt + consumed selection + historical DraftRights remain loadable.
        final baselineSlot = y1PreDraft.draftOrder.round2Picks.firstWhere(
          (p) => p.currentOwnerTeamId == _teamA,
        );
        final partnerSlot = y1PreDraft.draftOrder.round2Picks.firstWhere(
          (p) => p.currentOwnerTeamId == _teamB,
        );
        final t02CompatCareer = _completePostDraftMarket(
          _signCompletedRookies(
            _completeDraft(
              PlayerTradeService.buildCandidate(
                y1PreDraft,
                PlayerTradeProposal(
                  careerId: y1PreDraft.id,
                  seasonYear: 1,
                  expectedTradeCount: 0,
                  firstTeam: _teamA,
                  secondTeam: _teamB,
                  picksFromFirst: [
                    (
                      draftYear: 1,
                      overallPick: baselineSlot.overallPick,
                      expectedOwner: _teamA,
                    ),
                  ],
                  picksFromSecond: [
                    (
                      draftYear: 1,
                      overallPick: partnerSlot.overallPick,
                      expectedOwner: _teamB,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        final compatDecoded = GmCareerCodec.decode(
          GmCareerCodec.encode(t02CompatCareer),
        );
        expect(compatDecoded.tradeHistory, hasLength(1));

        // Forged TradeAssetKind.pick inside regularSeason TradeRecord throws FormatException.
        expect(
          () => TradeRecord(
            seasonYear: 1,
            sequence: 1,
            phase: CareerPhase.regularSeason,
            completedRounds: 0,
            firstTeam: _teamA,
            secondTeam: _teamB,
            assets: [
              TradeAssetTransfer.pick(
                draftYear: 1,
                overallPick: baselineSlot.overallPick,
                originalOwner: _teamA,
                from: _teamA,
                to: _teamB,
              ),
              TradeAssetTransfer.pick(
                draftYear: 1,
                overallPick: partnerSlot.overallPick,
                originalOwner: _teamB,
                from: _teamB,
                to: _teamA,
              ),
            ],
            firstTeamImpact: (capPayrollDelta: 0, cashPayrollDelta: 0),
          ),
          throwsFormatException,
        );

        // Mismatched / illegal / forged quotes cannot execute future-pick proposals via TradeOfferService.
        final pickA1 = y1PreDraft.draftOrder.round1Picks.firstWhere(
          (p) => p.currentOwnerTeamId == _teamA,
        );
        final pickB2 = y1PreDraft.draftOrder.round2Picks.firstWhere(
          (p) => p.currentOwnerTeamId == _teamB,
        );
        final acceptedM012Quote = TradeOfferService.evaluate(
          y1PreDraft,
          PlayerTradeProposal(
            careerId: y1PreDraft.id,
            seasonYear: 1,
            expectedTradeCount: 0,
            firstTeam: _teamA,
            secondTeam: _teamB,
            picksFromFirst: [
              (
                draftYear: 1,
                overallPick: pickA1.overallPick,
                expectedOwner: _teamA,
              ),
            ],
            picksFromSecond: [
              (
                draftYear: 1,
                overallPick: pickB2.overallPick,
                expectedOwner: _teamB,
              ),
            ],
          ),
        );
        expect(acceptedM012Quote.status, TradeOfferStatus.legalAccepted);
        final futureProposal = PlayerTradeProposal(
          careerId: y1PreDraft.id,
          seasonYear: 1,
          expectedTradeCount: 0,
          firstTeam: _teamA,
          secondTeam: _teamB,
          futurePicksFromFirst: const [
            (
              draftYear: 2,
              round: 2,
              originalOwner: _teamA,
              expectedOwner: _teamA,
            ),
          ],
          futurePicksFromSecond: const [
            (
              draftYear: 2,
              round: 2,
              originalOwner: _teamB,
              expectedOwner: _teamB,
            ),
          ],
        );
        expect(
          () => TradeOfferService.executeAccepted(
            y1PreDraft,
            futureProposal,
            acceptedM012Quote,
          ),
          throwsA(isA<TradeQuoteRejected>()),
        );
      },
      timeout: const Timeout(Duration(minutes: 4)),
    );
  });
}

(PlayerTradeProposal, GmCareer)? _findPlayerForFuturePick(GmCareer career) {
  final first = career.league.teams.firstWhere(
    (t) => t.id == career.userFranchiseId,
  );
  final second = career.league.teams.firstWhere((t) => t.id == _teamB);
  for (final outPlayer in first.roster.standardPlayers) {
    final proposal = PlayerTradeProposal(
      careerId: career.id,
      seasonYear: career.currentYear,
      expectedTradeCount: career.tradeHistory.length,
      firstTeam: first.id,
      secondTeam: second.id,
      fromFirst: [
        (
          playerId: outPlayer.id,
          contractId: career.finances.contractForPlayer(outPlayer.id)!.id,
        ),
      ],
      futurePicksFromSecond: [
        _futurePick(career, draftYear: 2, round: 1, originalOwner: second.id),
      ],
    );
    try {
      return (proposal, PlayerTradeService.buildCandidate(career, proposal));
    } on PlayerTradeRejected {
      continue;
    }
  }
  return null;
}

GmCareer _completePostDraftMarket(GmCareer career) {
  const market = FreeAgentMarketService();
  var next = career;
  for (var round = 0; round < 2; round++) {
    next = market.startRound(next);
    next = market.prepareResolution(next);
    while (next.freeAgentMarket.isResolvable) {
      next = market.resolveNext(next);
    }
  }
  return next;
}

GmCareer _clearFromMarketComplete(GmCareer career) {
  const clearance = OffseasonClearanceService();
  const hardship = HardshipSettlementService();
  var next = clearance.start(career);
  next = clearance.prepare(next);
  while (next.offseasonClearance.isResolvable) {
    next = clearance.resolveNext(next);
  }
  next = hardship.prepare(next, humanParticipationConfirmed: true);
  while (next.hardshipSettlement.isResolvable) {
    next = hardship.resolveNext(next);
  }
  return clearance.markCleared(next);
}

GmCareer _clearOffseasonWithUserFAs(GmCareer career) {
  const market = FreeAgentMarketService();
  const marketValue = FreeAgentMarketValueService();
  const submission = FreeAgentOfferSubmissionService();
  var next = market.startRound(career);
  final byAffordable = next.freeAgentPool.entries.toList()
    ..sort(
      (a, b) => a.player.attributes.overallRating.compareTo(
        b.player.attributes.overallRating,
      ),
    );
  for (final pos in Position.values) {
    if (next.userTeam.roster.covers(pos)) continue;
    for (final entry in byAffordable) {
      if (entry.player.position != pos) continue;
      final est = marketValue.estimate(entry.toPublicView());
      final res = submission.submit(
        career: next,
        teamId: next.userFranchiseId,
        freeAgentId: entry.player.id,
        category: RosterCategory.standard,
        durationYears: 1,
        agreedFirstYearSalary: est.acceptableMaximum,
      );
      if (res.status == FreeAgentOfferSubmissionStatus.accepted) {
        next = res.career;
        break;
      }
    }
  }
  while (next.userTeam.roster.standardCount <
      RosterRules.minRegularSeasonStandard) {
    var added = false;
    final remainingPool = next.freeAgentPool.entries.toList()
      ..sort(
        (a, b) => a.player.attributes.overallRating.compareTo(
          b.player.attributes.overallRating,
        ),
      );
    for (final entry in remainingPool) {
      final est = marketValue.estimate(entry.toPublicView());
      final res = submission.submit(
        career: next,
        teamId: next.userFranchiseId,
        freeAgentId: entry.player.id,
        category: RosterCategory.standard,
        durationYears: 1,
        agreedFirstYearSalary: est.acceptableMaximum,
      );
      if (res.status == FreeAgentOfferSubmissionStatus.accepted) {
        next = res.career;
        added = true;
        break;
      }
    }
    if (!added) break;
  }
  next = market.prepareResolution(next);
  while (next.freeAgentMarket.isResolvable) {
    next = market.resolveNext(next);
  }
  next = market.startRound(next);
  next = market.prepareResolution(next);
  while (next.freeAgentMarket.isResolvable) {
    next = market.resolveNext(next);
  }
  return _clearFromMarketComplete(next);
}
