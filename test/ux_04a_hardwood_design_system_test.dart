import 'dart:io';
import 'dart:ui' as ui;

import 'package:basketball_manager/features/career/hardwood_design_gallery_screen.dart';
import 'package:basketball_manager/features/career/widgets/hardwood_artwork.dart';
import 'package:basketball_manager/features/career/widgets/hardwood_editorial_components.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

const String _artifactDir =
    r'E:\ballgorithm-releases\UX-04A-Hardwood-Design-System';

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
  GlobalKey boundaryKey, {
  String? fileName,
}) async {
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 2.0));
  final byteData = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  final bytes = byteData!.buffer.asUint8List();
  if (fileName != null) {
    final dir = Directory(_artifactDir);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    File('${dir.path}\\$fileName').writeAsBytesSync(bytes);
  }
  return bytes;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadBundledBarlowFonts();
  });

  group('UX-04A Design Tokens & Franchise Identity', () {
    testWidgets('mounts all four ThemeExtensions and NoSplash', (tester) async {
      late HardwoodCommandTokens tokens;
      late HardwoodTypography type;
      late HardwoodComponentTokens comp;
      late HardwoodFranchiseTheme franchise;
      late ThemeData theme;

      await tester.pumpWidget(
        MaterialApp(
          theme: buildHardwoodCommandTheme(
            franchise: HardwoodFranchiseCatalog.ironvaleForge,
          ),
          home: Builder(
            builder: (context) {
              theme = Theme.of(context);
              tokens = context.tokens;
              type = context.typeScale;
              comp = context.componentTokens;
              franchise = context.franchiseTheme;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(theme.splashFactory, NoSplash.splashFactory);
      expect(tokens.bgCanvas, HardwoodPrimitives.arenaCanvas);
      expect(
        tokens.teamPrimary,
        HardwoodFranchiseCatalog.ironvaleForge.primaryColor,
      );
      expect(type.gameWordmark.fontFamily, 'BarlowCondensed');
      expect(type.bodyText.fontFamily, 'Barlow');
      expect(
        type.overallRating.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(comp.navIndicatorThickness, 3.0);
      expect(franchise.identity.abbreviation, 'IRV');
    });

    test('resolves all 30 simulation_core teamCatalog entries', () {
      for (final seed in teamCatalog) {
        final resolved = HardwoodFranchiseCatalog.forTeamId(seed.id);
        expect(resolved.teamId, seed.id);
        expect(resolved.name, seed.name);
        expect(resolved.abbreviation, seed.abbreviation);
      }
      expect(
        HardwoodFranchiseCatalog.auroraComets.crestKind,
        HardwoodCrestKind.comet,
      );
      expect(
        HardwoodFranchiseCatalog.ironvaleForge.crestKind,
        HardwoodCrestKind.forge,
      );
    });
  });

  group('UX-04A Navigation, Interaction & Accessibility', () {
    testWidgets(
      '4-destination nav bar supports selection, disabled, and >=48dp targets',
      (tester) async {
        HardwoodNavDestination selected = HardwoodNavDestination.home;

        await tester.pumpWidget(
          MaterialApp(
            theme: buildHardwoodCommandTheme(),
            home: StatefulBuilder(
              builder: (context, setState) {
                return Scaffold(
                  bottomNavigationBar: HardwoodBottomNavBar(
                    selected: selected,
                    disabledDestinations: const {HardwoodNavDestination.league},
                    onSelected: (dest) => setState(() => selected = dest),
                  ),
                );
              },
            ),
          ),
        );

        for (final keyName in [
          'hardwood-nav-home',
          'hardwood-nav-team',
          'hardwood-nav-market',
          'hardwood-nav-league',
        ]) {
          final rect = tester.getRect(find.byKey(ValueKey(keyName)));
          expect(rect.height, greaterThanOrEqualTo(48.0));
        }

        await tester.tap(find.byKey(const ValueKey('hardwood-nav-team')));
        await tester.pump();
        expect(selected, HardwoodNavDestination.myTeam);

        // Disabled tab must not change selection.
        await tester.tap(find.byKey(const ValueKey('hardwood-nav-league')));
        await tester.pump();
        expect(selected, HardwoodNavDestination.myTeam);
      },
    );

    testWidgets(
      'gallery interactions: franchise switch, sort, CTA, confirmation dialog',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(393, 852));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            theme: buildHardwoodCommandTheme(),
            home: const HardwoodDesignGalleryScreen(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('gallery-switch-irv')));
        await tester.pumpAndSettle();

        final sortFinder = find.byKey(const ValueKey('roster-sort-salary'));
        await tester.scrollUntilVisible(
          sortFinder,
          240,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(sortFinder);
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: sortFinder,
            matching: find.byIcon(Icons.arrow_drop_down),
          ),
          findsOneWidget,
        );

        final ctaFinder = find.byKey(const ValueKey('gallery-primary-cta'));
        await tester.scrollUntilVisible(
          ctaFinder,
          240,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(ctaFinder);
        await tester.pumpAndSettle();
        expect(find.text('ROUND QUEUED (1)'), findsOneWidget);

        final dialogBtn = find.byKey(const ValueKey('gallery-open-dialog'));
        await tester.scrollUntilVisible(
          dialogBtn,
          240,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(dialogBtn);
        await tester.pumpAndSettle();
        expect(find.text('Confirm Player Release'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('hardwood-dialog-cancel')));
        await tester.pumpAndSettle();
        expect(find.text('Confirm Player Release'), findsNothing);
      },
    );
  });

  group('UX-04A Responsive Rendering & Genuine Text-Scale Verification', () {
    const viewports = <(String, Size)>[
      ('05_gallery_320x640.png', Size(320, 640)),
      ('06_gallery_360x640.png', Size(360, 640)),
      ('07_gallery_360x820.png', Size(360, 820)),
      ('08_gallery_393x852.png', Size(393, 852)),
      ('09_gallery_720x900.png', Size(720, 900)),
      ('10_gallery_1280x800.png', Size(1280, 800)),
    ];

    for (final vp in viewports) {
      testWidgets(
        'renders gallery cleanly at ${vp.$2.width.toInt()}x${vp.$2.height.toInt()}',
        (tester) async {
          final key = GlobalKey();
          await tester.binding.setSurfaceSize(vp.$2);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildHardwoodCommandTheme(),
              home: RepaintBoundary(
                key: key,
                child: const HardwoodDesignGalleryScreen(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          final bytes = await _capturePng(tester, key, fileName: vp.$1);
          expect(bytes.length, greaterThan(5000));
        },
      );
    }

    testWidgets(
      '360x820 text scale 1.0x vs 1.35x produces genuine layout & pixel delta',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 820));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        Future<(Uint8List bytes, double headerHeight, double heroHeight)>
        renderAtScale(double scale, String fileName) async {
          final boundaryKey = GlobalKey();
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
                key: boundaryKey,
                child: const HardwoodDesignGalleryScreen(),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final headerHeight = tester
              .getRect(find.byType(HardwoodFranchiseHeader))
              .height;
          final heroHeight = tester
              .getRect(find.byType(HardwoodMatchupHero))
              .height;
          final bytes = await _capturePng(
            tester,
            boundaryKey,
            fileName: fileName,
          );
          return (bytes, headerHeight, heroHeight);
        }

        final normal = await renderAtScale(
          1.0,
          '11_gallery_360x820_scale_1_00.png',
        );
        final large = await renderAtScale(
          1.35,
          '12_gallery_360x820_scale_1_35.png',
        );

        expect(large.$2, greaterThan(normal.$2));
        expect(large.$3, greaterThan(normal.$3));
        expect(large.$1, isNot(equals(normal.$1)));
      },
    );

    testWidgets(
      'renders typography, token, franchise, and artwork review sheets',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(840, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        Future<void> renderSheet(String fileName, Widget child) async {
          final key = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildHardwoodCommandTheme(),
              home: Scaffold(
                backgroundColor: HardwoodPrimitives.arenaCanvas,
                body: RepaintBoundary(
                  key: key,
                  child: Container(
                    color: HardwoodPrimitives.arenaCanvas,
                    padding: const EdgeInsets.all(24),
                    child: child,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final bytes = await _capturePng(tester, key, fileName: fileName);
          expect(bytes.length, greaterThan(2000));
        }

        await renderSheet(
          '01_typography_sheet.png',
          Builder(
            builder: (context) {
              final type = context.typeScale;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Typography Scale (BarlowCondensed + Barlow)',
                    style: type.screenTitle,
                  ),
                  const SizedBox(height: 12),
                  Text('BALLGORITHM', style: type.gameWordmark),
                  Text(
                    'ROUND 25 • TIP-OFF MATCHUP',
                    style: type.sportsHeadline,
                  ),
                  Text('Aurora Comets', style: type.screenTitle),
                  Text('Nadir Abernathy', style: type.playerName),
                  Text('Starting Five (Auto)', style: type.sectionHeading),
                  Text('84 OVR', style: type.overallRating),
                  Text('24.8 PPG  |  1,450 CU', style: type.largeStatistic),
                  Text(
                    'SG  Darian Castellan   2,400 CU • 3y   76   81',
                    style: type.tableData,
                  ),
                  Text(
                    'Body text: Regular season roster management and contract extensions.',
                    style: type.bodyText,
                  ),
                  Text(
                    'PLAY NEXT ROUND',
                    style: type.buttonLabel.copyWith(
                      color: HardwoodPrimitives.gold500,
                    ),
                  ),
                  Text(
                    'Season 1 • Round 24 of 82 • Offline Local Save',
                    style: type.secondaryLabel,
                  ),
                ],
              );
            },
          ),
        );

        await renderSheet(
          '02_color_tokens_sheet.png',
          Builder(
            builder: (context) {
              final t = context.tokens;
              final swatches = <(String, Color)>[
                ('bgCanvas #0A0D14', t.bgCanvas),
                ('bgSurface #111622', t.bgSurface),
                ('bgElevated #182030', t.bgElevated),
                ('accentPrimary #F5A623', t.accentPrimary),
                ('accentSecondary #38BDF8', t.accentSecondary),
                ('statusSuccess #10B981', t.statusSuccess),
                ('statusWarning #F97316', t.statusWarning),
                ('statusDanger #EF4444', t.statusDanger),
                ('textPrimary #F3F4F6', t.textPrimary),
                ('textSecondary #9CA3AF', t.textSecondary),
                ('textMuted #7C8EA6', t.textMuted),
                ('hairlineDivider #1E2636', t.hairlineDivider),
              ];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hardwood Color & Semantic Tokens',
                    style: context.typeScale.screenTitle,
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: swatches
                        .map(
                          (s) => Container(
                            width: 185,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: t.bgSurface,
                              border: Border.all(color: t.borderSubtle),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: s.$2,
                                    border: Border.all(color: t.textMuted),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    s.$1,
                                    style: context.typeScale.secondaryLabel
                                        .copyWith(color: t.textPrimary),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              );
            },
          ),
        );

        await renderSheet(
          '03_franchise_identity_sheet.png',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const HardwoodSectionHeading(
                title: 'Franchise Identity Previews',
              ),
              HardwoodMatchupHero(
                awayTeam: HardwoodFranchiseCatalog.auroraComets,
                homeTeam: HardwoodFranchiseCatalog.ironvaleForge,
                awayRecord: '14-10 • #12',
                homeRecord: '16-8 • #6',
                roundLabel: 'ROUND 25 • AWAY',
                matchupTag: 'BROADCAST SPLIT',
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  const HardwoodFranchiseLogo(
                    identity: HardwoodFranchiseCatalog.auroraComets,
                    size: 64,
                  ),
                  const SizedBox(width: 16),
                  const HardwoodJerseyGraphic(
                    identity: HardwoodFranchiseCatalog.auroraComets,
                    number: 5,
                  ),
                  const SizedBox(width: 36),
                  const HardwoodFranchiseLogo(
                    identity: HardwoodFranchiseCatalog.ironvaleForge,
                    size: 64,
                  ),
                  const SizedBox(width: 16),
                  const HardwoodJerseyGraphic(
                    identity: HardwoodFranchiseCatalog.ironvaleForge,
                    number: 21,
                  ),
                ],
              ),
            ],
          ),
        );

        await renderSheet(
          '04_representative_artwork_sheet.png',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BallgorithmWordmark(),
              const SizedBox(height: 16),
              const HardwoodTacticalCourt(height: 150),
              const SizedBox(height: 16),
              Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  for (final entry in <(HardwoodPortraitStyle, int)>[
                    (HardwoodPortraitStyle.playmaker, 3),
                    (HardwoodPortraitStyle.sharpshooter, 11),
                    (HardwoodPortraitStyle.wingDefender, 24),
                    (HardwoodPortraitStyle.stretchForward, 5),
                    (HardwoodPortraitStyle.rimProtector, 33),
                    (HardwoodPortraitStyle.sixthMan, 8),
                  ])
                    HardwoodPlayerPortrait(
                      identity: HardwoodFranchiseCatalog.auroraComets,
                      jerseyNumber: entry.$2,
                      style: entry.$1,
                      size: 64,
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  for (final dest in HardwoodNavDestination.values) ...[
                    HardwoodNavIcon(
                      destination: dest,
                      color: HardwoodPrimitives.gold500,
                      size: 28,
                    ),
                    const SizedBox(width: 24),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  });
}
