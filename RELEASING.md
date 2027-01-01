# Release TOYO from GitHub

Builds run on GitHub-hosted Ubuntu and macOS runners. A maintainer can trigger and inspect a release from a browser. Developer account enrollment, real device tests and store review still involve the owner. Keep signing keys in a password manager or private signing vault, with a secure recovery backup. Never paste a key into a PR or chat.

## Public test builds

On a push to main or a manual run on main, **Mobile checks** publishes both downloads and their checksums together after both jobs pass. The tag `mobile-<run number>` identifies the source commit. A rerun finishes an interrupted draft or skips an existing publication. A fresh manual run creates a new prerelease. Pull requests run checks only.

Keep store credentials, provisioning profiles, signed bundles and private tester data in the restricted store workflow. Public builds use debug signing for Android and the simulator target for iOS.

## Before signing

1. Confirm that **org.yackorder.toyo** is available in both store accounts, **org.yackorder.toyo** is the login callback scheme, and https://ui.yackorder.org is the intended production service. If identifiers must change, update Kotlin namespace and package, Gradle, Xcode targets, callback registration in both apps and Worker, and the signing profiles before publishing the first build.
2. Create the app records in App Store Connect and Play Console using those identifiers. Check agreements and assign dedicated permissions. Keep the credentials for other apps separate.
3. In GitHub Settings → Environments configure **testflight** and **play-internal** with deployment access restricted to main. Require an owner review if the repository plan permits. Use environment-specific secrets for each platform. If the plan lacks environment support, upgrade or choose a private signing solution before enabling this workflow. Keep signing inputs off pull request runners. Use a billing budget for hosted builds.
4. Verify GET /api/v1/mobile/terms on the deployed API. Review the API PR, confirm its automatic release and test synthetic links using a staging service or authorized tester data. Use real review accounts for sign-in and Yoto checks. Verify support URLs, privacy notice, guest ownership and point rules before inviting testers.

## iPhone

Register an explicit app ID and create an App Store distribution profile for that ID. The profile has to include the distribution certificate paired with the private key in the P12. Use the existing team. To set up without a Mac, generate the private key and certificate signing request on a trusted machine with OpenSSL, upload the CSR to the Apple Developer portal, and export the resulting distribution certificate with its private key into a password-protected PKCS#12 archive.

Supply these environment secrets. Use standard base64 without newlines when indicated. Keep the original files for recovery.

- **P12_B64** — Distribution certificate with private key, base64
- **P12_PASSWORD** — PKCS#12 password
- **APP_PROFILE_B64** — App Store provisioning profile, base64
- **ASC_KEY** — App Store Connect private .p8 key, including header and footer
- **ASC_ISSUER** — App Store Connect issuer UUID
- **ASC_KEY_ID** — App Store Connect API key ID

Create the App Store Connect record with matching bundle ID and version. Use a team API key with sufficient build-upload permission. Configure an internal TestFlight tester group, answer export compliance questions when prompted, and verify processing after upload. Test on a real iPhone. See [GitHub Xcode signing](https://docs.github.com/en/actions/how-tos/deploy/deploy-to-third-party-platforms/sign-xcode-applications) and [Apple build uploads](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/).

## Android

Use Play App Signing and generate a dedicated upload keystore. Keep the key off the runner except for the signing step. Its upload key is distinct from the signing key Google manages.

- **UPLOAD_STORE_B64** — Android upload keystore, base64
- **UPLOAD_PASSWORD** — Store password
- **UPLOAD_ALIAS** — Upload alias
- **UPLOAD_KEY_PASSWORD** — Private key password

For the first Play internal build, download the signed bundle and upload it through Play Console to initialize the listing, internal track and testers. For future automatic uploads enable Android Publisher API. Use Workload Identity Federation, restricting GitHub by numeric repository ID, main branch, workflow and environment. Grant the Play service account access to release to testing tracks for TOYO only.

- **PLAY_PROVIDER** — Environment variable for the full Google workload identity provider name
- **PLAY_SERVICE_ACCOUNT** — Environment variable for the Play service account email

See [Play signing](https://developer.android.com/studio/publish/app-signing) and [short-lived Google credentials](https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-google-cloud-platform).

## Ship and check an update

1. Select a reviewed main revision. Verify Mobile checks for that commit, then run **Tester release** in Actions. Choose one or both targets. Leave **distribute** off for signing-only validation and the first Play Console setup. Signed artifacts are kept privately for seven days.
2. Confirm the build identity and checksums in the run summary. Enable **distribute** for an internal delivery. An iOS upload goes to App Store Connect and Android goes to internal testing. Confirm processing in each console and confirm the invited testers see it. Keep API credentials out of downloaded artifacts.
3. Install build one from each store. Verify email sign-in, guest linking, duplicate handling, receipt actions, saved profile, sign-out and account deletion with test data. Repeat for a second build, installing it over the first. Check the stored guest ID, account session, saved receipt and points after upgrade. Keep a log of the two build numbers, revision, phones, OS versions, failures, run time and runner usage.
4. Check the store before retrying any uncertain upload. For an isolated failure select that platform only. Use a new workflow run for the next build number. Protect the version range from collisions with manual uploads. Increment the pubspec version for a new public release.
5. Prepare privacy and data disclosures for full URLs, receipts, guest IDs and verified accounts. Include TOYO’s deletion page, public support and privacy pages, accurate screenshots and review access. Use a separate owner decision to promote a tested build to production. If a rollout fails, pause it and publish a corrected higher build through the same process.

## Feature work

Track offline Catalog, NFC, library tools and other follow-ups in [GitHub Issues](https://github.com/yack-order/toyo-mobile/issues). The API follows its own reviewed main release through Cloudflare.
