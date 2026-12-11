// import 'package:flutter_test/flutter_test.dart';
// import 'package:office_management_mobile/models/notification_model.dart';
// import 'package:office_management_mobile/common/common_widgets.dart';
// import 'package:office_management_mobile/config/api_service.dart';
// import 'package:office_management_mobile/models/communication_model.dart';
// import 'package:office_management_mobile/models/expense_model.dart';
// import 'package:office_management_mobile/models/leave_model.dart';
// import 'package:office_management_mobile/models/project_model.dart';
// import 'package:office_management_mobile/models/shift_model.dart';
//
// void main() {
//   group('Fmt', () {
//     test('money uses Indian digit grouping', () {
//       expect(Fmt.money(25400), '₹25,400.00');
//       expect(Fmt.money(1234567.8), '₹12,34,567.80');
//       expect(Fmt.money(0), '₹0.00');
//     });
//
//     test('minutes', () {
//       expect(Fmt.minutes(0), '0m');
//       expect(Fmt.minutes(45), '45m');
//       expect(Fmt.minutes(480), '8h');
//       expect(Fmt.minutes(450), '7h 30m');
//     });
//
//     test('isoWithOffset keeps a timezone offset', () {
//       final s = Fmt.isoWithOffset(DateTime(2026, 12, 25, 18, 30));
//       expect(RegExp(r'^2026-12-25T18:30:00[+-]\d{2}:\d{2}$').hasMatch(s), isTrue);
//     });
//
//     test('masking', () {
//       expect(Fmt.mask('1234567890'), 'XXXXXX7890');
//       expect(Fmt.maskUpi('rahul@okhdfcbank'), 'r****@okhdfcbank');
//       expect(Fmt.mask(null), '—');
//     });
//
//     test('days', () {
//       expect(Fmt.days(9), '9');
//       expect(Fmt.days(9.5), '9.5');
//     });
//   });
//
//   group('ApiResult', () {
//     test('map converts successful payloads', () {
//       const r = ApiResult<dynamic>(ok: true, statusCode: 200, message: 'ok', rawData: {'a': 1});
//       final mapped = r.map((d) => Json.map(d)['a']);
//       expect(mapped.ok, isTrue);
//       expect(mapped.data, 1);
//     });
//
//     test('map passes failures through with the backend message', () {
//       const r = ApiResult<dynamic>(
//         ok: false,
//         statusCode: 400,
//         message: 'Invalid OTP.',
//         rawData: {'remaining_attempts': 3},
//       );
//       final mapped = r.map((d) => 1);
//       expect(mapped.ok, isFalse);
//       expect(mapped.message, 'Invalid OTP.');
//       expect(Json.intOf(Json.map(mapped.rawData)['remaining_attempts']), 3);
//     });
//
//     test('errorLines are readable', () {
//       const r = ApiResult<dynamic>(
//         ok: false,
//         statusCode: 400,
//         message: 'Validation failed.',
//         errors: {
//           'email': ['Enter a valid email address.'],
//           'non_field_errors': ['Something else.'],
//         },
//       );
//       expect(r.errorLines, ['Email: Enter a valid email address.', 'Something else.']);
//     });
//   });
//
//   group('Models', () {
//     test('LeaveBalance parses decimal strings', () {
//       const b = LeaveBalance({'available_days': '9.00', 'used_days': '2.00', 'leave_type_name': 'Casual Leave'});
//       expect(b.available, 9.0);
//       expect(b.used, 2.0);
//       expect(b.leaveTypeName, 'Casual Leave');
//     });
//
//     test('LeaveApplication cancel rules', () {
//       expect(const LeaveApplication({'status': 'PENDING'}).canCancel, isTrue);
//       expect(const LeaveApplication({'status': 'APPROVED'}).canCancel, isTrue);
//       expect(const LeaveApplication({'status': 'REJECTED'}).canCancel, isFalse);
//       expect(const LeaveApplication({'status': 'CANCELLED'}).canCancel, isFalse);
//     });
//
//     test('ProjectAllocation exposes the allocation id, project id only if sent', () {
//       const a = ProjectAllocation({'id': 30, 'project_name': 'Website Revamp', 'is_project_head': true});
//       expect(a.allocationId, 30);
//       expect(a.projectId, isNull);
//       expect(a.isHead, isTrue);
//       expect(const ProjectAllocation({'id': 1, 'project_id': 12}).projectId, 12);
//     });
//   });
//
//   group('StatusChip', () {
//     test('maps documented statuses', () {
//       expect(StatusChip.resolve('INCOMPLETE').$1, 'In progress');
//       expect(StatusChip.resolve('PENDING_REVIEW').$2, StatusKind.danger);
//       expect(StatusChip.resolve('PARTIALLY_PAID').$1, 'Partially paid');
//       expect(StatusChip.resolve('WEEKLY_OFF').$2, StatusKind.neutral);
//     });
//   });
//
//   group('Communications models', () {
//     test('announcement priority and attachments', () {
//       const a = Announcement({
//         'id': 1,
//         'title': 'Office closed',
//         'priority': 'high',
//         'is_pinned': true,
//         'attachments': [
//           {'id': 10, 'title': 'notice.pdf', 'file': 'https://cdn.example.com/notice.pdf'},
//           {'id': 11, 'title': 'map.png', 'file': 'https://cdn.example.com/map.png'},
//         ],
//       });
//       expect(a.priority, 'HIGH');
//       expect(a.isPinned, isTrue);
//       expect(a.attachments.length, 2);
//       expect(a.attachments.first.isImage, isFalse);
//       expect(a.attachments.last.isImage, isTrue);
//       expect(a.attachments.first.url, 'https://cdn.example.com/notice.pdf');
//     });
//
//     test('chat sender: admin has no employee code', () {
//       expect(const ChatSender({'name': 'Admin', 'employee_code': null, 'role_label': 'Admin'}).isAdmin, isTrue);
//       expect(const ChatSender({'name': 'Rahul', 'employee_code': 'EMP-000025'}).isAdmin, isFalse);
//     });
//
//     test('chat batch uses can_current_user_post as the gate', () {
//       const b = ChatBatch({
//         'project_id': 12,
//         'posting_permission': 'admin_only',
//         'can_current_user_post': false,
//         'latest_id': 503,
//         'messages': [
//           {'id': 503, 'body': '[deleted]', 'is_deleted': true, 'sender': {'name': 'X'}},
//         ],
//       });
//       expect(b.canPost, isFalse);
//       expect(b.postingPermission, 'ADMIN_ONLY');
//       expect(b.latestId, 503);
//       expect(b.messages.single.isDeleted, isTrue);
//     });
//   });
//
//   group('Expense models', () {
//     test('13 expense types', () => expect(kExpenseTypes.length, 13));
//
//     test('only PENDING claims can be cancelled', () {
//       expect(const Reimbursement({'status': 'pending'}).canCancel, isTrue);
//       expect(const Reimbursement({'status': 'APPROVED'}).canCancel, isFalse);
//       expect(const Reimbursement({'status': 'PAID'}).canCancel, isFalse);
//     });
//
//     test('amount and reviewer parsing', () {
//       const r = Reimbursement({
//         'amount': '450.00',
//         'reviewed_by_details': {'full_name': 'Admin User'},
//         'upi_link': null,
//       });
//       expect(r.amount, 450.0);
//       expect(r.reviewedBy, 'Admin User');
//       expect(r.upiLink, isNull);
//       expect(r.paidBy, isNull);
//     });
//   });
//
//   group('Shift models', () {
//     test('clock formatting', () {
//       expect(ShiftAssignment.clock('09:30:00'), '9:30 AM');
//       expect(ShiftAssignment.clock('18:30:00'), '6:30 PM');
//       expect(ShiftAssignment.clock('00:05:00'), '12:05 AM');
//       expect(ShiftAssignment.clock('12:00:00'), '12:00 PM');
//     });
//
//     test('length handles overnight shifts', () {
//       const day = ShiftAssignment({'start_time': '09:30:00', 'end_time': '18:30:00'});
//       const night = ShiftAssignment({'start_time': '22:00:00', 'end_time': '06:00:00', 'crosses_midnight': true});
//       expect(day.length, const Duration(hours: 9));
//       expect(night.length, const Duration(hours: 8));
//     });
//
//     test('server flags are used as received', () {
//       const m = MyShifts({
//         'current_shift': null,
//         'assignments': [
//           {'assignment_id': 2, 'is_future': true},
//           {'assignment_id': 1, 'is_past': true},
//         ],
//       });
//       expect(m.current, isNull);
//       expect(m.upcoming.single.assignmentId, 2);
//       expect(m.history.single.assignmentId, 1);
//     });
//   });
//
//   group('Notification models', () {
//     test('page parsing and reference handling', () {
//       const page = NotificationPageData({
//         'unread_count': 2,
//         'has_more': true,
//         'notifications': [
//           {'id': 9, 'event_code': 'TASK_ASSIGNED', 'title': 'T', 'body': 'B', 'reference_type': 'task', 'reference_id': 4, 'priority': 'HIGH', 'is_read': false},
//           {'id': 8, 'event_code': 'PASSWORD_CHANGED', 'title': 'P', 'body': 'B', 'reference_type': null, 'reference_id': null, 'priority': 'NORMAL', 'is_read': true},
//         ],
//       });
//       expect(page.unreadCount, 2);
//       expect(page.hasMore, isTrue);
//       final first = page.notifications.first;
//       expect(first.isHigh, isTrue);
//       expect(first.hasTarget, isTrue);
//       expect(first.asRead().isRead, isTrue);
//       expect(page.notifications.last.hasTarget, isFalse);
//     });
//   });
// }
