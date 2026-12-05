import 'dart:convert';
import 'dart:math' as math;

import 'package:simulation_core/simulation_core.dart';
import 'package:test/test.dart';

import '../support/career_season_fixtures.dart';

const _t01Seeds = [41021, 41022, 41023, 41024, 41025, 41026, 41027, 41028];
const _freshSeeds = [20261028, 20261029, 20261030, 20261031, 20261032];
const _situations = FranchiseSituation.values;

GmCareer _marketCareer(
  int seed,
  FranchiseSituation situation, {
  void Function(String stage)? onPreparationStage,
}) {
  onPreparationStage?.call('preFreeAgencyOffseason');
  final preFreeAgency = preFreeAgencyOffseason(
    seed: seed,
    situation: situation,
  );
  onPreparationStage?.call('clearOffseason');
  final cleared = clearOffseason(preFreeAgency);
  onPreparationStage?.call('scheduledSeason');
  final scheduled = scheduledSeason(cleared);
  onPreparationStage?.call('completedRound10Fixture');
  return completedRegularSeasonThrough(scheduled, completedRounds: 10);
}

void _increment(Map<String, int> counts, String key, [int by = 1]) {
  counts.update(key, (value) => value + by, ifAbsent: () => by);
}

Map<String, int> _latencySummary(List<int> values) => {
  'count': values.length,
  'meanMicros': values.reduce((a, b) => a + b) ~/ values.length,
  'maxMicros': values.reduce((a, b) => a > b ? a : b),
};

Map<String, Object?> _objectiveDistribution(
  List<TradeFranchiseAssessment> assessments,
) => {
  for (final strategy in FranchiseTradeStrategy.values)
    strategy.name: {
      'assessed': assessments.where((team) => team.strategy == strategy).length,
      'zero': assessments
          .where((team) => team.strategy == strategy && team.objectives.isEmpty)
          .length,
      'one': assessments
          .where(
            (team) => team.strategy == strategy && team.objectives.length == 1,
          )
          .length,
      'multiple': assessments
          .where(
            (team) => team.strategy == strategy && team.objectives.length > 1,
          )
          .length,
      'categories': {
        for (final objective in TradeManagementObjective.values)
          objective.name: assessments
              .where(
                (team) =>
                    team.strategy == strategy &&
                    team.objectives.contains(objective),
              )
              .length,
      },
    },
};

void main() {
  test('records deterministic candidate generation cohorts', () {
    final seeds = [..._t01Seeds, ..._freshSeeds];
    final assessedByStrategy = <String, int>{};
    final objectiveByStrategy = <String, Map<String, int>>{};
    final objectiveCategoriesByStrategy = <String, Map<String, int>>{};
    final candidateByStrategy = <String, int>{};
    final shortlistedByStrategy = <String, int>{};
    final sourceCounts = <String, int>{};
    final templateCounts = <String, int>{};
    final strategyPairs = <String, int>{};
    final screeningRejections = <String, int>{};
    final shortlistByInitiator = <String, int>{};
    final cohortRows = <Map<String, Object?>>[];
    final fixtureFailures = <Map<String, String>>[];
    final stageMicros = <String, List<int>>{};
    final representativeCandidates = <String, Map<String, Object?>>{};
    final successfulSituations = <FranchiseSituation, int>{
      for (final situation in _situations) situation: 0,
    };
    final successfulSeeds = <int>{};
    var assessedFranchises = 0;
    var emptyMarkets = 0;
    var budgetExhaustedMarkets = 0;
    var saturatedShortlists = 0;
    var maxCandidates = 0;
    var maxAttempts = 0;
    var totalPartnerComparisons = 0;
    var maxPartnerComparisons = 0;
    var totalPartnersSelected = 0;
    var maxPartnersSelected = 0;
    var totalPackageAttempts = 0;
    var totalPackagesGenerated = 0;
    var totalDuplicatesRemoved = 0;
    final assessmentMicros = <int>[];
    final generationMicros = <int>[];
    var singleAssessmentMicros = 0;
    var singleAssessmentRepeatedMicros = 0;
    var fullAssessmentRepeatedMicros = 0;
    var firstGenerationMicros = 0;
    var repeatedGenerationMicros = 0;
    var assessmentOutputBytes = 0;
    var candidateOutputBytes = 0;
    var shortlistOutputBytes = 0;
    var timedCareerSeen = false;
    for (final seed in seeds) {
      for (final situation in _situations) {
        final GmCareer career;
        var preparationStage = 'beforeFixturePreparation';
        try {
          career = _marketCareer(
            seed,
            situation,
            onPreparationStage: (stage) => preparationStage = stage,
          );
        } on DomainValidationException catch (error) {
          const supportedFixtureErrors = {
            ValidationCode.capBreach,
            ValidationCode.financialTeamInvalid,
          };
          if (error.codes.isEmpty ||
              error.codes.any(
                (code) => !supportedFixtureErrors.contains(code),
              )) {
            rethrow;
          }
          fixtureFailures.add({
            'seed': '$seed',
            'situation': situation.name,
            'stage': preparationStage,
            'reason': error.codes.map((code) => code.name).join(','),
          });
          continue;
        } on StateError catch (error) {
          if (!error.message.toString().contains(
            'Unable to order schedule without a consecutive rematch',
          )) {
            rethrow;
          }
          fixtureFailures.add({
            'seed': '$seed',
            'situation': situation.name,
            'stage': preparationStage,
            'reason': 'schedule generation failed',
          });
          continue;
        }
        successfulSeeds.add(seed);
        successfulSituations.update(situation, (count) => count + 1);
        if (!timedCareerSeen) {
          final teamId = career.league.teams
              .firstWhere((team) => team.id != career.userFranchiseId)
              .id;
          final timer = Stopwatch()..start();
          TradeFranchiseAssessmentService.assessTeam(career, teamId);
          timer.stop();
          singleAssessmentMicros = timer.elapsedMicroseconds;
        }
        final assessmentWatch = Stopwatch()..start();
        final assessments = TradeFranchiseAssessmentService.assessLeague(
          career,
        );
        assessmentWatch.stop();
        assessmentMicros.add(assessmentWatch.elapsedMicroseconds);
        expect(assessments.length, 29);
        assessedFranchises += assessments.length;
        for (final team in assessments) {
          _increment(assessedByStrategy, team.strategy.name);
          final objectiveCounts = objectiveByStrategy.putIfAbsent(
            team.strategy.name,
            () => <String, int>{},
          );
          _increment(
            objectiveCounts,
            team.objectives.isEmpty
                ? 'zero'
                : team.objectives.length == 1
                ? 'one'
                : 'multiple',
          );
          final categoryCounts = objectiveCategoriesByStrategy.putIfAbsent(
            team.strategy.name,
            () => <String, int>{},
          );
          for (final objective in team.objectives) {
            _increment(categoryCounts, objective.name);
          }
        }
        final watch = Stopwatch()..start();
        final result = AutonomousTradeCandidateGenerator.generate(
          career: career,
          market: AutonomousTradeMarketContext(
            seasonYear: career.currentYear,
            completedRound: 10,
          ),
          assessments: assessments,
          budget: const AutonomousTradeCandidateBudget(),
          onTiming: (stage, elapsedMicros) {
            stageMicros.putIfAbsent(stage.name, () => []).add(elapsedMicros);
          },
        );
        watch.stop();
        generationMicros.add(watch.elapsedMicroseconds);
        expect(result.diagnostics.marketEligible, isTrue);
        expect(result.diagnostics.initiatorsConsidered, 29);
        expect(result.diagnostics.partnerTeamsScanned, lessThanOrEqualTo(812));
        expect(result.diagnostics.partnersSelected, lessThanOrEqualTo(87));
        expect(
          result.diagnostics.packageVariantsAttempted,
          lessThanOrEqualTo(174),
        );
        expect(result.diagnostics.packagesGenerated, lessThanOrEqualTo(174));
        totalPartnerComparisons += result.diagnostics.partnerTeamsScanned;
        maxPartnerComparisons = math.max(
          maxPartnerComparisons,
          result.diagnostics.partnerTeamsScanned,
        );
        totalPartnersSelected += result.diagnostics.partnersSelected;
        maxPartnersSelected = math.max(
          maxPartnersSelected,
          result.diagnostics.partnersSelected,
        );
        totalPackageAttempts += result.diagnostics.packageVariantsAttempted;
        totalPackagesGenerated += result.diagnostics.packagesGenerated;
        totalDuplicatesRemoved += result.diagnostics.duplicatePackagesRemoved;
        expect(result.diagnostics.shortlistSize, lessThanOrEqualTo(12));
        expect(
          result.candidates.length,
          result.diagnostics.uniqueProspectivePackages,
        );
        if (result.candidates.isEmpty) emptyMarkets++;
        if (result.diagnostics.budgetExhausted) budgetExhaustedMarkets++;
        if (result.diagnostics.shortlistSize == 12 &&
            result.diagnostics.uniqueProspectivePackages > 12) {
          saturatedShortlists++;
        }
        maxCandidates = math.max(maxCandidates, result.candidates.length);
        maxAttempts = math.max(
          maxAttempts,
          result.diagnostics.packageVariantsAttempted,
        );
        for (final entry in result.diagnostics.templateCounts.entries) {
          _increment(templateCounts, entry.key.name, entry.value);
        }
        for (final entry in result.diagnostics.assetScreenRejections.entries) {
          _increment(
            screeningRejections,
            'asset:${entry.key.name}',
            entry.value,
          );
        }
        for (final entry
            in result.diagnostics.packageScreenRejections.entries) {
          _increment(
            screeningRejections,
            'package:${entry.key.name}',
            entry.value,
          );
        }
        for (final candidate in result.candidates) {
          final initiatorAssessment = assessments.firstWhere(
            (item) => item.teamId == candidate.initiatingTeamId,
          );
          final counterpartyAssessment = assessments.firstWhere(
            (item) => item.teamId == candidate.counterpartyTeamId,
          );
          _increment(candidateByStrategy, initiatorAssessment.strategy.name);
          _increment(sourceCounts, candidate.source.name);
          _increment(
            strategyPairs,
            '${initiatorAssessment.strategy.name}>'
            '${counterpartyAssessment.strategy.name}',
          );
          final summaryKey =
              '${initiatorAssessment.strategy.name}:'
              '${candidate.source.name}:${candidate.template.name}';
          if (!representativeCandidates.containsKey(summaryKey)) {
            final playerDetails = <Map<String, Object?>>[];
            for (final side in [
              (
                teamId: candidate.proposal.firstTeam,
                assets: candidate.proposal.fromFirst,
                assessment: initiatorAssessment,
              ),
              (
                teamId: candidate.proposal.secondTeam,
                assets: candidate.proposal.fromSecond,
                assessment: counterpartyAssessment,
              ),
            ]) {
              final team = career.league.teams.firstWhere(
                (item) => item.id == side.teamId,
              );
              for (final asset in side.assets) {
                final player = team.roster.standardPlayers.singleWhere(
                  (item) => item.id == asset.playerId,
                );
                final assessment = side.assessment.players.singleWhere(
                  (item) => item.playerId == asset.playerId,
                );
                playerDetails.add({
                  'teamId': side.teamId.value,
                  'playerId': player.id.value,
                  'name': player.fullName,
                  'age': assessment.age,
                  'position': player.position.shortName,
                  'overall': player.attributes.overallRating,
                  'contractId': asset.contractId,
                  'salary': assessment.salary,
                  'contractYearsRemaining': assessment.contractYearsRemaining,
                });
              }
            }
            representativeCandidates[summaryKey] = {
              ...candidate.toJson(),
              'initiatingTeamName': career.league.teams
                  .singleWhere((team) => team.id == candidate.initiatingTeamId)
                  .name,
              'counterpartyTeamName': career.league.teams
                  .singleWhere(
                    (team) => team.id == candidate.counterpartyTeamId,
                  )
                  .name,
              'playerDetails': playerDetails,
              'initiatingStrategy': initiatorAssessment.strategy.name,
              'counterpartyStrategy': counterpartyAssessment.strategy.name,
            };
          }
        }
        for (final candidate in result.shortlist) {
          _increment(shortlistByInitiator, candidate.initiatingTeamId.value);
          final assessment = assessments.firstWhere(
            (item) => item.teamId == candidate.initiatingTeamId,
          );
          _increment(shortlistedByStrategy, assessment.strategy.name);
        }
        final encodedCandidates = jsonEncode(
          result.candidates.map((candidate) => candidate.toJson()).toList(),
        );
        final encodedShortlist = jsonEncode(
          result.shortlist.map((candidate) => candidate.toJson()).toList(),
        );
        if (!timedCareerSeen) {
          firstGenerationMicros = watch.elapsedMicroseconds;
          assessmentOutputBytes = utf8
              .encode(
                jsonEncode(
                  assessments.map((assessment) => assessment.toJson()).toList(),
                ),
              )
              .length;
          candidateOutputBytes = utf8.encode(encodedCandidates).length;
          shortlistOutputBytes = utf8.encode(encodedShortlist).length;
          final teamId = assessments.first.teamId;
          var timer = Stopwatch()..start();
          TradeFranchiseAssessmentService.assessTeam(career, teamId);
          timer.stop();
          singleAssessmentRepeatedMicros = timer.elapsedMicroseconds;
          timer = Stopwatch()..start();
          TradeFranchiseAssessmentService.assessLeague(career);
          timer.stop();
          fullAssessmentRepeatedMicros = timer.elapsedMicroseconds;
          timer = Stopwatch()..start();
          final repeated = AutonomousTradeCandidateGenerator.generate(
            career: career,
            market: AutonomousTradeMarketContext(
              seasonYear: career.currentYear,
              completedRound: 10,
            ),
            assessments: assessments,
            budget: const AutonomousTradeCandidateBudget(),
          );
          timer.stop();
          repeatedGenerationMicros = timer.elapsedMicroseconds;
          expect(
            repeated.shortlist
                .map((candidate) => candidate.canonicalId)
                .toList(),
            result.shortlist.map((candidate) => candidate.canonicalId).toList(),
          );
          expect(encodedCandidates, isNotEmpty);
          timedCareerSeen = true;
        }
        cohortRows.add({
          'seed': seed,
          'situation': situation.name,
          'assessed': assessments.length,
          'strategies': {
            for (final strategy in FranchiseTradeStrategy.values)
              strategy.name: assessments
                  .where((item) => item.strategy == strategy)
                  .length,
          },
          'objectivesByStrategy': _objectiveDistribution(assessments),
          'candidates': result.candidates.length,
          'shortlist': result.shortlist.length,
          'rebuildingInitiated': result.candidates.where((candidate) {
            return assessments
                    .firstWhere(
                      (item) => item.teamId == candidate.initiatingTeamId,
                    )
                    .strategy ==
                FranchiseTradeStrategy.rebuilding;
          }).length,
          'templates': {
            for (final entry in result.diagnostics.templateCounts.entries)
              entry.key.name: entry.value,
          },
          'sourceCounts': {
            for (final entry in result.diagnostics.sourceCounts.entries)
              entry.key.name: entry.value,
          },
          'packageAttempts': result.diagnostics.packageVariantsAttempted,
          'duplicates': result.diagnostics.duplicatePackagesRemoved,
          'budgetExhausted': result.diagnostics.budgetExhausted,
        });
      }
    }

    expect(successfulSeeds.length, greaterThanOrEqualTo(8));
    expect(
      _freshSeeds.where(successfulSeeds.contains).length,
      greaterThanOrEqualTo(4),
    );
    for (final situation in _situations) {
      expect(successfulSituations[situation], greaterThanOrEqualTo(7));
    }
    expect(assessedFranchises, cohortRows.length * 29);
    expect(cohortRows.length + fixtureFailures.length, seeds.length * 4);
    expect(
      candidateByStrategy.values.fold<int>(0, (a, b) => a + b),
      greaterThan(0),
    );
    expect(templateCounts, isNotEmpty);
    expect(timedCareerSeen, isTrue);
    final summary = {
      'seedSet': seeds,
      'successfulSeeds': successfulSeeds.toList()..sort(),
      'successfulSituations': {
        for (final entry in successfulSituations.entries)
          entry.key.name: entry.value,
      },
      'fixtureFailures': fixtureFailures,
      'cohortCount': cohortRows.length,
      'assessedFranchises': assessedFranchises,
      'strategyAssessmentCounts': assessedByStrategy,
      'objectiveCountByStrategy': objectiveByStrategy,
      'objectiveCategoriesByStrategy': objectiveCategoriesByStrategy,
      'candidateInitiatorsByStrategy': candidateByStrategy,
      'shortlistedInitiatorsByStrategy': shortlistedByStrategy,
      'sourceCounts': sourceCounts,
      'strategyPairs': strategyPairs,
      'templateCounts': templateCounts,
      'emptyMarkets': emptyMarkets,
      'budgetExhaustedMarkets': budgetExhaustedMarkets,
      'shortlistSaturatedMarkets': saturatedShortlists,
      'maxUniqueCandidates': maxCandidates,
      'maxPackageAttempts': maxAttempts,
      'partnerComparisons': {
        'total': totalPartnerComparisons,
        'max': maxPartnerComparisons,
      },
      'selectedPartnerPairs': {
        'total': totalPartnersSelected,
        'max': maxPartnersSelected,
      },
      'packageAttemptsTotal': totalPackageAttempts,
      'packagesGeneratedBeforeDeduplication': totalPackagesGenerated,
      'duplicatesRemovedTotal': totalDuplicatesRemoved,
      'screeningRejections': screeningRejections,
      'shortlistConcentrationByInitiator': shortlistByInitiator,
      'representativeCandidates': representativeCandidates,
      'performanceMicros': {
        'singleAssessmentFirstInProcess': singleAssessmentMicros,
        'singleAssessmentRepeated': singleAssessmentRepeatedMicros,
        'fullLeagueAssessmentFirstInProcess': assessmentMicros.first,
        'fullLeagueAssessmentRepeated': fullAssessmentRepeatedMicros,
        'fullLeagueAssessmentAcrossCohorts': _latencySummary(assessmentMicros),
        'candidateGenerationFirstInProcess': firstGenerationMicros,
        'candidateGenerationRepeated': repeatedGenerationMicros,
        'candidateGenerationAcrossCohorts': _latencySummary(generationMicros),
        'phaseMicros': {
          for (final entry in stageMicros.entries)
            entry.key: _latencySummary(entry.value),
        },
        'assessmentOutputBytes': assessmentOutputBytes,
        'candidateOutputBytes': candidateOutputBytes,
        'shortlistOutputBytes': shortlistOutputBytes,
      },
      'cohorts': cohortRows,
    };
    print('T02 candidate cohort ${jsonEncode(summary)}');
  });
}
