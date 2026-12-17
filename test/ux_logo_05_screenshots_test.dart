import 'dart:io';
import 'dart:ui' as ui;

import 'package:basketball_manager/features/career/career_career_tab.dart';
import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_home_screen.dart';
import 'package:basketball_manager/features/career/career_setup_screens.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/career_trade_screen.dart';
import 'package:basketball_manager/features/career/regular_season_results_screen.dart';
import 'package:basketball_manager/features/career/regular_season_schedule_screen.dart';
import 'package:basketball_manager/features/career/trade_inbox_screen.dart';
import 'package:basketball_manager/features/career/widgets/hardwood_artwork.dart';
import 'package:basketball_manager/features/career/widgets/hardwood_editorial_components.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

const String _shotDir =
    r'E:\ballgorithm-releases\UX-LOGO-05-Production-Integration\screenshots';

Future<void> _loadFonts() async {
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
}

Future<void> _snap(
  WidgetTester tester,
  GlobalKey key,
  String filename, {
  Size size = const Size(412, 892),
}) async {
  await tester.binding.setSurfaceSize(size);
  await tester.pumpAndSettle();
  // Allow Image.asset frames to decode
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 80));
  });
  await tester.pump();
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 2.0));
  final bytes = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  final dir = Directory(_shotDir);
  if (!dir.existsSync()) dir.createSync(recursive: true);
  File('${dir.path}\\$filename').writeAsBytesSync(bytes!.buffer.asUint8List());
}

GmCareer _buildSeasonCareer() {
  final setup = const CareerSetupService().generate(
    const CareerSetupRequest(
      selectedTeamId: TeamId('team-1'),
      selectedSituation: FranchiseSituation.contender,
      seed: 20261028,
    ),
  );
  var c = GmCareer.fromSetupResult(setup, id: 'ux-logo-05-shots');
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
  for (var r = 1; r <= 3; r++) {
    c = const RegularSeasonRoundService().simulateNextRound(
      c,
      expectedRoundNumber: r,
    );
  }
  return c;
}

void main() {
  late GmCareer career;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
    career = _buildSeasonCareer();
  });

  testWidgets('capture Flutter runtime screenshots', (tester) async {
    final key = GlobalKey();
    final storage = InMemoryGmCareerStorage({
      'default': GmCareerCodec.encode(career),
    });
    final controller = GmCareerController(storage: storage);
    await controller.loadCareer();

    // 1. All 30 Identities + CVF vs CLS & MCV Dark Comparison (Desktop)
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: buildHardwoodCommandTheme(),
          home: Scaffold(
            appBar: AppBar(
              title: const Text('30 Canonical Franchises & CVF/MCV Check'),
            ),
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 14,
                    runSpacing: 14,
                    children: [
                      for (final s in teamCatalog)
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            HardwoodFranchiseLogo(
                              identity: HardwoodFranchiseCatalog.forTeamId(
                                s.id,
                              ),
                              size: 48,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              s.abbreviation,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  HardwoodMatchupHero(
                    awayTeam: HardwoodFranchiseCatalog.forTeamId('team-28'),
                    homeTeam: HardwoodFranchiseCatalog.forTeamId('team-9'),
                    awayRecord: '18-10',
                    homeRecord: '20-8',
                    roundLabel: 'CVF vs MCV DARK CHECK',
                    matchupTag: 'RUNTIME',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await _snap(
      tester,
      key,
      '01-all-30-and-cvf-mcv-desktop.png',
      size: const Size(1100, 760),
    );

    // 2. Franchise Selection (Mobile)
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: buildHardwoodCommandTheme(),
          home: CareerSelectTeamScreen(careerController: controller),
        ),
      ),
    );
    await _snap(tester, key, '02-franchise-selection-mobile.png');

    // 3. Career Home Dashboard (Mobile)
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: buildHardwoodCommandTheme(),
          home: Scaffold(
            body: CareerHomeScreen(controller: controller, onSelectTab: (_) {}),
          ),
        ),
      ),
    );
    await _snap(tester, key, '03-career-home-mobile.png');

    // 4. League Standings (Mobile 28px logos)
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: buildHardwoodCommandTheme(),
          home: RegularSeasonStandingsScreen(career: career),
        ),
      ),
    );
    await _snap(tester, key, '04-league-standings-mobile.png');

    // 5. Team Schedule (Mobile 32px logos)
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: buildHardwoodCommandTheme(),
          home: RegularSeasonScheduleScreen(career: career),
        ),
      ),
    );
    await _snap(tester, key, '05-team-schedule-mobile.png');

    // 6. Trade Proposal (Desktop)
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: buildHardwoodCommandTheme(),
          home: CareerTradeScreen(controller: controller),
        ),
      ),
    );
    await _snap(
      tester,
      key,
      '06-trade-proposal-desktop.png',
      size: const Size(1100, 760),
    );

    // 7. Trade Inbox (Mobile)
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: buildHardwoodCommandTheme(),
          home: TradeInboxScreen(controller: controller),
        ),
      ),
    );
    await _snap(tester, key, '07-trade-inbox-mobile.png');

    // 8. Career History (Mobile)
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: buildHardwoodCommandTheme(),
          home: Scaffold(
            body: CareerCareerTab(
              controller: controller,
              onReturnToMainMenu: () {},
            ),
          ),
        ),
      ),
    );
    await _snap(tester, key, '08-career-history-mobile.png');

    // 9. Jersey & Tactical Court Presentation (Desktop)
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: buildHardwoodCommandTheme(),
          home: Scaffold(
            appBar: AppBar(title: const Text('Jersey & Court Presentation')),
            body: Padding(
              padding: const EdgeInsets.all(24),
              child: Wrap(
                spacing: 32,
                runSpacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  HardwoodJerseyGraphic(
                    identity: HardwoodFranchiseCatalog.forTeamId('team-9'),
                    number: 23,
                    width: 110,
                    height: 128,
                  ),
                  HardwoodJerseyGraphic(
                    identity: HardwoodFranchiseCatalog.forTeamId('team-10'),
                    number: 11,
                    width: 110,
                    height: 128,
                  ),
                  HardwoodJerseyGraphic(
                    identity: HardwoodFranchiseCatalog.forTeamId('team-28'),
                    number: 7,
                    width: 110,
                    height: 128,
                  ),
                  const SizedBox(
                    width: 260,
                    child: HardwoodTacticalCourt(height: 150),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await _snap(
      tester,
      key,
      '09-jersey-and-court-desktop.png',
      size: const Size(1000, 360),
    );
  });
}
