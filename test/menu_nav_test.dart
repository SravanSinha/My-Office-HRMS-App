// Moving from one sidebar page to another never shows the tab underneath.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:my_office_hrms/core/navigation.dart';

void main() {
  testWidgets('Sidebar page to sidebar page: the root never flashes', (tester) async {
    await tester.pumpWidget(MaterialApp(
      navigatorKey: appNavigatorKey,
      home: const Scaffold(body: Text('ROOT')),
    ));
    final ctx = tester.element(find.text('ROOT'));
    openFromMenu(ctx, const Scaffold(body: Text('LOANS')), id: 'loans');
    await tester.pumpAndSettle();
    expect(find.text('LOANS'), findsOneWidget);
    expect(find.text('ROOT'), findsNothing);
    openFromMenu(ctx, const Scaffold(body: Text('BONUS')), id: 'bonus');
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('ROOT'), findsNothing, reason: 'frame $i');
    }
    await tester.pumpAndSettle();
    expect(find.text('BONUS'), findsOneWidget);
    expect(find.text('LOANS', skipOffstage: false), findsNothing);
    // Back goes straight to the tab.
    appNavigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('ROOT'), findsOneWidget);
  });
}
