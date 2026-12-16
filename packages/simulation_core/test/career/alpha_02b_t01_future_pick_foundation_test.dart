import 'dart:convert';

import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:test/test.dart';

import '../support/career_season_fixtures.dart';

void main() {
  group('ALPHA-02B-T01 new career initialization', () {
    test(
      'all starting situations receive deterministic 180-pick inventory without RNG impact',
      () {
        for (final situation in FranchiseSituation.values) {
          final setupA = const CareerSetupService().generate(
            CareerSetupRequest(
              selectedTeamId: const TeamId('team-4'),
              selectedSituation: situation,
              seed: 4242,
            ),
          );
          final setupB = const CareerSetupService().generate(
            CareerSetupRequest(
              selectedTeamId: const TeamId('team-4'),
              selectedSituation: situation,
              seed: 4242,
            ),
          );
          expect(setupA.futureDraftPicks, isNotNull);
          expect(setupA.futureDraftPicks!.length, 180);
          expect(setupA.futureDraftPicks!.draftYears, [2, 3, 4]);
          expect(setupA.futureDraftPicks, equals(setupB.futureDraftPicks));
          for (final team in setupA.league.teams) {
            expect(
              setupA.futureDraftPicks!.forOriginalOwner(team.id).length,
              6,
            );
            expect(setupA.futureDraftPicks!.forCurrentOwner(team.id).length, 6);
          }
          expect(
            setupA.draftOrder!.toJson(),
            equals(setupB.draftOrder!.toJson()),
          );
          expect(
            setupA.draftClass!.toJson(),
            equals(setupB.draftClass!.toJson()),
          );
        }
      },
    );
  });

  group('ALPHA-02B-T01 TradeAssetKind.futurePick foundation', () {
    test('serializes, validates bounds, and stays rejected pre-v31', () {
      const transfer = TradeAssetTransfer.futurePick(
        draftYear: 4,
        round: 1,
        originalOwner: TeamId('team-1'),
        from: TeamId('team-1'),
        to: TeamId('team-2'),
      );
      expect(transfer.canonicalKey, 'futurePick:4:r1:team-1');
      expect(transfer.logicalPickId, 'logicalPick:4:r1:team-1');
      final json = transfer.toJson();
      expect(json.containsKey('overallPick'), isFalse);
      final decoded = TradeAssetTransfer.fromJson(json);
      expect(decoded.kind, TradeAssetKind.futurePick);
      expect(decoded.draftYear, 4);
      expect(decoded.round, 1);
      expect(decoded.originalOwner, const TeamId('team-1'));

      expect(
        () => TradeAssetTransfer.fromJson({...json, 'overallPick': 3}),
        throwsFormatException,
      );

      final receipt = TradeRecord(
        seasonYear: 1,
        sequence: 1,
        phase: CareerPhase.openingOffseason,
        completedRounds: null,
        firstTeam: const TeamId('team-1'),
        secondTeam: const TeamId('team-2'),
        assets: [
          transfer,
          const TradeAssetTransfer.futurePick(
            draftYear: 3,
            round: 2,
            originalOwner: TeamId('team-2'),
            from: TeamId('team-2'),
            to: TeamId('team-1'),
          ),
        ],
        firstTeamImpact: (capPayrollDelta: 0, cashPayrollDelta: 0),
      );
      final receiptV31 = Map<String, dynamic>.of(receipt.toJson())
        ..remove('origin')
        ..remove('initiatingTeamId')
        ..remove('marketContext');
      expect(
        () => TradeRecord.fromJson(receiptV31, schemaVersion: 30),
        throwsFormatException,
      );
      final parsedV31 = TradeRecord.fromJson(receiptV31, schemaVersion: 31);
      expect(parsedV31.assets.length, 2);

      // Current-year or beyond-horizon futurePick is invalid in TradeRecord.
      expect(
        () => TradeRecord(
          seasonYear: 2,
          sequence: 1,
          phase: CareerPhase.openingOffseason,
          firstTeam: const TeamId('team-1'),
          secondTeam: const TeamId('team-2'),
          assets: const [
            TradeAssetTransfer.futurePick(
              draftYear: 2,
              round: 1,
              originalOwner: TeamId('team-1'),
              from: TeamId('team-1'),
              to: TeamId('team-2'),
            ),
            TradeAssetTransfer.futurePick(
              draftYear: 3,
              round: 2,
              originalOwner: TeamId('team-2'),
              from: TeamId('team-2'),
              to: TeamId('team-1'),
            ),
          ],
          firstTeamImpact: (capPayrollDelta: 0, cashPayrollDelta: 0),
        ),
        throwsFormatException,
      );
    });
  });

  group('ALPHA-02B-T01 future-pick migration & compatibility', () {
    late GmCareer opening;
    late GmCareer completedDraft;
    late GmCareer regularSeason;

    setUpAll(() {
      final setup = const CareerSetupService().generate(
        const CareerSetupRequest(
          selectedTeamId: TeamId('team-1'),
          selectedSituation: FranchiseSituation.tanking,
          seed: 20261028,
        ),
      );
      opening = GmCareer.fromSetupResult(setup, id: 'fixture-team-1-20261028');
      completedDraft = preFreeAgencyOffseason();
      regularSeason = completedRegularSeasonThrough(
        scheduledSeason(clearOffseason(completedDraft)),
        completedRounds: 1,
      );
    });

    test(
      'migrates v30 pre-draft, partial, completed, regular-season, and playoff saves',
      () {
        // 1. Pre-draft with traded current-year pick preserved.
        final partner = opening.league.teams.firstWhere(
          (t) => t.id != opening.userFranchiseId,
        );
        final userPick = opening.draftOrder
            .picksForTeam(opening.userFranchiseId)
            .first;
        final partnerPick = opening.draftOrder.picksForTeam(partner.id).first;
        final preDraftWithTrade = PlayerTradeService.buildCandidate(
          opening,
          PlayerTradeProposal(
            careerId: opening.id,
            seasonYear: opening.currentYear,
            expectedTradeCount: opening.tradeHistory.length,
            firstTeam: opening.userFranchiseId,
            secondTeam: partner.id,
            picksFromFirst: [
              (
                draftYear: 1,
                overallPick: userPick.overallPick,
                expectedOwner: opening.userFranchiseId,
              ),
            ],
            picksFromSecond: [
              (
                draftYear: 1,
                overallPick: partnerPick.overallPick,
                expectedOwner: partner.id,
              ),
            ],
          ),
        );
        final preMigrated = FutureDraftPickMigration.decodeV31OrMigrate(
          GmCareerCodec.encode(preDraftWithTrade),
        );
        expect(preMigrated.futureDraftPicks.length, 180);
        expect(preMigrated.futureDraftPicks.draftYears, [2, 3, 4]);
        expect(
          preMigrated.career.draftOrder
              .pickAt(userPick.overallPick)
              .currentOwnerTeamId,
          partner.id,
        );
        expect(preMigrated.career.tradeHistory.length, 1);

        // 2. Partial draft (inProgress).
        const draftService = DraftExecutionService();
        var partial = draftService.startDraft(opening);
        for (var i = 0; i < 5; i++) {
          if (partial.draftExecutionState.isHumanTurn(
            order: partial.draftOrder,
            userTeamId: partial.userFranchiseId,
          )) {
            final prospect = partial.draftExecutionState
                .availableProspects(partial.draftClass)
                .first;
            partial = draftService.makeHumanSelection(
              career: partial,
              prospectId: prospect.id,
            );
          } else {
            partial = draftService.executeAiSelection(partial);
          }
        }
        final partialMigrated = FutureDraftPickMigration.decodeV31OrMigrate(
          GmCareerCodec.encode(partial),
        );
        expect(partialMigrated.career.draftExecutionState.isInProgress, isTrue);
        expect(partialMigrated.futureDraftPicks.length, 180);
        expect(partialMigrated.futureDraftPicks.draftYears, [2, 3, 4]);

        // 3. Completed draft (post-draft offseason).
        final completedMigrated = FutureDraftPickMigration.decodeV31OrMigrate(
          GmCareerCodec.encode(completedDraft),
        );
        expect(completedMigrated.futureDraftPicks.length, 240);
        expect(completedMigrated.futureDraftPicks.draftYears, [2, 3, 4, 5]);
        expect(
          completedMigrated.career.draftExecutionState.draftRights.length,
          60,
        );

        // 4. Regular season & RNG fingerprint preservation.
        final regMigrated = FutureDraftPickMigration.decodeV31OrMigrate(
          GmCareerCodec.encode(regularSeason),
        );
        expect(regMigrated.futureDraftPicks.length, 240);
        expect(regMigrated.futureDraftPicks.draftYears, [2, 3, 4, 5]);
        final nextFromOriginal = const RegularSeasonRoundService()
            .simulateNextRound(regularSeason, expectedRoundNumber: 2);
        final nextFromMigrated = const RegularSeasonRoundService()
            .simulateNextRound(regMigrated.career, expectedRoundNumber: 2);
        for (final key
            in nextFromOriginal.regularSeasonState!.gameResults.keys) {
          expect(
            nextFromMigrated.regularSeasonState!.gameResults[key]!.toJson(),
            nextFromOriginal.regularSeasonState!.gameResults[key]!.toJson(),
          );
        }

        // 5. Playoffs (championship complete, awaiting rollover).
        final playoffs = completeSeason(
          scheduledSeason(clearOffseason(completedDraft)),
        );
        final playoffMigrated = FutureDraftPickMigration.decodeV31OrMigrate(
          GmCareerCodec.encode(playoffs),
        );
        expect(playoffMigrated.futureDraftPicks.length, 240);
        expect(playoffMigrated.futureDraftPicks.draftYears, [2, 3, 4, 5]);

        // Season rollover emits schema v33 with materialized Year 2 draft order.
        final rollover = const SeasonRolloverService()
            .prepareArchiveAndRollover(current: playoffs);
        expect(rollover.rolloverResult.nextCareer.currentYear, 2);
        expect(rollover.rolloverResult.nextCareer.schemaVersion, 35);
      },
    );

    test(
      'older v28/v29 chain, current-schema round-trip, and fail-closed validation',
      () {
        // Chain v28 -> current schema and v29 -> current schema.
        final v31Encoded =
            jsonDecode(GmCareerCodec.encode(opening)) as Map<String, dynamic>;
        final v28Map = Map<String, dynamic>.of(v31Encoded)
          ..['schemaVersion'] = 28
          ..['tradeHistory'] = <Object?>[]
          ..remove('futureDraftPicks')
          ..remove('emergencySettlement')
          ..remove('autonomousTradeMarketCheckpoints')
          ..remove('incomingTradeOffers')
          ..remove('incomingTradeOfferCheckpoints')
          ..remove('developmentPolicyVersion')
          ..remove('developmentHistory')
          ..remove('extensionOfferLedger')
          ..remove('releaseLedger')
          ..remove('aiContractCheckpoints');
        final migratedV28 = GmCareerCodec.decode(jsonEncode(v28Map));
        expect(migratedV28.futureDraftPicks.length, 180);

        final v29Map = Map<String, dynamic>.of(v31Encoded)
          ..['schemaVersion'] = 29
          ..['tradeHistory'] = <Object?>[]
          ..remove('futureDraftPicks')
          ..remove('autonomousTradeMarketCheckpoints')
          ..remove('incomingTradeOffers')
          ..remove('incomingTradeOfferCheckpoints')
          ..remove('developmentPolicyVersion')
          ..remove('developmentHistory')
          ..remove('extensionOfferLedger')
          ..remove('releaseLedger')
          ..remove('aiContractCheckpoints');
        final migratedV29 = GmCareerCodec.decode(jsonEncode(v29Map));
        expect(migratedV29.futureDraftPicks.length, 180);
        expect(CareerTradeWindowPolicy.evaluate(opening).isOpen, isTrue);

        // Current schema encode -> decode round-trip & idempotency.
        final v31Json = GmCareerCodec.encode(
          opening.copyWith(futureDraftPicks: migratedV29.futureDraftPicks),
        );
        final roundTripped = GmCareerCodec.decode(v31Json);
        expect(roundTripped.schemaVersion, 35);
        expect(
          roundTripped.futureDraftPicks,
          equals(migratedV29.futureDraftPicks),
        );
        expect(GmCareerCodec.encode(roundTripped), v31Json);

        // Preservation across unrelated copyWith reconstruction.
        final copied = roundTripped.copyWith(
          schemaVersion: 33,
          userRotation: CareerRotationSettings.auto,
        );
        expect(copied.futureDraftPicks, equals(migratedV29.futureDraftPicks));

        // Current schema encode -> decode preserves transferred ownership losslessly.
        final withTransfer = PlayerTradeService.buildCandidate(
          opening,
          PlayerTradeProposal(
            careerId: opening.id,
            seasonYear: opening.currentYear,
            expectedTradeCount: opening.tradeHistory.length,
            firstTeam: const TeamId('team-1'),
            secondTeam: const TeamId('team-2'),
            futurePicksFromFirst: const [
              (
                draftYear: 2,
                round: 1,
                originalOwner: TeamId('team-1'),
                expectedOwner: TeamId('team-1'),
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: TeamId('team-2'),
                expectedOwner: TeamId('team-2'),
              ),
            ],
          ),
        );
        final v31Transferred = GmCareerCodec.decode(
          GmCareerCodec.encode(withTransfer),
        );
        expect(
          v31Transferred.futureDraftPicks
              .byLogicalId('logicalPick:2:r1:team-1')!
              .currentOwnerTeamId,
          const TeamId('team-2'),
        );

        // Pre-v31 JSON containing futureDraftPicks must fail closed.
        final illegalV30 = Map<String, dynamic>.of(v31Encoded)
          ..['schemaVersion'] = 30
          ..remove('autonomousTradeMarketCheckpoints')
          ..['futureDraftPicks'] = migratedV29.futureDraftPicks.toJsonList();
        expect(
          () => GmCareerCodec.decode(jsonEncode(illegalV30)),
          throwsFormatException,
        );

        // Malformed current schema: missing inventory, duplicate pick, unknown owner.
        final v31Map = jsonDecode(v31Json) as Map<String, dynamic>;
        expect(
          () => GmCareerCodec.decode(
            jsonEncode(
              Map<String, dynamic>.of(v31Map)..remove('futureDraftPicks'),
            ),
          ),
          throwsFormatException,
        );
        final dupPicks = [
          ...(v31Map['futureDraftPicks'] as List<dynamic>),
          (v31Map['futureDraftPicks'] as List<dynamic>).first,
        ];
        expect(
          () => GmCareerCodec.decode(
            jsonEncode(
              Map<String, dynamic>.of(v31Map)..['futureDraftPicks'] = dupPicks,
            ),
          ),
          throwsFormatException,
        );
        final unknownOwner = [
          Map<String, dynamic>.of(
            (v31Map['futureDraftPicks'] as List<dynamic>).first
                as Map<String, dynamic>,
          )..['currentOwnerTeamId'] = 'team-999',
          ...(v31Map['futureDraftPicks'] as List<dynamic>).skip(1),
        ];
        expect(
          () => GmCareerCodec.decode(
            jsonEncode(
              Map<String, dynamic>.of(v31Map)
                ..['futureDraftPicks'] = unknownOwner,
            ),
          ),
          throwsFormatException,
        );
      },
    );
  });
}
