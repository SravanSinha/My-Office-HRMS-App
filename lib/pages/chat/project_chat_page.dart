import 'dart:async';

import 'package:flutter/material.dart';

import '../../widgets/attachments.dart';
import '../../widgets/common_widgets.dart';
import '../../core/theme/app_theme.dart';
import '../../core/network/api_service.dart';
import '../../models/communication_model.dart';
import '../../services/auth_service.dart';
import '../../services/communication_service.dart';

/// Chat of one project. Messages are refreshed every 9 seconds while this
/// screen is open and the app is in the foreground.
class ProjectChatPage extends StatefulWidget {
  const ProjectChatPage({
    super.key,
    required this.projectId,
    required this.projectName,
    this.isHead = false,
  });

  final int projectId;
  final String projectName;

  /// Project heads may delete any message; members only their own (15 minutes).
  final bool isHead;

  @override
  State<ProjectChatPage> createState() => _ProjectChatPageState();
}

class _ProjectChatPageState extends State<ProjectChatPage> with WidgetsBindingObserver {
  static const int _limit = 50;
  static const int _maxChars = 2000;
  static const Duration _pollEvery = Duration(seconds: 9);
  static const Duration _deleteWindow = Duration(minutes: 15);

  final _service = CommunicationService.instance;
  final _input = TextEditingController();
  final List<String> _files = [];

  List<ChatMessage> _messages = [];
  bool _loading = true;
  String? _error;
  bool _canPost = false;
  String _permission = '';
  int? _latestId;
  bool _hasMore = false;
  bool _loadingOlder = false;
  bool _sending = false;
  bool _polling = false;
  ApiResult<dynamic>? _sendResult;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadInitial();
    _startTimer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _input.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _poll(); // one backfill after being away
      _startTimer();
    } else {
      _timer?.cancel();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(_pollEvery, (_) => _poll());
  }

  // ---------------------------------------------------------------- loading

  void _applyBatch(ChatBatch b) {
    _canPost = b.canPost;
    _permission = b.postingPermission;
    if (b.latestId != null && (_latestId == null || b.latestId! > _latestId!)) _latestId = b.latestId;
  }

  List<ChatMessage> _merge(List<ChatMessage> base, List<ChatMessage> incoming) {
    final byId = {for (final m in base) m.id: m};
    for (final m in incoming) {
      byId[m.id] = m;
    }
    return byId.values.toList()..sort((a, b) => a.id.compareTo(b.id));
  }

  Future<void> _loadInitial() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await _service.messages(projectId: widget.projectId, limit: _limit);
    if (!mounted) return;
    final b = r.data;
    if (!r.ok || b == null) {
      setState(() {
        _loading = false;
        _error = r.message;
      });
      return;
    }
    setState(() {
      _applyBatch(b);
      _messages = _merge(const [], b.messages);
      _hasMore = b.messages.length >= _limit;
      _loading = false;
    });
  }

  Future<void> _poll() async {
    if (_polling || _loading || _error != null || _sending || !mounted) return;
    _polling = true;
    try {
      final r = await _service.messages(projectId: widget.projectId, sinceId: _latestId, limit: _limit);
      final b = r.data;
      if (!mounted || !r.ok || b == null) return;
      setState(() {
        _applyBatch(b);
        if (b.messages.isNotEmpty) _messages = _merge(_messages, b.messages);
      });
    } finally {
      _polling = false;
    }
  }

  Future<void> _loadOlder() async {
    if (_loadingOlder || _messages.isEmpty) return;
    setState(() => _loadingOlder = true);
    final r = await _service.messages(projectId: widget.projectId, beforeId: _messages.first.id, limit: _limit);
    if (!mounted) return;
    final b = r.data;
    if (!r.ok || b == null) {
      setState(() => _loadingOlder = false);
      showAppSnack(context, r.message, error: true);
      return;
    }
    setState(() {
      _loadingOlder = false;
      _hasMore = b.messages.length >= _limit;
      _messages = _merge(_messages, b.messages);
    });
  }

  // ---------------------------------------------------------------- sending

  bool get _canSend => _canPost && !_sending && _input.text.trim().isNotEmpty && _input.text.length <= _maxChars;

  Future<void> _send() async {
    if (!_canSend) return;
    setState(() {
      _sending = true;
      _sendResult = null;
    });
    final r = await _service.send(projectId: widget.projectId, body: _input.text.trim(), filePaths: _files);
    if (!mounted) return;
    final m = r.data;
    if (r.ok && m != null) {
      setState(() {
        _sending = false;
        _messages = _merge(_messages, [m]);
        if (_latestId == null || m.id > _latestId!) _latestId = m.id;
        _input.clear();
        _files.clear();
      });
      return;
    }
    // Keep the text and files so the user can retry.
    setState(() {
      _sending = false;
      _sendResult = r;
    });
  }

  Future<void> _addFiles() async {
    final paths = await chooseAttachments(context);
    if (paths.isEmpty || !mounted) return;
    setState(() {
      for (final p in paths) {
        if (!_files.contains(p)) _files.add(p);
      }
    });
  }

  // --------------------------------------------------------------- deleting

  bool _isMine(ChatMessage m) {
    final mine = AuthService.instance.user?.email.toLowerCase() ?? '';
    return mine.isNotEmpty && m.sender.email.toLowerCase() == mine;
  }

  bool _canDelete(ChatMessage m) {
    if (m.isDeleted) return false;
    if (widget.isHead) return true;
    final at = m.createdAt;
    return _isMine(m) && at != null && DateTime.now().difference(at) <= _deleteWindow;
  }

  Future<void> _delete(ChatMessage m) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete message?',
      message: 'It will be replaced with "[deleted]" for everyone in this project.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final r = await _service.deleteMessage(m.id);
    if (!mounted) return;
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      setState(() {
        _messages = [
          for (final x in _messages)
            if (x.id == m.id) ChatMessage({...x.raw, 'body': '[deleted]', 'is_deleted': true, 'attachments': const []}) else x,
        ];
      });
    }
  }

  void _showActions(ChatMessage m) {
    if (!_canDelete(m)) return;
    showAppSheet<void>(
      context,
      title: 'Message',
      builder: (ctx) => SoftButton(
        label: 'Delete message',
        icon: Icons.delete_outline_rounded,
        danger: true,
        onPressed: () {
          Navigator.of(ctx).pop();
          _delete(m);
        },
      ),
    );
  }

  // ------------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: widget.projectName,
      subtitle: 'Project chat',
      child: Column(
        children: [
          Expanded(child: _body(context)),
          if (!_loading && _error == null) _composer(context),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) return const SkeletonList(count: 5);
    if (_error != null) return ErrorView(message: _error!, onRetry: _loadInitial);
    if (_messages.isEmpty) {
      return const EmptyState(
        icon: Icons.forum_rounded,
        title: 'No messages yet',
        message: 'Messages posted in this project will show up here.',
      );
    }
    final msgs = _messages;
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      itemCount: msgs.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, j) {
        if (j == msgs.length) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Center(
              child: SoftButton(
                label: _loadingOlder ? 'Loading…' : 'Load older messages',
                icon: Icons.history_rounded,
                expanded: false,
                height: 40,
                onPressed: _loadingOlder ? null : _loadOlder,
              ),
            ),
          );
        }
        final i = msgs.length - 1 - j;
        final m = msgs[i];
        final prev = i > 0 ? msgs[i - 1] : null;
        final day = m.createdAt?.toLocal();
        final prevDay = prev?.createdAt?.toLocal();
        final newDay = day != null && (prevDay == null || !_sameDay(day, prevDay));
        return Column(
          children: [
            if (newDay) _DayLabel(day),
            _Bubble(
              message: m,
              mine: _isMine(m),
              onLongPress: _canDelete(m) ? () => _showActions(m) : null,
            ),
          ],
        );
      },
    );
  }

  bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  Widget _composer(BuildContext context) {
    final p = context.pal;
    if (!_canPost) {
      final text = switch (_permission) {
        'ADMIN_ONLY' => 'Only the admin can post in this chat.',
        'ADMIN_AND_HEAD' => 'Only the admin and project head can post in this chat.',
        _ => 'You cannot post in this chat.',
      };
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.glassFill,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: p.glassBorder),
        ),
        child: Row(
          children: [
            Icon(Icons.lock_outline_rounded, size: 18, color: p.textMuted),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: context.tt.bodyMedium)),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_sendResult != null) ...[
            ApiBanner.result(_sendResult!),
            const SizedBox(height: 8),
          ],
          if (_files.isNotEmpty) ...[
            PickedFilesWrap(paths: _files, onRemove: (f) => setState(() => _files.remove(f))),
            const SizedBox(height: 8),
            if (_input.text.trim().isEmpty) ...[
              Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 16, color: p.warning),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Type a message to send with your attachment.',
                      style: context.tt.bodySmall!.copyWith(color: p.warning),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: AppIconButton(icon: Icons.attach_file_rounded, onTap: _sending ? null : _addFiles),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppTextField(
                  controller: _input,
                  label: _files.isEmpty ? 'Message' : 'Message (required)',
                  maxLines: 5,
                  minLines: 1,
                  maxLength: _maxChars,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: _sending
                    ? const SizedBox(width: 44, height: 44, child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))))
                    : AppIconButton(
                        icon: Icons.send_rounded,
                        color: _canSend ? p.primary : null,
                        onTap: _canSend ? _send : null,
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayLabel extends StatelessWidget {
  const _DayLabel(this.day);
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = DateTime(day.year, day.month, day.day);
    final diff = today.difference(d).inDays;
    final label = diff == 0 ? 'Today' : (diff == 1 ? 'Yesterday' : Fmt.date(day));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(child: Text(label, style: context.tt.labelMedium!.copyWith(color: context.pal.textMuted))),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.mine, this.onLongPress});
  final ChatMessage message;
  final bool mine;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final m = message;
    final s = m.sender;
    final maxW = MediaQuery.sizeOf(context).width * 0.74;

    final bubble = GestureDetector(
      onLongPress: onLongPress,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxW > 520 ? 520 : maxW),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        decoration: BoxDecoration(
          color: m.isDeleted ? p.glassFill.withValues(alpha: 0.5) : (mine ? p.primary.withValues(alpha: 0.18) : p.glassFill),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(mine ? 18 : 4),
            bottomRight: Radius.circular(mine ? 4 : 18),
          ),
          border: Border.all(color: mine && !m.isDeleted ? p.primary.withValues(alpha: 0.4) : p.glassBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!mine)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Wrap(
                  spacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(s.name, style: context.tt.labelLarge!.copyWith(color: p.primary)),
                    if (s.roleLabel.isNotEmpty)
                      Text(s.roleLabel, style: context.tt.bodySmall!.copyWith(color: p.textMuted)),
                  ],
                ),
              ),
            if (m.isDeleted)
              Text('[deleted]', style: context.tt.bodyMedium!.copyWith(color: p.textMuted, fontStyle: FontStyle.italic))
            else ...[
              Text(m.body, style: context.tt.bodyMedium),
              if (m.attachments.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final f in m.attachments) RemoteAttachment(title: f.title, url: f.url, isImage: f.isImage),
                  ],
                ),
              ],
            ],
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                m.createdAt == null ? '' : Fmt.time(m.createdAt!.toLocal()),
                style: context.tt.bodySmall!.copyWith(fontSize: 11, color: p.textMuted),
              ),
            ),
          ],
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!mine) ...[
            AppAvatar(name: s.name, imageUrl: s.photoUrl, size: 32),
            const SizedBox(width: 8),
          ],
          Flexible(child: bubble),
        ],
      ),
    );
  }
}
