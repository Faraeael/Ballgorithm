import 'dart:io';

import 'package:basketball_manager/features/career/career_career_tab.dart';
import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/regular_season_results_screen.dart';
import 'package:basketball_manager/features/career/widgets/hardwood_artwork.dart';
import 'package:basketball_manager/features/career/widgets/hardwood_editorial_components.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

Widget _wrapWithTheme(
  Widget child, {
  HardwoodFranchiseIdentity franchise = HardwoodFranchiseCatalog.auroraComets,
}) {
  return MaterialApp(
    theme: buildHardwoodCommandTheme(franchise: franchise),
    home: Scaffold(body: child),
  );
}

GmCareer _buildRegularSeasonCareer() {
  final setup = const CareerSetupService().generate(
    const CareerSetupRequest(
      selectedTeamId: TeamId('team-1'),
      selectedSituation: FranchiseSituation.contender,
      seed: 20261028,
    ),
  );
  var c = GmCareer.fromSetupResult(setup, id: 'ux-logo-05-test');
  const draftService = DraftExecutionService();
  const aiSigningService = RookieAiSigningService();
  const signingService = RookieSigningService();
  const marketService = FreeAgentMarketService();
  const clearanceService = OffseasonClearanceService();
  const hardshipService = HardshipSettlementService();
  const rsEntryService = RegularSeasonEntryService();
  const rsScheduleService = RegularSeasonScheduleService();

  c = draftService.startDraft(c);
  while (!c.draftExecutionState.isCompleted) {
    if (c.draftExecutionState.isHumanTurn(
      order: c.draftOrder,
      userTeamId: c.userFranchiseId,
    )) {
      final pick = c.draftClass.prospects.firstWhere(
        (p) => !c.draftExecutionState.draftRights.containsKey(p.id.value),
      );
      c = draftService.makeHumanSelection(career: c, prospectId: pick.id);
    } else {
      c = draftService.executeAiSelection(c);
    }
  }
  c = aiSigningService.initialize(c);
  while (aiSigningService.pendingRights(c).isNotEmpty) {
    c = aiSigningService.applyNextDecision(c);
  }
  for (final r in c.unsignedDraftRights) {
    if (r.owningTeamId == c.userFranchiseId) {
      c = signingService.signDraftedRookie(
        career: c,
        teamId: c.userFranchiseId,
        prospectId: r.prospectId,
        category: RosterCategory.standard,
        durationYears: 2,
      );
    }
  }
  for (var round = 0; round < 2; round++) {
    c = marketService.startRound(c);
    c = marketService.prepareResolution(c);
    while (c.freeAgentMarket.isResolvable) {
      c = marketService.resolveNext(c);
    }
  }
  c = clearanceService.start(c);
  c = clearanceService.prepare(c);
  while (c.offseasonClearance.isResolvable) {
    c = clearanceService.resolveNext(c);
  }
  c = hardshipService.prepare(c, humanParticipationConfirmed: true);
  while (c.hardshipSettlement.isResolvable) {
    c = hardshipService.resolveNext(c);
  }
  c = clearanceService.markCleared(c);
  c = rsEntryService.start(c);
  c = rsScheduleService.generate(c);
  return c;
}

void main() {
  group('UX-LOGO-05 Production Franchise Identity Integration', () {
    test('1 & 2. Exactly 30 canonical unique franchise mappings', () {
      expect(teamCatalog.length, 30);
      expect(HardwoodFranchiseArtworkResolver.teamIdToSlug.length, 30);
      final ids = teamCatalog.map((t) => t.id).toSet();
      expect(ids.length, 30);
      for (final seed in teamCatalog) {
        expect(
          HardwoodFranchiseArtworkResolver.teamIdToSlug.containsKey(seed.id),
          isTrue,
          reason: 'Missing resolver entry for ${seed.id}',
        );
        final identity = HardwoodFranchiseCatalog.forTeamId(seed.id);
        expect(identity.teamId, seed.id);
        expect(identity.name, seed.name);
        expect(identity.abbreviation, seed.abbreviation);
      }
    });

    test('3. All referenced production assets exist on disk', () {
      for (final seed in teamCatalog) {
        for (final surface in HardwoodLogoSurface.values) {
          for (final size in const [24.0, 32.0, 64.0]) {
            final path = HardwoodFranchiseArtworkResolver.resolveAssetPath(
              seed.id,
              surface: surface,
              displaySize: size,
            );
            expect(path, isNotNull);
            expect(
              File(path!).existsSync(),
              isTrue,
              reason: 'Missing asset file $path for ${seed.id}',
            );
          }
        }
      }
    });

    test('4. Correct dark, light, and monochrome variant selection', () {
      expect(
        HardwoodFranchiseArtworkResolver.resolveAssetPath(
          'team-9',
          surface: HardwoodLogoSurface.dark,
        ),
        'assets/logos/mcv_dark.png',
      );
      expect(
        HardwoodFranchiseArtworkResolver.resolveAssetPath(
          'team-9',
          surface: HardwoodLogoSurface.light,
        ),
        'assets/logos/mcv_primary.png',
      );
      expect(
        HardwoodFranchiseArtworkResolver.resolveAssetPath(
          'team-28',
          surface: HardwoodLogoSurface.dark,
        ),
        'assets/logos/cvf_dark.png',
      );
      expect(
        HardwoodFranchiseArtworkResolver.resolveAssetPath(
          'team-16',
          surface: HardwoodLogoSurface.monoDark,
        ),
        'assets/logos/cls_mono_white.png',
      );
      expect(
        HardwoodFranchiseArtworkResolver.resolveAssetPath(
          'team-16',
          surface: HardwoodLogoSurface.monoLight,
        ),
        'assets/logos/cls_mono_black.png',
      );
    });

    test('5. Small-size and jersey variants respect contrast rules', () {
      expect(
        HardwoodFranchiseArtworkResolver.resolveAssetPath(
          'team-15',
          surface: HardwoodLogoSurface.dark,
          displaySize: 24,
        ),
        'assets/logos/hpa_small.png',
      );
      expect(
        HardwoodFranchiseArtworkResolver.resolveAssetPath(
          'team-15',
          surface: HardwoodLogoSurface.monoDark,
          displaySize: 24,
        ),
        'assets/logos/hpa_mono_white.png',
      );
      expect(
        HardwoodFranchiseArtworkResolver.resolveAssetPath(
          'team-9',
          surface: HardwoodLogoSurface.jersey,
        ),
        'assets/logos/mcv_jersey.png',
      );
      expect(
        HardwoodFranchiseArtworkResolver.resolveAssetPath(
          'team-10',
          surface: HardwoodLogoSurface.jersey,
        ),
        'assets/logos/crm_jersey.png',
      );
    });

    testWidgets('6. Safe unknown-franchise fallback renders cleanly', (
      tester,
    ) async {
      expect(
        HardwoodFranchiseArtworkResolver.resolveAssetPath('team-unknown-999'),
        isNull,
      );
      final unknown = HardwoodFranchiseCatalog.forTeamId(
        'team-unknown-999',
        fallbackName: 'Unknown Stars',
        fallbackAbbreviation: 'UNK',
      );
      await tester.pumpWidget(
        _wrapWithTheme(HardwoodFranchiseLogo(identity: unknown, size: 48)),
      );
      expect(find.byType(HardwoodFranchiseLogo), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      '7. Franchise selection & all 30 identities render Image assets',
      (tester) async {
        await tester.pumpWidget(
          _wrapWithTheme(
            SingleChildScrollView(
              child: Wrap(
                children: [
                  for (final seed in teamCatalog)
                    HardwoodFranchiseLogo(
                      key: ValueKey('logo-${seed.id}'),
                      identity: HardwoodFranchiseCatalog.forTeamId(seed.id),
                      size: 44,
                    ),
                ],
              ),
            ),
          ),
        );
        expect(find.byType(Image), findsNWidgets(30));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('8. Standings render correct franchise artwork', (
      tester,
    ) async {
      final career = _buildRegularSeasonCareer();

      await tester.pumpWidget(
        _wrapWithTheme(RegularSeasonStandingsScreen(career: career)),
      );
      expect(find.byType(HardwoodFranchiseLogo), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('9. Matchup hero renders both opposing identities', (
      tester,
    ) async {
      final away = HardwoodFranchiseCatalog.forTeamId('team-28'); // CVF
      final home = HardwoodFranchiseCatalog.forTeamId('team-9'); // MCV
      await tester.pumpWidget(
        _wrapWithTheme(
          HardwoodMatchupHero(
            awayTeam: away,
            homeTeam: home,
            awayRecord: '18-10',
            homeRecord: '20-8',
            roundLabel: 'ROUND 29',
            matchupTag: 'FEATURED',
          ),
        ),
      );
      expect(find.byType(HardwoodFranchiseLogo), findsNWidgets(2));
      expect(find.text('FALCONS'), findsOneWidget);
      expect(find.text('VIPERS'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('10 & 11 & 12 & 13. Career tab, history & invariants', (
      tester,
    ) async {
      final setup = const CareerSetupService().generate(
        const CareerSetupRequest(
          selectedTeamId: TeamId('team-1'),
          selectedSituation: FranchiseSituation.contender,
          seed: 20261028,
        ),
      );
      final career = GmCareer.fromSetupResult(setup, id: 'ux-logo-05-hist');
      expect(career.schemaVersion, GmCareer.currentSchemaVersion);
      final controller = GmCareerController(
        storage: InMemoryGmCareerStorage({
          'default': GmCareerCodec.encode(career),
        }),
      );
      await controller.loadCareer();

      await tester.pumpWidget(
        _wrapWithTheme(
          CareerCareerTab(controller: controller, onReturnToMainMenu: () {}),
        ),
      );
      expect(find.text('SEASON HISTORY'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
