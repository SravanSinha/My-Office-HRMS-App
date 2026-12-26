# Round 3 (batches 61b, 62, 63)

Copy `lib/`, `test/` and `pubspec.yaml` over the app as before. No new packages, no native changes.

## What's new
- Profile photo sheet: **Remove picture**.
- Security: **Connect** Google when it isn't linked (e.g. after a login email change).
- App version: every request sends `X-App-Platform` (EMPLOYEE_ANDROID / EMPLOYEE_IOS) and `X-App-Version`.
  Start-up check shows "Update available" (Later / Update) or a blocking "Update required" screen; any 426 does the same.
  **When you change `version:` in pubspec.yaml, also change `appVersion` in `lib/config/api_config.dart`.**
- Legal: "Updated terms" banner on Home; a blocking accept page when required or on any 428.
- **Team structure** (sidebar > Workplace; what employees see is set by the company, batch 63d): tree with photos, status dots, curved lines, pan / zoom / fit / back-to-start,
  branches load when opened, big teams show 5 then "+N more"; List view with guide lines; search; details sheet.
- "Goes to: …" line on leave, attendance request, comp off, gate pass, resignation, claim, loan and shift swap forms.
- **Assigned interviews** (was "My interviews"): Upcoming / Past, Join, Record result (Pass / Fail / On hold / No-show).
- Attendance: late marks card for this pay period.
- 76 new Hindi and Marathi texts.

## Batch 64
- Forgot password: for people with an authenticator app, the new-password step also asks for the app code
  ("Use a recovery code instead" switches). 5 wrong codes start again from the email step.
- Home today card: "Overtime 40m" chip next to Late. Month overtime ring uses overtime_minutes.
- Attendance late card: Late and Overtime minutes chips.
