# My Office HRMS mobile: setup on Windows

Everything below is done in PowerShell from the repo folder, for example `C:\Flutter\my-office-hrms`.
You do not need a Mac for any of it. The iOS files are prepared now, so the iPhone build works later on any Mac or cloud Mac.

## Step 1: Back up and replace the Dart code
From the zip, copy `lib\`, `test\` and `pubspec.yaml` into the repo:

```powershell
cd C:\Flutter\my-office-hrms
git checkout -b mobile-remake        # optional: work on a branch
Remove-Item -Recurse -Force lib, test
# Extract the zip to C:\Temp\hrms first, then:
Copy-Item -Recurse C:\Temp\hrms\lib  .\lib
Copy-Item -Recurse C:\Temp\hrms\test .\test
Copy-Item C:\Temp\hrms\pubspec.yaml .\pubspec.yaml -Force
```

## Step 2: Copy the native files (Android and iOS)
The zip has a `native\` folder that mirrors your repo paths. Copy it over the repo; it overwrites only these 6 files:

| File in the repo | What changed |
|---|---|
| `android\app\src\main\kotlin\com\quivonex\myofficehrms\MainActivity.kt` | `FlutterActivity` becomes `FlutterFragmentActivity` (needed for fingerprint / face lock) |
| `android\app\src\main\AndroidManifest.xml` | adds `<uses-permission android:name="android.permission.USE_BIOMETRIC"/>`; everything else is your file unchanged |
| `ios\Runner\Info.plist` | adds `NSFaceIDUsageDescription`; everything else unchanged |
| `ios\Podfile` | new: switches on camera, location, photos and notification permissions for iOS |
| `ios\Flutter\Debug.xcconfig`, `ios\Flutter\Release.xcconfig` | include the CocoaPods settings |

```powershell
Copy-Item -Recurse -Force C:\Temp\hrms\native\* .\
git status        # you should see exactly the 6 files above as modified or new
```

## Step 3: Get packages and check
```powershell
flutter clean
flutter pub get
flutter analyze      # expect 0 errors; "info" lines are style hints only
flutter test         # expect "All tests passed!"
```

## Step 4: Run on an Android phone
1. On the phone, turn on Developer options and then USB debugging, and plug the phone in.
2. Run:
   ```powershell
   flutter devices          # your phone should be listed
   flutter run              # debug build on the phone
   ```
3. To make a release APK:
   ```powershell
   flutter build apk --release
   ```
   The APK is at `build\app\outputs\flutter-apk\app-release.apk`.

To try the app lock:
1. Set up a fingerprint or face unlock on the phone first.
2. In the app, open Settings and then Security, and turn on App lock.
3. Close the app, wait about 1 minute, then open it again. The lock screen should appear.

## Step 5: iPhone (later, on a Mac or a cloud Mac such as Codemagic)
Nothing to do on Windows. The files from Step 2 already contain everything iOS needs. On the Mac, run:
```bash
flutter pub get
cd ios && pod install && cd ..
flutter build ios --release
```
Your repo can be built on Codemagic's macOS machines without owning a Mac. Its own setup screen asks for the Apple signing details.

## Dev attendance page (never in the normal app)
The dev version is one file, `test\dev\attendance_page.dart`. It has the same name and the same `AttendancePage` class as the normal page, and adds:
- manual punch, with a map picker and a gallery photo, behind a passkey;
- direct correction: `attendance/my-attendance/correct/`;
- direct missed day: `attendance/my-attendance/missed-day/`.

Nothing in `lib\` mentions these.

Before the first use, change `_manualPunchPasskey` and `_directCorrectionPasskey` (both `'CHANGE-ME'`) at the top of the dev file.

```powershell
# switch to the dev version
Copy-Item test\dev\attendance_page.dart lib\pages\attendance\attendance_page.dart -Force
# back to the normal version
git checkout lib\pages\attendance\attendance_page.dart
```

## Things to confirm with the backend
- **Change password:** the app posts `old_password`, `new_password` and `confirm_password` to `accounts/change-password/`. If the backend uses other names, change them in `AuthService.changePassword` (`lib\services\auth_service.dart`).
- **Blood group on the ID card:** read from `blood_group` in `employees/my-profile/`, and hidden when that field is missing.
- **"Valid till" on the ID card:** shows 31 December of the current year. You can change it in `_details()` in `lib\pages\id_card\id_card_page.dart`.

## Languages
English, Hindi and Marathi live in `lib\core\l10n\app_strings.dart`. To translate a new label, wrap the text in `tr('...')` and add a row to that file.

The translations are machine-quality, so have a native speaker review them before release.

## Package versions
`flutter pub get` lists newer versions of many packages. That is normal and safe to ignore. Do not run `flutter pub upgrade --major-versions` before release, because major updates (for example `local_auth` 3 and `permission_handler` 13) change their APIs.
