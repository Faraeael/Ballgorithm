import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../theme/hardwood_command_theme.dart';

/// Primary destinations for the four-tab Hardwood navigation shell.
enum HardwoodNavDestination { home, myTeam, market, league }

/// Archetypes for stylized editorial prototype player portraits.
enum HardwoodPortraitStyle {
  playmaker,
  sharpshooter,
  wingDefender,
  stretchForward,
  rimProtector,
  sixthMan,
}

/// Ballgorithm sports broadcast wordmark lockup (`BALL` + `GORITHM` + gold bar).
class BallgorithmWordmark extends StatelessWidget {
  const BallgorithmWordmark({
    super.key,
    this.subtitle = '30-TEAM FRANCHISE SIMULATION',
    this.showSubtitle = true,
    this.scale = 1.0,
  });

  final String subtitle;
  final bool showSubtitle;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showSubtitle) ...[
          Text(
            subtitle,
            style: type.secondaryLabel.copyWith(
              color: t.accentPrimary,
              fontSize: 11 * scale,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
            ),
          ),
          SizedBox(height: t.space100),
        ],
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'BALL',
                style: type.gameWordmark.copyWith(
                  color: t.textPrimary,
                  fontSize: 36 * scale,
                ),
              ),
              TextSpan(
                text: 'GORITHM',
                style: type.gameWordmark.copyWith(
                  color: t.accentPrimary,
                  fontSize: 36 * scale,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: t.space200),
        Container(width: 44 * scale, height: 3 * scale, color: t.accentPrimary),
      ],
    );
  }
}

/// Full-bleed dark arena basketball court backdrop for Main Menu and hero surfaces.
class HardwoodArenaBackdrop extends StatelessWidget {
  const HardwoodArenaBackdrop({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      decoration: BoxDecoration(
        color: t.bgCanvas,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            t.teamPrimary.withValues(alpha: 0.36),
            t.bgCanvas,
            t.bgSurface,
          ],
          stops: const [0.0, 0.52, 1.0],
        ),
      ),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _ArenaCourtBackdropPainter(
                lineColor: t.textMuted.withValues(alpha: 0.16),
                keyFill: t.accentPrimary.withValues(alpha: 0.04),
              ),
            ),
          ),
          ?child,
        ],
      ),
    );
  }
}

class _ArenaCourtBackdropPainter extends CustomPainter {
  const _ArenaCourtBackdropPainter({
    required this.lineColor,
    required this.keyFill,
  });

  final Color lineColor;
  final Color keyFill;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    // Half-court line and center circle
    canvas.drawLine(Offset(0, h * 0.44), Offset(w, h * 0.44), paint);
    canvas.drawCircle(Offset(w * 0.5, h * 0.44), w * 0.24, paint);
    canvas.drawCircle(Offset(w * 0.5, h * 0.44), w * 0.08, paint);

    // Top three-point arc
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.06),
        width: w * 0.86,
        height: h * 0.62,
      ),
      0.08,
      math.pi - 0.16,
      false,
      paint,
    );

    // Subtle key rectangle
    final keyRect = Rect.fromLTWH(w * 0.34, 0, w * 0.32, h * 0.22);
    canvas.drawRect(keyRect, Paint()..color = keyFill);
    canvas.drawRect(keyRect, paint);
  }

  @override
  bool shouldRepaint(covariant _ArenaCourtBackdropPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor || oldDelegate.keyFill != keyFill;
}

/// Surface context for selecting the highest-contrast franchise logo variant.
enum HardwoodLogoSurface { dark, light, monoDark, monoLight, jersey }

/// Authoritative centralized resolver mapping canonical `teamId` (`team-1`..`team-30`)
/// to bundled production franchise artwork variants.
abstract final class HardwoodFranchiseArtworkResolver {
  static const Map<String, String> teamIdToSlug = <String, String>{
    'team-1': 'aur',
    'team-2': 'irv',
    'team-3': 'pmt',
    'team-4': 'rsc',
    'team-5': 'ngl',
    'team-6': 'slk',
    'team-7': 'vdu',
    'team-8': 'cbe',
    'team-9': 'mcv',
    'team-10': 'crm',
    'team-11': 'spa',
    'team-12': 'tlw',
    'team-13': 'bsc',
    'team-14': 'gcs',
    'team-15': 'hpa',
    'team-16': 'cls',
    'team-17': 'gbg',
    'team-18': 'dmv',
    'team-19': 'ksm',
    'team-20': 'hcn',
    'team-21': 'wwr',
    'team-22': 'sfs',
    'team-23': 'ohs',
    'team-24': 'ccb',
    'team-25': 'fwg',
    'team-26': 'bwr',
    'team-27': 'isl',
    'team-28': 'cvf',
    'team-29': 'slv',
    'team-30': 'vft',
  };

  static const Set<String> darkDistinctSlugs = <String>{
    'aur',
    'rsc',
    'cbe',
    'mcv',
    'spa',
    'tlw',
    'gcs',
    'hpa',
    'dmv',
    'ksm',
    'hcn',
    'wwr',
    'sfs',
    'ohs',
    'fwg',
    'bwr',
    'cvf',
    'vft',
  };

  static const Set<String> smallCutSlugs = <String>{'aur', 'irv', 'hpa'};

  static const Set<String> jerseyVariantSlugs = <String>{'mcv', 'crm'};

  /// Resolves the production asset path for [teamId] given [surface] and [displaySize].
  /// Returns `null` for unknown/unmapped franchise IDs so callers render a safe fallback.
  static String? resolveAssetPath(
    String teamId, {
    HardwoodLogoSurface surface = HardwoodLogoSurface.dark,
    double displaySize = 44,
  }) {
    final slug = teamIdToSlug[teamId];
    if (slug == null) return null;

    switch (surface) {
      case HardwoodLogoSurface.monoDark:
        return 'assets/logos/${slug}_mono_white.png';
      case HardwoodLogoSurface.monoLight:
        return 'assets/logos/${slug}_mono_black.png';
      case HardwoodLogoSurface.jersey:
        if (jerseyVariantSlugs.contains(slug)) {
          return 'assets/logos/${slug}_jersey.png';
        }
        if (darkDistinctSlugs.contains(slug)) {
          return 'assets/logos/${slug}_dark.png';
        }
        return 'assets/logos/${slug}_primary.png';
      case HardwoodLogoSurface.dark:
        if (displaySize <= 32 && smallCutSlugs.contains(slug)) {
          return 'assets/logos/${slug}_small.png';
        }
        if (darkDistinctSlugs.contains(slug)) {
          return 'assets/logos/${slug}_dark.png';
        }
        return 'assets/logos/${slug}_primary.png';
      case HardwoodLogoSurface.light:
        if (displaySize <= 32 && smallCutSlugs.contains(slug)) {
          return 'assets/logos/${slug}_small.png';
        }
        return 'assets/logos/${slug}_primary.png';
    }
  }
}

/// Authoritative franchise logo rendered from bundled production artwork with
/// safe procedural fallback for unknown or missing IDs.
class HardwoodFranchiseLogo extends StatelessWidget {
  const HardwoodFranchiseLogo({
    super.key,
    required this.identity,
    this.size = 44,
    this.surface = HardwoodLogoSurface.dark,
  });

  final HardwoodFranchiseIdentity identity;
  final double size;
  final HardwoodLogoSurface surface;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final assetPath = HardwoodFranchiseArtworkResolver.resolveAssetPath(
      identity.teamId,
      surface: surface,
      displaySize: size,
    );
    final fallback = CustomPaint(
      painter: _FranchiseLogoPainter(
        identity: identity,
        goldAccent: t.accentPrimary,
        inkColor: t.textPrimary,
      ),
    );
    if (assetPath == null) {
      return SizedBox(width: size, height: size, child: fallback);
    }
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    final cachePx = (size * dpr).round().clamp(24, 512);
    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        assetPath,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        cacheWidth: cachePx,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

class _FranchiseLogoPainter extends CustomPainter {
  const _FranchiseLogoPainter({
    required this.identity,
    required this.goldAccent,
    required this.inkColor,
  });

  final HardwoodFranchiseIdentity identity;
  final Color goldAccent;
  final Color inkColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final hex = Path()
      ..moveTo(w * 0.50, h * 0.05)
      ..lineTo(w * 0.92, h * 0.24)
      ..lineTo(w * 0.83, h * 0.74)
      ..lineTo(w * 0.50, h * 0.95)
      ..lineTo(w * 0.17, h * 0.74)
      ..lineTo(w * 0.08, h * 0.24)
      ..close();

    canvas.drawPath(
      hex,
      Paint()
        ..color = identity.primaryColor
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      hex,
      Paint()
        ..color = identity.crestKind == HardwoodCrestKind.comet
            ? goldAccent
            : identity.secondaryColor
        ..strokeWidth = math.max(1.8, size.width * 0.05)
        ..style = PaintingStyle.stroke,
    );

    switch (identity.crestKind) {
      case HardwoodCrestKind.comet:
        final trail = Path()
          ..moveTo(w * 0.22, h * 0.62)
          ..lineTo(w * 0.56, h * 0.28)
          ..lineTo(w * 0.66, h * 0.38)
          ..lineTo(w * 0.32, h * 0.72)
          ..close();
        canvas.drawPath(
          trail,
          Paint()..color = identity.secondaryColor.withValues(alpha: 0.9),
        );
        canvas.drawCircle(
          Offset(w * 0.64, h * 0.36),
          w * 0.14,
          Paint()..color = goldAccent,
        );
      case HardwoodCrestKind.forge:
        final anvil = Path()
          ..moveTo(w * 0.26, h * 0.36)
          ..lineTo(w * 0.74, h * 0.36)
          ..lineTo(w * 0.66, h * 0.53)
          ..lineTo(w * 0.34, h * 0.53)
          ..close();
        canvas.drawPath(anvil, Paint()..color = const Color(0xFF94A3B8));
        canvas.drawRect(
          Rect.fromLTWH(w * 0.42, h * 0.53, w * 0.16, h * 0.13),
          Paint()..color = const Color(0xFF94A3B8),
        );
      case HardwoodCrestKind.shield:
        canvas.drawCircle(
          Offset(w * 0.50, h * 0.44),
          w * 0.17,
          Paint()
            ..color = identity.secondaryColor.withValues(alpha: 0.85)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.5, w * 0.045),
        );
        canvas.drawLine(
          Offset(w * 0.33, h * 0.44),
          Offset(w * 0.67, h * 0.44),
          Paint()
            ..color = goldAccent
            ..strokeWidth = math.max(1.2, w * 0.035),
        );
    }

    final tp = TextPainter(
      text: TextSpan(
        text: identity.abbreviation,
        style: TextStyle(
          fontFamily: HardwoodTypography.displayFamily,
          color: inkColor,
          fontSize: w * 0.22,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset((w - tp.width) / 2, h * 0.67));
  }

  @override
  bool shouldRepaint(covariant _FranchiseLogoPainter oldDelegate) =>
      oldDelegate.identity != identity ||
      oldDelegate.goldAccent != goldAccent ||
      oldDelegate.inkColor != inkColor;
}

/// Tactical half-court basketball diagram with subtle plank texture and markings.
class HardwoodTacticalCourt extends StatelessWidget {
  const HardwoodTacticalCourt({super.key, this.height = 176, this.overlay});

  final double height;
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final painter = _TacticalCourtPainter(
      lineColor: t.textMuted.withValues(alpha: 0.35),
      keyColor: t.teamPrimary.withValues(alpha: 0.38),
      rimColor: t.accentPrimary,
      plankColor: t.textMuted.withValues(alpha: 0.05),
    );

    return Container(
      constraints: BoxConstraints(minHeight: height),
      width: double.infinity,
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border.all(color: t.borderSubtle, width: t.borderHairline),
        borderRadius: BorderRadius.circular(t.radiusControl),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(t.radiusControl),
        child: overlay == null
            ? SizedBox(
                height: height,
                width: double.infinity,
                child: CustomPaint(painter: painter),
              )
            : Stack(
                children: [
                  Positioned.fill(child: CustomPaint(painter: painter)),
                  Padding(
                    padding: const EdgeInsets.only(top: 32, bottom: 8),
                    child: overlay!,
                  ),
                ],
              ),
      ),
    );
  }
}

class _TacticalCourtPainter extends CustomPainter {
  const _TacticalCourtPainter({
    required this.lineColor,
    required this.keyColor,
    required this.rimColor,
    required this.plankColor,
  });

  final Color lineColor;
  final Color keyColor;
  final Color rimColor;
  final Color plankColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final plankPaint = Paint()
      ..color = plankColor
      ..strokeWidth = 1.0;
    for (var i = 1; i < 10; i++) {
      final y = (h / 10) * i;
      canvas.drawLine(Offset(0, y), Offset(w, y), plankPaint);
    }

    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    // Outer court boundary
    canvas.drawRect(Rect.fromLTWH(8, 8, w - 16, h - 16), linePaint);

    // Paint / key
    final keyRect = Rect.fromLTWH(w * 0.34, 8, w * 0.32, h * 0.48);
    canvas.drawRect(keyRect, Paint()..color = keyColor);
    canvas.drawRect(keyRect, linePaint);

    // Free throw circle
    canvas.drawCircle(Offset(w * 0.5, 8 + h * 0.48), w * 0.11, linePaint);

    // Three-point arc
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(w * 0.5, 18),
        width: w * 0.78,
        height: h * 1.24,
      ),
      0.16,
      math.pi - 0.32,
      false,
      linePaint,
    );

    // Backboard & rim
    canvas.drawLine(
      Offset(w * 0.44, 18),
      Offset(w * 0.56, 18),
      Paint()
        ..color = lineColor
        ..strokeWidth = 2.2,
    );
    canvas.drawCircle(
      Offset(w * 0.5, 25),
      5.5,
      Paint()
        ..color = rimColor
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _TacticalCourtPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor ||
      oldDelegate.keyColor != keyColor ||
      oldDelegate.rimColor != rimColor;
}

/// Stylized sports editorial prototype player portrait (vector bust + jersey).
///
/// Prototype visual representation for UX-04A; not claimed as final
/// commissioned player illustration.
class HardwoodPlayerPortrait extends StatelessWidget {
  const HardwoodPlayerPortrait({
    super.key,
    required this.identity,
    required this.jerseyNumber,
    required this.style,
    this.size = 56,
  });

  final HardwoodFranchiseIdentity identity;
  final int jerseyNumber;
  final HardwoodPortraitStyle style;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: t.bgElevated,
        borderRadius: BorderRadius.circular(t.radiusControl),
        border: Border.all(color: t.accentPrimary, width: 1.5),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(t.radiusSharp),
        child: CustomPaint(
          painter: _EditorialPortraitPainter(
            identity: identity,
            jerseyNumber: jerseyNumber,
            style: style,
          ),
        ),
      ),
    );
  }
}

class _EditorialPortraitPainter extends CustomPainter {
  const _EditorialPortraitPainter({
    required this.identity,
    required this.jerseyNumber,
    required this.style,
  });

  final HardwoodFranchiseIdentity identity;
  final int jerseyNumber;
  final HardwoodPortraitStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Subtle stadium diagonal slice
    final bgSlice = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.72, 0)
      ..lineTo(w * 0.36, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      bgSlice,
      Paint()..color = identity.primaryColor.withValues(alpha: 0.45),
    );

    final (Color skin, Color hair, bool headband) = switch (style) {
      HardwoodPortraitStyle.playmaker => (
        const Color(0xFF9E6B4B),
        const Color(0xFF1F2937),
        true,
      ),
      HardwoodPortraitStyle.sharpshooter => (
        const Color(0xFFD2A17E),
        const Color(0xFF3F2E21),
        false,
      ),
      HardwoodPortraitStyle.wingDefender => (
        const Color(0xFF6B422B),
        const Color(0xFF111827),
        true,
      ),
      HardwoodPortraitStyle.stretchForward => (
        const Color(0xFFC28E68),
        const Color(0xFF27272A),
        false,
      ),
      HardwoodPortraitStyle.rimProtector => (
        const Color(0xFF56321F),
        const Color(0xFF0F172A),
        false,
      ),
      HardwoodPortraitStyle.sixthMan => (
        const Color(0xFFB57C58),
        const Color(0xFF312E81),
        true,
      ),
    };

    // Shoulders / jersey
    final jersey = Path()
      ..moveTo(w * 0.12, h)
      ..lineTo(w * 0.24, h * 0.68)
      ..lineTo(w * 0.76, h * 0.68)
      ..lineTo(w * 0.88, h)
      ..close();
    canvas.drawPath(jersey, Paint()..color = identity.primaryColor);
    canvas.drawPath(
      jersey,
      Paint()
        ..color = identity.jerseyTrimColor
        ..strokeWidth = 1.4
        ..style = PaintingStyle.stroke,
    );

    // Neck & head
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.63),
        width: w * 0.16,
        height: h * 0.12,
      ),
      Paint()..color = skin,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.41),
        width: w * 0.34,
        height: h * 0.38,
      ),
      Paint()..color = skin,
    );

    // Hair cap
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.35),
        width: w * 0.35,
        height: h * 0.26,
      ),
      math.pi,
      math.pi,
      true,
      Paint()..color = hair,
    );

    if (headband) {
      canvas.drawRect(
        Rect.fromLTWH(w * 0.33, h * 0.32, w * 0.34, h * 0.055),
        Paint()..color = identity.secondaryColor,
      );
    }

    // Jersey number
    final tp = TextPainter(
      text: TextSpan(
        text: '$jerseyNumber',
        style: TextStyle(
          fontFamily: HardwoodTypography.displayFamily,
          color: Colors.white,
          fontSize: w * 0.20,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset((w - tp.width) / 2, h * 0.74));
  }

  @override
  bool shouldRepaint(covariant _EditorialPortraitPainter oldDelegate) =>
      oldDelegate.identity != identity ||
      oldDelegate.jerseyNumber != jerseyNumber ||
      oldDelegate.style != style;
}

/// Representative team jersey graphic with trim, abbreviation, and number.
class HardwoodJerseyGraphic extends StatelessWidget {
  const HardwoodJerseyGraphic({
    super.key,
    required this.identity,
    required this.number,
    this.width = 76,
    this.height = 88,
  });

  final HardwoodFranchiseIdentity identity;
  final int number;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _JerseyPainter(identity: identity, number: number),
            ),
          ),
          Positioned(
            top: height * 0.18,
            child: HardwoodFranchiseLogo(
              identity: identity,
              size: width * 0.20,
              surface: HardwoodLogoSurface.jersey,
            ),
          ),
        ],
      ),
    );
  }
}

class _JerseyPainter extends CustomPainter {
  const _JerseyPainter({required this.identity, required this.number});

  final HardwoodFranchiseIdentity identity;
  final int number;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final body = Path()
      ..moveTo(w * 0.26, h * 0.06)
      ..lineTo(w * 0.38, h * 0.06)
      ..quadraticBezierTo(w * 0.50, h * 0.22, w * 0.62, h * 0.06)
      ..lineTo(w * 0.74, h * 0.06)
      ..quadraticBezierTo(w * 0.72, h * 0.34, w * 0.88, h * 0.38)
      ..lineTo(w * 0.84, h * 0.94)
      ..lineTo(w * 0.16, h * 0.94)
      ..lineTo(w * 0.12, h * 0.38)
      ..quadraticBezierTo(w * 0.28, h * 0.34, w * 0.26, h * 0.06)
      ..close();

    canvas.drawPath(body, Paint()..color = identity.primaryColor);
    canvas.drawPath(
      body,
      Paint()
        ..color = identity.jerseyTrimColor
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke,
    );

    // Side trim stripes
    canvas.drawLine(
      Offset(w * 0.20, h * 0.42),
      Offset(w * 0.19, h * 0.90),
      Paint()
        ..color = identity.secondaryColor
        ..strokeWidth = 3.0,
    );
    canvas.drawLine(
      Offset(w * 0.80, h * 0.42),
      Offset(w * 0.81, h * 0.90),
      Paint()
        ..color = identity.secondaryColor
        ..strokeWidth = 3.0,
    );

    final abbrPainter = TextPainter(
      text: TextSpan(
        text: identity.abbreviation,
        style: TextStyle(
          fontFamily: HardwoodTypography.displayFamily,
          color: identity.jerseyTrimColor,
          fontSize: w * 0.135,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    abbrPainter.paint(canvas, Offset((w - abbrPainter.width) / 2, h * 0.39));

    final numPainter = TextPainter(
      text: TextSpan(
        text: '$number',
        style: TextStyle(
          fontFamily: HardwoodTypography.displayFamily,
          color: Colors.white,
          fontSize: w * 0.33,
          fontWeight: FontWeight.w800,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    numPainter.paint(canvas, Offset((w - numPainter.width) / 2, h * 0.54));
  }

  @override
  bool shouldRepaint(covariant _JerseyPainter oldDelegate) =>
      oldDelegate.identity != identity || oldDelegate.number != number;
}

/// Custom-drawn 2px-stroke geometric vector navigation icons for the four
/// primary Hardwood destinations (`Home`, `My Team`, `Market`, `League`).
class HardwoodNavIcon extends StatelessWidget {
  const HardwoodNavIcon({
    super.key,
    required this.destination,
    required this.color,
    this.size = 20,
  });

  final HardwoodNavDestination destination;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _NavIconPainter(destination: destination, color: color),
      ),
    );
  }
}

class _NavIconPainter extends CustomPainter {
  const _NavIconPainter({required this.destination, required this.color});

  final HardwoodNavDestination destination;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    switch (destination) {
      case HardwoodNavDestination.home:
        // Half-court & arena roof
        canvas.drawRect(
          Rect.fromLTWH(w * 0.12, h * 0.18, w * 0.76, h * 0.64),
          paint,
        );
        canvas.drawLine(
          Offset(w * 0.5, h * 0.18),
          Offset(w * 0.5, h * 0.82),
          paint,
        );
        canvas.drawCircle(Offset(w * 0.5, h * 0.5), w * 0.14, paint);
      case HardwoodNavDestination.myTeam:
        // Jersey / roster silhouette
        final jersey = Path()
          ..moveTo(w * 0.25, h * 0.14)
          ..lineTo(w * 0.40, h * 0.14)
          ..quadraticBezierTo(w * 0.50, h * 0.26, w * 0.60, h * 0.14)
          ..lineTo(w * 0.75, h * 0.14)
          ..lineTo(w * 0.84, h * 0.42)
          ..lineTo(w * 0.76, h * 0.86)
          ..lineTo(w * 0.24, h * 0.86)
          ..lineTo(w * 0.16, h * 0.42)
          ..close();
        canvas.drawPath(jersey, paint);
      case HardwoodNavDestination.market:
        // Two-way trade/contract exchange arrows
        canvas.drawLine(
          Offset(w * 0.16, h * 0.34),
          Offset(w * 0.82, h * 0.34),
          paint,
        );
        canvas.drawLine(
          Offset(w * 0.66, h * 0.20),
          Offset(w * 0.82, h * 0.34),
          paint,
        );
        canvas.drawLine(
          Offset(w * 0.66, h * 0.48),
          Offset(w * 0.82, h * 0.34),
          paint,
        );
        canvas.drawLine(
          Offset(w * 0.84, h * 0.66),
          Offset(w * 0.18, h * 0.66),
          paint,
        );
        canvas.drawLine(
          Offset(w * 0.34, h * 0.52),
          Offset(w * 0.18, h * 0.66),
          paint,
        );
        canvas.drawLine(
          Offset(w * 0.34, h * 0.80),
          Offset(w * 0.18, h * 0.66),
          paint,
        );
      case HardwoodNavDestination.league:
        // Championship trophy / standings podium
        final cup = Path()
          ..moveTo(w * 0.26, h * 0.16)
          ..lineTo(w * 0.74, h * 0.16)
          ..lineTo(w * 0.68, h * 0.48)
          ..quadraticBezierTo(w * 0.50, h * 0.64, w * 0.32, h * 0.48)
          ..close();
        canvas.drawPath(cup, paint);
        canvas.drawLine(
          Offset(w * 0.5, h * 0.56),
          Offset(w * 0.5, h * 0.80),
          paint,
        );
        canvas.drawLine(
          Offset(w * 0.32, h * 0.82),
          Offset(w * 0.68, h * 0.82),
          paint,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _NavIconPainter oldDelegate) =>
      oldDelegate.destination != destination || oldDelegate.color != color;
}

/// Reusable neutral basketball-player headshot placeholder (UX-05 Alt B).
///
/// Uses restrained franchise-color collar/backdrop accents when [identity] is
/// provided (rostered player), and a neutral slate/ivory appearance when
/// [identity] is null (free agents and unsigned prospects). Designed as a
/// replaceable slot so future portraits can drop in without layout changes.
class HardwoodPlayerHeadshot extends StatelessWidget {
  const HardwoodPlayerHeadshot({
    super.key,
    this.identity,
    this.size = 36,
    this.lightSurface = false,
  });

  final HardwoodFranchiseIdentity? identity;
  final double size;
  final bool lightSurface;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _PlayerHeadshotPainter(
            accentColor: identity?.primaryColor,
            lightSurface: lightSurface,
          ),
        ),
      ),
    );
  }
}

class _PlayerHeadshotPainter extends CustomPainter {
  const _PlayerHeadshotPainter({
    required this.accentColor,
    required this.lightSurface,
  });

  final Color? accentColor;
  final bool lightSurface;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(w * 0.22));
    final accent = accentColor;

    final bg = accent == null
        ? (lightSurface ? const Color(0xFFE5E9F0) : const Color(0xFF1A2233))
        : (lightSurface
              ? Color.lerp(const Color(0xFFE8EDF5), accent, 0.14)!
              : Color.lerp(const Color(0xFF141C2B), accent, 0.16)!);
    canvas.drawRRect(rrect, Paint()..color = bg);

    canvas.save();
    canvas.clipRRect(rrect);

    final arcPaint = Paint()
      ..color = (lightSurface ? Colors.black : Colors.white).withValues(
        alpha: 0.08,
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.04).clamp(1.0, 2.5);
    canvas.drawCircle(Offset(w * 0.5, h * 0.96), w * 0.56, arcPaint);

    final fg = lightSurface ? const Color(0xFF39465E) : const Color(0xFF9AA7BD);
    final fgPaint = Paint()..color = fg;

    canvas.drawCircle(Offset(w * 0.5, h * 0.34), w * 0.19, fgPaint);

    final torso = Path()
      ..moveTo(w * 0.14, h * 1.02)
      ..quadraticBezierTo(w * 0.18, h * 0.62, w * 0.36, h * 0.58)
      ..lineTo(w * 0.42, h * 0.66)
      ..quadraticBezierTo(w * 0.50, h * 0.72, w * 0.58, h * 0.66)
      ..lineTo(w * 0.64, h * 0.58)
      ..quadraticBezierTo(w * 0.82, h * 0.62, w * 0.86, h * 1.02)
      ..close();
    canvas.drawPath(torso, fgPaint);

    if (accent != null) {
      final collar = Path()
        ..moveTo(w * 0.36, h * 0.58)
        ..lineTo(w * 0.42, h * 0.66)
        ..quadraticBezierTo(w * 0.50, h * 0.73, w * 0.58, h * 0.66)
        ..lineTo(w * 0.64, h * 0.58);
      canvas.drawPath(
        collar,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = (w * 0.075).clamp(1.5, 4.0),
      );
    }

    canvas.restore();

    final borderColor = accent != null
        ? accent.withValues(alpha: lightSurface ? 0.55 : 0.45)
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
  bool shouldRepaint(covariant _PlayerHeadshotPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor ||
      oldDelegate.lightSurface != lightSurface;
}
