import 'package:flutter_test/flutter_test.dart';

import 'package:zkvdrive/main.dart';

void main() {
  testWidgets('ZKVdriveApp renders skeleton placeholder', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ZKVdriveApp());

    expect(find.text('ZKVdrive'), findsOneWidget);
  });
}
