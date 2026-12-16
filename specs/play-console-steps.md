# Play Console steps

Only the steps that are easy to miss. Policy facts checked on 16 Dec 2026, links at the end. Check again before release.

## 1. Permissions in the release build

| Permission | Why | Declaration form |
|---|---|---|
| `POST_NOTIFICATIONS` | Reminders the user adds. Asked when the first one is added | None |
| `RECEIVE_BOOT_COMPLETED` | Set reminders and widget updates again after a restart | None |
| `USE_BIOMETRIC` | Locks | None |
| `VIBRATE` | Reminder vibration, haptics | None |

**Removed or never added:** `INTERNET`, `CAMERA`, `READ_MEDIA_IMAGES`, `READ_MEDIA_VIDEO`, `READ_EXTERNAL_STORAGE`, `WRITE_EXTERNAL_STORAGE`, `SCHEDULE_EXACT_ALARM`, `USE_EXACT_ALARM`. Packages can add some of these by themselves, so the manifest removes them with `tools:node="remove"`. Check the final list with `aapt2 dump permissions` on the release file before every upload.

## 2. Alarms: no exact-alarm declaration
Reminders use inexact alarms (`setAndAllowWhileIdle`). They can be a few minutes late, more in deep sleep. That is fine for "weigh in on Saturday".

- `USE_EXACT_ALARM` is only for apps whose main job is alarms or calendar events. Lachesis would not qualify.
- `SCHEDULE_EXACT_ALARM` must be granted by the user in Settings.

**If exact timing is ever needed:** declare `SCHEDULE_EXACT_ALARM`, check `canScheduleExactAlarms()` before every use, explain why in our own page, open `ACTION_REQUEST_SCHEDULE_EXACT_ALARM`, and keep using inexact alarms if the user says no. Set everything again when `ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED` arrives.

## 3. Photos: no media permission
Lachesis uses the Android Photo Picker, which gives access only to the photos the user picks. The camera is opened through the system camera app. So there is no media permission and no photo permission form.

## 4. Health apps declaration: required
Play Console → Policy → App content → Health apps. **Every app must complete it**, even without health features.

Lachesis has ready-made trackers for weight, sleep and medicines, so do not answer "no health features". Expected answers:
- Activity and fitness (body measurements, weight)
- Sleep management
- Medication and treatment management: the preset only counts doses the user logs. Read the wording in the form, then decide.

What follows from that:
- A privacy policy link is required.
- The store text must say that the app is not a medical device. It is in `playstore.md`.
- The app does not use Health Connect.

## 5. Other forms on App content
- **Privacy policy:** a public page is needed even when nothing is collected. The app shows the same text under More, Privacy (no link, as it has no internet permission). *You: choose where to host it.*
- **Data safety:** no data collected, no data shared.
- **Ads:** no. **App access:** everything works without a login.
- **Content rating:** answer yes where it asks about references to alcohol or tobacco (the Cigarettes preset and the No alcohol sample). Nothing promotes them.
- **Target audience:** 18 and over is the simplest. Including under 13 brings the Families rules.

## 6. Target version and 16 KB pages
- New apps must target API 36 since 31 August 2026. We target 36. API 37 is expected from August 2027.
- Apps that target Android 15 or later must support 16 KB memory pages. Isar 3.3.2's arm64 library is aligned (checked). Check the final bundle with `zipalign -c -P 16 -v 4` and test on the `Kuber_16K` emulator.

## 7. First upload
- Personal developer accounts created after 13 November 2023 need a closed test with 12 testers for 14 days in a row before production. *You: check whether this applies to your account.*
- Use Play App Signing. Create a new upload key for Lachesis and keep it, with its passwords, outside the project.
- Upload the `build/symbols` folder's native symbols and keep a copy for each release.
- Widgets: add at least one widget screenshot.

## Sources
- [Health apps declaration form](https://support.google.com/googleplay/android-developer/answer/14738291?hl=en)
- [Health app categories](https://support.google.com/googleplay/android-developer/answer/13996367?hl=en)
- [Target API level requirements](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en-GB)
- [API 37 from August 2027](https://developer.android.com/blog/posts/google-play-adaptive-quality-standards)
- [16 KB page sizes](https://developer.android.com/guide/practices/page-sizes)
- [Sensitive permissions, exact alarms](https://support.google.com/googleplay/android-developer/answer/16558241)
- [Testing rules for new personal accounts](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en)
