# BUILD_GUIDE.md — 강철의 왕국 : 대장장이 키우기 (Kingdom of Steel: Idle Blacksmith)

## 1. 요구 개발 환경

- **Godot Engine**: `4.6.3-stable` + 동일 버전 Export Templates (`4.6.3.stable`)
- **JDK**: OpenJDK 17 (`JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64`)
- **Android SDK**: `platforms;android-36`, `build-tools;36.1.0`, `platform-tools`, `cmdline-tools;latest`
- **AAB 검증 도구**: `bundletool 1.18.3`
- **Python 3.12+**: `pillow`, `pydantic`, `jsonschema`, `pyyaml`, `numpy`, `scipy`, `cairosvg`, `pytest`
- **그래픽/오디오 CLI**: `imagemagick`, `librsvg2-bin`, `optipng`, `pngquant`, `ffmpeg`, `sox`, `fluidsynth`, `fluid-soundfont-gm`, `xvfb`

## 2. 원클릭 환경 초기화 (멱등 실행)

```bash
bash scripts/setup-env.sh
```

- 이미 설치된 동일 버전 도구는 재설치하지 않습니다.
- `~/.gradle/init.d/maven-mirror.gradle`에 Google GCS Maven Central 미러 설정을 자동 구성하여 클라우드 환경의 Maven Central 429 제한을 회피합니다.
- 로컬 테스트 서명용 디버그 키스토어는 저장소 외부(`~/.android/debug.keystore`)에만 생성되며 Git에 절대 커밋하지 않습니다.

## 3. Android APK / AAB 로컬 빌드

```bash
# 1. Android Gradle 빌드 템플릿 설치 (android/build/ 는 .gitignore 대상)
bash tools/setup_android_template.sh

# 2. 헤드리스 에셋 임포트 (ETC2/ASTC VRAM 압축 적용)
godot --headless --path . --import --quit

# 3. 디버그 서명 ARM64 APK 빌드 (스마트폰 직접 설치용)
mkdir -p dist
godot --headless --path . --export-debug "Android APK" dist/KingdomOfSteel-arm64-debug.apk

# 4. Google Play 배포용 무서명 AAB 빌드
godot --headless --path . --export-release "Android AAB" dist/KingdomOfSteel-release-unsigned.aab
```

## 4. APK / AAB 정적 무결성 검증

```bash
aapt2 dump badging dist/KingdomOfSteel-arm64-debug.apk | grep -E "^(package:|sdkVersion:|targetSdkVersion:|application-label|native-code:)"
apksigner verify --verbose dist/KingdomOfSteel-arm64-debug.apk
zipalign -c -P 16 -v 4 dist/KingdomOfSteel-arm64-debug.apk
bundletool validate --bundle=dist/KingdomOfSteel-release-unsigned.aab
```

## 5. 안드로이드 스마트폰 설치 방법

1. 안드로이드 스마트폰에서 `설정 → 보안/개인정보 보호 → 출처를 알 수 없는 앱 설치`를 허용합니다.
2. `dist/KingdomOfSteel-arm64-debug.apk` (또는 GitHub Actions / GitHub Releases 아티팩트)를 기기로 전송하여 실행하거나 PC에서 USB 디버깅 연결 후 아래 명령으로 설치합니다:
   ```bash
   adb install -r dist/KingdomOfSteel-arm64-debug.apk
   ```
3. Google Play Console 배포 시에는 무서명 `dist/KingdomOfSteel-release-unsigned.aab`를 사용자가 보유한 공식 업로드 키스토어로 외부 서명(`jarsigner` 또는 Play App Signing)하여 업로드합니다.
