#!/bin/bash
# build_apk.sh <keystore> <out.apk>: exports the "Android" preset, slims it down and signs it.
# Needs Godot with Android export templates, an Android SDK folder in the editor settings, zipalign and apksigner.
# Use the same keystore every time, or the phone refuses the new version as an update.
set -e
cd "$(dirname "$0")/../.."
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$1" GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android
mkdir -p build/android
# Phones need every texture in a second format. Only switched on here, or every PC would convert and store them twice.
cp project.godot build/android/project.godot.kept
trap 'mv build/android/project.godot.kept project.godot' EXIT
sed -i 's/^\[rendering\]$/&\n\ntextures\/vram_compression\/import_etc2_astc=true/' project.godot
godot --headless --path . --export-release Android build/android/full.apk
python3 tools/android/slim_apk.py build/android/full.apk build/android/slim.apk
zipalign -f -P 16 4 build/android/slim.apk "$2" 2>/dev/null || zipalign -f -p 4 build/android/slim.apk "$2"
apksigner sign --ks "$1" --ks-pass pass:android --ks-key-alias androiddebugkey "$2"
apksigner verify --verbose "$2" | grep -i "verified"
rm -f build/android/full.apk* build/android/slim.apk "$2.idsig"
ls -la "$2"
