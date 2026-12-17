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
import 'package:basketball_manager/features/career/widgets/hardwood_components.dart';
import 'package:basketball_manager/features/career/widgets/hardwood_editorial_components.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

import '../packages/simulation_core/test/support/career_season_fixtures.dart';

const String _outDir = r'E:\ballgorithm-releases\UX-LOGO-06-Final-Acceptance';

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
    await Future<void>.delayed(const Duration(milliseconds: 60));
  });
  await tester.pump();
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

GmCareer _buildCareer({String id = 'ux-logo-06-disposable'}) {
  final setup = const CareerSetupService().generate(
    const CareerSetupRequest(
      selectedTeamId: TeamId('team-1'),
      selectedSituation: FranchiseSituation.contender,
      seed: 20261028,
    ),
  );
  var c = GmCareer.fromSetupResult(setup, id: id);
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
  for (var r = 1; r <= 4; r++) {
    c = const RegularSeasonRoundService().simulateNextRound(
      c,
      expectedRoundNumber: r,
    );
  }
  return c;
}

GmCareer _buildCareerWithPendingOffers() {
  final scheduled = scheduledSeason(
    clearOffseason(
      preFreeAgencyOffseason(
        seed: 20261028,
        situation: FranchiseSituation.tanking,
      ),
    ),
  );
  final round10 = completedRegularSeasonThrough(scheduled, completedRounds: 10);
  final afterAiMarket =
      AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
        round10,
        maxTransactionsPerMarket: 0,
      ).career;
  return IncomingTradeOfferCoordinator.processCompletedRound(
    afterAiMarket,
  ).career;
}

void main() {
  late GmCareer career;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadProductionFonts();
    career = _buildCareer();
  });

  testWidgets('responsive layout sweep (320x640, 393x852, 720x900, 1280x800)', (
    tester,
  ) async {
    final storage = InMemoryGmCareerStorage({
      'default': GmCareerCodec.encode(career),
    });
    final controller = GmCareerController(storage: storage);
    await controller.loadCareer();

    for (final size in const [
      Size(320, 640),
      Size(393, 852),
      Size(720, 900),
      Size(1280, 800),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: Scaffold(
            body: CareerHomeScreen(controller: controller, onSelectTab: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Failed at $size');
    }
  });

  testWidgets('capture all 12 UX-LOGO-06 final acceptance screenshots', (
    tester,
  ) async {
    final key = GlobalKey();
    final storage = InMemoryGmCareerStorage({
      'default': GmCareerCodec.encode(career),
    });
    final controller = GmCareerController(storage: storage);
    await controller.loadCareer();

    // 01 Complete 30-franchise collection + CVF/CLS & MCV dark
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: Scaffold(
            appBar: AppBar(title: const Text('30 Canonical Franchises')),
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
                  const SizedBox(height: 16),
                  HardwoodMatchupHero(
                    awayTeam: HardwoodFranchiseCatalog.forTeamId('team-28'),
                    homeTeam: HardwoodFranchiseCatalog.forTeamId('team-9'),
                    awayRecord: '18-10',
                    homeRecord: '20-8',
                    roundLabel: 'CVF (FALCONS) @ MCV (VIPERS)',
                    matchupTag: 'CONTRAST CHECK',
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
      '01-complete-franchise-collection.png',
      size: const Size(1100, 760),
    );

    // 02 Franchise selection
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: CareerSelectTeamScreen(careerController: controller),
        ),
      ),
    );
    await _snap(tester, key, '02-franchise-selection.png');

    // 03 Career Home (with standings preview logos + icons + clean text)
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: Scaffold(
            body: CareerHomeScreen(controller: controller, onSelectTab: (_) {}),
          ),
        ),
      ),
    );
    await _snap(tester, key, '03-career-home.png');

    // 04 Standings
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: RegularSeasonStandingsScreen(career: career),
        ),
      ),
    );
    await _snap(tester, key, '04-standings.png');

    // 05 Schedule and matchups
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: RegularSeasonScheduleScreen(career: career),
        ),
      ),
    );
    await _snap(tester, key, '05-schedule-and-matchups.png');

    // 06 Trade Partner dropdown open
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: CareerTradeScreen(controller: controller),
        ),
      ),
    );
    await tester.binding.setSurfaceSize(const Size(1100, 760));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<TeamId>));
    await tester.pumpAndSettle();
    await _snap(
      tester,
      key,
      '06-trade-partner-dropdown-open.png',
      size: const Size(1100, 760),
    );

    // 07 Populated trade proposal (select partner first)
    await tester.tap(find.text('Ironvale Forge').last);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('trade-partner-identity')),
        matching: find.byType(HardwoodFranchiseLogo),
      ),
      findsOneWidget,
    );
    expect(find.byType(FranchiseCrestBadge), findsNothing);
    for (final icon in tester.widgetList<Icon>(
      find.byIcon(Icons.monetization_on),
    )) {
      expect(icon.size, isNotNull);
      expect(icon.size!, inInclusiveRange(12.0, 16.0));
    }
    await _snap(
      tester,
      key,
      '07-populated-trade-proposal.png',
      size: const Size(1100, 760),
    );

    // 08 Trade Inbox (populated with deterministic pending offer)
    final inboxCareer = _buildCareerWithPendingOffers();
    final pendingOffers =
        inboxCareer.incomingTradeOffers
            .where((offer) => offer.isPending)
            .toList()
          ..sort((a, b) => a.id.compareTo(b.id));
    expect(pendingOffers, isNotEmpty);
    final inboxStorage = InMemoryGmCareerStorage({
      'default': GmCareerCodec.encode(inboxCareer),
    });
    final inboxController = GmCareerController(storage: inboxStorage);
    await inboxController.loadCareer();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: TradeInboxScreen(controller: inboxController),
        ),
      ),
    );
    await _snap(tester, key, '08-trade-inbox.png');
    final firstOffer = pendingOffers.first;
    await tester.tap(find.byKey(ValueKey('offer-card-${firstOffer.id}')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(ValueKey('offer-detail-${firstOffer.id}')),
      findsOneWidget,
    );
    expect(find.text('YOU RECEIVE'), findsOneWidget);
    expect(find.text('YOU SEND'), findsOneWidget);

    // 09 Refined jersey collection (AUR, MCV, CRM, CVF, NGL, KSM)
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: Scaffold(
            appBar: AppBar(title: const Text('Refined Jersey Collection')),
            body: Padding(
              padding: const EdgeInsets.all(24),
              child: Wrap(
                spacing: 24,
                runSpacing: 24,
                children: [
                  for (final id in const [
                    'team-1',
                    'team-9',
                    'team-10',
                    'team-28',
                    'team-5',
                    'team-19',
                  ])
                    HardwoodJerseyGraphic(
                      identity: HardwoodFranchiseCatalog.forTeamId(id),
                      number: 23,
                      width: 112,
                      height: 132,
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
      '09-refined-jersey-collection.png',
      size: const Size(900, 360),
    );

    // 10 Court presentation
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: const Scaffold(
            body: HardwoodArenaBackdrop(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: SizedBox(
                    width: 360,
                    child: HardwoodTacticalCourt(height: 220),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await _snap(
      tester,
      key,
      '10-court-presentation.png',
      size: const Size(800, 420),
    );

    // 11 Career history
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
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
    await _snap(tester, key, '11-career-history.png');

    // 12 Icon & currency rendering verification
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: Scaffold(
            appBar: AppBar(title: const Text('Icon & Currency Verification')),
            body: Padding(
              padding: const EdgeInsets.all(24),
              child: Builder(
                builder: (ctx) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Wrap(
                      spacing: 16,
                      children: [
                        Icon(Icons.monetization_on, color: Color(0xFFF5A623)),
                        Icon(Icons.inbox, color: Colors.white),
                        Icon(Icons.play_arrow, color: Color(0xFFF5A623)),
                        Icon(Icons.tune, color: Colors.white),
                        Icon(Icons.swap_horiz, color: Colors.white),
                        Icon(
                          Icons.emoji_events_rounded,
                          color: Color(0xFFF5A623),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text.rich(moneySpan(ctx, 4400, signed: true)),
                    const SizedBox(height: 8),
                    Text.rich(moneySpan(ctx, 36600)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await _snap(
      tester,
      key,
      '12-icon-rendering-verification.png',
      size: const Size(640, 260),
    );
  });
}
