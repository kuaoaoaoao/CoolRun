import React from "react";
import {
  AbsoluteFill,
  Composition,
  Img,
  Series,
  interpolate,
  registerRoot,
  staticFile,
  useCurrentFrame,
} from "remotion";
import { Audio } from "@remotion/media";
import {
  AIAssistantShowcase,
  AuroraBackdrop,
  CLAMP,
  COLORS,
  ClickRipple,
  EASE_OUT,
  FONT_SANS,
  FloatingToast,
  FooterNote,
  MODULE_GRID,
  MacMenuBar,
  PointerCursor,
  PopoverCard,
  ProgressDots,
  QuickSearchShowcase,
  SceneCopy,
  fadeIn,
  fadeOut,
  useSpringProgress,
} from "./shared";

// ============================================================================
// Scene 1: Opening Hook (0 - 4.0s / 120 frames)
// ============================================================================

const OpeningScene: React.FC<{ vertical?: boolean }> = ({ vertical = false }) => {
  const frame = useCurrentFrame();
  const barSlide = interpolate(frame, [0, 22], [-70, 0], { ...CLAMP, easing: EASE_OUT });
  const t1 = fadeIn(frame, 8, 18);
  const t2 = fadeIn(frame, 18, 20);
  const sub = fadeIn(frame, 30, 18);
  const fanSpring = useSpringProgress(34, 15, 110);
  const sceneExit = fadeOut(frame, 108, 12);

  // 菜单栏轮播状态
  const statusItems = [
    { text: "¥913.24/g  +0.80%", color: COLORS.gold },
    { text: "CPU 24% · 52°C", color: COLORS.emerald },
    { text: "↓709 KB/s · 剪贴板 4", color: COLORS.sky },
  ];
  const statusIdx = Math.min(2, Math.floor(frame / 36));
  const currentStatus = statusItems[statusIdx];

  const cards = [
    { file: "notes.png", rot: -9, dx: -110, dy: 34, scale: 0.86, z: 1 },
    { file: "clipboard.png", rot: -4, dx: -52, dy: 16, scale: 0.92, z: 2 },
    { file: "gold.png", rot: 4, dx: 54, dy: 18, scale: 0.93, z: 3 },
    { file: "monitor.png", rot: 0, dx: 0, dy: 0, scale: 1.0, z: 4 },
  ];

  return (
    <AbsoluteFill style={{ opacity: sceneExit }}>
      <AuroraBackdrop mood="mixed" vertical={vertical} />
      <MacMenuBar
        statusText={currentStatus.text}
        statusAccent={currentStatus.color}
        vertical={vertical}
        slideY={barSlide}
      />

      {/* 品牌与开场大字 */}
      <div
        style={{
          position: "absolute",
          left: vertical ? 76 : 112,
          top: vertical ? 148 : 240,
          width: vertical ? 928 : 820,
        }}
      >
        <div
          style={{
            display: "inline-flex",
            alignItems: "center",
            gap: 14,
            marginBottom: vertical ? 24 : 30,
            opacity: t1,
          }}
        >
          <Img
            src={staticFile("icon.png")}
            style={{
              width: vertical ? 54 : 52,
              height: vertical ? 54 : 52,
              borderRadius: 13,
              boxShadow: "0 10px 30px rgba(242,196,109,0.28)",
            }}
          />
          <span style={{ fontSize: vertical ? 32 : 30, fontWeight: 700, letterSpacing: -0.6, color: COLORS.light }}>
            CoolRun
          </span>
          <span
            style={{
              padding: "4px 12px",
              borderRadius: 999,
              background: "rgba(255,255,255,0.08)",
              border: "1px solid rgba(255,255,255,0.14)",
              fontSize: vertical ? 20 : 17,
              color: COLORS.muted,
            }}
          >
            for macOS
          </span>
        </div>

        <div
          style={{
            fontSize: vertical ? 92 : 98,
            fontWeight: 750,
            lineHeight: 1.12,
            letterSpacing: -3.5,
            color: COLORS.light,
            opacity: t1,
            transform: `translateY(${24 * (1 - t1)}px)`,
          }}
        >
          不用切窗口，
        </div>
        <div
          style={{
            fontSize: vertical ? 92 : 98,
            fontWeight: 750,
            lineHeight: 1.12,
            letterSpacing: -3.5,
            marginTop: 6,
            background: "linear-gradient(95deg, #f8d994 0%, #f2b758 55%, #34d399 100%)",
            WebkitBackgroundClip: "text",
            WebkitTextFillColor: "transparent",
            opacity: t2,
            transform: `translateY(${28 * (1 - t2)}px)`,
          }}
        >
          抬眼就在菜单栏。
        </div>
        <div
          style={{
            marginTop: vertical ? 24 : 28,
            fontSize: vertical ? 32 : 31,
            color: COLORS.muted,
            lineHeight: 1.45,
            opacity: sub,
            transform: `translateY(${16 * (1 - sub)}px)`,
          }}
        >
          监控、金价、剪贴板、备忘录、AI 与诊断，轻驻右上角。
        </div>
      </div>

      {/* 3D 扇形层叠面板呼出 */}
      <div
        style={{
          position: "absolute",
          left: vertical ? 160 : 1080,
          top: vertical ? 690 : 155,
          width: vertical ? 760 : 610,
          height: vertical ? 900 : 720,
          perspective: 1600,
        }}
      >
        {cards.map((c, idx) => {
          const spread = fanSpring;
          const floatY = Math.sin((frame + idx * 14) / 20) * 6;
          return (
            <div
              key={c.file}
              style={{
                position: "absolute",
                inset: 0,
                zIndex: c.z,
                opacity: interpolate(spread, [0, 0.35], [0, 1], CLAMP),
                transform: `translate3d(${c.dx * spread}px, ${
                  c.dy * spread + (1 - spread) * 90 + floatY
                }px, 0) rotate(${c.rot * spread}deg) scale(${c.scale * (0.9 + 0.1 * spread)})`,
              }}
            >
              <PopoverCard
                file={c.file}
                width={vertical ? 760 : 610}
                maxHeight={vertical ? 820 : 650}
                showArrow={idx === 3}
                arrowRight={vertical ? 360 : 88}
              />
            </div>
          );
        })}
      </div>

      {/* 点击菜单栏脉冲 */}
      <ClickRipple at={30} x={vertical ? 800 : 1580} y={vertical ? 32 : 23} />
      <FooterNote vertical={vertical} />
    </AbsoluteFill>
  );
};

// ============================================================================
// Scene 2: System Monitor (4.0 - 9.5s / 165 frames)
// ============================================================================

const MonitorScene: React.FC<{ vertical?: boolean }> = ({ vertical = false }) => {
  const frame = useCurrentFrame();
  const enter = useSpringProgress(2, 16, 115);
  const exit = fadeOut(frame, 153, 12);
  const expanded = frame >= 78;
  const expandSpring = useSpringProgress(78, 16, 130);
  const tiltY = interpolate(frame, [0, 165], [-5, 2], CLAMP);

  const panelW = vertical ? 880 : 640;
  const panelLeft = vertical ? 100 : 1075;
  const panelTop = vertical ? 640 : 92;

  return (
    <AbsoluteFill style={{ opacity: exit }}>
      <AuroraBackdrop mood="emerald" vertical={vertical} />
      <MacMenuBar
        statusText={expanded ? "内存 56.2% · 27 / 48 GB" : "CPU 24.0% · 52.3°C"}
        statusAccent={COLORS.emerald}
        vertical={vertical}
      />

      <SceneCopy
        eyebrow="系统监控"
        accent={COLORS.emerald}
        title={"CPU、内存、温度\n一眼看懂"}
        subtitle="点开任意指标即可展开历史曲线与进程排行，不占 Dock。"
        tags={["SMC 温度传感器", "实时网速", "进程排行", "7 天本地趋势"]}
        vertical={vertical}
      />

      <div
        style={{
          position: "absolute",
          left: panelLeft,
          top: panelTop,
          perspective: 1700,
          opacity: enter,
          transform: `translateY(${(1 - enter) * 44}px)`,
        }}
      >
        <div
          style={{
            transform: `rotateY(${vertical ? 0 : tiltY}deg) scale(${
              expanded ? 0.99 + 0.015 * expandSpring : 1
            })`,
            transformOrigin: "50% 25%",
          }}
        >
          <PopoverCard
            file={expanded ? "monitor-detail.png" : "monitor.png"}
            width={panelW}
            maxHeight={vertical ? 1060 : 840}
            arrowRight={vertical ? 140 : 120}
            shimmerAt={82}
          />
        </div>
      </div>

      {/* 光标点击内存行展开 */}
      <PointerCursor
        path={
          vertical
            ? [
                { x: 960, y: 1520 },
                { x: 720, y: 1080 },
                { x: 640, y: 890 },
              ]
            : [
                { x: 1820, y: 820 },
                { x: 1580, y: 420 },
                { x: 1460, y: 274 },
              ]
        }
        start={38}
        duration={28}
      />
      <ClickRipple
        at={68}
        x={vertical ? 640 : 1460}
        y={vertical ? 890 : 274}
        color={COLORS.emerald}
      />

      <FooterNote vertical={vertical} />
      <ProgressDots step={1} vertical={vertical} />
    </AbsoluteFill>
  );
};

// ============================================================================
// Scene 3: Gold Price & Position (9.5 - 15.0s / 165 frames)
// ============================================================================

const GoldScene: React.FC<{ vertical?: boolean }> = ({ vertical = false }) => {
  const frame = useCurrentFrame();
  const enter = useSpringProgress(2, 16, 115);
  const exit = fadeOut(frame, 153, 12);
  const badgeSpring = useSpringProgress(52, 14, 120);

  // 顶部菜单栏价格微滚动画
  const priceVal = interpolate(frame, [0, 42], [911.4, 913.24], {
    ...CLAMP,
    easing: EASE_OUT,
  });

  const panelW = vertical ? 880 : 640;
  const panelLeft = vertical ? 100 : 1075;
  const panelTop = vertical ? 640 : 92;

  return (
    <AbsoluteFill style={{ opacity: exit }}>
      <AuroraBackdrop mood="gold" vertical={vertical} />
      <MacMenuBar
        statusText={`¥${priceVal.toFixed(2)}/g  +0.80%`}
        statusAccent={COLORS.gold}
        vertical={vertical}
      />

      <SceneCopy
        eyebrow="实时金价与持仓"
        accent={COLORS.gold}
        title={"抬眼看金价\n点开看人话结论"}
        subtitle="浙商积存金实时走势、技术指标与个人持仓盈亏，小白也能看懂。"
        tags={["涨红跌绿", "RSI / MACD", "持仓浮盈", "补仓与止盈参考"]}
        vertical={vertical}
      />

      <div
        style={{
          position: "absolute",
          left: panelLeft,
          top: panelTop,
          perspective: 1700,
          opacity: enter,
          transform: `translateY(${(1 - enter) * 44}px)`,
        }}
      >
        <div
          style={{
            transform: `rotateY(${vertical ? 0 : interpolate(frame, [0, 165], [4, -2], CLAMP)}deg)`,
          }}
        >
          <PopoverCard
            file="gold.png"
            width={panelW}
            maxHeight={vertical ? 980 : 800}
            arrowRight={vertical ? 140 : 120}
            shimmerAt={36}
          />
        </div>

        {/* 浮现新手结论 + 持仓小卡片 */}
        <div
          style={{
            position: "absolute",
            left: vertical ? 28 : -54,
            bottom: vertical ? -96 : -34,
            width: vertical ? 824 : 520,
            padding: "18px 22px",
            borderRadius: 18,
            background: "rgba(20, 26, 39, 0.90)",
            backdropFilter: "blur(24px)",
            WebkitBackdropFilter: "blur(24px)",
            border: "1px solid rgba(242, 196, 109, 0.42)",
            boxShadow: "0 24px 60px rgba(0, 0, 0, 0.55)",
            opacity: badgeSpring,
            transform: `translateY(${24 * (1 - badgeSpring)}px)`,
            display: "flex",
            alignItems: "center",
            justifyContent: "space-between",
            zIndex: 20,
          }}
        >
          <div>
            <div style={{ fontSize: 16, color: COLORS.gold, fontWeight: 650 }}>
              新手结论 · 个人持仓
            </div>
            <div style={{ fontSize: 21, fontWeight: 650, color: "#fff", marginTop: 4 }}>
              趋势偏强，可小额分批观察
            </div>
          </div>
          <div style={{ textAlign: "right", fontVariantNumeric: "tabular-nums" }}>
            <div style={{ fontSize: 15, color: COLORS.muted }}>持仓浮盈</div>
            <div style={{ fontSize: 24, fontWeight: 750, color: COLORS.rose, marginTop: 2 }}>
              +¥1,240
            </div>
          </div>
        </div>
      </div>

      <FooterNote vertical={vertical} />
      <ProgressDots step={2} vertical={vertical} />
    </AbsoluteFill>
  );
};

// ============================================================================
// Scene 4: Clipboard + Notes Combo (15.0 - 21.0s / 180 frames)
// ============================================================================

const ClipboardNotesScene: React.FC<{ vertical?: boolean }> = ({ vertical = false }) => {
  const frame = useCurrentFrame();
  const enter = useSpringProgress(2, 16, 115);
  const exit = fadeOut(frame, 168, 12);

  // 0..88 帧展示剪贴板，88..180 帧丝滑切到备忘录并新建一条
  const isNotes = frame >= 88;
  const noteAdded = frame >= 138;
  const switchSpring = useSpringProgress(88, 16, 120);

  const panelW = vertical ? 880 : 640;
  const panelLeft = vertical ? 100 : 1075;
  const panelTop = vertical ? 640 : 92;

  return (
    <AbsoluteFill style={{ opacity: exit }}>
      <AuroraBackdrop mood="sky" vertical={vertical} />
      <MacMenuBar
        statusText={isNotes ? "备忘录 · 3 条本地记录" : "剪切板 · ⌃⌘1~9 随时直贴"}
        statusAccent={COLORS.sky}
        vertical={vertical}
      />

      <SceneCopy
        eyebrow={isNotes ? "分组备忘录" : "剪切板历史"}
        accent={COLORS.sky}
        title={isNotes ? "临时想到的\n顺手记下" : "刚复制的\n一秒找回"}
        subtitle={
          isNotes
            ? "支持分组、置顶与即时搜索，所有文字仅存于本机。"
            : "最多保存 200 条纯文本历史，支持 ⌃⌘1~9 跨应用直接粘贴。"
        }
        tags={["全本地私密存储", "置顶常用项", "⌃⌘1~9 快速粘贴", "秒级搜索"]}
        vertical={vertical}
      />

      <div
        style={{
          position: "absolute",
          left: panelLeft,
          top: panelTop,
          perspective: 1700,
          opacity: enter,
          transform: `translateY(${(1 - enter) * 44}px)`,
        }}
      >
        <div
          style={{
            transform: isNotes
              ? `translateX(${(1 - switchSpring) * 48}px) scale(${0.96 + 0.04 * switchSpring})`
              : "none",
          }}
        >
          <PopoverCard
            file={!isNotes ? "clipboard.png" : noteAdded ? "notes-added.png" : "notes.png"}
            width={panelW}
            maxHeight={vertical ? 1060 : 840}
            arrowRight={vertical ? 140 : 120}
            shimmerAt={noteAdded ? 138 : undefined}
          />
        </div>
      </div>

      {/* 剪贴板点击复制反馈 */}
      {!isNotes && (
        <>
          <PointerCursor
            path={
              vertical
                ? [
                    { x: 960, y: 1500 },
                    { x: 650, y: 1180 },
                    { x: 540, y: 1090 },
                  ]
                : [
                    { x: 1800, y: 780 },
                    { x: 1540, y: 500 },
                    { x: 1410, y: 420 },
                  ]
            }
            start={20}
            duration={22}
          />
          <ClickRipple
            at={44}
            x={vertical ? 540 : 1410}
            y={vertical ? 1090 : 420}
            color={COLORS.sky}
          />
          <FloatingToast
            at={46}
            x={vertical ? 450 : 1380}
            y={vertical ? 1130 : 455}
            text="已复制 · ⌃⌘1 可直接粘贴"
            accent={COLORS.sky}
          />
        </>
      )}

      {/* 备忘录新建触发提示 */}
      {isNotes && (
        <>
          <ClickRipple
            at={132}
            x={vertical ? 915 : 1670}
            y={vertical ? 785 : 206}
            color={COLORS.sky}
          />
          <FloatingToast
            at={140}
            x={vertical ? 520 : 1390}
            y={vertical ? 1290 : 540}
            text="已保存「临时灵感」"
            accent={COLORS.emerald}
          />
        </>
      )}

      <FooterNote vertical={vertical} />
      <ProgressDots step={3} vertical={vertical} />
    </AbsoluteFill>
  );
};

// ============================================================================
// Scene 5: ⌥⌘K Global Search + AI Assistant + Pet (21.0 - 27.5s / 195 frames)
// ============================================================================

const SearchAIScene: React.FC<{ vertical?: boolean }> = ({ vertical = false }) => {
  const frame = useCurrentFrame();
  const exit = fadeOut(frame, 183, 12);

  // 0..86 帧 ⌥⌘K 搜索，86..195 帧 AI 助手 + 鲸鱼桌宠
  const showAI = frame >= 86;
  const searchSpring = useSpringProgress(4, 15, 120);
  const aiSpring = useSpringProgress(86, 15, 115);

  const stageW = vertical ? 920 : 720;
  const stageLeft = vertical ? 80 : 1045;
  const stageTop = vertical ? 690 : 210;

  return (
    <AbsoluteFill style={{ opacity: exit }}>
      <AuroraBackdrop mood="violet" vertical={vertical} />
      <MacMenuBar
        statusText={showAI ? "AI 助手 · Claude 环境 96分" : "⌥⌘K 全局搜索 · 直达所有模块"}
        statusAccent={COLORS.violet}
        vertical={vertical}
      />

      <SceneCopy
        eyebrow={showAI ? "AI 助手 & Mac 诊断" : "⌥⌘K 一框直达"}
        accent={COLORS.violet}
        title={showAI ? "问它一句\n直接排查本机" : "一个搜索框\n翻遍所有模块"}
        subtitle={
          showAI
            ? "授权读取系统指标、睡眠耗电与 Claude 环境体检，还有鲸鱼桌宠陪伴。"
            : "按下 ⌥⌘K，无需打开面板即可直达监控、备忘、剪贴板与诊断。"
        }
        tags={["⌥⌘K 瞬时搜索", "本机工具调用", "Claude 环境体检", "鲸鱼桌宠"]}
        vertical={vertical}
      />

      <div
        style={{
          position: "absolute",
          left: stageLeft,
          top: stageTop,
          width: stageW,
        }}
      >
        {!showAI ? (
          <div
            style={{
              opacity: searchSpring,
              transform: `translateY(${(1 - searchSpring) * 32}px) scale(${
                0.95 + 0.05 * searchSpring
              })`,
            }}
          >
            <QuickSearchShowcase width={stageW} startFrame={4} />
          </div>
        ) : (
          <div
            style={{
              opacity: aiSpring,
              transform: `translateY(${(1 - aiSpring) * 36}px) scale(${0.96 + 0.04 * aiSpring})`,
            }}
          >
            <AIAssistantShowcase width={stageW} startFrame={86} />
          </div>
        )}
      </div>

      <FooterNote vertical={vertical} />
      <ProgressDots step={4} vertical={vertical} />
    </AbsoluteFill>
  );
};

// ============================================================================
// Scene 6: 9-Module Bento Wall + Brand Closing (27.5 - 34.0s / 195 frames)
// ============================================================================

const BentoClosingScene: React.FC<{ vertical?: boolean }> = ({ vertical = false }) => {
  const frame = useCurrentFrame();
  // 0..92 帧展示 9 大模块 Bento 墙；92..195 帧聚拢成最终品牌页
  const isClosing = frame >= 92;
  const bentoFadeOut = fadeOut(frame, 80, 14);
  const closeSpring = useSpringProgress(92, 15, 100);
  const repoFade = fadeIn(frame, 118, 18);

  return (
    <AbsoluteFill>
      <AuroraBackdrop mood="mixed" vertical={vertical} />
      <MacMenuBar
        statusText="CoolRun · 9 个模块按需开启"
        statusAccent={COLORS.gold}
        vertical={vertical}
        slideY={isClosing ? interpolate(frame, [92, 114], [0, -70], CLAMP) : 0}
      />

      {/* 前半段：9 模块 Bento 墙 */}
      {!isClosing && (
        <AbsoluteFill
          style={{
            opacity: bentoFadeOut,
            alignItems: "center",
            justifyContent: "center",
            paddingTop: vertical ? 40 : 30,
          }}
        >
          <div style={{ textAlign: "center", marginBottom: vertical ? 44 : 38 }}>
            <div
              style={{
                fontSize: vertical ? 64 : 62,
                fontWeight: 750,
                letterSpacing: -2,
                color: COLORS.light,
              }}
            >
              9 个功能模块，默认只开 4 个
            </div>
            <div style={{ fontSize: vertical ? 28 : 26, color: COLORS.muted, marginTop: 12 }}>
              其余在设置中按需开关，始终保持清爽克制
            </div>
          </div>

          <div
            style={{
              display: "grid",
              gridTemplateColumns: "repeat(3, 1fr)",
              gap: vertical ? 20 : 22,
              width: vertical ? 940 : 1260,
            }}
          >
            {MODULE_GRID.map((m, idx) => {
              const itemOp = fadeIn(frame, 4 + idx * 4, 14);
              return (
                <div
                  key={m.name}
                  style={{
                    opacity: itemOp,
                    transform: `translateY(${18 * (1 - itemOp)}px) scale(${0.95 + 0.05 * itemOp})`,
                    padding: vertical ? "24px 20px" : "24px 26px",
                    borderRadius: 20,
                    background: m.defaultOn
                      ? "rgba(242, 196, 109, 0.11)"
                      : "rgba(255, 255, 255, 0.05)",
                    border: m.defaultOn
                      ? "1px solid rgba(242, 196, 109, 0.45)"
                      : "1px solid rgba(255, 255, 255, 0.10)",
                    boxShadow: m.defaultOn ? "0 14px 36px rgba(242, 196, 109, 0.12)" : "none",
                  }}
                >
                  <div
                    style={{
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "space-between",
                    }}
                  >
                    <span style={{ fontSize: vertical ? 32 : 30 }}>{m.icon}</span>
                    <span
                      style={{
                        fontSize: vertical ? 15 : 14,
                        fontWeight: 650,
                        padding: "3px 10px",
                        borderRadius: 999,
                        color: m.defaultOn ? COLORS.gold : COLORS.subtle,
                        background: m.defaultOn
                          ? "rgba(242, 196, 109, 0.18)"
                          : "rgba(255,255,255,0.06)",
                      }}
                    >
                      {m.defaultOn ? "默认开启" : "按需开启"}
                    </span>
                  </div>
                  <div
                    style={{
                      fontSize: vertical ? 26 : 25,
                      fontWeight: 700,
                      color: "#fff",
                      marginTop: 14,
                    }}
                  >
                    {m.name}
                  </div>
                  <div style={{ fontSize: vertical ? 18 : 17, color: COLORS.muted, marginTop: 6 }}>
                    {m.desc}
                  </div>
                </div>
              );
            })}
          </div>
          <ProgressDots step={5} vertical={vertical} />
        </AbsoluteFill>
      )}

      {/* 后半段：品牌大收尾 */}
      {isClosing && (
        <AbsoluteFill
          style={{
            alignItems: "center",
            justifyContent: "center",
            flexDirection: "column",
          }}
        >
          <div
            style={{
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              opacity: closeSpring,
              transform: `translateY(${(1 - closeSpring) * 32}px) scale(${
                0.92 + 0.08 * closeSpring
              })`,
            }}
          >
            <div style={{ position: "relative" }}>
              <div
                style={{
                  position: "absolute",
                  inset: -26,
                  borderRadius: 56,
                  background:
                    "radial-gradient(circle, rgba(242,196,109,0.34) 0%, transparent 70%)",
                  filter: "blur(18px)",
                }}
              />
              <Img
                src={staticFile("icon.png")}
                style={{
                  position: "relative",
                  width: vertical ? 184 : 168,
                  height: vertical ? 184 : 168,
                  borderRadius: 38,
                  boxShadow: "0 24px 70px rgba(0,0,0,0.55)",
                }}
              />
            </div>

            <div
              style={{
                marginTop: 34,
                fontSize: vertical ? 116 : 112,
                fontWeight: 800,
                letterSpacing: -4.5,
                lineHeight: 1.05,
                background: "linear-gradient(180deg, #ffffff 35%, #cbd5e1 100%)",
                WebkitBackgroundClip: "text",
                WebkitTextFillColor: "transparent",
              }}
            >
              CoolRun
            </div>

            <div
              style={{
                marginTop: 18,
                fontSize: vertical ? 42 : 40,
                fontWeight: 550,
                color: "#e2e8f0",
                letterSpacing: -0.5,
              }}
            >
              轻巧原生，却什么都有。
            </div>

            <div
              style={{
                marginTop: 22,
                display: "flex",
                gap: 14,
                fontSize: vertical ? 22 : 21,
                color: COLORS.muted,
                opacity: repoFade,
              }}
            >
              <span>macOS 15+ 原生 SwiftUI</span>
              <span>·</span>
              <span>零广告</span>
              <span>·</span>
              <span>全本地隐私</span>
            </div>

            <div
              style={{
                marginTop: 44,
                padding: "16px 32px",
                borderRadius: 16,
                background: "rgba(242, 196, 109, 0.14)",
                border: "1px solid rgba(242, 196, 109, 0.48)",
                color: COLORS.gold,
                fontSize: vertical ? 28 : 27,
                fontWeight: 650,
                letterSpacing: 0.3,
                boxShadow: "0 16px 44px rgba(242, 196, 109, 0.16)",
                opacity: repoFade,
              }}
            >
              github.com/kuaoaoaoao/CoolRun
            </div>
          </div>
        </AbsoluteFill>
      )}
    </AbsoluteFill>
  );
};

// ============================================================================
// Root Compositions (16:9 Landscape & 9:16 Vertical, 34s = 1020 frames @ 30fps)
// ============================================================================

const PromoTimeline: React.FC<{ vertical?: boolean }> = ({ vertical = false }) => (
  <AbsoluteFill style={{ fontFamily: FONT_SANS, background: COLORS.bg, color: COLORS.light }}>
    <Audio src={staticFile("music.m4a")} />
    <Series>
      <Series.Sequence durationInFrames={120} name="开场 Hook">
        <OpeningScene vertical={vertical} />
      </Series.Sequence>
      <Series.Sequence durationInFrames={165} name="系统监控">
        <MonitorScene vertical={vertical} />
      </Series.Sequence>
      <Series.Sequence durationInFrames={165} name="实时金价">
        <GoldScene vertical={vertical} />
      </Series.Sequence>
      <Series.Sequence durationInFrames={180} name="剪贴板与备忘录">
        <ClipboardNotesScene vertical={vertical} />
      </Series.Sequence>
      <Series.Sequence durationInFrames={195} name="全局搜索与AI诊断">
        <SearchAIScene vertical={vertical} />
      </Series.Sequence>
      <Series.Sequence durationInFrames={195} name="九大模块与收尾">
        <BentoClosingScene vertical={vertical} />
      </Series.Sequence>
    </Series>
  </AbsoluteFill>
);

const CoolRunPromo: React.FC = () => <PromoTimeline vertical={false} />;
const CoolRunPromoVertical: React.FC = () => <PromoTimeline vertical={true} />;

registerRoot(() => (
  <>
    <Composition
      id="CoolRunPromo"
      component={CoolRunPromo}
      durationInFrames={1020}
      fps={30}
      width={1920}
      height={1080}
    />
    <Composition
      id="CoolRunPromoVertical"
      component={CoolRunPromoVertical}
      durationInFrames={1020}
      fps={30}
      width={1080}
      height={1920}
    />
  </>
));
