import 'dart:io';
import 'dart:ui' as ui;

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_home_screen.dart';
import 'package:basketball_manager/features/career/career_rotation_screen.dart';
import 'package:basketball_manager/features/career/career_setup_screens.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/draft_board_screen.dart';
import 'package:basketball_manager/features/career/widgets/hardwood_artwork.dart';
import 'package:basketball_manager/features/career/widgets/hardwood_editorial_components.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

import '../packages/simulation_core/test/support/career_season_fixtures.dart';

const String _baseOutDir = r'E:\ballgorithm-releases\UX-05\baseline';
const String _protoOutDir = r'E:\ballgorithm-releases\UX-05\prototypes';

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
  String dirPath,
  String filename, {
  Size size = const Size(393, 852),
  double textScale = 1.0,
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
    reason: 'Render exception capturing $filename at $size (scale $textScale)',
  );
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 2.0));
  final bytes = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  final dir = Directory(dirPath);
  if (!dir.existsSync()) dir.createSync(recursive: true);
  File('${dir.path}\\$filename').writeAsBytesSync(bytes!.buffer.asUint8List());
}

// ============================================================================
// T05 — Neutral Player Headshot Placeholders (Alternative A & Alternative B)
// ============================================================================

enum _HeadshotVariant { neutralSilhouette, franchiseAccent }

class _PrototypeHeadshot extends StatelessWidget {
  const _PrototypeHeadshot({
    required this.variant,
    this.size = 36,
    this.accentColor = const Color(0xFF00D4FF),
    this.lightSurface = false,
  });

  final _HeadshotVariant variant;
  final double size;
  final Color accentColor;
  final bool lightSurface;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _HeadshotPainter(
          variant: variant,
          accentColor: accentColor,
          lightSurface: lightSurface,
        ),
      ),
    );
  }
}

class _HeadshotPainter extends CustomPainter {
  const _HeadshotPainter({
    required this.variant,
    required this.accentColor,
    required this.lightSurface,
  });

  final _HeadshotVariant variant;
  final Color accentColor;
  final bool lightSurface;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    final radius = Radius.circular(w * 0.22);
    final rrect = RRect.fromRectAndRadius(rect, radius);

    // Background
    final bg = variant == _HeadshotVariant.neutralSilhouette
        ? (lightSurface ? const Color(0xFFE5E9F0) : const Color(0xFF1A2233))
        : (lightSurface
              ? Color.lerp(const Color(0xFFE8EDF5), accentColor, 0.14)!
              : Color.lerp(const Color(0xFF141C2B), accentColor, 0.16)!);
    canvas.drawRRect(rrect, Paint()..color = bg);

    canvas.save();
    canvas.clipRRect(rrect);

    // Subtle court arc motif
    final arcPaint = Paint()
      ..color = (lightSurface ? Colors.black : Colors.white).withValues(
        alpha: 0.08,
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.04).clamp(1.0, 2.5);
    canvas.drawCircle(Offset(w * 0.5, h * 0.96), w * 0.56, arcPaint);

    final fg = lightSurface ? const Color(0xFF39465E) : const Color(0xFF9AA7BD);
    final fgPaint = Paint()..color = fg;

    // Head
    canvas.drawCircle(Offset(w * 0.5, h * 0.34), w * 0.19, fgPaint);

    // Athletic shoulders / jersey torso
    final torso = Path()
      ..moveTo(w * 0.14, h * 1.02)
      ..quadraticBezierTo(w * 0.18, h * 0.62, w * 0.36, h * 0.58)
      ..lineTo(w * 0.42, h * 0.66)
      ..quadraticBezierTo(w * 0.50, h * 0.72, w * 0.58, h * 0.66)
      ..lineTo(w * 0.64, h * 0.58)
      ..quadraticBezierTo(w * 0.82, h * 0.62, w * 0.86, h * 1.02)
      ..close();
    canvas.drawPath(torso, fgPaint);

    // Alternative B: restrained franchise-color collar trim + subtle outer ring
    if (variant == _HeadshotVariant.franchiseAccent) {
      final collar = Path()
        ..moveTo(w * 0.36, h * 0.58)
        ..lineTo(w * 0.42, h * 0.66)
        ..quadraticBezierTo(w * 0.50, h * 0.73, w * 0.58, h * 0.66)
        ..lineTo(w * 0.64, h * 0.58);
      canvas.drawPath(
        collar,
        Paint()
          ..color = accentColor
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = (w * 0.075).clamp(1.5, 4.0),
      );
    }

    canvas.restore();

    // Subtle border
    final borderColor = variant == _HeadshotVariant.franchiseAccent
        ? accentColor.withValues(alpha: lightSurface ? 0.55 : 0.45)
        : (lightSurface ? const Color(0xFFCBD5E1) : const Color(0xFF2B364B));
    canvas.drawRRect(
      rrect.deflate(0.75),
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _HeadshotPainter oldDelegate) =>
      oldDelegate.variant != variant ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.lightSurface != lightSurface;
}

// ============================================================================
// T02 — Improved Franchise Preview & Pre-Career Read-Only Dossier Prototypes
// ============================================================================

class _PrototypeOvrText extends StatelessWidget {
  const _PrototypeOvrText({required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final color = value >= 80
        ? t.accentPrimary
        : value >= 70
        ? t.accentSecondary
        : t.textPrimary;
    return Text(
      '$value',
      textAlign: TextAlign.right,
      style: type.tableData.copyWith(
        color: color,
        fontSize: 16,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _PrototypeFranchisePreview extends StatelessWidget {
  const _PrototypeFranchisePreview({
    required this.result,
    this.longNameOverrides = const {},
  });

  final CareerSetupResult result;
  final Map<int, String> longNameOverrides;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final team = result.selectedTeam;
    final identity = HardwoodFranchiseCatalog.forTeamId(
      team.id.value,
      fallbackName: team.name,
    );
    final ratings = [for (final p in team.players) p.attributes.overallRating]
      ..sort((a, b) => b.compareTo(a));
    final avgOvr = (ratings.reduce((a, b) => a + b) / ratings.length).round();
    final top5Avg = (ratings.take(5).reduce((a, b) => a + b) / 5).round();

    return Scaffold(
      appBar: AppBar(title: const Text('Franchise Preview')),
      body: Column(
        children: [
          Container(
            padding: EdgeInsets.all(t.space300),
            decoration: BoxDecoration(
              color: t.bgSurface,
              border: Border(
                bottom: BorderSide(color: identity.primaryColor, width: 2),
              ),
            ),
            child: Row(
              children: [
                HardwoodFranchiseLogo(identity: identity, size: 48),
                SizedBox(width: t.space300),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        team.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.bodyText.copyWith(
                          color: t.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${result.selectedSituation.displayName} • Opening Pick #${result.userOpeningDraftPick}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.secondaryLabel.copyWith(
                          color: t.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Clearly labeled Franchise Snapshot metrics
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: t.space300,
              vertical: t.space200,
            ),
            decoration: BoxDecoration(
              color: t.bgSurface,
              border: Border(bottom: BorderSide(color: t.borderSubtle)),
            ),
            child: Row(
              children: [
                _metricCell(context, 'TOP 5 AVG', '$top5Avg', highlight: true),
                _metricCell(context, 'TEAM AVG', '$avgOvr'),
                _metricCell(
                  context,
                  'DRAFT PICK',
                  '#${result.userOpeningDraftPick}',
                ),
                _metricCell(context, 'ROSTER', '${team.players.length}'),
              ],
            ),
          ),
          // Explicit column header
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: t.space300,
              vertical: t.space100,
            ),
            color: t.bgElevated,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'INITIAL ROSTER — TAP PLAYER FOR DOSSIER',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.secondaryLabel.copyWith(
                      color: t.textMuted,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                SizedBox(
                  width: 48,
                  child: Text(
                    'OVR',
                    textAlign: TextAlign.right,
                    style: type.secondaryLabel.copyWith(
                      color: t.accentPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 24),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: team.players.length,
              itemBuilder: (ctx, i) {
                final player = team.players[i];
                final profile = result.careerProfiles.forPlayer(player.id);
                final name = longNameOverrides[i] ?? player.fullName;
                final ovr = player.attributes.overallRating;
                return InkWell(
                  key: ValueKey('proto-preview-player-$i'),
                  onTap: () {},
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 56),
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
                        _PrototypeHeadshot(
                          variant: _HeadshotVariant.franchiseAccent,
                          size: 36,
                          accentColor: identity.primaryColor,
                        ),
                        SizedBox(width: t.space200),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.bodyText.copyWith(
                                  color: t.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${player.position.shortName} • Age ${profile?.age ?? "-"}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.secondaryLabel.copyWith(
                                  color: t.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: t.space200),
                        SizedBox(
                          width: 44,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: _PrototypeOvrText(value: ovr),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(Icons.chevron_right, size: 18, color: t.textMuted),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            padding: EdgeInsets.all(t.space300),
            decoration: BoxDecoration(
              color: t.bgSurface,
              border: Border(top: BorderSide(color: t.borderSubtle)),
            ),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: () {},
                child: const Text('Start Franchise Career'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricCell(
    BuildContext context,
    String label,
    String value, {
    bool highlight = false,
  }) {
    final t = context.tokens;
    final type = context.typeScale;
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: type.secondaryLabel.copyWith(
              color: t.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: type.tableData.copyWith(
              color: highlight ? t.accentPrimary : t.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _PrototypePreCareerDossier extends StatelessWidget {
  const _PrototypePreCareerDossier({
    required this.player,
    required this.profile,
    required this.identity,
  });

  final Player player;
  final PlayerCareerProfile? profile;
  final HardwoodFranchiseIdentity identity;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final a = player.attributes;
    final attrs = <(String, int)>[
      ('Inside Scoring', a.insideScoring),
      ('Mid-Range', a.midrange),
      ('Three-Point', a.threePoint),
      ('Free Throw', a.freeThrow),
      ('Ball Handling', a.ballHandling),
      ('Passing', a.passing),
      ('Perimeter Def', a.perimeterDefense),
      ('Interior Def', a.interiorDefense),
      ('Rebounding', a.rebounding),
      ('Athleticism', a.athleticism),
      ('Stamina', a.stamina),
      ('Basketball IQ', a.basketballIQ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Player Dossier (Preview)')),
      body: ListView(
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
                _PrototypeHeadshot(
                  variant: _HeadshotVariant.franchiseAccent,
                  size: 68,
                  accentColor: identity.primaryColor,
                ),
                SizedBox(width: t.space300),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        player.fullName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: type.bodyText.copyWith(
                          color: t.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          HardwoodFranchiseLogo(identity: identity, size: 18),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${identity.name} • ${player.position.shortName} • Age ${profile?.age ?? "-"}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.secondaryLabel.copyWith(
                                color: t.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(width: t.space200),
                Column(
                  children: [
                    Text(
                      'OVR',
                      style: type.secondaryLabel.copyWith(
                        color: t.accentPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    _PrototypeOvrText(value: a.overallRating),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: t.space200),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: t.space300,
              vertical: t.space200,
            ),
            decoration: BoxDecoration(
              color: t.bgElevated,
              borderRadius: BorderRadius.circular(t.radiusSm),
              border: Border.all(color: t.borderSubtle),
            ),
            child: Text(
              'Read-only pre-career scouting view. Returning preserves your selected franchise and starting situation.',
              style: type.secondaryLabel.copyWith(color: t.textSecondary),
            ),
          ),
          SizedBox(height: t.space300),
          const HardwoodSectionHeading(title: 'Basketball Attributes'),
          for (final (label, val) in attrs)
            Padding(
              padding: EdgeInsets.symmetric(vertical: t.space100),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: type.bodyText.copyWith(color: t.textPrimary),
                    ),
                  ),
                  SizedBox(
                    width: 110,
                    child: LinearProgressIndicator(
                      value: val / 100.0,
                      minHeight: 6,
                      backgroundColor: t.bgElevated,
                      color: val >= 75 ? t.accentPrimary : t.accentSecondary,
                    ),
                  ),
                  SizedBox(width: t.space200),
                  SizedBox(
                    width: 32,
                    child: Text(
                      '$val',
                      textAlign: TextAlign.right,
                      style: type.tableData.copyWith(
                        color: t.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ============================================================================
// T03 — Career Home Responsive Offseason Roadmap Prototype
// ============================================================================

class _PrototypeCareerHomeOffseason extends StatelessWidget {
  const _PrototypeCareerHomeOffseason({
    required this.career,
    this.blockerTitle,
    this.blockerDetail,
    this.blockerActionLabel,
  });

  final GmCareer career;
  final String? blockerTitle;
  final String? blockerDetail;
  final String? blockerActionLabel;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final team = career.league.teams.firstWhere(
      (tm) => tm.id == career.userFranchiseId,
    );
    final identity = HardwoodFranchiseCatalog.forTeamId(
      team.id.value,
      fallbackName: team.name,
    );
    final p = const OffseasonProgressionResolver().evaluate(career);
    final steps = [
      (
        title: 'Draft',
        detail: p.draftComplete
            ? 'All picks completed'
            : 'Make your franchise draft selections',
        done: p.draftComplete,
        active: !p.draftComplete,
      ),
      (
        title: 'Sign Rookies',
        detail: p.rookieSigningsComplete
            ? 'Rookie decisions resolved'
            : 'Sign drafted rookies or defer rights',
        done: p.rookieSigningsComplete,
        active: p.draftComplete && !p.rookieSigningsComplete,
      ),
      (
        title: 'Free Agency',
        detail: p.freeAgencyComplete
            ? 'Free agency complete'
            : 'Fill roster needs and manage cap room',
        done: p.freeAgencyComplete,
        active: p.rookieSigningsComplete && !p.freeAgencyComplete,
      ),
      (
        title: 'Tip-Off',
        detail: 'Start the 82-game regular season',
        done: false,
        active: p.freeAgencyComplete,
      ),
    ];

    return Scaffold(
      body: ListView(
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
                HardwoodFranchiseLogo(identity: identity, size: 44),
                SizedBox(width: t.space300),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        team.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.bodyText.copyWith(
                          color: t.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Season ${career.currentYear} • Offseason',
                        style: type.secondaryLabel.copyWith(
                          color: t.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: t.space300),
          if (blockerTitle != null) ...[
            Container(
              padding: EdgeInsets.all(t.space300),
              decoration: BoxDecoration(
                color: t.statusDangerBg,
                borderRadius: BorderRadius.circular(t.radiusMd),
                border: Border.all(color: t.statusDanger),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: t.statusDangerFg,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          blockerTitle!,
                          style: type.bodyText.copyWith(
                            color: t.statusDangerFg,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: t.space100),
                  Text(
                    blockerDetail!,
                    style: type.secondaryLabel.copyWith(color: t.textPrimary),
                  ),
                  SizedBox(height: t.space200),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: () {},
                      child: Text(blockerActionLabel!),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: t.space300),
          ],
          Container(
            padding: EdgeInsets.all(t.space300),
            decoration: BoxDecoration(
              color: t.bgSurface,
              borderRadius: BorderRadius.circular(t.radiusMd),
              border: Border.all(color: t.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'OFFSEASON ROADMAP',
                  style: type.secondaryLabel.copyWith(
                    color: t.textSecondary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
                SizedBox(height: t.space200),
                for (var i = 0; i < steps.length; i++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: i == steps.length - 1 ? 0 : t.space200,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: steps[i].done
                                ? t.statusSuccessBg
                                : steps[i].active
                                ? t.accentPrimaryTint
                                : t.bgElevated,
                            border: Border.all(
                              color: steps[i].done
                                  ? t.statusSuccess
                                  : steps[i].active
                                  ? t.accentPrimary
                                  : t.borderSubtle,
                            ),
                          ),
                          child: steps[i].done
                              ? Icon(
                                  Icons.check,
                                  size: 16,
                                  color: t.statusSuccessFg,
                                )
                              : Text(
                                  '${i + 1}',
                                  style: type.secondaryLabel.copyWith(
                                    color: steps[i].active
                                        ? t.accentPrimary
                                        : t.textMuted,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                        ),
                        SizedBox(width: t.space200),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      steps[i].title,
                                      style: type.bodyText.copyWith(
                                        color: steps[i].active
                                            ? t.accentPrimary
                                            : steps[i].done
                                            ? t.textPrimary
                                            : t.textMuted,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    steps[i].done
                                        ? 'Done'
                                        : steps[i].active
                                        ? 'Current'
                                        : 'Upcoming',
                                    style: type.secondaryLabel.copyWith(
                                      color: steps[i].done
                                          ? t.statusSuccessFg
                                          : steps[i].active
                                          ? t.accentPrimary
                                          : t.textMuted,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                steps[i].detail,
                                style: type.secondaryLabel.copyWith(
                                  color: t.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                if (blockerTitle == null) ...[
                  SizedBox(height: t.space300),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: () {},
                      child: Text(p.ctaLabel),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// T04 — Roster Management with Hidden Numerical Potential Prototype
// ============================================================================

class _PrototypeRosterHiddenPotential extends StatelessWidget {
  const _PrototypeRosterHiddenPotential({required this.career});

  final GmCareer career;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final team = career.league.teams.firstWhere(
      (tm) => tm.id == career.userFranchiseId,
    );
    final identity = HardwoodFranchiseCatalog.forTeamId(
      team.id.value,
      fallbackName: team.name,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('My Team — Roster')),
      body: Column(
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: t.space300,
              vertical: t.space200,
            ),
            color: t.bgElevated,
            child: Row(
              children: [
                const SizedBox(width: 40),
                Expanded(
                  child: Text(
                    'PLAYER',
                    style: type.secondaryLabel.copyWith(
                      color: t.textMuted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SizedBox(
                  width: 72,
                  child: Text(
                    'CONTRACT',
                    textAlign: TextAlign.right,
                    style: type.secondaryLabel.copyWith(
                      color: t.textMuted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SizedBox(
                  width: 48,
                  child: Text(
                    'OVR',
                    textAlign: TextAlign.right,
                    style: type.secondaryLabel.copyWith(
                      color: t.accentPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: team.players.length,
              itemBuilder: (ctx, i) {
                final player = team.players[i];
                final profile = career.careerProfiles.forPlayer(player.id);
                final contract = career.finances.contractForPlayer(player.id);
                final yearsLeft = contract == null
                    ? '-'
                    : '${(contract.startYear + contract.durationYears - career.currentYear).clamp(1, 99)}y';
                return Container(
                  constraints: const BoxConstraints(minHeight: 52),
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
                      _PrototypeHeadshot(
                        variant: _HeadshotVariant.neutralSilhouette,
                        size: 32,
                        accentColor: identity.primaryColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              player.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.bodyText.copyWith(
                                color: t.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${player.position.shortName} • Age ${profile?.age ?? "-"}',
                              style: type.secondaryLabel.copyWith(
                                color: t.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 72,
                        child: Text(
                          yearsLeft,
                          textAlign: TextAlign.right,
                          style: type.secondaryLabel.copyWith(
                            color: t.textSecondary,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 48,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: _PrototypeOvrText(
                            value: player.attributes.overallRating,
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
    );
  }
}

void main() {
  late CareerSetupResult setupResult;
  late GmCareer offseasonCareer;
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
    final raw = GmCareer.fromSetupResult(setupResult, id: 'ux05-draft-career');
    draftCareer = const DraftExecutionService().startDraft(raw);
  });

  testWidgets('T01 baseline captures at mobile and desktop dimensions', (
    tester,
  ) async {
    final key = GlobalKey();
    final controller = GmCareerController(storage: InMemoryGmCareerStorage());

    for (final (label, size) in const [
      ('320x640', Size(320, 640)),
      ('360x800', Size(360, 800)),
      ('393x852', Size(393, 852)),
      ('412x915', Size(412, 915)),
      ('1280x800', Size(1280, 800)),
    ]) {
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
      await _snap(
        tester,
        key,
        _baseOutDir,
        'baseline-franchise-preview-$label.png',
        size: size,
      );
    }

    final homeStorage = InMemoryGmCareerStorage({
      'default': GmCareerCodec.encode(offseasonCareer),
    });
    final homeController = GmCareerController(storage: homeStorage);
    await homeController.loadCareer();
    for (final (label, size) in const [
      ('360x800', Size(360, 800)),
      ('393x852', Size(393, 852)),
    ]) {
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
      await _snap(
        tester,
        key,
        _baseOutDir,
        'baseline-career-home-offseason-$label.png',
        size: size,
      );
    }
  });

  testWidgets('T06 render all 10 UX-05 prototypes with layout and a11y checks', (
    tester,
  ) async {
    final key = GlobalKey();
    final team = setupResult.selectedTeam;
    final identity = HardwoodFranchiseCatalog.forTeamId(
      team.id.value,
      fallbackName: team.name,
    );

    // 1. Improved Franchise Preview
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: _PrototypeFranchisePreview(result: setupResult),
        ),
      ),
    );
    expect(find.text('30-Team Competitive Tiers'), findsNothing);
    expect(find.text('OVR'), findsOneWidget);
    expect(find.textContaining('POT'), findsNothing);
    await _snap(
      tester,
      key,
      _protoOutDir,
      '01-franchise-preview-improved.png',
      size: const Size(393, 852),
    );

    // 2. Franchise Preview with long player names at narrow 320x640 + 1.25x scale
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          builder: (ctx, child) => MediaQuery(
            data: MediaQuery.of(
              ctx,
            ).copyWith(textScaler: const TextScaler.linear(1.25)),
            child: child!,
          ),
          home: _PrototypeFranchisePreview(
            result: setupResult,
            longNameOverrides: const {
              0: 'Alexandros Konstantopoulos-Vasiliev',
              1: 'Jean-Baptiste Montmorency III',
              2: 'Maximiliano Dominguez-Castellanos',
            },
          ),
        ),
      ),
    );
    await _snap(
      tester,
      key,
      _protoOutDir,
      '02-franchise-preview-long-names.png',
      size: const Size(320, 640),
      textScale: 1.25,
    );

    // 3. Pre-career read-only player dossier
    final samplePlayer = team.players.first;
    final sampleProfile = setupResult.careerProfiles.forPlayer(samplePlayer.id);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: _PrototypePreCareerDossier(
            player: samplePlayer,
            profile: sampleProfile,
            identity: identity,
          ),
        ),
      ),
    );
    expect(find.textContaining('Potential'), findsNothing);
    await _snap(
      tester,
      key,
      _protoOutDir,
      '03-pre-career-readonly-player-dossier.png',
      size: const Size(393, 852),
    );

    // 4. Career Home offseason roadmap
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: _PrototypeCareerHomeOffseason(career: offseasonCareer),
        ),
      ),
    );
    expect(find.textContaining('LEAGUE READINESS'), findsNothing);
    await _snap(
      tester,
      key,
      _protoOutDir,
      '04-career-home-offseason-roadmap.png',
      size: const Size(393, 852),
    );

    // 5. Career Home with actionable progression blocker
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: _PrototypeCareerHomeOffseason(
            career: offseasonCareer,
            blockerTitle: 'Complete Your Roster Before Tip-Off',
            blockerDetail:
                'Your franchise needs at least 14 standard players before opening night. Sign free agents or review unsigned rookie rights.',
            blockerActionLabel: 'Open Free Agency',
          ),
        ),
      ),
    );
    await _snap(
      tester,
      key,
      _protoOutDir,
      '05-career-home-actionable-blocker.png',
      size: const Size(393, 852),
    );

    // 6. Roster management with hidden numerical potential
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: _PrototypeRosterHiddenPotential(career: offseasonCareer),
        ),
      ),
    );
    expect(find.textContaining('POT'), findsNothing);
    await _snap(
      tester,
      key,
      _protoOutDir,
      '06-roster-hidden-potential.png',
      size: const Size(393, 852),
    );

    // 7. Headshot placeholder A (Neutral Silhouette)
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: Scaffold(
            appBar: AppBar(
              title: const Text('Headshot A — Neutral Silhouette'),
            ),
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Dark Surface (32 / 44 / 64 / 96 px)'),
                  const SizedBox(height: 12),
                  const Row(
                    children: [
                      _PrototypeHeadshot(
                        variant: _HeadshotVariant.neutralSilhouette,
                        size: 32,
                      ),
                      SizedBox(width: 16),
                      _PrototypeHeadshot(
                        variant: _HeadshotVariant.neutralSilhouette,
                        size: 44,
                      ),
                      SizedBox(width: 16),
                      _PrototypeHeadshot(
                        variant: _HeadshotVariant.neutralSilhouette,
                        size: 64,
                      ),
                      SizedBox(width: 16),
                      _PrototypeHeadshot(
                        variant: _HeadshotVariant.neutralSilhouette,
                        size: 96,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4F6FA),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      children: [
                        _PrototypeHeadshot(
                          variant: _HeadshotVariant.neutralSilhouette,
                          size: 32,
                          lightSurface: true,
                        ),
                        SizedBox(width: 16),
                        _PrototypeHeadshot(
                          variant: _HeadshotVariant.neutralSilhouette,
                          size: 44,
                          lightSurface: true,
                        ),
                        SizedBox(width: 16),
                        _PrototypeHeadshot(
                          variant: _HeadshotVariant.neutralSilhouette,
                          size: 64,
                          lightSurface: true,
                        ),
                      ],
                    ),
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
      _protoOutDir,
      '07-headshot-placeholder-a.png',
      size: const Size(640, 340),
    );

    // 8. Headshot placeholder B (Restrained Franchise Accent)
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: Scaffold(
            appBar: AppBar(
              title: const Text('Headshot B — Restrained Franchise Accent'),
            ),
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('AUR / IRV / MCV Accents (32 / 44 / 64 / 96 px)'),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _PrototypeHeadshot(
                        variant: _HeadshotVariant.franchiseAccent,
                        size: 32,
                        accentColor: HardwoodFranchiseCatalog.forTeamId(
                          'team-1',
                        ).primaryColor,
                      ),
                      const SizedBox(width: 16),
                      _PrototypeHeadshot(
                        variant: _HeadshotVariant.franchiseAccent,
                        size: 44,
                        accentColor: HardwoodFranchiseCatalog.forTeamId(
                          'team-2',
                        ).primaryColor,
                      ),
                      const SizedBox(width: 16),
                      _PrototypeHeadshot(
                        variant: _HeadshotVariant.franchiseAccent,
                        size: 64,
                        accentColor: HardwoodFranchiseCatalog.forTeamId(
                          'team-9',
                        ).primaryColor,
                      ),
                      const SizedBox(width: 16),
                      _PrototypeHeadshot(
                        variant: _HeadshotVariant.franchiseAccent,
                        size: 96,
                        accentColor: HardwoodFranchiseCatalog.forTeamId(
                          'team-1',
                        ).primaryColor,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4F6FA),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        _PrototypeHeadshot(
                          variant: _HeadshotVariant.franchiseAccent,
                          size: 32,
                          accentColor: HardwoodFranchiseCatalog.forTeamId(
                            'team-1',
                          ).primaryColor,
                          lightSurface: true,
                        ),
                        const SizedBox(width: 16),
                        _PrototypeHeadshot(
                          variant: _HeadshotVariant.franchiseAccent,
                          size: 44,
                          accentColor: HardwoodFranchiseCatalog.forTeamId(
                            'team-2',
                          ).primaryColor,
                          lightSurface: true,
                        ),
                        const SizedBox(width: 16),
                        _PrototypeHeadshot(
                          variant: _HeadshotVariant.franchiseAccent,
                          size: 64,
                          accentColor: HardwoodFranchiseCatalog.forTeamId(
                            'team-9',
                          ).primaryColor,
                          lightSurface: true,
                        ),
                      ],
                    ),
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
      _protoOutDir,
      '08-headshot-placeholder-b.png',
      size: const Size(640, 340),
    );

    // 9. Existing rotation screen demonstrating preserved layout
    final rotStorage = InMemoryGmCareerStorage({
      'default': GmCareerCodec.encode(offseasonCareer),
    });
    final rotController = GmCareerController(storage: rotStorage);
    await rotController.loadCareer();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildHardwoodCommandTheme(),
          home: CareerRotationScreen(controller: rotController),
        ),
      ),
    );
    await _snap(
      tester,
      key,
      _protoOutDir,
      '09-preserved-rotation-screen.png',
      size: const Size(393, 852),
    );

    // 10. Draft prospect presentation with qualitative POT and no exact potential number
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
    await tester.tap(find.textContaining('Prospects'));
    await tester.pumpAndSettle();
    await _snap(
      tester,
      key,
      _protoOutDir,
      '10-draft-prospect-qualitative-pot.png',
      size: const Size(393, 852),
    );
    expect(find.textContaining('Est. POT'), findsWidgets);
  });
}
