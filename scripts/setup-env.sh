#!/usr/bin/env bash
# ==============================================================================
# Idempotent Cloud Development Environment Setup
# Project: 강철의 왕국 : 대장장이 키우기 (Kingdom of Steel: Idle Blacksmith)
# Repo:    pashkite/game
#
# Usage:
#   bash scripts/setup-env.sh
#
# Safe to run repeatedly and usable directly as an Antigravity Setup script.
# Already-installed tools matching the required versions are not reinstalled.
# No secrets or signing credentials are stored inside the repository.
# ==============================================================================
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

# ------------------------------------------------------------------------------
# Configuration (override via environment variables if needed)
# ------------------------------------------------------------------------------
GODOT_VERSION="${GODOT_VERSION:-4.6.3-stable}"
GODOT_TEMPLATE_DIR_NAME="${GODOT_VERSION//-/.}" # 4.6.3-stable -> 4.6.3.stable
GODOT_MINOR_SERIES="$(echo "${GODOT_VERSION}" | awk -F. '{print $1"."$2}')" # 4.6
ANDROID_BUILD_TOOLS_VERSION="${ANDROID_BUILD_TOOLS_VERSION:-36.1.0}"
ANDROID_PLATFORM_VERSION="${ANDROID_PLATFORM_VERSION:-android-36}"
BUNDLETOOL_VERSION="${BUNDLETOOL_VERSION:-1.18.3}"

LOCAL_BIN="${HOME}/.local/bin"
LOCAL_OPT="${HOME}/.local/opt"
GODOT_INSTALL_DIR="${LOCAL_OPT}/godot/${GODOT_VERSION}"
GODOT_TEMPLATES_DIR="${HOME}/.local/share/godot/export_templates/${GODOT_TEMPLATE_DIR_NAME}"
GODOT_CONFIG_DIR="${HOME}/.config/godot"
JAVA17_HOME="/usr/lib/jvm/java-17-openjdk-amd64"
DEBUG_KEYSTORE="${HOME}/.android/debug.keystore"

log() {
  printf '[setup-env] %s\n' "$*"
}

mkdir -p "${LOCAL_BIN}" "${LOCAL_OPT}" "${HOME}/.android" "${GODOT_CONFIG_DIR}" "${HOME}/.gradle/init.d"

# Ensure local bin is available during this run
export PATH="${LOCAL_BIN}:${PATH}"

# ------------------------------------------------------------------------------
# 1. System Packages (OpenJDK 17, Graphics/Audio/Font Tools, Godot Runtime Libs)
# ------------------------------------------------------------------------------
REQUIRED_APT_PKGS=(
  openjdk-17-jdk
  imagemagick
  librsvg2-bin
  optipng
  pngquant
  ffmpeg
  sox
  fluidsynth
  fluid-soundfont-gm
  fontconfig
  fonts-nanum
  libcairo2
  xvfb
  unzip
  curl
  jq
)

# Only add fonts-noto-cjk if no Korean system font is already available
if ! command -v fc-list >/dev/null 2>&1 || [ -z "$(fc-list :lang=ko 2>/dev/null | head -n 1)" ]; then
  REQUIRED_APT_PKGS+=(fonts-noto-cjk)
fi

MISSING_APT_PKGS=()
for pkg in "${REQUIRED_APT_PKGS[@]}"; do
  if ! dpkg -s "${pkg}" >/dev/null 2>&1; then
    MISSING_APT_PKGS+=("${pkg}")
  fi
done

if [ "${#MISSING_APT_PKGS[@]}" -gt 0 ]; then
  log "Installing missing apt packages: ${MISSING_APT_PKGS[*]}"
  sudo -n apt-get update -qq
  sudo -n apt-get install -y -qq --no-install-recommends "${MISSING_APT_PKGS[@]}"
else
  log "All required system packages are already installed."
fi

if [ ! -x "${JAVA17_HOME}/bin/javac" ]; then
  echo "[setup-env] ERROR: OpenJDK 17 not found at ${JAVA17_HOME}" >&2
  exit 1
fi

export JAVA_HOME="${JAVA17_HOME}"
export PATH="${JAVA_HOME}/bin:${PATH}"

# Refresh font cache quietly if new fonts were installed
if command -v fc-cache >/dev/null 2>&1 && [ "${#MISSING_APT_PKGS[@]}" -gt 0 ]; then
  fc-cache -f >/dev/null 2>&1 || true
fi

# ------------------------------------------------------------------------------
# 2. Godot 4 Stable Engine Binary (matches project version)
# ------------------------------------------------------------------------------
GODOT_BIN_PATH="${GODOT_INSTALL_DIR}/Godot_v${GODOT_VERSION}_linux.x86_64"
CURRENT_GODOT_VER=""
if [ -x "${LOCAL_BIN}/godot" ]; then
  CURRENT_GODOT_VER="$("${LOCAL_BIN}/godot" --version 2>/dev/null || true)"
fi

if [[ "${CURRENT_GODOT_VER}" == "${GODOT_TEMPLATE_DIR_NAME}"* ]]; then
  log "Godot ${GODOT_VERSION} already installed (${CURRENT_GODOT_VER})."
else
  log "Installing Godot ${GODOT_VERSION}..."
  mkdir -p "${GODOT_INSTALL_DIR}"
  TMP_GODOT_ZIP="$(mktemp /tmp/godot-XXXXXX.zip)"
  trap 'rm -f "${TMP_GODOT_ZIP:-}" "${TMP_TPZ:-}" "${TMP_CMDLINE:-}"' EXIT
  curl -fL --retry 3 --retry-delay 2 -o "${TMP_GODOT_ZIP}" \
    "https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_linux.x86_64.zip"
  unzip -qo "${TMP_GODOT_ZIP}" -d "${GODOT_INSTALL_DIR}"
  rm -f "${TMP_GODOT_ZIP}"
  chmod +x "${GODOT_BIN_PATH}"
  ln -sfn "${GODOT_BIN_PATH}" "${LOCAL_BIN}/godot"
  ln -sfn "${GODOT_BIN_PATH}" "${LOCAL_BIN}/godot4"
  log "Godot installed: $("${LOCAL_BIN}/godot" --version)"
fi

# ------------------------------------------------------------------------------
# 3. Godot Export Templates (matching exact engine version)
# ------------------------------------------------------------------------------
if [ -f "${GODOT_TEMPLATES_DIR}/android_debug.apk" ] && [ -f "${GODOT_TEMPLATES_DIR}/android_source.zip" ]; then
  log "Godot ${GODOT_VERSION} export templates already installed."
else
  log "Installing Godot ${GODOT_VERSION} export templates..."
  mkdir -p "${GODOT_TEMPLATES_DIR}"
  TMP_TPZ="$(mktemp /tmp/godot-templates-XXXXXX.tpz)"
  TMP_TPZ_EXTRACT="$(mktemp -d /tmp/godot-templates-extract-XXXXXX)"
  curl -fL --retry 3 --retry-delay 2 -o "${TMP_TPZ}" \
    "https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_export_templates.tpz"
  unzip -qo "${TMP_TPZ}" -d "${TMP_TPZ_EXTRACT}"
  if [ -d "${TMP_TPZ_EXTRACT}/templates" ]; then
    cp -a "${TMP_TPZ_EXTRACT}/templates/." "${GODOT_TEMPLATES_DIR}/"
  else
    cp -a "${TMP_TPZ_EXTRACT}/." "${GODOT_TEMPLATES_DIR}/"
  fi
  rm -rf "${TMP_TPZ}" "${TMP_TPZ_EXTRACT}"
  log "Godot export templates installed at ${GODOT_TEMPLATES_DIR}."
fi

# ------------------------------------------------------------------------------
# 4. Android SDK, Command-line Tools, Build Tools & Bundletool
# ------------------------------------------------------------------------------
if [ -d "/opt/android-sdk" ]; then
  ANDROID_SDK_DIR="/opt/android-sdk"
elif [ -n "${ANDROID_HOME:-}" ] && [ -d "${ANDROID_HOME}" ]; then
  ANDROID_SDK_DIR="${ANDROID_HOME}"
else
  ANDROID_SDK_DIR="${HOME}/Android/Sdk"
  mkdir -p "${ANDROID_SDK_DIR}"
fi

export ANDROID_HOME="${ANDROID_SDK_DIR}"
export ANDROID_SDK_ROOT="${ANDROID_SDK_DIR}"

SDKMANAGER="${ANDROID_HOME}/cmdline-tools/latest/bin/sdkmanager"
if [ ! -x "${SDKMANAGER}" ]; then
  log "Installing Android Command-line Tools into ${ANDROID_HOME}..."
  mkdir -p "${ANDROID_HOME}/cmdline-tools"
  TMP_CMDLINE="$(mktemp /tmp/android-cmdline-XXXXXX.zip)"
  TMP_CMD_DIR="$(mktemp -d /tmp/android-cmdline-extract-XXXXXX)"
  curl -fL --retry 3 --retry-delay 2 -o "${TMP_CMDLINE}" \
    "https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip"
  unzip -qo "${TMP_CMDLINE}" -d "${TMP_CMD_DIR}"
  rm -rf "${ANDROID_HOME}/cmdline-tools/latest"
  mv "${TMP_CMD_DIR}/cmdline-tools" "${ANDROID_HOME}/cmdline-tools/latest"
  rm -rf "${TMP_CMDLINE}" "${TMP_CMD_DIR}"
fi

export PATH="${ANDROID_HOME}/cmdline-tools/latest/bin:${ANDROID_HOME}/platform-tools:${ANDROID_HOME}/build-tools/${ANDROID_BUILD_TOOLS_VERSION}:${PATH}"

MISSING_SDK_PKGS=()
[ -d "${ANDROID_HOME}/platform-tools" ] || MISSING_SDK_PKGS+=("platform-tools")
[ -d "${ANDROID_HOME}/platforms/${ANDROID_PLATFORM_VERSION}" ] || MISSING_SDK_PKGS+=("platforms;${ANDROID_PLATFORM_VERSION}")
[ -x "${ANDROID_HOME}/build-tools/${ANDROID_BUILD_TOOLS_VERSION}/aapt2" ] || MISSING_SDK_PKGS+=("build-tools;${ANDROID_BUILD_TOOLS_VERSION}")

if [ "${#MISSING_SDK_PKGS[@]}" -gt 0 ]; then
  log "Installing missing Android SDK packages: ${MISSING_SDK_PKGS[*]}"
  yes | "${SDKMANAGER}" --sdk_root="${ANDROID_HOME}" --licenses >/dev/null 2>&1 || true
  "${SDKMANAGER}" --sdk_root="${ANDROID_HOME}" --install "${MISSING_SDK_PKGS[@]}"
else
  log "All required Android SDK packages (${ANDROID_PLATFORM_VERSION}, build-tools;${ANDROID_BUILD_TOOLS_VERSION}, platform-tools) are already installed."
fi

# Install bundletool for AAB validation/testing
BUNDLETOOL_DIR="${LOCAL_OPT}/bundletool"
BUNDLETOOL_JAR="${BUNDLETOOL_DIR}/bundletool-all-${BUNDLETOOL_VERSION}.jar"
if [ -f "${BUNDLETOOL_JAR}" ] && [ -x "${LOCAL_BIN}/bundletool" ]; then
  log "bundletool ${BUNDLETOOL_VERSION} already installed."
else
  log "Installing bundletool ${BUNDLETOOL_VERSION}..."
  mkdir -p "${BUNDLETOOL_DIR}"
  curl -fL --retry 3 --retry-delay 2 -o "${BUNDLETOOL_JAR}" \
    "https://github.com/google/bundletool/releases/download/${BUNDLETOOL_VERSION}/bundletool-all-${BUNDLETOOL_VERSION}.jar"
  cat > "${LOCAL_BIN}/bundletool" <<EOF
#!/usr/bin/env bash
exec "${JAVA17_HOME}/bin/java" -jar "${BUNDLETOOL_JAR}" "\$@"
EOF
  chmod +x "${LOCAL_BIN}/bundletool"
fi

# ------------------------------------------------------------------------------
# 5. Gradle Cloud Mirror & Memory Safeguards (prevents Maven Central HTTP 429)
# ------------------------------------------------------------------------------
MAVEN_MIRROR_GRADLE="${HOME}/.gradle/init.d/maven-mirror.gradle"
cat > "${MAVEN_MIRROR_GRADLE}" <<'EOF'
allprojects {
    buildscript {
        repositories {
            all { ArtifactRepository repo ->
                if (repo instanceof MavenArtifactRepository) {
                    def url = repo.url.toString()
                    if (url.startsWith('https://repo.maven.apache.org/maven2') ||
                        url.startsWith('https://repo1.maven.org/maven2')) {
                        project.logger.lifecycle "Redirecting Maven Central (${url}) -> Google GCS Mirror"
                        remove repo
                    }
                }
            }
            maven { url 'https://maven-central.storage-download.googleapis.com/maven2/' }
            google()
        }
    }
    repositories {
        all { ArtifactRepository repo ->
            if (repo instanceof MavenArtifactRepository) {
                def url = repo.url.toString()
                if (url.startsWith('https://repo.maven.apache.org/maven2') ||
                    url.startsWith('https://repo1.maven.org/maven2')) {
                    project.logger.lifecycle "Redirecting Maven Central (${url}) -> Google GCS Mirror"
                    remove repo
                }
            }
        }
        maven { url 'https://maven-central.storage-download.googleapis.com/maven2/' }
        google()
    }
}
EOF

GRADLE_PROPS="${HOME}/.gradle/gradle.properties"
touch "${GRADLE_PROPS}"
grep -qxF 'org.gradle.jvmargs=-Xmx2048m -XX:MaxMetaspaceSize=512m' "${GRADLE_PROPS}" || \
  echo 'org.gradle.jvmargs=-Xmx2048m -XX:MaxMetaspaceSize=512m' >> "${GRADLE_PROPS}"
grep -qxF 'org.gradle.daemon=false' "${GRADLE_PROPS}" || \
  echo 'org.gradle.daemon=false' >> "${GRADLE_PROPS}"
log "Gradle mirror and memory settings configured."

# ------------------------------------------------------------------------------
# 6. Local Android Debug Keystore (outside repository) & Godot Export Settings
# ------------------------------------------------------------------------------
if [ ! -f "${DEBUG_KEYSTORE}" ]; then
  log "Generating local Android debug keystore at ${DEBUG_KEYSTORE}..."
  "${JAVA17_HOME}/bin/keytool" -genkeypair \
    -v \
    -storetype PKCS12 \
    -keystore "${DEBUG_KEYSTORE}" \
    -storepass android \
    -alias androiddebugkey \
    -keypass android \
    -keyalg RSA \
    -keysize 2048 \
    -validity 10000 \
    -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1
else
  log "Local Android debug keystore already exists at ${DEBUG_KEYSTORE}."
fi

EDITOR_SETTINGS_FILE="${GODOT_CONFIG_DIR}/editor_settings-${GODOT_MINOR_SERIES}.tres"
python3 - "${EDITOR_SETTINGS_FILE}" "${JAVA17_HOME}" "${ANDROID_HOME}" "${DEBUG_KEYSTORE}" <<'PY'
import os
import re
import sys

settings_path, java_home, android_home, debug_keystore = sys.argv[1:5]

updates = {
    "export/android/java_sdk_path": f'"{java_home}"',
    "export/android/android_sdk_path": f'"{android_home}"',
    "export/android/debug_keystore": f'"{debug_keystore}"',
    "export/android/debug_keystore_user": '"androiddebugkey"',
    "export/android/debug_keystore_pass": '"android"',
}

if os.path.exists(settings_path):
    with open(settings_path, "r", encoding="utf-8") as f:
        content = f.read()
else:
    content = '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n'

if "[resource]" not in content:
    content = content.rstrip() + "\n\n[resource]\n"

for key, val in updates.items():
    pattern = re.compile(rf'^{re.escape(key)}\s*=.*$', re.MULTILINE)
    line = f"{key} = {val}"
    if pattern.search(content):
        content = pattern.sub(line, content, count=1)
    else:
        if not content.endswith("\n"):
            content += "\n"
        content += line + "\n"

with open(settings_path, "w", encoding="utf-8") as f:
    f.write(content)
PY
log "Godot Android export settings configured in ${EDITOR_SETTINGS_FILE}."

# ------------------------------------------------------------------------------
# 7. Python Data Validation & Graphics/Audio Processing Packages
# ------------------------------------------------------------------------------
MISSING_PY_PKGS=()
check_py() {
  local mod="$1"
  local pkg="$2"
  if ! python3 -c "import ${mod}" >/dev/null 2>&1; then
    MISSING_PY_PKGS+=("${pkg}")
  fi
}

check_py "PIL" "pillow"
check_py "pydantic" "pydantic"
check_py "jsonschema" "jsonschema"
check_py "yaml" "pyyaml"
check_py "numpy" "numpy"
check_py "scipy" "scipy"
check_py "cairosvg" "cairosvg"
check_py "pytest" "pytest"

if [ "${#MISSING_PY_PKGS[@]}" -gt 0 ]; then
  log "Installing missing Python packages: ${MISSING_PY_PKGS[*]}"
  python3 -m pip install --quiet --no-input "${MISSING_PY_PKGS[@]}"
else
  log "All required Python validation and graphics packages are already installed."
fi

# ------------------------------------------------------------------------------
# 8. Persist Environment Variables Idempotently in ~/.bashrc
# ------------------------------------------------------------------------------
BASHRC="${HOME}/.bashrc"
touch "${BASHRC}"
# Remove interactive-only early return so non-interactive subshells pick up PATH/env
sed -i '/case \$- in/,/esac/d' "${BASHRC}" 2>/dev/null || true

python3 - "${BASHRC}" "${JAVA17_HOME}" "${ANDROID_HOME}" "${ANDROID_BUILD_TOOLS_VERSION}" "${LOCAL_BIN}" <<'PY'
import re
import sys

bashrc, java_home, android_home, build_tools_ver, local_bin = sys.argv[1:6]
start_marker = "# >>> kingdom-of-steel env-setup >>>"
end_marker = "# <<< kingdom-of-steel env-setup <<<"

block = f"""{start_marker}
export JAVA_HOME="{java_home}"
export ANDROID_HOME="{android_home}"
export ANDROID_SDK_ROOT="{android_home}"
export GODOT_BIN="{local_bin}/godot"
export PATH="{local_bin}:{java_home}/bin:{android_home}/cmdline-tools/latest/bin:{android_home}/platform-tools:{android_home}/build-tools/{build_tools_ver}:$PATH"
{end_marker}"""

with open(bashrc, "r", encoding="utf-8") as f:
    text = f.read()

pattern = re.compile(rf"{re.escape(start_marker)}.*?{re.escape(end_marker)}", re.DOTALL)
if pattern.search(text):
    new_text = pattern.sub(block, text, count=1)
else:
    new_text = text.rstrip() + "\n\n" + block + "\n"

with open(bashrc, "w", encoding="utf-8") as f:
    f.write(new_text)
PY
log "Environment variables persisted in ${BASHRC}."

# ------------------------------------------------------------------------------
# 9. Quick Tool Verification Summary
# ------------------------------------------------------------------------------
log "Verifying installed toolchain:"
log "  Godot:         $("${LOCAL_BIN}/godot" --version)"
log "  Templates:     ${GODOT_TEMPLATES_DIR} ($(ls -1 "${GODOT_TEMPLATES_DIR}" | wc -l) files)"
log "  Java:          $("${JAVA_HOME}/bin/java" -version 2>&1 | head -n 1)"
log "  Android SDK:   ${ANDROID_HOME} (build-tools ${ANDROID_BUILD_TOOLS_VERSION}, ${ANDROID_PLATFORM_VERSION})"
log "  aapt2:         $("${ANDROID_HOME}/build-tools/${ANDROID_BUILD_TOOLS_VERSION}/aapt2" version)"
log "  bundletool:    $("${LOCAL_BIN}/bundletool" version)"
log "  Python:        $(python3 --version)"
log "  Korean Fonts:  $(fc-list :lang=ko | wc -l) font faces available"
log "Environment setup complete!"
