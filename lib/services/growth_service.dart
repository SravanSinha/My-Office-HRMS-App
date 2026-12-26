import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/growth_model.dart';
import 'employee_service.dart';
import 'location_service.dart';

List<T> _rows<T>(dynamic d, T Function(Map<String, dynamic>) make) {
  final list = d is Map
      ? Json.list(d['results'] ?? d['rows'] ?? d['items'])
      : Json.list(d);
  return list.map((e) => make(Json.map(e))).toList();
}

/// Profile extras: corrections, documents, history, one-time photo.
class ProfileExtrasService {
  ProfileExtrasService._();
  static final ProfileExtrasService instance = ProfileExtrasService._();
  final ApiService _api = ApiService.instance;

  Future<ApiResult<List<ChangeField>>> fields() async =>
      (await _api.post(ApiConfig.changeFields))
          .map((d) => _rows(d, ChangeField.new));

  /// [changes] field -> new value. With a proof file the request is multipart
  /// and `changes` goes as JSON text.
  Future<ApiResult<ChangeRequest>> create({
    required Map<String, String> changes,
    required String reason,
    String? proofPath,
  }) async {
    final res = proofPath == null
        ? await _api.post(ApiConfig.changeCreate,
            body: {'changes': changes, 'reason': reason.trim()})
        : await _api.post(
            ApiConfig.changeCreate,
            fields: {'changes': jsonEncode(changes), 'reason': reason.trim()},
            files: [UploadFile('proof', proofPath)],
          );
    return res.map((d) => ChangeRequest(Json.map(d)));
  }

  Future<ApiResult<List<ChangeRequest>>> myRequests() async =>
      (await _api.post(ApiConfig.changeMy))
          .map((d) => _rows(d, ChangeRequest.new));

  Future<ApiResult<dynamic>> cancel(int id) =>
      _api.post(ApiConfig.changeCancel, body: {'request_id': id});

  Future<ApiResult<MyDocuments>> documents() async {
    final res = await _api.post(ApiConfig.myDocuments);
    return res.map((d) {
      final m = Json.map(d);
      final docs = Json.list(m['documents'] ?? d)
          .map((e) => MyDocument(Json.map(e)))
          .toList();
      final ack = Json.intOf(m['to_acknowledge']) ??
          docs.where((x) => x.needsAck).length;
      return MyDocuments(docs, ack);
    });
  }

  Future<ApiResult<dynamic>> acknowledge(int id) =>
      _api.post(ApiConfig.myDocumentAck, body: {'document_id': id});

  Future<ApiResult<List<JobEvent>>> history() async =>
      (await _api.post(ApiConfig.myHistory)).map((d) => _rows(d, JobEvent.new));

  Future<ApiResult<dynamic>> setPhoto(String path) async {
    final res = await _api.post(ApiConfig.myPhotoSet,
        fields: const {}, files: [UploadFile('photo', path)]);
    if (res.ok) EmployeeService.instance.clear();
    return res;
  }
}

/// Performance reviews, goals and task ratings.
class PerformanceService {
  PerformanceService._();
  static final PerformanceService instance = PerformanceService._();
  final ApiService _api = ApiService.instance;

  Future<ApiResult<List<PerfReview>>> myReviews() async =>
      (await _api.post(ApiConfig.perfMyReviews))
          .map((d) => _rows(d, PerfReview.new));

  Future<ApiResult<List<PerfReview>>> teamReviews() async =>
      (await _api.post(ApiConfig.perfTeamReviews))
          .map((d) => _rows(d, PerfReview.new));

  Future<ApiResult<PerfReview>> detail(int id) async =>
      (await _api.post(ApiConfig.perfReviewDetail, body: {'review_id': id}))
          .map((d) => PerfReview(Json.map(d)));

  Future<ApiResult<dynamic>> saveGoal({
    int? reviewId,
    int? goalId,
    required String title,
    String? description,
    String? target,
    required int weight,
    int? progress,
  }) =>
      _api.post(ApiConfig.perfGoalSave, body: {
        if (goalId != null) 'goal_id': goalId else 'review_id': reviewId,
        'title': title.trim(),
        'description': (description ?? '').trim(),
        'target': (target ?? '').trim(),
        'weight': weight,
        if (progress != null) 'progress': progress,
      });

  Future<ApiResult<dynamic>> deleteGoal(int goalId) =>
      _api.post(ApiConfig.perfGoalDelete, body: {'goal_id': goalId});

  Future<ApiResult<dynamic>> submitSelf(int reviewId,
          {required int rating,
          required String comments,
          required Map<int, int> progress}) =>
      _api.post(ApiConfig.perfSelfReview, body: {
        'review_id': reviewId,
        'rating': rating,
        'comments': comments.trim(),
        'goals': [
          for (final e in progress.entries)
            {'goal_id': e.key, 'progress': e.value}
        ],
      });

  Future<ApiResult<dynamic>> submitManager(int reviewId,
          {required int rating,
          required String comments,
          required Map<int, int> achievement}) =>
      _api.post(ApiConfig.perfManagerReview, body: {
        'review_id': reviewId,
        'rating': rating,
        'comments': comments.trim(),
        'goals': [
          for (final e in achievement.entries)
            {'goal_id': e.key, 'achievement': e.value}
        ],
      });

  Future<ApiResult<dynamic>> rateTask(int taskId,
          {required int rating, String comment = ''}) =>
      _api.post(ApiConfig.taskRate, body: {
        'task_id': taskId,
        'rating': rating,
        if (comment.trim().isNotEmpty) 'comment': comment.trim()
      });
}

/// Polls, surveys and kudos.
class EngagementService {
  EngagementService._();
  static final EngagementService instance = EngagementService._();
  final ApiService _api = ApiService.instance;

  Future<ApiResult<List<Survey>>> surveys({String status = 'ACTIVE'}) async =>
      (await _api.post(ApiConfig.surveysMy, body: {'status': status}))
          .map((d) => _rows(d, Survey.new));

  Future<ApiResult<Survey>> survey(int id) async =>
      (await _api.post(ApiConfig.surveyDetail, body: {'survey_id': id}))
          .map((d) => Survey(Json.map(d)));

  Future<ApiResult<Survey>> submit(
          int id, List<Map<String, dynamic>> answers) async =>
      (await _api.post(ApiConfig.surveySubmit,
              body: {'survey_id': id, 'answers': answers}))
          .map((d) => Survey(Json.map(d)));

  Future<ApiResult<KudosBadges>> badges() async {
    final res = await _api.post(ApiConfig.kudosBadges);
    return res.map((d) {
      final m = Json.map(d);
      return KudosBadges(
        enabled: Json.boolOf(m['enabled'] ?? true),
        monthlyLimit: Json.intOf(m['monthly_limit']),
        left: Json.intOf(m['left_this_month']),
        badges:
            Json.list(m['badges']).map((e) => KudosBadge(Json.map(e))).toList(),
      );
    });
  }

  Future<ApiResult<Kudos>> give(
          {required int to,
          required String badge,
          required String message,
          required bool isPublic}) async =>
      (await _api.post(ApiConfig.kudosGive, body: {
        'to_employee_id': to,
        'badge': badge,
        'message': message.trim(),
        'is_public': isPublic,
      }))
          .map((d) => Kudos(Json.map(d)));

  Future<ApiResult<List<Kudos>>> feed({int page = 1}) async => (await _api
          .post(ApiConfig.kudosFeed, body: {'page': page, 'page_size': 20}))
      .map((d) => _rows(d, Kudos.new));

  Future<ApiResult<Kudos>> like(int id) async =>
      (await _api.post(ApiConfig.kudosLike, body: {'recognition_id': id}))
          .map((d) => Kudos(Json.map(d)));

  Future<ApiResult<MyKudos>> mine() async =>
      (await _api.post(ApiConfig.kudosMy)).map((d) => MyKudos(Json.map(d)));

  Future<ApiResult<Leaderboard>> leaderboard({String? month}) async =>
      (await _api.post(ApiConfig.kudosLeaderboard,
              body: {if (month != null) 'month': month}))
          .map((d) => Leaderboard(Json.map(d)));

  /// People to give kudos to. There is no colleague search for employees, so
  /// this gathers everyone the app already knows: project teams, my team (for
  /// managers) and people seen in the kudos feed.
  /// Batch 52: anyone active in my company. [search] needs 2+ letters, or
  /// pass [departmentId] alone to browse one department. 20 a page.
  Future<ApiResult<ColleaguePage>> searchColleagues(
      {String search = '', int? departmentId, int page = 1}) async {
    final res = await _api.post(ApiConfig.colleagues, body: {
      if (search.trim().isNotEmpty) 'search': search.trim(),
      if (departmentId != null) 'department_id': departmentId,
      'page': page,
      'page_size': 20,
    });
    return res.map((d) {
      final pg = Json.map(res.envelope['pagination']);
      return ColleaguePage(
        _rows(d, PersonBrief.new),
        page: Json.intOf(pg['page']) ?? page,
        totalPages: Json.intOf(pg['total_pages']) ?? page,
        total: Json.intOf(pg['total']),
      );
    });
  }

  List<(int, String)>? _departments;

  /// Active departments for the picker chips (kept for the session).
  Future<List<(int, String)>> departments() async {
    if (_departments != null) return _departments!;
    final r =
        await _api.post(ApiConfig.departmentList, body: {'is_active': true});
    if (!r.ok) return const [];
    final out = <(int, String)>[];
    for (final e in Json.list(r.data)) {
      final m = Json.map(e);
      final id = Json.intOf(m['id']);
      final name = Json.str(m['name']);
      if (id != null && name != null) out.add((id, name));
    }
    return _departments = out;
  }
}

/// Interviews I take and my referrals.
class HiringService {
  HiringService._();
  static final HiringService instance = HiringService._();
  final ApiService _api = ApiService.instance;

  Future<ApiResult<List<MyInterview>>> interviews(
          {bool pendingOnly = true}) async =>
      (await _api.post(ApiConfig.interviewsMy,
              body: {'pending_only': pendingOnly}))
          .map((d) => _rows(d, MyInterview.new));

  Future<ApiResult<List<Criterion>>> criteria() async =>
      (await _api.post(ApiConfig.interviewCriteria))
          .map((d) => _rows(d, Criterion.new));

  Future<ApiResult<dynamic>> scorecard(
    int interviewId, {
    required List<Map<String, dynamic>> scores,
    required String recommendation,
    String? result,
    String feedback = '',
  }) =>
      _api.post(ApiConfig.interviewScorecard, body: {
        'interview_id': interviewId,
        'scores': scores,
        'recommendation': recommendation,
        if (result != null) 'result': result,
        if (feedback.trim().isNotEmpty) 'feedback': feedback.trim(),
      });

  /// Batch 62: PASSED | FAILED | ON_HOLD | NO_SHOW, optional feedback.
  Future<ApiResult<dynamic>> recordResult(int interviewId, String result, {String feedback = ''}) =>
      _api.post(ApiConfig.interviewResult, body: {
        'interview_id': interviewId,
        'result': result,
        if (feedback.trim().isNotEmpty) 'feedback': feedback.trim(),
      });

  Future<ApiResult<ReferralProgram>> referrals() async {
    final both = await Future.wait(
        [_api.post(ApiConfig.referralsMy), _api.post(ApiConfig.referralLink)]);
    final res = both[0], linkRes = both[1];
    return res.map((d) {
      final m = Json.map(d);
      final p = Json.map(m['program']);
      return ReferralProgram(
        enabled: Json.boolOf(p['enabled'] ?? true),
        amount: Json.dblOf(p['reward_amount']) ?? 0,
        afterDays: Json.intOf(p['eligible_after_days']) ?? 0,
        referrals: Json.list(m['referrals'])
            .map((e) => Referral(Json.map(e)))
            .toList(),
        link: linkRes.ok ? ReferralLink(Json.map(linkRes.rawData)) : null,
      );
    });
  }
}

/// What needs the user across the Growth pages. Filled by [refresh] (Home
/// calls it); the sidebar listens for its badges and the interviews row.
class GrowthState extends ChangeNotifier {
  GrowthState._();
  static final GrowthState instance = GrowthState._();

  bool hasInterviews = false;
  int interviewsDue = 0;
  int openSurveys = 0;
  Survey? firstOpenSurvey;
  int documentsToAck = 0;
  MyDocument? firstDocumentToAck;
  PerfReview? selfReviewDue;
  int teamReviewsDue = 0;

  Future<void> refresh() async {
    final profile = ProfileExtrasService.instance;
    final r = await Future.wait<ApiResult<dynamic>>([
      HiringService.instance.interviews(pendingOnly: false),
      EngagementService.instance.surveys(),
      profile.documents(),
      PerformanceService.instance.myReviews(),
    ]);
    final interviews = (r[0].data as List<MyInterview>?) ?? const [];
    hasInterviews = interviews.isNotEmpty;
    interviewsDue = interviews.where((i) => i.submittedAt == null).length;
    final open = ((r[1].data as List<Survey>?) ?? const [])
        .where((s) => !s.answered)
        .toList();
    openSurveys = open.length;
    firstOpenSurvey = open.isEmpty ? null : open.first;
    final docs = r[2].data as MyDocuments?;
    documentsToAck = docs?.toAcknowledge ?? 0;
    firstDocumentToAck = docs?.documents.where((d) => d.needsAck).firstOrNull;
    selfReviewDue = ((r[3].data as List<PerfReview>?) ?? const [])
        .where((x) => x.status == 'PENDING_SELF')
        .firstOrNull;
    notifyListeners();
  }

  void clear() {
    hasInterviews = false;
    interviewsDue = openSurveys = documentsToAck = teamReviewsDue = 0;
    firstOpenSurvey = null;
    firstDocumentToAck = null;
    selfReviewDue = null;
    EngagementService.instance._departments = null;
    LocationService.instance.clear();
    notifyListeners();
  }
}
