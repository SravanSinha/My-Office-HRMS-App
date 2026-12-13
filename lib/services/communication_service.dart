import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/communication_model.dart';

class CommunicationService {
  CommunicationService._();
  static final CommunicationService instance = CommunicationService._();

  final ApiService _api = ApiService.instance;

  /// Active, non-expired announcements (the server filters expiry).
  Future<ApiResult<List<Announcement>>> announcements({String? priority}) async {
    final res = await _api.post(ApiConfig.announcementsMy, body: {
      if (priority != null) 'priority': priority,
    });
    return res.map((d) => Json.list(d).map((e) => Announcement(Json.map(e))).toList());
  }

  /// Initial load: only [limit]. Poll: [sinceId]. Older messages: [beforeId].
  Future<ApiResult<ChatBatch>> messages({
    required int projectId,
    int? sinceId,
    int? beforeId,
    int limit = 50,
  }) async {
    final res = await _api.post(ApiConfig.chatMessages, body: {
      'project_id': projectId,
      if (sinceId != null) 'since_id': sinceId,
      if (beforeId != null) 'before_id': beforeId,
      'limit': limit,
    });
    return res.map((d) => ChatBatch(Json.map(d)));
  }

  /// Always multipart, even without attachments.
  Future<ApiResult<ChatMessage>> send({
    required int projectId,
    required String body,
    List<String> filePaths = const [],
  }) async {
    final res = await _api.post(
      ApiConfig.chatSend,
      fields: {'project_id': projectId, 'body': body},
      files: [for (final p in filePaths) UploadFile('attachments', p)],
    );
    return res.map((d) => ChatMessage(Json.map(d)));
  }

  Future<ApiResult<dynamic>> deleteMessage(int messageId) =>
      _api.post(ApiConfig.chatDelete, body: {'message_id': messageId});
}
