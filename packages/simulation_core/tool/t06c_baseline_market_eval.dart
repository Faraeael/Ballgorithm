// Run only from the isolated published-baseline worktree.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:simulation_core/simulation_core.dart';

List<String> _proposalAssetSignatures(PlayerTradeProposal proposal) {
  final assets = <Map<String, Object?>>[
    for (final asset in proposal.fromFirst)
      {
        'kind': TradeAssetKind.player.name,
        'from': proposal.firstTeam.value,
        'to': proposal.secondTeam.value,
        'playerId': asset.playerId.value,
        'contractId': asset.contractId,
      },
    for (final asset in proposal.fromSecond)
      {
        'kind': TradeAssetKind.player.name,
        'from': proposal.secondTeam.value,
        'to': proposal.firstTeam.value,
        'playerId': asset.playerId.value,
        'contractId': asset.contractId,
      },
    for (final asset in proposal.picksFromFirst)
      {
        'kind': TradeAssetKind.pick.name,
        'from': proposal.firstTeam.value,
        'to': proposal.secondTeam.value,
        'draftYear': asset.draftYear,
        'overallPick': asset.overallPick,
        'originalOwner': asset.expectedOwner.value,
        'expectedOwner': asset.expectedOwner.value,
      },
    for (final asset in proposal.picksFromSecond)
      {
        'kind': TradeAssetKind.pick.name,
        'from': proposal.secondTeam.value,
        'to': proposal.firstTeam.value,
        'draftYear': asset.draftYear,
        'overallPick': asset.overallPick,
        'originalOwner': asset.expectedOwner.value,
        'expectedOwner': asset.expectedOwner.value,
      },
    for (final asset in proposal.rightsFromFirst)
      {
        'kind': TradeAssetKind.rights.name,
        'from': proposal.firstTeam.value,
        'to': proposal.secondTeam.value,
        'playerId': asset.prospectId.value,
        'draftYear': asset.draftYear,
        'overallPick': asset.overallPick,
        'originalOwner': asset.expectedOwner.value,
        'expectedOwner': asset.expectedOwner.value,
      },
    for (final asset in proposal.rightsFromSecond)
      {
        'kind': TradeAssetKind.rights.name,
        'from': proposal.secondTeam.value,
        'to': proposal.firstTeam.value,
        'playerId': asset.prospectId.value,
        'draftYear': asset.draftYear,
        'overallPick': asset.overallPick,
        'originalOwner': asset.expectedOwner.value,
        'expectedOwner': asset.expectedOwner.value,
      },
    for (final asset in proposal.futurePicksFromFirst)
      {
        'kind': TradeAssetKind.futurePick.name,
        'from': proposal.firstTeam.value,
        'to': proposal.secondTeam.value,
        'draftYear': asset.draftYear,
        'round': asset.round,
        'originalOwner': asset.originalOwner.value,
        'expectedOwner': asset.expectedOwner.value,
      },
    for (final asset in proposal.futurePicksFromSecond)
      {
        'kind': TradeAssetKind.futurePick.name,
        'from': proposal.secondTeam.value,
        'to': proposal.firstTeam.value,
        'draftYear': asset.draftYear,
        'round': asset.round,
        'originalOwner': asset.originalOwner.value,
        'expectedOwner': asset.expectedOwner.value,
      },
  ];
  final signatures = [for (final asset in assets) jsonEncode(asset)]..sort();
  return signatures;
}

List<String> _receiptAssetSignatures(TradeRecord receipt) {
  final signatures = <String>[
    for (final asset in receipt.assets)
      jsonEncode({
        'kind': asset.kind.name,
        'from': asset.from.value,
        'to': asset.to.value,
        if (asset.playerId != null) 'playerId': asset.playerId!.value,
        if (asset.contractId != null) 'contractId': asset.contractId,
        if (asset.draftYear != null) 'draftYear': asset.draftYear,
        if (asset.round != null) 'round': asset.round,
        if (asset.overallPick != null) 'overallPick': asset.overallPick,
        if (asset.originalOwner != null)
          'originalOwner': asset.originalOwner!.value,
        if (asset.kind != TradeAssetKind.player)
          'expectedOwner': asset.from.value,
      }),
  ]..sort();
  return signatures;
}

void main(List<String> args) {
  if (args.length != 2) {
    throw ArgumentError('Usage: <pre-market-directory> <output-json>');
  }
  final inputDir = Directory(args[0]);
  final outputs = <Map<String, Object?>>[];
  final files =
      inputDir
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    final career = GmCareerCodec.decode(file.readAsStringSync());
    final before = GmCareerCodec.encode(career);
    final fingerprint = sha256.convert(utf8.encode(before)).toString();
    final context = TradeEvaluationContext.forCareer(career);
    final assessments = TradeFranchiseAssessmentService.assessLeague(
      career,
      context: context,
    );
    final generation = AutonomousTradeCandidateGenerator.generate(
      career: career,
      market: AutonomousTradeMarketContext(
        seasonYear: career.currentYear,
        completedRound: career.regularSeasonState!.completedRounds,
      ),
      assessments: assessments,
      budget: const AutonomousTradeCandidateBudget(),
      context: context,
    );
    final run = AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
      career,
    );
    if (!run.executedMarket) {
      throw StateError('Ineligible captured market: ${file.path}');
    }
    if (GmCareerCodec.encode(career) != before) {
      throw StateError('Baseline evaluator mutated input career: ${file.path}');
    }
    outputs.add({
      'file': file.uri.pathSegments.last,
      'careerFingerprint': fingerprint,
      'seasonYear': run.market!.seasonYear,
      'completedRound': run.market!.completedRound,
      'generated': run.candidatesGenerated,
      'shortlist': run.shortlistSize,
      'structuralRejections': run.structuralRejections,
      'initialEvaluations': run.initialEvaluations,
      'initialBilateralAcceptances': run.initialBilateralAcceptances,
      'reevaluations': run.reevaluationsPerformed,
      'executed': run.transactionsExecuted,
      'executionRejections': run.executionRejections,
      'receiptDigests': [
        for (final receipt in run.executedReceipts)
          {
            'id': receipt.id,
            'firstTeam': receipt.firstTeam.value,
            'secondTeam': receipt.secondTeam.value,
            'initiatingTeam': receipt.initiatingTeamId?.value,
            'canonicalProposalDigests': [
              for (final candidate in generation.shortlist)
                if (candidate.initiatingTeamId == receipt.initiatingTeamId &&
                    {
                      candidate.proposal.firstTeam,
                      candidate.proposal.secondTeam,
                    }.contains(receipt.firstTeam) &&
                    {
                      candidate.proposal.firstTeam,
                      candidate.proposal.secondTeam,
                    }.contains(receipt.secondTeam) &&
                    _proposalAssetSignatures(candidate.proposal).join('|') ==
                        _receiptAssetSignatures(receipt).join('|'))
                  TradeOfferService.canonicalProposalDigest(candidate.proposal),
            ],
            'assets': [
              for (final asset in receipt.assets)
                {
                  'kind': asset.kind.name,
                  'from': asset.from.value,
                  'to': asset.to.value,
                  'playerId': asset.playerId?.value,
                  'contractId': asset.contractId,
                  'draftYear': asset.draftYear,
                  'round': asset.round,
                  'overallPick': asset.overallPick,
                  'originalOwner': asset.originalOwner?.value,
                },
            ],
          },
      ],
      'timingsUs': run.stageTimingsUs,
    });
  }
  File(args[1]).writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert({
      'baselineHead': 'b1b1d00bf5e9f3be8be6ea0db0dc0e0c12e3d48c',
      'marketCount': outputs.length,
      'markets': outputs,
    }),
  );
}
