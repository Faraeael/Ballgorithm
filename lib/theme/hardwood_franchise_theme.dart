import 'package:flutter/material.dart';
import 'package:simulation_core/simulation_core.dart';

/// Emblem archetype used by procedural franchise crests in UX-04A.
enum HardwoodCrestKind { comet, forge, shield }

/// Authoritative visual identity for a Ballgorithm franchise.
///
/// Reuses [TeamSeed.id], [TeamSeed.name], and [TeamSeed.abbreviation] from
/// `simulation_core` while layering team-specific presentation accents.
@immutable
class HardwoodFranchiseIdentity {
  const HardwoodFranchiseIdentity({
    required this.teamId,
    required this.name,
    required this.shortName,
    required this.abbreviation,
    required this.primaryColor,
    required this.secondaryColor,
    required this.matchupSurface,
    required this.jerseyTrimColor,
    required this.crestKind,
  });

  final String teamId;
  final String name;
  final String shortName;
  final String abbreviation;
  final Color primaryColor;
  final Color secondaryColor;
  final Color matchupSurface;
  final Color jerseyTrimColor;
  final HardwoodCrestKind crestKind;
}

/// Curated franchise identity catalog aligned to [teamCatalog] in `simulation_core`.
abstract final class HardwoodFranchiseCatalog {
  static const HardwoodFranchiseIdentity auroraComets =
      HardwoodFranchiseIdentity(
        teamId: 'team-1',
        name: 'Aurora Comets',
        shortName: 'COMETS',
        abbreviation: 'AUR',
        primaryColor: Color(0xFF102A54),
        secondaryColor: Color(0xFF38BDF8),
        matchupSurface: Color(0xFF162238),
        jerseyTrimColor: Color(0xFFF5A623),
        crestKind: HardwoodCrestKind.comet,
      );

  static const HardwoodFranchiseIdentity ironvaleForge =
      HardwoodFranchiseIdentity(
        teamId: 'team-2',
        name: 'Ironvale Forge',
        shortName: 'FORGE',
        abbreviation: 'IRV',
        primaryColor: Color(0xFF3B151B),
        secondaryColor: Color(0xFFEF4444),
        matchupSurface: Color(0xFF231419),
        jerseyTrimColor: Color(0xFFFCA5A5),
        crestKind: HardwoodCrestKind.forge,
      );

  static const Map<
    String,
    (Color primary, Color secondary, Color trim, Color surface)
  >
  _canonicalPalettes = <String, (Color, Color, Color, Color)>{
    'team-1': (
      Color(0xFF102A54),
      Color(0xFF38BDF8),
      Color(0xFFF5A623),
      Color(0xFF162238),
    ),
    'team-2': (
      Color(0xFF3B151B),
      Color(0xFFEF4444),
      Color(0xFFCBD5E1),
      Color(0xFF231419),
    ),
    'team-3': (
      Color(0xFF0B3B49),
      Color(0xFF2DD4BF),
      Color(0xFFF8FAFC),
      Color(0xFF10262B),
    ),
    'team-4': (
      Color(0xFF7C2D12),
      Color(0xFFF97316),
      Color(0xFFFEF3C7),
      Color(0xFF2B140C),
    ),
    'team-5': (
      Color(0xFF0F172A),
      Color(0xFF38BDF8),
      Color(0xFFE2E8F0),
      Color(0xFF151E2E),
    ),
    'team-6': (
      Color(0xFF1E293B),
      Color(0xFF94A3B8),
      Color(0xFFFBBF24),
      Color(0xFF1A2230),
    ),
    'team-7': (
      Color(0xFF064E3B),
      Color(0xFF34D399),
      Color(0xFFFDE68A),
      Color(0xFF0C261F),
    ),
    'team-8': (
      Color(0xFF27120B),
      Color(0xFFF97316),
      Color(0xFFFACC15),
      Color(0xFF24130D),
    ),
    'team-9': (
      Color(0xFF064E3B),
      Color(0xFF10B981),
      Color(0xFFF8FAFC),
      Color(0xFF0D261F),
    ),
    'team-10': (
      Color(0xFF1E3A8A),
      Color(0xFF60A5FA),
      Color(0xFFCBD5E1),
      Color(0xFF162447),
    ),
    'team-11': (
      Color(0xFF1E1B4B),
      Color(0xFFA78BFA),
      Color(0xFFF8FAFC),
      Color(0xFF1B1838),
    ),
    'team-12': (
      Color(0xFF1F2937),
      Color(0xFF4ADE80),
      Color(0xFFE5E7EB),
      Color(0xFF18222B),
    ),
    'team-13': (
      Color(0xFF0C2D48),
      Color(0xFF38BDF8),
      Color(0xFFF59E0B),
      Color(0xFF112336),
    ),
    'team-14': (
      Color(0xFF78350F),
      Color(0xFFF59E0B),
      Color(0xFFFEF08A),
      Color(0xFF29170B),
    ),
    'team-15': (
      Color(0xFF14532D),
      Color(0xFF86EFAC),
      Color(0xFFFBBF24),
      Color(0xFF12291B),
    ),
    'team-16': (
      Color(0xFF7C2D12),
      Color(0xFFFB923C),
      Color(0xFFF8FAFC),
      Color(0xFF2B140C),
    ),
    'team-17': (
      Color(0xFF334155),
      Color(0xFF94A3B8),
      Color(0xFF38BDF8),
      Color(0xFF1D2633),
    ),
    'team-18': (
      Color(0xFF312E81),
      Color(0xFF818CF8),
      Color(0xFFF8FAFC),
      Color(0xFF1E1C42),
    ),
    'team-19': (
      Color(0xFF3B0764),
      Color(0xFFF5A623),
      Color(0xFFF3E8FF),
      Color(0xFF260D3B),
    ),
    'team-20': (
      Color(0xFF0F172A),
      Color(0xFF0EA5E9),
      Color(0xFFF8FAFC),
      Color(0xFF132033),
    ),
    'team-21': (
      Color(0xFF14532D),
      Color(0xFFEF4444),
      Color(0xFFD9F99D),
      Color(0xFF14291C),
    ),
    'team-22': (
      Color(0xFF450A0A),
      Color(0xFFEF4444),
      Color(0xFFF59E0B),
      Color(0xFF290E0E),
    ),
    'team-23': (
      Color(0xFF14532D),
      Color(0xFFA3E635),
      Color(0xFFF8FAFC),
      Color(0xFF13291B),
    ),
    'team-24': (
      Color(0xFF0C4A6E),
      Color(0xFF7DD3FC),
      Color(0xFFFFFFFF),
      Color(0xFF102A3D),
    ),
    'team-25': (
      Color(0xFF1E293B),
      Color(0xFFF5A623),
      Color(0xFFE2E8F0),
      Color(0xFF1A2230),
    ),
    'team-26': (
      Color(0xFF090D16),
      Color(0xFF6366F1),
      Color(0xFFCBD5E1),
      Color(0xFF151829),
    ),
    'team-27': (
      Color(0xFF0F172A),
      Color(0xFF06B6D4),
      Color(0xFF94A3B8),
      Color(0xFF132230),
    ),
    'team-28': (
      Color(0xFF450A0A),
      Color(0xFFF97316),
      Color(0xFFF8FAFC),
      Color(0xFF29100E),
    ),
    'team-29': (
      Color(0xFF1E1B4B),
      Color(0xFF38BDF8),
      Color(0xFFFDE047),
      Color(0xFF181A3D),
    ),
    'team-30': (
      Color(0xFF1E293B),
      Color(0xFFD97706),
      Color(0xFFF8FAFC),
      Color(0xFF1D222B),
    ),
  };

  static HardwoodFranchiseIdentity forTeamId(
    String teamId, {
    String? fallbackName,
    String? fallbackAbbreviation,
  }) {
    if (teamId == auroraComets.teamId) return auroraComets;
    if (teamId == ironvaleForge.teamId) return ironvaleForge;

    final seed = teamCatalog.cast<TeamSeed?>().firstWhere(
      (entry) => entry?.id == teamId,
      orElse: () => null,
    );
    final resolvedName = seed?.name ?? fallbackName ?? 'Ballgorithm Franchise';
    final resolvedAbbr =
        seed?.abbreviation ??
        fallbackAbbreviation ??
        (resolvedName.length >= 3
            ? resolvedName.substring(0, 3).toUpperCase()
            : resolvedName.toUpperCase());
    final palette =
        _canonicalPalettes[teamId] ??
        (
          const Color(0xFF102A54),
          const Color(0xFF38BDF8),
          const Color(0xFFF5A623),
          const Color(0xFF162238),
        );
    final words = resolvedName.split(' ');

    return HardwoodFranchiseIdentity(
      teamId: teamId,
      name: resolvedName,
      shortName: (words.isEmpty ? resolvedAbbr : words.last).toUpperCase(),
      abbreviation: resolvedAbbr,
      primaryColor: palette.$1,
      secondaryColor: palette.$2,
      matchupSurface: palette.$4,
      jerseyTrimColor: palette.$3,
      crestKind: HardwoodCrestKind.shield,
    );
  }
}

/// Active franchise presentation extension mounted alongside [HardwoodCommandTokens].
@immutable
class HardwoodFranchiseTheme extends ThemeExtension<HardwoodFranchiseTheme> {
  const HardwoodFranchiseTheme({required this.identity});

  final HardwoodFranchiseIdentity identity;

  static const HardwoodFranchiseTheme defaultTheme = HardwoodFranchiseTheme(
    identity: HardwoodFranchiseCatalog.auroraComets,
  );

  static HardwoodFranchiseTheme of(BuildContext context) {
    return Theme.of(context).extension<HardwoodFranchiseTheme>() ??
        defaultTheme;
  }

  @override
  HardwoodFranchiseTheme copyWith({HardwoodFranchiseIdentity? identity}) {
    return HardwoodFranchiseTheme(identity: identity ?? this.identity);
  }

  @override
  HardwoodFranchiseTheme lerp(
    ThemeExtension<HardwoodFranchiseTheme>? other,
    double t,
  ) {
    if (other is! HardwoodFranchiseTheme) return this;
    return t < 0.5 ? this : other;
  }
}

extension HardwoodFranchiseThemeX on BuildContext {
  HardwoodFranchiseTheme get franchiseTheme => HardwoodFranchiseTheme.of(this);
}
