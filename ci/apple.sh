#!/usr/bin/env bash
set -euo pipefail
: "${P12_B64:?Configure the Apple Distribution certificate}" "${P12_PASSWORD:?}" "${APP_PROFILE_B64:?}" "${BUILD:?}"
umask 077
dir="$(mktemp -d "$RUNNER_TEMP/signing.XXXXXX")"
chain="$dir/release.keychain-db"
password="$(openssl rand -hex 32)"
cleanup(){
  security delete-keychain "$chain" >/dev/null 2>&1 || true
  if [[ -n "${installed:-}" ]]; then rm -f "$installed"; fi
  rm -rf "$dir"
}
trap cleanup EXIT
echo "$P12_B64" | base64 -D > "$dir/dist.p12"
echo "$APP_PROFILE_B64" | base64 -D > "$dir/toyo.mobileprovision"
unset P12_B64 APP_PROFILE_B64
security create-keychain -p "$password" "$chain"
security unlock-keychain -p "$password" "$chain"
security import "$dir/dist.p12" -P "$P12_PASSWORD" -T /usr/bin/codesign -T /usr/bin/security -t cert -f pkcs12 -k "$chain" >/dev/null
unset P12_PASSWORD
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$password" "$chain" >/dev/null
security list-keychains -d user -s "$chain" login.keychain-db
security cms -D -i "$dir/toyo.mobileprovision" > "$dir/profile.plist"
uuid="$(/usr/libexec/PlistBuddy -c 'Print UUID' "$dir/profile.plist")"
profiles="$HOME/Library/MobileDevice/Provisioning Profiles"
mkdir -p "$profiles"
installed="$profiles/$uuid.mobileprovision"
cp "$dir/toyo.mobileprovision" "$installed"
# Set signing only on Runner. CocoaPods targets must not get the app profile.
ruby -rxcodeproj -rplist - "$dir" <<'RUBY'
dir = ARGV.fetch(0)
profile = Plist.parse_xml(File.join(dir, 'profile.plist'))
team = profile.fetch('TeamIdentifier').first
project = Xcodeproj::Project.open('ios/Runner.xcodeproj')
target = project.targets.find { |t| t.name == 'Runner' }
config = target.build_configurations.find { |c| c.name == 'Release' }
bundle = config.build_settings.fetch('PRODUCT_BUNDLE_IDENTIFIER')
abort 'Profile does not match the app ID' unless profile.dig('Entitlements','application-identifier') == "#{team}.#{bundle}"
abort 'Distribution profile required' if profile.dig('Entitlements','get-task-allow') || profile['ProvisionedDevices']
config.build_settings.merge!('DEVELOPMENT_TEAM'=>team,'CODE_SIGN_STYLE'=>'Manual',
  'PROVISIONING_PROFILE_SPECIFIER'=>profile.fetch('Name'),'CODE_SIGN_IDENTITY'=>'Apple Distribution')
project.save
options={'method'=>'app-store-connect','teamID'=>team,'signingStyle'=>'manual',
  'manageAppVersionAndBuildNumber'=>false,'provisioningProfiles'=>{bundle=>profile.fetch('Name')}}
File.write(File.join(dir,'ExportOptions.plist'),Plist::Emit.dump(options))
RUBY
flutter build ipa --no-pub --release --build-number="$BUILD" --export-options-plist="$dir/ExportOptions.plist"
ipa=(build/ios/ipa/*.ipa)
test -s "${ipa[0]}"
codesign --verify --deep --strict build/ios/archive/Runner.xcarchive/Products/Applications/Runner.app
shasum -a 256 "${ipa[0]}" >> "$GITHUB_STEP_SUMMARY"
