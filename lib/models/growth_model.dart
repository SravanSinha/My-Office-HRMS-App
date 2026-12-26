import '../config/api_config.dart';
import '../core/network/api_service.dart';

// =============================================================================
// Profile extras (batches 45, 46)
// =============================================================================

/// One field from employees/change-requests/fields/.
class ChangeField extends JsonModel {
  const ChangeField(super.raw);

  String get field => text('field');
  String get label => text('label', field);
  String? get current => str('current');
  bool get needsProof => flag('needs_proof');
  bool get pending => flag('pending');

  /// Input kind used by the form.
  bool get isDate => field == 'date_of_birth';
  bool get isGender => field == 'gender';
  bool get isPhone =>
      field.contains('mobile') || field == 'emergency_contact_number';
  bool get isEmail => field.contains('email');
  bool get isMultiline => field == 'address';
}

class ChangeLine extends JsonModel {
  const ChangeLine(super.raw);
  String get label => text('label', text('field'));
  String? get oldValue => str('old');
  String? get newValue => str('new');
}

/// A profile correction request (employees/change-requests/my/).
class ChangeRequest extends JsonModel {
  const ChangeRequest(super.raw);

  int get id => intOr('id');
  List<ChangeLine> get changes =>
      arr('changes').map((e) => ChangeLine(Json.map(e))).toList();
  String get reason => text('reason');
  String? get proofUrl => ApiConfig.mediaUrl(str('proof'));
  String get status => text('status', 'PENDING').toUpperCase();
  bool get isPending => status == 'PENDING';
  String? get reviewedBy => str('reviewed_by_name');
  DateTime? get reviewedAt => date('reviewed_at');
  String? get reviewNote => str('review_note');
  DateTime? get createdAt => date('created_at');
}

/// employees/my-documents/ row.
class MyDocument extends JsonModel {
  const MyDocument(super.raw);

  int get id => intOr('id');
  String get title => text('title', 'Document');
  String? get description => str('description');
  String? get typeLabel => str('document_type_label');
  String? get type => str('document_type');
  DateTime? get expiryDate => date('expiry_date');
  bool get isExpired => flag('is_expired');
  bool get requiresAck => flag('requires_acknowledgement');
  DateTime? get acknowledgedAt => date('acknowledged_at');
  bool get needsAck => requiresAck && acknowledgedAt == null;
  DateTime? get createdAt => date('created_at');

  /// Null when the file was removed by the storage policy (batch 48).
  String? get fileUrl => ApiConfig.mediaUrl(str('file'));
  bool get fileRemoved => str('file') == null;

  bool get expiresSoon {
    final d = expiryDate;
    if (d == null || isExpired) return false;
    return d.difference(DateTime.now()).inDays <= 30;
  }
}

class MyDocuments {
  const MyDocuments(this.documents, this.toAcknowledge);
  final List<MyDocument> documents;
  final int toAcknowledge;
}

/// employees/my-history/ row.
class JobEvent extends JsonModel {
  const JobEvent(super.raw);

  String get type => text('event_type').toUpperCase();
  String get label => text('event_label', type);
  DateTime? get effectiveDate => date('effective_date');
  List<ChangeLine> get changes =>
      arr('changes').map((e) => ChangeLine(Json.map(e))).toList();
  String? get note => str('note');
  String? get letterUrl => ApiConfig.mediaUrl(str('letter'));
}

// =============================================================================
// Performance (batch 47)
// =============================================================================

class PersonBrief extends JsonModel {
  const PersonBrief(super.raw);
  int get id => intOr('id');
  String get code => text('employee_code');
  String get name => text('name');
  String? get department => str('department');
  String? get designation => str('designation');
  String? get photoUrl =>
      ApiConfig.mediaUrl(str('photo') ?? str('profile_photo'));
}

/// One page of employees/colleagues/.
class ColleaguePage {
  const ColleaguePage(this.people,
      {required this.page, required this.totalPages, this.total});
  final List<PersonBrief> people;
  final int page;
  final int totalPages;
  final int? total;
  bool get hasMore => page < totalPages;
}

class PerfGoal extends JsonModel {
  const PerfGoal(super.raw);

  int get id => intOr('id');
  String get title => text('title');
  String? get description => str('description');
  String? get target => str('target');
  int get weight => intOr('weight');
  int get progress => intOr('progress');
  int? get achievement => intOrNull('achievement');
  String get status => text('status', 'ACTIVE').toUpperCase();
}

class PerfReview extends JsonModel {
  const PerfReview(super.raw);

  int get id => intOr('id');
  Map<String, dynamic> get _cycle => obj('cycle');
  String get cycleName => Json.str(_cycle['name']) ?? '';
  String get cycleStatus => (Json.str(_cycle['status']) ?? '').toUpperCase();
  PersonBrief get employee => PersonBrief(obj('employee'));
  PersonBrief? get manager =>
      obj('manager').isEmpty ? null : PersonBrief(obj('manager'));

  /// PENDING_SELF | PENDING_MANAGER | PENDING_HR | FINAL
  String get status => text('status').toUpperCase();
  String get statusLabel => text('status_label', status);
  int? get selfRating => intOrNull('self_rating');
  int? get managerRating => intOrNull('manager_rating');
  int? get finalRating => intOrNull('final_rating');
  DateTime? get finalizedAt => date('finalized_at');
  String? get suggestedScore => str('suggested_score');

  String? get selfComments => str('self_comments');
  String? get managerComments => str('manager_comments');
  String? get hrComments => str('hr_comments');
  DateTime? get selfSubmittedAt => date('self_submitted_at');
  DateTime? get managerSubmittedAt => date('manager_submitted_at');
  List<PerfGoal> get goals =>
      arr('goals').map((e) => PerfGoal(Json.map(e))).toList();

  Map<String, dynamic> get _can => obj('can');
  bool get canSelfReview => Json.boolOf(_can['self_review']);
  bool get canManagerReview => Json.boolOf(_can['manager_review']);
  bool get canEditGoals => Json.boolOf(_can['edit_goals']);

  bool get isFinal => status == 'FINAL';
  int get weightTotal =>
      goals.where((g) => g.status != 'DROPPED').fold(0, (s, g) => s + g.weight);
}

/// Words for a 1-5 rating.
String ratingWord(int r) => switch (r) {
      1 => 'Needs improvement',
      2 => 'Below expectations',
      3 => 'Meets expectations',
      4 => 'Exceeds expectations',
      5 => 'Outstanding',
      _ => '',
    };

// =============================================================================
// Engagement (batch 49)
// =============================================================================

class Survey extends JsonModel {
  const Survey(super.raw);

  int get id => intOr('id');
  String get kind => text('kind', 'SURVEY').toUpperCase();
  bool get isPoll => kind == 'POLL';
  String get title => text('title');
  String? get description => str('description');
  String get status => text('status', 'ACTIVE').toUpperCase();
  bool get isAnonymous => flag('is_anonymous');
  DateTime? get closesAt => date('closes_at');
  DateTime? get publishedAt => date('published_at');
  int get questionCount => intOr('question_count');
  bool get answered => flag('answered');
  bool get canSeeResults => flag('can_see_results');
  bool get canAnswer => flag('can_answer', !answered && status == 'ACTIVE');

  List<SurveyQuestion> get questions =>
      arr('questions').map((e) => SurveyQuestion(Json.map(e))).toList()
        ..sort((a, b) => a.order.compareTo(b.order));
  List<Map<String, dynamic>> get myAnswers =>
      arr('my_answers').map(Json.map).toList();
  DateTime? get submittedAt => date('submitted_at');

  /// Results by question id (counts / averages).
  Map<int, Map<String, dynamic>> get results {
    final out = <int, Map<String, dynamic>>{};
    final r = raw['results'];
    final list = r is Map ? Json.list(r['questions']) : Json.list(r);
    for (final e in list) {
      final m = Json.map(e);
      final id = Json.intOf(m['question_id']) ?? Json.intOf(m['id']);
      if (id != null) out[id] = m;
    }
    return out;
  }
}

class SurveyQuestion extends JsonModel {
  const SurveyQuestion(super.raw);

  int get id => intOr('id');
  int get order => intOr('order');
  String get text_ => text('text');

  /// SINGLE | MULTI | YES_NO | RATING | TEXT
  String get type => text('qtype', 'SINGLE').toUpperCase();
  List<String> get options {
    final o = arr('options').map((e) => Json.str(e) ?? '').toList();
    if (o.isEmpty && type == 'YES_NO') return const ['Yes', 'No'];
    return o;
  }

  bool get required => flag('required', true);
}

class KudosBadge extends JsonModel {
  const KudosBadge(super.raw);
  String get code => text('badge');
  String get label => text('label', code);
  int get count => intOr('count');
}

class KudosBadges {
  const KudosBadges(
      {required this.enabled,
      required this.monthlyLimit,
      required this.left,
      required this.badges});
  final bool enabled;
  final int? monthlyLimit;
  final int? left;
  final List<KudosBadge> badges;
}

class Kudos extends JsonModel {
  const Kudos(super.raw);

  int get id => intOr('id');
  PersonBrief get giver => PersonBrief(obj('giver'));
  PersonBrief get receiver => PersonBrief(obj('receiver'));
  String get badge => text('badge');
  String get badgeLabel => text('badge_label', badge);
  String get message => text('message');
  bool get isPublic => flag('is_public', true);
  int get likes => intOr('likes');
  bool get likedByMe => flag('liked_by_me');
  DateTime? get createdAt => date('created_at');

  Kudos toggled() => Kudos({
        ...raw,
        'liked_by_me': !likedByMe,
        'likes': likes + (likedByMe ? -1 : 1)
      });
}

/// An emoji for each badge code (the label comes from the server).
String badgeEmoji(String code) {
  final c = code.toUpperCase();
  if (c.contains('TEAM')) return '🤝';
  if (c.contains('INNOV') || c.contains('IDEA') || c.contains('CREAT'))
    return '💡';
  if (c.contains('HELP') || c.contains('SUPPORT')) return '🙌';
  if (c.contains('LEAD')) return '🧭';
  if (c.contains('CUSTOMER') || c.contains('CLIENT')) return '💙';
  if (c.contains('GO') ||
      c.contains('EXTRA') ||
      c.contains('MILE') ||
      c.contains('HARD')) return '🚀';
  if (c.contains('PROBLEM') || c.contains('SOLV')) return '🎯';
  if (c.contains('THANK')) return '🙏';
  if (c.contains('QUALITY') || c.contains('EXCELL')) return '🏆';
  return '🌟';
}

class LeaderRow extends JsonModel {
  const LeaderRow(super.raw);
  PersonBrief get person =>
      PersonBrief(obj('employee').isEmpty ? raw : obj('employee'));
  int get count => intOr('count', intOr('total'));
}

// =============================================================================
// Hiring help (batch 46)
// =============================================================================

class MyInterview extends JsonModel {
  const MyInterview(super.raw);

  int get id => intOr('id');
  String get round => text('round_name', 'Interview');
  DateTime? get scheduledAt => date('scheduled_at');
  String? get mode => str('mode');
  String get result => text('result', 'SCHEDULED').toUpperCase();
  Map<String, dynamic> get _applicant => obj('applicant');
  String get applicantName => Json.str(_applicant['name']) ?? '';
  String? get applicantCode => Json.str(_applicant['applicant_code']);
  String? get position => Json.str(_applicant['position']);
  DateTime? get submittedAt => date('scorecard_submitted_at');
  String? get recommendation => str('recommendation');
  List<Map<String, dynamic>> get scores => arr('scores').map(Json.map).toList();
  String? get feedback => str('feedback');

  // Batch 62
  /// UPCOMING | NOW | PAST
  String get when => text('when', 'UPCOMING').toUpperCase();
  bool get isPast => when == 'PAST';
  bool get isNow => when == 'NOW';
  bool get canMarkResult => flag('can_mark_result');
  String? get meetingLink => str('meeting_link');
  String? get location => str('location');
  String? get instructions => str('instructions');
  int? get durationMinutes => Json.intOf(raw['duration_minutes']);
}

class Criterion extends JsonModel {
  const Criterion(super.raw);
  int get id => intOr('id');
  String get name => text('name');
  String? get description => str('description');
}

class Referral extends JsonModel {
  const Referral(super.raw);
  String get name => text('name');
  DateTime? get appliedOn => date('applied_on');
  String get stage => text('stage');
  String get status => text('status');
  Map<String, dynamic> get reward => obj('reward');
  bool get hasReward => reward.isNotEmpty;
  String get rewardStatus => (Json.str(reward['status']) ?? '').toUpperCase();
  String get rewardLabel => Json.str(reward['status_label']) ?? rewardStatus;
  double? get rewardAmount => Json.dblOf(reward['amount']);
  DateTime? get eligibleOn => Json.date(reward['eligible_on']);
}

class ReferralProgram {
  const ReferralProgram(
      {required this.enabled,
      required this.amount,
      required this.afterDays,
      required this.referrals,
      this.link});
  final bool enabled;
  final double amount;
  final int afterDays;
  final List<Referral> referrals;

  /// Batch 60: my share links (null on an older server).
  final ReferralLink? link;
}

/// recruitment/referrals/my-link/
class ReferralLink extends JsonModel {
  const ReferralLink(super.raw);
  bool get enabled => flag('enabled');
  String get code => text('code');
  double get rewardAmount => dblOrNull('reward_amount') ?? 0;
  int get afterDays => intOr('eligible_after_days');
  String get careersLink => text('careers_link');
  List<ReferralJob> get jobs => arr('jobs')
      .map((e) => ReferralJob(Json.map(e)))
      .where((j) => j.link.isNotEmpty)
      .toList();
}

class ReferralJob extends JsonModel {
  const ReferralJob(super.raw);
  int get openingId => intOr('opening_id');
  String get title => text('title');
  String get link => text('link');
}

/// engagement/recognition/my/
class MyKudos extends JsonModel {
  const MyKudos(super.raw);
  List<Kudos> get received =>
      arr('received').map((e) => Kudos(Json.map(e))).toList();
  List<Kudos> get given => arr('given').map((e) => Kudos(Json.map(e))).toList();
  int get receivedCount => intOr('received_count', received.length);
  int get givenCount => intOr('given_count', given.length);
  List<KudosBadge> get badges =>
      arr('badges').map((e) => KudosBadge(Json.map(e))).toList();
}

/// engagement/recognition/leaderboard/
class Leaderboard extends JsonModel {
  const Leaderboard(super.raw);
  List<LeaderRow> get topReceived =>
      arr('top_received').map((e) => LeaderRow(Json.map(e))).toList();
  List<LeaderRow> get topGiven =>
      arr('top_given').map((e) => LeaderRow(Json.map(e))).toList();
  List<KudosBadge> get badges =>
      arr('badges').map((e) => KudosBadge(Json.map(e))).toList();
  int get total => intOr('total');
}
