# Using Driftboard

1. Follow the first-run tour or skip it. Continue with Google creates an account on first use. Choose the same account on all devices or pair a computer by QR. iOS and Android use the Google Sign-In SDK. On desktop the system browser opens a temporary localhost page. Continue there, allow the Google popup and return to Driftboard. Accounts start with a generated player alias. Set a unique username in Profile → Settings. The first custom name counts toward three changes in a rolling 30 days. Native builds store the refresh credential in the system credential store. Sign out to remove it and cancel mobile work. Use How Driftboard works to replay the tour.
   After first sign-in, choose a unique username or select a suggestion. This initial choice counts toward the three changes per rolling 30 days. Search for friends or skip, then choose global visibility.
2. Overview starts on the current installation. Tap the Driftboard logo on All devices to combine reports. Leaderboards always use the account total. The app keeps a local rolling log in shared preferences, saved as plain JSON. It never reads window titles, URLs or keyboard contents. Foreground tracking defaults on after sign-in where supported. There is no in-app tracking switch. Operating system permissions, idle detection, sign-out and quitting still apply.
3. Tap an hour or app to see exact intervals. Tap the category beneath an app name to correct its default classification. The three categories are Focus, Other and Distraction. Overrides sync with the account.
4. Under Rankings, create a group and copy its code. Anyone with the code can join and see group data. Share codes privately. Group membership shares daily totals and today's app timeline by default. The timeline switch disables detail access for that group. Friends is the default ranking. Open My friends from Profile or Rankings to copy an invite code, find a custom username, or review requests. Both users must sync once on this version. Accepted friends see each other’s friends list, daily totals, distraction time, ten most used apps and today’s device types, durations and top five apps per device. They also see your optional photo, status, goal and 13-week activity grid. Device identifiers are excluded. Only scores synced today are ranked. Removing a friend revokes private access. Group and global visibility remain independent. Create and join groups from Global. Global rankings require a separate opt-in after sign-in or in Profile → Settings. Anyone signed in can see participants’ usernames, daily totals, distraction time and up to ten top apps by usage. Only icons appear beside each score. Global and group rankings include total and distraction seconds, highest first.
5. Use Sync now to refresh immediately. Signed-in apps sync on resume. Android also syncs every two minutes in the foreground. Other platforms sync at the local hour while running. Home and Rankings refresh scores every 30 seconds while active. Reports split at local hour boundaries. Concurrent devices add together. Daily comparisons assume devices use the same time zone.

## Platform notes

- macOS samples the foreground application every five seconds. Close the window to leave Driftboard in the menu bar. Reopen with the menu bar icon. ⌘Q moves the dashboard into menu-bar mode and keeps the tracker running. Exit Driftboard Completely ends the process and stops collection. Three minutes without keyboard, mouse or scroll activity marks the user idle.
- Linux supports X11 with xdotool, xprop and xprintidle installed. Closing minimizes the app. Ctrl+Q also minimizes. Launch again to restore the same window. Wayland is unsupported. The system credential store needs libsecret.
- Android requires Usage Access. The first import queries the last 31 days. Later imports resume from the previous cursor within that window. Android usually retains only a few days of events. Package names can appear when labels are unavailable. Android WorkManager and iOS Background Tasks request sync every 15 minutes when connected. The OS may delay or suspend execution. iOS does not collect foreground apps.
- iPhone supports Shortcuts automations on iOS 16+, dashboards, manual entries and file import. Apple restricts export of DeviceActivityReport data. Physical iPhone deployment needs Xcode signing.
- Manual entries are additive. Avoid entering intervals already counted by the tracker.

## Previous activity

On Android, grant Usage Access and enable tracking to import automatically. On Mac, use Devices → Choose Mac history database to select an accessible copy of knowledgeC.db. This optional reader only understands the /app/usage records in a compatible ZOBJECT table. Database availability and schema vary by macOS version. The app does not request Full Disk Access.

On any native platform open Devices → Import history. Choose a single-device ActivityWatch window watcher JSON export or UTF-8 CSV with ISO 8601 timestamps. For example

```csv
app,start,end
Editor,2026-12-16T10:15:00+05:30,2026-12-16T10:50:00+05:30
```

Dates must fall within the last 31 days and before the first launch of this version. Existing intervals on the same installation take priority. Import only data for this device. Duplicate history from separate installations or synced computers cannot always be detected. Review the summary before confirming upload. Only interval data, app names and device labels sync. Window titles are ignored. Earlier days remain private and do not retroactively populate leaderboards. Where no matching history exists the app cannot reconstruct it.

## Data model and limitations

Private hourly intervals use private/uid/device/date/hN. Profiles store category preferences, groups and public participation. Membership controls scores and details. The leaders collection holds the latest consented score and up to ten app names and icon thumbnails. Opting out removes the current entry. Legacy global summaries contain no app names. Older legacy and group summaries can remain after opting out or leaving. Group details hold the last synced day until replaced or disabled. Local rows age out on save after 35 days. Cloud history has no automatic expiry. Sync currently fetches the full private account history. Simultaneous device updates may temporarily leave scores stale until the next sync. Scores are self-reported and include manual time. Use this build with trusted groups. For wider deployment add server validation, account deletion, retention controls, invitation rotation, encrypted local activity storage and monitoring of scheduled jobs.

## Verification

Run `flutter analyze` and `flutter test`. To check the authorized localhost domain and rejection of unsigned private reads on the live project run `flutter test --dart-define=LIVE_FIREBASE=true --dart-define=FIREBASE_API_KEY=YOUR_KEY --dart-define=DATABASE_URL=YOUR_URL test/firebase_test.dart`.

## Username and leaderboard rules

Rules live in database.rules.json. Handle claims and releases are atomic with the per-account change history. Changing a username shifts the last three server timestamps forward. A fourth change requires the oldest timestamp to be at least 30 days old.

To run the local rules tests use `npx firebase-tools emulators:exec --only database --project demo-driftboard "node test/rules.mjs"`. Icons come from local application metadata where available and sync privately. The UI uses a fallback glyph for missing icons. Only opted-in global scores and groups with app sharing enabled include icon strips.


### Profile rewards
Open the gear in Profile for photo upload, status, daily limit, username, sync and account controls. JPEG and PNG photos are center-cropped to 112 pixels square before syncing to Realtime Database. No Storage bucket is required. Tap the level to see all six badge thresholds. Completed local dates with recorded usage at or below the limit count toward levels. The default limit is four hours. Goal edits apply from today. Missing or over-limit days reset consecutive badges. Level thresholds are 0, 2, 6, 12, 20 and so on. Late device uploads may correct previous results.

### Quick stats and startup
After the first persistent desktop sign-in, Driftboard requests startup at login. Change it under Profile → Settings → Start at login. macOS 13+ uses SMAppService and may require approval in Login Items. Keep the signed bundle in a stable location. The Mac menu-bar logo opens a summary of this Mac, focus, hourly usage, the top three apps and combined goal progress. Linux uses the XDG autostart folder and starts minimized. Its header button works without an XEmbed tray. Sign out to clear the panel and stop collection. Disable startup before uninstalling.
Android WorkManager restores scheduled sync across reboot. Usage Access is still required. On iOS, background scheduling is discretionary and does not launch the dashboard at boot or grant Screen Time access.

### QR-linked computers and friend intervals
On macOS or Linux choose Link with QR code. On a Google-signed-in phone, open Profile → Settings → Linked devices → Scan QR code. Check the six-character identifier before approving, then enter the phone’s six digits on the computer. The QR ticket expires in two minutes. Only scan a code displayed by your own computer. Direct Google sign-ins are separate full sessions.

Firebase Anonymous Auth supplies a restricted installation identity. Google remains the user account provider. Deploy database.rules.json before enabling anonymous authentication on a new project. A QR session can upload its installation’s usage to private and live but cannot read account history, manage friends or change account settings. Removing a link blocks future uploads immediately. The desktop checks for revocation when connected. Existing synchronized reports remain. Expired tickets and unused anonymous identities have no automated cleanup on this setup.

Open an accepted friend’s profile for today’s 15-minute totals. Each active detailed-report installation publishes local clock intervals every 30 seconds, with polling every 30 seconds on the viewing profile. The timestamp is the latest reporting device, and devices in different time zones use their respective local days. Offline or suspended devices can lag. The full profile and rankings are refreshed separately by Google-signed-in clients. Background execution is OS-controlled. iPhone daily totals are excluded from live interval charts.

### iPhone Shortcuts (iOS 16+)

1. Sign in and open Devices → Set up Shortcuts. Optional **Check this iPhone** tests 50 declared URL schemes on demand. Matches are local hints, since another app can register a scheme. Search all 500 entries regardless of detection. The catalog combines curated apps with names from [Apple App Store chart feeds](https://rss.marketingtools.apple.com/).
2. Select apps and save. For each one, in Apple Shortcuts → Automation → + → App, choose the installed app and **Is Opened** only. Set Run Immediately (on older versions disable Ask Before Running). Add **Start Driftboard Session**, set its App parameter to the same selection, and save.
3. Repeat for **Is Closed** only with **End Driftboard Session**. Open the app for ten seconds and switch back to Driftboard. Check the last completed session and refresh Home. If changing the selection, update or delete the corresponding Apple automations as well.
4. The native actions run without showing Driftboard. They store the current start and cumulative daily seconds locally. No automatic backfill. App switches close the prior session, stale closes are ignored and intervals longer than six hours are discarded. Missing events can skew totals. Sign-out detaches automations. Reconfirm saved selections after signing back in.
5. The regular sync on resume or scheduled background work sends daily seconds only. Days with multiple data sources use the largest total to avoid counting overlapping time twice. No app names, detection results or session times from Shortcuts are sent to Firebase.

### iPhone Screen Time report (iOS 16+)

The Personal Team build supports Shortcuts, manual and imported totals. For a fresh checkout with an eligible team, run `ruby tool/enable_screen_time.rb` once with the xcodeproj gem available. The script adds ScreenReport and ScreenMonitor to Runner. In Xcode select the same team for all three targets and provision Family Controls for each. Add the App Group `group.dev.glassminute.driftboard` to Runner and ScreenMonitor only. Distribution requires Apple approval. Build on an iPhone, sign in and open Overview.

- **View iPhone Screen Time** opens the isolated report with date selection. Apple may combine multiple iPhones when sharing across devices is enabled. The report cannot upload data.
- **Enable daily total sync** requests individual authorization and starts a repeating daily DeviceActivity schedule. The separate monitor records the highest 15-minute milestone reached each day and keeps up to 91 active dates locally. On iOS 17.4+ it excludes earlier activity when starting. No automatic historical backfill. The first milestone can take at least 15 minutes. Timing, missed events and OS behavior can affect accuracy.
- Runner checks milestones while active and from scheduled background sync. Firebase receives only per-device daily seconds in the owner's profiles/{uid}/phoneDays/{deviceId}/{date}. To avoid overlap, use the largest of manual/imported, Shortcuts and monitored daily seconds for a device-day. Existing private records are retained. iPhone totals count toward daily rankings and goals, never app lists, distraction scores or hourly timelines. Update all clients before testing because earlier versions can overwrite shared summaries without including these totals.
- To verify on hardware, cross a threshold, refresh, check the daily number on a second updated device and confirm no iPhone app rows or interval updates were written. Repeat after midnight, after revoking permission and after changing accounts. The unsigned package cannot validate these cases.

See [DeviceActivityReport](https://developer.apple.com/documentation/deviceactivity/deviceactivityreport) and [DeviceActivityEvent](https://developer.apple.com/documentation/deviceactivity/deviceactivityevent).
