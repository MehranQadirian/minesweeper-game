import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:neo_minesweeper/features/minesweeper/presentation/widgets/mine_cell.dart';
import 'package:neo_minesweeper/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('play flow: reveal, flag, restart', (tester) async {
    SharedPreferences.setMockInitialValues({'seenHelp': true});
    await app.main();
    await tester.pumpAndSettle();

    expect(find.byType(MineCell), findsNWidgets(81));

    await tester.tap(find.byType(MineCell).at(40));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('000'), findsNothing); // timer is running

    await tester.longPress(find.byType(MineCell).at(0));
    await tester.pump();

    await tester.tap(find.byIcon(Icons.sentiment_satisfied));
    await tester.pumpAndSettle();
    expect(find.text('010'), findsOneWidget);
  });
}
