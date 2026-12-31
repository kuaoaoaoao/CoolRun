# CoolRun Android

Kotlin + Jetpack Compose Android 版。完整方案见 [`docs/android-plan.md`](../docs/android-plan.md)。

## 结构

- `:core`：纯 Kotlin/JVM 业务核心（模型、JSON 存储、剪切板规则、金价指标/行情、英语进度、便携备份），可直接跑单元测试。
- `:app`：Android Compose 应用。

## 构建、测试与安装

```bash
cd coolrun-android
./gradlew :core:test
./gradlew :app:assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk
adb shell am start -n com.coolrun.android/.MainActivity
```

- `:core:test` 会读取仓库根目录的 `tests/fixtures/` 做跨端契约校验。
- Android 构建需要 Android SDK（`ANDROID_HOME` 或 `local.properties`，`compileSdk = 35`）以及 **JDK 17 或 21**（Gradle 8.11.1 暂不支持 JDK 25）。如果默认 `java` 版本不符，可在命令前指定 `JAVA_HOME`。
- 若 `adb` 不在 `PATH`，可使用 `$HOME/Library/Android/sdk/platform-tools/adb`。
