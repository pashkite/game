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
- `~/.gradle/init.d/maven-mirror.gradle`에 Google GCS Maven Central 미러를 자동 구성하여 클라우드 환경의 Maven Central 429 제한을 우회합니다.
- 테스트 서명용 디버그 키스토어는 저장소 외부(`~/.android/debug.keystore`)에만 생성되며 Git에 절대 커밋하지 않습니다.

## 3. 자동 테스트 및 검증 실행

```bash
python3 tools/asset_pipeline/validate_assets.py
godot --headless --path . --import --quit
godot --headless --path . --script res://tests/validators/run_data_validator.gd -- --check-assets
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tests/sim/run_balance_sim.gd
godot --headless --path . --script res://tests/e2e/run_e2e.gd
```

## 4. 원클릭 Android APK + Play용 무서명 AAB 빌드 및 4중 검증

```bash
bash tools/build_android.sh
```

위 스크립트가 자동으로 수행하는 단계:
1. `tools/setup_android_template.sh`로 Godot `4.6.3.stable` Android Gradle 템플릿 구성 (`android/build/`는 `.gitignore` 대상)
2. `godot --headless --path . --import --quit`로 ETC2/ASTC 텍스처 및 `.translation` 리소스 임포트
3. 디버그 서명 ARM64 APK Export → `dist/KingdomOfSteel-arm64-debug.apk` (`~101 MB`)
4. Google Play용 무서명 AAB Export → `dist/KingdomOfSteel-release-unsigned.aab` (`~50 MB`)
5. 4중 정적 무결성 검증 및 로그 저장 (`dist/build_verification.log`):
   - `aapt2 dump badging` (패키지 ID, `targetSdk 36`, `arm64-v8a`, 한/영 앱 이름 확인)
   - `apksigner verify` (APK Signature Scheme v2 서명 확인)
   - `zipalign -c -P 16 4` (Android 15+ 16 KB ELF 페이지 정렬 확인)
   - 패키징 자산 감사 (`data/*.json` 18/18, `assets/localization/*.{ko,en}.translation` 12/12 포함 확인)
   - `bundletool validate`, `bundletool dump manifest`, `bundletool build-apks --mode=universal`

## 5. GitHub Actions 자동 빌드 및 릴리즈

워크플로 파일: [`.github/workflows/ci-android-build.yml`](./.github/workflows/ci-android-build.yml)

- **자동 실행**: `main` 브랜치 푸시 및 PR마다 전체 테스트·검증·APK/AAB 빌드 수행 후 `kingdom-of-steel-android-<run_number>` 아티팩트(30일 보관)를 업로드합니다.
- **수동 실행**: GitHub 저장소 `Actions → Android CI — Test, Validate & Build APK/AAB → Run workflow`에서 즉시 실행할 수 있으며, `create_prerelease` 체크 시 검증된 테스트 빌드를 GitHub Releases(Prerelease)에 자동 등록합니다.
- **태그 릴리즈**: `git tag v1.0.0 && git push origin v1.0.0` 실행 시 동일하게 검증 완료된 APK/AAB를 GitHub Releases에 첨부합니다.

## 6. 안드로이드 스마트폰 설치 방법

1. 안드로이드 스마트폰에서 `설정 → 보안/개인정보 보호 → 출처를 알 수 없는 앱 설치`를 허용합니다.
2. `dist/KingdomOfSteel-arm64-debug.apk` 또는 GitHub Actions 아티팩트에서 다운로드한 APK를 스마트폰으로 전송해 설치하거나, PC USB 디버깅 연결 후 아래 명령으로 설치합니다:
   ```bash
   adb install -r dist/KingdomOfSteel-arm64-debug.apk
   ```
3. Google Play Console 정식 배포 시에는 무서명 `dist/KingdomOfSteel-release-unsigned.aab`를 사용자 보유 공식 업로드 키스토어로 외부 서명(`jarsigner` 또는 Play App Signing)하여 업로드합니다.
