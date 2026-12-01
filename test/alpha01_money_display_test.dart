import 'package:basketball_manager/features/career/widgets/hardwood_components.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) => MaterialApp(
  theme: ThemeData(extensions: const [HardwoodCommandTokens.dark]),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  test('money amounts keep exact values with grouping and sign', () {
    expect(formatMoneyAmount(41000), '41,000');
    expect(formatMoneyAmount(1130), '1,130');
    expect(formatMoneyAmount(-1234567), '-1,234,567');
    expect(formatMoneyAmount(250, signed: true), '+250');
    expect(formatMoneyAmount(0, signed: true), '0');
  });

  testWidgets('money shows a coin icon instead of a CU suffix', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_host(const MoneyAmount(1130)));
    expect(find.byIcon(Icons.monetization_on), findsOneWidget);
    final text = tester.widget<Text>(find.byType(Text)).textSpan!.toPlainText();
    expect(text, contains('1,130'));
    expect(text, isNot(contains('CU')));
    expect(find.bySemanticsLabel(RegExp('1,130 Credit Units')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('money change line reads before and after', (tester) async {
    await tester.pumpWidget(
      _host(
        const MoneyLine(label: 'Cap payroll:', amount: 40100, after: 41230),
      ),
    );
    final text = tester.widget<Text>(find.byType(Text)).textSpan!.toPlainText();
    expect(text, contains('Cap payroll:'));
    expect(text, contains('40,100'));
    expect(text, contains('41,230'));
    expect(find.byIcon(Icons.monetization_on), findsNWidgets(2));
  });
}
