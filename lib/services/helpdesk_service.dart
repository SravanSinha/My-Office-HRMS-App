import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/helpdesk_model.dart';

class HelpdeskService {
  HelpdeskService._();
  static final HelpdeskService instance = HelpdeskService._();

  final ApiService _api = ApiService.instance;

  Future<ApiResult<List<TicketCategory>>> categories() async {
    final res = await _api.post(ApiConfig.ticketCategories, body: const {});
    return res.map((d) => Json.list(d).map((e) => TicketCategory(Json.map(e))).toList());
  }

  /// [view]: `raised` (default) or `assigned`. [status] optional.
  Future<ApiResult<List<Ticket>>> myTickets({String view = 'raised', String? status}) async {
    final res = await _api.post(ApiConfig.ticketsMy, body: {
      'view': view,
      if (status != null) 'status': status,
    });
    return res.map((d) => Json.list(d).map((e) => Ticket(Json.map(e))).toList());
  }

  Future<ApiResult<TicketDetail>> detail(int ticketId) async {
    final res = await _api.post(ApiConfig.ticketDetail, body: {'ticket_id': ticketId});
    return res.map((d) => TicketDetail(Json.map(d)));
  }

  /// Multipart (one optional screenshot). Returns the detail data.
  Future<ApiResult<TicketDetail>> create({
    required int categoryId,
    required String subject,
    required String description,
    String priority = 'MEDIUM',
    String? attachmentPath,
  }) async {
    final res = await _api.post(
      ApiConfig.ticketCreate,
      fields: {
        'category_id': categoryId,
        'subject': subject,
        'description': description,
        'priority': priority,
      },
      files: [if (attachmentPath != null) UploadFile('attachment', attachmentPath)],
    );
    return res.map((d) => TicketDetail(Json.map(d)));
  }

  Future<ApiResult<TicketDetail>> comment({
    required int ticketId,
    required String message,
    String? attachmentPath,
  }) async {
    final res = await _api.post(
      ApiConfig.ticketComment,
      fields: {'ticket_id': ticketId, 'message': message},
      files: [if (attachmentPath != null) UploadFile('attachment', attachmentPath)],
    );
    return res.map((d) => TicketDetail(Json.map(d)));
  }

  /// [status]: CLOSED, OPEN, or (when I handle the ticket) another allowed move.
  Future<ApiResult<TicketDetail>> updateStatus({
    required int ticketId,
    required String status,
    String? note,
  }) async {
    final res = await _api.post(ApiConfig.ticketStatus, body: {
      'ticket_id': ticketId,
      'status': status,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    });
    return res.map((d) => TicketDetail(Json.map(d)));
  }
}
