import '../config/api_config.dart';
import '../core/network/api_service.dart';

class TicketCategory extends JsonModel {
  const TicketCategory(super.raw);

  int get id => intOr('id');
  String get name => text('name');
  String? get description => str('description');
}

/// A ticket row (list) or the ticket object of the detail response.
class Ticket extends JsonModel {
  const Ticket(super.raw);

  int get id => intOr('id');
  String get code => text('ticket_code');
  String get subject => text('subject');

  /// Only in the detail response.
  String get description => text('description');
  String? get attachmentUrl => ApiConfig.mediaUrl(str('attachment'));

  String get categoryName => Json.str(obj('category')['name']) ?? '';

  /// LOW | MEDIUM | HIGH | URGENT
  String get priority => text('priority', 'MEDIUM').toUpperCase();

  /// OPEN | IN_PROGRESS | ON_HOLD | RESOLVED | CLOSED
  String get status => text('status').toUpperCase();
  bool get isClosed => status == 'CLOSED';

  String? get raisedByName => obj('raised_by').isEmpty ? null : Json.str(obj('raised_by')['full_name']);
  String? get assignedToName => obj('assigned_to').isEmpty ? null : Json.str(obj('assigned_to')['full_name']);

  DateTime? get createdAt => date('created_at');
  DateTime? get updatedAt => date('updated_at');
  DateTime? get resolvedAt => date('resolved_at');
  DateTime? get closedAt => date('closed_at');
}

/// A comment, or a system entry of the ticket history (is_system).
class TicketComment extends JsonModel {
  const TicketComment(super.raw);

  int get id => intOr('id');
  String? get authorName => obj('author').isEmpty ? null : Json.str(obj('author')['name']);
  String get message => text('message');
  String? get attachmentUrl => ApiConfig.mediaUrl(str('attachment'));
  bool get isSystem => flag('is_system');
  DateTime? get createdAt => date('created_at');

  bool get attachmentIsImage {
    final n = (str('attachment') ?? '').toLowerCase().split('?').first;
    return const ['.jpg', '.jpeg', '.png', '.gif', '.webp', '.heic'].any(n.endsWith);
  }
}

/// Detail response: ticket + history + what I may do.
class TicketDetail extends JsonModel {
  const TicketDetail(super.raw);

  Ticket get ticket => Ticket(obj('ticket'));
  List<TicketComment> get comments => arr('comments').map((e) => TicketComment(Json.map(e))).toList();

  /// RAISER, HANDLER, MANAGER
  List<String> get roles => arr('my_roles').map((e) => '$e'.toUpperCase()).toList();
  bool get isRaiser => roles.contains('RAISER');

  Map<String, dynamic> get _allowed => obj('allowed_actions');

  /// Only these status buttons are shown.
  List<String> get statusMoves => Json.list(_allowed['status_moves']).map((e) => '$e'.toUpperCase()).toList();
  bool get canComment => Json.boolOf(_allowed['comment']);
}
