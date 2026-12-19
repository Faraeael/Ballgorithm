import 'package:flutter/material.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/free_agents_screen.dart';
import 'package:basketball_manager/features/career/widgets/hardwood_artwork.dart';
import 'package:basketball_manager/features/career/widgets/hardwood_components.dart';
import 'package:basketball_manager/features/career/widgets/hardwood_editorial_components.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'fixtures.dart';

String _durationLabel(int years) => '$years ${years == 1 ? 'year' : 'years'}';

const _attributeNames = <String>[
  'Inside scoring',
  'Midrange',
  'Three-point',
  'Free throw',
  'Passing',
  'Ball handling',
  'Perimeter defense',
  'Interior defense',
  'Rebounding',
  'Athleticism',
  'Stamina',
  'Basketball IQ',
];

/// Sports-condensed text style from existing bundled Barlow Condensed and
/// token colors. Test-only convenience; production typography is unchanged.
TextStyle _cond(
  BuildContext context,
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w800,
  double? height = 1.0,
  double letterSpacing = 0.3,
}) => TextStyle(
  fontFamily: HardwoodTypography.displayFamily,
  fontSize: size,
  fontWeight: weight,
  color: color ?? context.tokens.textPrimary,
  height: height,
  letterSpacing: letterSpacing,
  fontFeatures: HardwoodTypography.tabularFeatures,
);

/// Provisional advanced filters. Nothing reaches the session until Apply.
class _Ux07aFilterSheet extends StatefulWidget {
  const _Ux07aFilterSheet({required this.session});

  final Ux07aPrototypeSession session;

  @override
  State<_Ux07aFilterSheet> createState() => _Ux07aFilterSheetState();
}

class _Ux07aFilterSheetState extends State<_Ux07aFilterSheet> {
  late Ux07aFilters _draft = widget.session.filters;

  Ux07aPrototypeSession get s => widget.session;

  Widget _toggle(
    BuildContext context, {
    required Key key,
    required String label,
    required String detail,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final t = context.tokens;
    return Semantics(
      toggled: value,
      button: true,
      label: label,
      excludeSemantics: true,
      child: AppPressable(
        key: key,
        minHeight: 56,
        borderRadius: BorderRadius.circular(t.radiusControl),
        onPressed: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: _cond(context, 18)),
                    Text(
                      detail,
                      style: TextStyle(color: t.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                value ? Icons.check_box : Icons.check_box_outline_blank,
                color: value ? t.accentSecondary : t.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _range(
    BuildContext context, {
    required Key key,
    required String label,
    required String value,
    required double min,
    required double max,
    required RangeValues values,
    required int divisions,
    required ValueChanged<RangeValues> onChanged,
  }) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: _cond(context, 18))),
            Text(value, style: _cond(context, 18, color: t.accentSecondary)),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: t.accentSecondary,
            inactiveTrackColor: t.borderSubtle,
            thumbColor: t.accentSecondary,
            overlayColor: t.accentSecondary.withValues(alpha: 0.12),
            rangeThumbShape: const RoundRangeSliderThumbShape(
              enabledThumbRadius: 11,
            ),
          ),
          child: RangeSlider(
            key: key,
            min: min,
            max: max,
            divisions: divisions,
            values: values,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final f = _draft;
    final count = s.countFor(f);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        key: const ValueKey('ux07a-filter-sheet'),
        color: t.bgElevated,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
              child: Row(
                children: [
                  Expanded(child: Text('FILTERS', style: _cond(context, 22))),
                  IconButton(
                    key: const ValueKey('ux07a-filters-close'),
                    tooltip: 'Close without applying',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                key: const ValueKey('ux07a-filter-scroll'),
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Position and search stay as they are.',
                      style: TextStyle(color: t.textSecondary, fontSize: 12),
                    ),
                    const SizedBox(height: 6),
                    _toggle(
                      context,
                      key: const ValueKey('ux07a-filter-affordable'),
                      label: 'Ask fits cap room',
                      detail:
                          'First-year ask within ${formatMoneyAmount(s.capRoomAfterOffers)} CU after offers',
                      value: f.affordableOnly,
                      onChanged: (v) => setState(
                        () => _draft = f.copyWith(affordableOnly: v),
                      ),
                    ),
                    _toggle(
                      context,
                      key: const ValueKey('ux07a-filter-shortlisted'),
                      label: 'Shortlisted only',
                      detail: '${s.shortlist.length} on your shortlist',
                      value: f.shortlistedOnly,
                      onChanged: (v) => setState(
                        () => _draft = f.copyWith(shortlistedOnly: v),
                      ),
                    ),
                    _toggle(
                      context,
                      key: const ValueKey('ux07a-filter-two-way'),
                      label: 'Two-way eligible',
                      detail: 'Under 65 OVR and under 27',
                      value: f.twoWayOnly,
                      onChanged: (v) =>
                          setState(() => _draft = f.copyWith(twoWayOnly: v)),
                    ),
                    const SizedBox(height: 6),
                    _range(
                      context,
                      key: const ValueKey('ux07a-filter-overall'),
                      label: 'Overall',
                      value: '${f.overallMin}–${f.overallMax}',
                      min: Ux07aFilters.defaultOverallMin.toDouble(),
                      max: Ux07aFilters.defaultOverallMax.toDouble(),
                      divisions:
                          Ux07aFilters.defaultOverallMax -
                          Ux07aFilters.defaultOverallMin,
                      values: RangeValues(
                        f.overallMin.toDouble(),
                        f.overallMax.toDouble(),
                      ),
                      onChanged: (v) => setState(
                        () => _draft = f.copyWith(
                          overallMin: v.start.round(),
                          overallMax: v.end.round(),
                        ),
                      ),
                    ),
                    _range(
                      context,
                      key: const ValueKey('ux07a-filter-age'),
                      label: 'Age',
                      value: '${f.ageMin}–${f.ageMax}',
                      min: Ux07aFilters.defaultAgeMin.toDouble(),
                      max: Ux07aFilters.defaultAgeMax.toDouble(),
                      divisions:
                          Ux07aFilters.defaultAgeMax -
                          Ux07aFilters.defaultAgeMin,
                      values: RangeValues(
                        f.ageMin.toDouble(),
                        f.ageMax.toDouble(),
                      ),
                      onChanged: (v) => setState(
                        () => _draft = f.copyWith(
                          ageMin: v.start.round(),
                          ageMax: v.end.round(),
                        ),
                      ),
                    ),
                    _range(
                      context,
                      key: const ValueKey('ux07a-filter-salary'),
                      label: 'Asking salary (CU/yr)',
                      value:
                          '${formatMoneyAmount(f.salaryMin)}–${formatMoneyAmount(f.salaryMax)}',
                      min: Ux07aFilters.defaultSalaryMin.toDouble(),
                      max: Ux07aFilters.defaultSalaryMax.toDouble(),
                      divisions: 80,
                      values: RangeValues(
                        f.salaryMin.toDouble(),
                        f.salaryMax.toDouble(),
                      ),
                      onChanged: (v) => setState(
                        () => _draft = f.copyWith(
                          salaryMin: (v.start / 100).round() * 100,
                          salaryMax: (v.end / 100).round() * 100,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: t.hairlineDivider)),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: HardwoodSecondaryButton(
                        key: const ValueKey('ux07a-filters-reset'),
                        label: 'Reset',
                        onPressed: () =>
                            setState(() => _draft = const Ux07aFilters()),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: HardwoodPrimaryCta(
                        key: const ValueKey('ux07a-filters-apply'),
                        label: 'Apply Filters · $count',
                        onPressed: () => Navigator.of(context).pop(_draft),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class Ux07aPrototypeSession extends ChangeNotifier {
  Ux07aPrototypeSession({
    required this.franchise,
    required this.franchises,
    List<Ux07aPlayerFixture>? playersOverride,
  }) : players =
           playersOverride ??
           Ux07aFixtures.players(
             formerFranchise: franchise,
             destinations: franchises,
           ),
       offers = List.of(Ux07aFixtures.pendingOffers());

  final HardwoodFranchiseIdentity franchise;
  final List<HardwoodFranchiseIdentity> franchises;
  final List<Ux07aPlayerFixture> players;
  final List<Ux07aOfferFixture> offers;
  final List<Ux07aOfferFixture> confirmed = <Ux07aOfferFixture>[];
  final Map<int, List<Ux07aResultRow>> resultRows =
      <int, List<Ux07aResultRow>>{};
  final Set<String> shortlist = <String>{};
  String query = '';
  Position? positionFilter;
  Ux07aFilters filters = const Ux07aFilters();
  Ux07aSort sort = Ux07aSort.overall;
  bool sortAscending = false;
  Ux07aMarketView view = Ux07aMarketView.cards;
  String selectedPlayerId = 'ux07a-player-4';
  String? editingPlayerId;
  int salary = 5_400;
  int years = 3;
  RosterCategory category = RosterCategory.standard;
  int round = 1;
  int resolvedRounds = 0;
  int resultsRound = 1;
  double marketOffset = 0;

  /// Test-only roster delta (for the roster-full state).
  int rosterAdjustment = 0;
  int twoWayCount = 0;
  bool completed = false;
  String resultFilter = 'Your Results';
  String resultFranchiseName = 'All franchises';
  String careerHomeStage = 'Not started';
  int textScalePercent = 100;

  static Ux07aPrototypeSession fromCareer(GmCareer career) {
    final identities = [
      for (final team in career.league.teams)
        HardwoodFranchiseCatalog.forTeamId(
          team.id.value,
          fallbackName: team.name,
          fallbackAbbreviation: team.abbreviation,
        ),
    ];
    return Ux07aPrototypeSession(
      franchise: HardwoodFranchiseCatalog.forTeamId(
        career.userFranchiseId.value,
        fallbackName: career.userTeam.name,
        fallbackAbbreviation: career.userTeam.abbreviation,
      ),
      franchises: List.unmodifiable(identities),
    );
  }

  Ux07aPlayerFixture playerById(String id) =>
      players.firstWhere((player) => player.id == id);

  Ux07aPlayerFixture get selectedPlayer => players.firstWhere(
    (player) => player.id == selectedPlayerId,
    orElse: () => players.first,
  );

  // Finance: every figure is derived from the starting position, confirmed
  // signings and pending offers. Nothing here is stored twice.
  int get confirmedAnnual =>
      confirmed.fold(0, (sum, offer) => sum + offer.firstYearSalary);
  int get availableCapRoom => Ux07aFixtures.startingCapRoom - confirmedAnnual;
  int get confirmedPayroll => FinancialRules.salaryCap - availableCapRoom;
  int get projectedCash => Ux07aFixtures.startingCash - confirmedAnnual;
  int get rosterCount =>
      Ux07aFixtures.startingRoster + confirmed.length + rosterAdjustment;
  int get pendingCapReserve =>
      offers.fold(0, (sum, offer) => sum + offer.firstYearSalary);
  int get capRoomAfterOffers => availableCapRoom - pendingCapReserve;
  int get cashAfterOffers => projectedCash - pendingCapReserve;
  int get _otherReserve => offers
      .where((offer) => offer.playerId != selectedPlayerId)
      .fold(0, (sum, offer) => sum + offer.firstYearSalary);
  int get capRoomAfterOtherOffers => availableCapRoom - _otherReserve;
  int get cashAfterOtherOffers => projectedCash - _otherReserve;
  int get standardNeeded =>
      (FinancialRules.minimumStandardRoster - rosterCount).clamp(0, 99);

  List<Ux07aOfferFixture> get activeOffers => List.unmodifiable(offers);

  /// The resolved row that makes [player] unavailable, if any.
  Ux07aResultRow? unavailableRow(Ux07aPlayerFixture player) {
    for (final rows in resultRows.values) {
      for (final row in rows) {
        if (row.player.id == player.id &&
            (row.result == Ux07aResult.signed ||
                row.result == Ux07aResult.signedElsewhere)) {
          return row;
        }
      }
    }
    return null;
  }

  bool affordable(Ux07aPlayerFixture player) =>
      player.askingSalary <= capRoomAfterOffers;

  bool _matches(Ux07aPlayerFixture player, Ux07aFilters f, {String? q}) {
    if (unavailableRow(player) != null) return false;
    if (positionFilter != null && player.position != positionFilter) {
      return false;
    }
    if (q != null && q.isNotEmpty && !player.name.toLowerCase().contains(q)) {
      return false;
    }
    if (f.affordableOnly && !affordable(player)) return false;
    if (f.shortlistedOnly && !shortlist.contains(player.id)) return false;
    if (f.twoWayOnly && !player.twoWayEligible) return false;
    return player.overall >= f.overallMin &&
        player.overall <= f.overallMax &&
        player.age >= f.ageMin &&
        player.age <= f.ageMax &&
        player.askingSalary >= f.salaryMin &&
        player.askingSalary <= f.salaryMax;
  }

  /// Players matching search, position and [f] (default: applied filters).
  int countFor(Ux07aFilters f) {
    final q = query.trim().toLowerCase();
    return players.where((player) => _matches(player, f, q: q)).length;
  }

  static bool defaultAscending(Ux07aSort sort) => sort != Ux07aSort.overall;

  int _compare(Ux07aPlayerFixture a, Ux07aPlayerFixture b) {
    var c = switch (sort) {
      Ux07aSort.overall => a.overall.compareTo(b.overall),
      Ux07aSort.age => a.age.compareTo(b.age),
      Ux07aSort.salary => a.askingSalary.compareTo(b.askingSalary),
      Ux07aSort.name => a.name.compareTo(b.name),
      Ux07aSort.position => a.position.index.compareTo(b.position.index),
    };
    if (!sortAscending) c = -c;
    if (c != 0) return c;
    // Deterministic tie-breakers: strongest, then name, then id.
    c = b.overall.compareTo(a.overall);
    if (c != 0) return c;
    c = a.name.compareTo(b.name);
    return c != 0 ? c : a.id.compareTo(b.id);
  }

  List<Ux07aPlayerFixture> get filteredPlayers {
    final q = query.trim().toLowerCase();
    return [
      for (final player in players)
        if (_matches(player, filters, q: q)) player,
    ]..sort(_compare);
  }

  List<Ux07aPlayerFixture> get shortlistedPlayers => [
    for (final player in players)
      if (shortlist.contains(player.id)) player,
  ];

  void setSort(Ux07aSort next) {
    if (next != sort) {
      sort = next;
      sortAscending = defaultAscending(next);
    }
    notifyListeners();
  }

  void setSortAscending(bool ascending) {
    sortAscending = ascending;
    notifyListeners();
  }

  void setQuery(String value) {
    query = value;
    notifyListeners();
  }

  void setPosition(Position? position) {
    positionFilter = position;
    notifyListeners();
  }

  void applyFilters(Ux07aFilters next) {
    filters = next;
    notifyListeners();
  }

  void clearAllFilters() {
    query = '';
    positionFilter = null;
    filters = const Ux07aFilters();
    notifyListeners();
  }

  void setView(Ux07aMarketView next) {
    view = next;
    notifyListeners();
  }

  void toggleShortlist(Ux07aPlayerFixture player) {
    if (!shortlist.add(player.id)) shortlist.remove(player.id);
    notifyListeners();
  }

  void setOfferTerms({
    int? nextSalary,
    int? nextYears,
    RosterCategory? nextCategory,
  }) {
    salary = nextSalary ?? salary;
    years = nextYears ?? years;
    category = nextCategory ?? category;
    notifyListeners();
  }

  void submitOffer() {
    final existing = offers.indexWhere(
      (offer) => offer.playerId == selectedPlayer.id,
    );
    final offer = Ux07aOfferFixture(
      playerId: selectedPlayer.id,
      firstYearSalary: salary,
      years: years,
    );
    if (existing < 0) {
      offers.add(offer);
    } else {
      offers[existing] = offer;
    }
    editingPlayerId = null;
    notifyListeners();
  }

  void beginEdit(Ux07aOfferFixture offer) {
    editingPlayerId = offer.playerId;
    selectedPlayerId = offer.playerId;
    salary = offer.firstYearSalary;
    years = offer.years;
    notifyListeners();
  }

  void withdraw(Ux07aOfferFixture offer) {
    offers.removeWhere((candidate) => candidate.playerId == offer.playerId);
    notifyListeners();
  }

  void clearOffers() {
    offers.clear();
    notifyListeners();
  }

  /// Resolve the current round from live offers, then clear them. The
  /// current engine resolves every submitted offer at lock; no cross-round
  /// pending state exists.
  void _resolveRound() {
    final rows = <Ux07aResultRow>[];
    for (final offer in offers) {
      final player = playerById(offer.playerId);
      final result = Ux07aFixtures.outcomeFor(offer.playerId, round);
      switch (result) {
        case Ux07aResult.signed:
          confirmed.add(offer);
          rows.add(
            Ux07aResultRow(
              player: player,
              result: result,
              round: round,
              ours: true,
              salary: offer.firstYearSalary,
              years: offer.years,
              destination: franchise,
            ),
          );
        case Ux07aResult.signedElsewhere:
          rows.add(
            Ux07aResultRow(
              player: player,
              result: result,
              round: round,
              ours: true,
              salary: player.askingSalary.clamp(
                FinancialRules.minimumSalary,
                FinancialRules.maximumSalary,
              ),
              years: player.requestedYears,
              destination: franchises[(round * 5 + 2) % franchises.length],
            ),
          );
        default:
          rows.add(
            Ux07aResultRow(
              player: player,
              result: Ux07aResult.declined,
              round: round,
              ours: true,
              salary: offer.firstYearSalary,
              years: offer.years,
            ),
          );
      }
    }
    final league = Ux07aFixtures.leagueSignings[round] ?? const [];
    for (final (playerIndex, teamIndex) in league) {
      final player = players[playerIndex];
      rows.add(
        Ux07aResultRow(
          player: player,
          result: Ux07aResult.signed,
          round: round,
          ours: false,
          salary: player.askingSalary.clamp(
            FinancialRules.minimumSalary,
            FinancialRules.maximumSalary,
          ),
          years: player.requestedYears,
          destination: franchises[(teamIndex + 1) % franchises.length],
        ),
      );
    }
    resultRows[round] = rows;
    offers.clear();
    resolvedRounds = round;
    resultsRound = round;
  }

  void advanceRound() {
    _resolveRound();
    if (round == 1) {
      round = 2;
      careerHomeStage = 'Final round';
    } else {
      completed = true;
      careerHomeStage = 'Completed';
    }
    notifyListeners();
  }

  /// Scenario helper for tests and captures: runs both rounds through the
  /// same resolution path as the UI. [ready] adds one round-2 offer that the
  /// fixture accepts, reaching the 14-player minimum.
  void runToCompletion({required bool ready}) {
    advanceRound();
    if (ready) {
      offers.add(
        const Ux07aOfferFixture(
          playerId: 'ux07a-player-10',
          firstYearSalary: 3_300,
          years: 2,
        ),
      );
    }
    advanceRound();
  }

  void clearShortlist() {
    shortlist.clear();
    notifyListeners();
  }
}

class Ux07aPrototypeApp extends StatelessWidget {
  const Ux07aPrototypeApp({
    super.key,
    required this.session,
    this.initialPage = Ux07aPage.market,
  });

  final Ux07aPrototypeSession session;
  final Ux07aPage initialPage;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildHardwoodCommandTheme(franchise: session.franchise),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(session.textScalePercent / 100)),
      child: RepaintBoundary(
        key: const ValueKey('ux07a-capture-root'),
        child: child ?? const SizedBox.shrink(),
      ),
    ),
    home: Ux07aPrototypeScreen(session: session, page: initialPage),
  );
}

class Ux07aModeChooser extends StatelessWidget {
  const Ux07aModeChooser({
    super.key,
    required this.controller,
    required this.session,
  });

  final GmCareerController controller;
  final Ux07aPrototypeSession session;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Free Agency Prototype Modes')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        HardwoodSectionHeading(title: 'CURRENT ENGINE'),
        const Text('Production market and negotiation routes.'),
        const SizedBox(height: 8),
        HardwoodPrimaryCta(
          key: const ValueKey('ux07a-current-engine-mode'),
          label: 'Open Current Free Agency',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => GmFreeAgentsScreen(controller: controller),
            ),
          ),
        ),
        const SizedBox(height: 18),
        HardwoodSectionHeading(title: 'PROPOSED TARGET EXPERIENCE'),
        const Text('Separate interactive visual scenario.'),
        const SizedBox(height: 8),
        HardwoodPrimaryCta(
          key: const ValueKey('ux07a-target-mode'),
          label: 'Open Target Market',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => Ux07aPrototypeScreen(
                session: session,
                page: Ux07aPage.market,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class Ux07aPrototypeScreen extends StatefulWidget {
  const Ux07aPrototypeScreen({
    super.key,
    required this.session,
    required this.page,
  });

  final Ux07aPrototypeSession session;
  final Ux07aPage page;

  @override
  State<Ux07aPrototypeScreen> createState() => _Ux07aPrototypeScreenState();
}

class _Ux07aPrototypeScreenState extends State<Ux07aPrototypeScreen> {
  final ScrollController _marketScroll = ScrollController();
  late final TextEditingController _searchController = TextEditingController(
    text: widget.session.query,
  );
  late final TextEditingController _salaryController = TextEditingController(
    text: widget.session.salary.toString(),
  );

  Ux07aPrototypeSession get s => widget.session;

  @override
  void dispose() {
    _marketScroll.dispose();
    _searchController.dispose();
    _salaryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: s,
    builder: (context, _) {
      final isMarket =
          widget.page == Ux07aPage.market ||
          widget.page == Ux07aPage.finalMarket;
      if (_searchController.text != s.query) {
        _searchController.value = TextEditingValue(
          text: s.query,
          selection: TextSelection.collapsed(offset: s.query.length),
        );
      }
      final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
      return Scaffold(
        key: ValueKey('ux07a-page-${widget.page.name}'),
        appBar: AppBar(
          toolbarHeight: 52,
          titleSpacing: 0,
          leading: IconButton(
            tooltip: 'Back',
            onPressed: () {
              final navigator = Navigator.of(context);
              if (navigator.canPop()) {
                navigator.pop();
              } else {
                _push(
                  widget.page == Ux07aPage.careerHome
                      ? Ux07aPage.market
                      : Ux07aPage.careerHome,
                );
              }
            },
            icon: const Icon(Icons.arrow_back),
          ),
          title: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: Text(
              _title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _cond(context, 24, letterSpacing: 0.4),
            ),
          ),
          actions: [
            if (isMarket)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.2,
                    child: Text(
                      widget.page == Ux07aPage.finalMarket
                          ? 'FINAL ROUND'
                          : 'ROUND ${s.round} OF 2',
                      style: _cond(
                        context,
                        17,
                        color: context.tokens.accentPrimary,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: switch (widget.page) {
            Ux07aPage.market => _market(context, finalRound: false),
            Ux07aPage.finalMarket => _market(context, finalRound: true),
            Ux07aPage.shortlist => _shortlist(context),
            Ux07aPage.profile => _profile(context),
            Ux07aPage.negotiation => LayoutBuilder(
              builder: (context, constraints) =>
                  _negotiation(context, desktop: constraints.maxWidth >= 960),
            ),
            Ux07aPage.offers => _offers(context),
            Ux07aPage.results => _results(context),
            Ux07aPage.completion => _completion(context),
            Ux07aPage.careerHome => _careerHome(context),
          },
        ),
        bottomNavigationBar:
            (isMarket || widget.page == Ux07aPage.offers) && !keyboardOpen
            ? _bottomAction(context)
            : null,
      );
    },
  );

  String get _title => switch (widget.page) {
    Ux07aPage.market || Ux07aPage.finalMarket => 'Free Agency',
    Ux07aPage.shortlist => 'Shortlist',
    Ux07aPage.profile => 'Player Profile',
    Ux07aPage.negotiation =>
      s.editingPlayerId == null ? 'Contract Offer' : 'Edit Offer',
    Ux07aPage.offers => 'My Offers',
    Ux07aPage.results => 'Market Results',
    Ux07aPage.completion => 'Free Agency Complete',
    Ux07aPage.careerHome => 'Career Home',
  };

  Widget _market(BuildContext context, {required bool finalRound}) {
    final t = context.tokens;
    final players = s.filteredPlayers;
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 960;
        final shortScreen = constraints.maxHeight < 700;
        final list = _playerResults(context, players);
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Column(
              children: [
                _teamSummary(
                  context,
                  compact:
                      shortScreen &&
                      MediaQuery.textScalerOf(context).scale(1) <= 1.25,
                ),
                _marketTabs(context),
                _marketControls(context),
                _resultsBar(context, players.length),
                if (finalRound)
                  Container(
                    key: const ValueKey('ux07a-final-round-strip'),
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    color: t.bgElevated,
                    child: Text(
                      'FINAL ROUND. Resolving it ends Free Agency.',
                      style: TextStyle(
                        color: t.accentPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                Expanded(
                  child: desktop
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 6, child: list),
                            SizedBox(width: t.space300),
                            Expanded(flex: 4, child: _selectedPanel(context)),
                          ],
                        )
                      : list,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _teamSummary(BuildContext context, {bool compact = false}) {
    final t = context.tokens;
    final offerCount = s.offers.length;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: compact ? 3 : 6),
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border(bottom: BorderSide(color: t.hairlineDivider)),
      ),
      child: Row(
        children: [
          HardwoodFranchiseLogo(identity: s.franchise, size: compact ? 24 : 32),
          const SizedBox(width: 8),
          Expanded(
            child: compact
                ? Text(
                    '${s.franchise.name} · ${s.rosterCount}/14 · '
                    '$offerCount offer${offerCount == 1 ? '' : 's'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _cond(context, 16),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.franchise.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: _cond(context, 19),
                      ),
                      Text(
                        'Roster ${s.rosterCount}/14 · '
                        '$offerCount offer${offerCount == 1 ? '' : 's'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!compact)
                Text(
                  'CAP ROOM',
                  style: TextStyle(
                    color: t.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              _cuText(context, s.capRoomAfterOffers, prominent: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _marketTabs(BuildContext context) {
    final t = context.tokens;
    return Container(
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border(bottom: BorderSide(color: t.hairlineDivider)),
      ),
      child: MediaQuery.textScalerOf(context).scale(1) > 1.25
          // Large text: two balanced rows instead of clipped labels.
          ? Column(
              children: [
                Row(
                  children: [
                    _tab(context, 'Market', Ux07aPage.market),
                    _tab(context, 'Shortlist', Ux07aPage.shortlist),
                  ],
                ),
                Row(
                  children: [
                    _tab(context, 'My Offers', Ux07aPage.offers),
                    _tab(context, 'Signed', Ux07aPage.results),
                  ],
                ),
              ],
            )
          : Row(
              children: [
                _tab(context, 'Market', Ux07aPage.market),
                _tab(context, 'Shortlist', Ux07aPage.shortlist),
                _tab(context, 'My Offers', Ux07aPage.offers),
                _tab(context, 'Signed', Ux07aPage.results),
              ],
            ),
    );
  }

  Widget _tab(BuildContext context, String label, Ux07aPage page) {
    final t = context.tokens;
    final selected =
        widget.page == page ||
        (page == Ux07aPage.market && widget.page == Ux07aPage.finalMarket);
    final badge = switch (page) {
      Ux07aPage.offers => s.offers.length,
      Ux07aPage.shortlist => s.shortlist.length,
      _ => 0,
    };
    return Expanded(
      key: ValueKey('ux07a-top-tab-${page.name}'),
      child: Semantics(
        button: true,
        selected: selected,
        label: badge > 0 ? '$label, $badge' : label,
        excludeSemantics: true,
        child: AppPressable(
          minWidth: 0,
          minHeight: 48,
          onPressed: () => _push(page),
          borderRadius: BorderRadius.zero,
          child: Container(
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: selected ? t.accentSecondary : Colors.transparent,
                  width: 3,
                ),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _cond(
                      context,
                      16,
                      color: selected ? t.textPrimary : t.textSecondary,
                    ),
                  ),
                ),
                if (badge > 0) ...[
                  const SizedBox(width: 4),
                  Container(
                    key: ValueKey('ux07a-tab-badge-${page.name}'),
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(
                      color: t.accentSecondaryBg,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      '$badge',
                      style: _cond(context, 12, color: t.accentSecondaryFg),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _marketControls(BuildContext context) {
    final t = context.tokens;
    return Container(
      color: t.bgCanvas,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, c) {
              final narrow = c.maxWidth < 336;
              return Row(
                children: [
                  Expanded(child: _searchField(context, narrow: narrow)),
                  const SizedBox(width: 6),
                  if (narrow)
                    _viewToggleSingle(context)
                  else
                    _viewToggle(context),
                  const SizedBox(width: 6),
                  _filtersButton(context),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          _positionSelector(context),
        ],
      ),
    );
  }

  Widget _searchField(BuildContext context, {required bool narrow}) {
    final t = context.tokens;
    return SizedBox(
      height: 48,
      child: TextField(
        key: const ValueKey('ux07a-search'),
        controller: _searchController,
        textInputAction: TextInputAction.search,
        onChanged: s.setQuery,
        onSubmitted: (_) => FocusScope.of(context).unfocus(),
        onTapOutside: (_) => FocusScope.of(context).unfocus(),
        style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w600),
        decoration: InputDecoration(
          isDense: true,
          hintText: narrow || MediaQuery.textScalerOf(context).scale(1) > 1.25
              ? 'Search'
              : 'Search free agents',
          hintStyle: TextStyle(color: t.textMuted),
          prefixIcon: Icon(Icons.search, color: t.textSecondary, size: 20),
          prefixIconConstraints: const BoxConstraints(minWidth: 36),
          suffixIcon: s.query.isEmpty
              ? null
              : IconButton(
                  key: const ValueKey('ux07a-search-clear'),
                  tooltip: 'Clear search',
                  constraints: const BoxConstraints(
                    minWidth: 40,
                    minHeight: 48,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: () => s.setQuery(''),
                  icon: const Icon(Icons.close, size: 18),
                ),
          filled: true,
          fillColor: t.bgSurface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(t.radiusControl),
            borderSide: BorderSide(color: t.borderSubtle),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(t.radiusControl),
            borderSide: BorderSide(color: t.borderSubtle),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(t.radiusControl),
            borderSide: BorderSide(color: t.accentSecondary, width: 2),
          ),
        ),
      ),
    );
  }

  void _setView(Ux07aMarketView next) {
    s.marketOffset = _marketScroll.hasClients
        ? _marketScroll.offset
        : s.marketOffset;
    s.setView(next);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_marketScroll.hasClients) {
        _marketScroll.jumpTo(
          s.marketOffset.clamp(0, _marketScroll.position.maxScrollExtent),
        );
      }
    });
  }

  Widget _viewButton(
    BuildContext context, {
    required Key key,
    required Ux07aMarketView mode,
    required IconData icon,
    required String label,
  }) {
    final t = context.tokens;
    final selected = s.view == mode;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: AppPressable(
          key: key,
          minWidth: 48,
          minHeight: 48,
          borderRadius: BorderRadius.circular(t.radiusControl),
          onPressed: () => _setView(mode),
          child: Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            color: selected ? t.accentSecondary : t.bgSurface,
            child: Icon(
              icon,
              size: 22,
              color: selected ? t.bgCanvas : t.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _viewToggle(BuildContext context) {
    final t = context.tokens;
    return Container(
      key: const ValueKey('ux07a-view-toggle'),
      decoration: BoxDecoration(
        border: Border.all(color: t.borderSubtle),
        borderRadius: BorderRadius.circular(t.radiusControl),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _viewButton(
            context,
            key: const ValueKey('ux07a-view-cards'),
            mode: Ux07aMarketView.cards,
            icon: Icons.view_agenda_outlined,
            label: 'Card view',
          ),
          _viewButton(
            context,
            key: const ValueKey('ux07a-view-list'),
            mode: Ux07aMarketView.list,
            icon: Icons.view_list,
            label: 'List view',
          ),
        ],
      ),
    );
  }

  /// Narrow phones: one button that flips to the other view.
  Widget _viewToggleSingle(BuildContext context) {
    final t = context.tokens;
    final toList = s.view == Ux07aMarketView.cards;
    return Semantics(
      button: true,
      label: toList ? 'Switch to list view' : 'Switch to card view',
      excludeSemantics: true,
      child: Tooltip(
        message: toList ? 'Switch to list view' : 'Switch to card view',
        child: AppPressable(
          key: const ValueKey('ux07a-view-toggle'),
          minWidth: 48,
          minHeight: 48,
          borderRadius: BorderRadius.circular(t.radiusControl),
          onPressed: () =>
              _setView(toList ? Ux07aMarketView.list : Ux07aMarketView.cards),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: t.bgSurface,
              border: Border.all(color: t.borderSubtle),
              borderRadius: BorderRadius.circular(t.radiusControl),
            ),
            child: Icon(
              toList ? Icons.view_list : Icons.view_agenda_outlined,
              size: 22,
              color: t.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _filtersButton(BuildContext context) {
    final t = context.tokens;
    final count = s.filters.activeCount;
    return Semantics(
      button: true,
      label: count == 0 ? 'Filters' : 'Filters, $count active',
      excludeSemantics: true,
      child: Tooltip(
        message: 'Filters',
        child: AppPressable(
          key: const ValueKey('ux07a-filters'),
          minWidth: 48,
          minHeight: 48,
          borderRadius: BorderRadius.circular(t.radiusControl),
          onPressed: () => _showFilterSheet(context),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: count > 0 ? t.accentSecondaryBg : t.bgSurface,
              border: Border.all(
                color: count > 0 ? t.accentSecondary : t.borderSubtle,
                width: count > 0 ? 2 : 1,
              ),
              borderRadius: BorderRadius.circular(t.radiusControl),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(Icons.tune, size: 22, color: t.textPrimary),
                if (count > 0)
                  Positioned(
                    top: 3,
                    right: 3,
                    child: Container(
                      key: const ValueKey('ux07a-filters-badge'),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: t.accentSecondary,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$count',
                        style: _cond(context, 12, color: t.bgCanvas),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// ALL | PG | SG | SF | PF | C as one constrained segmented control. Each
  /// cell is an equal share of the real parent width; if a cell would fall
  /// under 48dp (or text is scaled past 1.6x) it wraps to two balanced rows.
  Widget _positionSelector(BuildContext context) {
    final t = context.tokens;
    final options = <Position?>[null, ...Position.values];
    return LayoutBuilder(
      builder: (context, c) {
        final scaled = MediaQuery.textScalerOf(context).scale(16) > 25.6;
        final twoRows = c.maxWidth / 6 < 48 || scaled;
        Widget cell(Position? position, {bool divider = true}) {
          final label = position?.shortName ?? 'ALL';
          final selected = s.positionFilter == position;
          return Expanded(
            child: Semantics(
              button: true,
              selected: selected,
              label: position == null
                  ? 'All positions'
                  : '${position.fullName} filter',
              excludeSemantics: true,
              child: AppPressable(
                key: ValueKey('ux07a-position-${label.toLowerCase()}'),
                minWidth: 0,
                minHeight: 48,
                borderRadius: BorderRadius.zero,
                onPressed: () => s.setPosition(position),
                child: Container(
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? t.accentSecondary : t.bgSurface,
                    border: Border(
                      right: divider
                          ? BorderSide(color: t.borderSubtle)
                          : BorderSide.none,
                    ),
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    style: _cond(
                      context,
                      16,
                      color: selected ? t.bgCanvas : t.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return Container(
          key: const ValueKey('ux07a-position-selector'),
          decoration: BoxDecoration(
            border: Border.all(color: t.borderSubtle),
            borderRadius: BorderRadius.circular(t.radiusControl),
          ),
          clipBehavior: Clip.antiAlias,
          child: twoRows
              ? Column(
                  children: [
                    Row(
                      children: [
                        for (final (i, p) in options.take(3).indexed)
                          cell(p, divider: i < 2),
                      ],
                    ),
                    Row(
                      children: [
                        for (final (i, p) in options.skip(3).indexed)
                          cell(p, divider: i < 2),
                      ],
                    ),
                  ],
                )
              : Row(
                  children: [
                    for (final (i, p) in options.indexed)
                      cell(p, divider: i < options.length - 1),
                  ],
                ),
        );
      },
    );
  }

  static String _sortLabel(Ux07aSort sort) => switch (sort) {
    Ux07aSort.overall => 'OVR',
    Ux07aSort.age => 'Age',
    Ux07aSort.salary => 'Ask',
    Ux07aSort.name => 'Name',
    Ux07aSort.position => 'Position',
  };

  Widget _resultsBar(BuildContext context, int count) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 4, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$count ${count == 1 ? 'player' : 'players'}',
              key: const ValueKey('ux07a-result-count'),
              style: _cond(context, 16, color: t.textSecondary),
            ),
          ),
          Semantics(
            button: true,
            label:
                'Sort by ${_sortLabel(s.sort)}, '
                '${s.sortAscending ? 'ascending' : 'descending'}',
            excludeSemantics: true,
            child: AppPressable(
              key: const ValueKey('ux07a-sort'),
              minWidth: 48,
              minHeight: 48,
              borderRadius: BorderRadius.circular(t.radiusControl),
              onPressed: () => _showSortSheet(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'SORT: ${_sortLabel(s.sort).toUpperCase()}',
                      style: _cond(context, 15, color: t.textPrimary),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      s.sortAscending
                          ? Icons.arrow_upward
                          : Icons.arrow_downward,
                      size: 16,
                      color: t.accentSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showSortSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: false,
      builder: (sheetContext) => ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          final t = context.tokens;
          Widget option(Ux07aSort sort, String label) {
            final selected = s.sort == sort;
            return Semantics(
              button: true,
              selected: selected,
              label: label,
              excludeSemantics: true,
              child: AppPressable(
                key: ValueKey('ux07a-sort-option-${sort.name}'),
                minHeight: 48,
                borderRadius: BorderRadius.zero,
                onPressed: () {
                  s.setSort(sort);
                  Navigator.of(sheetContext).pop();
                },
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: _cond(
                            context,
                            18,
                            color: selected ? t.accentSecondary : t.textPrimary,
                          ),
                        ),
                      ),
                      if (selected)
                        Icon(Icons.check, color: t.accentSecondary, size: 20),
                    ],
                  ),
                ),
              ),
            );
          }

          Widget direction(bool ascending, String label, IconData icon) {
            final selected = s.sortAscending == ascending;
            return Expanded(
              child: AppPressable(
                key: ValueKey(
                  ascending ? 'ux07a-sort-ascending' : 'ux07a-sort-descending',
                ),
                minHeight: 48,
                borderRadius: BorderRadius.zero,
                onPressed: () => s.setSortAscending(ascending),
                child: Semantics(
                  selected: selected,
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    color: selected ? t.accentSecondary : t.bgSurface,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          icon,
                          size: 16,
                          color: selected ? t.bgCanvas : t.textPrimary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          label,
                          style: _cond(
                            context,
                            16,
                            color: selected ? t.bgCanvas : t.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }

          return SafeArea(
            child: Column(
              key: const ValueKey('ux07a-sort-sheet'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: Text(
                    'SORT PLAYERS',
                    style: _cond(context, 15, color: t.textMuted),
                  ),
                ),
                option(Ux07aSort.overall, 'Overall'),
                option(Ux07aSort.age, 'Age'),
                option(Ux07aSort.salary, 'Asking salary'),
                option(Ux07aSort.name, 'Name'),
                option(Ux07aSort.position, 'Position'),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: t.borderSubtle),
                      borderRadius: BorderRadius.circular(t.radiusControl),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Row(
                      children: [
                        direction(false, 'High to low', Icons.arrow_downward),
                        direction(true, 'Low to high', Icons.arrow_upward),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _showFilterSheet(BuildContext context) async {
    final result = await showModalBottomSheet<Ux07aFilters>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _Ux07aFilterSheet(session: s),
    );
    if (result != null) s.applyFilters(result);
  }

  Widget _playerResults(
    BuildContext context,
    List<Ux07aPlayerFixture> players,
  ) {
    if (players.isEmpty) return _emptyResults(context);
    final isList = s.view == Ux07aMarketView.list;
    final list = ListView.builder(
      key: const ValueKey('ux07a-market-scroll'),
      controller: _marketScroll,
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 16),
      itemCount: players.length,
      itemBuilder: (context, index) => isList
          ? _listRow(context, players[index])
          : _playerCard(context, players[index]),
    );
    return isList
        ? Column(
            children: [
              _listHeader(context),
              Expanded(child: list),
            ],
          )
        : list;
  }

  Widget _emptyResults(BuildContext context) {
    final t = context.tokens;
    final active = <String>[
      if (s.query.trim().isNotEmpty) 'search "${s.query.trim()}"',
      if (s.positionFilter != null) s.positionFilter!.shortName,
      if (s.filters.activeCount > 0)
        '${s.filters.activeCount} filter${s.filters.activeCount == 1 ? '' : 's'}',
    ];
    return Center(
      key: const ValueKey('ux07a-empty-results'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off, size: 36, color: t.textMuted),
            const SizedBox(height: 8),
            Text('NO FREE AGENTS MATCH', style: _cond(context, 20)),
            if (active.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Active: ${active.join(' · ')}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.textSecondary),
                ),
              ),
            const SizedBox(height: 12),
            HardwoodPrimaryCta(
              key: const ValueKey('ux07a-clear-filters'),
              label: 'Clear All Filters',
              onPressed: s.clearAllFilters,
            ),
            if (s.filters.activeCount > 0) ...[
              const SizedBox(height: 8),
              HardwoodSecondaryButton(
                key: const ValueKey('ux07a-edit-filters'),
                label: 'Edit Filters',
                onPressed: () => _showFilterSheet(context),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // Column widths shared by the list header and rows so numbers line up.
  static const double _listOvrWidth = 40;
  static const double _listAskWidth = 58;
  static const double _listHeadshot = 44;

  Widget _listHeader(BuildContext context) {
    final t = context.tokens;
    final style = TextStyle(
      color: t.textMuted,
      fontSize: 11,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.6,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        12 + 8 + _listHeadshot + 8,
        0,
        12 + 48,
        2,
      ),
      child: Row(
        children: [
          Expanded(child: Text('PLAYER', style: style)),
          SizedBox(
            width: _listOvrWidth,
            child: Text('OVR', textAlign: TextAlign.center, style: style),
          ),
          SizedBox(
            width: _listAskWidth,
            child: Text(
              MediaQuery.textScalerOf(context).scale(1) > 1.25
                  ? 'ASK'
                  : 'ASK/YR',
              textAlign: TextAlign.end,
              style: style,
            ),
          ),
        ],
      ),
    );
  }

  Widget _shortlistStar(BuildContext context, Ux07aPlayerFixture player) {
    final t = context.tokens;
    final on = s.shortlist.contains(player.id);
    return Semantics(
      button: true,
      toggled: on,
      label: on
          ? 'Remove ${player.name} from shortlist'
          : 'Add ${player.name} to shortlist',
      excludeSemantics: true,
      child: AppPressable(
        key: ValueKey('ux07a-shortlist-${player.id}'),
        minWidth: 48,
        minHeight: 48,
        borderRadius: BorderRadius.circular(t.radiusControl),
        onPressed: () => s.toggleShortlist(player),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(
            on ? Icons.star : Icons.star_border,
            color: on ? t.accentPrimary : t.textSecondary,
          ),
        ),
      ),
    );
  }

  void _openProfile(Ux07aPlayerFixture player) {
    s.selectedPlayerId = player.id;
    s.notifyListeners();
    _push(Ux07aPage.profile);
  }

  Widget _headshot(Ux07aPlayerFixture player, double size) =>
      HardwoodPlayerHeadshot(identity: player.previousFranchise, size: size);

  Widget _ovr(BuildContext context, int value, double size) {
    final t = context.tokens;
    return Text(
      '$value',
      style: _cond(context, size, color: t.accentPrimary, height: 0.95),
    );
  }

  Widget _listRow(BuildContext context, Ux07aPlayerFixture player) {
    final t = context.tokens;
    return Container(
      key: ValueKey('ux07a-player-${player.id}'),
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border.all(color: t.borderSubtle),
        borderRadius: BorderRadius.circular(t.radiusSm),
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label:
                  '${player.name}, ${player.position.shortName}, age ${player.age}, overall ${player.overall}, asking ${formatMoneyAmount(player.askingSalary)} Credit Units per year',
              excludeSemantics: true,
              child: AppPressable(
                key: ValueKey('ux07a-open-${player.id}'),
                minHeight: 60,
                borderRadius: BorderRadius.circular(t.radiusSm),
                onPressed: () => _openProfile(player),
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Row(
                    children: [
                      _headshot(player, _listHeadshot),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              player.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: _cond(context, 17, height: 1.05),
                            ),
                            Text(
                              '${player.position.shortName} · ${player.age} · POT ${player.potentialGrade}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: t.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: _listOvrWidth,
                        child: Center(child: _ovr(context, player.overall, 26)),
                      ),
                      SizedBox(
                        width: _listAskWidth,
                        child: Text(
                          formatMoneyAmount(player.askingSalary),
                          textAlign: TextAlign.end,
                          maxLines: 1,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            fontFeatures: HardwoodTypography.tabularFeatures,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          _shortlistStar(context, player),
        ],
      ),
    );
  }

  Color _interestColor(HardwoodCommandTokens t, String interest) =>
      switch (interest) {
        'Strong' => t.statusSuccessFg,
        'Interested' => t.accentSecondary,
        'Limited' => t.statusWarningFg,
        _ => t.textSecondary,
      };

  Widget _playerCard(BuildContext context, Ux07aPlayerFixture player) =>
      LayoutBuilder(
        builder: (context, c) =>
            _playerCardBody(context, player, compact: c.maxWidth < 336),
      );

  Widget _playerCardBody(
    BuildContext context,
    Ux07aPlayerFixture player, {
    required bool compact,
  }) {
    final t = context.tokens;
    final accent = player.previousFranchise?.primaryColor ?? t.borderSubtle;
    return Container(
      key: ValueKey('ux07a-player-${player.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: t.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: accent),
            Expanded(
              child: Semantics(
                button: true,
                label:
                    '${player.name}, ${player.position.shortName}, age ${player.age}, overall ${player.overall}',
                excludeSemantics: true,
                child: AppPressable(
                  key: ValueKey('ux07a-open-${player.id}'),
                  minHeight: 96,
                  borderRadius: BorderRadius.zero,
                  onPressed: () => _openProfile(player),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _headshot(player, compact ? 64 : 96),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                player.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: _cond(
                                  context,
                                  compact ? 19 : 22,
                                  height: 1.0,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${player.position.shortName} · ${player.age} yrs · POT ${player.potentialGrade}',
                                style: TextStyle(
                                  color: t.textSecondary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (!compact)
                                Text(
                                  player.archetype,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 8,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      '${formatMoneyAmount(player.askingSalary)} CU/yr',
                                      maxLines: 1,
                                      style: TextStyle(
                                        color: t.textPrimary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    player.interest,
                                    maxLines: 1,
                                    style: TextStyle(
                                      color: _interestColor(t, player.interest),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Column(
                          children: [
                            _ovr(context, player.overall, compact ? 34 : 42),
                            Text(
                              'OVR',
                              style: TextStyle(
                                color: t.textMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: _shortlistStar(context, player),
            ),
          ],
        ),
      ),
    );
  }

  Widget _selectedPanel(BuildContext context) {
    final t = context.tokens;
    final player = s.selectedPlayer;
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusLg),
        border: Border.all(color: t.borderSubtle),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _headshot(player, 112),
            const SizedBox(height: 10),
            Text(
              player.name,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              '${player.position.shortName} • Age ${player.age} • OVR ${player.overall}',
              style: TextStyle(color: t.textSecondary),
            ),
            const SizedBox(height: 8),
            Text(
              'POT ${player.potentialGrade} • ${player.archetype}',
              style: TextStyle(
                color: t.accentSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            _cuRow(context, 'Annual ask', player.askingSalary),
            _cuRow(
              context,
              'Cap room after offers',
              s.availableCapRoom - s.pendingCapReserve,
            ),
            const SizedBox(height: 12),
            HardwoodPrimaryCta(
              label: 'View Player Profile',
              onPressed: () => _push(Ux07aPage.profile),
            ),
          ],
        ),
      ),
    );
  }

  Widget _shortlist(BuildContext context) {
    final t = context.tokens;
    final players = s.shortlistedPlayers;
    return Column(
      children: [
        _teamSummary(context),
        _marketTabs(context),
        Expanded(
          child: players.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.star_border, size: 40, color: t.textMuted),
                        const SizedBox(height: 8),
                        Text(
                          'Your shortlist is empty',
                          style: TextStyle(
                            color: t.textPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Star players in Market to keep them here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: t.textSecondary),
                        ),
                        TextButton(
                          onPressed: () => _push(Ux07aPage.market),
                          child: const Text('Return to Market'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    for (final player in players)
                      _shortlistCard(context, player),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _shortlistCard(BuildContext context, Ux07aPlayerFixture player) {
    final t = context.tokens;
    final gone = s.unavailableRow(player);
    final unavailable = gone != null;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Row(
        children: [
          _headshot(player, 56),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: () {
                s.selectedPlayerId = player.id;
                s.notifyListeners();
                _push(Ux07aPage.profile);
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    player.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    unavailable
                        ? (gone.ours && gone.result == Ux07aResult.signed
                              ? 'Signed with your franchise'
                              : 'Signed elsewhere · ${gone.destination?.name ?? 'Destination unknown'}')
                        : s.offers.any((o) => o.playerId == player.id)
                        ? 'Offer pending'
                        : 'Available',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: unavailable ? t.statusWarning : t.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Remove from shortlist',
            onPressed: () => s.toggleShortlist(player),
            icon: const Icon(Icons.star),
          ),
        ],
      ),
    );
  }

  Widget _profile(BuildContext context) {
    final t = context.tokens;
    final player = s.selectedPlayer;
    final gone = s.unavailableRow(player);
    final unavailable = gone != null;
    final currentOffer = s.activeOffers
        .where((offer) => offer.playerId == player.id)
        .firstOrNull;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: t.bgSurface,
            borderRadius: BorderRadius.circular(t.radiusLg),
            border: Border.all(color: t.borderSubtle),
          ),
          child: Row(
            children: [
              _headshot(player, 108),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      player.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _cond(context, 30, height: 1.0),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${player.position.fullName} · ${player.age} yrs',
                      style: TextStyle(
                        color: t.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'POT ${player.potentialGrade} · ${player.archetype}',
                      style: TextStyle(
                        color: t.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    if (player.previousFranchise != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          children: [
                            HardwoodFranchiseLogo(
                              identity: player.previousFranchise!,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Formerly ${player.previousFranchise!.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: t.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                children: [
                  _ovr(context, player.overall, 52),
                  Text(
                    'OVR',
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        HardwoodSectionHeading(title: 'PLAYER PROFILE'),
        _section(
          context,
          'Player type',
          '${player.archetype} • ${_strengths(player)}',
        ),
        _section(
          context,
          'Contract outlook',
          'Asks ${formatMoneyAmount(player.askingSalary)} CU/year for ${_durationLabel(player.requestedYears)} · Interest: ${player.interest}',
        ),
        _section(
          context,
          'Season 1 statistics',
          player.games > 0
              ? '${player.games} GP • ${player.points.toStringAsFixed(1)} PPG'
              : 'No verified prior-season statistics available.',
        ),
        HardwoodSectionHeading(title: '12 PUBLIC ATTRIBUTES'),
        _attributeGrid(context, player),
        if (unavailable)
          _statusBanner(
            context,
            'PLAYER SIGNED ELSEWHERE',
            'Destination: ${gone.destination?.name ?? 'Unknown franchise'}. This player cannot receive another offer.',
            icon: Icons.block_outlined,
          )
        else if (currentOffer != null)
          _statusBanner(
            context,
            'OFFER PENDING',
            '${formatMoneyAmount(currentOffer.firstYearSalary)} CU/year for ${_durationLabel(currentOffer.years)}. Submission is not a signed contract.',
            icon: Icons.hourglass_top,
          )
        else
          _statusBanner(
            context,
            'AVAILABLE',
            'No offer is currently active for this player.',
            icon: Icons.sports_basketball_outlined,
          ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (!unavailable && currentOffer == null)
              HardwoodPrimaryCta(
                key: const ValueKey('ux07a-make-offer'),
                label: 'Make Offer',
                onPressed: () => _openNegotiation(player),
              ),
            if (currentOffer != null)
              HardwoodPrimaryCta(
                key: const ValueKey('ux07a-manage-offer'),
                label: 'Edit Offer',
                onPressed: () {
                  s.beginEdit(currentOffer);
                  _salaryController.text = '${currentOffer.firstYearSalary}';
                  _push(Ux07aPage.negotiation);
                },
              ),
            HardwoodSecondaryButton(
              key: const ValueKey('ux07a-profile-shortlist'),
              icon: s.shortlist.contains(player.id)
                  ? Icons.star
                  : Icons.star_border,
              label: s.shortlist.contains(player.id)
                  ? 'Remove from Shortlist'
                  : 'Add to Shortlist',
              onPressed: () => s.toggleShortlist(player),
            ),
          ],
        ),
      ],
    );
  }

  String _strengths(Ux07aPlayerFixture player) {
    final best = [...player.attributes]..sort((a, b) => b.compareTo(a));
    final first = player.attributes.indexOf(best.first);
    final second = player.attributes.indexOf(best[1]);
    return '${_attributeNames[first]} and ${_attributeNames[second]}';
  }

  Widget _attributeGrid(BuildContext context, Ux07aPlayerFixture player) {
    final t = context.tokens;
    return LayoutBuilder(
      builder: (context, c) {
        final columns = c.maxWidth >= 520 ? 3 : 2;
        final cellWidth = (c.maxWidth - 7 * (columns - 1)) / columns - 0.5;
        return Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (var i = 0; i < _attributeNames.length; i++)
              SizedBox(
                width: cellWidth,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: t.bgSurface,
                    borderRadius: BorderRadius.circular(t.radiusSm),
                    border: Border.all(color: t.borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _attributeNames[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: t.textSecondary, fontSize: 11),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            '${player.attributes[i]}',
                            style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: LinearProgressIndicator(
                              value: player.attributes[i] / 100,
                              minHeight: 5,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _requestCell(
    BuildContext context,
    String label,
    String value, {
    Color? color,
  }) {
    final t = context.tokens;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: t.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 2),
          Text(value, style: _cond(context, 22, color: color ?? t.textPrimary)),
        ],
      ),
    );
  }

  Widget _panel(
    BuildContext context, {
    required String title,
    required Widget child,
    Color? accent,
  }) {
    final t = context.tokens;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: _cond(context, 15, color: accent ?? t.textMuted)),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  Widget _stepButton(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
  }) {
    final t = context.tokens;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        label: tooltip,
        excludeSemantics: true,
        child: AppPressable(
          key: key,
          minWidth: 52,
          minHeight: 52,
          enabled: onPressed != null,
          borderRadius: BorderRadius.circular(t.radiusControl),
          onPressed: onPressed,
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: t.bgElevated,
              border: Border.all(color: t.borderActive),
              borderRadius: BorderRadius.circular(t.radiusControl),
            ),
            child: Icon(icon, color: t.textPrimary),
          ),
        ),
      ),
    );
  }

  Widget _negotiation(BuildContext context, {required bool desktop}) {
    final t = context.tokens;
    final player = s.selectedPlayer;
    final invalid = _offerError(player);
    final validSalary =
        s.salary >= FinancialRules.minimumSalary &&
        s.salary <= FinancialRules.maximumSalary;
    final schedule = s.category == RosterCategory.twoWay
        ? FinancialRules.twoWaySchedule(s.years)
        : validSalary
        ? FinancialRules.standardSchedule(s.salary, s.years)
        : const <int>[];
    final total = schedule.fold<int>(0, (sum, value) => sum + value);
    final capAfter = s.category == RosterCategory.standard
        ? s.capRoomAfterOtherOffers - s.salary
        : s.capRoomAfterOtherOffers;
    final cashAfter = s.cashAfterOtherOffers - s.salary;
    final identity = Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _headshot(player, 96),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      player.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _cond(context, 26),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${player.position.shortName} · ${player.age} yrs · POT ${player.potentialGrade}',
                      style: TextStyle(
                        color: t.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      player.archetype,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.textPrimary, fontSize: 13),
                    ),
                  ],
                ),
              ),
              Column(
                children: [
                  _ovr(context, player.overall, 48),
                  Text(
                    'OVR',
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              HardwoodFranchiseLogo(identity: s.franchise, size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${s.franchise.name} · Roster ${s.rosterCount}/14 · Cap room ${formatMoneyAmount(s.capRoomAfterOtherOffers)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.textSecondary, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    final request = _panel(
      context,
      title: 'PLAYER REQUEST',
      child: Row(
        children: [
          _requestCell(
            context,
            'ASKS PER YEAR',
            '${formatMoneyAmount(player.askingSalary)} CU',
          ),
          _requestCell(context, 'TERM', _durationLabel(player.requestedYears)),
          _requestCell(
            context,
            'INTEREST',
            player.interest,
            color: _interestColor(t, player.interest),
          ),
        ],
      ),
    );
    final offer = _offerPanel(context, player, invalid);
    final impact = _panel(
      context,
      title: 'FINANCIAL IMPACT',
      accent: t.accentSecondary,
      child: Column(
        children: [
          if (schedule.isEmpty)
            _valueRow('Total contract value', 'Invalid terms')
          else ...[
            _cuRow(context, 'First-year salary', schedule.first),
            if (schedule.length > 1)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    'By year (5% raises): ${[for (var i = 0; i < schedule.length; i++) formatMoneyAmount(schedule[i])].join(' · ')}',
                    style: TextStyle(color: t.textSecondary, fontSize: 12),
                  ),
                ),
              ),
            _cuRow(context, 'Total contract value', total, prominent: true),
          ],
          _cuRow(context, 'Cap room after this offer', capAfter),
          _cuRow(context, 'Cash after this offer', cashAfter),
          _valueRow(
            'Roster if signed',
            '${s.rosterCount + (s.category == RosterCategory.standard ? 1 : 0)}/15 standard',
          ),
          const SizedBox(height: 4),
          Text(
            'Reserved until the round resolves. This is not a signed contract.',
            style: TextStyle(color: t.textMuted, fontSize: 12),
          ),
        ],
      ),
    );
    return Column(
      children: [
        Expanded(
          child: ListView(
            key: const ValueKey('ux07a-negotiation-scroll'),
            padding: const EdgeInsets.all(12),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: desktop
                      ? Row(
                          key: const ValueKey(
                            'ux07a-desktop-negotiation-layout',
                          ),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(children: [identity, request]),
                            ),
                            const SizedBox(width: 18),
                            Expanded(child: Column(children: [offer, impact])),
                          ],
                        )
                      : Column(children: [identity, request, offer, impact]),
                ),
              ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: t.bgCanvas,
            border: Border(top: BorderSide(color: t.borderSubtle)),
          ),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                key: const ValueKey('ux07a-impact-strip'),
                children: [
                  Expanded(
                    child: Text(
                      schedule.isEmpty
                          ? 'TOTAL: INVALID'
                          : 'TOTAL ${formatMoneyAmount(total)} CU',
                      style: _cond(context, 18),
                    ),
                  ),
                  Text(
                    'CAP ROOM ${formatMoneyAmount(capAfter)}',
                    style: _cond(
                      context,
                      18,
                      color: capAfter < 0 ? t.statusDangerFg : t.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: HardwoodSecondaryButton(
                      key: const ValueKey('ux07a-cancel-offer'),
                      label: 'Cancel',
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: HardwoodPrimaryCta(
                      key: const ValueKey('ux07a-send-offer'),
                      label: 'Send Offer',
                      onPressed: invalid == null
                          ? () => _confirmSubmission(
                              context,
                              player,
                              schedule,
                              total,
                            )
                          : null,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _segment(
    BuildContext context, {
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback? onPressed,
  }) {
    final t = context.tokens;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        enabled: onPressed != null,
        label: label,
        excludeSemantics: true,
        child: AppPressable(
          key: key,
          minWidth: 0,
          minHeight: 48,
          enabled: onPressed != null,
          borderRadius: BorderRadius.zero,
          onPressed: onPressed,
          child: Container(
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? t.accentSecondary : t.bgSurface,
              border: Border(right: BorderSide(color: t.borderSubtle)),
            ),
            child: Text(
              label,
              maxLines: 1,
              style: _cond(
                context,
                16,
                color: selected ? t.bgCanvas : t.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _offerPanel(
    BuildContext context,
    Ux07aPlayerFixture player,
    String? error,
  ) {
    final t = context.tokens;
    final twoWay = s.category == RosterCategory.twoWay;
    return _panel(
      context,
      title: 'YOUR OFFER',
      accent: t.accentPrimary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: t.borderSubtle),
              borderRadius: BorderRadius.circular(t.radiusControl),
            ),
            clipBehavior: Clip.antiAlias,
            child: Row(
              children: [
                _segment(
                  context,
                  key: const ValueKey('ux07a-contract-standard'),
                  label: 'Standard',
                  selected: !twoWay,
                  onPressed: () {
                    s.setOfferTerms(nextCategory: RosterCategory.standard);
                    _salaryController.text = s.salary.toString();
                  },
                ),
                _segment(
                  context,
                  key: const ValueKey('ux07a-contract-two-way'),
                  label: 'Two-way',
                  selected: twoWay,
                  onPressed: player.twoWayEligible
                      ? () {
                          s.setOfferTerms(
                            nextCategory: RosterCategory.twoWay,
                            nextSalary: FinancialRules.twoWaySalary,
                            nextYears: s.years.clamp(1, 2),
                          );
                          _salaryController.text = s.salary.toString();
                        }
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            twoWay ? 'SALARY PER YEAR (FIXED)' : 'FIRST-YEAR SALARY (CU)',
            style: TextStyle(
              color: t.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 4),
          if (!twoWay)
            Row(
              children: [
                _stepButton(
                  context,
                  key: const ValueKey('ux07a-salary-decrease'),
                  icon: Icons.remove,
                  tooltip: 'Decrease salary by 100 Credit Units',
                  onPressed: () => _stepSalary(-100),
                ),
                Expanded(
                  child: TextField(
                    key: const ValueKey('ux07a-salary-input'),
                    controller: _salaryController,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: _cond(context, 32),
                    onChanged: (value) =>
                        s.setOfferTerms(nextSalary: int.tryParse(value) ?? 0),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                    ),
                  ),
                ),
                _stepButton(
                  context,
                  key: const ValueKey('ux07a-salary-increase'),
                  icon: Icons.add,
                  tooltip: 'Increase salary by 100 Credit Units',
                  onPressed: () => _stepSalary(100),
                ),
              ],
            )
          else
            Text(
              '${FinancialRules.twoWaySalary} CU',
              style: _cond(context, 32),
            ),
          const SizedBox(height: 10),
          Text(
            'CONTRACT LENGTH',
            style: TextStyle(
              color: t.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              _stepButton(
                context,
                key: const ValueKey('ux07a-years-decrease'),
                icon: Icons.remove,
                tooltip: 'Decrease duration',
                onPressed: s.years > 1
                    ? () => s.setOfferTerms(nextYears: s.years - 1)
                    : null,
              ),
              Expanded(
                child: Center(
                  child: Text(
                    _durationLabel(s.years),
                    style: _cond(context, 32),
                  ),
                ),
              ),
              _stepButton(
                context,
                key: const ValueKey('ux07a-years-increase'),
                icon: Icons.add,
                tooltip: 'Increase duration',
                onPressed: s.years < (twoWay ? 2 : 4)
                    ? () => s.setOfferTerms(nextYears: s.years + 1)
                    : null,
              ),
            ],
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: t.statusDangerFg,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      error,
                      key: const ValueKey('ux07a-offer-error'),
                      style: TextStyle(
                        color: t.statusDangerFg,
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

  String? _offerError(Ux07aPlayerFixture player) {
    if (s.unavailableRow(player) != null) {
      return 'This player has already signed.';
    }
    if (s.category == RosterCategory.twoWay &&
        (player.overall >= 65 || player.age >= 27)) {
      return 'Player is not eligible for a two-way offer.';
    }
    if (s.years < 1 ||
        s.years > (s.category == RosterCategory.twoWay ? 2 : 4)) {
      return 'Duration is outside the allowed range.';
    }
    if (s.category == RosterCategory.standard &&
        (s.salary < FinancialRules.minimumSalary ||
            s.salary > FinancialRules.maximumSalary)) {
      return 'Annual salary must be ${FinancialRules.minimumSalary}–${FinancialRules.maximumSalary} CU.';
    }
    if (s.category == RosterCategory.twoWay &&
        s.salary != FinancialRules.twoWaySalary) {
      return 'Two-way salary is fixed at ${FinancialRules.twoWaySalary} CU.';
    }
    if (s.category == RosterCategory.standard &&
        s.salary > s.capRoomAfterOtherOffers) {
      return 'Not enough cap room after your other pending offers.';
    }
    if (s.salary > s.cashAfterOtherOffers) {
      return 'Not enough projected cash after your other pending offers.';
    }
    if (s.category == RosterCategory.standard && s.rosterCount >= 15) {
      return 'Standard roster capacity is full.';
    }
    if (s.category == RosterCategory.twoWay && s.twoWayCount >= 3) {
      return 'Two-way roster capacity is full.';
    }
    if (s.rosterCount + s.twoWayCount >= 21) {
      return 'Total offseason roster capacity is full.';
    }
    final schedule = s.category == RosterCategory.twoWay
        ? FinancialRules.twoWaySchedule(s.years)
        : FinancialRules.standardSchedule(s.salary, s.years);
    if (schedule.any((amount) => amount > FinancialRules.maximumSalary)) {
      return 'A later contract year exceeds the current salary limit.';
    }
    return null;
  }

  void _stepSalary(int delta) {
    final next = (s.salary + delta).clamp(
      FinancialRules.minimumSalary,
      FinancialRules.maximumSalary,
    );
    s.setOfferTerms(nextSalary: next);
    _salaryController.text = '$next';
  }

  Future<void> _confirmSubmission(
    BuildContext context,
    Ux07aPlayerFixture player,
    List<int> schedule,
    int total,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('ux07a-submit-confirmation'),
        title: const Text('Send Contract Offer?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                player.name,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              _cuRow(context, 'Annual salary', schedule.first),
              _valueRow('Duration', '${schedule.length} years'),
              _cuRow(context, 'Total contract value', total),
              const SizedBox(height: 8),
              const Text(
                'The offer will be evaluated when this market round resolves. It reserves capacity but does not immediately commit a contract or payroll.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('ux07a-confirm-cancel'),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Review Offer'),
          ),
          FilledButton(
            key: const ValueKey('ux07a-confirm-send'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Send Offer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    s.submitOffer();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) =>
            Ux07aPrototypeScreen(session: s, page: Ux07aPage.offers),
      ),
    );
  }

  Widget _stat(BuildContext context, String label, String value, double width) {
    final t = context.tokens;
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 2),
          Text(value, maxLines: 1, style: _cond(context, 22)),
        ],
      ),
    );
  }

  /// One compact finance panel; two columns when four would not fit.
  Widget _financePanel(BuildContext context, List<(String, String)> items) {
    final t = context.tokens;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: t.borderSubtle),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final scaled = MediaQuery.textScalerOf(context).scale(1) > 1.25;
          final columns = (c.maxWidth < 300 || scaled)
              ? 2
              : (items.length > 4 ? 3 : items.length);
          const gap = 8.0;
          final width = (c.maxWidth - gap * (columns - 1)) / columns - 0.5;
          return Wrap(
            spacing: gap,
            runSpacing: 8,
            children: [
              for (final item in items) _stat(context, item.$1, item.$2, width),
            ],
          );
        },
      ),
    );
  }

  Widget _offers(BuildContext context) {
    final t = context.tokens;
    final offers = s.activeOffers;
    return Column(
      children: [
        _teamSummary(context),
        _marketTabs(context),
        Expanded(
          child: ListView(
            key: const ValueKey('ux07a-offers-scroll'),
            padding: const EdgeInsets.all(12),
            children: [
              _financePanel(context, [
                ('PAYROLL', formatMoneyAmount(s.confirmedPayroll)),
                ('RESERVED', formatMoneyAmount(s.pendingCapReserve)),
                ('CAP ROOM', formatMoneyAmount(s.capRoomAfterOffers)),
                ('ROSTER', '${s.rosterCount}/14'),
              ]),
              Text(
                offers.isEmpty
                    ? 'YOUR OFFERS'
                    : 'YOUR OFFERS (${offers.length})',
                style: _cond(context, 15, color: t.textMuted),
              ),
              const SizedBox(height: 2),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'Offers reserve first-year cap, cash and roster space until the round resolves.',
                  style: TextStyle(color: t.textSecondary, fontSize: 12),
                ),
              ),
              if (offers.isEmpty)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(30),
                    child: Column(
                      children: [
                        Icon(
                          Icons.assignment_outlined,
                          size: 42,
                          color: t.textMuted,
                        ),
                        const SizedBox(height: 10),
                        Text('NO ACTIVE OFFERS', style: _cond(context, 22)),
                        const SizedBox(height: 4),
                        Text(
                          'Offers you send during a round appear here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: t.textSecondary),
                        ),
                        const SizedBox(height: 8),
                        HardwoodSecondaryButton(
                          key: const ValueKey('ux07a-browse-market'),
                          label: 'Browse Market',
                          onPressed: () => _push(Ux07aPage.market),
                        ),
                      ],
                    ),
                  ),
                )
              else
                for (final offer in offers) _offerCard(context, offer),
            ],
          ),
        ),
      ],
    );
  }

  Widget _term(BuildContext context, String label, String value) {
    final t = context.tokens;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: t.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
          Text(value, maxLines: 1, style: _cond(context, 20)),
        ],
      ),
    );
  }

  Widget _offerCard(BuildContext context, Ux07aOfferFixture offer) {
    final t = context.tokens;
    final player = s.playerById(offer.playerId);
    return Container(
      key: ValueKey('ux07a-offer-${offer.playerId}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _headshot(player, 60),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      player.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _cond(context, 22),
                    ),
                    Text(
                      '${player.position.shortName} · ${player.age} yrs · POT ${player.potentialGrade}',
                      style: TextStyle(
                        color: t.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.hourglass_top,
                          size: 15,
                          color: t.statusWarningFg,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Pending · Interest: ${player.interest}',
                            style: TextStyle(
                              color: t.statusWarningFg,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              _ovr(context, player.overall, 34),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _term(
                context,
                'FIRST YEAR',
                formatMoneyAmount(offer.firstYearSalary),
              ),
              _term(context, 'TERM', _durationLabel(offer.years)),
              _term(context, 'TOTAL', formatMoneyAmount(offer.totalValue)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: HardwoodSecondaryButton(
                  key: ValueKey('ux07a-edit-${offer.playerId}'),
                  label: 'Edit Offer',
                  icon: Icons.edit_outlined,
                  onPressed: () {
                    s.beginEdit(offer);
                    _salaryController.text = '${offer.firstYearSalary}';
                    _push(Ux07aPage.negotiation);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppPressable(
                  key: ValueKey('ux07a-withdraw-${offer.playerId}'),
                  minHeight: 48,
                  onPressed: () => _confirmWithdraw(context, offer),
                  semanticLabel: 'Withdraw offer to ${player.name}',
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: t.statusDangerFg.withValues(alpha: 0.6),
                      ),
                      borderRadius: BorderRadius.circular(t.radiusMd),
                    ),
                    child: Text(
                      'WITHDRAW',
                      style: _cond(context, 16, color: t.statusDangerFg),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _confirmWithdraw(
    BuildContext context,
    Ux07aOfferFixture offer,
  ) async {
    final player = s.playerById(offer.playerId);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('ux07a-withdraw-confirmation'),
        title: const Text('Withdraw this offer?'),
        content: Text(
          '${player.name} · ${formatMoneyAmount(offer.firstYearSalary)} CU/year for ${_durationLabel(offer.years)}. '
          'This frees ${formatMoneyAmount(offer.firstYearSalary)} CU of reserved cap room.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep Offer'),
          ),
          FilledButton(
            key: const ValueKey('ux07a-confirm-withdraw'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Withdraw Offer'),
          ),
        ],
      ),
    );
    if (confirmed == true) s.withdraw(offer);
  }

  ({Color color, IconData icon, String label}) _outcomeStyle(
    HardwoodCommandTokens t,
    Ux07aResultRow row,
  ) {
    if (!row.ours) {
      return (color: t.textPrimary, icon: Icons.swap_horiz, label: 'Signed');
    }
    return switch (row.result) {
      Ux07aResult.signed => (
        color: t.statusSuccessFg,
        icon: Icons.check_circle_outline,
        label: 'Signed with your franchise',
      ),
      Ux07aResult.declined => (
        color: t.statusDangerFg,
        icon: Icons.cancel_outlined,
        label: 'Declined your offer',
      ),
      Ux07aResult.signedElsewhere => (
        color: t.statusWarningFg,
        icon: Icons.swap_horiz,
        label: 'Signed elsewhere',
      ),
      _ => (
        color: t.textSecondary,
        icon: Icons.error_outline,
        label: 'Offer unavailable',
      ),
    };
  }

  Widget _filterSegments(
    BuildContext context,
    List<String> options,
    String selected,
    ValueChanged<String> onChanged,
  ) {
    final t = context.tokens;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: t.borderSubtle),
        borderRadius: BorderRadius.circular(t.radiusControl),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          for (final option in options)
            _segment(
              context,
              key: ValueKey(
                'ux07a-results-filter-${option.split(' ').first.toLowerCase()}',
              ),
              label: option,
              selected: selected == option,
              onPressed: () => onChanged(option),
            ),
        ],
      ),
    );
  }

  Widget _results(BuildContext context) {
    final t = context.tokens;
    final rows = s.resultRows[s.resultsRound] ?? const <Ux07aResultRow>[];
    final ours = [
      for (final row in rows)
        if (row.ours) row,
    ];
    final through = [
      for (final entry in s.resultRows.entries)
        if (entry.key <= s.resultsRound)
          for (final row in entry.value)
            if (row.ours && row.result == Ux07aResult.signed) row,
    ];
    final annual = through.fold(0, (sum, row) => sum + row.salary);
    final selected = s.resultFilter;
    final visible = [
      for (final row in rows)
        if ((s.resultFranchiseName == 'All franchises' ||
                (row.destination?.name ?? '') == s.resultFranchiseName) &&
            switch (selected) {
              'Your Results' => row.ours,
              'League Signings' =>
                !row.ours || row.result == Ux07aResult.signedElsewhere,
              _ => true,
            })
          row,
    ];
    int count(Ux07aResult result) =>
        ours.where((row) => row.result == result).length;
    return Column(
      children: [
        _teamSummary(context),
        _marketTabs(context),
        Expanded(
          child: s.resolvedRounds == 0
              ? Center(
                  key: const ValueKey('ux07a-results-empty'),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.hourglass_empty,
                          size: 36,
                          color: t.textMuted,
                        ),
                        const SizedBox(height: 8),
                        Text('NO RESULTS YET', style: _cond(context, 22)),
                        Text(
                          'Resolve Round 1 to see which offers were accepted.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: t.textSecondary),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  key: const ValueKey('ux07a-results-scroll'),
                  padding: const EdgeInsets.all(12),
                  children: [
                    _financePanel(context, [
                      ('SIGNED', '${count(Ux07aResult.signed)}'),
                      ('DECLINED', '${count(Ux07aResult.declined)}'),
                      ('LOST', '${count(Ux07aResult.signedElsewhere)}'),
                      ('ANNUAL ADDED', formatMoneyAmount(annual)),
                      (
                        'CAP ROOM',
                        formatMoneyAmount(
                          Ux07aFixtures.startingCapRoom - annual,
                        ),
                      ),
                      (
                        'ROSTER',
                        '${Ux07aFixtures.startingRoster + through.length}/14',
                      ),
                    ]),
                    _filterSegments(
                      context,
                      const ['Your Results', 'League Signings', 'All Activity'],
                      selected,
                      (value) {
                        s.resultFilter = value;
                        s.notifyListeners();
                      },
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButton<int>(
                            key: const ValueKey('ux07a-results-round'),
                            isExpanded: true,
                            value: s.resultsRound,
                            items: [
                              for (var r = 1; r <= s.resolvedRounds; r++)
                                DropdownMenuItem(
                                  value: r,
                                  child: Text('Round $r'),
                                ),
                            ],
                            onChanged: (value) {
                              if (value != null) {
                                s.resultsRound = value;
                                s.notifyListeners();
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButton<String>(
                            key: const ValueKey('ux07a-results-franchise'),
                            isExpanded: true,
                            value: s.resultFranchiseName,
                            items: [
                              const DropdownMenuItem(
                                value: 'All franchises',
                                child: Text('All franchises'),
                              ),
                              for (final franchise in s.franchises)
                                DropdownMenuItem(
                                  value: franchise.name,
                                  child: Text(
                                    franchise.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (value) {
                              if (value != null) {
                                s.resultFranchiseName = value;
                                s.notifyListeners();
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    if (visible.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            'No market activity matches this filter.',
                          ),
                        ),
                      )
                    else
                      for (final row in visible) _resultCard(context, row),
                  ],
                ),
        ),
        if (s.round == 2 && !s.completed && s.resolvedRounds == 1)
          _resultsAction(
            const ValueKey('ux07a-view-round-2'),
            'View Round 2 Market',
            () => _push(Ux07aPage.finalMarket),
          ),
        if (s.completed)
          _resultsAction(
            const ValueKey('ux07a-view-completion'),
            'View Free Agency Completion',
            () => _push(Ux07aPage.completion),
          ),
      ],
    );
  }

  Widget _resultsAction(Key key, String label, VoidCallback onPressed) =>
      Container(
        decoration: BoxDecoration(
          color: context.tokens.bgCanvas,
          border: Border(
            top: BorderSide(color: context.tokens.hairlineDivider),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: HardwoodPrimaryCta(key: key, label: label, onPressed: onPressed),
      );

  Widget _resultCard(BuildContext context, Ux07aResultRow row) {
    final t = context.tokens;
    final player = row.player;
    final style = _outcomeStyle(t, row);
    final destination = row.destination;
    final showTerms =
        row.result == Ux07aResult.signed ||
        row.result == Ux07aResult.signedElsewhere ||
        row.result == Ux07aResult.declined;
    return Container(
      key: ValueKey('ux07a-result-${player.id}'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _headshot(player, 52),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  player.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _cond(context, 20),
                ),
                Text(
                  '${player.position.shortName} · ${player.age} yrs',
                  style: TextStyle(color: t.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Icon(style.icon, size: 16, color: style.color),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        style.label,
                        style: TextStyle(
                          color: style.color,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                if (destination != null &&
                    !(row.ours && row.result == Ux07aResult.signed))
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Row(
                      children: [
                        HardwoodFranchiseLogo(identity: destination, size: 20),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            destination.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (showTerms)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      '${formatMoneyAmount(row.salary)} CU/yr · ${_durationLabel(row.years)} · ${formatMoneyAmount(row.totalValue)} total',
                      style: TextStyle(
                        color: t.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          _ovr(context, player.overall, 30),
        ],
      ),
    );
  }

  Widget _completion(BuildContext context) {
    final t = context.tokens;
    final needed = s.standardNeeded;
    final ready = needed == 0;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: t.bgSurface,
            borderRadius: BorderRadius.circular(t.radiusMd),
            border: Border.all(color: t.borderSubtle),
          ),
          child: Row(
            children: [
              HardwoodFranchiseLogo(identity: s.franchise, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'FREE AGENCY COMPLETE',
                      style: _cond(context, 26, color: t.accentPrimary),
                    ),
                    Text(
                      s.franchise.name,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _financePanel(context, [
          ('SIGNED', '${s.confirmed.length}'),
          ('ADDED/YR', formatMoneyAmount(s.confirmedAnnual)),
          ('CAP ROOM', formatMoneyAmount(s.availableCapRoom)),
          ('ROSTER', '${s.rosterCount}/14'),
        ]),
        if (s.confirmed.isNotEmpty)
          _panel(
            context,
            title: 'YOUR SIGNINGS',
            child: Column(
              children: [
                for (final offer in s.confirmed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.playerById(offer.playerId).name,
                            style: _cond(context, 18),
                          ),
                        ),
                        Text(
                          '${formatMoneyAmount(offer.firstYearSalary)} CU · ${_durationLabel(offer.years)}',
                          style: TextStyle(color: t.textSecondary),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        _statusBanner(
          context,
          ready ? 'READY FOR THE SEASON' : 'ROSTER NEEDS PLAYERS',
          ready
              ? 'You have the 14 standard players required. Confirm the rest of your offseason checklist before tip-off.'
              : 'You need $needed more standard ${needed == 1 ? 'player' : 'players'} before starting the season. Review Team Needs to fill the roster within salary-cap and roster rules.',
          icon: ready
              ? Icons.check_circle_outline
              : Icons.warning_amber_rounded,
        ),
        const SizedBox(height: 10),
        HardwoodPrimaryCta(
          key: const ValueKey('ux07a-completion-action'),
          label: ready ? 'Review Season Readiness' : 'Review Team Needs',
          onPressed: () {
            s.careerHomeStage = ready ? 'Ready' : 'Roster shortage';
            s.notifyListeners();
            _push(Ux07aPage.careerHome);
          },
        ),
      ],
    );
  }

  Widget _careerHome(BuildContext context) {
    final t = context.tokens;

    final action = switch (s.careerHomeStage) {
      'Not started' => 'Enter Free Agency',
      'In progress' => 'Resume Free Agency',
      'Final round' => 'Enter Final Round',
      'Completed' => 'Review Market Results',
      'Roster shortage' => 'Review Team Needs',
      _ => 'Review Season Readiness',
    };
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        HardwoodSectionHeading(
          title: 'OFFSEASON ROADMAP',
          trailingLabel: 'SEASON 1',
        ),
        for (var i = 0; i < 4; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 7),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: t.bgSurface,
              borderRadius: BorderRadius.circular(t.radiusMd),
              border: Border.all(
                color: i == 2 ? t.accentPrimary : t.borderSubtle,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  i < 2
                      ? Icons.check_circle
                      : i == 2
                      ? Icons.sports_basketball
                      : Icons.circle_outlined,
                  color: i < 2
                      ? t.statusSuccess
                      : i == 2
                      ? t.accentPrimary
                      : t.textMuted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        [
                          'Draft',
                          'Rookie Signing',
                          'Free Agency',
                          'Tip-Off',
                        ][i],
                        style: TextStyle(
                          color: t.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        i == 2
                            ? s.careerHomeStage
                            : [
                                'All picks completed',
                                'AI decisions resolved',
                                'Market rounds and roster needs',
                                'Season readiness',
                              ][i],
                        style: TextStyle(color: t.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        _statusBanner(
          context,
          s.careerHomeStage.toUpperCase(),
          'The offseason roadmap shows your current stage and next action.',
          icon: Icons.flag_outlined,
        ),
        const SizedBox(height: 10),
        HardwoodPrimaryCta(
          key: const ValueKey('ux07a-home-action'),
          label: action,
          onPressed: () {
            if (s.careerHomeStage == 'Final round') {
              _push(Ux07aPage.finalMarket);
            } else if (s.careerHomeStage == 'Completed') {
              _push(Ux07aPage.results);
            } else if (s.careerHomeStage == 'Roster shortage' ||
                s.careerHomeStage == 'Ready') {
              _push(Ux07aPage.completion);
            } else {
              _push(Ux07aPage.market);
            }
          },
        ),
      ],
    );
  }

  /// The only bottom control: the contextual progression action. Market tabs
  /// live once, at the top.
  Widget _bottomAction(BuildContext context) {
    final t = context.tokens;
    return Container(
      key: const ValueKey('ux07a-bottom-action'),
      decoration: BoxDecoration(
        color: t.bgCanvas,
        border: Border(top: BorderSide(color: t.hairlineDivider)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: SafeArea(
        top: false,
        child: HardwoodPrimaryCta(
          key: const ValueKey('ux07a-advance'),
          label: s.round == 2
              ? 'Resolve Final Round'
              : 'Resolve Round ${s.round}',
          icon: Icons.skip_next,
          onPressed: () => _showAdvance(context),
        ),
      ),
    );
  }

  Future<void> _showAdvance(BuildContext context) async {
    final first = s.round == 1;
    final needed = s.standardNeeded;
    final outcome = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) {
        final t = context.tokens;
        return SafeArea(
          child: SingleChildScrollView(
            key: const ValueKey('ux07a-advance-sheet'),
            padding: EdgeInsets.fromLTRB(
              16,
              14,
              16,
              14 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  first ? 'RESOLVE ROUND 1?' : 'RESOLVE FINAL ROUND?',
                  style: _cond(context, 24),
                ),
                Text(
                  first
                      ? 'Round 1 of 2. Round 2 opens afterwards.'
                      : 'Round 2 of 2. Free Agency ends afterwards.',
                  style: TextStyle(
                    color: t.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                _valueRow(
                  'Offers sent',
                  s.offers.isEmpty
                      ? 'None'
                      : '${s.offers.length} ready to resolve',
                ),
                _cuRow(context, 'First-year cap reserved', s.pendingCapReserve),
                _valueRow(
                  'Roster',
                  needed == 0
                      ? '${s.rosterCount}/14 · minimum met'
                      : 'You need $needed more standard ${needed == 1 ? 'player' : 'players'}',
                ),
                const SizedBox(height: 6),
                Text(
                  'Each player accepts, declines or signs elsewhere. Accepted offers become contracts.',
                  style: TextStyle(color: t.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: HardwoodSecondaryButton(
                        key: const ValueKey('ux07a-review-offers'),
                        label: 'Review Offers',
                        onPressed: () => Navigator.pop(context, false),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: HardwoodPrimaryCta(
                        key: const ValueKey('ux07a-confirm-advance'),
                        label: first
                            ? 'Resolve Round 1'
                            : 'Complete Free Agency',
                        onPressed: () => Navigator.pop(context, true),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (outcome == true && mounted) {
      s.advanceRound();
      if (s.completed) {
        _push(Ux07aPage.completion);
      } else {
        _push(Ux07aPage.results);
      }
    }
  }

  void _openNegotiation(Ux07aPlayerFixture player) {
    s.selectedPlayerId = player.id;
    s.editingPlayerId = null;
    s.category = RosterCategory.standard;
    s.salary = player.askingSalary.clamp(
      FinancialRules.minimumSalary,
      FinancialRules.maximumSalary,
    );
    s.years = player.requestedYears.clamp(1, 4);
    _salaryController.text = '${s.salary}';
    s.notifyListeners();
    _push(Ux07aPage.negotiation);
  }

  Widget _section(BuildContext context, String title, String content) {
    final t = context.tokens;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
              color: t.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(content, style: TextStyle(color: t.textPrimary, height: 1.3)),
        ],
      ),
    );
  }

  Widget _statusBanner(
    BuildContext context,
    String title,
    String detail, {
    required IconData icon,
  }) {
    final t = context.tokens;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: t.bgElevated,
        borderRadius: BorderRadius.circular(t.radiusSm),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: t.accentSecondary),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
                Text(
                  detail,
                  style: TextStyle(
                    color: t.textSecondary,
                    fontSize: 12,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _valueRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
        Flexible(
          child: Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );

  Widget _cuRow(
    BuildContext context,
    String label,
    int value, {
    bool prominent = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: context.tokens.textSecondary),
          ),
        ),
        Flexible(child: _cuText(context, value, prominent: prominent)),
      ],
    ),
  );

  Widget _cuText(BuildContext context, int value, {bool prominent = false}) {
    final style = TextStyle(
      color: context.tokens.textPrimary,
      fontWeight: FontWeight.w800,
      fontSize: prominent ? 15 : 13,
    );
    return Semantics(
      label: '$value Credit Units',
      child: Text.rich(moneySpan(context, value, style: style)),
    );
  }

  void _push(Ux07aPage page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Ux07aPrototypeScreen(session: s, page: page),
      ),
    );
  }
}

/// Test-only investigation board: what the existing headshot component can
/// already do, and one isolated experiment beyond it. Not a production design.
class Ux07aHeadshotBoard extends StatelessWidget {
  const Ux07aHeadshotBoard({super.key, required this.session});

  final Ux07aPrototypeSession session;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final sample = [
      for (final index in const [1, 2, 3, 4, 6, 8]) session.players[index],
    ];
    Widget caption(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: t.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    return Scaffold(
      key: const ValueKey('ux07a-headshot-board'),
      appBar: AppBar(
        toolbarHeight: 52,
        title: Text('Headshot investigation', style: _cond(context, 22)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text(
            'Production HardwoodPlayerHeadshot only takes a franchise identity '
            'and a surface flag. It paints one silhouette. Column C is a '
            'test-only experiment built from fixture data.',
            style: TextStyle(color: t.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: caption('A. Production, no identity\n(R1 market)'),
              ),
              Expanded(
                child: caption('B. Production + former franchise\n(R2 market)'),
              ),
              Expanded(child: caption('C. Test-only experiment')),
            ],
          ),
          for (final player in sample)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: t.bgSurface,
                  borderRadius: BorderRadius.circular(t.radiusMd),
                  border: Border.all(color: t.borderSubtle),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        const HardwoodPlayerHeadshot(size: 84),
                        HardwoodPlayerHeadshot(
                          identity: player.previousFranchise,
                          size: 84,
                        ),
                        _ExperimentHeadshot(player: player, size: 84),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${player.name} · ${player.position.shortName} · OVR ${player.overall}',
                      style: _cond(context, 16),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Fixture-driven portrait: skin tone, hair and jersey number come from the
/// player id and the former franchise's existing colors.
class _ExperimentHeadshot extends StatelessWidget {
  const _ExperimentHeadshot({required this.player, required this.size});

  final Ux07aPlayerFixture player;
  final double size;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.square(size),
      painter: _ExperimentPainter(
        seed: player.id.hashCode.abs(),
        number: (player.overall + player.age) % 100,
        jersey:
            player.previousFranchise?.primaryColor ??
            context.tokens.textSecondary,
        trim:
            player.previousFranchise?.secondaryColor ??
            context.tokens.textPrimary,
        backdrop: context.tokens.bgElevated,
        numberStyle: _cond(
          context,
          size * 0.2,
          color: context.tokens.textPrimary,
        ),
      ),
    ),
  );
}

class _ExperimentPainter extends CustomPainter {
  _ExperimentPainter({
    required this.seed,
    required this.number,
    required this.jersey,
    required this.trim,
    required this.backdrop,
    required this.numberStyle,
  });

  final int seed;
  final int number;
  final Color jersey;
  final Color trim;
  final Color backdrop;
  final TextStyle numberStyle;

  // Test-only experiment palette (neutral skin tones and hair colors).
  static const _skin = [
    Color(0xFF8D5A3B),
    Color(0xFFC68A5E),
    Color(0xFF6B4129),
    Color(0xFFE0AC84),
    Color(0xFF4F2F1D),
  ];
  static const _hair = [
    Color(0xFF14110F),
    Color(0xFF2A1D14),
    Color(0xFF0B0B0C),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(w * 0.22),
    );
    canvas.save();
    canvas.clipRRect(rrect);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Color.lerp(backdrop, jersey, 0.22)!,
    );
    final skin = Paint()..color = _skin[seed % _skin.length];
    final hair = Paint()..color = _hair[(seed ~/ 7) % _hair.length];
    // Jersey torso with trim collar.
    final torso = Path()
      ..moveTo(w * 0.08, h * 1.02)
      ..quadraticBezierTo(w * 0.12, h * 0.66, w * 0.34, h * 0.6)
      ..lineTo(w * 0.66, h * 0.6)
      ..quadraticBezierTo(w * 0.88, h * 0.66, w * 0.92, h * 1.02)
      ..close();
    canvas.drawPath(torso, Paint()..color = jersey);
    canvas.drawRect(
      Rect.fromLTWH(w * 0.1, h * 0.93, w * 0.8, h * 0.05),
      Paint()..color = trim,
    );
    // Neck and head.
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.55),
        width: w * 0.16,
        height: h * 0.14,
      ),
      skin,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.36),
        width: w * 0.34,
        height: h * 0.4,
      ),
      skin,
    );
    // Hair style varies: fade cap or shaved.
    if (seed % 3 != 0) {
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(w * 0.5, h * 0.3),
          width: w * 0.36,
          height: h * 0.34,
        ),
        3.14159,
        3.14159,
        true,
        hair,
      );
    }
    final label = TextPainter(
      text: TextSpan(text: '$number', style: numberStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(canvas, Offset((w - label.width) / 2, h * 0.7));
    canvas.restore();
    canvas.drawRRect(
      rrect.deflate(0.75),
      Paint()
        ..color = jersey.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant _ExperimentPainter old) =>
      old.seed != seed || old.number != number || old.jersey != jersey;
}
