import 'package:simulation_core/simulation_core.dart';
import 'package:test/test.dart';

PlayerAttributes _attrs(int v) => PlayerAttributes(
  insideScoring: v,
  midrange: v,
  threePoint: v,
  freeThrow: v,
  passing: v,
  ballHandling: v,
  perimeterDefense: v,
  interiorDefense: v,
  rebounding: v,
  athleticism: v,
  stamina: v,
  basketballIQ: v,
);

void main() {
  const service = PlayerDevelopmentService();

  group('ALPHA-04 T01: Deterministic Unit & Contract Tests', () {
    test(
      'every PlayerAttributes field belongs to exactly one aging family',
      () {
        expect(PlayerAttributes.attributeNames, hasLength(12));
        for (final name in PlayerAttributes.attributeNames) {
          expect(
            () => PlayerDevelopmentService.familyForAttribute(name),
            returnsNormally,
          );
        }
        expect(
          () => PlayerDevelopmentService.familyForAttribute('nonExistent'),
          throwsArgumentError,
        );
      },
    );

    test(
      'exact deterministic replay, order independence, and season sensitivity',
      () {
        final reqA = PlayerDevelopmentRequest(
          attributes: _attrs(54),
          age: 21,
          potential: 76,
          trajectory: DevelopmentTrajectory.steady,
          playerId: const PlayerId('player-1-1'),
          generationSeed: 20261028,
          completedSeasonYear: 1,
        );
        final reqB = PlayerDevelopmentRequest(
          attributes: _attrs(62),
          age: 31,
          potential: 70,
          trajectory: DevelopmentTrajectory.earlyBloomer,
          playerId: const PlayerId('player-2-1'),
          generationSeed: 20261028,
          completedSeasonYear: 1,
        );

        final resA1 = service.develop(reqA);
        // Processing another player first does not alter A.
        service.develop(reqB);
        final resA2 = service.develop(reqA);

        expect(
          resA2.updatedAttributes.asMap,
          equals(resA1.updatedAttributes.asMap),
        );
        expect(resA2.attributeDeltas, equals(resA1.attributeDeltas));
        expect(resA2.updatedPotential, equals(resA1.updatedPotential));
        expect(resA2.isBreakoutOutcome, equals(resA1.isBreakoutOutcome));

        // Different season year uses a distinct seed derivation.
        final seedY1 = PlayerDevelopmentService.derivePlayerSeed(
          generationSeed: 20261028,
          completedSeasonYear: 1,
          playerId: const PlayerId('player-1-1'),
        );
        final seedY2 = PlayerDevelopmentService.derivePlayerSeed(
          generationSeed: 20261028,
          completedSeasonYear: 2,
          playerId: const PlayerId('player-1-1'),
        );
        expect(seedY1, isNot(equals(seedY2)));
      },
    );

    test(
      'validation rejects unsupported policyVersion, age, potential, year, and empty id',
      () {
        PlayerDevelopmentRequest makeReq({
          int age = 22,
          int potential = 70,
          int seasonYear = 1,
          int policyVersion = 1,
          String id = 'p-1',
        }) => PlayerDevelopmentRequest(
          attributes: _attrs(55),
          age: age,
          potential: potential,
          trajectory: DevelopmentTrajectory.steady,
          playerId: PlayerId(id),
          generationSeed: 123,
          completedSeasonYear: seasonYear,
          policyVersion: policyVersion,
        );

        expect(
          () => service.develop(makeReq(policyVersion: 2)),
          throwsUnsupportedError,
        );
        expect(() => service.develop(makeReq(age: 18)), throwsRangeError);
        expect(() => service.develop(makeReq(age: 38)), throwsRangeError);
        expect(
          () => service.develop(makeReq(potential: 54)),
          throwsArgumentError,
        );
        expect(
          () => service.develop(makeReq(potential: 101)),
          throwsArgumentError,
        );
        expect(
          () => service.develop(makeReq(seasonYear: 0)),
          throwsArgumentError,
        );
        expect(() => service.develop(makeReq(id: '  ')), throwsArgumentError);
      },
    );

    test(
      'does not mutate input attributes and reports exact post-clamp deltas within 0..100',
      () {
        final low = _attrs(2);
        final high = _attrs(99);

        final resLow = service.develop(
          PlayerDevelopmentRequest(
            attributes: low,
            age: 37,
            potential: 40,
            trajectory: DevelopmentTrajectory.earlyBloomer,
            playerId: const PlayerId('low-vet'),
            generationSeed: 777,
            completedSeasonYear: 1,
          ),
        );
        final resHigh = service.develop(
          PlayerDevelopmentRequest(
            attributes: high,
            age: 20,
            potential: 100,
            trajectory: DevelopmentTrajectory.volatile,
            playerId: const PlayerId('high-star'),
            generationSeed: 777,
            completedSeasonYear: 1,
          ),
        );

        expect(low.asMap.values.every((v) => v == 2), isTrue);
        expect(high.asMap.values.every((v) => v == 99), isTrue);

        for (final res in [resLow, resHigh]) {
          for (final name in PlayerAttributes.attributeNames) {
            final prev = res.previousAttributes.asMap[name]!;
            final next = res.updatedAttributes.asMap[name]!;
            expect(next, inInclusiveRange(0, 100));
            expect(res.attributeDeltas[name], equals(next - prev));
            expect(
              res.attributeDeltas[name]!,
              inInclusiveRange(
                PlayerDevelopmentService.minAnnualAttributeDelta,
                PlayerDevelopmentService.maxAnnualAttributeDelta,
              ),
            );
          }
          expect(
            res.updatedOverallRating,
            equals(res.updatedAttributes.overallRating),
          );
          expect(
            res.overallDelta,
            equals(res.updatedOverallRating - res.previousOverallRating),
          );
          expect(
            res.updatedPotential,
            inInclusiveRange(res.updatedOverallRating, 100),
          );
        }
      },
    );
  });

  group('ALPHA-04 T01: Behavioral & Cohort Tests', () {
    test(
      'zero headroom blocks ordinary escalation and allows bounded breakouts',
      () {
        var ordinaryCount = 0;
        var ordinaryEscalated = 0;
        var breakoutCount = 0;
        var exceededCount = 0;

        for (var i = 0; i < 300; i++) {
          final res = service.develop(
            PlayerDevelopmentRequest(
              attributes: _attrs(68),
              age: 22,
              potential: 68, // zero headroom
              trajectory: DevelopmentTrajectory.volatile,
              playerId: PlayerId('zero-hr-$i'),
              generationSeed: 20261028,
              completedSeasonYear: 1,
            ),
          );
          if (res.isBreakoutOutcome) {
            breakoutCount++;
            if (res.exceededPreviousPotential) exceededCount++;
            expect(res.updatedPotential, equals(res.updatedOverallRating));
          } else {
            ordinaryCount++;
            if (res.exceededPreviousPotential) ordinaryEscalated++;
          }
        }

        expect(ordinaryCount, greaterThan(200));
        expect(ordinaryEscalated, equals(0));
        expect(breakoutCount, inInclusiveRange(1, 30));
        expect(exceededCount, greaterThanOrEqualTo(1));
      },
    );

    test(
      'declining veterans do not get artificial catch-up growth and physical declines before IQ',
      () {
        var sumPhysical = 0;
        var sumIq = 0;
        var ovrSumDelta = 0;
        const n = 120;

        for (var i = 0; i < n; i++) {
          final res = service.develop(
            PlayerDevelopmentRequest(
              attributes: _attrs(62),
              age: 33,
              potential: 90, // large unused historical headroom
              trajectory: DevelopmentTrajectory.steady,
              playerId: PlayerId('vet-33-$i'),
              generationSeed: 20261030,
              completedSeasonYear: 1,
            ),
          );
          sumPhysical +=
              res.attributeDeltas['athleticism']! +
              res.attributeDeltas['stamina']!;
          sumIq += res.attributeDeltas['basketballIQ']!;
          ovrSumDelta += res.overallDelta;
          expect(res.updatedPotential, equals(90)); // never reduced on decline
        }

        expect(ovrSumDelta / n, lessThan(0));
        expect((sumPhysical / (2 * n)), lessThan(sumIq / n));
      },
    );

    test(
      'covers representative ages 19..37 and all four trajectories with valid profiles',
      () {
        const ages = [19, 21, 24, 27, 30, 33, 36, 37];
        for (final age in ages) {
          for (final traj in DevelopmentTrajectory.values) {
            final res = service.develop(
              PlayerDevelopmentRequest(
                attributes: _attrs(56),
                age: age,
                potential: age <= 24 ? 78 : 66,
                trajectory: traj,
                playerId: PlayerId('rep-$age-${traj.name}'),
                generationSeed: 987654321,
                completedSeasonYear: 1,
              ),
            );
            final profile = PlayerCareerProfile(
              playerId: res.playerId,
              age: age + 1,
              potential: res.updatedPotential,
              trajectory: traj,
            );
            final player = Player(
              id: res.playerId,
              firstName: 'Rep',
              lastName: 'Player',
              position: Position.sf,
              attributes: res.updatedAttributes,
            );
            expect(() => profile.validate(player), returnsNormally);
          }
        }
      },
    );
  });
}
