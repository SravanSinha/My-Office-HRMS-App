import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office_hrms/core/theme/app_theme.dart';
import 'package:my_office_hrms/models/register_model.dart';
import 'package:my_office_hrms/models/shift_model.dart';
import 'package:my_office_hrms/pages/attendance/widgets/attendance_rules.dart';
import 'package:my_office_hrms/widgets/common_widgets.dart';

DateTime _ago(int n) => AttendanceRules.today.subtract(Duration(days: n));
String _k(DateTime d) => Fmt.ymd(d);
RegisterDay _day(DateTime d, Map<String, dynamic> m) => RegisterDay(d, m);

CorrectionContext _ctx({
  Map<String, RegisterDay> days = const {},
  Set<String> holidays = const {},
  Set<String> pendingDays = const {},
  Set<String> pendingFields = const {},
  List<ShiftAssignment> shifts = const [],
}) =>
    CorrectionContext(
      days: days,
      holidays: holidays,
      pendingFields: pendingFields,
      pendingDays: pendingDays,
      shifts: shifts,
      registerLoaded: true,
    );

void main() {
  group('Missed day', () {
    test('a past day with nothing recorded, inside the window, is allowed', () {
      expect(_ctx().missedDayProblem(_ago(3)), isNull);
    });
    test('today and older than the window are refused', () {
      expect(_ctx().missedDayProblem(_ago(0)), isNotNull);
      expect(_ctx().missedDayProblem(_ago(AttendanceRules.correctionWindowDays + 1)), isNotNull);
    });
    test('days with punches, holidays, weekly offs, leave or a pending request are refused', () {
      final p = _ago(2), h = _ago(4), wo = _ago(5), l = _ago(6), pend = _ago(7), ab = _ago(8);
      final c = _ctx(
        days: {
          _k(p): _day(p, {'status': 'INCOMPLETE', 'record_id': 1, 'in': '09:00'}),
          _k(wo): _day(wo, {'status': 'WEEKLY_OFF'}),
          _k(l): _day(l, {'status': 'ON_LEAVE', 'record_id': 2, 'leave_type': 'Sick'}),
          _k(ab): _day(ab, {'status': 'ABSENT', 'record_id': 3}),
        },
        holidays: {_k(h)},
        pendingDays: {_k(pend)},
      );
      expect(c.missedDayProblem(p), contains('punches'));
      expect(c.missedDayProblem(h), contains('holiday'));
      expect(c.missedDayProblem(wo), contains('weekly off'));
      expect(c.missedDayProblem(l), contains('leave'));
      expect(c.missedDayProblem(pend), contains('pending'));
      expect(c.missedDayProblem(ab), isNull, reason: 'absent with no punches is a real missed day');
    });
  });

  group('Overnight shift', () {
    test('uses the shift that covers the day', () {
      final c = _ctx(shifts: [
        ShiftAssignment({'crosses_midnight': true, 'effective_from': _k(_ago(10))}),
        ShiftAssignment({'crosses_midnight': false, 'effective_from': _k(_ago(60)), 'effective_to': _k(_ago(11))}),
      ]);
      expect(c.crossesMidnight(_ago(2)), isTrue);
      expect(c.crossesMidnight(_ago(20)), isFalse);
      expect(c.crossesMidnight(_ago(90)), isNull);
    });
  });

  test('pending field lock is per record and field', () {
    final c = _ctx(pendingFields: {'7|CHECK_OUT'});
    expect(c.isPending(7, 'CHECK_OUT'), isTrue);
    expect(c.isPending(7, 'CHECK_IN'), isFalse);
    expect(c.isPending(8, 'CHECK_OUT'), isFalse);
  });

  test('comp off: only worked days off that are not claimed yet', () {
    final wo = _ago(3), h = _ago(5), plain = _ago(6), claimed = _ago(9), absentOff = _ago(10);
    final d = CompOffDays({
      _k(wo): _day(wo, {'status': 'PRESENT', 'record_id': 1, 'in': '10:00', 'day_off': 'WEEKLY_OFF'}),
      _k(h): _day(h, {'status': 'HALF_DAY', 'record_id': 2, 'in': '10:00', 'day_off': 'HOLIDAY'}),
      _k(plain): _day(plain, {'status': 'PRESENT', 'record_id': 3, 'in': '09:00'}),
      _k(claimed): _day(claimed, {'status': 'PRESENT', 'record_id': 4, 'in': '10:00', 'day_off': 'WEEKLY_OFF'}),
      _k(absentOff): _day(absentOff, {'status': 'WEEKLY_OFF'}),
    }, {_k(claimed)});
    expect(d.eligible(wo), isTrue);
    expect(d.eligible(h), isTrue);
    expect(d.eligible(plain), isFalse);
    expect(d.eligible(claimed), isFalse);
    expect(d.eligible(absentOff), isFalse);
    expect(d.eligible(AttendanceRules.today), isFalse);
    expect(d.any, isTrue);
  });

  test('first selectable day searches back, then forward', () {
    final first = _ago(10), last = _ago(1);
    expect(AttendanceRules.firstSelectable(last, first, last, (d) => d == _ago(4)), _ago(4));
    expect(AttendanceRules.firstSelectable(_ago(8), first, last, (d) => d == _ago(2)), _ago(2));
    expect(AttendanceRules.firstSelectable(last, first, last, (d) => false), isNull);
  });

  testWidgets('a locked date field shows a lock and does not open the picker', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: ThemeManager.instance.themeData,
      home: Scaffold(
        body: DateField(
          label: 'Missed day',
          value: _ago(2),
          locked: true,
          firstDate: _ago(30),
          lastDate: _ago(1),
          onChanged: (_) {},
        ),
      ),
    ));
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
    await t.tap(find.text('Missed day'));
    await t.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsNothing);
  });

  testWidgets('the picker greys out days that are not allowed', (t) async {
    final ok = _ago(3);
    await t.pumpWidget(MaterialApp(
      theme: ThemeManager.instance.themeData,
      home: Scaffold(
        body: DateField(
          label: 'Missed day',
          value: null,
          firstDate: _ago(30),
          lastDate: _ago(1),
          selectable: (d) => d == ok,
          onChanged: (_) {},
        ),
      ),
    ));
    await t.tap(find.text('Missed day'));
    await t.pumpAndSettle();
    final dlg = t.widget<DatePickerDialog>(find.byType(DatePickerDialog));
    expect(dlg.initialDate, ok);
    expect(dlg.selectableDayPredicate!(ok), isTrue);
    expect(dlg.selectableDayPredicate!(_ago(2)), isFalse);
  });
}
