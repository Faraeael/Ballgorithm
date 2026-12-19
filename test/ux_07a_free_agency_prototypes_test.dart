import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/free_agent_offer_screen.dart';
import 'package:basketball_manager/features/career/free_agents_screen.dart';
import 'package:basketball_manager/features/career/league_market_summary_screen.dart';
import 'package:basketball_manager/features/career/widgets/hardwood_artwork.dart';
import 'package:basketball_manager/features/career/widgets/hardwood_components.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

import 'ux_07a/fixtures.dart';
import 'ux_07a/prototype_app.dart';

const _outputPath = r'E:\ballgorithm-releases\UX-07A-R2';
const _r1Path = r'E:\ballgorithm-releases\UX-07A-R1';
const _referencePath = r'E:\ballgorithm-releases\UX-07A-References';
const _seed = 20261028;
const _marketSize = Size(393, 852);
const _positionKeys = ['all', 'pg', 'sg', 'sf', 'pf', 'c'];
const _viewports = [
  Size(320, 640),
  Size(360, 800),
  Size(393, 852),
  Size(412, 915),
];

late GmCareerController _sharedController;

Future<GmCareerController> _controller() async {
  final controller = GmCareerController(storage: InMemoryGmCareerStorage());
  await controller.startCareer(
    const CareerSetupService().generate(
      const CareerSetupRequest(
        selectedTeamId: TeamId('team-1'),
        selectedSituation: FranchiseSituation.playIn,
        seed: _seed,
      ),
    ),
  );
  return controller;
}

Ux07aPrototypeSession _session() =>
    Ux07aPrototypeSession.fromCareer(_sharedController.career!);

HardwoodFranchiseIdentity _identity(GmCareerController controller) {
  final career = controller.career!;
  return HardwoodFranchiseCatalog.forTeamId(
    career.userFranchiseId.value,
    fallbackName: career.userTeam.name,
    fallbackAbbreviation: career.userTeam.abbreviation,
  );
}

Future<void> _pump(
  WidgetTester tester,
  Ux07aPrototypeSession session, {
  Size size = _marketSize,
  int scale = 100,
  Ux07aPage page = Ux07aPage.market,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.binding.setSurfaceSize(size);
  session.textScalePercent = scale;
  await tester.pumpWidget(
    Ux07aPrototypeApp(session: session, initialPage: page),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Rect _rect(WidgetTester tester, String key) =>
    tester.getRect(find.byKey(ValueKey(key)));

Future<void> _pumpProduction(
  WidgetTester tester,
  GmCareerController controller,
  Widget home,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildHardwoodCommandTheme(franchise: _identity(controller)),
      builder: (context, child) => RepaintBoundary(
        key: const ValueKey('ux07a-capture-root'),
        child: child ?? const SizedBox.shrink(),
      ),
      home: home,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _capture(WidgetTester tester, String filename) async {
  // Let asynchronous franchise artwork finish decoding before the snapshot.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 120)),
  );
  await tester.pump();
  await tester.pump();
  expect(tester.takeException(), isNull, reason: filename);
  final boundary =
      tester.renderObject(find.byKey(const ValueKey('ux07a-capture-root')))
          as RenderRepaintBoundary;
  await tester.runAsync(() async {
    await Directory(_outputPath).create(recursive: true);
    final image = await boundary.toImage(pixelRatio: 1.5);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    await File(
      '$_outputPath${Platform.pathSeparator}$filename',
    ).writeAsBytes(data!.buffer.asUint8List(), flush: true);
  });
}

Future<void> _scrollToEnd(WidgetTester tester) async {
  final list = find.byKey(const ValueKey('ux07a-market-scroll'));
  for (var i = 0; i < 40; i++) {
    await tester.drag(list, const Offset(0, -2000));
    await tester.pumpAndSettle();
  }
}

/// Fully visible player rows between the results bar and the bottom action.
int _visiblePlayers(WidgetTester tester, Ux07aPrototypeSession session) {
  final top = _rect(tester, 'ux07a-sort').bottom;
  final bottom = _rect(tester, 'ux07a-bottom-action').top;
  var count = 0;
  for (final player in session.filteredPlayers) {
    final finder = find.byKey(ValueKey('ux07a-player-${player.id}'));
    if (finder.evaluate().isEmpty) continue;
    final rect = tester.getRect(finder);
    if (rect.top >= top - 0.5 && rect.bottom <= bottom + 0.5) count++;
  }
  return count;
}

Future<void> _writeComparison(
  WidgetTester tester,
  String output,
  List<(String label, String path)> sources,
) async {
  await tester.runAsync(() async {
    const cellWidth = 390;
    const cellHeight = 920;
    const headingHeight = 54;
    const gap = 12;
    final columns = sources.length;
    final width = columns * cellWidth + (columns + 1) * gap;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawColor(const Color(0xff10151b), BlendMode.src);
    for (var index = 0; index < sources.length; index++) {
      final (label, path) = sources[index];
      final left = (gap + index * (cellWidth + gap)).toDouble();
      TextPainter(
          text: TextSpan(
            text: label,
            style: const TextStyle(
              color: Colors.white,
              fontFamily: 'Barlow',
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          textDirection: TextDirection.ltr,
        )
        ..layout(maxWidth: (cellWidth - 16).toDouble())
        ..paint(canvas, Offset(left + 8.0, (gap + 6).toDouble()));
      TextPainter(
          text: TextSpan(
            text: path.split('\\').last,
            style: const TextStyle(
              color: Color(0xffb9c2cf),
              fontFamily: 'Barlow',
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          maxLines: 1,
          ellipsis: '…',
          textDirection: TextDirection.ltr,
        )
        ..layout(maxWidth: (cellWidth - 16).toDouble())
        ..paint(canvas, Offset(left + 8.0, (gap + 29).toDouble()));
      final codec = await ui.instantiateImageCodec(
        await File(path).readAsBytes(),
      );
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final scale = math
          .min(
            (cellWidth - 20) / image.width,
            (cellHeight - headingHeight - 12) / image.height,
          )
          .toDouble();
      final imageWidth = image.width * scale;
      final imageHeight = image.height * scale;
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Rect.fromLTWH(
          left + (cellWidth - imageWidth) / 2,
          (gap + headingHeight).toDouble(),
          imageWidth,
          imageHeight,
        ),
        Paint()..filterQuality = FilterQuality.high,
      );
      image.dispose();
      codec.dispose();
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, cellHeight + 2 * gap);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(
      '$_outputPath${Platform.pathSeparator}$output',
    ).writeAsBytes(data!.buffer.asUint8List(), flush: true);
    image.dispose();
    picture.dispose();
  });
}

Future<void> _writeReviewSheet(
  WidgetTester tester,
  String filename,
  List<String> screenshots, {
  int columns = 2,
}) async {
  await tester.runAsync(() async {
    const cellWidth = 390;
    const cellHeight = 840;
    const titleHeight = 30;
    const gap = 8;
    final rows = (screenshots.length / columns).ceil();
    final width = columns * cellWidth + (columns + 1) * gap;
    final height = rows * cellHeight + (rows + 1) * gap;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawColor(const Color(0xff10151b), BlendMode.src);
    for (var index = 0; index < screenshots.length; index++) {
      final file = File('$_outputPath\\${screenshots[index]}');
      final codec = await ui.instantiateImageCodec(await file.readAsBytes());
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final column = index % columns;
      final row = index ~/ columns;
      final left = (gap + column * (cellWidth + gap)).toDouble();
      final top = (gap + row * (cellHeight + gap)).toDouble();
      final title = TextPainter(
        text: TextSpan(
          text: screenshots[index],
          style: const TextStyle(
            color: Colors.white,
            fontFamily: 'Barlow',
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: (cellWidth - 16).toDouble());
      title.paint(canvas, Offset(left + 8, top + 7));
      final scale = math
          .min(
            (cellWidth - 16) / image.width,
            (cellHeight - titleHeight - 10) / image.height,
          )
          .toDouble();
      final destination = Rect.fromLTWH(
        left + 8,
        top + titleHeight,
        image.width * scale,
        image.height * scale,
      );
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        destination,
        Paint()..filterQuality = FilterQuality.medium,
      );
      image.dispose();
      codec.dispose();
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(
      '$_outputPath${Platform.pathSeparator}$filename',
    ).writeAsBytes(data!.buffer.asUint8List(), flush: true);
    image.dispose();
    picture.dispose();
  });
}

Future<void> _loadBundledFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font in (entry['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _loadBundledFonts();
    _sharedController = await _controller();
  });
  tearDownAll(() => _sharedController.dispose());

  group('fixtures', () {
    test('player names are unique and carry no numeric suffix', () {
      final players = _session().players;
      final names = players.map((p) => p.name).toList();
      expect(names.toSet().length, names.length);
      expect(names.where((n) => RegExp(r'\d').hasMatch(n)), isEmpty);
      expect(names[1], 'Devon Hale');
      expect(names, contains('Theodore Montgomery North'));
    });

    test('sorting is deterministic with documented tie-breakers', () {
      final session = _session();
      for (final sort in Ux07aSort.values) {
        session.setSort(sort);
        final players = session.filteredPlayers;
        for (var i = 1; i < players.length; i++) {
          final a = players[i - 1];
          final b = players[i];
          int primary(Ux07aPlayerFixture p) => switch (sort) {
            Ux07aSort.overall => p.overall,
            Ux07aSort.age => p.age,
            Ux07aSort.salary => p.askingSalary,
            Ux07aSort.name => 0,
            Ux07aSort.position => p.position.index,
          };
          if (sort == Ux07aSort.name) {
            expect(a.name.compareTo(b.name) <= 0, isTrue, reason: '$sort');
            continue;
          }
          final pa = primary(a);
          final pb = primary(b);
          expect(session.sortAscending ? pa <= pb : pa >= pb, isTrue);
          if (pa == pb && sort != Ux07aSort.overall) {
            expect(a.overall >= b.overall, isTrue, reason: 'tie: overall');
            if (a.overall == b.overall) {
              expect(
                a.name.compareTo(b.name) <= 0,
                isTrue,
                reason: 'tie: name',
              );
            }
          }
        }
      }
      session.setSort(Ux07aSort.age);
      final ascending = session.filteredPlayers.map((p) => p.id).toList();
      session.setSortAscending(false);
      session.setSortAscending(true);
      expect(session.filteredPlayers.map((p) => p.id), ascending);
    });
  });

  group('finances derive from one source', () {
    test('initial offers, reservations and totals agree', () {
      final session = _session();
      final offers = session.offers;
      expect(offers.map((o) => o.firstYearSalary), [5400, 4200, 3000]);
      expect(session.pendingCapReserve, 12600);
      expect(session.confirmedPayroll, 22500);
      expect(
        session.confirmedPayroll + session.availableCapRoom,
        FinancialRules.salaryCap,
      );
      expect(session.capRoomAfterOffers, 18500 - 12600);
      expect(session.cashAfterOffers, 24000 - 12600);
      expect(offers[0].totalValue, 5400 + 5670 + 5953);
      expect(offers[1].totalValue, 4200 + 4410);
      expect(offers[2].totalValue, 3000);
    });

    test('withdrawal frees exactly the withdrawn first-year salary', () {
      final session = _session();
      final before = session.capRoomAfterOffers;
      session.withdraw(session.offers[1]);
      expect(session.capRoomAfterOffers, before + 4200);
      expect(session.pendingCapReserve, 5400 + 3000);
    });

    test('resolution signs, declines and loses; confirmed totals follow', () {
      final session = _session()..advanceRound();
      final ours = session.resultRows[1]!.where((r) => r.ours).toList();
      expect(ours.map((r) => r.result), [
        Ux07aResult.signed,
        Ux07aResult.declined,
        Ux07aResult.signedElsewhere,
      ]);
      expect(session.confirmedAnnual, 5400);
      expect(session.availableCapRoom, 13100);
      expect(session.projectedCash, 18600);
      expect(session.rosterCount, 13);
      expect(session.offers, isEmpty);
      expect(session.pendingCapReserve, 0);
      expect(session.round, 2);
    });

    test(
      'completion: ready reaches 14 and shortage reports the exact need',
      () {
        final ready = _session()..runToCompletion(ready: true);
        expect(ready.rosterCount, 14);
        expect(ready.standardNeeded, 0);
        expect(ready.availableCapRoom, 18500 - 5400 - 3300);
        final short = _session()..runToCompletion(ready: false);
        expect(short.rosterCount, 13);
        expect(short.standardNeeded, 1);
        expect(short.completed, isTrue);
      },
    );

    test(
      'summed first-year amounts shown on offer cards equal the reserve',
      () {
        final session = _session();
        final shown = session.offers.fold<int>(
          0,
          (s, o) => s + o.firstYearSalary,
        );
        expect(shown, session.pendingCapReserve);
      },
    );
  });

  group('position selector geometry', () {
    for (final size in _viewports) {
      for (final scale in const [100, 125, 150]) {
        testWidgets('${size.width.toInt()}x${size.height.toInt()} @ $scale%', (
          tester,
        ) async {
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final session = _session();
          final viewport = Offset.zero & size;
          for (final view in Ux07aMarketView.values) {
            session.view = view;
            await _pump(tester, session, size: size, scale: scale);
            final rects = [
              for (final k in _positionKeys) _rect(tester, 'ux07a-position-$k'),
            ];
            final selector = _rect(tester, 'ux07a-position-selector');
            for (final r in rects) {
              expect(viewport.contains(r.topLeft), isTrue, reason: '$r');
              expect(viewport.contains(r.bottomRight), isTrue, reason: '$r');
              expect(r.height, greaterThanOrEqualTo(47.9));
              expect(r.width, greaterThanOrEqualTo(47.9));
              expect(selector.inflate(1).contains(r.topLeft), isTrue);
              expect(selector.inflate(1).contains(r.bottomRight), isTrue);
            }
            for (var i = 0; i < rects.length; i++) {
              for (var j = i + 1; j < rects.length; j++) {
                expect(
                  rects[i].deflate(0.01).overlaps(rects[j].deflate(0.01)),
                  isFalse,
                );
              }
            }
            expect(
              rects.map((r) => r.top.round()).toSet().length,
              1,
              reason: 'one balanced row up to 1.5x',
            );
            final widths = rects.map((r) => r.width);
            expect(
              widths.reduce(math.max) - widths.reduce(math.min),
              lessThan(1.0),
              reason: 'equal regions',
            );
            expect(
              find.descendant(
                of: find.byKey(const ValueKey('ux07a-position-selector')),
                matching: find.byType(Scrollable),
              ),
              findsNothing,
            );
            final others = [
              _rect(tester, 'ux07a-sort'),
              _rect(tester, 'ux07a-search'),
              _rect(tester, 'ux07a-view-toggle'),
              _rect(tester, 'ux07a-filters'),
            ];
            for (final other in others) {
              expect(viewport.contains(other.topLeft), isTrue);
              expect(other.right, lessThanOrEqualTo(size.width + 0.01));
              for (final r in rects) {
                expect(
                  r.deflate(0.01).overlaps(other.deflate(0.01)),
                  isFalse,
                  reason: '$r vs $other',
                );
              }
            }
            expect(
              _rect(tester, 'ux07a-search').width,
              greaterThanOrEqualTo(scale == 100 ? 120 : 100),
              reason: 'search stays useful',
            );
            expect(tester.takeException(), isNull);
          }
          for (final k in _positionKeys.reversed) {
            await _tapKey(tester, 'ux07a-position-$k');
            expect(
              session.positionFilter,
              k == 'all'
                  ? isNull
                  : Position.values.firstWhere(
                      (p) => p.shortName.toLowerCase() == k,
                    ),
              reason: 'tap on $k reaches its target',
            );
          }
        });
      }
    }
  });

  group('market behavior', () {
    testWidgets('position filters both views; ALL keeps unrelated filters', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final session = _session()
        ..applyFilters(const Ux07aFilters(shortlistedOnly: false, ageMax: 30));
      await _pump(tester, session);
      final all = session.filteredPlayers.length;
      await _tapKey(tester, 'ux07a-position-c');
      expect(session.positionFilter, Position.c);
      expect(
        session.filteredPlayers.every((p) => p.position == Position.c),
        isTrue,
      );
      expect(session.filteredPlayers.length, lessThan(all));
      expect(
        find.text('${session.filteredPlayers.length} players'),
        findsOneWidget,
      );
      await _tapKey(tester, 'ux07a-view-list');
      expect(
        find.text('${session.filteredPlayers.length} players'),
        findsOneWidget,
      );
      await _tapKey(tester, 'ux07a-position-all');
      expect(session.positionFilter, isNull);
      expect(session.filters.ageMax, 30);
      expect(session.filteredPlayers.length, all);
    });

    testWidgets('search, clear, empty recovery and view switching', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final session = _session();
      await _pump(tester, session);
      await tester.enterText(find.byKey(const ValueKey('ux07a-search')), 'dev');
      await tester.pumpAndSettle();
      expect(session.query, 'dev');
      expect(find.byKey(const ValueKey('ux07a-search-clear')), findsOneWidget);
      await _tapKey(tester, 'ux07a-position-sg');
      expect(
        session.filteredPlayers.map((p) => p.name),
        everyElement(contains('Dev')),
      );
      await _tapKey(tester, 'ux07a-view-list');
      expect(session.view, Ux07aMarketView.list);
      expect(session.query, 'dev');
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('ux07a-search')))
            .controller!
            .text,
        'dev',
      );
      await tester.enterText(
        find.byKey(const ValueKey('ux07a-search')),
        'zzzz',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ux07a-empty-results')), findsOneWidget);
      await _tapKey(tester, 'ux07a-clear-filters');
      expect(session.query, isEmpty);
      expect(session.positionFilter, isNull);
      expect(find.byKey(const ValueKey('ux07a-empty-results')), findsNothing);
      await tester.enterText(find.byKey(const ValueKey('ux07a-search')), 'abc');
      await tester.pumpAndSettle();
      await _tapKey(tester, 'ux07a-search-clear');
      expect(session.query, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('advanced filters are provisional; apply, reset, badge', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final session = _session();
      await _pump(tester, session);
      await _tapKey(tester, 'ux07a-position-pf');
      expect(find.byKey(const ValueKey('ux07a-filters-badge')), findsNothing);

      // Cancel discards provisional changes.
      await _tapKey(tester, 'ux07a-filters');
      expect(find.byKey(const ValueKey('ux07a-filter-sheet')), findsOneWidget);
      await _tapKey(tester, 'ux07a-filter-shortlisted');
      await _tapKey(tester, 'ux07a-filters-close');
      expect(session.filters.activeCount, 0);
      expect(find.byKey(const ValueKey('ux07a-filter-sheet')), findsNothing);

      // Apply: affordable only, with the live count on the button.
      await _tapKey(tester, 'ux07a-filters');
      await _tapKey(tester, 'ux07a-filter-affordable');
      final expected = session.countFor(
        const Ux07aFilters(affordableOnly: true),
      );
      expect(find.text('APPLY FILTERS · $expected'), findsOneWidget);
      await _tapKey(tester, 'ux07a-filters-apply');
      expect(session.filters.affordableOnly, isTrue);
      expect(session.positionFilter, Position.pf, reason: 'position kept');
      expect(
        session.filteredPlayers.every(
          (p) => p.askingSalary <= session.capRoomAfterOffers,
        ),
        isTrue,
      );
      expect(
        tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(const ValueKey('ux07a-filters-badge')),
                matching: find.byType(Text),
              ),
            )
            .data,
        '1',
      );
      // Survives Card/List switching.
      await _tapKey(tester, 'ux07a-view-list');
      expect(session.filters.affordableOnly, isTrue);
      expect(find.byKey(const ValueKey('ux07a-filters-badge')), findsOneWidget);

      // Range controls count once per group; Reset restores defaults.
      await _tapKey(tester, 'ux07a-filters');
      final overall = tester.widget<RangeSlider>(
        find.byKey(const ValueKey('ux07a-filter-overall')),
      );
      overall.onChanged!(const RangeValues(70, 99));
      await tester.pumpAndSettle();
      await _tapKey(tester, 'ux07a-filters-apply');
      expect(session.filters.activeCount, 2);
      await _tapKey(tester, 'ux07a-filters');
      await _tapKey(tester, 'ux07a-filters-reset');
      await _tapKey(tester, 'ux07a-filters-apply');
      expect(session.filters.activeCount, 0);
      expect(find.byKey(const ValueKey('ux07a-filters-badge')), findsNothing);
      expect(session.positionFilter, Position.pf);
    });

    testWidgets('filter sheet scrolls and stays on screen at 320x640 @150%', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final session = _session();
      await _pump(tester, session, size: const Size(320, 640), scale: 150);
      await _tapKey(tester, 'ux07a-filters');
      final sheet = _rect(tester, 'ux07a-filter-sheet');
      expect(sheet.top, greaterThanOrEqualTo(0));
      expect(sheet.bottom, lessThanOrEqualTo(640.01));
      final apply = _rect(tester, 'ux07a-filters-apply');
      expect(apply.bottom, lessThanOrEqualTo(640.01));
      await tester.drag(
        find.byKey(const ValueKey('ux07a-filter-scroll')),
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('sorting menu changes order, direction and label', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final session = _session();
      await _pump(tester, session);
      expect(find.text('SORT: OVR'), findsOneWidget);
      await _tapKey(tester, 'ux07a-sort');
      expect(find.byKey(const ValueKey('ux07a-sort-sheet')), findsOneWidget);
      await _tapKey(tester, 'ux07a-sort-option-age');
      expect(session.sort, Ux07aSort.age);
      expect(session.sortAscending, isTrue);
      expect(find.text('SORT: AGE'), findsOneWidget);
      final first = session.filteredPlayers.first;
      final second = session.filteredPlayers[1];
      expect(
        tester.getRect(find.byKey(ValueKey('ux07a-player-${first.id}'))).top,
        lessThan(
          tester.getRect(find.byKey(ValueKey('ux07a-player-${second.id}'))).top,
        ),
      );
      await _tapKey(tester, 'ux07a-sort');
      await _tapKey(tester, 'ux07a-sort-descending');
      expect(session.sortAscending, isFalse);
      expect(
        session.filteredPlayers.first.age,
        greaterThanOrEqualTo(session.filteredPlayers.last.age),
      );
    });

    testWidgets('one market navigation; bottom holds only the action', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await _pump(tester, _session());
      expect(find.byType(BottomNavigationBar), findsNothing);
      expect(find.byType(NavigationBar), findsNothing);
      for (final page in ['market', 'shortlist', 'offers', 'results']) {
        expect(find.byKey(ValueKey('ux07a-top-tab-$page')), findsOneWidget);
      }
      expect(find.text('Market'), findsOneWidget);
      expect(find.text('Shortlist'), findsOneWidget);
      final bar = find.byKey(const ValueKey('ux07a-bottom-action'));
      expect(
        find.descendant(
          of: bar,
          matching: find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey &&
                '${(w.key as ValueKey).value}'.contains('tab'),
          ),
        ),
        findsNothing,
      );
      expect(find.text('RESOLVE ROUND 1'), findsOneWidget);
    });

    testWidgets('star toggles shortlist without opening; row opens profile', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final view in Ux07aMarketView.values) {
        final session = _session()..view = view;
        await _pump(tester, session);
        final first = session.filteredPlayers.first;
        await _tapKey(tester, 'ux07a-shortlist-${first.id}');
        expect(session.shortlist, contains(first.id));
        expect(find.byKey(const ValueKey('ux07a-page-market')), findsOneWidget);
        await _tapKey(tester, 'ux07a-open-${first.id}');
        expect(
          find.byKey(const ValueKey('ux07a-page-profile')),
          findsOneWidget,
        );
        expect(
          session.shortlist,
          contains(first.id),
          reason: 'row tap kept star',
        );
      }
    });

    testWidgets('last player is reachable and not covered by the action', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final size in const [Size(320, 640), Size(393, 852)]) {
        for (final view in Ux07aMarketView.values) {
          final session = _session()..view = view;
          await _pump(tester, session, size: size);
          await _scrollToEnd(tester);
          final last = session.filteredPlayers.last;
          final row = _rect(tester, 'ux07a-player-${last.id}');
          final bar = _rect(tester, 'ux07a-bottom-action');
          expect(row.bottom, lessThanOrEqualTo(bar.top), reason: '$size $view');
          final star = _rect(tester, 'ux07a-shortlist-${last.id}');
          expect(star.bottom, lessThanOrEqualTo(bar.top));
          await tester.tap(find.byKey(ValueKey('ux07a-shortlist-${last.id}')));
          await tester.pumpAndSettle();
          expect(session.shortlist, contains(last.id));
          await tester.tap(find.byKey(ValueKey('ux07a-open-${last.id}')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('ux07a-page-profile')),
            findsOneWidget,
          );
        }
      }
    });

    testWidgets('keyboard hides the bottom action and causes no overflow', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(tester.view.resetViewInsets);
      final session = _session();
      await _pump(tester, session, size: const Size(320, 640));
      await tester.tap(find.byKey(const ValueKey('ux07a-search')));
      tester.view.viewInsets = FakeViewPadding(
        bottom: 280 * tester.view.devicePixelRatio,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ux07a-bottom-action')), findsNothing);
      expect(find.byKey(const ValueKey('ux07a-position-c')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('visible-row density at supported phones', (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final metrics = <String, Object>{};
      for (final size in _viewports) {
        for (final view in Ux07aMarketView.values) {
          final session = _session()..view = view;
          await _pump(tester, session, size: size);
          final bar = _rect(tester, 'ux07a-bottom-action');
          final chrome = _rect(tester, 'ux07a-sort').bottom;
          metrics['${size.width.toInt()}x${size.height.toInt()} ${view.name}'] =
              {
                'fullyVisiblePlayers': _visiblePlayers(tester, session),
                'chromeHeightAboveList': chrome.round(),
                'bottomActionHeight': bar.height.round(),
              };
        }
      }
      await tester.runAsync(() async {
        await Directory(_outputPath).create(recursive: true);
        await File(
          '$_outputPath${Platform.pathSeparator}layout-metrics.json',
        ).writeAsString(const JsonEncoder.withIndent('  ').convert(metrics));
      });
      int visible(String k) =>
          (metrics[k]! as Map)['fullyVisiblePlayers'] as int;
      expect(visible('393x852 list'), greaterThanOrEqualTo(5));
      expect(visible('393x852 cards'), greaterThanOrEqualTo(3));
      expect(visible('360x800 list'), greaterThanOrEqualTo(5));
      expect(visible('360x800 cards'), greaterThanOrEqualTo(3));
      expect(visible('320x640 list'), greaterThanOrEqualTo(3));
      expect(visible('320x640 cards'), greaterThanOrEqualTo(2));
    });
  });

  group('negotiation, offers, results, completion', () {
    testWidgets('negotiation hierarchy, live totals and invalid state', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final session = _session()
        ..selectedPlayerId = 'ux07a-player-2'
        ..editingPlayerId = 'ux07a-player-2'
        ..salary = 5400
        ..years = 3;
      await _pump(tester, session, page: Ux07aPage.negotiation);
      expect(find.text('TOTAL 17,023 CU'), findsOneWidget);
      expect(find.text('CAP ROOM 5,900'), findsOneWidget);
      expect(
        _rect(tester, 'ux07a-send-offer').bottom,
        lessThanOrEqualTo(852),
        reason: 'primary action visible without scrolling',
      );
      final order = [
        find.text('PLAYER REQUEST'),
        find.text('YOUR OFFER'),
        find.text('FINANCIAL IMPACT'),
      ].map((f) => tester.getTopLeft(f).dy).toList();
      expect(order, [...order]..sort(), reason: 'request, offer, impact');
      await _tapKey(tester, 'ux07a-salary-increase');
      final next = FinancialRules.standardSchedule(
        5500,
        3,
      ).fold(0, (a, b) => a + b);
      expect(find.text('TOTAL ${formatMoneyAmount(next)} CU'), findsOneWidget);
      await _tapKey(tester, 'ux07a-years-increase');
      expect(session.years, 4);
      await tester.enterText(
        find.byKey(const ValueKey('ux07a-salary-input')),
        '9000',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ux07a-offer-error')), findsOneWidget);
      expect(
        tester
            .widget<HardwoodPrimaryCta>(
              find.byKey(const ValueKey('ux07a-send-offer')),
            )
            .onPressed,
        isNull,
      );
      await tester.enterText(
        find.byKey(const ValueKey('ux07a-salary-input')),
        '5400',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ux07a-offer-error')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('offers page: sums, edit, withdraw and finances agree', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final session = _session();
      await _pump(tester, session, page: Ux07aPage.offers);
      expect(find.text('12,600'), findsOneWidget);
      expect(find.text('5,900'), findsOneWidget);
      expect(find.text('22,500'), findsOneWidget);
      for (final offer in session.offers) {
        expect(
          find.byKey(ValueKey('ux07a-offer-${offer.playerId}')),
          findsOneWidget,
        );
      }
      await _tapKey(tester, 'ux07a-withdraw-ux07a-player-3');
      expect(
        find.byKey(const ValueKey('ux07a-withdraw-confirmation')),
        findsOneWidget,
      );
      await _tapKey(tester, 'ux07a-confirm-withdraw');
      expect(session.offers.length, 2);
      expect(find.text('8,400'), findsOneWidget);
      expect(find.text('10,100'), findsOneWidget);
      await _tapKey(tester, 'ux07a-edit-ux07a-player-2');
      expect(find.text('Edit Offer'), findsWidgets);
      expect(session.salary, 5400);
      expect(tester.takeException(), isNull);
    });

    testWidgets('advance sheet resolves; results and completion are explicit', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final session = _session();
      await _pump(tester, session);
      await _tapKey(tester, 'ux07a-advance');
      expect(find.byKey(const ValueKey('ux07a-advance-sheet')), findsOneWidget);
      expect(find.text('3 ready to resolve'), findsOneWidget);
      await _tapKey(tester, 'ux07a-review-offers');
      expect(session.round, 1);
      await _tapKey(tester, 'ux07a-advance');
      await _tapKey(tester, 'ux07a-confirm-advance');
      expect(find.byKey(const ValueKey('ux07a-page-results')), findsOneWidget);
      expect(find.text('Signed with your franchise'), findsOneWidget);
      expect(find.text('Declined your offer'), findsOneWidget);
      expect(find.text('Signed elsewhere'), findsOneWidget);
      expect(find.text('13,100'), findsOneWidget);
      expect(find.text('13/14'), findsOneWidget);
      expect(
        find.text('PENDING'),
        findsNothing,
        reason: 'engine resolves all at lock',
      );
      await _tapKey(tester, 'ux07a-results-filter-league');
      expect(
        find.byKey(const ValueKey('ux07a-result-ux07a-player-6')),
        findsOneWidget,
      );
      await _tapKey(tester, 'ux07a-view-round-2');
      expect(
        find.byKey(const ValueKey('ux07a-page-finalMarket')),
        findsOneWidget,
      );
      for (final p in session.filteredPlayers) {
        expect(session.unavailableRow(p), isNull);
      }
      expect(find.text('RESOLVE FINAL ROUND'), findsOneWidget);
      await _tapKey(tester, 'ux07a-advance');
      await _tapKey(tester, 'ux07a-confirm-advance');
      expect(
        find.byKey(const ValueKey('ux07a-page-completion')),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'You need 1 more standard player before starting the season.',
        ),
        findsOneWidget,
      );
      expect(find.text('REVIEW TEAM NEEDS'), findsOneWidget);
    });

    testWidgets('ready completion', (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final session = _session()..runToCompletion(ready: true);
      await _pump(tester, session, page: Ux07aPage.completion);
      expect(find.text('READY FOR THE SEASON'), findsOneWidget);
      expect(find.text('REVIEW SEASON READINESS'), findsOneWidget);
      expect(find.text('14/14'), findsOneWidget);
    });

    testWidgets('player identity is consistent across screens', (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final session = _session();
      final player = session.playerById('ux07a-player-2');
      Finder headshot() => find.byWidgetPredicate(
        (w) =>
            w is HardwoodPlayerHeadshot &&
            w.identity?.teamId == player.previousFranchise?.teamId,
      );
      session
        ..selectedPlayerId = player.id
        ..shortlist.add(player.id)
        ..salary = 5400
        ..years = 3;
      for (final page in [
        Ux07aPage.shortlist,
        Ux07aPage.profile,
        Ux07aPage.negotiation,
        Ux07aPage.offers,
      ]) {
        await _pump(tester, session, page: page);
        expect(find.text(player.name), findsWidgets, reason: '$page name');
        expect(headshot(), findsWidgets, reason: '$page headshot');
      }
      await _pump(tester, session..query = 'Devon');
      expect(find.text(player.name), findsOneWidget);
      expect(find.text('${player.overall}'), findsOneWidget);
      expect(
        find.textContaining('${player.position.shortName} ·'),
        findsWidgets,
      );
      session.advanceRound();
      await _pump(tester, session, page: Ux07aPage.results);
      expect(find.text(player.name), findsOneWidget);
      expect(find.text('${player.overall}'), findsOneWidget);
      expect(headshot(), findsWidgets);
    });
  });

  group('responsive page sweep', () {
    for (final (size, scale) in const [
      (Size(320, 640), 150),
      (Size(360, 800), 125),
      (Size(412, 915), 100),
      (Size(1280, 800), 100),
    ]) {
      testWidgets('${size.width.toInt()}x${size.height.toInt()} @ $scale%', (
        tester,
      ) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final session = _session()
          ..selectedPlayerId = 'ux07a-player-2'
          ..editingPlayerId = 'ux07a-player-2'
          ..salary = 5400
          ..years = 3
          ..shortlist.addAll(['ux07a-player-2', 'ux07a-player-13']);
        for (final page in [
          Ux07aPage.market,
          Ux07aPage.shortlist,
          Ux07aPage.profile,
          Ux07aPage.negotiation,
          Ux07aPage.offers,
          Ux07aPage.careerHome,
        ]) {
          await _pump(tester, session, size: size, scale: scale, page: page);
          expect(tester.takeException(), isNull, reason: '$page');
        }
        session.runToCompletion(ready: false);
        for (final page in [Ux07aPage.results, Ux07aPage.completion]) {
          await _pump(tester, session, size: size, scale: scale, page: page);
          expect(tester.takeException(), isNull, reason: '$page');
        }
        if (size.width >= 960) {
          await _pump(tester, _session(), size: size);
          expect(find.text('PLAYER PROFILE'), findsNothing);
          expect(
            find.byKey(const ValueKey('ux07a-position-selector')),
            findsOneWidget,
          );
        }
      });
    }
  });

  group('evidence', () {
    testWidgets('captures R2 screens, comparison and review sheets', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(tester.view.resetViewInsets);
      await tester.runAsync(
        () => Directory(_outputPath).create(recursive: true),
      );

      Future<void> shot(
        String name, {
        Size size = _marketSize,
        int scale = 100,
        Ux07aPage page = Ux07aPage.market,
        Ux07aMarketView view = Ux07aMarketView.list,
        void Function(Ux07aPrototypeSession s)? configure,
        Future<void> Function(WidgetTester t, Ux07aPrototypeSession s)? prepare,
      }) async {
        final session = _session()..view = view;
        configure?.call(session);
        await _pump(tester, session, size: size, scale: scale, page: page);
        await prepare?.call(tester, session);
        await _capture(tester, name);
      }

      await shot('01-market-list-393.png');
      await shot('02-market-card-393.png', view: Ux07aMarketView.cards);
      await shot('03-market-list-320.png', size: const Size(320, 640));
      await shot('04-market-list-360.png', size: const Size(360, 800));
      await shot('05-market-list-412.png', size: const Size(412, 915));
      await shot(
        '06-market-card-320.png',
        size: const Size(320, 640),
        view: Ux07aMarketView.cards,
      );
      await shot(
        '07-market-card-360.png',
        size: const Size(360, 800),
        view: Ux07aMarketView.cards,
      );
      await shot(
        '08-market-center-selected.png',
        configure: (s) => s.positionFilter = Position.c,
      );
      await shot(
        '09-market-search-active.png',
        prepare: (t, s) async {
          await t.enterText(find.byKey(const ValueKey('ux07a-search')), 'ja');
          await t.pumpAndSettle();
        },
      );
      await shot(
        '10-market-sort-menu.png',
        prepare: (t, s) => _tapKey(t, 'ux07a-sort'),
      );
      await shot(
        '11-advanced-filter-sheet.png',
        prepare: (t, s) async {
          await _tapKey(t, 'ux07a-filters');
          await _tapKey(t, 'ux07a-filter-affordable');
          t
              .widget<RangeSlider>(
                find.byKey(const ValueKey('ux07a-filter-overall')),
              )
              .onChanged!(const RangeValues(70, 99));
          await t.pumpAndSettle();
        },
      );
      await shot(
        '12-advanced-filter-applied.png',
        configure: (s) => s.positionFilter = Position.sg,
        prepare: (t, s) async {
          await _tapKey(t, 'ux07a-filters');
          await _tapKey(t, 'ux07a-filter-affordable');
          t
              .widget<RangeSlider>(
                find.byKey(const ValueKey('ux07a-filter-overall')),
              )
              .onChanged!(const RangeValues(70, 99));
          await t.pumpAndSettle();
          await _tapKey(t, 'ux07a-filters-apply');
        },
      );
      await shot(
        '13-empty-filter-results.png',
        configure: (s) {
          s.query = 'Theodore';
          s.positionFilter = Position.pg;
          s.filters = const Ux07aFilters(affordableOnly: true);
        },
      );
      await shot(
        '14-market-last-player-visible.png',
        prepare: (t, s) => _scrollToEnd(t),
      );
      await shot('15-market-large-text.png', scale: 150);
      await shot(
        '16-market-smallest-large-text.png',
        size: const Size(320, 640),
        scale: 150,
        view: Ux07aMarketView.cards,
      );
      await shot(
        '17-free-agent-profile.png',
        page: Ux07aPage.profile,
        configure: (s) => s.selectedPlayerId = 'ux07a-player-2',
      );
      void terms(Ux07aPrototypeSession s, int salary, int years) => s
        ..selectedPlayerId = 'ux07a-player-2'
        ..editingPlayerId = 'ux07a-player-2'
        ..salary = salary
        ..years = years;
      await shot(
        '18-negotiation-valid.png',
        page: Ux07aPage.negotiation,
        configure: (s) => terms(s, 5400, 3),
      );
      await shot(
        '19-negotiation-adjusted.png',
        page: Ux07aPage.negotiation,
        configure: (s) => terms(s, 6200, 4),
      );
      await shot(
        '20-negotiation-invalid.png',
        page: Ux07aPage.negotiation,
        configure: (s) => terms(s, 9000, 3),
      );
      await shot('21-my-offers.png', page: Ux07aPage.offers);
      await shot(
        '22-my-offers-finances.png',
        size: const Size(360, 800),
        page: Ux07aPage.offers,
        configure: (s) => s.withdraw(s.offers[1]),
      );
      await shot(
        '23-market-results.png',
        page: Ux07aPage.results,
        configure: (s) => s.advanceRound(),
      );
      await shot(
        '24-league-signings.png',
        page: Ux07aPage.results,
        configure: (s) {
          s.advanceRound();
          s.resultFilter = 'League Signings';
        },
      );
      await shot(
        '25-free-agency-complete.png',
        page: Ux07aPage.completion,
        configure: (s) => s.runToCompletion(ready: true),
      );
      await shot(
        '26-roster-recovery.png',
        page: Ux07aPage.completion,
        configure: (s) => s.runToCompletion(ready: false),
      );
      await shot('27-desktop-market.png', size: const Size(1280, 800));

      // 28 - headshot investigation (test-only board).
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.binding.setSurfaceSize(const Size(393, 1130));
      final boardSession = _session();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(franchise: boardSession.franchise),
          builder: (context, child) => RepaintBoundary(
            key: const ValueKey('ux07a-capture-root'),
            child: child ?? const SizedBox.shrink(),
          ),
          home: Ux07aHeadshotBoard(session: boardSession),
        ),
      );
      await tester.pumpAndSettle();
      await _capture(tester, '28-headshot-investigation.png');

      // 29-32 - current production routes (unchanged production code).
      final controller = await _controller();
      addTearDown(controller.dispose);
      await tester.binding.setSurfaceSize(_marketSize);
      await controller.startFreeAgencyRound();
      final entry = controller.career!.freeAgentPool.entries.firstWhere(
        (candidate) => candidate.player.attributes.overallRating >= 60,
      );
      await _pumpProduction(
        tester,
        controller,
        Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                key: const ValueKey('ux07a-open-production-offer'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => GmFreeAgentOfferScreen(
                      controller: controller,
                      freeAgentId: entry.id,
                    ),
                  ),
                ),
                child: const Text('Open Production Offer'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(
        find.byKey(const ValueKey('ux07a-open-production-offer')),
      );
      await tester.pumpAndSettle();
      await _capture(tester, '30-current-engine-negotiation.png');
      await tester.pageBack();
      await tester.pumpAndSettle();
      final valuation = const FreeAgentMarketValueService().estimate(
        entry.toPublicView(),
      );
      await _pumpProduction(
        tester,
        controller,
        GmFreeAgentsScreen(controller: controller),
      );
      await _capture(tester, '29-current-engine-market.png');
      await controller.stageFreeAgentOffer(
        freeAgentId: entry.id,
        category: RosterCategory.standard,
        durationYears: valuation.preferredDurationYears,
        firstYearSalary: valuation.acceptableMaximum,
      );
      await _pumpProduction(
        tester,
        controller,
        GmFreeAgentsScreen(controller: controller),
      );
      await _capture(tester, '31-current-engine-offers.png');
      await controller.prepareFreeAgencyResolution();
      await controller.resolveFreeAgencyRound();
      await _pumpProduction(
        tester,
        controller,
        GmLeagueMarketSummaryScreen(controller: controller),
      );
      await _capture(tester, '32-current-engine-results.png');

      // Comparison and review sheets (native aspect ratios preserved).
      String r2(String n) => '$_outputPath\\$n';
      String r1(String n) => '$_r1Path\\$n';
      String ref(String n) => '$_referencePath\\$n';
      await _writeComparison(tester, 'R1-vs-R2-market-list.png', [
        ('R1', r1('04-target-market-list-view.png')),
        ('R2', r2('01-market-list-393.png')),
      ]);
      await _writeComparison(tester, 'R1-vs-R2-market-card.png', [
        ('R1', r1('03-target-market-card-view.png')),
        ('R2', r2('02-market-card-393.png')),
      ]);
      await _writeComparison(tester, 'R1-vs-R2-negotiation.png', [
        ('R1', r1('09-contract-negotiation-valid.png')),
        ('R2', r2('18-negotiation-valid.png')),
      ]);
      await _writeComparison(tester, 'R1-vs-R2-offers.png', [
        ('R1', r1('13-my-offers-pending.png')),
        ('R2', r2('21-my-offers.png')),
      ]);
      await _writeComparison(tester, 'R1-vs-R2-results.png', [
        ('R1', r1('19-round-results-your-team.png')),
        ('R2', r2('23-market-results.png')),
      ]);
      await _writeComparison(tester, 'owner-reference-vs-R2-market.png', [
        ('OWNER REFERENCE A (CARD)', ref('A-Card.webp')),
        ('R2 CARD VIEW', r2('02-market-card-393.png')),
        ('OWNER REFERENCE B (LIST)', ref('B-List.webp')),
        ('R2 LIST VIEW', r2('01-market-list-393.png')),
      ]);
      await _writeReviewSheet(tester, 'position-filter-responsive-review.png', [
        '03-market-list-320.png',
        '04-market-list-360.png',
        '01-market-list-393.png',
        '05-market-list-412.png',
        '06-market-card-320.png',
        '16-market-smallest-large-text.png',
      ], columns: 3);
      await _writeReviewSheet(
        tester,
        'advanced-filter-interaction-review.png',
        [
          '09-market-search-active.png',
          '10-market-sort-menu.png',
          '11-advanced-filter-sheet.png',
          '12-advanced-filter-applied.png',
          '13-empty-filter-results.png',
          '14-market-last-player-visible.png',
        ],
        columns: 3,
      );
      await _writeReviewSheet(tester, 'financial-consistency-review.png', [
        '21-my-offers.png',
        '22-my-offers-finances.png',
        '18-negotiation-valid.png',
        '23-market-results.png',
        '25-free-agency-complete.png',
        '26-roster-recovery.png',
      ], columns: 3);
      await _writeReviewSheet(tester, 'owner-review.png', [
        '01-market-list-393.png',
        '02-market-card-393.png',
        '11-advanced-filter-sheet.png',
        '18-negotiation-valid.png',
        '21-my-offers.png',
        '23-market-results.png',
        '25-free-agency-complete.png',
        '28-headshot-investigation.png',
      ], columns: 4);

      final files = await tester.runAsync(
        () async => [
          for (final f in await Directory(_outputPath).list().toList())
            if (f is File && f.path.endsWith('.png')) f.path.split('\\').last,
        ],
      );
      expect(files!.length, greaterThanOrEqualTo(42));
    });
  });
}
