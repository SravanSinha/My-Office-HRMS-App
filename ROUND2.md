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

## New files
lib/models/register_model.dart, lib/pages/home/home_sheets.dart,
lib/widgets/month_grid.dart, lib/widgets/period_picker.dart, test/round2_test.dart
(changed in the fix: lib/widgets/brand.dart, lib/widgets/common_widgets.dart, lib/pages/home/home_page.dart, lib/pages/attendance/widgets/punch_tab.dart, lib/pages/attendance/widgets/history_tab.dart)

## Checks
flutter analyze: 0 errors, 0 warnings. flutter test: 37 passed. flutter build web: OK.
The dev attendance file (test/dev/attendance_page.dart) also compiles when copied over lib.
