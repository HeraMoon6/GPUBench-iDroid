#!/bin/bash
# Builds an UNSIGNED GPUBench.ipa. Sideloadly / AltStore will sign it on install.
set -euo pipefail
cd "$(dirname "$0")"

command -v xcodegen >/dev/null || { echo "Install XcodeGen first: brew install xcodegen"; exit 1; }

xcodegen generate
dest="$(mktemp -d)"
trap 'rm -rf "$dest"' EXIT

xcodebuild -project GPUBench.xcodeproj -scheme GPUBench -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath "$dest" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build

mkdir -p "$dest"/Payload
cp -R "$dest"/Build/Products/Release-iphoneos/GPUBench.app "$dest"/Payload/
(cd "$dest" && zip -qry GPUBench.ipa Payload)
mv "$dest"/GPUBench.ipa ./GPUBench.ipa
echo "Built: $(pwd)/GPUBench.ipa"
