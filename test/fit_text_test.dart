import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office_hrms/widgets/fit_text.dart';

Widget _box(double w, Widget child) => MaterialApp(
      home: Scaffold(body: Align(alignment: Alignment.topLeft, child: SizedBox(width: w, child: child))),
    );

double _size(WidgetTester t) => t.widget<Text>(find.byType(Text).first).style?.fontSize ?? 14;

void main() {
  testWidgets('short text keeps its size', (t) async {
    await t.pumpWidget(_box(300, const FitText('Present', style: TextStyle(fontSize: 14))));
    expect(_size(t), 14);
  });

  testWidgets('slightly long text shrinks a little instead of being cut', (t) async {
    // Test font: 14px per letter. 11 letters = 154px in a 140px box.
    await t.pumpWidget(_box(140, const FitText('Working day', style: TextStyle(fontSize: 14))));
    final s = _size(t);
    expect(s, lessThan(14));
    expect(s, greaterThanOrEqualTo(14 * 0.8));
    expect(t.takeException(), isNull);
  });

  testWidgets('never shrinks below 80%', (t) async {
    await t.pumpWidget(_box(60, const FitText('A very long label indeed', style: TextStyle(fontSize: 14))));
    expect(_size(t), closeTo(14 * 0.8, 0.001));
    expect(t.takeException(), isNull);
  });

  testWidgets('split row keeps both on one line when there is room', (t) async {
    await t.pumpWidget(_box(400, const SplitRow(left: Text('Title'), right: Text('Note'))));
    expect(t.getTopLeft(find.text('Title')).dy, t.getTopLeft(find.text('Note')).dy);
    expect(t.getTopRight(find.text('Note')).dx, 400);
  });

  testWidgets('split row moves the note under the title when tight', (t) async {
    await t.pumpWidget(_box(200, const SplitRow(left: Text('This month'), right: Text('Tap for details'))));
    expect(t.getTopLeft(find.text('Tap for details')).dy, greaterThan(t.getTopLeft(find.text('This month')).dy));
    expect(t.takeException(), isNull);
  });
}
