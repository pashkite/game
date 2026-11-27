#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_TEMPLATE_VERSION="${GODOT_TEMPLATE_VERSION:-4.6.3.stable}"
ANDROID_SOURCE_ZIP="${HOME}/.local/share/godot/export_templates/${GODOT_TEMPLATE_VERSION}/android_source.zip"

if [[ ! -f "${ANDROID_SOURCE_ZIP}" ]]; then
    echo "ERROR: Missing Godot Android source template: ${ANDROID_SOURCE_ZIP}" >&2
    exit 1
fi

rm -rf "${PROJECT_DIR}/android/build"
mkdir -p "${PROJECT_DIR}/android/build"
unzip -q "${ANDROID_SOURCE_ZIP}" -d "${PROJECT_DIR}/android/build"
chmod +x "${PROJECT_DIR}/android/build/gradlew"
printf '%s\n' "${GODOT_TEMPLATE_VERSION}" > "${PROJECT_DIR}/android/.build_version"
: > "${PROJECT_DIR}/android/build/.gdignore"

test -f "${PROJECT_DIR}/android/build/build.gradle"
test -x "${PROJECT_DIR}/android/build/gradlew"
echo "Installed Android Gradle build template (${GODOT_TEMPLATE_VERSION}) into ${PROJECT_DIR}/android/build"
