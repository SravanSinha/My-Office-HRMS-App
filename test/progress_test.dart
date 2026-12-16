// The progress bar must fill to its value (poll results, goals, leave balance).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:my_office_hrms/core/theme/app_theme.dart';
import 'package:my_office_hrms/widgets/common_widgets.dart';

void main() {
  testWidgets('AppProgress bar has height and fills to its value', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeManager.instance.themeData,
      home: const Scaffold(
        body: Center(child: SizedBox(width: 200, child: AppProgress(value: 0.6))),
      ),
    ));
    await tester.pumpAndSettle();
    final bar = find.descendant(of: find.byType(AppProgress), matching: find.byType(DecoratedBox)).last;
    final size = tester.getSize(bar);
    expect(size.height, 8);
    expect(size.width, closeTo(120, 0.5));
  });

  testWidgets('Undo snack closes after its time even with accessibility navigation on', (tester) async {
    bool? undone;
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeManager.instance.themeData,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => undone = await showUndoSnack(context, 'Notification deleted'),
            child: const Text('go'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('Notification deleted'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Notification deleted'), findsNothing);
    expect(undone, isFalse);
  });
}
