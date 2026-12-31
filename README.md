# TOYO mobile

A Flutter app for iOS and Android. Paste links as a guest or member, view private submission results, and manage a TOYO account.

Use Flutter 3.38.9, Java 17 and the committed pubspec.lock. Run `flutter pub get --enforce-lockfile`, `flutter analyze`, `flutter test` and `flutter run`. API origin and the callback scheme are defined in lib/toyo.dart. Use a test deployment and synthetic links for development. Mobile endpoints must be available before testing real submissions.

Pull requests run checks on hosted Linux and macOS runners. Use the release workflow from a reviewed revision on main for signed store builds. Never include a submission URL, receipt credential or signing material in an issue or build log.
