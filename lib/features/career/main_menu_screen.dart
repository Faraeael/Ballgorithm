import 'package:flutter/material.dart';
import 'package:simulation_core/simulation_core.dart';

import '../../theme/hardwood_command_theme.dart';
import '../game/game_runner.dart';
import '../season/franchise_select_screen.dart';
import '../season/season_controller.dart';
import 'career_controller.dart';
import 'career_setup_screens.dart';
import 'career_storage.dart';
import 'career_ui_labels.dart';
import 'widgets/hardwood_artwork.dart';
import 'widgets/hardwood_components.dart';

/// Primary launch menu prioritizing the 30-team GM Career while preserving
/// Classic 8-Team Season (M007) as a secondary entry.
class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({
    super.key,
    required this.league,
    required this.seasonController,
    required this.careerController,
    required this.careerStorage,
    this.gameRunner,
    this.seedProvider = defaultCareerSeedProvider,
    required this.onContinueCareer,
  });

  final League league;
  final SeasonController seasonController;
  final GmCareerController careerController;
  final GmCareerStorage careerStorage;
  final GameRunner? gameRunner;
  final CareerSeedProvider seedProvider;
  final VoidCallback onContinueCareer;

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> {
  String? _localStorageError;
  bool _checkingNewCareer = false;

  Future<void> _handleNewCareer(BuildContext context) async {
    if (_checkingNewCareer) return;
    setState(() {
      _checkingNewCareer = true;
      _localStorageError = null;
    });
    try {
      final hasSave = await widget.careerStorage.hasSave();
      if (!context.mounted) return;
      setState(() => _checkingNewCareer = false);
      if (hasSave || widget.careerController.hasCareer) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => _HardwoodReplaceCareerDialog(),
        );
        if (confirmed != true || !context.mounted) return;
      }

      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => CareerSelectTeamScreen(
            seedProvider: widget.seedProvider,
            careerStorage: widget.careerStorage,
            careerController: widget.careerController,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _localStorageError =
            'Cannot verify existing career storage safely: $error';
      });
    } finally {
      if (mounted) {
        setState(() => _checkingNewCareer = false);
      }
    }
  }

  void _openClassicMode(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => FranchiseSelectScreen(
          league: widget.league,
          controller: widget.seasonController,
          careerController: widget.careerController,
          careerStorage: widget.careerStorage,
          seedProvider: widget.seedProvider,
          onResumeCareer: () {
            Navigator.of(context).pop();
            widget.onContinueCareer();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;

    return ListenableBuilder(
      listenable: widget.careerController,
      builder: (context, _) {
        final career = widget.careerController.career;
        final error =
            _localStorageError ?? widget.careerController.errorMessage;
        final hasCareer = career != null;
        final activeIdentity = hasCareer
            ? HardwoodFranchiseCatalog.forTeamId(
                career.userFranchiseId.value,
                fallbackName: career.userTeam.name,
                fallbackAbbreviation: career.userTeam.abbreviation,
              )
            : HardwoodFranchiseCatalog.auroraComets;

        return Theme(
          data: buildHardwoodCommandTheme(franchise: activeIdentity),
          child: Scaffold(
            backgroundColor: t.bgCanvas,
            body: HardwoodArenaBackdrop(
              child: SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      padding: EdgeInsets.symmetric(
                        horizontal: t.space400,
                        vertical: t.space400,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: (constraints.maxHeight - t.space400 * 2)
                              .clamp(0.0, double.infinity),
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 460),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: EdgeInsets.only(top: t.space400),
                                  child: const BallgorithmWordmark(),
                                ),
                                SizedBox(height: t.space600),
                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (error != null) ...[
                                      _StorageErrorBanner(
                                        error: error,
                                        isLoading:
                                            widget.careerController.isLoading,
                                        onRetry: () {
                                          setState(
                                            () => _localStorageError = null,
                                          );
                                          widget.careerController.loadCareer();
                                        },
                                      ),
                                      SizedBox(height: t.space400),
                                    ],
                                    if (hasCareer) ...[
                                      _ActiveFranchisePanel(
                                        career: career,
                                        identity: activeIdentity,
                                        summary: _careerSummarySubtitle(career),
                                        recordPair: _careerRecordText(career),
                                        onContinue: widget.onContinueCareer,
                                      ),
                                      SizedBox(height: t.space300),
                                      _MenuActionRow(
                                        key: const ValueKey(
                                          'open-career-preview',
                                        ),
                                        label: _checkingNewCareer
                                            ? 'Checking Local Save…'
                                            : 'Start New Franchise',
                                        accent: true,
                                        enabled: !_checkingNewCareer,
                                        onTap: () => _handleNewCareer(context),
                                      ),
                                    ] else ...[
                                      HardwoodPrimaryCta(
                                        key: const ValueKey(
                                          'open-career-preview',
                                        ),
                                        label: 'Start New Franchise',
                                        isBusy: _checkingNewCareer,
                                        onPressed: _checkingNewCareer
                                            ? null
                                            : () => _handleNewCareer(context),
                                      ),
                                      SizedBox(height: t.space300),
                                      Text(
                                        'Draft, manage contracts, and guide a 30-team franchise across 82-game seasons.',
                                        style: type.bodyText.copyWith(
                                          color: t.textSecondary,
                                        ),
                                      ),
                                      SizedBox(height: t.space300),
                                    ],
                                    _MenuActionRow(
                                      key: const ValueKey(
                                        'open-classic-mode-button',
                                      ),
                                      label: 'Classic Season',
                                      accent: false,
                                      enabled: true,
                                      onTap: () => _openClassicMode(context),
                                    ),
                                    SizedBox(height: t.space100),
                                    Text(
                                      '8-team single-season mode • Offline Local Save',
                                      style: type.secondaryLabel.copyWith(
                                        color: t.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _careerSummarySubtitle(GmCareer career) {
    final phase = CareerUiLabels.phaseName(career.phase);
    final season = career.regularSeasonState;
    if (season == null) {
      return 'Season ${career.currentYear} • $phase';
    }
    return 'Season ${career.currentYear} • Round ${season.completedRounds} • $phase';
  }

  String? _careerRecordText(GmCareer career) {
    final season = career.regularSeasonState;
    if (season == null) return null;
    final ranked = season.standings.ranked;
    final idx = ranked.indexWhere(
      (row) => row.teamId == career.userFranchiseId,
    );
    if (idx == -1) return null;
    final row = ranked[idx];
    return '${row.wins}–${row.losses}';
  }
}

class _ActiveFranchisePanel extends StatelessWidget {
  const _ActiveFranchisePanel({
    required this.career,
    required this.identity,
    required this.summary,
    required this.recordPair,
    required this.onContinue,
  });

  final GmCareer career;
  final HardwoodFranchiseIdentity identity;
  final String summary;
  final String? recordPair;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    return Container(
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border(
          top: BorderSide(color: t.accentPrimary, width: t.borderAccent),
          bottom: BorderSide(color: t.hairlineDivider, width: t.borderHairline),
          left: BorderSide(color: t.hairlineDivider, width: t.borderHairline),
          right: BorderSide(color: t.hairlineDivider, width: t.borderHairline),
        ),
      ),
      padding: EdgeInsets.all(t.space400),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HardwoodFranchiseLogo(identity: identity, size: 46),
              SizedBox(width: t.space300),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ACTIVE FRANCHISE',
                      style: type.secondaryLabel.copyWith(
                        color: t.textSecondary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      career.userTeam.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.screenTitle.copyWith(color: t.textPrimary),
                    ),
                  ],
                ),
              ),
              if (recordPair != null) ...[
                SizedBox(width: t.space200),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      recordPair!,
                      style: type.largeStatistic.copyWith(
                        color: t.accentPrimary,
                      ),
                    ),
                    Text(
                      'S${career.currentYear}',
                      style: type.secondaryLabel.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          SizedBox(height: t.space200),
          Text(
            summary,
            style: type.secondaryLabel.copyWith(color: t.textSecondary),
          ),
          SizedBox(height: t.space400),
          HardwoodPrimaryCta(
            key: const ValueKey('continue-gm-career-button'),
            label: 'Continue Career',
            onPressed: onContinue,
          ),
        ],
      ),
    );
  }
}

class _MenuActionRow extends StatelessWidget {
  const _MenuActionRow({
    super.key,
    required this.label,
    required this.accent,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool accent;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    return AppPressable(
      onPressed: enabled ? onTap : null,
      enabled: enabled,
      semanticLabel: label,
      minHeight: t.touchMin,
      borderRadius: BorderRadius.circular(t.radiusSharp),
      child: Container(
        constraints: BoxConstraints(minHeight: t.touchMin),
        padding: EdgeInsets.symmetric(vertical: t.space300),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: t.hairlineDivider, width: t.borderHairline),
            bottom: BorderSide(
              color: t.hairlineDivider,
              width: t.borderHairline,
            ),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                label,
                style: type.bodyText.copyWith(
                  color: accent ? t.textPrimary : t.textSecondary,
                  fontWeight: accent ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 15,
                ),
              ),
            ),
            Text(
              '→',
              style: type.bodyText.copyWith(
                color: accent ? t.accentPrimary : t.textMuted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StorageErrorBanner extends StatelessWidget {
  const _StorageErrorBanner({
    required this.error,
    required this.isLoading,
    required this.onRetry,
  });

  final String error;
  final bool isLoading;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    return Container(
      key: const ValueKey('main-menu-storage-error'),
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: t.statusDangerBg,
        borderRadius: BorderRadius.circular(t.radiusControl),
        border: Border.all(color: t.statusDanger, width: t.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Save Storage Notice',
            style: type.sectionHeading.copyWith(color: t.statusDangerFg),
          ),
          SizedBox(height: t.space100),
          Text(error, style: type.bodyText.copyWith(color: t.textPrimary)),
          SizedBox(height: t.space300),
          HardwoodSecondaryButton(
            key: const ValueKey('main-menu-retry-load'),
            label: 'Retry Load Saved Career',
            onPressed: isLoading ? null : onRetry,
          ),
        ],
      ),
    );
  }
}

class _HardwoodReplaceCareerDialog extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    return Dialog(
      backgroundColor: t.bgElevated,
      insetPadding: EdgeInsets.all(t.space400),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(t.radiusControl),
        side: BorderSide(color: t.borderSubtle),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: context.componentTokens.dialogMaxWidth,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(height: 2, color: t.statusDanger),
            Padding(
              padding: EdgeInsets.all(t.space400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Replace Existing Career?',
                    style: type.screenTitle.copyWith(color: t.textPrimary),
                  ),
                  SizedBox(height: t.space200),
                  Text(
                    'A saved GM Career already exists. Starting a new franchise will replace your active save when you confirm creation, while retaining a recoverable backup.',
                    style: type.bodyText.copyWith(color: t.textSecondary),
                  ),
                  SizedBox(height: t.space400),
                  Row(
                    children: [
                      Expanded(
                        child: HardwoodSecondaryButton(
                          key: const ValueKey('cancel-new-career-replace'),
                          label: 'Cancel',
                          onPressed: () => Navigator.of(context).pop(false),
                        ),
                      ),
                      SizedBox(width: t.space200),
                      Expanded(
                        child: HardwoodPrimaryCta(
                          key: const ValueKey('confirm-new-career-replace'),
                          label: 'Continue',
                          onPressed: () => Navigator.of(context).pop(true),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
