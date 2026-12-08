import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_valuation.dart';

import '../test/support/career_season_fixtures.dart';

final class _CohortSpec {
  const _CohortSpec({
    required this.label,
    required this.group,
    required this.seed,
    required this.situation,
    required this.completedRounds,
    this.surplusAcquire = false,
  });

  final String label;
  final String group;
  final int seed;
  final FranchiseSituation situation;
  final int completedRounds;
  final bool surplusAcquire;
}

const _cohorts = <_CohortSpec>[
  _CohortSpec(
    label: 'T03D-1 (20261028/tanking/R10)',
    group: 'T03D',
    seed: 20261028,
    situation: FranchiseSituation.tanking,
    completedRounds: 10,
  ),
  _CohortSpec(
    label: 'T03D-2 (20261030/playIn/R20)',
    group: 'T03D',
    seed: 20261030,
    situation: FranchiseSituation.playIn,
    completedRounds: 20,
  ),
  _CohortSpec(
    label: 'T03D-3 (20261032/playoff/R40)',
    group: 'T03D',
    seed: 20261032,
    situation: FranchiseSituation.playoff,
    completedRounds: 40,
  ),
  _CohortSpec(
    label: 'T03D-4 (20261031/contender/R55)',
    group: 'T03D',
    seed: 20261031,
    situation: FranchiseSituation.contender,
    completedRounds: 55,
  ),
  _CohortSpec(
    label: 'T03D-5 (41022/surplus/R10)',
    group: 'T03D',
    seed: 41022,
    situation: FranchiseSituation.tanking,
    completedRounds: 10,
    surplusAcquire: true,
  ),
  _CohortSpec(
    label: 'T03R2-H1 (20261102/playIn/R20)',
    group: 'T03R2-heldout',
    seed: 20261102,
    situation: FranchiseSituation.playIn,
    completedRounds: 20,
  ),
  _CohortSpec(
    label: 'T03R2-H2 (20261028/playoff/R30)',
    group: 'T03R2-heldout',
    seed: 20261028,
    situation: FranchiseSituation.playoff,
    completedRounds: 30,
  ),
  _CohortSpec(
    label: 'T03R2-H3 (20261031/contender/R20)',
    group: 'T03R2-heldout',
    seed: 20261031,
    situation: FranchiseSituation.contender,
    completedRounds: 20,
  ),
];

GmCareer _buildCareer(_CohortSpec spec) {
  var opening = preFreeAgencyOffseason(
    seed: spec.seed,
    situation: spec.situation,
  );
  if (spec.surplusAcquire) {
    final rebuilding =
        TradeFranchiseAssessmentService.assessLeague(opening)
            .where((a) => a.strategy == FranchiseTradeStrategy.rebuilding)
            .toList()
          ..sort((a, b) => a.rosterOverall.compareTo(b.rosterOverall));
    final freeAgents = opening.freeAgentPool.entries.toList()
      ..sort(
        (a, b) => a.player.attributes.overallRating.compareTo(
          b.player.attributes.overallRating,
        ),
      );
    opening = const FreeAgentAcquisitionService().acquire(
      career: opening,
      teamId: rebuilding.first.teamId,
      freeAgentId: freeAgents.first.id,
      category: RosterCategory.standard,
      durationYears: 1,
      agreedFirstYearSalary: FinancialRules.minimumSalary,
    );
  }
  final scheduled = scheduledSeason(clearOffseason(opening));
  return completedRegularSeasonThrough(
    scheduled,
    completedRounds: spec.completedRounds,
  );
}

String _sha256(Object? jsonValue) =>
    sha256.convert(utf8.encode(jsonEncode(jsonValue))).toString();

Map<String, Object?> _captureReference(
  _CohortSpec spec,
  GmCareer career,
  AutonomousTradeMarketContext market,
  List<TradeFranchiseAssessment> assessments,
  AutonomousTradeCandidateGenerationResult generation,
  List<AutonomousTradeDecision> decisions,
  GmCareer? positiveControlAfter,
) {
  Map<String, Object?> evalSummary(TradeValuationV2Result? result) {
    if (result == null) return const {};
    final v = result.valuation;
    return {
      'strategy': v.strategy.name,
      'accepted': v.accepted,
      'reason': v.reason.name,
      'score': v.score,
      'threshold': v.threshold,
      'basketball': v.basketball,
      'control': v.control,
      'finance': v.finance,
      'draft': v.draft,
    };
  }

  return {
    'label': spec.label,
    'careerId': career.id,
    'marketKey': market.key,
    'assessments': [for (final a in assessments) a.toJson()],
    'diagnostics': generation.diagnostics.toJson(),
    'candidates': [
      for (final c in generation.candidates)
        {
          'canonicalId': c.canonicalId,
          'source': c.source.name,
          'template': c.template.name,
          'initiator': c.initiatingTeamId.value,
          'counterparty': c.counterpartyTeamId.value,
          'managementObjective': c.managementObjective?.name,
          'counterpartyObjective': c.counterpartyObjective?.name,
          'stablePriority': c.stablePriority,
          'signals': [for (final s in c.screeningEvidence) s.name],
          'proposalDigest': TradeOfferService.canonicalProposalDigest(
            c.proposal,
          ),
        },
    ],
    'shortlistOrder': [for (final c in generation.shortlist) c.canonicalId],
    'evaluations': [
      for (final d in decisions)
        {
          'candidateId': d.candidateId,
          'structuralPassed': d.structuralValidationPassed,
          'structuralRejection': d.structuralRejection,
          'accepted': d.accepted,
          'rejection': d.rejection?.name,
          'proposalDigest': d.proposalDigest,
          'initiating': evalSummary(d.initiatingEvaluation),
          'counterparty': evalSummary(d.counterpartyEvaluation),
        },
    ],
    if (positiveControlAfter != null)
      'positiveControlAfterSha': sha256
          .convert(utf8.encode(GmCareerCodec.encode(positiveControlAfter)))
          .toString(),
  };
}

final class _MarketSample {
  _MarketSample({
    required this.assessUs,
    required this.assetScreenUs,
    required this.partnerDiscoveryUs,
    required this.packageConstructionUs,
    required this.dedupUs,
    required this.shortlistUs,
    required this.generateTotalUs,
    required this.evaluateTotalUs,
    required this.executeUs,
    required this.encodeUs,
  });

  final int assessUs;
  final int assetScreenUs;
  final int partnerDiscoveryUs;
  final int packageConstructionUs;
  final int dedupUs;
  final int shortlistUs;
  final int generateTotalUs;
  final int evaluateTotalUs;
  final int executeUs;
  final int encodeUs;

  int get marketCoreUs => assessUs + generateTotalUs + evaluateTotalUs;
}

_MarketSample _runOneMarket(
  _CohortSpec spec,
  GmCareer career, {
  void Function(Map<String, Object?> ref)? onReference,
}) {
  final market = AutonomousTradeMarketContext(
    seasonYear: career.currentYear,
    completedRound: career.regularSeasonState!.completedRounds,
  );
  final sw = Stopwatch()..start();
  final context = TradeEvaluationContext.forCareer(career);
  final assessments = TradeFranchiseAssessmentService.assessLeague(
    career,
    context: context,
  );
  final assessUs = sw.elapsedMicroseconds;

  final stageUs = <AutonomousTradeCandidateGenerationStage, int>{};
  sw
    ..reset()
    ..start();
  final generation = AutonomousTradeCandidateGenerator.generate(
    career: career,
    market: market,
    assessments: assessments,
    budget: const AutonomousTradeCandidateBudget(),
    context: context,
    onTiming: (stage, us) {
      stageUs[stage] = (stageUs[stage] ?? 0) + us;
    },
  );
  final generateTotalUs = sw.elapsedMicroseconds;

  sw
    ..reset()
    ..start();
  final decisions = [
    for (final candidate in generation.shortlist)
      AutonomousTradeService.evaluate(career, candidate, context: context),
  ];
  final evaluateTotalUs = sw.elapsedMicroseconds;

  var executeUs = 0;
  var encodeUs = 0;
  GmCareer? positiveControlAfter;
  if (spec.seed == 20261028 &&
      spec.situation == FranchiseSituation.tanking &&
      spec.completedRounds == 10) {
    final acceptedDecision = decisions.firstWhere((d) => d.accepted);
    final acceptedCandidate = generation.shortlist.firstWhere(
      (c) => c.canonicalId == acceptedDecision.candidateId,
    );
    sw
      ..reset()
      ..start();
    positiveControlAfter = AutonomousTradeService.executeAccepted(
      career,
      acceptedCandidate,
      acceptedDecision,
    );
    executeUs = sw.elapsedMicroseconds;

    sw
      ..reset()
      ..start();
    GmCareerCodec.encode(positiveControlAfter);
    encodeUs = sw.elapsedMicroseconds;
  }

  if (onReference != null) {
    onReference(
      _captureReference(
        spec,
        career,
        market,
        assessments,
        generation,
        decisions,
        positiveControlAfter,
      ),
    );
  }

  return _MarketSample(
    assessUs: assessUs,
    assetScreenUs:
        stageUs[AutonomousTradeCandidateGenerationStage.assetScreening] ?? 0,
    partnerDiscoveryUs:
        stageUs[AutonomousTradeCandidateGenerationStage.partnerDiscovery] ?? 0,
    packageConstructionUs:
        stageUs[AutonomousTradeCandidateGenerationStage.packageConstruction] ??
        0,
    dedupUs:
        stageUs[AutonomousTradeCandidateGenerationStage
            .canonicalDeduplication] ??
        0,
    shortlistUs:
        stageUs[AutonomousTradeCandidateGenerationStage.shortlistSelection] ??
        0,
    generateTotalUs: generateTotalUs,
    evaluateTotalUs: evaluateTotalUs,
    executeUs: executeUs,
    encodeUs: encodeUs,
  );
}

int _median(List<int> values) {
  final sorted = List<int>.from(values)..sort();
  return sorted[sorted.length ~/ 2];
}

void main(List<String> args) {
  final writeRefPath = _argValue(args, '--write-reference');
  final verifyRefPath = _argValue(args, '--verify-reference');
  final warmRuns = int.parse(_argValue(args, '--warm-runs') ?? '3');
  final telemetryOnly = args.contains('--telemetry-only');

  stdout.writeln(
    'PERF-01 Benchmark | OS=${Platform.operatingSystem} '
    '(${Platform.operatingSystemVersion}) | '
    'CPUs=${Platform.numberOfProcessors} | '
    'Dart=${Platform.version.split(' ').first} | warmRuns=$warmRuns',
  );

  final fixtureSw = Stopwatch()..start();
  final careers = <GmCareer>[for (final spec in _cohorts) _buildCareer(spec)];
  stdout.writeln(
    'Fixture construction (8 careers, excluded from market timings): '
    '${fixtureSw.elapsedMilliseconds} ms | '
    'RSS=${(ProcessInfo.currentRss / (1024 * 1024)).toStringAsFixed(1)} MB',
  );

  final references = <String, Map<String, Object?>>{};
  if (telemetryOnly) {
    TradeValuationService.telemetryEnabled = true;
    CareerFinances.telemetryEnabled = true;
    for (var i = 0; i < _cohorts.length; i++) {
      TradeValuationService.resetTelemetry();
      CareerFinances.telemetryContractForPlayer = 0;
      _runOneMarket(_cohorts[i], careers[i]);
      stdout.writeln(
        'TELEMETRY ${_cohorts[i].label}: '
        'diagnoseV2=${TradeValuationService.telemetryDiagnoseV2} '
        'screenPackageSide=${TradeValuationService.telemetryScreenPackageSide} '
        'rotation=${TradeValuationService.telemetryRotation} '
        'projectTeamRanks=${TradeValuationService.telemetryProjectTeamRanks} '
        'priorTeamRanks=${TradeValuationService.telemetryPriorTeamRanks} '
        'teamsRankedByStarterOverall=${TradeValuationService.telemetryTeamsRankedByStarterOverall} '
        'draftPackage=${TradeValuationService.telemetryDraftPackage} '
        'contractForPlayer=${CareerFinances.telemetryContractForPlayer}',
      );
    }
    return;
  }
  final coldSamples = <_MarketSample>[];
  final warmSamplesByCohort = <List<_MarketSample>>[
    for (var i = 0; i < _cohorts.length; i++) <_MarketSample>[],
  ];

  // Cold pass (1st run per career)
  for (var i = 0; i < _cohorts.length; i++) {
    final sample = _runOneMarket(
      _cohorts[i],
      careers[i],
      onReference: (ref) => references[_cohorts[i].label] = ref,
    );
    coldSamples.add(sample);
  }

  // Warm passes
  for (var r = 0; r < warmRuns; r++) {
    for (var i = 0; i < _cohorts.length; i++) {
      warmSamplesByCohort[i].add(_runOneMarket(_cohorts[i], careers[i]));
    }
  }

  stdout.writeln('');
  stdout.writeln('Per-Cohort Summary (microseconds):');
  var totalColdCoreUs = 0;
  var totalWarmMedianCoreUs = 0;
  var totalWarmMedianAssessUs = 0;
  var totalWarmMedianGenUs = 0;
  var totalWarmMedianPkgUs = 0;
  var totalWarmMedianEvalUs = 0;
  var worstWarmCoreUs = 0;

  for (var i = 0; i < _cohorts.length; i++) {
    final spec = _cohorts[i];
    final cold = coldSamples[i];
    final warm = warmSamplesByCohort[i];
    final coreList = [for (final s in warm) s.marketCoreUs];
    final assessMed = _median([for (final s in warm) s.assessUs]);
    final assetMed = _median([for (final s in warm) s.assetScreenUs]);
    final partnerMed = _median([for (final s in warm) s.partnerDiscoveryUs]);
    final pkgMed = _median([for (final s in warm) s.packageConstructionUs]);
    final dedupMed = _median([for (final s in warm) s.dedupUs]);
    final shortlistMed = _median([for (final s in warm) s.shortlistUs]);
    final genMed = _median([for (final s in warm) s.generateTotalUs]);
    final evalMed = _median([for (final s in warm) s.evaluateTotalUs]);
    final coreMed = _median(coreList);
    final coreMin = coreList.reduce((a, b) => a < b ? a : b);
    final coreMax = coreList.reduce((a, b) => a > b ? a : b);

    totalColdCoreUs += cold.marketCoreUs;
    totalWarmMedianCoreUs += coreMed;
    totalWarmMedianAssessUs += assessMed;
    totalWarmMedianGenUs += genMed;
    totalWarmMedianPkgUs += pkgMed;
    totalWarmMedianEvalUs += evalMed;
    if (coreMax > worstWarmCoreUs) worstWarmCoreUs = coreMax;

    final ref = references[spec.label]!;
    final refSha = _sha256(ref);
    stdout.writeln(
      '${spec.label}: '
      'cold=${cold.marketCoreUs}us '
      'warmMedian=${coreMed}us [min=${coreMin}us max=${coreMax}us] | '
      'assess=${assessMed}us gen=${genMed}us '
      '(asset=$assetMed partner=$partnerMed pkg=$pkgMed dedup=$dedupMed shortlist=$shortlistMed) '
      'eval=${evalMed}us | '
      '${cold.executeUs > 0 ? 'exec=${_median([for (final s in warm) s.executeUs])}us encode=${_median([for (final s in warm) s.encodeUs])}us | ' : ''}'
      'refSha=${refSha.substring(0, 12)}',
    );
  }

  stdout.writeln('');
  stdout.writeln(
    'Aggregate (8 careers): '
    'coldTotal=${totalColdCoreUs}us (${(totalColdCoreUs / 1e6).toStringAsFixed(3)}s) | '
    'warmMedianTotal=${totalWarmMedianCoreUs}us (${(totalWarmMedianCoreUs / 1e6).toStringAsFixed(3)}s, '
    'avg=${(totalWarmMedianCoreUs / 8 / 1e6).toStringAsFixed(3)}s/market) | '
    'worstObserved=${worstWarmCoreUs}us | '
    'assess=$totalWarmMedianAssessUs gen=$totalWarmMedianGenUs (pkg=$totalWarmMedianPkgUs) eval=$totalWarmMedianEvalUs | '
    'RSS=${(ProcessInfo.currentRss / (1024 * 1024)).toStringAsFixed(1)} MB '
    'MaxRSS=${(ProcessInfo.maxRss / (1024 * 1024)).toStringAsFixed(1)} MB',
  );

  if (writeRefPath != null) {
    final file = File(writeRefPath);
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({
        'cohortHashes': {
          for (final entry in references.entries)
            entry.key: _sha256(entry.value),
        },
        'cohorts': references,
      }),
    );
    stdout.writeln('Wrote behavioral reference to $writeRefPath');
  }

  if (verifyRefPath != null) {
    final expected =
        jsonDecode(File(verifyRefPath).readAsStringSync())
            as Map<String, dynamic>;
    final expectedHashes = expected['cohortHashes'] as Map<String, dynamic>;
    final expectedCohorts = expected['cohorts'] as Map<String, dynamic>;
    var mismatches = 0;
    for (final spec in _cohorts) {
      final actualSha = _sha256(references[spec.label]!);
      final expectedSha = expectedHashes[spec.label] as String;
      if (actualSha != expectedSha) {
        mismatches++;
        stderr.writeln(
          'PARITY MISMATCH for ${spec.label}: expected=$expectedSha actual=$actualSha',
        );
        final expCohort = expectedCohorts[spec.label] as Map<String, dynamic>;
        final actCohort = references[spec.label]!;
        for (final key in expCohort.keys) {
          if (_sha256(expCohort[key]) != _sha256(actCohort[key])) {
            stderr.writeln('  Differing section: $key');
          }
        }
      }
    }
    if (mismatches > 0) {
      exitCode = 1;
    } else {
      stdout.writeln(
        'PARITY VERIFIED: 8/8 cohorts match reference SHA-256 identically.',
      );
    }
  }
}

String? _argValue(List<String> args, String flag) {
  for (var i = 0; i < args.length - 1; i++) {
    if (args[i] == flag) return args[i + 1];
  }
  return null;
}
