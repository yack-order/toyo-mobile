#!/usr/bin/env bash
set -euo pipefail
# Limit this script to the testing track. Check every response before committing the edit.
: "${PLAY_TOKEN:?}" "${BUILD:?}"
package=$(sed -n 's/.*applicationId = "\([^"]*\)".*/\1/p' android/app/build.gradle.kts)
[[ "$package" =~ ^[a-z0-9_.]+$ ]]
base="https://androidpublisher.googleapis.com/androidpublisher/v3/applications/$package/edits"
play(){
  curl --silent --show-error --fail --max-time 240 -H "Authorization: Bearer $PLAY_TOKEN" "$@"
}
edit=$(play -H 'Content-Type: application/json' -d '{}' "$base" | jq -er .id)
version=$(play -H 'Content-Type: application/octet-stream' --data-binary @build/app/outputs/bundle/release/app-release.aab \
  "https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/$package/edits/$edit/bundles?uploadType=media" | jq -er .versionCode)
[[ "$version" == "$BUILD" ]]
track=$(jq -nc --arg code "$version" '{track:"internal",releases:[{status:"completed",versionCodes:[$code]}]}')
play -X PUT -H 'Content-Type: application/json' -d "$track" "$base/$edit/tracks/internal" | jq -e '.track=="internal"'
play -X POST "$base/$edit:validate" >/dev/null
play -X POST "$base/$edit:commit" | jq -er .id >> "$GITHUB_STEP_SUMMARY"
echo "Play internal: build $version from $GITHUB_SHA" >> "$GITHUB_STEP_SUMMARY"
