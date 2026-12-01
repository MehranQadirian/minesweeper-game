import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:neo_minesweeper/features/minesweeper/presentation/widgets/mine_board.dart';
import 'package:neo_minesweeper/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('play flow: reveal, flag, restart', (tester) async {
    SharedPreferences.setMockInitialValues({'seenHelp': true});
    await app.main();
    await tester.pumpAndSettle();

    expect(find.byKey(kBoardCanvasKey), findsOneWidget);

    Offset cellAt(int i) {
      final tl = tester.getTopLeft(find.byKey(kBoardCanvasKey));
      final br = tester.getBottomRight(find.byKey(kBoardCanvasKey));
      final w = (br.dx - tl.dx) / 9;
      final h = (br.dy - tl.dy) / 9;
      return tl + Offset((i % 9 + 0.5) * w, (i ~/ 9 + 0.5) * h);
    }

    await tester.tapAt(cellAt(40));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('000'), findsNothing); // timer is running

    await tester.longPressAt(cellAt(0));
    await tester.pump();

    await tester.tap(find.byIcon(Icons.sentiment_satisfied));
    await tester.pumpAndSettle();
    expect(find.text('010'), findsOneWidget);
  });
}
