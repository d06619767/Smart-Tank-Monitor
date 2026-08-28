# Smart Tank Monitor

Flutter (Android-only) app that connects to an Arduino over HC-05 Bluetooth
Classic (SPP), parses `LEVEL:<n>,STATUS:<text>` lines, and shows a live
dashboard with a gauge, status chip, history chart, and threshold alerts.

## 1. Project setup (do this first)

flutter_bluetooth_serial needs a real native Android project scaffold
(`android/` folder), which isn't practical to hand-generate. Steps:

```bash
flutter create --org com.yourcompany smart_tank_monitor
cd smart_tank_monitor
```

Then **replace** the generated `lib/` folder and `pubspec.yaml` with the
ones from this package, and run:

```bash
flutter pub get
```

## 2. Android manifest changes

Open `android/app/src/main/AndroidManifest.xml` and add the permissions
from `android_manifest_reference/AndroidManifest_additions.xml` (this
package) as direct children of `<manifest>`, above `<application>`.

Summary of why each is needed:
| Permission | Why |
|---|---|
| `BLUETOOTH`, `BLUETOOTH_ADMIN` (maxSdkVersion 30) | Legacy Bluetooth access, Android ≤11 |
| `BLUETOOTH_CONNECT` | Connect to a paired device, Android 12+ |
| `BLUETOOTH_SCAN` | Discover/list devices, Android 12+ |
| `ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` | Required by the OS for Bluetooth device discovery on Android ≤11 |
| `POST_NOTIFICATIONS` | Android 13+ requires this to show local notifications |

## 3. Gradle (android/app/build.gradle)

```gradle
android {
    compileSdkVersion 34
    defaultConfig {
        minSdkVersion 21   // flutter_bluetooth_serial needs 19+; 21 is a safe modern floor
        targetSdkVersion 34
    }
}
```

## 4. Arduino side (reference)

Your Arduino sketch should send one line per second over the HC-05
serial connection, newline-terminated:

```
LEVEL:45,STATUS:OK
```

Valid `STATUS` values recognized by the app: `OK`, `Filling`, `Full`, `Low`
(case-insensitive; anything else is displayed as-is but still parses the
numeric level).

## 5. How the pieces fit together

- `models/tank_data_model.dart` — parses one line into a `TankData` object;
  returns `null` on malformed input instead of throwing.
- `services/bluetooth_service.dart` — connection lifecycle (connect /
  disconnect / auto-reconnect every 5s), byte buffering until a newline is
  seen, rolling 30-reading history, and one-shot threshold notifications.
- `services/notification_service.dart` — thin wrapper around
  `flutter_local_notifications`.
- `screens/connect_screen.dart` — permission requests + paired device list.
- `screens/home_screen.dart` — gauge, status chip, chart, disconnected
  banner, reconnect button.
- `screens/settings_screen.dart` — low/high threshold sliders + notification
  toggle, persisted via `shared_preferences`.

## 6. Known limitation of flutter_bluetooth_serial

`flutter_bluetooth_serial` (latest is `0.4.0`) hasn't seen frequent updates
and only supports Bluetooth Classic/SPP — which is exactly what HC-05
needs, so it's the right tool here. If you ever hit a build incompatibility
with a newer Android Gradle Plugin/Flutter version, the community fork
`flutter_bluetooth_serial_ble` on pub.dev is the drop-in fallback — same
API surface, so no app code changes should be needed beyond the import
line and pubspec entry.
