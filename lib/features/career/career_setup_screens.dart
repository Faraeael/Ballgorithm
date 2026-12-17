import 'package:flutter/material.dart';
import 'package:simulation_core/simulation_core.dart';

import '../../theme/hardwood_command_theme.dart';
import 'career_controller.dart';
import 'career_seed.dart';
import 'career_storage.dart';
import 'offseason_overview_screen.dart';
import 'widgets/hardwood_artwork.dart';
import 'widgets/hardwood_components.dart';
import 'widgets/hardwood_editorial_components.dart';

export 'career_seed.dart' show CareerSeedProvider, generateCareerSeed;

/// Default provider generating varied non-zero 31-bit career seeds.
int defaultCareerSeedProvider() => generateCareerSeed();

/// Screen 1: Select franchise from the 30 fictional teams.
class CareerSelectTeamScreen extends StatefulWidget {
  const CareerSelectTeamScreen({
    super.key,
    this.seedProvider = defaultCareerSeedProvider,
    this.careerStorage,
    this.careerController,
  });

  final CareerSeedProvider seedProvider;
  final GmCareerStorage? careerStorage;
  final GmCareerController? careerController;

  @override
  State<CareerSelectTeamScreen> createState() => _CareerSelectTeamScreenState();
}

class _CareerSelectTeamScreenState extends State<CareerSelectTeamScreen> {
  TeamSeed _selectedTeam = teamCatalog.first;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final selectedIdentity = HardwoodFranchiseCatalog.forTeamId(
      _selectedTeam.id,
      fallbackName: _selectedTeam.name,
      fallbackAbbreviation: _selectedTeam.abbreviation,
    );

    return Theme(
      data: buildHardwoodCommandTheme(franchise: selectedIdentity),
      child: Scaffold(
        backgroundColor: t.bgCanvas,
        appBar: AppBar(title: const Text('Choose Your Franchise')),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                children: [
                  HardwoodFranchiseHeader(
                    identity: selectedIdentity,
                    subtitle: 'Step 1 of 2 • Select 1 of 30 Franchises',
                  ),
                  Expanded(
                    child: ListView.builder(
                      key: const ValueKey('career-team-list'),
                      itemCount: teamCatalog.length,
                      itemBuilder: (context, index) {
                        final team = teamCatalog[index];
                        final isSelected = team.id == _selectedTeam.id;
                        final identity = HardwoodFranchiseCatalog.forTeamId(
                          team.id,
                          fallbackName: team.name,
                          fallbackAbbreviation: team.abbreviation,
                        );
                        return AppPressable(
                          key: ValueKey('career-team-option-${team.id}'),
                          onPressed: () => setState(() => _selectedTeam = team),
                          semanticLabel: 'Select ${team.name}',
                          minHeight: t.touchMin,
                          borderRadius: BorderRadius.circular(t.radiusSharp),
                          child: Container(
                            constraints: BoxConstraints(minHeight: t.touchMin),
                            padding: EdgeInsets.symmetric(
                              horizontal: t.space400,
                              vertical: t.space200,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? identity.matchupSurface
                                  : t.bgCanvas,
                              border: Border(
                                left: BorderSide(
                                  color: isSelected
                                      ? t.accentPrimary
                                      : Colors.transparent,
                                  width: 3,
                                ),
                                bottom: BorderSide(
                                  color: t.hairlineDivider,
                                  width: t.borderHairline,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                HardwoodFranchiseLogo(
                                  identity: identity,
                                  size: 36,
                                ),
                                SizedBox(width: t.space300),
                                Expanded(
                                  child: Text(
                                    team.name,
                                    style: type.bodyText.copyWith(
                                      color: isSelected
                                          ? t.textPrimary
                                          : t.textSecondary,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                                Text(
                                  team.abbreviation,
                                  style: type.secondaryLabel.copyWith(
                                    color: isSelected
                                        ? t.accentPrimary
                                        : t.textMuted,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Container(
                    padding: EdgeInsets.all(t.space400),
                    decoration: BoxDecoration(
                      color: t.bgSurface,
                      border: Border(
                        top: BorderSide(
                          color: t.hairlineDivider,
                          width: t.borderHairline,
                        ),
                      ),
                    ),
                    child: HardwoodPrimaryCta(
                      key: const ValueKey('next-situation-button'),
                      label: 'Next: Starting Situation',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => CareerSelectSituationScreen(
                              selectedTeam: _selectedTeam,
                              seedProvider: widget.seedProvider,
                              careerStorage: widget.careerStorage,
                              careerController: widget.careerController,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Screen 2: Select starting competitive situation.
class CareerSelectSituationScreen extends StatefulWidget {
  const CareerSelectSituationScreen({
    super.key,
    required this.selectedTeam,
    this.seedProvider = defaultCareerSeedProvider,
    this.careerStorage,
    this.careerController,
  });

  final TeamSeed selectedTeam;
  final CareerSeedProvider seedProvider;
  final GmCareerStorage? careerStorage;
  final GmCareerController? careerController;

  @override
  State<CareerSelectSituationScreen> createState() =>
      _CareerSelectSituationScreenState();
}

class _CareerSelectSituationScreenState
    extends State<CareerSelectSituationScreen> {
  FranchiseSituation _selectedSituation = FranchiseSituation.tanking;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final identity = HardwoodFranchiseCatalog.forTeamId(
      widget.selectedTeam.id,
      fallbackName: widget.selectedTeam.name,
      fallbackAbbreviation: widget.selectedTeam.abbreviation,
    );

    return Theme(
      data: buildHardwoodCommandTheme(franchise: identity),
      child: Scaffold(
        backgroundColor: t.bgCanvas,
        appBar: AppBar(title: const Text('Starting Situation')),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                children: [
                  HardwoodFranchiseHeader(
                    identity: identity,
                    subtitle: 'Step 2 of 2 • Set Starting Franchise Tier',
                  ),
                  Expanded(
                    child: ListView(
                      key: const ValueKey('career-situation-list'),
                      padding: EdgeInsets.all(t.space400),
                      children: [
                        for (final situation in FranchiseSituation.values)
                          _buildSituationRow(
                            context,
                            t,
                            type,
                            identity,
                            situation,
                          ),
                      ],
                    ),
                  ),
                  Container(
                    padding: EdgeInsets.all(t.space400),
                    decoration: BoxDecoration(
                      color: t.bgSurface,
                      border: Border(
                        top: BorderSide(
                          color: t.hairlineDivider,
                          width: t.borderHairline,
                        ),
                      ),
                    ),
                    child: HardwoodPrimaryCta(
                      key: const ValueKey('generate-career-preview-button'),
                      label: 'Preview Franchise & Roster',
                      onPressed: () {
                        final freshSeed = widget.seedProvider();
                        final request = CareerSetupRequest(
                          selectedTeamId: TeamId(widget.selectedTeam.id),
                          selectedSituation: _selectedSituation,
                          seed: freshSeed,
                        );
                        final result = const CareerSetupService().generate(
                          request,
                        );
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => CareerLeaguePreviewScreen(
                              result: result,
                              careerStorage: widget.careerStorage,
                              careerController: widget.careerController,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSituationRow(
    BuildContext context,
    HardwoodCommandTokens t,
    HardwoodTypography type,
    HardwoodFranchiseIdentity identity,
    FranchiseSituation situation,
  ) {
    final isSelected = situation == _selectedSituation;
    return Padding(
      padding: EdgeInsets.only(bottom: t.space300),
      child: AppPressable(
        key: ValueKey('situation-card-${situation.jsonValue}'),
        onPressed: () => setState(() => _selectedSituation = situation),
        semanticLabel: situation.displayName,
        minHeight: t.touchMin,
        borderRadius: BorderRadius.circular(t.radiusControl),
        child: Container(
          padding: EdgeInsets.all(t.space400),
          decoration: BoxDecoration(
            color: isSelected ? identity.matchupSurface : t.bgSurface,
            borderRadius: BorderRadius.circular(t.radiusControl),
            border: Border.all(
              color: isSelected ? t.accentPrimary : t.hairlineDivider,
              width: isSelected ? t.borderAccent : t.borderHairline,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      situation.displayName,
                      style: type.screenTitle.copyWith(
                        color: isSelected ? t.accentPrimary : t.textPrimary,
                      ),
                    ),
                  ),
                  SizedBox(width: t.space200),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: t.space200,
                      vertical: t.space100,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected ? t.accentPrimary : t.bgElevated,
                      borderRadius: BorderRadius.circular(t.radiusSharp),
                    ),
                    child: Text(
                      'Pick #${situation.userOpeningDraftPick}',
                      style: type.secondaryLabel.copyWith(
                        color: isSelected ? t.accentPrimaryFg : t.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: t.space200),
              Text(
                situation.description,
                style: type.bodyText.copyWith(color: t.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Screen 3: Generated 30-team league and player roster preview with persistent Start CTA.
class CareerLeaguePreviewScreen extends StatefulWidget {
  const CareerLeaguePreviewScreen({
    super.key,
    required this.result,
    this.careerStorage,
    this.careerController,
  });

  final CareerSetupResult result;
  final GmCareerStorage? careerStorage;
  final GmCareerController? careerController;

  @override
  State<CareerLeaguePreviewScreen> createState() =>
      _CareerLeaguePreviewScreenState();
}

class _CareerLeaguePreviewScreenState extends State<CareerLeaguePreviewScreen> {
  bool _starting = false;
  bool _saveFailed = false;

  CareerSetupResult get result => widget.result;
  GmCareerStorage? get careerStorage => widget.careerStorage;
  GmCareerController? get careerController => widget.careerController;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final team = result.selectedTeam;
    final situation = result.selectedSituation;
    final profiles = result.careerProfiles;
    final identity = HardwoodFranchiseCatalog.forTeamId(
      team.id.value,
      fallbackName: team.name,
      fallbackAbbreviation: team.abbreviation,
    );

    return Theme(
      data: buildHardwoodCommandTheme(franchise: identity),
      child: Scaffold(
        backgroundColor: t.bgCanvas,
        appBar: AppBar(title: const Text('Franchise Preview')),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                children: [
                  HardwoodFranchiseHeader(
                    identity: identity,
                    subtitle:
                        '${situation.displayName} • Opening Pick #${result.userOpeningDraftPick}',
                  ),
                  Expanded(
                    child: ListView(
                      key: const ValueKey('career-preview-scroll'),
                      padding: EdgeInsets.all(t.space400),
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Pre-Draft League Generated',
                                overflow: TextOverflow.ellipsis,
                                style: type.secondaryLabel.copyWith(
                                  color: t.accentSecondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            SizedBox(width: t.space200),
                            Text(
                              '#${result.seed}',
                              key: const ValueKey('career-seed-display'),
                              style: type.secondaryLabel.copyWith(
                                color: t.textMuted,
                              ),
                            ),
                          ],
                        ),
                        const HardwoodSectionHeading(
                          title: 'Initial Roster (12 Players)',
                        ),
                        for (var i = 0; i < team.players.length; i++) ...[
                          () {
                            final player = team.players[i];
                            final profile = profiles.forPlayer(player.id);
                            final overall = player.attributes.overallRating;
                            return HardwoodRosterRow(
                              position: player.position.shortName,
                              playerName: player.fullName,
                              contractSummary:
                                  'Age ${profile?.age ?? "-"} • ${profile?.trajectory.displayName ?? "-"}',
                              overall: overall,
                              potential: profile?.potential ?? overall,
                            );
                          }(),
                        ],
                        const HardwoodSectionHeading(
                          title: '30-Team Competitive Tiers',
                        ),
                        HardwoodInfoRow(
                          label: 'Championship Contenders',
                          value:
                              '${result.league.teams.where((tm) => tm.situation == FranchiseSituation.contender).length} / 5',
                        ),
                        HardwoodInfoRow(
                          label: 'Playoff Teams',
                          value:
                              '${result.league.teams.where((tm) => tm.situation == FranchiseSituation.playoff).length} / 9',
                        ),
                        HardwoodInfoRow(
                          label: 'Play-In Contenders',
                          value:
                              '${result.league.teams.where((tm) => tm.situation == FranchiseSituation.playIn).length} / 9',
                        ),
                        HardwoodInfoRow(
                          label: 'Tanking Teams',
                          value:
                              '${result.league.teams.where((tm) => tm.situation == FranchiseSituation.tanking).length} / 7',
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: EdgeInsets.all(t.space400),
                    decoration: BoxDecoration(
                      color: t.bgSurface,
                      border: Border(
                        top: BorderSide(
                          color: t.hairlineDivider,
                          width: t.borderHairline,
                        ),
                      ),
                    ),
                    child: HardwoodPrimaryCta(
                      key: const ValueKey('start-career-button'),
                      label: 'Start GM Career',
                      isBusy: _starting,
                      onPressed: _starting || _saveFailed
                          ? null
                          : () => _handleStartCareer(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleStartCareer(BuildContext context) async {
    if (_starting || _saveFailed) return;
    try {
      final storage =
          careerController?.storage ??
          careerStorage ??
          InMemoryGmCareerStorage();
      final hasExisting = await storage.hasSave();
      if (!context.mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            hasExisting
                ? 'Replace Existing Career?'
                : 'Confirm GM Career Creation',
          ),
          content: Text(
            hasExisting
                ? 'A GM Career save already exists. Starting a new career will replace your current active save, while retaining a recoverable backup of your previous career and its historical archives.\n\nDo you want to replace your existing career?'
                : 'Start GM Career with the ${result.selectedTeam.name}?\n\n'
                      'Starting Situation: ${result.selectedSituation.displayName}\n'
                      'Guaranteed Opening Draft Pick: #${result.userOpeningDraftPick}',
          ),
          actions: [
            TextButton(
              key: ValueKey(
                hasExisting
                    ? 'cancel-overwrite-career-button'
                    : 'cancel-start-career-button',
              ),
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: ValueKey(
                hasExisting
                    ? 'confirm-overwrite-career-button'
                    : 'confirm-start-career-button',
              ),
              style: hasExisting
                  ? FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.error,
                    )
                  : null,
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(hasExisting ? 'Replace Career' : 'Confirm & Start'),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
      setState(() => _starting = true);

      if (careerController != null) {
        await careerController!.startCareer(result);
        if (careerController!.errorMessage != null) {
          throw StateError(careerController!.errorMessage!);
        }
        if (!context.mounted) return;
        Navigator.of(context).popUntil((route) => route.isFirst);
        return;
      }
      final newCareer = GmCareer.fromSetupResult(result);
      final encoded = GmCareerCodec.encode(newCareer);
      if (storage is FileGmCareerStorage) {
        await storage.replaceActiveCareer(encoded);
      } else if (storage is InMemoryGmCareerStorage) {
        await storage.replaceActiveCareer(encoded);
      } else {
        await storage.write(encoded);
      }
      if (!context.mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => GmOffseasonOverviewRoute(storage: storage),
        ),
        (route) => route.isFirst,
      );
    } catch (error) {
      if (!context.mounted) return;
      setState(() => _saveFailed = true);
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Career Save Error'),
          content: Text(
            '$error\n\nNo retry was attempted. Return to the main menu and reload the saved career before trying again.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }
}
