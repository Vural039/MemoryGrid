import 'package:flutter_test/flutter_test.dart';
import 'package:memory_grid/main.dart';

void main() {
  testWidgets('MemoryGridApp starts on Main Menu Screen', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MemoryGridApp(homeOverride: GameContainer()));

    // Verify that the title 'MemoryGrid' is rendered.
    expect(find.text('MemoryGrid'), findsOneWidget);

    // Verify that the 'OYNA' button is rendered.
    expect(find.text('OYNA'), findsOneWidget);

    // Verify that the rules button is rendered.
    expect(find.text('NASIL OYNANIR?'), findsOneWidget);
  });
}
