#!/usr/bin/env bash
# ==============================================================================
# Reproducible Android ARM64 APK + Play-Ready Unsigned AAB Build & Verification
# Project: 강철의 왕국 : 대장장이 키우기 (Kingdom of Steel: Idle Blacksmith)
# ==============================================================================
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="${PROJECT_DIR}/dist"
APK_OUT="${DIST_DIR}/KingdomOfSteel-arm64-debug.apk"
AAB_OUT="${DIST_DIR}/KingdomOfSteel-release-unsigned.aab"
LOG_OUT="${DIST_DIR}/build_verification.log"

mkdir -p "${DIST_DIR}"

echo "[build_android] 1. Ensuring Android Gradle build template..."
bash "${PROJECT_DIR}/tools/setup_android_template.sh"

echo "[build_android] 2. Running clean headless ETC2/ASTC asset import..."
godot --headless --path "${PROJECT_DIR}" --import --quit >/dev/null 2>&1 || true

echo "[build_android] 3. Exporting debug-signed ARM64 APK -> ${APK_OUT}"
rm -f "${APK_OUT}"
godot --headless --path "${PROJECT_DIR}" --export-debug "Android APK" "${APK_OUT}"

echo "[build_android] 4. Exporting Play-ready unsigned release AAB -> ${AAB_OUT}"
rm -f "${AAB_OUT}"
godot --headless --path "${PROJECT_DIR}" --export-release "Android AAB" "${AAB_OUT}"

echo "[build_android] 5. Running 4-layer static verification..."
{
  echo "=== APK SIZE ==="
  ls -lh "${APK_OUT}"
  APK_BYTES=$(stat -c%s "${APK_OUT}")
  echo "APK_BYTES=${APK_BYTES}"
  if [ "${APK_BYTES}" -gt 157286400 ]; then
    echo "ERROR: APK exceeds 150 MB budget!" >&2
    exit 1
  fi

  echo "=== AAPT2 BADGING ==="
  aapt2 dump badging "${APK_OUT}" | grep -E "^(package:|sdkVersion:|targetSdkVersion:|application-label:|application-label-ko:|application-label-en:|native-code:)"

  echo "=== APKSIGNER VERIFY ==="
  apksigner verify --verbose --print-certs "${APK_OUT}" | head -n 16

  echo "=== ZIPALIGN 16KB ELF PAGE ALIGNMENT ==="
  zipalign -c -P 16 4 "${APK_OUT}" && echo "ZIPALIGN_16KB=PASS"

  echo "=== PACKAGED DATA & LOCALIZATION AUDIT ==="
  JSON_COUNT=$(unzip -l "${APK_OUT}" | grep -cE "assets/data/.*\.json$" || true)
  TR_COUNT=$(unzip -l "${APK_OUT}" | grep -cE "assets/assets/localization/.*\.(ko|en)\.translation$" || true)
  echo "APK_PACKAGED_JSON=${JSON_COUNT} APK_PACKAGED_TRANSLATIONS=${TR_COUNT}"
  if [ "${JSON_COUNT}" -lt 18 ] || [ "${TR_COUNT}" -lt 12 ]; then
    echo "ERROR: Missing packaged data JSON (${JSON_COUNT}/18) or compiled localization translations (${TR_COUNT}/12) inside APK!" >&2
    exit 1
  fi

  echo "=== AAB SIZE & BUNDLETOOL VALIDATE ==="
  ls -lh "${AAB_OUT}"
  AAB_BYTES=$(stat -c%s "${AAB_OUT}")
  echo "AAB_BYTES=${AAB_BYTES}"
  bundletool validate --bundle="${AAB_OUT}"

  echo "=== BUNDLETOOL DUMP MANIFEST (KEY FIELDS) ==="
  bundletool dump manifest --bundle="${AAB_OUT}" | grep -E "package=|minSdkVersion|targetSdkVersion|screenOrientation" | head -n 10

  echo "=== BUNDLETOOL BUILD-APKS UNIVERSAL SMOKE ==="
  TMP_APKS="$(mktemp /tmp/kos-universal-XXXXXX.apks)"
  rm -f "${TMP_APKS}"
  bundletool build-apks --bundle="${AAB_OUT}" --output="${TMP_APKS}" --mode=universal >/dev/null
  ls -lh "${TMP_APKS}"
  rm -f "${TMP_APKS}"
  echo "ALL_ANDROID_VERIFICATIONS=PASS"
} | tee "${LOG_OUT}"

echo "[build_android] SUCCESS! Artifacts ready:"
echo "  APK: ${APK_OUT}"
echo "  AAB: ${AAB_OUT}"
echo "  LOG: ${LOG_OUT}"
