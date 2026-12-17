import 'dart:io';
import 'dart:ui' as ui;

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_player_profile_screen.dart';
import 'package:basketball_manager/features/career/career_rotation_screen.dart';
import 'package:basketball_manager/features/career/career_setup_screens.dart';
import 'package:basketball_manager/features/career/career_shell_scaffold.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/main_menu_screen.dart';
import 'package:basketball_manager/features/season/season_controller.dart';
import 'package:basketball_manager/features/season/season_storage.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

const String _artifactDir =
    r'E:\ballgorithm-releases\UX-04B-Hardwood-Interactive';

Future<void> _loadBundledBarlowFonts() async {
  final barlow = FontLoader('Barlow');
  for (final file in [
    'assets/fonts/Barlow-Regular.ttf',
    'assets/fonts/Barlow-Medium.ttf',
    'assets/fonts/Barlow-SemiBold.ttf',
    'assets/fonts/Barlow-Bold.ttf',
    'assets/fonts/Barlow-ExtraBold.ttf',
  ]) {
    final bytes = await File(file).readAsBytes();
    barlow.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await barlow.load();

  final condensed = FontLoader('BarlowCondensed');
  for (final file in [
    'assets/fonts/BarlowCondensed-Regular.ttf',
    'assets/fonts/BarlowCondensed-Medium.ttf',
    'assets/fonts/BarlowCondensed-SemiBold.ttf',
    'assets/fonts/BarlowCondensed-Bold.ttf',
    'assets/fonts/BarlowCondensed-ExtraBold.ttf',
  ]) {
    final bytes = await File(file).readAsBytes();
    condensed.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await condensed.load();
}

Future<Uint8List> _capturePng(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String fileName,
) async {
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 2.0));
  final byteData = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  final bytes = byteData!.buffer.asUint8List();
  final dir = Directory(_artifactDir);
  if (!dir.existsSync()) dir.createSync(recursive: true);
  File('${dir.path}\\$fileName').writeAsBytesSync(bytes);
  return bytes;
}

GmCareer _buildRegularSeasonScratchCareer() {
  final setup = const CareerSetupService().generate(
    const CareerSetupRequest(
      selectedTeamId: TeamId('team-1'),
      selectedSituation: FranchiseSituation.contender,
      seed: 20261028,
    ),
  );
  var c = GmCareer.fromSetupResult(setup, id: 'ux04b-scratch-reg');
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
  for (var r = 1; r <= 2; r++) {
    c = const RegularSeasonRoundService().simulateNextRound(
      c,
      expectedRoundNumber: r,
    );
  }
  return c;
}

void main() {
  late CareerSetupResult setupResult;
  late GmCareer offseasonCareer;
  late GmCareer regularSeasonCareer;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadBundledBarlowFonts();
    setupResult = const CareerSetupService().generate(
      const CareerSetupRequest(
        selectedTeamId: TeamId('team-1'),
        selectedSituation: FranchiseSituation.tanking,
        seed: 20261028,
      ),
    );
    offseasonCareer = GmCareer.fromSetupResult(
      setupResult,
      id: 'ux04b-scratch-off',
    );
    regularSeasonCareer = _buildRegularSeasonScratchCareer();
  });

  testWidgets('captures Main Menu, Franchise Selection & Preview renders', (
    tester,
  ) async {
    final storage = InMemoryGmCareerStorage({
      'default': GmCareerCodec.encode(regularSeasonCareer),
    });
    final controller = GmCareerController(storage: storage);
    await controller.loadCareer();
    addTearDown(controller.dispose);

    final seasonController = SeasonController(
      league: regularSeasonCareer.league,
      storage: InMemorySeasonStorage(),
    );
    addTearDown(seasonController.dispose);

    await tester.binding.setSurfaceSize(const Size(360, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final menuKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildHardwoodCommandTheme(),
        home: RepaintBoundary(
          key: menuKey,
          child: MainMenuScreen(
            league: regularSeasonCareer.league,
            seasonController: seasonController,
            careerController: controller,
            careerStorage: storage,
            onContinueCareer: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _capturePng(tester, menuKey, '01_main_menu_360x820.png');

    final selectKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildHardwoodCommandTheme(),
        home: RepaintBoundary(
          key: selectKey,
          child: CareerSelectTeamScreen(
            careerStorage: storage,
            careerController: controller,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _capturePng(tester, selectKey, '02_franchise_select_360x820.png');

    final previewKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildHardwoodCommandTheme(),
        home: RepaintBoundary(
          key: previewKey,
          child: CareerLeaguePreviewScreen(
            result: setupResult,
            careerStorage: storage,
            careerController: controller,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _capturePng(tester, previewKey, '03_franchise_preview_360x820.png');
  });

  testWidgets(
    'captures Offseason Home, Regular-Season Home, Team, League, Rotation & Profile',
    (tester) async {
      // 1. Offseason Home
      final offStorage = InMemoryGmCareerStorage({
        'default': GmCareerCodec.encode(offseasonCareer),
      });
      final offController = GmCareerController(storage: offStorage);
      await offController.loadCareer();
      addTearDown(offController.dispose);

      await tester.binding.setSurfaceSize(const Size(360, 820));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final offKey = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: RepaintBoundary(
            key: offKey,
            child: CareerShellScaffold(
              controller: offController,
              onReturnToMainMenu: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _capturePng(tester, offKey, '04_home_offseason_360x820.png');

      // 2. Regular-Season Shell & Tabs across 360x820, 320x640, 1280x800, 393x852, 720x900
      final regStorage = InMemoryGmCareerStorage({
        'default': GmCareerCodec.encode(regularSeasonCareer),
      });
      final regController = GmCareerController(storage: regStorage);
      await regController.loadCareer();
      addTearDown(regController.dispose);

      final regKey = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: RepaintBoundary(
            key: regKey,
            child: CareerShellScaffold(
              controller: regController,
              onReturnToMainMenu: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _capturePng(tester, regKey, '05_home_regular_season_360x820.png');

      // Team tab (Roster with sortable header)
      await tester.tap(find.byKey(const ValueKey('nav-tab-team')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('roster-sort-overall')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _capturePng(tester, regKey, '08_team_roster_360x820.png');

      // League tab (with Career History & Trophy Cabinet)
      await tester.tap(find.byKey(const ValueKey('nav-tab-league')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _capturePng(tester, regKey, '11_league_tab_360x820.png');

      // Back to Home for responsive sweep
      await tester.tap(find.byKey(const ValueKey('nav-tab-home')));
      await tester.pumpAndSettle();

      for (final vp in <(String, Size, String?)>[
        ('320x640', const Size(320, 640), '06_home_regular_season_320x640.png'),
        ('360x640', const Size(360, 640), null),
        ('393x852', const Size(393, 852), null),
        ('720x900', const Size(720, 900), null),
        (
          '1280x800',
          const Size(1280, 800),
          '07_home_regular_season_1280x800.png',
        ),
      ]) {
        await tester.binding.setSurfaceSize(vp.$2);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: vp.$1);
        if (vp.$3 != null) {
          await _capturePng(tester, regKey, vp.$3!);
        }
      }

      // 3. Text scale 1.0x vs 1.35x on 360x820
      await tester.binding.setSurfaceSize(const Size(360, 820));
      Future<Uint8List> renderScaledHome(double scale, String fileName) async {
        final key = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildHardwoodCommandTheme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: RepaintBoundary(
              key: key,
              child: CareerShellScaffold(
                controller: regController,
                onReturnToMainMenu: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        return _capturePng(tester, key, fileName);
      }

      final normalBytes = await renderScaledHome(
        1.0,
        '12_home_360x820_scale_1_00.png',
      );
      final largeBytes = await renderScaledHome(
        1.35,
        '13_home_360x820_scale_1_35.png',
      );
      expect(largeBytes, isNot(equals(normalBytes)));

      // 4. Lineup & Rotation screen
      final rotKey = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: RepaintBoundary(
            key: rotKey,
            child: CareerRotationScreen(controller: regController),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _capturePng(tester, rotKey, '09_lineup_rotation_360x820.png');

      // 5. Player Profile screen (Trading-Card Presentation)
      final userTeam = regularSeasonCareer.userTeam;
      final samplePlayer = userTeam.players.first;
      final dossier = RosteredPlayerDossier(
        player: samplePlayer,
        team: userTeam,
        category: userTeam.roster.categoryOf(samplePlayer.id),
        currentYear: regularSeasonCareer.currentYear,
        isUserTeam: true,
        profile: regularSeasonCareer.careerProfiles.forPlayer(samplePlayer.id),
        contract: regularSeasonCareer.finances.contractForPlayer(
          samplePlayer.id,
        ),
      );
      final profileKey = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: RepaintBoundary(
            key: profileKey,
            child: CareerPlayerProfileScreen(
              dossier: dossier,
              controller: regController,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _capturePng(tester, profileKey, '10_player_profile_360x820.png');
    },
  );
}
