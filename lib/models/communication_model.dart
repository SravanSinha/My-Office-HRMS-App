import '../config/api_config.dart';
import '../core/network/api_service.dart';

/// A file attached to an announcement or chat message.
class AttachmentFile extends JsonModel {
  const AttachmentFile(super.raw);

  int get id => intOr('id');
  String get title => text('title', 'Attachment');
  String? get url => ApiConfig.mediaUrl(str('file'));
  DateTime? get createdAt => date('created_at');

  String get extension {
    final name = (title.isNotEmpty ? title : (str('file') ?? '')).toLowerCase();
    final dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(dot + 1);
  }

  bool get isImage => const {'jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp', 'heic'}.contains(extension);
}

class Announcement extends JsonModel {
  const Announcement(super.raw);

  int get id => intOr('id');
  String get title => text('title');
  String get description => text('description');

  /// NORMAL | HIGH | URGENT
  String get priority => text('priority', 'NORMAL').toUpperCase();
  bool get isPinned => flag('is_pinned');
  DateTime? get expiresAt => date('expires_at');
  String get createdByName => text('created_by_name');
  DateTime? get createdAt => date('created_at');
  List<AttachmentFile> get attachments =>
      arr('attachments').map((e) => AttachmentFile(Json.map(e))).toList();
}

/// Same shape for employee and admin senders.
class ChatSender extends JsonModel {
  const ChatSender(super.raw);

  int get id => intOr('id');
  String get name => text('name');
  String get email => text('email');
  String? get photoUrl => ApiConfig.mediaUrl(str('profile_photo'));
  String? get employeeCode => str('employee_code');
  String get roleLabel => text('role_label');

  /// Display only: admins have no employee code.
  bool get isAdmin => employeeCode == null;
}

class ChatMessage extends JsonModel {
  const ChatMessage(super.raw);

  int get id => intOr('id');
  String get body => text('body');
  ChatSender get sender => ChatSender(obj('sender'));
  List<AttachmentFile> get attachments =>
      arr('attachments').map((e) => AttachmentFile(Json.map(e))).toList();
  bool get isDeleted => flag('is_deleted');
  DateTime? get createdAt => date('created_at');
}

/// Response of the project-chat messages endpoint.
class ChatBatch extends JsonModel {
  const ChatBatch(super.raw);

  int? get projectId => intOrNull('project_id');

  /// ADMIN_ONLY | ADMIN_AND_HEAD | ALL_MEMBERS (display only).
  String get postingPermission => text('posting_permission').toUpperCase();

  /// The single gate for showing the message input.
  bool get canPost => flag('can_current_user_post');
  int? get latestId => intOrNull('latest_id');
  List<ChatMessage> get messages => arr('messages').map((e) => ChatMessage(Json.map(e))).toList();
}
