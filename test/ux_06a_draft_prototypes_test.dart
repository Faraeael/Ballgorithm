import 'dart:io';
import 'dart:ui' as ui;

import 'package:basketball_manager/features/career/widgets/hardwood_artwork.dart';
import 'package:basketball_manager/features/career/widgets/hardwood_components.dart';
import 'package:basketball_manager/features/career/widgets/hardwood_editorial_components.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

const String _outDir = r'E:\ballgorithm-releases\UX-06A-Revised';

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

// ============================================================================
// Prototype-Only Scouting Fixture Projection (T04 — Never Exposes Hidden Data)
// ============================================================================

enum _PrototypeScoutingState { unscouted, partiallyScouted, fullyScouted }

class _PrototypeScoutingProjection {
  const _PrototypeScoutingProjection({
    required this.state,
    required this.prospect,
  });

  final _PrototypeScoutingState state;
  final PublicProspectScoutingView prospect;

  int? get visibleOverall => state == _PrototypeScoutingState.unscouted
      ? null
      : prospect.overallRating;

  String? get visiblePotentialGrade =>
      state == _PrototypeScoutingState.unscouted
      ? null
      : prospect.estimatedPotentialGrade;

  List<(String, int?)> get visibleAttributes {
    final a = prospect.attributes;
    final all = <(String, int)>[
      ('Inside Scoring', a.insideScoring),
      ('Mid-Range', a.midrange),
      ('Three-Point', a.threePoint),
      ('Free Throw', a.freeThrow),
      ('Ball Handling', a.ballHandling),
      ('Passing', a.passing),
      ('Perimeter Defense', a.perimeterDefense),
      ('Interior Defense', a.interiorDefense),
      ('Rebounding', a.rebounding),
      ('Athleticism', a.athleticism),
      ('Stamina', a.stamina),
      ('Basketball IQ', a.basketballIQ),
    ];
    return switch (state) {
      _PrototypeScoutingState.unscouted => [
        for (final (label, _) in all) (label, null),
      ],
      _PrototypeScoutingState.partiallyScouted => [
        for (var i = 0; i < all.length; i++)
          (all[i].$1, i.isEven ? all[i].$2 : null),
      ],
      _PrototypeScoutingState.fullyScouted => [
        for (final (label, val) in all) (label, val),
      ],
    };
  }
}

// ============================================================================
// Screen 1: Simplified Main Draft Night Prototype (T01, T05, T06)
// ============================================================================

class _PrototypeMainDraftScreen extends StatelessWidget {
  const _PrototypeMainDraftScreen({
    required this.career,
    this.timerSeconds = 120,
    this.timerPaused = false,
    this.showTradeSheetForPick,
  });

  final GmCareer career;
  final int? timerSeconds;
  final bool timerPaused;
  final int? showTradeSheetForPick;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final state = career.draftExecutionState;
    final order = career.draftOrder;
    final currentPick = state.currentPick(order);
    final isHumanTurn =
        currentPick != null &&
        currentPick.currentOwnerTeamId == career.userFranchiseId;
    final teamsById = {for (final tm in career.league.teams) tm.id: tm};
    final selectionsByPick = {
      for (final sel in state.selections) sel.overallPick: sel,
    };

    final activeTeam = currentPick == null
        ? null
        : teamsById[currentPick.currentOwnerTeamId];
    final activeIdentity = activeTeam == null
        ? null
        : HardwoodFranchiseCatalog.forTeamId(
            activeTeam.id.value,
            fallbackName: activeTeam.name,
            fallbackAbbreviation: activeTeam.abbreviation,
          );

    String formatClock(int sec) {
      final m = (sec ~/ 60).toString().padLeft(2, '0');
      final s = (sec % 60).toString().padLeft(2, '0');
      return '$m:$s';
    }

    Widget headerCard() => Container(
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border(
          bottom: BorderSide(
            color: isHumanTurn ? t.borderActive : t.borderSubtle,
            width: isHumanTurn ? 2 : 1,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  currentPick == null
                      ? 'DRAFT NIGHT • COMPLETE'
                      : 'DRAFT NIGHT • ROUND ${currentPick.round} • PICK #${currentPick.overallPick}',
                  maxLines: 2,
                  softWrap: true,
                  style: type.secondaryLabel.copyWith(
                    color: isHumanTurn ? t.accentPrimary : t.accentSecondary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              if (timerSeconds != null && currentPick != null) ...[
                SizedBox(width: t.space200),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: timerPaused ? t.bgElevated : t.accentPrimaryTint,
                    borderRadius: BorderRadius.circular(t.radiusSm),
                    border: Border.all(
                      color: timerPaused ? t.borderSubtle : t.borderActive,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        timerPaused ? Icons.pause : Icons.timer_outlined,
                        size: 14,
                        color: timerPaused ? t.textSecondary : t.accentPrimary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        formatClock(timerSeconds!),
                        style: type.tableData.copyWith(
                          color: timerPaused
                              ? t.textSecondary
                              : t.accentPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          if (activeTeam != null && activeIdentity != null) ...[
            SizedBox(height: t.space200),
            Row(
              children: [
                HardwoodFranchiseLogo(identity: activeIdentity, size: 36),
                SizedBox(width: t.space200),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activeTeam.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.bodyText.copyWith(
                          color: t.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        isHumanTurn
                            ? 'Your franchise is on the clock'
                            : 'AI franchise on the clock',
                        style: type.secondaryLabel.copyWith(
                          color: isHumanTurn
                              ? t.accentPrimary
                              : t.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );

    Widget pickRow(DraftPick pick) {
      final sel = selectionsByPick[pick.overallPick];
      final owner = teamsById[pick.currentOwnerTeamId];
      final ownerIdentity = owner == null
          ? null
          : HardwoodFranchiseCatalog.forTeamId(
              owner.id.value,
              fallbackName: owner.name,
              fallbackAbbreviation: owner.abbreviation,
            );
      final isActive = currentPick?.overallPick == pick.overallPick;
      final isCompleted = sel != null;
      final selectedProspect = isCompleted
          ? career.draftClass.byId(sel.prospectId)
          : null;
      final tradeLabel = isCompleted ? 'Trade' : 'Trade';
      final tradeSemantics = isCompleted
          ? 'Trade draft rights for ${selectedProspect?.fullName ?? "player"}'
          : 'Trade for Pick #${pick.overallPick}';

      return Container(
        key: ValueKey('draft-pick-row-${pick.overallPick}'),
        constraints: const BoxConstraints(minHeight: 56),
        padding: EdgeInsets.symmetric(
          horizontal: t.space300,
          vertical: t.space200,
        ),
        decoration: BoxDecoration(
          color: isActive ? t.accentPrimaryTint : t.bgCanvas,
          border: Border(
            left: BorderSide(
              color: isActive ? t.accentPrimary : Colors.transparent,
              width: 3,
            ),
            bottom: BorderSide(
              color: isActive ? t.borderActive : t.hairlineDivider,
              width: t.borderHairline,
            ),
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 30,
              child: Text(
                '#${pick.overallPick}',
                style: type.tableData.copyWith(
                  color: isActive
                      ? t.accentPrimary
                      : isCompleted
                      ? t.textSecondary
                      : t.textMuted,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (ownerIdentity != null)
              HardwoodFranchiseLogo(identity: ownerIdentity, size: 28),
            SizedBox(width: t.space200),
            if (isCompleted && selectedProspect != null) ...[
              HardwoodPlayerHeadshot(identity: ownerIdentity, size: 32),
              SizedBox(width: t.space200),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      selectedProspect.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.bodyText.copyWith(
                        color: t.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${owner?.name ?? ""} • ${selectedProspect.position.shortName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.secondaryLabel.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      owner?.name ?? pick.currentOwnerTeamId.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.bodyText.copyWith(
                        color: isActive ? t.textPrimary : t.textPrimary,
                        fontWeight: isActive
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                    ),
                    Text(
                      isActive
                          ? 'On the clock • Round ${pick.round}'
                          : 'Round ${pick.round} • Unexercised pick',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.secondaryLabel.copyWith(
                        color: isActive ? t.accentPrimary : t.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            SizedBox(width: t.space100),
            AppPressable(
              key: ValueKey('draft-trade-btn-${pick.overallPick}'),
              onPressed: () {},
              semanticLabel: tradeSemantics,
              minWidth: 48,
              minHeight: 40,
              borderRadius: BorderRadius.circular(t.radiusControl),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: t.bgElevated,
                  borderRadius: BorderRadius.circular(t.radiusControl),
                  border: Border.all(color: t.borderSubtle),
                ),
                child: Text(
                  tradeLabel,
                  style: type.secondaryLabel.copyWith(
                    color: t.accentSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    Widget controlsBar() => Container(
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border(
          top: BorderSide(color: t.borderSubtle, width: t.borderHairline),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isHumanTurn)
            HardwoodPrimaryCta(
              key: const ValueKey('draft-select-player-cta'),
              label: 'Select Player',
              onPressed: () {},
            )
          else
            Row(
              children: [
                Expanded(
                  child: AppPressable(
                    key: const ValueKey('draft-sim-next-btn'),
                    onPressed: () {},
                    semanticLabel: 'Simulate Next Pick',
                    minHeight: 48,
                    borderRadius: BorderRadius.circular(t.radiusControl),
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: t.bgElevated,
                        borderRadius: BorderRadius.circular(t.radiusControl),
                        border: Border.all(color: t.borderSubtle),
                      ),
                      child: Text(
                        'Sim Next Pick',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.bodyText.copyWith(
                          color: t.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: t.space200),
                Expanded(
                  child: AppPressable(
                    key: const ValueKey('draft-sim-to-my-pick-btn'),
                    onPressed: () {},
                    semanticLabel: 'Simulate to My Pick',
                    minHeight: 48,
                    borderRadius: BorderRadius.circular(t.radiusControl),
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: t.accentPrimary,
                        borderRadius: BorderRadius.circular(t.radiusControl),
                      ),
                      child: Text(
                        'Sim to My Pick',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.bodyText.copyWith(
                          color: t.bgCanvas,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          if (timerSeconds != null) ...[
            SizedBox(height: t.space200),
            AppPressable(
              key: const ValueKey('draft-clock-toggle-btn'),
              onPressed: () {},
              semanticLabel: timerPaused ? 'Resume Clock' : 'Pause Clock',
              minHeight: 40,
              borderRadius: BorderRadius.circular(t.radiusControl),
              child: Container(
                width: double.infinity,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: t.bgElevated,
                  borderRadius: BorderRadius.circular(t.radiusControl),
                  border: Border.all(color: t.borderSubtle),
                ),
                child: Text(
                  timerPaused ? 'Resume Clock' : 'Pause Clock',
                  style: type.secondaryLabel.copyWith(
                    color: t.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );

    Widget tradeEntrySheet(int pickNumber) {
      final pick = order.picks.firstWhere((p) => p.overallPick == pickNumber);
      final sel = selectionsByPick[pickNumber];
      final owner = teamsById[pick.currentOwnerTeamId]!;
      final ownerIdentity = HardwoodFranchiseCatalog.forTeamId(
        owner.id.value,
        fallbackName: owner.name,
        fallbackAbbreviation: owner.abbreviation,
      );
      final isExercised = sel != null;
      final draftedPlayer = isExercised
          ? career.draftClass.byId(sel.prospectId)
          : null;

      return Container(
        padding: EdgeInsets.all(t.space400),
        decoration: BoxDecoration(
          color: t.bgSurface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(t.radiusLg)),
          border: Border(top: BorderSide(color: t.borderActive, width: 2)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                HardwoodFranchiseLogo(identity: ownerIdentity, size: 32),
                SizedBox(width: t.space200),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Trade with ${owner.name}',
                        style: type.bodyText.copyWith(
                          color: t.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        isExercised
                            ? 'Pick #$pickNumber exercised — rookie rights only'
                            : 'Pick #$pickNumber unexercised (Round ${pick.round})',
                        style: type.secondaryLabel.copyWith(
                          color: t.accentPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: t.space300),
            if (!isExercised)
              _tradeOptionTile(
                context,
                title: 'Trade for Pick #$pickNumber',
                subtitle:
                    'Acquire this unexercised Round ${pick.round} selection via Trade Center',
                icon: Icons.swap_horiz,
                highlight: true,
              )
            else
              _tradeOptionTile(
                context,
                title:
                    'Trade for ${draftedPlayer?.fullName ?? "Rookie"} Rights',
                subtitle:
                    'Pick #$pickNumber is already exercised; negotiate for drafted rookie rights',
                icon: Icons.badge_outlined,
                highlight: true,
              ),
            SizedBox(height: t.space200),
            _tradeOptionTile(
              context,
              title: 'Negotiate Other Franchise Assets',
              subtitle:
                  'Combine players, future draft picks, or other eligible picks with ${owner.abbreviation}',
              icon: Icons.handshake_outlined,
              highlight: false,
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: t.bgCanvas,
      appBar: AppBar(title: const Text('Draft Night')),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth >= 900;
            final listView = ListView.builder(
              key: const ValueKey('draft-order-list'),
              itemCount: order.picks.length,
              itemBuilder: (_, index) => pickRow(order.picks[index]),
            );

            if (isDesktop) {
              return Row(
                children: [
                  Expanded(flex: 3, child: listView),
                  Container(width: 1, color: t.borderSubtle),
                  Expanded(
                    flex: 2,
                    child: Column(
                      children: [
                        headerCard(),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.all(t.space400),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'DRAFT SUMMARY',
                                  style: type.secondaryLabel.copyWith(
                                    color: t.textSecondary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(height: t.space200),
                                Text(
                                  '${state.selections.length} of ${order.picks.length} selections completed.',
                                  style: type.bodyText.copyWith(
                                    color: t.textPrimary,
                                  ),
                                ),
                                SizedBox(height: t.space100),
                                Text(
                                  'Select any row Trade button to negotiate for an unexercised pick, rookie draft rights, or other assets.',
                                  style: type.secondaryLabel.copyWith(
                                    color: t.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        controlsBar(),
                      ],
                    ),
                  ),
                ],
              );
            }

            return Stack(
              children: [
                Column(
                  children: [
                    headerCard(),
                    Expanded(child: listView),
                    controlsBar(),
                  ],
                ),
                if (showTradeSheetForPick != null)
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.55),
                      alignment: Alignment.bottomCenter,
                      child: tradeEntrySheet(showTradeSheetForPick!),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _tradeOptionTile(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required bool highlight,
  }) {
    final t = context.tokens;
    final type = context.typeScale;
    return Container(
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: highlight ? t.accentPrimaryTint : t.bgElevated,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: highlight ? t.borderActive : t.borderSubtle),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: highlight ? t.accentPrimary : t.accentSecondary,
            size: 22,
          ),
          SizedBox(width: t.space300),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: type.bodyText.copyWith(
                    color: t.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: type.secondaryLabel.copyWith(color: t.textSecondary),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: t.textMuted, size: 18),
        ],
      ),
    );
  }
}

// ============================================================================
// Screen 2: Select Player & Prospect Scouting Detail Prototypes (T02, T04)
// ============================================================================

class _PrototypeSelectPlayerScreen extends StatelessWidget {
  const _PrototypeSelectPlayerScreen({required this.prospects});

  final List<PublicProspectScoutingView> prospects;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    const activePositionFilter = 'ALL';

    return Scaffold(
      backgroundColor: t.bgCanvas,
      appBar: AppBar(title: const Text('Select Player')),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Position filter chips + permitted sort indicator
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: t.space300,
                vertical: t.space200,
              ),
              decoration: BoxDecoration(
                color: t.bgSurface,
                border: Border(bottom: BorderSide(color: t.borderSubtle)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final pos in const [
                          'ALL',
                          'PG',
                          'SG',
                          'SF',
                          'PF',
                          'C',
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: pos == activePositionFilter
                                    ? t.accentPrimaryTint
                                    : t.bgElevated,
                                borderRadius: BorderRadius.circular(
                                  t.radiusControl,
                                ),
                                border: Border.all(
                                  color: pos == activePositionFilter
                                      ? t.borderActive
                                      : t.borderSubtle,
                                ),
                              ),
                              child: Text(
                                pos,
                                style: type.secondaryLabel.copyWith(
                                  color: pos == activePositionFilter
                                      ? t.accentPrimary
                                      : t.textSecondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(height: t.space100),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${prospects.length} Available • Sorted by Projected Rank',
                          style: type.secondaryLabel.copyWith(
                            color: t.textMuted,
                          ),
                        ),
                      ),
                      Text(
                        'OVR   POT',
                        style: type.secondaryLabel.copyWith(
                          color: t.accentPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: prospects.length,
                itemBuilder: (ctx, i) {
                  final p = prospects[i];
                  return Container(
                    constraints: const BoxConstraints(minHeight: 58),
                    padding: EdgeInsets.symmetric(
                      horizontal: t.space300,
                      vertical: t.space200,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: t.hairlineDivider),
                      ),
                    ),
                    child: Row(
                      children: [
                        const HardwoodPlayerHeadshot(size: 36),
                        SizedBox(width: t.space200),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                p.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.bodyText.copyWith(
                                  color: t.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${p.position.shortName} • Age ${p.age} • Proj. #${p.projectedRank}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.secondaryLabel.copyWith(
                                  color: t.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 36,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: HardwoodRatingValue(
                              value: p.overallRating,
                              highlight: true,
                            ),
                          ),
                        ),
                        SizedBox(width: t.space200),
                        SizedBox(
                          width: 32,
                          child: Text(
                            p.estimatedPotentialGrade,
                            textAlign: TextAlign.right,
                            style: type.tableData.copyWith(
                              color: t.accentSecondary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrototypeProspectDetailScreen extends StatelessWidget {
  const _PrototypeProspectDetailScreen({required this.projection});

  final _PrototypeScoutingProjection projection;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final p = projection.prospect;
    final stateLabel = switch (projection.state) {
      _PrototypeScoutingState.unscouted => 'Unscouted (Prototype Fixture)',
      _PrototypeScoutingState.partiallyScouted =>
        'Partially Scouted (Prototype Fixture)',
      _PrototypeScoutingState.fullyScouted =>
        'Fully Scouted (Prototype Fixture)',
    };

    return Scaffold(
      backgroundColor: t.bgCanvas,
      appBar: AppBar(title: const Text('Prospect Profile')),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.all(t.space300),
                children: [
                  Container(
                    padding: EdgeInsets.all(t.space300),
                    decoration: BoxDecoration(
                      color: t.bgSurface,
                      borderRadius: BorderRadius.circular(t.radiusMd),
                      border: Border.all(color: t.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        const HardwoodPlayerHeadshot(size: 64),
                        SizedBox(width: t.space300),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.fullName,
                                style: type.bodyText.copyWith(
                                  color: t.textPrimary,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${p.position.fullName} • Age ${p.age} • Proj. #${p.projectedRank}',
                                style: type.secondaryLabel.copyWith(
                                  color: t.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                stateLabel,
                                style: type.secondaryLabel.copyWith(
                                  color: t.accentSecondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: t.space200),
                  Row(
                    children: [
                      Expanded(
                        child: _ratingCard(
                          context,
                          label: 'EST. OVR',
                          value: projection.visibleOverall?.toString() ?? '?',
                          highlight: projection.visibleOverall != null,
                        ),
                      ),
                      SizedBox(width: t.space200),
                      Expanded(
                        child: _ratingCard(
                          context,
                          label: 'POT GRADE',
                          value: projection.visiblePotentialGrade ?? '?',
                          highlight: projection.visiblePotentialGrade != null,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: t.space300),
                  const HardwoodSectionHeading(title: 'Basketball Attributes'),
                  for (final (label, val) in projection.visibleAttributes)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: t.space100),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              label,
                              style: type.bodyText.copyWith(
                                color: t.textPrimary,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 110,
                            child: LinearProgressIndicator(
                              value: val == null ? 0.0 : val / 100.0,
                              minHeight: 6,
                              backgroundColor: t.bgElevated,
                              color: val == null
                                  ? Colors.transparent
                                  : val >= 75
                                  ? t.accentPrimary
                                  : t.accentSecondary,
                            ),
                          ),
                          SizedBox(width: t.space200),
                          SizedBox(
                            width: 30,
                            child: Text(
                              val == null ? '?' : '$val',
                              textAlign: TextAlign.right,
                              style: type.tableData.copyWith(
                                color: val == null
                                    ? t.textMuted
                                    : t.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.all(t.space300),
              decoration: BoxDecoration(
                color: t.bgSurface,
                border: Border(top: BorderSide(color: t.borderSubtle)),
              ),
              child: HardwoodPrimaryCta(
                key: const ValueKey('draft-player-confirm-cta'),
                label: 'Draft Player',
                onPressed: () {},
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ratingCard(
    BuildContext context, {
    required String label,
    required String value,
    required bool highlight,
  }) {
    final t = context.tokens;
    final type = context.typeScale;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: t.space300,
        vertical: t.space200,
      ),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: type.secondaryLabel.copyWith(
              color: t.textMuted,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: type.tableData.copyWith(
              color: highlight ? t.accentPrimary : t.textMuted,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

void main() {
  late GmCareer beforeFirstPick;
  late GmCareer afterCompletedPicks;
  late GmCareer humanOnClock;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadProductionFonts();

    final setup = const CareerSetupService().generate(
      const CareerSetupRequest(
        selectedTeamId: TeamId('team-1'),
        selectedSituation: FranchiseSituation.tanking,
        seed: 20261028,
      ),
    );
    final started = const DraftExecutionService().startDraft(
      GmCareer.fromSetupResult(setup, id: 'ux06a-proto'),
    );
    beforeFirstPick = started;

    // Advance AI picks until human is on the clock (or at least 3 picks)
    var c = started;
    const svc = DraftExecutionService();
    while (!c.draftExecutionState.isCompleted &&
        !c.draftExecutionState.isHumanTurn(
          order: c.draftOrder,
          userTeamId: c.userFranchiseId,
        )) {
      c = svc.executeAiSelection(c);
    }
    humanOnClock = c;

    // Make 3 selections for the completed-selections / AI-on-clock views
    var c3 = started;
    for (var i = 0; i < 3; i++) {
      if (c3.draftExecutionState.isHumanTurn(
        order: c3.draftOrder,
        userTeamId: c3.userFranchiseId,
      )) {
        final pick = c3.draftExecutionState
            .availableProspects(c3.draftClass)
            .first;
        c3 = svc.makeHumanSelection(career: c3, prospectId: pick.id);
      } else {
        c3 = svc.executeAiSelection(c3);
      }
    }
    afterCompletedPicks = c3;
  });

  testWidgets(
    'T07: render all 10 UX-06A simplified Draft Night prototypes and verify responsive sweep',
    (tester) async {
      final key = GlobalKey();
      final availableProspects = beforeFirstPick.draftExecutionState
          .availableProspects(beforeFirstPick.draftClass)
          .map((p) => p.toPublicView())
          .toList();
      final sampleProspect = availableProspects.first;

      // 01 Main Draft before first selection
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildHardwoodCommandTheme(),
            home: _PrototypeMainDraftScreen(
              career: beforeFirstPick,
              timerSeconds: 120,
            ),
          ),
        ),
      );
      await _snap(tester, key, '01-main-draft-before-first-selection.png');

      // Responsive sweep on Main Draft (320x640, 360x800, 393x852, 412x915, 1280x800 + 1.25x & 1.5x)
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
              home: _PrototypeMainDraftScreen(
                career: afterCompletedPicks,
                timerSeconds: 120,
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

      // 02 Main Draft with completed selections
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildHardwoodCommandTheme(),
            home: _PrototypeMainDraftScreen(
              career: afterCompletedPicks,
              timerSeconds: 108,
            ),
          ),
        ),
      );
      await _snap(tester, key, '02-main-draft-completed-selections.png');

      // 03 Main Draft with human franchise on the clock
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildHardwoodCommandTheme(),
            home: _PrototypeMainDraftScreen(
              career: humanOnClock,
              timerSeconds: 115,
            ),
          ),
        ),
      );
      expect(
        find.byKey(const ValueKey('draft-select-player-cta')),
        findsOneWidget,
      );
      await _snap(tester, key, '03-main-draft-human-on-clock.png');

      // 04 Main Draft with AI franchise on the clock
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildHardwoodCommandTheme(),
            home: _PrototypeMainDraftScreen(
              career: afterCompletedPicks,
              timerSeconds: 94,
              timerPaused: true,
            ),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('draft-sim-next-btn')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('draft-sim-to-my-pick-btn')),
        findsOneWidget,
      );
      await _snap(tester, key, '04-main-draft-ai-on-clock.png');

      // 05 Select Player screen with available prospects (qualitative POT only, no numerical ranges)
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildHardwoodCommandTheme(),
            home: _PrototypeSelectPlayerScreen(prospects: availableProspects),
          ),
        ),
      );
      expect(
        find.textContaining('('),
        findsNothing,
      ); // no (83-89) numeric range
      await _snap(tester, key, '05-select-player-available-prospects.png');

      // 06 Selected prospect — Unscouted (?)
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildHardwoodCommandTheme(),
            home: _PrototypeProspectDetailScreen(
              projection: _PrototypeScoutingProjection(
                state: _PrototypeScoutingState.unscouted,
                prospect: sampleProspect,
              ),
            ),
          ),
        ),
      );
      expect(find.text('?'), findsNWidgets(14)); // 12 attrs + OVR + POT
      await _snap(tester, key, '06-prospect-unscouted.png');

      // 07 Selected prospect — Partially Scouted
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildHardwoodCommandTheme(),
            home: _PrototypeProspectDetailScreen(
              projection: _PrototypeScoutingProjection(
                state: _PrototypeScoutingState.partiallyScouted,
                prospect: sampleProspect,
              ),
            ),
          ),
        ),
      );
      expect(find.text('?'), findsNWidgets(6)); // 6 unrevealed attrs
      await _snap(tester, key, '07-prospect-partially-scouted.png');

      // 08 Selected prospect — Fully Scouted
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildHardwoodCommandTheme(),
            home: _PrototypeProspectDetailScreen(
              projection: _PrototypeScoutingProjection(
                state: _PrototypeScoutingState.fullyScouted,
                prospect: sampleProspect,
              ),
            ),
          ),
        ),
      );
      expect(find.text('?'), findsNothing);
      await _snap(tester, key, '08-prospect-fully-scouted.png');

      // 09 Proposed trade entry interaction (on exercised pick #1 -> rookie rights)
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildHardwoodCommandTheme(),
            home: _PrototypeMainDraftScreen(
              career: afterCompletedPicks,
              timerSeconds: 108,
              showTradeSheetForPick: 1,
            ),
          ),
        ),
      );
      await _snap(tester, key, '09-trade-entry-interaction.png');

      // 10 Desktop adaptation (1280x800)
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildHardwoodCommandTheme(),
            home: _PrototypeMainDraftScreen(
              career: afterCompletedPicks,
              timerSeconds: 108,
            ),
          ),
        ),
      );
      await _snap(
        tester,
        key,
        '10-desktop-draft-adaptation.png',
        size: const Size(1280, 800),
      );
    },
  );
}
