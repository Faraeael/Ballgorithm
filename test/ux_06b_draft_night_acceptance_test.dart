import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/draft_board_screen.dart';
import 'package:basketball_manager/features/career/draft_clock_controller.dart';
import 'package:basketball_manager/features/career/rookie_signing_screen.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

const String _outDir = r'E:\ballgorithm-releases\UX-06B';

class _FakePeriodicTimer implements Timer {
  _FakePeriodicTimer(this.callback);
  final void Function(Timer) callback;
  bool _active = true;
  int _ticks = 0;

  @override
  bool get isActive => _active;

  @override
  int get tick => _ticks;

  void fire() {
    if (!_active) return;
    _ticks++;
    callback(this);
  }

  @override
  void cancel() {
    _active = false;
  }
}

class _FailingWriteStorage extends InMemoryGmCareerStorage {
  _FailingWriteStorage(super.initialSlots);
  bool failWrites = false;

  @override
  Future<void> write(String data, {String slot = 'default'}) async {
    if (failWrites) {
      throw const FileSystemException('Simulated disk write failure');
    }
    await super.write(data, slot: slot);
  }
}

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

GmCareer _newDraftCareer({
  FranchiseSituation situation = FranchiseSituation.contender,
  String id = 'ux06b-career',
}) {
  final setup = const CareerSetupService().generate(
    CareerSetupRequest(
      selectedTeamId: const TeamId('team-1'),
      selectedSituation: situation,
      seed: 20261028,
    ),
  );
  return GmCareer.fromSetupResult(setup, id: id);
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadProductionFonts();
  });

  group('T06: DraftClockController (fake time & lifecycle safeguards)', () {
    test(
      'defaults disabled, enforces 120s R1 / 60s R2, pauses on timeout without drafting, handles interruption and stale callbacks',
      () {
        final createdTimers = <_FakePeriodicTimer>[];
        final clock = DraftClockController(
          timerFactory: (_, cb) {
            final t = _FakePeriodicTimer(cb);
            createdTimers.add(t);
            return t;
          },
        );
        expect(clock.enabled, isFalse);
        expect(clock.status, DraftClockStatus.disabled);

        // Sync Round 1 Pick #1 while disabled
        clock.syncActivePick(
          careerId: 'c1',
          draftYear: 1,
          overallPick: 1,
          round: 1,
          ownerTeamId: 'team-1',
          draftCompleted: false,
        );
        expect(createdTimers, isEmpty);
        expect(clock.remainingSeconds, 120);

        // Enable -> starts 120s countdown
        clock.setEnabled(true);
        expect(clock.status, DraftClockStatus.running);
        expect(clock.formattedRemaining, '02:00');
        final r1Timer = createdTimers.last;

        r1Timer.fire();
        expect(clock.remainingSeconds, 119);

        // Manual pause & resume
        clock.pause(reason: 'Manual pause');
        expect(clock.isPaused, isTrue);
        expect(r1Timer.isActive, isFalse);
        clock.resume();
        expect(clock.isRunning, isTrue);

        // Lifecycle interruption pauses without silent resume
        clock.pauseForInterruption('App paused');
        expect(clock.isPaused, isTrue);
        expect(clock.pauseReason, 'App paused');
        clock.resume();
        expect(clock.isRunning, isTrue);

        // Expire to 00:00 -> expired (no auto-draft)
        final expTimer = createdTimers.last;
        for (var i = 0; i < 125; i++) {
          expTimer.fire();
        }
        expect(clock.isExpired, isTrue);
        expect(clock.remainingSeconds, 0);
        expect(clock.formattedRemaining, '00:00');

        // Explicit replenish & resume
        clock.replenishAndResume();
        expect(clock.isRunning, isTrue);
        expect(clock.remainingSeconds, 120);

        // Round 2 pick resets to 60s; stale callback from R1 timer ignored
        final staleTimer = createdTimers.last;
        clock.syncActivePick(
          careerId: 'c1',
          draftYear: 1,
          overallPick: 31,
          round: 2,
          ownerTeamId: 'team-2',
          draftCompleted: false,
        );
        expect(clock.remainingSeconds, 60);
        expect(clock.formattedRemaining, '01:00');
        staleTimer.fire();
        expect(clock.remainingSeconds, 60);

        // Ownership change on same pick resets clock
        createdTimers.last.fire();
        expect(clock.remainingSeconds, 59);
        clock.syncActivePick(
          careerId: 'c1',
          draftYear: 1,
          overallPick: 31,
          round: 2,
          ownerTeamId: 'team-1',
          draftCompleted: false,
        );
        expect(clock.remainingSeconds, 60);

        // Continue untimed disables clock
        clock.continueWithoutClock();
        expect(clock.enabled, isFalse);
        expect(clock.status, DraftClockStatus.disabled);

        clock.dispose();
        for (final t in createdTimers) {
          expect(t.isActive, isFalse);
        }
      },
    );
  });

  group('T06: Complete 60-pick draft execution & save/reload continuity', () {
    test(
      'executes full 60-pick draft via controller, stops at human picks, verifies rights and reload',
      () async {
        final initial = _newDraftCareer(
          situation: FranchiseSituation.contender,
          id: 'ux06b-full-draft',
        );
        final storage = InMemoryGmCareerStorage({
          'default': GmCareerCodec.encode(initial),
        });
        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();

        // Begin draft night at Pick #1 (AI-owned for contender, human owns #30 & #60)
        await controller.beginDraftNight();
        expect(controller.career!.draftExecutionState.selections, isEmpty);

        // Simulate exactly 1 AI pick
        await controller.simulateNextAiDraftPick();
        expect(controller.career!.draftExecutionState.selections.length, 1);

        // Sim to My Pick -> stops cleanly at Pick #30 (human)
        await controller.advanceDraft();
        final atFirstHuman = controller.career!;
        expect(atFirstHuman.draftExecutionState.selections.length, 29);
        expect(
          atFirstHuman.draftExecutionState
              .currentPick(atFirstHuman.draftOrder)!
              .overallPick,
          30,
        );
        expect(
          atFirstHuman.draftExecutionState
              .currentPick(atFirstHuman.draftOrder)!
              .currentOwnerTeamId,
          atFirstHuman.userFranchiseId,
        );

        // Human selects Pick #30 without auto-advancing Round 2
        final pick30Prospect = atFirstHuman.draftExecutionState
            .availableProspects(atFirstHuman.draftClass)
            .first;
        await controller.selectDraftProspect(prospectId: pick30Prospect.id);
        expect(controller.career!.draftExecutionState.selections.length, 30);

        // Duplicate selection rejected
        await expectLater(
          controller.selectDraftProspect(prospectId: pick30Prospect.id),
          throwsA(isA<StateError>()),
        );

        // Advance Round 2 AI picks -> stops at Pick #60 (human)
        await controller.advanceDraft();
        expect(controller.career!.draftExecutionState.selections.length, 59);
        final pick60Prospect = controller.career!.draftExecutionState
            .availableProspects(controller.career!.draftClass)
            .first;
        await controller.selectDraftProspect(prospectId: pick60Prospect.id);

        final completed = controller.career!;
        expect(completed.draftExecutionState.isCompleted, isTrue);
        expect(completed.draftExecutionState.selections.length, 60);
        final selections = completed.draftExecutionState.selections;
        expect(
          selections.map((selection) => selection.overallPick),
          List<int>.generate(60, (index) => index + 1),
        );
        expect(
          selections.map((selection) => selection.prospectId.value).toSet(),
          hasLength(60),
        );
        for (final selection in selections) {
          final pick = completed.draftOrder.pickAt(selection.overallPick);
          final rights = completed
              .draftExecutionState
              .draftRights[selection.prospectId.value]!;
          expect(selection.selectingTeamId, pick.currentOwnerTeamId);
          expect(rights.owningTeamId, selection.selectingTeamId);
          expect(rights.overallPick, selection.overallPick);
          expect(rights.seasonYear, completed.currentYear);
        }

        // Save/reload consistency
        final reloadedController = GmCareerController(storage: storage);
        await reloadedController.loadCareer();
        final reloaded = reloadedController.career!;
        expect(reloaded.draftExecutionState.isCompleted, isTrue);
        expect(reloaded.draftExecutionState.selections.length, 60);
        expect(GmCareerCodec.encode(reloaded), GmCareerCodec.encode(completed));
      },
    );

    test(
      'persistence failure during human selection does not falsely complete pick',
      () async {
        final initial = _newDraftCareer(
          situation: FranchiseSituation.tanking,
          id: 'ux06b-persist-fail',
        );
        final storage = _FailingWriteStorage({
          'default': GmCareerCodec.encode(initial),
        });
        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();
        await controller.beginDraftNight();
        // Tanking owns Pick #1
        expect(
          controller.career!.draftExecutionState.isHumanTurn(
            order: controller.career!.draftOrder,
            userTeamId: controller.career!.userFranchiseId,
          ),
          isTrue,
        );

        final prospect = controller.career!.draftExecutionState
            .availableProspects(controller.career!.draftClass)
            .first;
        storage.failWrites = true;
        await expectLater(
          controller.selectDraftProspect(prospectId: prospect.id),
          throwsA(isA<FileSystemException>()),
        );
        expect(controller.draftRecoveryRequired, isTrue);
        expect(controller.career!.draftExecutionState.selections, isEmpty);
      },
    );
  });

  group(
    'T06 & T07: Production Draft Night UI, Scouting Compatibility & 12 Captures',
    () {
      testWidgets(
        'captures all 12 production screenshots, verifies filters/confirm/no-self-trade/responsive sweep',
        (tester) async {
          final key = GlobalKey();

          // 01: Draft before first selection (contender: AI picks #1..#29, human #30 & #60)
          final contenderCareer = _newDraftCareer(
            situation: FranchiseSituation.contender,
            id: 'ux06b-ui-contender',
          );
          final contenderStorage = InMemoryGmCareerStorage({
            'default': GmCareerCodec.encode(contenderCareer),
          });
          final contenderController = GmCareerController(
            storage: contenderStorage,
          );
          await contenderController.loadCareer();
          await contenderController.beginDraftNight();

          final clock = DraftClockController(
            initiallyEnabled: false,
            timerFactory: (_, cb) => _FakePeriodicTimer(cb),
          );

          await tester.pumpWidget(
            RepaintBoundary(
              key: key,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: buildHardwoodCommandTheme(),
                home: GmDraftBoardScreen(
                  controller: contenderController,
                  clockController: clock,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('draft-round-separator-1')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('draft-trade-disabled-1')),
            findsOneWidget,
          );
          await _snap(tester, key, '01-draft-before-first-selection.png');

          // 04: AI on the clock + 02: Completed selections (simulate 3 AI picks)
          await contenderController.simulateNextAiDraftPick();
          await contenderController.simulateNextAiDraftPick();
          await contenderController.simulateNextAiDraftPick();
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('draft-sim-next-btn')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('draft-sim-to-my-pick-btn')),
            findsOneWidget,
          );
          await _snap(tester, key, '02-draft-completed-selections.png');
          await _snap(tester, key, '04-draft-ai-on-clock.png');

          // 12: Desktop adaptation (1280x800)
          await _snap(
            tester,
            key,
            '12-draft-desktop-adaptation.png',
            size: const Size(1280, 800),
          );

          // Responsive sweep at 320x640, 360x800, 393x852, 412x915, 1280x800 + 1.25x & 1.5x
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
                  home: GmDraftBoardScreen(
                    controller: contenderController,
                    clockController: clock,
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
          }

          // 03: Human on the clock (tanking owns Pick #1 -> NO self-trade button on #1!)
          final tankCareer = _newDraftCareer(
            situation: FranchiseSituation.tanking,
            id: 'ux06b-ui-tanking',
          );
          final tankStorage = InMemoryGmCareerStorage({
            'default': GmCareerCodec.encode(tankCareer),
          });
          final tankController = GmCareerController(storage: tankStorage);
          await tankController.loadCareer();
          await tankController.beginDraftNight();

          final timers = <_FakePeriodicTimer>[];
          final activeClock = DraftClockController(
            initiallyEnabled: true,
            timerFactory: (_, cb) {
              final t = _FakePeriodicTimer(cb);
              timers.add(t);
              return t;
            },
          );

          await tester.pumpWidget(
            RepaintBoundary(
              key: key,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: buildHardwoodCommandTheme(),
                home: GmDraftBoardScreen(
                  controller: tankController,
                  clockController: activeClock,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('draft-select-player-cta')),
            findsOneWidget,
          );
          // No self-trade action on human-owned Pick #1
          expect(
            find.byKey(const ValueKey('draft-trade-disabled-1')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('draft-trade-disabled-2')),
            findsOneWidget,
          );
          await _snap(tester, key, '03-draft-human-on-clock.png');

          // 08: Paused clock
          activeClock.pause(reason: 'Clock paused by GM');
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('draft-clock-pause-reason')),
            findsOneWidget,
          );
          await _snap(tester, key, '08-draft-clock-paused.png');

          // 09: Expired clock (resume & expire via fake timer — no auto-draft)
          activeClock.resume();
          final expTimer = timers.last;
          for (var i = 0; i < 125; i++) {
            expTimer.fire();
          }
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('draft-clock-expired-banner')),
            findsOneWidget,
          );
          expect(
            tankController.career!.draftExecutionState.selections,
            isEmpty,
          );
          await _snap(tester, key, '09-draft-clock-expired.png');

          // Continue untimed -> open Select Player (05)
          await tester.tap(
            find.byKey(const ValueKey('draft-clock-continue-off-btn')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('draft-select-player-cta')),
          );
          await tester.pumpAndSettle();

          // Filter PG -> verify filter & no numeric potential ranges
          expect(find.textContaining('('), findsNothing);
          await _snap(tester, key, '05-select-player-list.png');

          await tester.tap(find.byKey(const ValueKey('prospect-filter-PG')));
          await tester.pumpAndSettle();
          final pgProspect = tankController.career!.draftExecutionState
              .availableProspects(tankController.career!.draftClass)
              .firstWhere((p) => p.position == Position.pg);

          // Tap prospect -> opens Prospect Profile (does NOT draft immediately!)
          await tester.tap(
            find.byKey(ValueKey('select-prospect-row-${pgProspect.id.value}')),
          );
          await tester.pumpAndSettle();
          expect(
            tankController.career!.draftExecutionState.selections,
            isEmpty,
          );
          expect(find.text('Prospect Profile'), findsOneWidget);
          expect(find.text(pgProspect.fullName), findsOneWidget);
          expect(find.textContaining('('), findsNothing);
          await _snap(tester, key, '06-production-prospect-profile.png');

          // Return to Select Player -> verify PG filter is preserved
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(
            find.byKey(ValueKey('select-prospect-row-${pgProspect.id.value}')),
            findsOneWidget,
          );

          // Re-open prospect profile -> tap Draft Player -> Confirmation Dialog (07)
          await tester.tap(
            find.byKey(ValueKey('select-prospect-row-${pgProspect.id.value}')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('draft-player-cta')));
          await tester.pumpAndSettle();
          expect(find.text('Confirm Draft Selection'), findsOneWidget);
          await _snap(tester, key, '07-draft-confirmation-dialog.png');

          // Confirm pick -> commits durably and returns to Main Draft Screen
          await tester.tap(
            find.byKey(const ValueKey('draft-confirm-accept-btn')),
          );
          await tester.pumpAndSettle();
          expect(
            tankController.career!.draftExecutionState.selections.length,
            1,
          );
          expect(
            find.byKey(const ValueKey('draft-order-list')),
            findsOneWidget,
          );

          // 10: Round 2 transition (advance to Pick #31 — human owns #31 for tanking)
          await tankController.advanceDraft();
          await tester.pumpAndSettle();
          expect(
            tankController.career!.draftExecutionState
                .currentPick(tankController.career!.draftOrder)!
                .round,
            2,
          );
          await _snap(tester, key, '10-draft-round-2-transition.png');

          // Complete Pick #31 + Sim Remaining Draft -> 11: Draft Completion
          final r2Prospect = tankController.career!.draftExecutionState
              .availableProspects(tankController.career!.draftClass)
              .first;
          await tankController.selectDraftProspect(prospectId: r2Prospect.id);
          await tankController.advanceDraft();
          await tester.pumpAndSettle();
          expect(
            tankController.career!.draftExecutionState.isCompleted,
            isTrue,
          );
          expect(
            find.byKey(const ValueKey('draft-continue-rookie-signings-cta')),
            findsOneWidget,
          );
          await _snap(tester, key, '11-draft-completion.png');

          // Tap Continue to Rookie Signings -> opens GmRookieSigningScreen
          await tester.tap(
            find.byKey(const ValueKey('draft-continue-rookie-signings-cta')),
          );
          await tester.pumpAndSettle();
          expect(find.byType(GmRookieSigningScreen), findsOneWidget);

          clock.dispose();
          activeClock.dispose();
        },
      );

      testWidgets(
        'T03 scouting compatibility: nullable attributes render ? with empty bar',
        (tester) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: buildHardwoodCommandTheme(),
              home: const Scaffold(
                body: DraftProspectAttributesList(
                  attributes: [
                    ('Inside Scoring', 78),
                    ('Three-Point', null),
                    ('Basketball IQ', null),
                  ],
                ),
              ),
            ),
          );
          expect(find.text('78'), findsOneWidget);
          expect(find.text('?'), findsNWidgets(2));
        },
      );
    },
  );
}
