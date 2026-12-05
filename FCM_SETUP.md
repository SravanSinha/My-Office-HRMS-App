# Push notifications (FCM) setup

The app works without this (the bell polls every 30 s); do this for real push.

## 1. Firebase project
1. https://console.firebase.google.com → Add project → Add apps: **Android** and **iOS**.
2. Use your real application IDs (Android `applicationId` in `android/app/build.gradle`, iOS bundle id in Xcode).
3. Download `google-services.json` → `android/app/`, and `GoogleService-Info.plist` → `ios/Runner/` (add it to the Runner target in Xcode).
4. Backend: give the Django server the Firebase **service account key** (Project settings → Service accounts → Generate new private key). That is what sends the pushes.

## 2. Android
- `android/settings.gradle(.kts)` plugins block: `id("com.google.gms.google-services") version "4.4.2" apply false`
- `android/app/build.gradle(.kts)` plugins: `id("com.google.gms.google-services")`
- Same file, for flutter_local_notifications (core library desugaring):
  ```
  compileOptions { isCoreLibraryDesugaringEnabled = true }   // Groovy: coreLibraryDesugaringEnabled true
  dependencies { coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4") }
  ```
  and `minSdk = 21` or higher (`flutter.minSdkVersion` is fine), `compileSdk = 35`.
- Merge `AndroidManifest.txt` (provided) into `android/app/src/main/AndroidManifest.xml`: POST_NOTIFICATIONS permission plus the three Firebase meta-data entries.
- Copy `ic_notification.xml` → `android/app/src/main/res/drawable/ic_notification.xml` (white bell on transparent — Android requires a flat white status-bar icon).
- Copy `notification_colors.xml` → `android/app/src/main/res/values/notification_colors.xml`.
- Android 13+: the permission prompt appears automatically after login.

## 3. iOS
1. Xcode → Runner → Signing & Capabilities → **+ Push Notifications** and **+ Background Modes → Remote notifications**.
2. Apple Developer → Keys → create an **APNs Auth Key** (.p8). Firebase → Project settings → Cloud Messaging → Apple app → upload it with Key ID and Team ID.
3. Merge the `UIBackgroundModes` block from `InfoPlist.txt` into `ios/Runner/Info.plist`.
4. `ios/Podfile`: `platform :ios, '13.0'`, then `cd ios && pod install`.
5. Push needs a **real iPhone** (not the simulator). iOS shows the app icon on notifications; there is no separate small icon.

## 4. How the app behaves
- After login and on every launch (once signed in) it asks permission, gets the FCM token and calls `communications/device-token/register/` (`ANDROID` / `IOS`). Token refreshes are re-registered. Tokens are never logged.
- No unregister endpoint exists, so logout only stops the client side.
- Foreground: iOS shows the system banner; Android shows a local notification; the bell updates either way.
- Tapping a notification (background or cold start) opens the screen from `reference_type` + `reference_id` and marks it read.
- The bell badge refreshes on app resume and every push; it polls every 30 s only when push is not registered.
