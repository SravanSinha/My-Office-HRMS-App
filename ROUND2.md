# Round 2 changes

Copy `lib/` and `test/` over your project's folders (replace them completely),
then run `flutter pub get`. No new packages and no native changes in this round.

## Correction page, location pickers, kudos search, poll bars (17 Dec)
- **Request a correction, redone**: fields in groups (Personal, Contact, Address, Emergency contact, Bank and IDs). Tap Change to edit in place; Undo to drop it. Fields already with HR are locked. A bottom bar counts your changes; Review shows old -> new, the reason and the proof box (needed only when a changed field needs proof), then Send to HR.
- **Change address** (`lib/pages/profile/address_editor.dart`): pincode search from 3 digits (pincode/search/). Tapping the pincode box again shows the list again. The list shows only locality names (pincode beside each until all 6 digits are typed), scrolls in its own box, and closes after a pick. A pick fills pincode, state, district and taluka and puts the locality in House, street, area (replacing what was there). Then a Location card: State -> District -> Taluka, each locked until the one above is picked. Compact searchable sheets: State shows all states, District only that state's districts, Taluka only that district's talukas. "Use what you typed" when nothing matches. Changing the state clears district and taluka. Only the parts that really changed are sent, as text.
- **Kudos "Give to"**: searches the whole company with employees/colleagues/ (batch 52): 2+ letters, 0.3 s pause, department chips, 20 at a time with Show more. It opens on your own department; no more team / project / feed calls just to fill the list.
- **Poll result bars (and every progress bar)** now fill. The bar had zero height.
- **Undo after deleting a notification** now goes away after 4 seconds everywhere. On the web (and with a screen reader) Flutter kept snack bars that have a button open until tapped.
- New: lib/models/location_model.dart, lib/services/location_service.dart, lib/pages/profile/address_editor.dart, test/progress_test.dart.

## What changed
- **Home**: the org logo and name sit above the greeting (tap = organization sheet; arrow only when you have more than one org). No date at the top. Shorter brand header; same gap to the punch card in brand and transparent headers. Face-scan icon on check in / check out.
- **Home rings are tappable**: Attendance / Late days / Overtime open the month sheet (all my_month numbers + worked-hours bar chart with an 8 h line, tap a bar for that day). Leave left opens balances + recent applications + Apply leave. Tasks due opens the due list.
- **Celebrations**: floating button with the count; after you open it once today it shrinks to a small dot.
- **One month picker everywhere** (`lib/widgets/period_picker.dart`): year as a segmented bar, 4x3 month grid, short "Dec 2026" labels on one line. Used by payslips, attendance history and holidays.
- **Attendance history**: calendar grid by default (switch to list), from `attendance/register/list/` with the backend codes P, HD, A, L, WO, H, I, PR (* = manual). Tap a day: times, punches, Full details, Request correction, Request missed day (days with no punch), Request comp off (only when you worked on a holiday or week off and your org uses comp off). Filter sheet (status + dates).
- **Corrections**: filter sheet (status + dates) instead of chips.
- **Holidays**: one page with Calendar and Optional holidays tabs. Calendar has "Show my attendance" (register overlay), the month's holiday list and the selected day.
- **Organization sheet**: large logo, details from `accounts/organization/detail/` in one card, radio list to switch org.
- **Sidebar**: highlights the page you are on; 21 rows in 8 groups. Optional holidays, Shift swaps, Salary structure and Activity log moved into their parent pages (Search still finds them).
- **Activity log**: summary tiles, day groups, filter by type and date range (works on the 30 most recent events the backend returns).
- **Payslips**: month button opens the shared picker (years show slip counts; months without a slip are faded).

## Growth, profile extras and backend batches 44 to 51 (16 Dec)
Everything from the "Batches 44 to 51" preview, in the app's existing style. No new packages.
- **Sidebar "Growth"**: Performance, Kudos, Polls and surveys, Refer a friend, and My interviews (only shown when you have interviews). Badges for open polls, scorecards due, a self review due, and documents to acknowledge (on My profile). Search finds all of them plus My documents, My history and Request a correction.
- **Home**: a closable "You're using a temporary password" tip (from `password_is_temporary`), and a "Needs your attention" card: documents to acknowledge, self review open, a new poll, scorecards to fill. Swipe a row away to hide it; done items disappear.
- **Profile**: old staff number under the code, job type and end date as badges, and four links: My documents (type label, red when expired, Open / Acknowledge, "File removed" when the storage policy deleted it), My history (timeline with letters), Request a correction (shows the current value, "Proof needed", pending fields locked, reason, proof file; sent as JSON, or multipart with `changes` as JSON text when a proof is attached), My requests (old → new, Cancel while pending). "Edit profile" is now "Change photo" (names go through a correction).
- **One-time photo**: after sign-in, if `can_set_own_photo`, a page asks for a front-camera photo for face attendance (Save shows the server's message as is, e.g. "exactly one face"). "Later" closes it.
- **Performance**: My review | Team (managers). Cycle card says what happens next; goals with weight and progress (add / edit / delete while allowed, weights total shown); self review with big stars, a progress slider per goal and comments; managers get the same form with Achievement. Your own score is never shown; the final rating shows when HR finalises.
- **Task rating**: on a Done task, project heads (not the assignee) get a star card with a comment (`projects/task/rate/`). Everyone sees the stars and an On time / Late tag on the task and in task lists.
- **Kudos**: Feed / Mine / Top, likes, and Give kudos (colleague, badge grid from the server, message, public switch, "2 of 5 left this month").
- **Polls and surveys**: Open / Closed lists; one card per question (single, multiple, yes/no, 1-5 stars, text); results as bars and averages only when HR allows.
- **My interviews**: To score / All, scorecard with HR's criteria (stars), recommendation, optional result and feedback. **Refer a friend**: programme card and each person with their reward status.
- **Small changes**: off-day work pay is a green line on the payslip that opens the days and rates; new notifications open the right page (punch reminders → Attendance, kudos, surveys, reviews, documents, corrections, job changes, referral rewards, interviews) and have their own icons; a suspended or closed company signs you out with the server's message (any 403 carrying `organization_status`) and the login page shows a red company card; the login hint says "Username or email"; leave types that don't apply to you are hidden; any attachment whose file was removed shows "File removed (storage policy)".
- **Backend note**: there is no colleague search for employees, so the Give kudos picker lists people from your projects, your team (managers) and the kudos feed. An employee-side search endpoint (name / code, active employees, id + name + code + department + photo) would let anyone pick anyone.
- New files: lib/models/growth_model.dart, lib/services/growth_service.dart, lib/pages/growth/ (performance, kudos, surveys, hiring), lib/pages/profile/profile_extras_pages.dart, lib/pages/home/attention_cards.dart, lib/widgets/rating_widgets.dart, test/growth_test.dart (19 tests: every new screen at 320dp with 130% text and 393dp, plus the request bodies).
- Hindi and Marathi added for the new screens.

## Fixes after your first run (13 Dec, 7:30 AM)
- Check-in icon is now the face-scan line icon from the preview (corner brackets + face), drawn in code: `ScanFaceIcon` in lib/widgets/brand.dart. Used on Home's punch card and button and the big Attendance punch button.
- Home, brand header: the punch card now floats up into the gradient (the colour runs behind its top 30px), like the preview, instead of sitting on a white sheet at the header's corner.
- Home, transparent header: the gap under the shift chip is now 14px.
- Attendance day popup crashed (`Vertical viewport was given unbounded height`, the two assertion lines you saw) while the day's details loaded, so it never opened. Fixed. "Full details" from the popup now opens the details page.

## Bell popup, Inbox, salary structure, confirmations, task status, work diary (16 Dec, 9 AM)
- Bell is back on every page, Home included. Tapping it opens a small popup with the 5 newest notifications, "Mark all read" and "See Inbox". Tapping one opens the same screen as before (leave, payslip, task, announcement...). One with no screen of its own opens a sheet with the full message.
- Inbox now has Announcements next to Notifications (and Approvals for managers). On narrow phones the labels shorten to Alerts / News / Approvals.
- Salary structure kept simple: CTC card with one info line (structure, start date, company's yearly share), Components with a pie chart and monthly + yearly amounts, Deductions at their full monthly amount, and a See payslips link. It now makes 2 calls instead of 3 (the payslip list already has the lines). Simple payslip mode ("Gross Salary" only) now shows correctly; the pie hides when there is only one earning; Deductions hides when there are none; new joiners see a note until their first payslip.
- Every confirmation is now a compact card with a round icon (bin for delete, amber for warnings), short text and a coloured confirm button.
- Task status track is smaller (40 high), labels only, with hover and press feedback.
- Work diary: the Week/Month switch and calendar are gone. It is one page (week strip + notebook). "Go to date" moved out of the header: a small calendar button sits right beside the week label. The filter sheet now also has Period (this month, last month, last 3 months, or custom dates). While a filter is on, a bar shows the dates, the active filters, the total, and Edit / Clear.

## Task status slider (16 Dec)
- Task detail now shows a 4-stage track: To do, In progress, In review, Done. Tap a stage or slide the highlight to it.
- Only the stages your role allows are active; the rest are faded. A short hint under it says what to do next.
- File: lib/pages/projects/projects_page.dart (`_StatusTrack`). Test: "Task status slides to an allowed stage only".

## Notifications, app lock, settings, work diary, salary (16 Dec)
- Notifications: swipe left deletes with an Undo snack bar (4 s; the server is asked only after it closes). Swipe right marks an unread one read and keeps it. "Delete read" and deleting a selection ask first; only read ones go with "Delete read".
- Bell: removed from the 5 bottom-bar tabs (Inbox is right there); still shown on pages opened from the sidebar.
- App lock: the app is covered while in the background (nothing shows in recent apps or for a moment on return). "Use password instead" keeps the lock screen until the sign-in screen replaces it (no Home flash). The fingerprint / face prompt is asked again on every return while locked, once the app is really in front. Lock screen has its own status bar style and scrolls on small screens.
- Settings: organization sits right under the profile (details, and switching when you have more than one). Notifications is a real switch showing the phone's permission (turning off opens the phone's app settings). Groups: Notifications, Appearance, Security, Account. Text size opens a quick Small / Default / Large picker.
- Work diary: Week / Month switch, month calendar coloured by status with hours per day, "Go to date", filter by status and off days (matching entries listed by day). Reads every page so a whole month is complete.
- Salary structure: built from the latest payslip without month-only lines (loss of pay, late, overtime, off-day pay, arrears, TDS, one-time additions / deductions).

## Date locks on attendance forms (13 Dec, 12 PM)
The backend does not limit corrections or missed days, so the app does. Rules live in lib/pages/attendance/widgets/attendance_rules.dart (`AttendanceRules.correctionWindowDays = 30`, one place to change).
- Fix a punch: opened from a day, the day is fixed. From the general button, only days in the last 30 days are listed. A field already waiting for review shows "Already requested" and the button is disabled. New check in must be on the work day, before the check out, not in the future. New check out must be after the check in, not in the future, and on the same day unless the shift crosses midnight (from my shifts) or the punches already do.
- Missed day: opened from a day, the date is locked (lock icon). From the general button the calendar only allows days in the last 30 days, before today, with no punches, not a holiday, weekly off or leave day, and with no pending request. Check out can be the next day only for an overnight shift.
- Comp off request: the calendar only allows weekly offs and holidays you were present on in the last 60 days that are not already requested.
- No new APIs: uses attendance/register/list/, attendance/corrections/list/ (pending), my shifts and leave/comp-off/my/.
- `DateField` has new `selectable` (greys out days) and `locked` options; `DateTimeField` skips the calendar when only one day is allowed.
- The dev attendance file (test/dev) is unchanged and still compiles.

## Text no longer cut with "…" (13 Dec, 8:30 AM)
- Names, titles and detail lines in lists, cards, the sidebar, the greeting and the org name now wrap to a second line instead of being cut.
- Short items (status labels under numbers, amounts, the bottom bar labels, buttons, tab labels, page titles, the shift chip) shrink slightly to fit, never below 80% of their size. New widget: `FitText` in lib/widgets/fit_text.dart.
- Two-sided headings ("This month / Tap for details", "Net pay trend / Average", the worked-hours chart heading) move the right part under the heading when they do not fit side by side. New widget: `SplitRow`.
- "…" stays only as a last resort (text longer than 2 lines, or too long even at 80%), plus file names. The work diary keeps its one-line ruled look.

## Fixes after your second run (13 Dec, 8 AM)
- Login: when the keyboard opens, the page scrolls so the whole sign-in card (both fields and the Sign in button) stays above it.
- Home: the header no longer covers the top of the check-in card. Header and card now sit in one column, so the card always paints on top of the gradient.
- Attendance records: the month bar (arrows, month, filter, grid/list switch) shrinks to fit instead of overflowing on the right (the "29 pixels" error).
- Overflow sweep on narrow phones and large text: history list status chip, Home shift chip / "Tap for details" / leave mini cards, payroll CTC card, trend header, payslip month badge and "Payslips" row, the year and month cells in the picker, calendar day cells, "Show my attendance" row, attendance month sheet stats and chart header, leave balance rows.
- Also fixed: the refresh logo threw an error when a page closed.

## New tests
test/overflow_test.dart, test/screens_overflow_test.dart and test/login_keyboard_test.dart render Home, Attendance (grid, list, corrections), Holidays, Payroll, Activity log and every sheet at 320, 360, 393 and 412dp wide with normal and 130% text, and fail on any overflow.

## New files
lib/models/register_model.dart, lib/pages/home/home_sheets.dart,
lib/widgets/month_grid.dart, lib/widgets/period_picker.dart, test/round2_test.dart
(changed in the fix: lib/widgets/brand.dart, lib/widgets/common_widgets.dart, lib/pages/home/home_page.dart, lib/pages/attendance/widgets/punch_tab.dart, lib/pages/attendance/widgets/history_tab.dart)

## Checks
flutter analyze: 0 errors, 0 warnings. flutter test: 165 passed (at that time). flutter build web: OK.
The dev attendance file (test/dev/attendance_page.dart) also compiles when copied over lib.


## Fixes from testing (17 Dec, 5 AM)

- **App lock**: Cancel on the fingerprint or Face ID prompt no longer brings it back; the lock screen stays until you tap Unlock. A cover shows as soon as the app goes to the background, so Home is never seen on return. The lock stays up while "Use password instead" signs out. The lock screen content is forced to full width so the logo and name stay centred.
- **Bell popup**: opens at its final width with a short fade and drop; its height changes smoothly.
- **Settings, push notifications**: turning on asks the phone; if the phone has blocked it, a "Turn on notifications?" dialog opens phone settings, and push turns on by itself when you come back with it allowed.
- **Address**: one "Pincode or area" box; 3 or more digits or letters search the location master.
- **Sidebar pages**: moving from one menu page to another no longer flashes the tab underneath (Payslip, Home).
- **Kudos, Polls, My interviews, Team performance**: tabs moved from the header onto the page, with a gap.
- **Notifications**: swipe right deletes, swipe left marks read.
- `api_config.dart` baseUrl and `pubspec.yaml` (`pdf`) match your repo.

flutter analyze: 0 errors, 0 warnings. flutter test: 165 passed (at that time).


## Backend batches 53-60 and fixes from testing (23 Dec)

**After copying run `flutter pub get`**: `pubspec.yaml` adds `share_plus` (for sharing referral links), so the app needs a full rebuild, not a hot reload.

- **Temporary password card** (Home): solid background, so the blue header no longer shows through it.
- **Attendance history** opens as a list; the list / calendar icons stay at the top.
- **Missed-day request = one item** (batch 53 `paired_correction_id`): Corrections and Team requests show one card with the In and Out times; Withdraw / Approve / Reject act on both.
- **Plan modules** (batch 54 `plan_access.modules`): modules not in the plan disappear from the sidebar, search, Home (quick actions, rings, My work, punch card, leave) and the bottom bar; empty sidebar groups disappear; rows close up. A 403 MODULE_NOT_IN_PLAN reloads the profile so the menu updates. No block (older server) = everything shown as before.
- **Sign-in security** (batch 57): 2-step code step on the sign-in card (Resend after 60 s, "Trust this phone for N days" stores the trusted-device token per username); LOCKED message; idle timeout / signed out elsewhere goes straight to sign-in with the server message; `password_change_required` opens Change password once (company rules shown from errors.new_password); Settings -> Sign-in security (2-step switch when the company lets people choose, trusted devices with Forget / Forget all).
- **Attendance mode** (batch 59 `attendance`): MANUAL mode hides the Punch tab and the Home punch button; selfie skipped when `photo_required` is false; location optional when `location_required` is false; "Marked by HR" tag (with HR's note) on MANUAL / BULK days in the day details and on the punch tab. The monthly register API does not send entry_source, so the tag is not on the list rows.
- **Gate pass and work diary** (batch 53 `actions.can_review`): Team requests shows Approve / Reject (gate pass) and Verify / Return (work diary) when the server allows; gate passes get a "Waiting for me" filter (`awaiting_me`).
- **Refer a friend** (batch 60 `referrals/my-link/`): your careers link and a link per open job, with Copy and Share.
- "Mark attendance" for team leads is not in the app: those APIs are #A (admin website) only.
- Some edited files were run through `dart format`, so their diff shows line-wrapping changes too; behaviour is unchanged.

flutter analyze: 0 errors, 0 warnings. flutter test: 176 passed (new: test/batch60_test.dart).

## Headers and filters (23 Dec, later)

- Page headers show only the page name. The fixed description line is gone; a subtitle stays only where it carries live info (project name, person, tax year, notice period, step 2 of 2, a returned work log).
- Inbox: the Notifications / Announcements / Approvals switch moved out of the blue header onto the page, in the same style as every other page's switch.
- Filter rows (FilterChipsRow) are now plain words with the active one underlined; counts like "All (12)" show the number in lighter text; the row fades at the right edge when it scrolls.
- A second filter is now a small box with ▾ at the right end of the same row (FilterDropdown), opening a bottom list with a tick. Used for Leave history (year) and Team requests history (request type). It gets a dark border when set to other than the default.
- flutter analyze: no errors or warnings. flutter test: 176 passed.

## Languages and batch 61 (24 Dec)

Languages
- Translations now live in one file per language: `lib/core/l10n/hi.dart` (Hindi) and `lib/core/l10n/mr.dart` (Marathi). The key is the English text, sorted A to Z. `app_strings.dart` keeps only the language list and `tr()`.
- To add a language: copy hi.dart to a new file, translate the values, add one line in `AppLanguage.all`.
- Texts with numbers or names use placeholders: `tr('{0} days left', [n])`; the translation keeps `{0}` wherever it belongs.
- 911 screen texts that were showing English are now wired, plus 568 new Hindi and Marathi translations (1,397 per language). Month and weekday names are translated too. Shared widgets (buttons, dialogs, sheets, snack messages, status chips, field labels) translate their own text.
- `test/l10n_test.dart` fails if any text in the code is missing from a language file, or a translation loses a placeholder.
- Still English: messages that come from the server, and some texts that are built from several pieces in code.

Batch 61 (backend "Google OAuth")
- Login: "Continue with Google" (Android and iPhone). Needs the Info.plist lines in IOS_GOOGLE_SIGNIN.md on iOS; Android needs nothing.
- Code step: authenticator-app sign-ins say "Enter the code from your authenticator app", with "Send code by email instead" and "Use a recovery code" when allowed; shows a warning when the code email could not be sent.
- Sign-in security: Authenticator app card (set up with QR or key, 6-digit code, 10 recovery codes with Copy / Download / "I saved them"; New recovery codes; Turn off), Google card (linked or not, Remove), and which rule applies (admin or employee). Logins made with Google sign-up are not asked for a password there.
- New packages: google_sign_in, qr_flutter. Run `flutter pub get` and do a full rebuild.
- flutter analyze: no errors or warnings. flutter test: 188 passed.
