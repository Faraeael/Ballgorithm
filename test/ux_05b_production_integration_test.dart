import 'dart:io';
import 'dart:ui' as ui;

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_home_screen.dart';
import 'package:basketball_manager/features/career/career_player_profile_screen.dart';
import 'package:basketball_manager/features/career/career_rotation_screen.dart';
import 'package:basketball_manager/features/career/career_setup_screens.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/career_team_tab.dart';
import 'package:basketball_manager/features/career/draft_board_screen.dart';
import 'package:basketball_manager/features/career/free_agents_screen.dart';
import 'package:basketball_manager/features/career/widgets/hardwood_artwork.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

import '../packages/simulation_core/test/support/career_season_fixtures.dart';

const String _outDir = r'E:\ballgorithm-releases\UX-05B';

Future<void> _loadProductionFonts() async {
  final barlow = FontLoader('Barlow');
  for (final f in [
    'assets/fonts/Barlow-Regular.ttf',
    'assets/fonts/Barlow-Medium.ttf',
    'assets/fonts/Barlow-SemiBold.ttf',
    'assets/fonts/Barlow-Bold.ttf',
    'assets/fonts/Barlow-ExtraBold.ttf',
  ]) {
    barlow.addFont(
      Future.value(ByteData.sublistView(await File(f).readAsBytes())),
    );
  }
  await barlow.load();

  final condensed = FontLoader('BarlowCondensed');
  for (final f in [
    'assets/fonts/BarlowCondensed-Regular.ttf',
    'assets/fonts/BarlowCondensed-Medium.ttf',
    'assets/fonts/BarlowCondensed-SemiBold.ttf',
    'assets/fonts/BarlowCondensed-Bold.ttf',
    'assets/fonts/BarlowCondensed-ExtraBold.ttf',
  ]) {
    condensed.addFont(
      Future.value(ByteData.sublistView(await File(f).readAsBytes())),
    );
  }
  await condensed.load();

  final matFile = File(
    r'C:\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf',
  );
  if (matFile.existsSync()) {
    final mat = FontLoader('MaterialIcons');
    mat.addFont(
      Future.value(ByteData.sublistView(await matFile.readAsBytes())),
    );
    await mat.load();
  }
}

Future<void> _snap(
  WidgetTester tester,
  GlobalKey key,
  String filename, {
  Size size = const Size(393, 852),
}) async {
  await tester.binding.setSurfaceSize(size);
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
  await tester.pump();
  expect(
    tester.takeException(),
    isNull,
    reason: 'Render exception capturing $filename at $size',
  );
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 2.0));
  final bytes = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  final dir = Directory(_outDir);
  if (!dir.existsSync()) dir.createSync(recursive: true);
  File('${dir.path}\\$filename').writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  late CareerSetupResult setupResult;
  late GmCareer offseasonCareer;
  late GmCareer blockerCareer;
  late GmCareer draftCareer;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadProductionFonts();
    setupResult = const CareerSetupService().generate(
      const CareerSetupRequest(
        selectedTeamId: TeamId('team-1'),
        selectedSituation: FranchiseSituation.contender,
        seed: 20261028,
      ),
    );
    offseasonCareer = preFreeAgencyOffseason(
      seed: 20261028,
      situation: FranchiseSituation.tanking,
    );
    // Start FA Round 1 so Career Home shows active Free Agency Round 1 of 2
    offseasonCareer = const FreeAgentMarketService().startRound(
      offseasonCareer,
    );
    // Blocker career: FA complete (2 rounds) but human roster still short (12 standard players)
    var shortCareer = preFreeAgencyOffseason(
      seed: 20261028,
      situation: FranchiseSituation.tanking,
    );
    const fa = FreeAgentMarketService();
    for (var r = 0; r < 2; r++) {
      shortCareer = fa.startRound(shortCareer);
      shortCareer = fa.prepareResolution(shortCareer);
      while (shortCareer.freeAgentMarket.isResolvable) {
        shortCareer = fa.resolveNext(shortCareer);
      }
    }
    blockerCareer = shortCareer;

    final raw = GmCareer.fromSetupResult(setupResult, id: 'ux05b-draft');
    draftCareer = const DraftExecutionService().startDraft(raw);
  });

  testWidgets(
    'T08 & T09: production Franchise Preview, Pre-Career Profile, responsive sweep, and captures 1-3',
    (tester) async {
      final key = GlobalKey();
      final controller = GmCareerController(storage: InMemoryGmCareerStorage());
      final team = setupResult.selectedTeam;
      final firstPlayer = team.players.first;
      final snapshotBefore = setupResult.selectedTeam.players
          .map((p) => p.id.value)
          .toList();

      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildHardwoodCommandTheme(),
            home: CareerLeaguePreviewScreen(
              careerController: controller,
              result: setupResult,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Snapshot & clean presentation checks
      expect(
        find.byKey(const ValueKey('franchise-preview-snapshot')),
        findsOneWidget,
      );
      expect(find.text('TOP 5 OVR'), findsOneWidget);
      expect(find.text('TEAM OVR'), findsOneWidget);
      expect(find.text('DRAFT PICK'), findsOneWidget);
      expect(find.text('PLAYERS'), findsOneWidget);
      expect(find.text('30-Team Competitive Tiers'), findsNothing);
      expect(find.textContaining('POT'), findsNothing);
      expect(find.byType(HardwoodPlayerHeadshot), findsWidgets);

      // Responsive sweep across 320x640, 360x800, 393x852, 412x915, 1280x800
      for (final size in const [
        Size(320, 640),
        Size(360, 800),
        Size(393, 852),
        Size(412, 915),
        Size(1280, 800),
      ]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Overflow at $size');
      }

      // 01 Production Franchise Preview (393x852)
      await _snap(tester, key, '01-production-franchise-preview.png');

      // Tap player row -> opens read-only Player Profile
      await tester.tap(
        find.byKey(ValueKey('preview-player-row-${firstPlayer.id.value}')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Player Profile'), findsOneWidget);
      expect(find.text(firstPlayer.fullName), findsOneWidget);
      expect(find.text('Basketball Attributes'), findsOneWidget);
      expect(find.textContaining('Potential'), findsNothing);
      expect(find.textContaining('Trajectory'), findsNothing);
      expect(find.textContaining('Read-only'), findsNothing);
      await _snap(tester, key, '03-production-pre-career-player-profile.png');

      // Return preserves selected franchise, situation, and preview data
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Franchise Preview'), findsOneWidget);
      expect(
        setupResult.selectedTeam.players.map((p) => p.id.value).toList(),
        snapshotBefore,
      );

      // 02 Narrow Franchise Preview at 320x640 with 1.25x & 1.5x text scale
      for (final scale in const [1.25, 1.5]) {
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildHardwoodCommandTheme(),
              builder: (ctx, child) => MediaQuery(
                data: MediaQuery.of(
                  ctx,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: CareerLeaguePreviewScreen(
                careerController: controller,
                result: setupResult,
              ),
            ),
          ),
        );
        await tester.binding.setSurfaceSize(const Size(320, 640));
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Overflow at 320x640 scale $scale',
        );
        if (scale == 1.25) {
          await _snap(
            tester,
            key,
            '02-narrow-franchise-preview-long-names.png',
            size: const Size(320, 640),
          );
        }
      }
    },
  );

  testWidgets(
    'T08 & T09: production Career Home, Blocker, Roster, Rotation, Draft, Free Agents, Profile (captures 4-10)',
    (tester) async {
      final key = GlobalKey();

      // 04 Production Career Home with integrated offseason roadmap
      final homeStorage = InMemoryGmCareerStorage({
        'default': GmCareerCodec.encode(offseasonCareer),
      });
      final homeController = GmCareerController(storage: homeStorage);
      await homeController.loadCareer();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildHardwoodCommandTheme(),
            home: Scaffold(
              body: CareerHomeScreen(
                controller: homeController,
                onSelectTab: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('OFFSEASON ROADMAP'), findsOneWidget);
      expect(find.text('Draft'), findsWidgets);
      expect(find.text('Sign Rookies'), findsWidgets);
      expect(find.text('Free Agency'), findsWidgets);
      expect(find.text('Tip-Off'), findsWidgets);
      expect(find.textContaining('LEAGUE READINESS'), findsNothing);
      await _snap(tester, key, '04-production-career-home-roadmap.png');

      // Also verify desktop horizontal roadmap fits cleanly
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // 05 Production Career Home with genuine actionable blocker
      final blockerStorage = InMemoryGmCareerStorage({
        'default': GmCareerCodec.encode(blockerCareer),
      });
      final blockerController = GmCareerController(storage: blockerStorage);
      await blockerController.loadCareer();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildHardwoodCommandTheme(),
            home: Scaffold(
              body: CareerHomeScreen(
                controller: blockerController,
                onSelectTab: (_) {},
              ),
            ),
          ),
        ),
      );
      await _snap(tester, key, '05-production-career-home-blocker.png');

      // 06 Production Roster with hidden numerical potential + headshots
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildHardwoodCommandTheme(),
            home: Scaffold(body: CareerTeamTab(controller: homeController)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('POT '), findsNothing);
      expect(find.byType(HardwoodPlayerHeadshot), findsWidgets);
      await _snap(tester, key, '06-production-roster-hidden-potential.png');

      // 07 Production Rotation screen (preserved layout)
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildHardwoodCommandTheme(),
            home: CareerRotationScreen(controller: homeController),
          ),
        ),
      );
      await _snap(tester, key, '07-production-rotation-screen.png');

      // 08 Production Draft prospect presentation with qualitative POT + neutral headshot
      final draftStorage = InMemoryGmCareerStorage({
        'default': GmCareerCodec.encode(draftCareer),
      });
      final draftController = GmCareerController(storage: draftStorage);
      await draftController.loadCareer();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildHardwoodCommandTheme(),
            home: GmDraftBoardScreen(controller: draftController),
          ),
        ),
      );
      await tester.pumpAndSettle();
      var currentDraft = draftController.career!;
      if (!currentDraft.draftExecutionState.isHumanTurn(
        order: currentDraft.draftOrder,
        userTeamId: currentDraft.userFranchiseId,
      )) {
        await tester.tap(
          find.byKey(const ValueKey('draft-sim-to-my-pick-btn')),
        );
        await tester.pumpAndSettle();
        currentDraft = draftController.career!;
      }
      final availableProspect = currentDraft.draftExecutionState
          .availableProspects(currentDraft.draftClass)
          .first;
      await tester.tap(find.byKey(const ValueKey('draft-select-player-cta')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('select-player-list')), findsOneWidget);
      expect(find.text('OVR   POT'), findsOneWidget);
      expect(find.text(availableProspect.fullName), findsOneWidget);
      expect(
        find.text(availableProspect.estimatedPotentialRange),
        findsNothing,
      );
      expect(find.byType(HardwoodPlayerHeadshot), findsWidgets);
      await _snap(tester, key, '08-production-draft-qualitative-pot.png');
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 09 Production Free Agent row with neutral headshot
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildHardwoodCommandTheme(),
            home: GmFreeAgentsScreen(controller: homeController),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(HardwoodPlayerHeadshot), findsWidgets);
      await _snap(tester, key, '09-production-free-agent-neutral-headshot.png');

      // 10 Production Player Profile with franchise-accent headshot and hidden potential/trajectory
      final userTeam = offseasonCareer.league.teams.firstWhere(
        (t) => t.id == offseasonCareer.userFranchiseId,
      );
      final rosteredPlayer = userTeam.players.first;
      final dossier = RosteredPlayerDossier(
        player: rosteredPlayer,
        team: userTeam,
        category: RosterCategory.standard,
        currentYear: offseasonCareer.currentYear,
        isUserTeam: true,
        profile: offseasonCareer.careerProfiles.forPlayer(rosteredPlayer.id),
        contract: offseasonCareer.finances.contractForPlayer(rosteredPlayer.id),
      );
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildHardwoodCommandTheme(),
            home: CareerPlayerProfileScreen(
              dossier: dossier,
              controller: homeController,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Potential'), findsNothing);
      expect(find.text('Trajectory'), findsNothing);
      expect(find.byType(HardwoodPlayerHeadshot), findsOneWidget);
      await _snap(
        tester,
        key,
        '10-production-player-profile-franchise-headshot.png',
      );
    },
  );
}
