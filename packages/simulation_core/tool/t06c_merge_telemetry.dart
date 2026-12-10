import 'dart:convert';
import 'dart:io';

Map<String, Object?> _readMap(String path) =>
    (jsonDecode(File(path).readAsStringSync()) as Map).cast<String, Object?>();

bool _allProposalDigestsResolved(Map<String, Object?> market) =>
    (market['receiptDigests']! as List).every(
      (receipt) =>
          ((receipt as Map)['canonicalProposalDigests'] as List).length == 1,
    );

List<Map<String, Object?>> _compactMarkets(Map<String, Object?> career) => [
  for (final raw in (career['marketSummaries']! as List))
    () {
      final market = (raw as Map).cast<String, Object?>();
      final diagnostics = (market['diagnostics']! as Map)
          .cast<String, Object?>();
      return {
        for (final key in [
          'career',
          'seed',
          'seasonYear',
          'completedRound',
          'eligibleAiFranchises',
          'strategies',
          'objectives',
          'shortlistStructuralRejections',
          'shortlistInitiatorAccepted',
          'shortlistCounterpartyAccepted',
          'shortlistBilateralAccepted',
          'reevaluationsPerformed',
          'transactionsExecuted',
          'executionRejections',
          'safeguardFailures',
          'timingsUs',
        ])
          key: market[key],
        'search': {
          for (final key in [
            'initiatorsConsidered',
            'partnerTeamsScanned',
            'partnersSelected',
            'packageVariantsAttempted',
            'packagesGenerated',
            'duplicatePackagesRemoved',
            'uniqueProspectivePackages',
            'shortlistSize',
            'budgetExhausted',
            'templateCounts',
            'sourceCounts',
            'shortlistByInitiator',
          ])
            key: diagnostics[key],
        },
      };
    }(),
];
Map<String, Object?> _aotSummary(String candidatePath, String baselinePath) {
  final candidateRows = (_readMap(candidatePath)['markets']! as List)
      .cast<Map<String, Object?>>();
  final baselineRows = (_readMap(baselinePath)['markets']! as List)
      .cast<Map<String, Object?>>();
  if (candidateRows.length != 6 || baselineRows.length != 6) {
    throw StateError('Expected six native AOT markets per career');
  }
  final baselineByFile = {for (final row in baselineRows) row['file']: row};
  final paired = <Map<String, Object?>>[];
  for (final candidate in candidateRows) {
    final baseline = baselineByFile[candidate['file']];
    if (baseline == null ||
        baseline['careerFingerprint'] != candidate['careerFingerprint']) {
      throw StateError(
        'Native AOT frozen-state mismatch: ${candidate['file']}',
      );
    }
    int elapsed(Map<String, Object?> market) => (market['timingsUs']! as Map)
        .values
        .cast<int>()
        .fold(0, (a, b) => a + b);
    paired.add({
      'file': candidate['file'],
      'baselineUs': elapsed(baseline),
      'candidateUs': elapsed(candidate),
    });
  }
  final baselineMean =
      paired.fold<int>(0, (sum, item) => sum + (item['baselineUs']! as int)) /
      paired.length;
  final candidateMean =
      paired.fold<int>(0, (sum, item) => sum + (item['candidateUs']! as int)) /
      paired.length;
  return {
    'markets': paired,
    'baselineMeanUs': baselineMean,
    'candidateMeanUs': candidateMean,
    'candidateDeltaPercent':
        (candidateMean - baselineMean) * 100 / baselineMean,
  };
}

void main(List<String> args) {
  if (args.length != 7 && args.length != 11) {
    throw ArgumentError(
      'Usage: <career63001> <career63002> <candidate63001> '
      '<candidate63002> <baseline63001> <baseline63002> <output> '
      '[<candidateAot63001> <candidateAot63002> <baselineAot63001> '
      '<baselineAot63002>]',
    );
  }
  final aotPerformance = args.length == 11
      ? [_aotSummary(args[7], args[9]), _aotSummary(args[8], args[10])]
      : null;
  final careers = [_readMap(args[0]), _readMap(args[1])];
  final candidates = [_readMap(args[2]), _readMap(args[3])];
  final baselines = [_readMap(args[4]), _readMap(args[5])];
  final paired = <Map<String, Object?>>[];
  for (var careerIndex = 0; careerIndex < 2; careerIndex++) {
    final candidateRows = (candidates[careerIndex]['markets']! as List)
        .cast<Map<String, Object?>>();
    final baselineRows = (baselines[careerIndex]['markets']! as List)
        .cast<Map<String, Object?>>();
    final baselineByFile = {for (final row in baselineRows) row['file']: row};
    if (candidateRows.length != 6 || baselineRows.length != 6) {
      throw StateError('Expected six market evaluations per fresh career');
    }
    for (final candidate in candidateRows) {
      final fileName = candidate['file']! as String;
      final seed = fileName.split('-').first;
      final baseline = baselineByFile[candidate['file']];
      if (baseline == null ||
          baseline['careerFingerprint'] != candidate['careerFingerprint'] ||
          baseline['seasonYear'] != candidate['seasonYear'] ||
          baseline['completedRound'] != candidate['completedRound']) {
        throw StateError('Frozen-state mismatch for ${candidate['file']}');
      }
      paired.add({
        'file': fileName,
        'snapshotPath':
            'packages/simulation_core/t06c-capture-$seed/preMarket/$fileName',
        'careerFingerprint': candidate['careerFingerprint'],
        'seasonYear': candidate['seasonYear'],
        'completedRound': candidate['completedRound'],
        'baseline': baseline,
        'candidate': candidate,
        'exactExecutedReceiptSetPreserved':
            jsonEncode(baseline['receiptDigests']) ==
            jsonEncode(candidate['receiptDigests']),
        'baselineProposalDigestsResolved': _allProposalDigestsResolved(
          baseline,
        ),
        'candidateProposalDigestsResolved': _allProposalDigestsResolved(
          candidate,
        ),
      });
    }
  }
  if (paired.length != 12) throw StateError('Expected twelve paired markets');
  final result = {
    'schema': 't06c-heldout-telemetry-v1',
    'baselineHead': 'b1b1d00bf5e9f3be8be6ea0db0dc0e0c12e3d48c',
    'candidateDiffIdentity': 'dd75ee5eef259c1473c5605be79458b1c276ba4a',
    'execution': {
      'dartExecutable': r'C:\flutter\bin\cache\dart-sdk\bin\dart.exe',
      'candidatePackageDirectory': 'packages/simulation_core',
      'baselineWorktree': r'E:\ballgorithm-t06c-baseline',
      'careerCommand':
          'dart run tool/t06c_authoritative_validation.dart --seed <seed> '
          '--situation <contender|tanking> --seasons 2 --out t06c-run-<seed>',
      'snapshotCommand':
          'dart run tool/t06c_authoritative_validation.dart --seed <seed> '
          '--situation <contender|tanking> --seasons 1 --capture-premarket '
          '--out t06c-capture-<seed>',
      'candidateEvaluator':
          'dart run tool/t06c_candidate_market_eval.dart '
          't06c-capture-<seed>/preMarket <output.json>',
      'baselineEvaluator':
          'dart run tool/t06c_baseline_market_eval.dart '
          '<candidate-package-snapshot-dir> <output.json>',
      'nativeAotCompile':
          'dart compile exe tool/t06c_<candidate|baseline>_market_eval.dart '
          '-o t06c_<candidate|baseline>_aot.exe',
      'nativeAotEvaluator':
          't06c_<candidate|baseline>_aot.exe '
          '<pre-market-snapshot-directory> <output.json>',
    },
    'careerTelemetry': [
      for (final career in careers)
        {
          'mode': career['mode'],
          'platform': career['platform'],
          'dartVersion': career['dartVersion'],
          'totalElapsedMs': career['totalElapsedMs'],
          'peakRssBytes': career['peakRssBytes'],
          'failedCareers': career['failedCareers'],
          'humanActions': career['humanActions'],
          'seasonSummaries': career['seasonSummaries'],
          'marketSummaries': _compactMarkets(career),
          'executedTrades': career['executedTrades'],
          'franchiseStats': career['franchiseStats'],
        },
    ],
    'pairedMarkets': paired,
    'nativeAotPairedPerformance': aotPerformance,
  };
  File(args[6]).writeAsStringSync(jsonEncode(result));
}
