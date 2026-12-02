import 'package:simulation_core/simulation_core.dart';
import 'package:test/test.dart';

List<TeamId> _thirtyTeams() => [
  for (var i = 1; i <= 30; i++) TeamId('team-$i'),
];

void main() {
  group('FutureDraftPick model', () {
    test('logicalId, equality, hashCode, and JSON round-trip', () {
      final pick = FutureDraftPick(
        draftYear: 3,
        round: 1,
        originalOwnerTeamId: const TeamId('team-5'),
        currentOwnerTeamId: const TeamId('team-12'),
      );
      expect(pick.logicalId, 'logicalPick:3:r1:team-5');

      final decoded = FutureDraftPick.fromJson(pick.toJson());
      expect(decoded, equals(pick));
      expect(decoded.hashCode, equals(pick.hashCode));
      expect(decoded.logicalId, pick.logicalId);
      expect(decoded.toJson().containsKey('overallPick'), isFalse);
      expect(decoded.toJson().containsKey('pickInRound'), isFalse);
    });

    test('immutable transferTo preserves original owner and logicalId', () {
      final initial = FutureDraftPick(
        draftYear: 2,
        round: 2,
        originalOwnerTeamId: const TeamId('team-1'),
        currentOwnerTeamId: const TeamId('team-1'),
      );
      final transferred = initial.transferTo(const TeamId('team-9'));
      expect(initial.currentOwnerTeamId, const TeamId('team-1'));
      expect(transferred.currentOwnerTeamId, const TeamId('team-9'));
      expect(transferred.originalOwnerTeamId, const TeamId('team-1'));
      expect(transferred.logicalId, initial.logicalId);
    });

    test('rejects invalid years, rounds, team IDs, and speculative slots', () {
      expect(
        () => FutureDraftPick(
          draftYear: 0,
          round: 1,
          originalOwnerTeamId: const TeamId('team-1'),
          currentOwnerTeamId: const TeamId('team-1'),
        ),
        throwsFormatException,
      );
      expect(
        () => FutureDraftPick(
          draftYear: 2,
          round: 3,
          originalOwnerTeamId: const TeamId('team-1'),
          currentOwnerTeamId: const TeamId('team-1'),
        ),
        throwsFormatException,
      );
      expect(
        () => FutureDraftPick(
          draftYear: 2,
          round: 1,
          originalOwnerTeamId: const TeamId('  '),
          currentOwnerTeamId: const TeamId('team-1'),
        ),
        throwsFormatException,
      );
      expect(
        () => FutureDraftPick(
          draftYear: 2,
          round: 1,
          originalOwnerTeamId: const TeamId('team-1'),
          currentOwnerTeamId: const TeamId('team-1'),
        ).validate(currentYear: 2),
        throwsFormatException,
      );
      expect(
        () => FutureDraftPick(
          draftYear: 2,
          round: 1,
          originalOwnerTeamId: const TeamId('team-1'),
          currentOwnerTeamId: const TeamId('team-99'),
        ).validate(validTeamIds: {for (final t in _thirtyTeams()) t.value}),
        throwsFormatException,
      );
      expect(
        () => FutureDraftPick.fromJson({
          'draftYear': 2,
          'round': 1,
          'originalOwnerTeamId': 'team-1',
          'currentOwnerTeamId': 'team-1',
          'overallPick': 5,
        }),
        throwsFormatException,
      );
      expect(
        () => FutureDraftPick.fromJson({
          'draftYear': 2,
          'round': 1,
          'originalOwnerTeamId': 'team-1',
          'currentOwnerTeamId': 'team-1',
          'pickInRound': 5,
        }),
        throwsFormatException,
      );
    });
  });

  group('FutureDraftPickInventory', () {
    test('pre-draft vs post-draft asset counts, ordering, and lookups', () {
      final teams = _thirtyTeams();
      final preDraft = FutureDraftPickInventory.initialFor(
        currentYear: 1,
        isDraftCompleted: false,
        teamIds: teams.reversed,
      );
      expect(preDraft.length, 180);
      expect(preDraft.draftYears, [2, 3, 4]);
      expect(preDraft.forDraftYear(2).length, 60);
      expect(preDraft.forRound(1).length, 90);
      expect(preDraft.forOriginalOwner(const TeamId('team-1')).length, 6);
      expect(preDraft.forCurrentOwner(const TeamId('team-1')).length, 6);
      expect(
        preDraft.byLogicalId('logicalPick:2:r1:team-7')?.currentOwnerTeamId,
        const TeamId('team-7'),
      );
      expect(
        preDraft
            .pickFor(
              draftYear: 4,
              round: 2,
              originalOwnerTeamId: const TeamId('team-30'),
            )
            ?.logicalId,
        'logicalPick:4:r2:team-30',
      );

      // Verify canonical order (year asc, round asc, originalOwner asc).
      for (var i = 1; i < preDraft.picks.length; i++) {
        expect(
          FutureDraftPick.compareCanonical(
            preDraft.picks[i - 1],
            preDraft.picks[i],
          ),
          lessThan(0),
        );
      }

      final postDraft = FutureDraftPickInventory.initialFor(
        currentYear: 1,
        isDraftCompleted: true,
        teamIds: teams,
      );
      expect(postDraft.length, 240);
      expect(postDraft.draftYears, [2, 3, 4, 5]);
    });

    test(
      'immutable ownership transfers preserve origin and reject invalid moves',
      () {
        final inventory = FutureDraftPickInventory.initialFor(
          currentYear: 1,
          isDraftCompleted: false,
          teamIds: _thirtyTeams(),
        );
        final updated = inventory.transferBatch([
          (
            logicalId: 'logicalPick:2:r1:team-1',
            fromTeamId: const TeamId('team-1'),
            toTeamId: const TeamId('team-2'),
          ),
          (
            logicalId: 'logicalPick:3:r2:team-2',
            fromTeamId: const TeamId('team-2'),
            toTeamId: const TeamId('team-1'),
          ),
        ]);

        expect(
          inventory.byLogicalId('logicalPick:2:r1:team-1')!.currentOwnerTeamId,
          const TeamId('team-1'),
        );
        expect(
          updated.byLogicalId('logicalPick:2:r1:team-1')!.currentOwnerTeamId,
          const TeamId('team-2'),
        );
        expect(
          updated.byLogicalId('logicalPick:2:r1:team-1')!.originalOwnerTeamId,
          const TeamId('team-1'),
        );
        expect(updated.forCurrentOwner(const TeamId('team-2')).length, 6);

        expect(
          () => updated.transferPick(
            logicalId: 'logicalPick:2:r1:team-1',
            fromTeamId: const TeamId('team-1'),
            toTeamId: const TeamId('team-3'),
          ),
          throwsStateError,
        );
        expect(
          () => updated.transferPick(
            logicalId: 'logicalPick:2:r1:team-1',
            fromTeamId: const TeamId('team-2'),
            toTeamId: const TeamId('team-2'),
          ),
          throwsStateError,
        );
      },
    );

    test('rejects duplicates, non-canonical JSON, and wrong horizon counts', () {
      final teams = _thirtyTeams();
      final base = FutureDraftPickInventory.initialFor(
        currentYear: 1,
        isDraftCompleted: false,
        teamIds: teams,
      );
      final jsonList = base.toJsonList();
      final roundTripped = FutureDraftPickInventory.fromJsonList(
        jsonList,
        currentYear: 1,
        isDraftCompleted: false,
        validTeamIds: teams,
      );
      expect(roundTripped, equals(base));

      expect(
        () => FutureDraftPickInventory.fromJsonList(
          jsonList.reversed.toList(),
          currentYear: 1,
          isDraftCompleted: false,
          validTeamIds: teams,
        ),
        throwsFormatException,
      );

      final withDup = [...base.picks, base.picks.first];
      expect(
        () => FutureDraftPickInventory(picks: withDup),
        throwsFormatException,
      );

      expect(
        () => FutureDraftPickInventory(
          picks: base.picks,
          currentYear: 1,
          isDraftCompleted: true,
          validTeamIds: teams,
        ),
        throwsFormatException,
      );

      // Exact 180 count with wrong years ([2, 3, 5] missing 4) fails.
      final wrongYears180 = [
        for (final pick in base.picks)
          if (pick.draftYear == 4)
            FutureDraftPick(
              draftYear: 5,
              round: pick.round,
              originalOwnerTeamId: pick.originalOwnerTeamId,
              currentOwnerTeamId: pick.currentOwnerTeamId,
            )
          else
            pick,
      ];
      expect(
        () => FutureDraftPickInventory(
          picks: wrongYears180,
          currentYear: 1,
          isDraftCompleted: false,
          validTeamIds: teams,
        ),
        throwsFormatException,
      );

      // Exact 180 count with missing franchise/round combination (duplicate logicalId).
      final missingTeam = [
        ...base.picks.where((p) => p.logicalId != 'logicalPick:2:r1:team-30'),
        FutureDraftPick(
          draftYear: 2,
          round: 1,
          originalOwnerTeamId: const TeamId('team-1'),
          currentOwnerTeamId: const TeamId('team-1'),
        ),
      ];
      expect(
        () => FutureDraftPickInventory(
          picks: missingTeam,
          currentYear: 1,
          isDraftCompleted: false,
          validTeamIds: teams,
        ),
        throwsFormatException,
      );

      // Exact 180 count with unknown currentOwnerTeamId fails when validTeamIds supplied.
      final badCurrentOwner = [
        base.picks.first.transferTo(const TeamId('team-999')),
        ...base.picks.skip(1),
      ];
      expect(
        () => FutureDraftPickInventory(
          picks: badCurrentOwner,
          currentYear: 1,
          isDraftCompleted: false,
          validTeamIds: teams,
        ),
        throwsFormatException,
      );
    });
  });
}
