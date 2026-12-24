# Google sign-in: the only change outside lib/

Android: nothing to change. Google matches the app by package name + SHA-1
(already set on the Android OAuth client).

iOS: open `ios/Runner/Info.plist` and paste these lines inside the top
`<dict>` (just before the last `</dict>`):

```xml
	<key>GIDClientID</key>
	<string>216154206099-uluntro9psr15mged1b63hnunrl68l58.apps.googleusercontent.com</string>
	<key>GIDServerClientID</key>
	<string>216154206099-63eocv3uv5q1av0268e40ajf0fumrf02.apps.googleusercontent.com</string>
	<key>CFBundleURLTypes</key>
	<array>
		<dict>
			<key>CFBundleTypeRole</key>
			<string>Editor</string>
			<key>CFBundleURLSchemes</key>
			<array>
				<string>com.googleusercontent.apps.216154206099-uluntro9psr15mged1b63hnunrl68l58</string>
			</array>
		</dict>
	</array>
```

If Info.plist already has a `CFBundleURLTypes` key, do not add a second one:
add just the inner `<dict>...</dict>` to the existing `<array>`.

Then on the Mac: `flutter pub get`, then `cd ios && pod install`.
(iOS deployment target is already 15.0, which is enough.)

Server: the backend `.env` needs all three client IDs, comma separated, or
Google sign-in stays off:

```
GOOGLE_CLIENT_IDS=216154206099-63eocv3uv5q1av0268e40ajf0fumrf02.apps.googleusercontent.com,216154206099-toe35g6b6173jpq1lkft8duqigkivova.apps.googleusercontent.com,216154206099-uluntro9psr15mged1b63hnunrl68l58.apps.googleusercontent.com
```

No client secret is needed anywhere.
