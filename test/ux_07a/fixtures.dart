import 'package:simulation_core/simulation_core.dart';

import 'package:basketball_manager/theme/hardwood_franchise_theme.dart';

/// Target-mode visuals only. None of these values represent saved gameplay state.
final class Ux07aPlayerFixture {
  const Ux07aPlayerFixture({
    required this.id,
    required this.name,
    required this.position,
    required this.age,
    required this.overall,
    required this.attributes,
    required this.potentialGrade,
    required this.archetype,
    required this.askingSalary,
    required this.requestedYears,
    required this.interest,
    required this.previousFranchise,
    required this.games,
    required this.points,
  });

  final String id;
  final String name;
  final Position position;
  final int age;
  final int overall;
  final List<int> attributes;
  final String potentialGrade;
  final String archetype;
  final int askingSalary;
  final int requestedYears;
  final String interest;
  final HardwoodFranchiseIdentity? previousFranchise;
  final int games;
  final double points;

  bool get twoWayEligible => overall < 65 && age < 27;
}

enum Ux07aResult { available, signed, declined, signedElsewhere, unavailable }

enum Ux07aMarketView { cards, list }

enum Ux07aSort { overall, age, salary, name, position }

enum Ux07aPage {
  market,
  shortlist,
  profile,
  negotiation,
  offers,
  results,
  finalMarket,
  completion,
  careerHome,
}

/// Provisional or applied advanced market filters (position and search live
/// outside this object).
final class Ux07aFilters {
  const Ux07aFilters({
    this.affordableOnly = false,
    this.shortlistedOnly = false,
    this.twoWayOnly = false,
    this.overallMin = defaultOverallMin,
    this.overallMax = defaultOverallMax,
    this.ageMin = defaultAgeMin,
    this.ageMax = defaultAgeMax,
    this.salaryMin = defaultSalaryMin,
    this.salaryMax = defaultSalaryMax,
  });

  static const defaultOverallMin = 50;
  static const defaultOverallMax = 99;
  static const defaultAgeMin = 19;
  static const defaultAgeMax = 40;
  static const defaultSalaryMin = 0;
  static const defaultSalaryMax = 8000;

  final bool affordableOnly;
  final bool shortlistedOnly;
  final bool twoWayOnly;
  final int overallMin;
  final int overallMax;
  final int ageMin;
  final int ageMax;
  final int salaryMin;
  final int salaryMax;

  bool get overallActive =>
      overallMin != defaultOverallMin || overallMax != defaultOverallMax;
  bool get ageActive => ageMin != defaultAgeMin || ageMax != defaultAgeMax;
  bool get salaryActive =>
      salaryMin != defaultSalaryMin || salaryMax != defaultSalaryMax;

  /// One count per active filter group, not per slider handle.
  int get activeCount =>
      (affordableOnly ? 1 : 0) +
      (shortlistedOnly ? 1 : 0) +
      (twoWayOnly ? 1 : 0) +
      (overallActive ? 1 : 0) +
      (ageActive ? 1 : 0) +
      (salaryActive ? 1 : 0);

  Ux07aFilters copyWith({
    bool? affordableOnly,
    bool? shortlistedOnly,
    bool? twoWayOnly,
    int? overallMin,
    int? overallMax,
    int? ageMin,
    int? ageMax,
    int? salaryMin,
    int? salaryMax,
  }) => Ux07aFilters(
    affordableOnly: affordableOnly ?? this.affordableOnly,
    shortlistedOnly: shortlistedOnly ?? this.shortlistedOnly,
    twoWayOnly: twoWayOnly ?? this.twoWayOnly,
    overallMin: overallMin ?? this.overallMin,
    overallMax: overallMax ?? this.overallMax,
    ageMin: ageMin ?? this.ageMin,
    ageMax: ageMax ?? this.ageMax,
    salaryMin: salaryMin ?? this.salaryMin,
    salaryMax: salaryMax ?? this.salaryMax,
  );
}

final class Ux07aOfferFixture {
  const Ux07aOfferFixture({
    required this.playerId,
    required this.firstYearSalary,
    required this.years,
  });

  final String playerId;
  final int firstYearSalary;
  final int years;

  List<int> get schedule =>
      FinancialRules.standardSchedule(firstYearSalary, years);
  int get totalValue => schedule.fold(0, (sum, amount) => sum + amount);
}

/// One resolved market row: either a human-franchise offer outcome or a
/// league-wide signing. Terms come from the offer or the signing fixture.
final class Ux07aResultRow {
  const Ux07aResultRow({
    required this.player,
    required this.result,
    required this.round,
    required this.ours,
    required this.salary,
    required this.years,
    this.destination,
  });

  final Ux07aPlayerFixture player;
  final Ux07aResult result;
  final int round;

  /// True when the row reports the managed franchise's offer.
  final bool ours;
  final int salary;
  final int years;
  final HardwoodFranchiseIdentity? destination;

  int get totalValue => FinancialRules.standardSchedule(
    salary,
    years,
  ).fold(0, (sum, amount) => sum + amount);
}

abstract final class Ux07aFixtures {
  /// Starting capacity before any market activity. Payroll is derived from it.
  static const startingCapRoom = 18_500;
  static const startingCash = 24_000;
  static const startingRoster = 12;

  /// Representative players first; the long name is a deliberate stress case.
  static const _names = <String>[
    'Avery Knox',
    'Devon Hale',
    'Marcus Rowan',
    'Isaiah Mercer',
    'Jordan Vale',
    'Ellis Grant',
    'Noah Benton',
    'Cameron Price',
    'Malik Rivers',
    'Theo Caldwell',
    'Rylan Brooks',
    'Jalen Cross',
    'Theodore Montgomery North',
  ];
  static const _firstNames = <String>[
    'Andre',
    'Caleb',
    'Darius',
    'Elijah',
    'Gabriel',
    'Hakeem',
    'Julian',
    'Kareem',
    'Leo',
    'Micah',
    'Nolan',
    'Omar',
  ];
  static const _lastNames = <String>[
    'Abbott',
    'Carver',
    'Dawson',
    'Ellison',
    'Fontaine',
    'Garrett',
    'Hollis',
    'Ibarra',
    'Jennings',
    'Kessler',
    'Lawson',
  ];

  /// Deterministic, collision-free names; no numeric suffixes.
  static String _nameAt(int i) {
    if (i < _names.length) return _names[i];
    final combo = (i * 13) % (_firstNames.length * _lastNames.length);
    return '${_firstNames[combo % _firstNames.length]} '
        '${_lastNames[combo ~/ _firstNames.length]}';
  }

  static const _interest = ['Strong', 'Interested', 'Neutral', 'Limited'];

  static List<Ux07aPlayerFixture> players({
    required HardwoodFranchiseIdentity formerFranchise,
    required List<HardwoodFranchiseIdentity> destinations,
  }) {
    final others = [
      for (final franchise in destinations)
        if (franchise.teamId != formerFranchise.teamId) franchise,
    ];
    return List.unmodifiable([
      for (var i = 0; i < 90; i++)
        Ux07aPlayerFixture(
          id: 'ux07a-player-${i + 1}',
          name: _nameAt(i),
          position: Position.values[i % Position.values.length],
          age: 20 + (i % 17),
          overall: 58 + ((i * 11) % 35),
          attributes: List.unmodifiable([
            for (var attribute = 0; attribute < 12; attribute++)
              42 + ((i * 7 + attribute * 9) % 53),
          ]),
          potentialGrade: const ['A-', 'B+', 'B', 'C+', 'A', 'B-'][i % 6],
          archetype: const [
            'Two-Way Guard',
            'Floor General',
            'Movement Shooter',
            'Rim Protector',
            'Stretch Forward',
            'Scoring Wing',
          ][i % 6],
          askingSalary: 400 + ((i * 379) % 7_201),
          requestedYears: 1 + (i % 4),
          interest: _interest[i % 4],
          // Fixture-only: gives most players a distinct franchise accent.
          previousFranchise: i % 5 == 4
              ? null
              : others.isEmpty
              ? null
              : others[(i * 7 + 3) % others.length],
          games: i % 4 == 0 ? 68 - (i % 21) : 0,
          points: 6.4 + (i % 160) / 10,
        ),
    ]);
  }

  /// Offers the managed franchise has staged before round 1 resolves.
  static List<Ux07aOfferFixture> pendingOffers() => const [
    Ux07aOfferFixture(
      playerId: 'ux07a-player-2',
      firstYearSalary: 5_400,
      years: 3,
    ),
    Ux07aOfferFixture(
      playerId: 'ux07a-player-3',
      firstYearSalary: 4_200,
      years: 2,
    ),
    Ux07aOfferFixture(
      playerId: 'ux07a-player-4',
      firstYearSalary: 3_000,
      years: 1,
    ),
  ];

  /// Deterministic fixture outcomes for the managed franchise's offers.
  /// Any other offered player declines. These are not engine behavior.
  static Ux07aResult outcomeFor(String playerId, int round) {
    const round1 = {
      'ux07a-player-2': Ux07aResult.signed,
      'ux07a-player-3': Ux07aResult.declined,
      'ux07a-player-4': Ux07aResult.signedElsewhere,
    };
    const round2 = {'ux07a-player-10': Ux07aResult.signed};
    return (round == 1 ? round1 : round2)[playerId] ?? Ux07aResult.declined;
  }

  /// League-wide signings by other franchises, by round (player index, team
  /// offset into the destination list).
  static const leagueSignings = <int, List<(int, int)>>{
    1: [(5, 4), (6, 9), (7, 13), (8, 2)],
    2: [(10, 6), (11, 11), (12, 15)],
  };
}
