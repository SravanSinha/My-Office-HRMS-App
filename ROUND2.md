# Round 2 changes

Copy `lib/` and `test/` over your project's folders (replace them completely),
then run `flutter pub get`. No new packages and no native changes in this round.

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

## Fixes after your first run (13 Dec, 7:30 AM)
- Check-in icon is now the face-scan line icon from the preview (corner brackets + face), drawn in code: `ScanFaceIcon` in lib/widgets/brand.dart. Used on Home's punch card and button and the big Attendance punch button.
- Home, brand header: the punch card now floats up into the gradient (the colour runs behind its top 30px), like the preview, instead of sitting on a white sheet at the header's corner.
- Home, transparent header: the gap under the shift chip is now 14px.
- Attendance day popup crashed (`Vertical viewport was given unbounded height`, the two assertion lines you saw) while the day's details loaded, so it never opened. Fixed. "Full details" from the popup now opens the details page.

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
flutter analyze: 0 errors, 0 warnings. flutter test: 124 passed. flutter build web: OK.
The dev attendance file (test/dev/attendance_page.dart) also compiles when copied over lib.
