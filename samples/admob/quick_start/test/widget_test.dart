import 'package:flutter_test/flutter_test.dart';
import 'package:quick_start/main.dart';

void main() {
  testWidgets('QuickStartApp renders primary controls', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const QuickStartApp());
    expect(find.text('GMA Quick Start • Coins: 0'), findsOneWidget);
    expect(find.text('Show Interstitial'), findsOneWidget);
  });
}
