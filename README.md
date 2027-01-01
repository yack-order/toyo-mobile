# TOYO mobile

A Flutter app for iOS and Android. Paste links as a guest or member, view private submission results, and manage a TOYO account.

Use Flutter 3.38.9, Java 17 and the committed pubspec.lock. Run `flutter pub get --enforce-lockfile`, `flutter analyze`, `flutter test` and `flutter run`. API origin and the callback scheme are defined in lib/toyo.dart. Use a test deployment and synthetic links for development. Mobile endpoints must be available before testing real submissions.

Pull requests run checks on hosted Linux and macOS runners. Use the release workflow from a reviewed revision on main for signed store builds. Never include a submission URL, receipt credential or signing material in an issue or build log.


## Try the release

Run **Mobile checks** on GitHub for Android and unsigned iOS builds. From main, download the debug APK or simulator app from the successful run. A simulator zip runs on a simulator. An iPhone needs a signed install through TestFlight. Follow the [release guide](RELEASING.md) for owner settings, hosted signing, private testing and public promotion.

## First release

- Open Submit Links, paste 1–50 complete addresses, add notes and submit as guest or member. Check the receipt for each link.
- Guests accept the terms before sending. The first verified sign-in on that installation links held points and receipts. Sign-out starts a new guest ID.
- Create an account or sign in through the hosted verification page. Edit the display name, appearance, time zone, dates and playlist recovery preference. Follow profile links for advanced account controls.
- Use synthetic addresses and a disposable testing account for smoke tests. Keep protected links out of issue reports.
