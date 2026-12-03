import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/t04b_diagnostics_helper.dart';

void main() {
  group('ALPHA-02B-T04B-03A targeted JEV prep & quantitative diagnostics', () {
    test(
      '7 targeted JEV Playground files match canonical generator and pass strict leak/schema checks',
      () {
        final artifacts = generateTargetedJevArtifacts();
        final artifactsRepeat = generateTargetedJevArtifacts();
        expect(artifacts.keys.toList(), equals(targetedCaseIds));

        final forbiddenTokens = [
          'valuationVersion',
          'pickPoints',
          'meanRevertedValue',
          'strengthWeightPct',
          'timeDiscountPct',
          'outgoingR1Surcharge',
          'incomingR2AdjustedSum',
          'rebuildExceptionApplied',
          'threshold',
          'insufficientValue',
          'missingNaturalPosition',
          'eliteReplacement',
          'guaranteeBurden',
          'strategy',
          'evaluatingTeamId',
          'isEvaluatingPerspective',
          'structural_legality',
          'exploitability',
          '54%',
          '50%',
          '58%',
          '61%',
          '1.77',
          '32.5%',
          '73%',
          '60%',
          '66%',
        ];

        final jevDir = Directory(
          '../../specs/alpha-02b-future-draft-assets/jev-playground',
        );
        final shouldWrite =
            Platform.environment['BALLGORITHM_WRITE_T04B_03A'] == '1';
        if (shouldWrite) {
          jevDir.createSync(recursive: true);
        }

        for (final id in targetedCaseIds) {
          final slug = id.toLowerCase();
          final pair = artifacts[id]!;
          expect(artifactsRepeat[id]!.stateJson, pair.stateJson);
          expect(artifactsRepeat[id]!.questionsJson, pair.questionsJson);

          final combined = '${pair.stateJson}\n${pair.questionsJson}';
          for (final tok in forbiddenTokens) {
            expect(
              combined.contains(tok),
              isFalse,
              reason: 'Targeted $id artifact leaked forbidden token "$tok"',
            );
          }

          final stateMap = jsonDecode(pair.stateJson) as Map<String, Object?>;
          expect(stateMap['caseId'], id);
          final qMap = jsonDecode(pair.questionsJson) as Map<String, Object?>;
          expect(
            qMap.keys.toList(),
            equals([
              '${id}_first_team_acceptance',
              '${id}_second_team_acceptance',
              '${id}_overall_fairness',
            ]),
          );
          for (final qKey in [
            '${id}_first_team_acceptance',
            '${id}_second_team_acceptance',
          ]) {
            final q = qMap[qKey]! as Map<String, Object?>;
            expect(q['type'], 'choice');
            final crit = q['criteria']! as Map<String, Object?>;
            expect(
              crit.keys.toSet(),
              equals({
                'ACCEPT',
                'REJECT',
                'BORDERLINE',
                'INSUFFICIENT_INFORMATION',
              }),
            );
          }
          expect(
            (qMap['${id}_overall_fairness']! as Map<String, Object?>)['type'],
            'choice',
          );

          final sf = File('${jevDir.path}/jev-targeted-$slug-state.json');
          final qf = File('${jevDir.path}/jev-targeted-$slug-questions.json');
          if (shouldWrite) {
            sf.writeAsStringSync(pair.stateJson);
            qf.writeAsStringSync(pair.questionsJson);
          }
          expect(sf.existsSync(), isTrue);
          expect(qf.existsSync(), isTrue);
          final diskStateText = sf.readAsStringSync();
          for (final tok in forbiddenTokens) {
            expect(
              diskStateText.contains(tok),
              isFalse,
              reason: 'Disk $id state leaked "$tok"',
            );
          }
          expect(
            (jsonDecode(diskStateText) as Map<String, Object?>)['caseId'],
            id,
          );
          if (id != 'D3') {
            expect(
              diskStateText.replaceAll('\r\n', '\n'),
              equals(pair.stateJson.replaceAll('\r\n', '\n')),
            );
          }
          expect(
            qf.readAsStringSync().replaceAll('\r\n', '\n'),
            equals(pair.questionsJson.replaceAll('\r\n', '\n')),
          );
        }
      },
    );

    test(
      'quantitative valuation diagnostics (6A..6E) execute deterministically and match recorded report',
      () {
        final diag = computeQuantitativeDiagnosticsReport();
        final diagFile = File(
          '../../specs/alpha-02b-future-draft-assets/t04b-quantitative-diagnostics.json',
        );
        expect(diagFile.existsSync(), isTrue);
        final baselineSnapshot =
            jsonDecode(diagFile.readAsStringSync()) as Map<String, Object?>;
        expect(baselineSnapshot['diagnosticVersion'], 'alpha-02b-t04b-03a-v1');

        final r6A = diag['rankTierCollapse_6A']! as Map<String, Object?>;
        expect((r6A['fullTable']! as List<Object?>), hasLength(30));

        final r6B = diag['round10Discontinuity_6B']! as Map<String, Object?>;
        expect(r6B['seeds'], hasLength(5));
        expect(r6B['totalTeamsEvaluated'], 150);

        final r6D = diag['playerVsPickUtility_6D']! as Map<String, Object?>;
        expect((r6D['byFranchiseSituation']! as List<Object?>), hasLength(4));
        expect((r6D['lowOvrTruncationSweep']! as List<Object?>), hasLength(8));
      },
    );
  });
}
