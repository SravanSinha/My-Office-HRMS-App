# Office Management Mobile (Employee app)

A premium Flutter app for employees of the Office Management & Accounts system. Android and iOS.
Backend: Django REST Framework. The API documents you supplied are the single source of truth.

**What it covers** (only what the documents define):

| Area | Screens | Endpoints |
|---|---|---|
| Accounts | Login, forgot password (OTP gated), my profile + edit, organizations | login, send-otp, verify-otp, forgot-password, my-profile, my-profile/update, organization/my-organizations |
| Employee | Employee profile (masked statutory/bank data, documents) | employees/my-profile |
| Attendance | Punch (location + selfie), history, detail, corrections, face pre-check | punch, my-attendance, detail, corrections/create, corrections/list, face-recognition |
| Shifts | Current shift, upcoming and past assignments | attendance/my-shifts |
| Calendar | Month grid, selected day, yearly holidays | calendar/employee |
| Leave | Balances, apply, applications, cancel | types/list, balances/my, applications/create, applications/my, applications/cancel/my |
| Payroll | Salary assignment, payslips, payslip detail (UPI QR) | my/payslips, my/payslips/detail, my/salary |
| Projects | My projects, project detail, my tasks, task detail, status update | my-projects, my-projects-as-head, my-project-detail, task/my-tasks, task/detail, task/status-update |
| Announcements | List with priority filter, detail, attachments; latest one is shown on Home | communications/announcements/my |
| Project chat | Messages (refresh every 9 s), older messages, send with files, delete | communications/project-chat/messages, send, delete |
| Reimbursements | Claims list, new claim with receipts, detail, cancel | expenses/reimbursements/create, my, detail, cancel |

The dashboard uses real API data only. Nothing is mocked, so there is no static demonstration data to replace.

---

## 1. Setup

The repository holds `lib/`, `assets/`, `test/` and the config files. Generate the native folders once:

```bash
cd office_management_mobile
flutter create --platforms=android,ios --project-name office_management_mobile --org com.yourcompany .
flutter pub get
flutter analyze
flutter test
```

`flutter create .` keeps the existing `lib/`, `pubspec.yaml`, `analysis_options.yaml` and `test/` files.
Then add the permissions below.

### Android permissions
`android/app/src/main/AndroidManifest.xml`, inside `<manifest>`:

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
<uses-permission android:name="android.permission.CAMERA"/>
```

For a local `http://` backend only, add `android:usesCleartextTraffic="true"` to `<application>`.
`flutter_secure_storage` needs `minSdkVersion 23` (set it in `android/app/build.gradle`).

### iOS permissions
`ios/Runner/Info.plist`:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>Your location is used to verify attendance punches.</string>
<key>NSCameraUsageDescription</key>
<string>The camera is used to take your attendance selfie and profile photo.</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>Choose a profile photo from your library.</string>
<key>LSApplicationQueriesSchemes</key>
<array><string>upi</string></array>
```

Run `cd ios && pod install` once.

### Dependencies

| Package | Why |
|---|---|
| `dio` | The common HTTP client (`api_service.dart`) |
| `shared_preferences` | Theme choice, selected organization |
| `flutter_secure_storage` | Access/refresh tokens and the cached user |
| `geolocator` | Automatic location for punches |
| `image_picker` | Selfie capture and profile photo |
| `url_launcher` | UPI deep link, document and live-site links |
| `qr_flutter` | UPI QR code on a payslip |
| `file_picker` | Chat attachments and reimbursement receipts (any file type) |

### Backend URLs

Set them once in `lib/config/api_config.dart`:

```dart
static const String baseUrl = 'https://example.com/';       // your API
static const String mediaBaseUrl = 'https://example.com/';  // only needed if the API sends relative file paths
```

The backend sends full `https://` file URLs for announcements, chat and receipts, and the app uses them as they are.

### Run

```bash
flutter run
```

Release builds: `flutter build apk --release` and `flutter build ipa --release`.

---

## 2. Project structure

```text
lib/
├── main.dart                 entry point: init theme + session, run app
├── app.dart                  MaterialApp, theme transition, login/shell switch
├── config/
│   ├── api_config.dart       base URL + every endpoint constant
│   └── api_service.dart      ONE HTTP client, ApiResult, Json helpers
├── common/
│   ├── navigation.dart       bottom navigation, tab switching, pushPage, DataRefresh
│   ├── common_widgets.dart   every reusable widget + Fmt formatters
│   └── theme_manager.dart    palettes, presets, selection, persistence
├── models/                   one file per API area
├── services/                 API operations (no UI)
└── pages/                    login, dashboard, attendance, leave, payroll,
                              projects, calendar, profile, more, settings,
                              announcements, project_chat, reimbursements

test/
├── core_test.dart            unit tests (formatters, API result, models)
└── attendance_manual_variant/  optional map + photo punch screen (see its README.txt)
```

`common/` also holds `attachments.dart` (photo/file picking and attachment widgets).

Bottom tabs: **Home, Attendance, Leave, Payroll, More**. Announcements, Reimbursements, Projects (with project chat), Calendar, Profile and Settings open from Home quick access or **More**. The latest announcement is always shown at the top of Home with a **View all** button.

---

## 3. How the API layer works

Every call goes through `ApiService.instance.post(...)`. It never throws. It returns an `ApiResult`:

```dart
final r = await AuthService.instance.login('rahul', 'SecurePass@123');
if (r.ok) { /* signed in */ } else { showAppSnack(context, r.message, error: true); }
```

* `r.message` is the backend `message` **exactly as received**. A generic text is used only when the server sent nothing usable (no network, HTML error page).
* `r.errors` / `r.errorLines` carry field errors, e.g. `Email: user with this email already exists.`
* `r.rawData` keeps the envelope `data` even on failures (e.g. `remaining_attempts` on an invalid OTP).
* The `Authorization: Bearer` header is attached automatically, except on public endpoints.
* On `401` the client refreshes the token once (`accounts/token/refresh/`), retries, and logs out if that fails.
* For users that belong to more than one organization, `organization_id` is added to every non-accounts request.
* Duplicate notifications are avoided: `showAppSnack` ignores the same message for 2 seconds, and a session expiry is reported once.

### Show backend messages

```dart
final r = await LeaveService.instance.cancel(a.id);
showAppSnack(context, r.message, error: !r.ok);      // snackbar

if (_result != null) ApiBanner.result(_result!);     // inline banner inside a form
```

---

## 4. How to add things

### Add a new API
1. Add the path to `lib/config/api_config.dart`:
   ```dart
   static const String myHolidays = 'calendar/my-holidays/';
   ```
2. Add a method to a service (below). Never call Dio from a page.

### Create a model
Models wrap the raw JSON map and expose typed getters:

```dart
// lib/models/leave_model.dart
class LeaveType extends JsonModel {
  const LeaveType(super.raw);
  int get id => intOr('id');
  String get name => text('name');
  double get annualAllocation => dbl('annual_allocation');
  bool get isPaid => flag('is_paid', true);
}
```

### Create a service
```dart
// lib/services/leave_service.dart
Future<ApiResult<List<LeaveType>>> types() async {
  final res = await _api.post(ApiConfig.leaveTypes);
  return res.map((d) => Json.list(d).map((e) => LeaveType(Json.map(e))).toList());
}
```
Use `body:` for JSON and `fields:` + `files:` for multipart (see `AttendanceService.punch`).

### Connect a service to a page
`ApiLoader` shows skeleton, error (with the backend message and Retry) and content, plus pull-to-refresh:

```dart
ApiLoader<List<LeaveType>>(
  loader: () => LeaveService.instance.types(),
  builder: (context, types, refresh) => ListView(
    children: [for (final t in types) Text(t.name)],
  ),
)
```
Pass `reloadKey: someValue` to reload when a filter changes.

### Add a page
1. Create `lib/pages/my_page.dart` using `PageScaffold(title: ..., child: ...)`.
2. Open it from anywhere: `pushPage(context, const MyPage());`

### Add a navigation option
* **Bottom bar:** add a `NavTab` to `NavTab.all` and a case in `_AppShellState._page` in `navigation.dart`.
* **Switch tab from code:** `ShellController.instance.goTo(NavTab.leave);`
* **More tab:** add a row to `items` in `pages/more.dart`.

### Add a reusable component
Put it in `common/common_widgets.dart`. Read colours with `context.pal` and text styles with `context.tt`. Never hardcode a colour in a page.

### Reload the dashboard after a change
```dart
DataRefresh.instance.bump();
```

---

## 5. Themes

Seven presets, each designed on its own: **Dark** (Midnight, Obsidian, Aurora), **Light** (Pearl, Sandstone), **Colored** (Ocean, Sunset).
Settings shows a preview of each. The choice is saved with `shared_preferences` and applied with a smooth transition.

Update or add a theme in `common/theme_manager.dart`:

```dart
// 1. define a palette
static const mint = AppPalette(brightness: Brightness.light, bgTop: ..., primary: ..., /* all fields */);
// 2. register it
AppThemePreset(id: 'mint', name: 'Mint', group: 'Light', tagline: 'Fresh and calm', palette: AppPalettes.mint),
```
Pages read colours only through `context.pal`, so a new preset applies everywhere.

---

## 6. Behaviour worth knowing

* **Forgot password** is OTP gated: send-otp → verify-otp (must return `status: true`) → forgot-password. The reset form never appears before verification. The code countdown comes from the server `expires_at`. Resend unlocks after 30 seconds. Remaining attempts are shown on a wrong code. After success the user goes back to login, with no auto login.
* **Punch:** location is fetched automatically (with accuracy), a front-camera selfie is required in the UI, and an optional face pre-check is available. The selfie stays in memory so a failed attempt can be retried. The server decides check-in or check-out.
* **Corrections:** `new_value` is sent as ISO 8601 with the device timezone offset. A pending correction shows "Pending approval".
* **Leave:** balances are re-fetched every time the apply form opens. Cancel is offered only for PENDING and APPROVED.
* **Payslips:** line items are rendered as returned, nothing is hard coded. The UPI QR and "Open UPI app" show only when `upi_link` is present.
* **Employee profile:** PAN, UAN, bank account and UPI ID are masked with a Show toggle. Missing values show "Not provided".
* **Task status:** members see only the allowed transitions (Start, Move to review, Pause). Project heads see every status.

### Known limits of the supplied documents
* `/projects/my-projects/` rows carry the **allocation** id and no project id. The app reads `project_id` if the backend adds it. Until then, project detail opens from a task (which carries `project_id`) and project cards are not tappable.
* Head-only task endpoints (create, list, update, deactivate) have no payload documented in the employee document, so they are not implemented.
* If the API sends a relative file path, set `mediaBaseUrl` in `api_config.dart`; otherwise avatars fall back to initials.
* Project chat: the API has no push channel, so messages refresh every 9 seconds while the chat is open (and once when the app returns to the foreground). Deleting is offered for the project head's every message and for your own messages within 15 minutes; the server has the final say and its message is shown as received.
* `upi_link` on a reimbursement is displayed for reference only. It is meant for the admin's phone and the app never launches it.
* `reviewed_by_details` / `paid_by_details` have no documented shape, so the first of `full_name`, `name`, `email`, `username` is shown.
* The expense project picker is built from the project ids the API returns (see the `my-projects` note above), so it may be empty until `project_id` is added there.

### Attendance variants
The app ships with automatic location + front-camera selfie. A manual variant (pick the place on a map, upload a photo) is kept in `test/attendance_manual_variant/` and is not part of the build. Its README.txt explains how to switch to it.


## Notifications & push
Inbox (bell on Home, also in More), `before_id` pagination, mark read / all read, swipe-to-delete, deep links by `reference_type`.
Refresh token: on 401 the app refreshes once (shared by parallel requests), retries once, and signs out if the refresh is rejected.
FCM setup: see `FCM_SETUP.md`.
