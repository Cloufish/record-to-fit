import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/main.dart';

void main() {
  testWidgets('app shows its name', (tester) async {
    await tester.pumpWidget(const MyApp());
    expect(find.text('record-to-fit'), findsOneWidget);
  });
}
