import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Smoke: MaterialApp builds', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: Text('EC Wholesaler test')),
        ),
      ),
    );
    expect(find.textContaining('EC Wholesaler'), findsOneWidget);
  });
}
