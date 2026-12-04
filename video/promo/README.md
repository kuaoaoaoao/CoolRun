# CoolRun 宣传片

30 秒中文宣传片。用 Remotion 排镜头和字幕，用原生 SwiftUI 组件渲染界面。画面中的系统指标、报价、备忘录和剪贴板均为示例。配乐由 `score.py` 在本地合成。

## 预览和导出

在本目录安装锁定版本的依赖，然后打开 Studio。选择 `CoolRunPromo` 即可逐帧预览。

```sh
npm ci
npm run studio
npm run render -- out/CoolRun-promo.mp4 --codec=h264 --crf=18
npm run render:vertical -- out/CoolRun-promo-vertical.mp4 --codec=h264 --crf=18
```

当前成片为 1920 × 1080、30 fps、H.264 + AAC；竖屏版为 1080 × 1920，用于小红书 / 抖音 / 视频号。镜头顺序和字幕在 `src/index.tsx`，截图和配乐在 `public/`。

## 更新素材

推荐用测试宿主重新渲染，输出 3x（1080px 宽）截图：

```sh
touch /tmp/coolrun-capture-promo
xcodebuild -project CoolRun.xcodeproj -scheme CoolRun -destination 'platform=macOS' \
  -only-testing:CoolRunTests/PromoCaptureTests test
rm /tmp/coolrun-capture-promo
```

`CoolRunTests/PromoCaptureTests.swift` 默认跳过，只有标记文件存在时才覆盖素材。备忘录和剪贴板使用专用示例存储。片中的监控镜头裁到运行时间一行。

`Capture.swift` 是早期的独立生成器，链接启用测试访问权限的 CoolRun macOS Debug 产物。将生成器放进有独立应用标识的 `.app`，从项目根目录执行后会更新 `video/promo/public` 中的 PNG。

从项目根目录重新生成音乐。

```sh
python3 video/promo/score.py /tmp/coolrun-promo-score.wav
ffmpeg -i /tmp/coolrun-promo-score.wav -c:a aac -b:a 192k video/promo/public/music.m4a
```
