import React from "react";
import {
  AbsoluteFill,
  Easing,
  Img,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";

export const FONT_SANS =
  '"PingFang SC", "SF Pro Display", "Hiragino Sans GB", -apple-system, sans-serif';
export const FONT_MONO = '"SF Mono", "Menlo", monospace';

export const COLORS = {
  bg: "#070b14",
  light: "#f6f7fb",
  muted: "#a8b3c7",
  subtle: "#6f7d95",
  gold: "#f2c46d",
  goldGlow: "rgba(242, 196, 109, 0.32)",
  emerald: "#34d399",
  sky: "#60a5fa",
  violet: "#a78bfa",
  rose: "#f87171",
  glassBg: "rgba(255, 255, 255, 0.08)",
  glassBorder: "rgba(255, 255, 255, 0.16)",
  darkGlass: "rgba(15, 21, 36, 0.78)",
};

export const EASE_OUT = Easing.bezier(0.16, 1, 0.3, 1);
export const CLAMP = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;

export const fadeIn = (frame: number, start = 0, duration = 16) =>
  interpolate(frame, [start, start + duration], [0, 1], { ...CLAMP, easing: EASE_OUT });

export const fadeOut = (frame: number, start: number, duration = 14) =>
  interpolate(frame, [start, start + duration], [1, 0], { ...CLAMP, easing: EASE_OUT });

export const useSpringProgress = (delay = 0, damping = 16, stiffness = 120) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  return spring({
    frame: Math.max(0, frame - delay),
    fps,
    config: { damping, stiffness, mass: 0.9 },
  });
};

export type AccentMood = "emerald" | "gold" | "sky" | "violet" | "mixed";

const MOOD_COLORS: Record<AccentMood, [string, string]> = {
  emerald: ["rgba(45, 212, 191, 0.24)", "rgba(59, 130, 246, 0.18)"],
  gold: ["rgba(245, 185, 86, 0.26)", "rgba(234, 88, 12, 0.14)"],
  sky: ["rgba(96, 165, 250, 0.24)", "rgba(129, 140, 248, 0.18)"],
  violet: ["rgba(167, 139, 250, 0.26)", "rgba(56, 189, 248, 0.16)"],
  mixed: ["rgba(242, 196, 109, 0.22)", "rgba(52, 211, 153, 0.18)"],
};

/** 流动午夜极光背景 + 细腻光网格 */
export const AuroraBackdrop: React.FC<{ mood?: AccentMood; vertical?: boolean }> = ({
  mood = "mixed",
  vertical = false,
}) => {
  const frame = useCurrentFrame();
  const [c1, c2] = MOOD_COLORS[mood];
  const driftX = Math.sin(frame / 75) * 45;
  const driftY = Math.cos(frame / 90) * 32;

  return (
    <AbsoluteFill
      style={{
        background:
          "radial-gradient(ellipse at 50% 0%, #131d33 0%, #090e1a 52%, #050811 100%)",
        fontFamily: FONT_SANS,
        color: COLORS.light,
        overflow: "hidden",
        WebkitFontSmoothing: "antialiased",
      }}
    >
      {/* 主极光团 */}
      <div
        style={{
          position: "absolute",
          width: vertical ? 960 : 1280,
          height: vertical ? 960 : 980,
          borderRadius: "50%",
          right: vertical ? -260 : -220,
          top: vertical ? 420 : -160,
          transform: `translate(${driftX}px, ${driftY}px)`,
          background: `radial-gradient(circle, ${c1} 0%, transparent 66%)`,
          filter: "blur(24px)",
        }}
      />
      {/* 辅极光团 */}
      <div
        style={{
          position: "absolute",
          width: vertical ? 820 : 1040,
          height: vertical ? 820 : 840,
          borderRadius: "50%",
          left: vertical ? -280 : -240,
          bottom: vertical ? 140 : -260,
          transform: `translate(${-driftX * 0.7}px, ${-driftY * 0.8}px)`,
          background: `radial-gradient(circle, ${c2} 0%, transparent 68%)`,
          filter: "blur(30px)",
        }}
      />
      {/* 细腻科技微网格 */}
      <div
        style={{
          position: "absolute",
          inset: 0,
          backgroundImage:
            "linear-gradient(rgba(255,255,255,0.025) 1px, transparent 1px), linear-gradient(90deg, rgba(255,255,255,0.025) 1px, transparent 1px)",
          backgroundSize: "64px 64px",
          maskImage:
            "radial-gradient(ellipse at 65% 45%, rgba(0,0,0,0.85) 0%, transparent 72%)",
          WebkitMaskImage:
            "radial-gradient(ellipse at 65% 45%, rgba(0,0,0,0.85) 0%, transparent 72%)",
        }}
      />
      {/* 装饰同心环 */}
      <div
        style={{
          position: "absolute",
          width: vertical ? 860 : 980,
          height: vertical ? 860 : 980,
          right: vertical ? -140 : -90,
          top: vertical ? 580 : 60,
          borderRadius: "50%",
          border: "1px solid rgba(255,255,255,0.045)",
          boxShadow: "0 0 0 110px rgba(255,255,255,0.018)",
        }}
      />
    </AbsoluteFill>
  );
};

/** 真实感 macOS 顶部菜单栏 */
export const MacMenuBar: React.FC<{
  statusText: string;
  statusAccent?: string;
  highlightCoolRun?: boolean;
  vertical?: boolean;
  slideY?: number;
}> = ({
  statusText,
  statusAccent = COLORS.gold,
  highlightCoolRun = true,
  vertical = false,
  slideY = 0,
}) => {
  const frame = useCurrentFrame();
  const coinPulse = 1 + Math.sin(frame / 9) * 0.05;

  return (
    <div
      style={{
        position: "absolute",
        top: 0,
        left: 0,
        right: 0,
        height: vertical ? 64 : 46,
        padding: vertical ? "0 28px" : "0 26px",
        background: "rgba(18, 24, 38, 0.72)",
        backdropFilter: "blur(24px)",
        WebkitBackdropFilter: "blur(24px)",
        borderBottom: "1px solid rgba(255, 255, 255, 0.10)",
        display: "flex",
        alignItems: "center",
        justifyContent: "space-between",
        boxSizing: "border-box",
        transform: `translateY(${slideY}px)`,
        zIndex: 40,
      }}
    >
      {/* 左侧 macOS 菜单 */}
      <div
        style={{
          display: "flex",
          alignItems: "center",
          gap: vertical ? 20 : 24,
          fontSize: vertical ? 21 : 16,
          color: "rgba(255,255,255,0.88)",
        }}
      >
        <span style={{ fontSize: vertical ? 24 : 18, fontWeight: 700 }}></span>
        <span style={{ fontWeight: 650 }}>CoolRun</span>
        {!vertical && (
          <>
            <span style={{ opacity: 0.65 }}>文件</span>
            <span style={{ opacity: 0.65 }}>视图</span>
            <span style={{ opacity: 0.65 }}>窗口</span>
          </>
        )}
      </div>

      {/* 右侧状态栏 */}
      <div
        style={{
          display: "flex",
          alignItems: "center",
          gap: vertical ? 16 : 18,
          fontSize: vertical ? 20 : 15,
          fontVariantNumeric: "tabular-nums",
        }}
      >
        {/* CoolRun 状态项高亮胶囊 */}
        <div
          style={{
            display: "flex",
            alignItems: "center",
            gap: 9,
            padding: vertical ? "6px 14px" : "4px 12px",
            borderRadius: 9,
            background: highlightCoolRun
              ? "rgba(242, 196, 109, 0.16)"
              : "rgba(255,255,255,0.06)",
            border: highlightCoolRun
              ? "1px solid rgba(242, 196, 109, 0.45)"
              : "1px solid transparent",
            boxShadow: highlightCoolRun ? "0 0 22px rgba(242, 196, 109, 0.22)" : "none",
          }}
        >
          <Img
            src={staticFile("icon.png")}
            style={{
              width: vertical ? 26 : 21,
              height: vertical ? 26 : 21,
              borderRadius: 6,
              transform: `scale(${coinPulse})`,
            }}
          />
          <span style={{ color: statusAccent, fontWeight: 650, letterSpacing: -0.2 }}>
            {statusText}
          </span>
        </div>

        {/* 模拟系统图标 + 时间 */}
        {!vertical && (
          <div style={{ display: "flex", alignItems: "center", gap: 14, color: "rgba(255,255,255,0.78)" }}>
            <span>88%</span>
            <span>Wi-Fi</span>
            <span>周三 14:20</span>
          </div>
        )}
        {vertical && <span style={{ color: "rgba(255,255,255,0.78)" }}>14:20</span>}
      </div>
    </div>
  );
};

/** 带有微 3D 透视与弹窗箭头的原生面板卡片 */
export const PopoverCard: React.FC<{
  file: string;
  width: number;
  maxHeight?: number;
  style?: React.CSSProperties;
  showArrow?: boolean;
  arrowRight?: number;
  shimmerAt?: number;
}> = ({
  file,
  width,
  maxHeight,
  style,
  showArrow = true,
  arrowRight = 90,
  shimmerAt,
}) => {
  const frame = useCurrentFrame();
  const shimmerProgress =
    shimmerAt !== undefined
      ? interpolate(frame, [shimmerAt, shimmerAt + 34], [-1, 2], CLAMP)
      : -2;

  return (
    <div style={{ position: "relative", width, ...style }}>
      {showArrow && (
        <div
          style={{
            position: "absolute",
            width: 18,
            height: 18,
            right: arrowRight,
            top: -8,
            transform: "rotate(45deg)",
            borderRadius: 3,
            background: "#f4f5f8",
            borderLeft: "1px solid rgba(255,255,255,0.7)",
            borderTop: "1px solid rgba(255,255,255,0.7)",
            zIndex: 1,
          }}
        />
      )}
      <div
        style={{
          position: "relative",
          width: "100%",
          maxHeight,
          overflow: "hidden",
          borderRadius: 22,
          border: "1px solid rgba(255, 255, 255, 0.34)",
          boxShadow:
            "0 36px 96px rgba(0, 0, 0, 0.55), 0 0 0 1px rgba(0,0,0,0.22), inset 0 1px 0 rgba(255,255,255,0.65)",
          background: "#f4f5f8",
          zIndex: 2,
        }}
      >
        <Img
          src={staticFile(file)}
          style={{ display: "block", width: "100%", height: "auto" }}
        />
        {shimmerAt !== undefined && shimmerProgress > -0.8 && shimmerProgress < 1.8 && (
          <div
            style={{
              position: "absolute",
              inset: 0,
              background:
                "linear-gradient(112deg, transparent 30%, rgba(255, 240, 198, 0.38) 50%, transparent 70%)",
              transform: `translateX(${shimmerProgress * 100}%)`,
              pointerEvents: "none",
            }}
          />
        )}
      </div>
    </div>
  );
};

/** 精致标题区 */
export const SceneCopy: React.FC<{
  eyebrow: string;
  accent?: string;
  title: string;
  subtitle: string;
  tags?: string[];
  vertical?: boolean;
}> = ({ eyebrow, accent = COLORS.gold, title, subtitle, tags, vertical = false }) => {
  const frame = useCurrentFrame();
  const p1 = fadeIn(frame, 0, 18);
  const p2 = fadeIn(frame, 6, 20);
  const p3 = fadeIn(frame, 14, 18);

  return (
    <div
      style={{
        position: "absolute",
        left: vertical ? 76 : 112,
        top: vertical ? 124 : 244,
        width: vertical ? 928 : 790,
      }}
    >
      {/* Eyebrow 胶囊 */}
      <div
        style={{
          display: "inline-flex",
          alignItems: "center",
          gap: 10,
          padding: "8px 16px",
          borderRadius: 999,
          background: "rgba(255, 255, 255, 0.06)",
          border: `1px solid ${accent}44`,
          color: accent,
          fontSize: vertical ? 24 : 20,
          fontWeight: 600,
          letterSpacing: 1.2,
          opacity: p1,
          transform: `translateY(${14 * (1 - p1)}px)`,
        }}
      >
        <span
          style={{
            width: 8,
            height: 8,
            borderRadius: "50%",
            background: accent,
            boxShadow: `0 0 12px ${accent}`,
          }}
        />
        {eyebrow}
      </div>

      {/* 主标题 */}
      <div
        style={{
          marginTop: vertical ? 22 : 26,
          fontSize: vertical ? 78 : 82,
          fontWeight: 700,
          lineHeight: 1.14,
          letterSpacing: -2.5,
          whiteSpace: "pre-line",
          opacity: p2,
          transform: `translateY(${22 * (1 - p2)}px)`,
          background: "linear-gradient(180deg, #ffffff 30%, #cbd5e1 100%)",
          WebkitBackgroundClip: "text",
          WebkitTextFillColor: "transparent",
        }}
      >
        {title}
      </div>

      {/* 副标题 */}
      <div
        style={{
          marginTop: vertical ? 18 : 24,
          fontSize: vertical ? 31 : 30,
          lineHeight: 1.48,
          color: COLORS.muted,
          opacity: p3,
          transform: `translateY(${16 * (1 - p3)}px)`,
        }}
      >
        {subtitle}
      </div>

      {/* 轻量特性标签 */}
      {tags && tags.length > 0 && (
        <div
          style={{
            display: "flex",
            flexWrap: "wrap",
            gap: 12,
            marginTop: vertical ? 22 : 30,
            opacity: fadeIn(frame, 20, 18),
          }}
        >
          {tags.map((t) => (
            <span
              key={t}
              style={{
                padding: vertical ? "8px 16px" : "7px 14px",
                borderRadius: 10,
                background: "rgba(255,255,255,0.06)",
                border: "1px solid rgba(255,255,255,0.12)",
                fontSize: vertical ? 22 : 19,
                color: "#dbe4f3",
                fontWeight: 500,
              }}
            >
              {t}
            </span>
          ))}
        </div>
      )}
    </div>
  );
};

/** 模拟鼠标指针 */
export type Point = { x: number; y: number };

export const PointerCursor: React.FC<{
  path: Point[];
  start: number;
  duration?: number;
}> = ({ path, start, duration = 26 }) => {
  const frame = useCurrentFrame();
  const t = interpolate(frame, [start, start + duration], [0, 1], {
    ...CLAMP,
    easing: EASE_OUT,
  });
  const seg = t * (path.length - 1);
  const idx = Math.min(Math.floor(seg), path.length - 2);
  const local = seg - idx;
  const x = path[idx].x + (path[idx + 1].x - path[idx].x) * local;
  const y = path[idx].y + (path[idx + 1].y - path[idx].y) * local;
  const op = Math.min(
    interpolate(frame, [start, start + 6], [0, 1], CLAMP),
    interpolate(frame, [start + duration + 10, start + duration + 20], [1, 0], CLAMP)
  );
  if (frame < start || op <= 0) return null;

  return (
    <svg
      width="32"
      height="36"
      viewBox="0 0 32 36"
      style={{
        position: "absolute",
        left: x,
        top: y,
        opacity: op,
        zIndex: 60,
        filter: "drop-shadow(0 4px 10px rgba(0,0,0,0.45))",
      }}
    >
      <path
        d="M4 2 L4 27 L10.8 21.2 L15.6 32 L20.2 29.9 L15.4 19.3 L23.8 19.3 Z"
        fill="#ffffff"
        stroke="#0f172a"
        strokeWidth="1.8"
        strokeLinejoin="round"
      />
    </svg>
  );
};

/** 点击金色光波 */
export const ClickRipple: React.FC<{ at: number; x: number; y: number; color?: string }> = ({
  at,
  x,
  y,
  color = COLORS.gold,
}) => {
  const frame = useCurrentFrame();
  const p = fadeIn(frame, at, 22);
  if (frame < at || p >= 1) return null;
  return (
    <div
      style={{
        position: "absolute",
        left: x - 22,
        top: y - 22,
        width: 44,
        height: 44,
        borderRadius: "50%",
        transform: `scale(${0.55 + p * 1.45})`,
        border: `3px solid ${color}`,
        opacity: (1 - p) * 0.95,
        boxShadow: `0 0 22px ${color}`,
        zIndex: 55,
      }}
    />
  );
};

/** 浮层提示气泡 */
export const FloatingToast: React.FC<{
  at: number;
  x: number;
  y: number;
  text: string;
  accent?: string;
}> = ({ at, x, y, text, accent = COLORS.emerald }) => {
  const frame = useCurrentFrame();
  const enter = fadeIn(frame, at, 10);
  const exit = fadeOut(frame, at + 42, 12);
  if (frame < at) return null;
  return (
    <div
      style={{
        position: "absolute",
        left: x,
        top: y,
        opacity: Math.min(enter, exit),
        transform: `translateY(${10 * (1 - enter)}px)`,
        padding: "10px 18px",
        borderRadius: 12,
        background: "rgba(15, 23, 42, 0.92)",
        border: `1px solid ${accent}66`,
        color: "#f8fafc",
        fontSize: 20,
        fontWeight: 600,
        display: "flex",
        alignItems: "center",
        gap: 8,
        boxShadow: "0 14px 36px rgba(0,0,0,0.45)",
        whiteSpace: "nowrap",
        zIndex: 65,
      }}
    >
      <span style={{ color: accent }}>✓</span>
      {text}
    </div>
  );
};

/** 底部进度指示条 */
export const ProgressDots: React.FC<{ step: number; total?: number; vertical?: boolean }> = ({
  step,
  total = 5,
  vertical = false,
}) => (
  <div
    style={{
      position: "absolute",
      right: vertical ? 76 : 112,
      bottom: vertical ? 64 : 52,
      display: "flex",
      gap: 10,
      alignItems: "center",
    }}
  >
    {Array.from({ length: total }, (_, i) => i + 1).map((i) => (
      <span
        key={i}
        style={{
          width: i === step ? 34 : 10,
          height: 5,
          borderRadius: 3,
          background: i === step ? COLORS.gold : "rgba(255,255,255,0.22)",
          boxShadow: i === step ? "0 0 12px rgba(242,196,109,0.5)" : "none",
        }}
      />
    ))}
  </div>
);

/** 底部原生标注 */
export const FooterNote: React.FC<{ text?: string; vertical?: boolean }> = ({
  text = "macOS 原生 SwiftUI · 数据全本地存储",
  vertical = false,
}) => (
  <div
    style={{
      position: "absolute",
      left: vertical ? 76 : 112,
      bottom: vertical ? 58 : 46,
      fontSize: vertical ? 21 : 19,
      color: COLORS.subtle,
      letterSpacing: 0.6,
    }}
  >
    {text}
  </div>
);

/** Spotlight 风格 ⌥⌘K 全局搜索浮窗 */
export const QuickSearchShowcase: React.FC<{
  width: number;
  startFrame?: number;
}> = ({ width, startFrame = 0 }) => {
  const frame = useCurrentFrame();
  const local = Math.max(0, frame - startFrame);
  const queryFull = "风扇为什么响";
  const typedLen = Math.min(
    queryFull.length,
    Math.floor(interpolate(local, [12, 42], [0, queryFull.length + 0.5], CLAMP))
  );
  const query = queryFull.slice(0, typedLen);

  const items = [
    { badge: "诊断", color: COLORS.emerald, title: "睡眠与耗电分析", sub: "检查阻止休眠进程与异常唤醒" },
    { badge: "监控", color: COLORS.sky, title: "CPU 进程排行", sub: "Safari 6.0% · 温度 52.3°C 正常" },
    { badge: "AI 助手", color: COLORS.violet, title: "问 AI：排查高负载原因", sub: "调用本机监控与诊断工具" },
  ];

  return (
    <div
      style={{
        width,
        borderRadius: 20,
        background: "rgba(18, 25, 42, 0.86)",
        backdropFilter: "blur(28px)",
        WebkitBackdropFilter: "blur(28px)",
        border: "1px solid rgba(255, 255, 255, 0.18)",
        boxShadow: "0 36px 90px rgba(0, 0, 0, 0.55), inset 0 1px 0 rgba(255,255,255,0.16)",
        overflow: "hidden",
      }}
    >
      {/* 搜索输入栏 */}
      <div
        style={{
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
          padding: "20px 24px",
          borderBottom: "1px solid rgba(255,255,255,0.09)",
        }}
      >
        <div style={{ display: "flex", alignItems: "center", gap: 14, fontSize: 24 }}>
          <span style={{ color: COLORS.sky }}>⌕</span>
          <span style={{ color: "#ffffff", fontWeight: 500 }}>
            {query || <span style={{ color: COLORS.subtle }}>搜索监控、备忘、剪切板、诊断…</span>}
            {local >= 10 && local < 55 && Math.floor(local / 8) % 2 === 0 && (
              <span style={{ color: COLORS.gold, marginLeft: 2 }}>|</span>
            )}
          </span>
        </div>
        <span
          style={{
            padding: "4px 10px",
            borderRadius: 7,
            background: "rgba(255,255,255,0.09)",
            border: "1px solid rgba(255,255,255,0.15)",
            fontSize: 16,
            color: COLORS.muted,
            fontFamily: FONT_MONO,
          }}
        >
          ⌥⌘K
        </span>
      </div>

      {/* 结果列表 */}
      <div style={{ padding: "12px 14px", display: "flex", flexDirection: "column", gap: 8 }}>
        {items.map((item, idx) => {
          const op = fadeIn(local, 28 + idx * 7, 12);
          const selected = idx === 2 && local > 52;
          return (
            <div
              key={item.title}
              style={{
                opacity: op,
                transform: `translateY(${10 * (1 - op)}px)`,
                padding: "14px 16px",
                borderRadius: 13,
                background: selected ? "rgba(167, 139, 250, 0.2)" : "rgba(255,255,255,0.03)",
                border: selected
                  ? "1px solid rgba(167, 139, 250, 0.5)"
                  : "1px solid transparent",
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
              }}
            >
              <div>
                <div style={{ fontSize: 21, fontWeight: 600, color: "#f8fafc" }}>{item.title}</div>
                <div style={{ fontSize: 16, color: COLORS.muted, marginTop: 4 }}>{item.sub}</div>
              </div>
              <span
                style={{
                  fontSize: 15,
                  fontWeight: 600,
                  color: item.color,
                  background: `${item.color}1e`,
                  padding: "4px 10px",
                  borderRadius: 8,
                }}
              >
                {item.badge}
              </span>
            </div>
          );
        })}
      </div>
    </div>
  );
};

/** AI 助手对话 + 工具调用 + 鲸鱼桌宠彩蛋卡片 */
export const AIAssistantShowcase: React.FC<{
  width: number;
  startFrame?: number;
}> = ({ width, startFrame = 0 }) => {
  const frame = useCurrentFrame();
  const local = Math.max(0, frame - startFrame);

  const chip1 = fadeIn(local, 10, 12);
  const chip2 = fadeIn(local, 22, 12);
  const reply = fadeIn(local, 36, 16);
  const petEnter = fadeIn(local, 50, 16);

  return (
    <div style={{ position: "relative", width }}>
      <div
        style={{
          borderRadius: 22,
          background: "rgba(17, 23, 39, 0.88)",
          backdropFilter: "blur(28px)",
          WebkitBackdropFilter: "blur(28px)",
          border: "1px solid rgba(167, 139, 250, 0.32)",
          boxShadow: "0 36px 90px rgba(0, 0, 0, 0.55)",
          padding: 24,
          display: "flex",
          flexDirection: "column",
          gap: 16,
        }}
      >
        {/* 头部 */}
        <div
          style={{
            display: "flex",
            alignItems: "center",
            justifyContent: "space-between",
            borderBottom: "1px solid rgba(255,255,255,0.08)",
            paddingBottom: 14,
          }}
        >
          <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
            <span
              style={{
                width: 10,
                height: 10,
                borderRadius: "50%",
                background: COLORS.emerald,
                boxShadow: `0 0 10px ${COLORS.emerald}`,
              }}
            />
            <span style={{ fontSize: 21, fontWeight: 650, color: "#f8fafc" }}>AI 助手 · 本机工具已授权</span>
          </div>
          <span style={{ fontSize: 16, color: COLORS.violet }}>Claude / OpenAI / Ollama</span>
        </div>

        {/* 用户提问 */}
        <div
          style={{
            alignSelf: "flex-end",
            background: "linear-gradient(135deg, #3b82f6, #6366f1)",
            padding: "12px 18px",
            borderRadius: "16px 16px 4px 16px",
            fontSize: 20,
            fontWeight: 500,
            color: "#ffffff",
          }}
        >
          帮我看看这台 Mac 刚才为什么发烫，顺便检查 Claude 网络环境
        </div>

        {/* 工具调用 Chips */}
        <div style={{ display: "flex", flexWrap: "wrap", gap: 10 }}>
          <div
            style={{
              opacity: chip1,
              transform: `translateY(${8 * (1 - chip1)}px)`,
              padding: "7px 14px",
              borderRadius: 10,
              background: "rgba(52, 211, 153, 0.14)",
              border: "1px solid rgba(52, 211, 153, 0.35)",
              color: COLORS.emerald,
              fontSize: 16,
              fontWeight: 600,
            }}
          >
            ⚡ 已读取 CPU / 温度传感器
          </div>
          <div
            style={{
              opacity: chip2,
              transform: `translateY(${8 * (1 - chip2)}px)`,
              padding: "7px 14px",
              borderRadius: 10,
              background: "rgba(96, 165, 250, 0.14)",
              border: "1px solid rgba(96, 165, 250, 0.35)",
              color: COLORS.sky,
              fontSize: 16,
              fontWeight: 600,
            }}
          >
            ⚡ 已完成 Claude 环境体检 (96分)
          </div>
        </div>

        {/* AI 回答 */}
        <div
          style={{
            opacity: reply,
            transform: `translateY(${12 * (1 - reply)}px)`,
            background: "rgba(255,255,255,0.06)",
            border: "1px solid rgba(255,255,255,0.1)",
            borderRadius: 16,
            padding: "16px 18px",
            fontSize: 19,
            lineHeight: 1.55,
            color: "#e2e8f0",
          }}
        >
          <div>
            • <strong style={{ color: "#fff" }}>CPU 已回落至 24%</strong>，温度 52.3°C 正常，无异常睡眠阻止。
          </div>
          <div style={{ marginTop: 6 }}>
            • <strong style={{ color: COLORS.emerald }}>Claude 出口与 DNS 正常</strong>，官方接口响应 142ms。
          </div>
        </div>
      </div>

      {/* 右下角鲸鱼桌宠彩蛋 */}
      <div
        style={{
          position: "absolute",
          right: -18,
          bottom: -58,
          display: "flex",
          alignItems: "center",
          gap: 12,
          opacity: petEnter,
          transform: `translateY(${18 * (1 - petEnter)}px) scale(${0.9 + 0.1 * petEnter})`,
        }}
      >
        <div
          style={{
            padding: "8px 14px",
            borderRadius: 14,
            background: "rgba(255,255,255,0.95)",
            color: "#0f172a",
            fontSize: 17,
            fontWeight: 650,
            boxShadow: "0 12px 28px rgba(0,0,0,0.35)",
          }}
        >
          风扇安静啦 ✨
        </div>
        <div
          style={{
            width: 82,
            height: 82,
            borderRadius: "50%",
            overflow: "hidden",
            border: "2.5px solid rgba(242, 196, 109, 0.8)",
            boxShadow: "0 12px 30px rgba(0,0,0,0.45)",
            background: "#eef2f7",
          }}
        >
          <Img
            src={staticFile("pet-whale.png")}
            style={{ width: "100%", height: "100%", objectFit: "cover", transform: "scale(1.08)" }}
          />
        </div>
      </div>
    </div>
  );
};

/** 9 大模块 Bento 墙 */
export const MODULE_GRID = [
  { name: "系统监控", desc: "CPU / 内存 / 温度", icon: "📊", defaultOn: true, color: COLORS.emerald },
  { name: "实时金价", desc: "走势 / 指标 / 持仓", icon: "📈", defaultOn: true, color: COLORS.gold },
  { name: "备忘录", desc: "分组 / 搜索 / 置顶", icon: "📝", defaultOn: true, color: COLORS.sky },
  { name: "剪切板", desc: "200 条历史 / ⌃⌘1 直贴", icon: "📋", defaultOn: true, color: COLORS.sky },
  { name: "今天总览", desc: "紧急事项一眼汇总", icon: "☀️", defaultOn: false, color: COLORS.gold },
  { name: "日历倒数", desc: "农历 / 调休 / 生日", icon: "📅", defaultOn: false, color: COLORS.rose },
  { name: "英语学习", desc: "分级词汇 / 系统朗读", icon: "📖", defaultOn: false, color: COLORS.emerald },
  { name: "AI 助手", desc: "多模型 / 本机工具", icon: "🧠", defaultOn: false, color: COLORS.violet },
  { name: "Mac 诊断", desc: "睡眠 / 网络 / 残留清理", icon: "🩺", defaultOn: false, color: COLORS.emerald },
];
