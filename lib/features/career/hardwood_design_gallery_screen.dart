import 'package:flutter/material.dart';

import '../../theme/hardwood_command_theme.dart';
import 'widgets/hardwood_artwork.dart';
import 'widgets/hardwood_components.dart';
import 'widgets/hardwood_editorial_components.dart';

/// Isolated Hardwood Design System & Component Gallery (UX-04A).
///
/// Uses illustrative data only and is intentionally excluded from the
/// default production entry point.
class HardwoodDesignGalleryScreen extends StatefulWidget {
  const HardwoodDesignGalleryScreen({
    super.key,
    this.initialFranchise = HardwoodFranchiseCatalog.auroraComets,
  });

  final HardwoodFranchiseIdentity initialFranchise;

  @override
  State<HardwoodDesignGalleryScreen> createState() =>
      _HardwoodDesignGalleryScreenState();
}

class _HardwoodDesignGalleryScreenState
    extends State<HardwoodDesignGalleryScreen> {
  late HardwoodFranchiseIdentity _franchise;
  HardwoodNavDestination _selectedNav = HardwoodNavDestination.home;
  HardwoodRosterSortColumn _sortColumn = HardwoodRosterSortColumn.overall;
  bool _sortAscending = false;
  int _simClicks = 0;

  @override
  void initState() {
    super.initState();
    _franchise = widget.initialFranchise;
  }

  void _toggleSort(HardwoodRosterSortColumn column) {
    setState(() {
      if (_sortColumn == column) {
        _sortAscending = !_sortAscending;
      } else {
        _sortColumn = column;
        _sortAscending = column == HardwoodRosterSortColumn.name;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeTheme = buildHardwoodCommandTheme(franchise: _franchise);
    return Theme(
      data: activeTheme,
      child: Builder(
        builder: (context) {
          final t = context.tokens;
          final type = context.typeScale;

          return Scaffold(
            backgroundColor: t.bgCanvas,
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  HardwoodFranchiseHeader(
                    identity: _franchise,
                    subtitle: 'Season 1 • Round 24 of 82 • 14-10 (#12 of 30)',
                    onMenuPressed: () {
                      setState(() {
                        _franchise =
                            _franchise.teamId ==
                                HardwoodFranchiseCatalog.auroraComets.teamId
                            ? HardwoodFranchiseCatalog.ironvaleForge
                            : HardwoodFranchiseCatalog.auroraComets;
                      });
                    },
                  ),
                  Expanded(
                    child: ListView(
                      key: const ValueKey('hardwood-gallery-scroll'),
                      padding: EdgeInsets.zero,
                      children: [
                        HardwoodMatchupHero(
                          awayTeam: HardwoodFranchiseCatalog.auroraComets,
                          homeTeam: HardwoodFranchiseCatalog.ironvaleForge,
                          awayRecord: '14-10 • #12',
                          homeRecord: '16-8 • #6',
                          roundLabel: 'ROUND 25 • AWAY',
                          matchupTag: 'ILLUSTRATIVE',
                        ),
                        Padding(
                          padding: EdgeInsets.all(t.space400),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const BallgorithmWordmark(
                                subtitle:
                                    'HARDWOOD DESIGN SYSTEM • ILLUSTRATIVE',
                                scale: 0.85,
                              ),
                              SizedBox(height: t.space300),
                              Wrap(
                                spacing: t.space200,
                                runSpacing: t.space200,
                                children: [
                                  _FranchiseChip(
                                    key: const ValueKey('gallery-switch-aur'),
                                    identity:
                                        HardwoodFranchiseCatalog.auroraComets,
                                    selected:
                                        _franchise.teamId ==
                                        HardwoodFranchiseCatalog
                                            .auroraComets
                                            .teamId,
                                    onTap: () => setState(
                                      () => _franchise =
                                          HardwoodFranchiseCatalog.auroraComets,
                                    ),
                                  ),
                                  _FranchiseChip(
                                    key: const ValueKey('gallery-switch-irv'),
                                    identity:
                                        HardwoodFranchiseCatalog.ironvaleForge,
                                    selected:
                                        _franchise.teamId ==
                                        HardwoodFranchiseCatalog
                                            .ironvaleForge
                                            .teamId,
                                    onTap: () => setState(
                                      () =>
                                          _franchise = HardwoodFranchiseCatalog
                                              .ironvaleForge,
                                    ),
                                  ),
                                ],
                              ),
                              const HardwoodSectionHeading(
                                title: 'Tactical Starting Five',
                                trailingLabel: 'Illustrative',
                              ),
                              HardwoodTacticalCourt(
                                height: 156,
                                overlay: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: Padding(
                                    padding: EdgeInsets.all(t.space200),
                                    child: Wrap(
                                      spacing: t.space200,
                                      runSpacing: t.space200,
                                      alignment: WrapAlignment.center,
                                      children: const [
                                        HardwoodCourtPlayerMarker(
                                          slotLabel: 'PG',
                                          surname: 'Whitlock',
                                          overall: 49,
                                        ),
                                        HardwoodCourtPlayerMarker(
                                          slotLabel: 'SG',
                                          surname: 'Castellan',
                                          overall: 54,
                                        ),
                                        HardwoodCourtPlayerMarker(
                                          slotLabel: 'SF',
                                          surname: 'Cortez',
                                          overall: 47,
                                        ),
                                        HardwoodCourtPlayerMarker(
                                          slotLabel: 'PF',
                                          surname: 'Abernathy',
                                          overall: 50,
                                        ),
                                        HardwoodCourtPlayerMarker(
                                          slotLabel: 'C',
                                          surname: 'Benson',
                                          overall: 48,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const HardwoodSectionHeading(
                                title: 'Player Card Header & Stats',
                              ),
                              HardwoodPlayerHeader(
                                identity: _franchise,
                                playerName: 'Nadir Abernathy',
                                positionAndAge:
                                    'Power Forward • Age 20 • Standard',
                                contractLine: '1,100 CU / yr • 2y Remaining',
                                overall: 50,
                                jerseyNumber: 5,
                                portraitStyle:
                                    HardwoodPortraitStyle.stretchForward,
                              ),
                              const HardwoodStatGroup(
                                items: [
                                  HardwoodStatItem(label: 'PPG', value: '9.4'),
                                  HardwoodStatItem(label: 'RPG', value: '6.8'),
                                  HardwoodStatItem(label: 'BPG', value: '1.3'),
                                  HardwoodStatItem(
                                    label: 'FG%',
                                    value: '48.2%',
                                  ),
                                ],
                              ),
                              const HardwoodSectionHeading(
                                title: 'Representative Artwork Set',
                              ),
                              Wrap(
                                spacing: t.space300,
                                runSpacing: t.space300,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  const HardwoodFranchiseLogo(
                                    identity:
                                        HardwoodFranchiseCatalog.auroraComets,
                                    size: 48,
                                  ),
                                  const HardwoodFranchiseLogo(
                                    identity:
                                        HardwoodFranchiseCatalog.ironvaleForge,
                                    size: 48,
                                  ),
                                  HardwoodJerseyGraphic(
                                    identity: _franchise,
                                    number: 5,
                                    width: 58,
                                    height: 68,
                                  ),
                                  HardwoodPlayerPortrait(
                                    identity: _franchise,
                                    jerseyNumber: 3,
                                    style: HardwoodPortraitStyle.playmaker,
                                    size: 48,
                                  ),
                                  HardwoodPlayerPortrait(
                                    identity: _franchise,
                                    jerseyNumber: 11,
                                    style: HardwoodPortraitStyle.sharpshooter,
                                    size: 48,
                                  ),
                                  HardwoodPlayerPortrait(
                                    identity: _franchise,
                                    jerseyNumber: 24,
                                    style: HardwoodPortraitStyle.wingDefender,
                                    size: 48,
                                  ),
                                  HardwoodPlayerPortrait(
                                    identity: _franchise,
                                    jerseyNumber: 33,
                                    style: HardwoodPortraitStyle.rimProtector,
                                    size: 48,
                                  ),
                                ],
                              ),
                              const HardwoodSectionHeading(
                                title: 'Alerts & Hairline Info Rows',
                              ),
                              HardwoodActionableWarning(
                                title: 'Roster Below Minimum (13 / 14)',
                                detail:
                                    'Sign one free agent to restore game-day eligibility.',
                                actionLabel: 'Open Free Agency',
                                onActionPressed: () {},
                              ),
                              SizedBox(height: t.space200),
                              HardwoodInfoRow(
                                label: 'Incoming Trade Offers',
                                subtitle: '2 proposals awaiting review',
                                value: 'Review →',
                                valueColor: t.accentPrimary,
                              ),
                              const HardwoodInfoRow(
                                label: 'Trade Deadline',
                                value: '31 rounds left (Round 55)',
                              ),
                              const HardwoodSectionHeading(
                                title: 'Cap & Commitments',
                              ),
                              const HardwoodFinancialSummary(
                                salaryCap: 41000,
                                committedPayroll: 28450,
                                deadSalary: 1200,
                                capSpace: 12550,
                              ),
                              const HardwoodSectionHeading(
                                title: 'Compact Roster Table',
                              ),
                              HardwoodRosterTableHeader(
                                activeColumn: _sortColumn,
                                ascending: _sortAscending,
                                onSort: _toggleSort,
                              ),
                              HardwoodRosterRow(
                                position: 'PF',
                                playerName: 'Nadir Abernathy',
                                contractSummary: '1,100 CU • 2y',
                                overall: 50,
                                delta: 3,
                                showHeadshot: true,
                                onTap: () {},
                              ),
                              HardwoodRosterRow(
                                position: 'SG',
                                playerName: 'Darian Castellan',
                                contractSummary: '2,400 CU • 3y',
                                overall: 76,
                                delta: 1,
                                showHeadshot: true,
                                onTap: () {},
                              ),
                              HardwoodRosterRow(
                                position: 'C',
                                playerName: 'Marcus Benson',
                                contractSummary: '1,800 CU • 1y',
                                overall: 66,
                                delta: -2,
                                showHeadshot: true,
                                onTap: () {},
                              ),
                              const HardwoodSectionHeading(
                                title: 'Progression Controls',
                              ),
                              Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: HardwoodPrimaryCta(
                                      key: const ValueKey(
                                        'gallery-primary-cta',
                                      ),
                                      label: _simClicks == 0
                                          ? 'Play Next Round'
                                          : 'Round Queued ($_simClicks)',
                                      onPressed: () =>
                                          setState(() => _simClicks++),
                                    ),
                                  ),
                                  SizedBox(width: t.space200),
                                  Expanded(
                                    flex: 2,
                                    child: HardwoodSecondaryButton(
                                      key: const ValueKey(
                                        'gallery-open-dialog',
                                      ),
                                      label: 'Confirm Dialog',
                                      onPressed: () {
                                        showDialog<void>(
                                          context: context,
                                          builder: (dialogContext) =>
                                              HardwoodConfirmationDialog(
                                                title: 'Confirm Player Release',
                                                message:
                                                    'Current-year guaranteed salary remains on payroll.',
                                                confirmLabel: 'Release Player',
                                                onConfirm: () => Navigator.of(
                                                  dialogContext,
                                                ).pop(),
                                              ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: t.space200),
                              Text(
                                'Typography: BarlowCondensed (Display) + Barlow (UI/Tabular)',
                                style: type.secondaryLabel.copyWith(
                                  color: t.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  HardwoodBottomNavBar(
                    selected: _selectedNav,
                    onSelected: (dest) => setState(() => _selectedNav = dest),
                    disabledDestinations: const <HardwoodNavDestination>{},
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FranchiseChip extends StatelessWidget {
  const _FranchiseChip({
    super.key,
    required this.identity,
    required this.selected,
    required this.onTap,
  });

  final HardwoodFranchiseIdentity identity;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    return AppPressable(
      onPressed: onTap,
      semanticLabel: 'Select ${identity.name} theme',
      minHeight: 40,
      borderRadius: BorderRadius.circular(t.radiusControl),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: t.space300,
          vertical: t.space200,
        ),
        decoration: BoxDecoration(
          color: selected ? identity.matchupSurface : t.bgSurface,
          borderRadius: BorderRadius.circular(t.radiusControl),
          border: Border.all(
            color: selected ? t.accentPrimary : t.borderSubtle,
            width: selected ? t.borderAccent : t.borderHairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            HardwoodFranchiseLogo(identity: identity, size: 22),
            SizedBox(width: t.space200),
            Text(
              identity.name,
              style: type.secondaryLabel.copyWith(
                color: selected ? t.textPrimary : t.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
