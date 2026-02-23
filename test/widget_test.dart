// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ring_light/main.dart';

void main() {
  testWidgets('Ring light controls render', (WidgetTester tester) async {
    await tester.pumpWidget(const RingLightApp());
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    expect(find.textContaining('Brightness:'), findsOneWidget);
    expect(find.textContaining('Ring Width:'), findsOneWidget);
    expect(find.text('Top'), findsOneWidget);
    expect(find.text('Right'), findsOneWidget);
    expect(find.text('Bottom'), findsOneWidget);
    expect(find.text('Left'), findsOneWidget);
  });
}
