/// Central place for the API base URL and every endpoint used by the app.
class ApiConfig {
  ApiConfig._();

  /// Replace with your real backend URL.
  // static const String baseUrl = 'https://crummy-gestation-unrigged.ngrok-free.dev/';
  static const String baseUrl = 'https://api.myofficehrms.com/';

  /// Base URL used to turn stored file paths (S3 keys) into full URLs.
  /// Replace with your real media/S3/CDN URL.
  static const String mediaBaseUrl = 'http://192.168.31.99:8000/';

  static const Duration connectTimeout = Duration(seconds: 20);
  static const Duration receiveTimeout = Duration(seconds: 40);

  // ---------------------------------------------------------------- accounts
  static const String login = 'accounts/login/';
  static const String verifyTwoFactor = 'accounts/login/verify-2fa/';
  static const String resendTwoFactor = 'accounts/login/resend-2fa/';
  static const String mySecurity = 'accounts/security/my/';
  static const String loginGoogle = 'accounts/login/google/';
  static const String myAppSetup = 'accounts/security/my/app-2fa/setup/';
  static const String myAppConfirm = 'accounts/security/my/app-2fa/confirm/';
  static const String myAppDisable = 'accounts/security/my/app-2fa/disable/';
  static const String myRecoveryCodes = 'accounts/security/my/recovery-codes/';
  static const String myGoogleUnlink = 'accounts/security/my/google/unlink/';

  // ------------------------------------------------- batch 62: app gate
  /// Public: {platform, version} -> update NONE | OPTIONAL | REQUIRED.
  static const String appVersionCheck = 'accounts/app-version/check/';
  static const String legalMy = 'subscriptions/legal/my/';
  static const String legalAccept = 'subscriptions/legal/accept/';

  /// The version sent in X-App-Version. Keep equal to `version:` in pubspec.yaml
  /// (the part before +).
  static const String appVersion = '1.0.0';

  // ------------------------------------------- batch 62: team structure
  static const String orgChart = 'employees/org-chart/';
  static const String orgChartChildren = 'employees/org-chart/children/';
  static const String orgChartCard = 'employees/org-chart/card/';
  static const String reportingChain = 'employees/reporting-chain/';

  /// Batch 62: who approves my request {module}.
  static const String flowPreview = 'approvals/flows/preview/';

  /// Batch 63: my late days this pay period.
  static const String myLate = 'attendance/my-late/';

  /// Google OAuth client IDs (public, not secrets). The web ID is the server
  /// client ID on Android and iOS, so the id_token is issued for the backend.
  static const String googleWebClientId = '216154206099-63eocv3uv5q1av0268e40ajf0fumrf02.apps.googleusercontent.com';
  static const String googleIosClientId = '216154206099-uluntro9psr15mged1b63hnunrl68l58.apps.googleusercontent.com';
  static const String myTwoFactor = 'accounts/security/my/two-factor/';
  static const String myDevicesRevoke = 'accounts/security/my/devices/revoke/';
  static const String sendOtp = 'accounts/send-otp/';
  static const String verifyOtp = 'accounts/verify-otp/';
  static const String forgotPassword = 'accounts/forgot-password/';
  static const String myProfile = 'accounts/my-profile/';
  static const String updateMyProfile = 'accounts/my-profile/update/';
  static const String myOrganizations =
      'accounts/organization/my-organizations/';

  /// JWT refresh (part of the JWT library, referenced in the accounts document).
  static const String tokenRefresh = 'accounts/refresh-token/';

  /// Ends this device's session (public: works with an expired access token).
  static const String logout = 'accounts/logout/';

  /// Ends every session of the signed-in user (needs a valid access token).
  static const String logoutAll = 'accounts/logout-all/';

  /// Change password while signed in (Settings > Security).
  static const String changePassword = 'accounts/change-password/';
  static const String organizationDetail = 'accounts/organization/detail/';

  // ---------------------------------------------------------------- dashboard
  static const String dashboard = 'reports/dashboard/';

  // ---------------------------------------------------------------- employee
  static const String employeeProfile = 'employees/my-profile/';

  // -------------------------------------------------------------- attendance
  static const String punch = 'attendance/punch/';
  static const String myAttendance = 'attendance/my-attendance/';
  static const String attendanceDetail = 'attendance/detail/';

  /// Day-by-day grid (scope self) for the attendance and holiday calendars.
  static const String attendanceRegister = 'attendance/register/list/';
  static const String correctionCreate = 'attendance/corrections/create/';
  static const String correctionList = 'attendance/corrections/list/';
  static const String correctionMissedDay =
      'attendance/corrections/missed-day/';
  static const String correctionCancel = 'attendance/corrections/cancel/';
  static const String faceRecognition = 'attendance/face-recognition/';
  static const String myShifts = 'attendance/my-shifts/';

  // ------------------------------------------------------------ shift swaps
  static const String swapPeers = 'attendance/shift-swaps/peers/';
  static const String swapCreate = 'attendance/shift-swaps/create/';
  static const String swapMy = 'attendance/shift-swaps/my/';
  static const String swapRespond = 'attendance/shift-swaps/respond/';
  static const String swapCancel = 'attendance/shift-swaps/cancel/my/';

  // ------------------------------------------------------------- work diary
  static const String worklogCategories = 'worklog/categories/options/';
  static const String worklogProjects = 'worklog/my/projects/';
  static const String worklogCreate = 'worklog/my/create/';
  static const String worklogUpdate = 'worklog/my/update/';
  static const String worklogSubmit = 'worklog/my/submit/';
  static const String worklogSubmitDay = 'worklog/my/submit-day/';
  static const String worklogWithdraw = 'worklog/my/withdraw/';
  static const String worklogDelete = 'worklog/my/delete/';
  static const String worklogList = 'worklog/my/list/';
  static const String worklogDetail = 'worklog/my/detail/';

  // ---------------------------------------------------------------- assets
  static const String myAssets = 'assets/asset/my-assets/';

  // ---------------------------------------------------------------- visitors
  static const String myVisitors = 'visitors/visit/my-visitors/';

  // ---------------------------------------------------------------- helpdesk
  static const String ticketCategories = 'helpdesk/category/options/';
  static const String ticketCreate = 'helpdesk/ticket/create/';
  static const String ticketsMy = 'helpdesk/ticket/my-tickets/';
  static const String ticketDetail = 'helpdesk/ticket/detail/';
  static const String ticketComment = 'helpdesk/ticket/comment/';
  static const String ticketStatus = 'helpdesk/ticket/status-update/';

  // ---------------------------------------------------------------- calendar
  static const String employeeCalendar = 'calendar/employee/';

  // ------------------------------------------------------------------- leave
  static const String leaveTypes = 'leave/types/list/';
  static const String leaveBalances = 'leave/balances/my/';
  static const String leaveApply = 'leave/applications/create/';
  static const String leaveMine = 'leave/applications/my/';
  static const String leaveCancel = 'leave/applications/cancel/my/';

  // ----------------------------------------------------------------- payroll
  static const String payslips = 'payroll/my/payslips/';
  static const String payslipDetail = 'payroll/my/payslips/detail/';
  static const String mySalary = 'payroll/my/salary/';
  static const String payslipDownload = 'payroll/my/payslips/download/';

  // ---------------------------------------------------------------- projects
  static const String myProjects = 'projects/my-projects/';
  static const String myProjectsAsHead = 'projects/my-projects-as-head/';
  static const String myProjectDetail = 'projects/my-project-detail/';
  static const String myTasks = 'projects/task/my-tasks/';
  static const String taskDetail = 'projects/task/detail/';
  static const String taskStatusUpdate = 'projects/task/status-update/';
  static const String taskCreate = 'projects/task/create/';
  static const String taskList = 'projects/task/list/';
  static const String taskUpdate = 'projects/task/update/';
  static const String taskDeactivate = 'projects/task/deactivate/';

  // ---------------------------------------------------------- communications
  static const String announcementsMy = 'communications/announcements/my/';
  static const String chatMessages = 'communications/project-chat/messages/';
  static const String chatSend = 'communications/project-chat/send/';
  static const String chatDelete = 'communications/project-chat/delete/';

  // ------------------------------------------------------------ notifications
  static const String deviceTokenRegister =
      'communications/device-token/register/';
  static const String notificationsList = 'communications/notifications/list/';
  static const String notificationsMarkRead =
      'communications/notifications/mark-read/';
  static const String notificationsMarkAllRead =
      'communications/notifications/mark-all-read/';
  static const String notificationsUnreadCount =
      'communications/notifications/unread-count/';
  static const String notificationsDelete =
      'communications/notifications/delete/';

  // ------------------------------------- loans (39), bonus (40), sign-in activity (41)
  static const String loanOptions = 'loans/my/options/';
  static const String loanPreview = 'loans/my/preview/';
  static const String loanApply = 'loans/my/apply/';
  static const String loanMyList = 'loans/my/list/';
  static const String loanMyDetail = 'loans/my/detail/';
  static const String loanMyCancel = 'loans/my/cancel/';
  static const String bonusMy = 'bonus/my/';
  static const String auditMyActivity = 'audit/my/activity/';

  // --------------------------------------------------------------- gate pass
  static const String gatePassCreate = 'gatepass/create/';
  static const String gatePassMy = 'gatepass/my/list/';
  static const String gatePassCancel = 'gatepass/cancel/';
  static const String gatePassMarkOut = 'gatepass/my/mark-out/';
  static const String gatePassMarkIn = 'gatepass/my/mark-in/';
  static const String gatePassDetail = 'gatepass/detail/';
  static const String gatePassList =
      'gatepass/list/'; // reporting manager (scope team)
  static const String gatePassReview = 'gatepass/review/';

  // ----------------------------------------------------------------- comp-off
  static const String compOffRequest = 'leave/comp-off/request/';
  static const String compOffMy = 'leave/comp-off/my/';
  static const String compOffCancel = 'leave/comp-off/cancel/';
  static const String compOffList =
      'leave/comp-off/list/'; // reporting manager (scope team)

  // -------------------------------------------------------- optional holidays
  static const String optionalAvailable =
      'calendar/optional-holidays/available/';
  static const String optionalRequest = 'calendar/optional-holidays/request/';
  static const String optionalMy = 'calendar/optional-holidays/my/';
  static const String optionalCancel = 'calendar/optional-holidays/cancel/';
  static const String optionalList =
      'calendar/optional-holidays/list/'; // reporting manager (scope team)

  // --------------------------------------------------------------- income tax
  static const String taxOverview = 'tax/my/overview/';
  static const String taxRegime = 'tax/my/regime/';
  static const String taxDeclarationSave = 'tax/my/declaration/save/';
  static const String taxProofUpload = 'tax/my/proof/upload/';
  static const String taxWorksheet = 'tax/my/worksheet/';
  static const String taxStatement = 'tax/my/statement/';

  // --------------------------------------------------------------------- exit
  static const String exitStatus = 'exits/my/status/';
  static const String exitResign = 'exits/my/resign/';
  static const String exitWithdraw = 'exits/my/withdraw/';
  static const String exitSettlement = 'exits/my/settlement/';
  static const String exitList =
      'exits/list/'; // reporting manager (scope team)

  // ----------------------------------------------------- reporting manager
  static const String teamPending = 'approvals/team/pending/';
  static const String teamSummary = 'approvals/team/summary/';
  static const String myTeam = 'employees/my-team/';
  static const String leaveListTeam = 'leave/applications/list/';
  static const String correctionListTeam = 'attendance/corrections/list/';
  static const String swapListTeam = 'attendance/shift-swaps/list/';
  static const String worklogListTeam = 'worklog/list/';
  static const String worklogReview = 'worklog/review/';

  // ---------------------------------------------------------------- expenses
  static const String reimbursementCreate = 'expenses/reimbursements/create/';
  static const String reimbursementsMy = 'expenses/reimbursements/my/';
  static const String reimbursementDetail = 'expenses/reimbursements/detail/';
  static const String reimbursementCancel = 'expenses/reimbursements/cancel/';

  /// Endpoints that must NOT carry the Authorization header.
  static const Set<String> publicEndpoints = {
    login,
    verifyTwoFactor,
    loginGoogle,
    resendTwoFactor,
    sendOtp,
    verifyOtp,
    forgotPassword,
    tokenRefresh,
    logout,
    appVersionCheck,
  };

  /// Builds a full URL from a stored path. Returns null when it cannot be built.
  static String? mediaUrl(String? path) {
    if (path == null || path.trim().isEmpty) return null;
    final p = path.trim();
    if (p.startsWith('http://') || p.startsWith('https://')) return p;
    if (mediaBaseUrl.isEmpty) return null;
    final base = mediaBaseUrl.endsWith('/') ? mediaBaseUrl : '$mediaBaseUrl/';
    return base + (p.startsWith('/') ? p.substring(1) : p);
  }

  // ------------------------------------------------- profile extras (batch 45, 46)
  static const String myPhotoSet = 'employees/my-photo/set/';
  // Location master (state -> district -> taluka, pincode)
  static const String locStates = 'location_master/states/list/';
  static const String locDistricts = 'location_master/districts/list/';
  static const String locTalukas = 'location_master/talukas/list/';
  static const String pincodeLookup = 'location_master/pincode/lookup/';
  static const String pincodeSearch = 'location_master/pincode/search/';
  // Batch 52: anyone in my company (kudos picker), departments
  static const String colleagues = 'employees/colleagues/';
  static const String departmentList = 'employees/department/list/';
  static const String changeFields = 'employees/change-requests/fields/';
  static const String changeCreate = 'employees/change-requests/create/';
  static const String changeMy = 'employees/change-requests/my/';
  static const String changeCancel = 'employees/change-requests/cancel/';
  static const String myDocuments = 'employees/my-documents/';
  static const String myDocumentAck = 'employees/my-documents/acknowledge/';
  static const String myHistory = 'employees/my-history/';

  // ------------------------------------------------------ performance (batch 47)
  static const String perfMyReviews = 'performance/my/reviews/';
  static const String perfReviewDetail = 'performance/reviews/detail/';
  static const String perfGoalSave = 'performance/goals/save/';
  static const String perfGoalDelete = 'performance/goals/delete/';
  static const String perfSelfReview = 'performance/reviews/self/';
  static const String perfTeamReviews = 'performance/reviews/team/';
  static const String perfManagerReview = 'performance/reviews/manager/';
  static const String taskRate = 'projects/task/rate/';

  // ------------------------------------------------------- engagement (batch 49)
  static const String surveysMy = 'engagement/my/surveys/';
  static const String surveyDetail = 'engagement/surveys/detail/';
  static const String surveySubmit = 'engagement/surveys/submit/';
  static const String kudosBadges = 'engagement/recognition/badges/';
  static const String kudosGive = 'engagement/recognition/give/';
  static const String kudosFeed = 'engagement/recognition/feed/';
  static const String kudosLike = 'engagement/recognition/like/';
  static const String kudosMy = 'engagement/recognition/my/';
  static const String kudosLeaderboard = 'engagement/recognition/leaderboard/';

  // ------------------------------------------------- hiring help (batch 46)
  static const String interviewsMy = 'recruitment/interviews/my/';
  static const String interviewCriteria =
      'recruitment/interview-criteria/list/';
  static const String interviewScorecard = 'recruitment/interviews/scorecard/';
  static const String interviewResult = 'recruitment/interviews/result/'; // batch 62
  static const String referralsMy = 'recruitment/referrals/my/';
  static const String referralLink = 'recruitment/referrals/my-link/';
}
