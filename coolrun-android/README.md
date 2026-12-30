# CoolRun Android

Kotlin + Jetpack Compose Android 版。完整方案见 [`docs/android-plan.md`](../docs/android-plan.md)。

## 结构

- `:core`：纯 Kotlin/JVM 业务核心（模型、JSON 存储、剪切板规则、金价指标/行情、英语进度、便携备份），可直接跑单元测试。
- `:app`：Android Compose 应用。

## 构建与测试

```bash
cd coolrun-android
./gradlew :core:test
./gradlew :app:assembleDebug
```

`:core:test` 会读取仓库根目录的 `tests/fixtures/` 做跨端契约校验。Android 构建需要 Android SDK（`ANDROID_HOME` 或 `local.properties`）。
