import React from "react";
import {
  AbsoluteFill, Composition, Easing, Img, Interactive, Series, interpolate,
  registerRoot, staticFile, useCurrentFrame,
} from "remotion";
import { Audio } from "@remotion/media";

const font = '"PingFang SC", "Hiragino Sans GB", "Helvetica Neue", sans-serif';
const light = "#f4f0e2";
const gold = "#edc886";
const quiet = "#c0cfc2";
const ease = Easing.bezier(0.18, 0.77, 0.24, 1);
const clamped = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;

const inAt = (frame: number, start = 0, duration = 16) =>
  interpolate(frame, [start, start + duration], [0, 1], { ...clamped, easing: ease });

const backdrop: React.CSSProperties = {
  background: "radial-gradient(ellipse at 76% 44%, #305144 0%, #16372f 27%, #0e241e 56%, #081914 100%)",
  color: light,
  fontFamily: font,
  overflow: "hidden",
  WebkitFontSmoothing: "antialiased",
};

const Atmosphere = () => {
  const frame = useCurrentFrame();
  return (
    <AbsoluteFill style={backdrop}>
      <div style={{
        position: "absolute", width: 1110, height: 1110, borderRadius: "50%",
        right: -282, top: -255, transform: `translateX(${28 * Math.sin(frame / 220)}px)`,
        background: "radial-gradient(circle, #bc8a4720 7%, #b8a1650a 42%, transparent 69%)",
      }} />
      <div style={{
        position: "absolute", width: 945, height: 945, left: 1000, top: 73,
        borderRadius: "50%", border: "1px solid #f4d49b16",
        boxShadow: "0 0 0 116px #f4d49b07, 0 0 0 228px #f4d49b05",
      }} />
      <div style={{
        position: "absolute", width: 1770, height: 1, left: 75, top: 985,
        background: "linear-gradient(90deg, #e6d2a932, #e6d2a90a)",
      }} />
    </AbsoluteFill>
  );
};

const Brand = () => (
  <div style={{ position: "absolute", top: 72, left: 126, display: "flex", alignItems: "center", gap: 14 }}>
    <Img src={staticFile("icon.png")} style={{ width: 50, height: 50, borderRadius: 12 }} />
    <span style={{ fontSize: 28, fontWeight: 650, letterSpacing: -0.55 }}>CoolRun</span>
  </div>
);

const SampleNote = () => (
  <div style={{ position: "absolute", bottom: 55, left: 126, color: "#a8bcac", fontSize: 22, letterSpacing: 1 }}>
    原生界面 · 示例数据
  </div>
);

const PanelTop = ({ goldPrice = false }: { goldPrice?: boolean }) => (
  <div style={{
    position: "absolute", left: 1045, top: 93, width: 696, height: 55,
    borderRadius: 14, border: "1px solid #fff9e235", background: "#dbe6d412",
    display: "flex", alignItems: "center", justifyContent: "space-between", padding: "0 18px 0 21px",
    boxSizing: "border-box", color: "#e2ece4", boxShadow: "0 12px 36px #06161130",
  }}>
    <span style={{ fontSize: 22, fontWeight: 550 }}>CoolRun</span>
    <div style={{ display: "flex", gap: 12, alignItems: "center", fontVariantNumeric: "tabular-nums", fontSize: 23 }}>
      <Img src={staticFile("icon.png")} style={{ width: 33, height: 33, borderRadius: 8 }} />
      {goldPrice ? "¥913.24/g" : "菜单栏"}
    </div>
  </div>
);

const Panel = ({ file, style }: { file: string; style?: React.CSSProperties }) => (
  <div style={{ position: "absolute", left: 1073, top: 181, width: 640, ...style }}>
    <div style={{
      position: "absolute", width: 17, height: 17, right: 47, top: -6, transform: "rotate(45deg)",
      borderRadius: 3, background: "#f2f2f6", border: "1px solid #d5e2d3a8",
    }} />
    <Img
      src={staticFile(file)}
      style={{
        display: "block", width: "100%", height: "auto", position: "relative", borderRadius: 19,
        border: "1px solid #eef5de62", boxShadow: "0 24px 82px #03120c99",
      }}
    />
  </div>
);

const ClickPulse = ({ at, x, y, linger = false }: { at: number; x: number; y: number; linger?: boolean }) => {
  const frame = useCurrentFrame();
  const progress = inAt(frame, at, 22);
  if (frame < at || progress === 1) return null;
  return (
    <div style={{
      position: "absolute", left: x - 19, top: y - 19, width: 38, height: 38, borderRadius: "50%",
      transform: `scale(${0.65 + progress * (linger ? 1.48 : 1.15)})`,
      border: "3px solid #e4b866", opacity: (1 - progress) * 0.95,
      boxShadow: "0 0 16px #ead09569", boxSizing: "border-box",
    }} />
  );
};

type Point = { x: number; y: number };

const Cursor = ({ path, start, duration = 30 }: { path: Point[]; start: number; duration?: number }) => {
  const frame = useCurrentFrame();
  const t = interpolate(frame, [start, start + duration], [0, 1], { ...clamped, easing: ease });
  const seg = t * (path.length - 1);
  const index = Math.min(Math.floor(seg), path.length - 2);
  const local = seg - index;
  const x = path[index].x + (path[index + 1].x - path[index].x) * local;
  const y = path[index].y + (path[index + 1].y - path[index].y) * local;
  const opacity = Math.min(
    interpolate(frame, [start, start + 6], [0, 1], clamped),
    interpolate(frame, [start + duration + 6, start + duration + 16], [1, 0], clamped)
  );
  if (frame < start || opacity <= 0) return null;
  return (
    <svg width="32" height="36" viewBox="0 0 32 36" style={{
      position: "absolute", left: x, top: y, opacity, pointerEvents: "none",
      filter: "drop-shadow(0 2px 5px rgba(0,0,0,0.35))",
    }}>
      <path d="M4 2 L4 27 L10.8 21.2 L15.6 32 L20.2 29.9 L15.4 19.3 L23.8 19.3 Z"
        fill="#ffffff" stroke="#1b1b1b" strokeWidth="1.7" strokeLinejoin="round" />
    </svg>
  );
};

const Toast = ({ at, x, y, text }: { at: number; x: number; y: number; text: string }) => {
  const frame = useCurrentFrame();
  const enter = inAt(frame, at, 9);
  const exit = interpolate(frame, [at + 32, at + 44], [1, 0], clamped);
  if (frame < at) return null;
  return (
    <div style={{
      position: "absolute", left: x + 20, top: y + 20, opacity: Math.min(enter, exit),
      transform: `translateY(${8 * (1 - enter)}px)`, background: "#1f2b25ee", color: "#eaf2ea",
      borderRadius: 9, padding: "7px 13px", fontSize: 18, fontWeight: 550,
      boxShadow: "0 8px 24px #0006", whiteSpace: "nowrap",
    }}>{text}</div>
  );
};

const MontagePanel = ({ files, start, interval = 22 }: { files: string[]; start: number; interval?: number }) => {
  const frame = useCurrentFrame();
  if (frame < start) return null;
  const active = Math.floor((frame - start) / interval);
  const index = Math.min(active, files.length - 1);
  return (
    <div style={{
      position: "absolute", left: 1073, top: 181, width: 640, height: 617,
      overflow: "hidden", borderRadius: 19, border: "1px solid #eef5de62",
      boxShadow: "0 24px 82px #03120c99", background: "#f5f5f7",
    }}>
      {files.map((file, i) => (
        <Img key={file} src={staticFile(file)} style={{
          position: "absolute", top: 0, left: 0, width: "100%", height: "auto",
          opacity: i === index ? 1 : 0,
        }} />
      ))}
    </div>
  );
};

const Heading = ({ feature, title, subtitle }: { feature: string; title: string; subtitle: string }) => {
  const frame = useCurrentFrame();
  const enter = inAt(frame, 2, 22);
  return (
    <div style={{
      position: "absolute", left: 126, top: 325, width: 880,
      opacity: enter, transform: `translateY(${26 * (1 - enter)}px)`,
    }}>
      <div style={{ display: "flex", alignItems: "center", gap: 16, fontSize: 27, color: gold, letterSpacing: 2 }}>
        <span style={{ width: 31, height: 1, background: gold }} />{feature}
      </div>
      <Interactive.Div
        name="功能大字幕"
        style={{ marginTop: 25, fontSize: 89, fontWeight: 650, lineHeight: 1.16, letterSpacing: -3, whiteSpace: "pre-line" }}
      >
        {title}
      </Interactive.Div>
      <Interactive.Div
        name="功能说明"
        style={{ marginTop: 26, fontSize: 34, lineHeight: 1.45, letterSpacing: 0.3, color: quiet }}
      >
        {subtitle}
      </Interactive.Div>
    </div>
  );
};

const ProductScene = ({ feature, title, subtitle, file, step, showQuote = false, expandMonitor = false }: {
  feature: string; title: string; subtitle: string; file: string; step: number;
  showQuote?: boolean; expandMonitor?: boolean;
}) => {
  const frame = useCurrentFrame();
  const slide = step === 1 ? 1 : inAt(frame, 1, 20);
  const zoom = interpolate(frame, [0, 179], [1, 1.018], clamped);
  const expansion = expandMonitor ? inAt(frame, 80, 9) : 0;
  const noteAdded = step === 4 ? inAt(frame, 92, 12) : 0;
  const expanded = expansion >= 0.5;
  const noteVisible = noteAdded >= 0.5;
  return (
    <AbsoluteFill>
      <Brand />
      <Heading feature={feature} title={title} subtitle={subtitle} />
      <div style={{ position: "absolute", inset: 0, opacity: slide, transform: `translateX(${54 * (1 - slide)}px)` }}>
        <PanelTop goldPrice={showQuote} />
        <Panel file={file} style={{
          opacity: expanded || noteVisible ? 0 : 1, transformOrigin: "50% 40%", transform: `scale(${zoom})`,
        }} />
        {expandMonitor && <Panel file="monitor-detail.png" style={{ opacity: expanded ? 1 : 0 }} />}
        {step === 4 && <Panel file="notes-added.png" style={{ opacity: noteVisible ? 1 : 0 }} />}
        {step === 1 && (
          <>
            <Cursor path={[{ x: 1820, y: 860 }, { x: 1600, y: 470 }, { x: 1458, y: 353 }]} start={38} duration={30} />
            <ClickPulse at={68} x={1458} y={353} linger />
          </>
        )}
        {step === 2 && (
          <>
            <Cursor path={[{ x: 1810, y: 900 }, { x: 1620, y: 660 }, { x: 1550, y: 560 }]} start={38} duration={30} />
            <ClickPulse at={68} x={1550} y={560} />
          </>
        )}
        {step === 3 && (
          <>
            <Cursor path={[{ x: 1810, y: 860 }, { x: 1560, y: 600 }, { x: 1429, y: 504 }]} start={34} duration={30} />
            <ClickPulse at={64} x={1429} y={504} />
            <Toast at={68} x={1429} y={504} text="已复制" />
          </>
        )}
        {step === 4 && (
          <>
            <Cursor path={[{ x: 1810, y: 840 }, { x: 1730, y: 430 }, { x: 1671, y: 294 }]} start={52} duration={26} />
            <ClickPulse at={80} x={1671} y={294} />
          </>
        )}
      </div>
      <SampleNote />
      <div style={{ position: "absolute", right: 154, bottom: 62, display: "flex", gap: 9 }} aria-hidden>
        {[1, 2, 3, 4].map((position) => (
          <span key={position} style={{ width: position === step ? 30 : 12, height: 4, borderRadius: 2, background: position === step ? gold : "#c8cabc4f" }} />
        ))}
      </div>
    </AbsoluteFill>
  );
};

const Opening = () => {
  const frame = useCurrentFrame();
  const first = inAt(frame, 3, 18);
  const second = inAt(frame, 14, 19);
  const rise = inAt(frame, 22, 31);
  return (
    <AbsoluteFill>
      <Brand />
      <div style={{ position: "absolute", left: 126, top: 300, width: 930 }}>
        <Interactive.Div name="开场第一句" style={{
          color: light, opacity: first, transform: `translateY(${18 * (1 - first)}px)`,
          fontSize: 109, lineHeight: 1.14, fontWeight: 650, letterSpacing: -4,
        }}>看一眼，</Interactive.Div>
        <Interactive.Div name="开场第二句" style={{
          color: gold, opacity: second, transform: `translateY(${28 * (1 - second)}px)`,
          fontSize: 109, lineHeight: 1.14, fontWeight: 650, letterSpacing: -4,
        }}>继续做事。</Interactive.Div>
        <div style={{ color: quiet, fontSize: 35, marginTop: 34, opacity: inAt(frame, 31, 24) }}>
          把常用信息放在 Mac 菜单栏
        </div>
      </div>
      <div style={{ position: "absolute", inset: 0, opacity: rise, transform: `translateY(${40 * (1 - rise)}px)` }}>
        <PanelTop goldPrice />
        <MontagePanel files={["gold.png", "notes.png", "clipboard.png", "monitor.png"]} start={24} interval={22} />
        <div style={{
          position: "absolute", width: 17, height: 17, left: 1649, top: 175, transform: "rotate(45deg)",
          borderRadius: 3, background: "#f2f2f6", border: "1px solid #d5e2d3a8",
        }} />
        <ClickPulse at={80} x={1673} y={121} />
      </div>
      <SampleNote />
    </AbsoluteFill>
  );
};

const Closing = () => {
  const frame = useCurrentFrame();
  const enter = inAt(frame, 0, 31);
  const reveal = inAt(frame, 27, 18);
  return (
    <AbsoluteFill style={{ alignItems: "center" }}>
      <div style={{
        position: "absolute", inset: 0, background: "radial-gradient(ellipse at 50% 42%, #2e4f3b 0%, #122c23 46%, #071812 100%)",
      }} />
      <div style={{
        position: "absolute", top: 218, display: "flex", alignItems: "center", flexDirection: "column",
        opacity: enter, transform: `translateY(${25 * (1 - enter)}px)`,
      }}>
        <Img src={staticFile("icon.png")} style={{
          width: 165, height: 165, borderRadius: 36, boxShadow: "0 14px 60px #d89c442b",
        }} />
        <Interactive.Div name="收尾品牌" style={{ color: light, fontSize: 113, lineHeight: 1.06, fontWeight: 650, marginTop: 31, letterSpacing: -5 }}>CoolRun</Interactive.Div>
        <Interactive.Div name="产品定位" style={{ color: "#dfdfca", fontSize: 40, marginTop: 19 }}>轻量 macOS 菜单栏工具</Interactive.Div>
        <div style={{
          fontSize: 26, marginTop: 54, display: "flex", alignItems: "center", padding: "13px 23px",
          borderRadius: 12, border: "1px solid #e9ca9055", background: "#dcb67512", color: gold,
          opacity: reveal, fontWeight: 550,
        }}>
          github.com/kuaoaoaoao/CoolRun
        </div>
      </div>
    </AbsoluteFill>
  );
};

const CoolRunPromo = () => (
  <AbsoluteFill style={{ fontFamily: font, color: light }}>
    <Atmosphere />
    <Audio src={staticFile("music.m4a")} />
    <Series>
      <Series.Sequence durationInFrames={120} name="开场">
        <Opening />
      </Series.Sequence>
      <Series.Sequence durationInFrames={180} name="系统监控">
        <ProductScene feature="系统监控" title={"CPU 和内存\n一眼看懂"} subtitle="点开一项，就能看趋势和详情。" file="monitor.png" step={1} expandMonitor />
      </Series.Sequence>
      <Series.Sequence durationInFrames={150} name="菜单栏金价">
        <ProductScene feature="菜单栏金价" title={"抬眼看报价\n点开看走势"} subtitle="价格、来源与更新时间都在手边。" file="gold.png" step={2} showQuote />
      </Series.Sequence>
      <Series.Sequence durationInFrames={150} name="剪贴板">
        <ProductScene feature="剪贴板" title={"刚复制的\n随手找回"} subtitle="搜索历史、置顶常用内容，再复制一次。" file="clipboard.png" step={3} />
      </Series.Sequence>
      <Series.Sequence durationInFrames={150} name="备忘录">
        <ProductScene feature="备忘录" title={"临时想到的\n马上记下"} subtitle="短记、分组、置顶，都在菜单栏。" file="notes.png" step={4} />
      </Series.Sequence>
      <Series.Sequence durationInFrames={150} name="项目主页">
        <Closing />
      </Series.Sequence>
    </Series>
  </AbsoluteFill>
);

// MARK: - 竖屏（9:16）版本，用于小红书 / 抖音 / 视频号

const VerticalHeading = ({ feature, title, subtitle }: { feature: string; title: string; subtitle: string }) => {
  const frame = useCurrentFrame();
  const enter = inAt(frame, 2, 22);
  return (
    <div style={{
      position: "absolute", left: 90, top: 250, width: 900,
      opacity: enter, transform: `translateY(${26 * (1 - enter)}px)`,
    }}>
      <div style={{ display: "flex", alignItems: "center", gap: 16, fontSize: 28, color: gold, letterSpacing: 2 }}>
        <span style={{ width: 34, height: 1, background: gold }} />{feature}
      </div>
      <div style={{
        marginTop: 24, fontSize: 86, fontWeight: 650, lineHeight: 1.16,
        letterSpacing: -3, whiteSpace: "pre-line",
      }}>{title}</div>
      <div style={{ marginTop: 22, fontSize: 34, lineHeight: 1.45, letterSpacing: 0.3, color: quiet }}>{subtitle}</div>
    </div>
  );
};

const VerticalBar = ({ goldPrice = false }: { goldPrice?: boolean }) => (
  <div style={{
    position: "absolute", left: 90, top: 684, width: 900, height: 58,
    borderRadius: 14, border: "1px solid #fff9e235", background: "#dbe6d412",
    display: "flex", alignItems: "center", justifyContent: "space-between", padding: "0 20px 0 24px",
    boxSizing: "border-box", color: "#e2ece4", boxShadow: "0 12px 36px #06161130",
  }}>
    <span style={{ fontSize: 24, fontWeight: 550 }}>CoolRun</span>
    <div style={{ display: "flex", gap: 12, alignItems: "center", fontVariantNumeric: "tabular-nums", fontSize: 24 }}>
      <Img src={staticFile("icon.png")} style={{ width: 34, height: 34, borderRadius: 8 }} />
      {goldPrice ? "¥913.24/g" : "菜单栏"}
    </div>
  </div>
);

const VerticalPanel = ({ file, style }: { file: string; style?: React.CSSProperties }) => (
  <div style={{ position: "absolute", left: 90, top: 760, width: 900, ...style }}>
    <div style={{
      position: "absolute", width: 18, height: 18, left: "50%", marginLeft: -9, top: -9,
      transform: "rotate(45deg)", borderRadius: 3, background: "#f2f2f6", border: "1px solid #d5e2d3a8",
    }} />
    <Img
      src={staticFile(file)}
      style={{
        display: "block", width: "100%", height: "auto", position: "relative", borderRadius: 24,
        border: "1px solid #eef5de62", boxShadow: "0 30px 90px #03120c99",
      }}
    />
  </div>
);

const VerticalMontagePanel = ({ files, start, interval = 22 }: { files: string[]; start: number; interval?: number }) => {
  const frame = useCurrentFrame();
  if (frame < start) return null;
  const active = Math.floor((frame - start) / interval);
  const index = Math.min(active, files.length - 1);
  return (
    <div style={{
      position: "absolute", left: 90, top: 760, width: 900, height: 868,
      overflow: "hidden", borderRadius: 24, border: "1px solid #eef5de62",
      boxShadow: "0 30px 90px #03120c99", background: "#f5f5f7",
    }}>
      {files.map((file, i) => (
        <Img key={file} src={staticFile(file)} style={{
          position: "absolute", top: 0, left: 0, width: "100%", height: "auto",
          opacity: i === index ? 1 : 0,
        }} />
      ))}
    </div>
  );
};

const VerticalProductScene = ({ feature, title, subtitle, file, step, showQuote = false, expandMonitor = false }: {
  feature: string; title: string; subtitle: string; file: string; step: number;
  showQuote?: boolean; expandMonitor?: boolean;
}) => {
  const frame = useCurrentFrame();
  const slide = step === 1 ? 1 : inAt(frame, 1, 20);
  const zoom = interpolate(frame, [0, 179], [1, 1.015], clamped);
  const expansion = expandMonitor ? inAt(frame, 80, 9) : 0;
  const noteAdded = step === 4 ? inAt(frame, 92, 12) : 0;
  const expanded = expansion >= 0.5;
  const noteVisible = noteAdded >= 0.5;
  return (
    <AbsoluteFill>
      <Brand />
      <VerticalHeading feature={feature} title={title} subtitle={subtitle} />
      <div style={{ position: "absolute", inset: 0, opacity: slide, transform: `translateY(${40 * (1 - slide)}px)` }}>
        <VerticalBar goldPrice={showQuote} />
        <VerticalPanel file={file} style={{
          opacity: expanded || noteVisible ? 0 : 1, transformOrigin: "50% 30%", transform: `scale(${zoom})`,
        }} />
        {expandMonitor && <VerticalPanel file="monitor-detail.png" style={{ opacity: expanded ? 1 : 0 }} />}
        {step === 4 && <VerticalPanel file="notes-added.png" style={{ opacity: noteVisible ? 1 : 0 }} />}
        {step === 1 && (
          <>
            <Cursor path={[{ x: 1010, y: 1700 }, { x: 760, y: 1220 }, { x: 632, y: 1002 }]} start={38} duration={30} />
            <ClickPulse at={68} x={632} y={1002} linger />
          </>
        )}
        {step === 2 && (
          <>
            <Cursor path={[{ x: 1010, y: 1700 }, { x: 780, y: 1420 }, { x: 673, y: 1260 }]} start={38} duration={30} />
            <ClickPulse at={68} x={673} y={1260} />
          </>
        )}
        {step === 3 && (
          <>
            <Cursor path={[{ x: 1010, y: 1700 }, { x: 740, y: 1400 }, { x: 590, y: 1214 }]} start={34} duration={30} />
            <ClickPulse at={64} x={590} y={1214} />
            <Toast at={68} x={590} y={1214} text="已复制" />
          </>
        )}
        {step === 4 && (
          <>
            <Cursor path={[{ x: 1010, y: 1650 }, { x: 980, y: 1120 }, { x: 932, y: 918 }]} start={52} duration={26} />
            <ClickPulse at={80} x={932} y={918} />
          </>
        )}
      </div>
      <SampleNote />
      <div style={{ position: "absolute", right: 90, bottom: 62, display: "flex", gap: 9 }} aria-hidden>
        {[1, 2, 3, 4].map((position) => (
          <span key={position} style={{ width: position === step ? 30 : 12, height: 4, borderRadius: 2, background: position === step ? gold : "#c8cabc4f" }} />
        ))}
      </div>
    </AbsoluteFill>
  );
};

const VerticalOpening = () => {
  const frame = useCurrentFrame();
  const first = inAt(frame, 3, 18);
  const second = inAt(frame, 14, 19);
  const rise = inAt(frame, 22, 31);
  return (
    <AbsoluteFill>
      <Brand />
      <div style={{ position: "absolute", left: 90, top: 330, width: 900 }}>
        <div style={{
          color: light, opacity: first, transform: `translateY(${18 * (1 - first)}px)`,
          fontSize: 100, lineHeight: 1.16, fontWeight: 650, letterSpacing: -4,
        }}>看一眼，</div>
        <div style={{
          color: gold, opacity: second, transform: `translateY(${28 * (1 - second)}px)`,
          fontSize: 100, lineHeight: 1.16, fontWeight: 650, letterSpacing: -4,
        }}>继续做事。</div>
        <div style={{ color: quiet, fontSize: 34, marginTop: 30, opacity: inAt(frame, 31, 24) }}>
          把常用信息放在 Mac 菜单栏
        </div>
      </div>
      <div style={{ position: "absolute", inset: 0, opacity: rise, transform: `translateY(${40 * (1 - rise)}px)` }}>
        <VerticalBar goldPrice />
        <VerticalMontagePanel files={["gold.png", "notes.png", "clipboard.png", "monitor.png"]} start={24} interval={22} />
        <div style={{
          position: "absolute", width: 18, height: 18, left: 531, top: 751, transform: "rotate(45deg)",
          borderRadius: 3, background: "#f2f2f6", border: "1px solid #d5e2d3a8",
        }} />
      </div>
      <SampleNote />
    </AbsoluteFill>
  );
};

const VerticalClosing = () => {
  const frame = useCurrentFrame();
  const enter = inAt(frame, 0, 31);
  const reveal = inAt(frame, 27, 18);
  return (
    <AbsoluteFill style={{ alignItems: "center" }}>
      <div style={{
        position: "absolute", inset: 0, background: "radial-gradient(ellipse at 50% 42%, #2e4f3b 0%, #122c23 46%, #071812 100%)",
      }} />
      <div style={{
        position: "absolute", top: 520, display: "flex", alignItems: "center", flexDirection: "column",
        opacity: enter, transform: `translateY(${25 * (1 - enter)}px)`,
      }}>
        <Img src={staticFile("icon.png")} style={{
          width: 170, height: 170, borderRadius: 38, boxShadow: "0 14px 60px #d89c442b",
        }} />
        <div style={{ color: light, fontSize: 112, lineHeight: 1.06, fontWeight: 650, marginTop: 34, letterSpacing: -5 }}>CoolRun</div>
        <div style={{ color: "#dfdfca", fontSize: 40, marginTop: 20 }}>轻量 macOS 菜单栏工具</div>
        <div style={{
          fontSize: 26, marginTop: 54, display: "flex", alignItems: "center", padding: "13px 23px",
          borderRadius: 12, border: "1px solid #e9ca9055", background: "#dcb67512", color: gold,
          opacity: reveal, fontWeight: 550,
        }}>
          github.com/kuaoaoaoao/CoolRun
        </div>
      </div>
    </AbsoluteFill>
  );
};

const CoolRunPromoVertical = () => (
  <AbsoluteFill style={{ fontFamily: font, color: light }}>
    <Atmosphere />
    <Audio src={staticFile("music.m4a")} />
    <Series>
      <Series.Sequence durationInFrames={120} name="开场">
        <VerticalOpening />
      </Series.Sequence>
      <Series.Sequence durationInFrames={180} name="系统监控">
        <VerticalProductScene feature="系统监控" title={"CPU 和内存\n一眼看懂"} subtitle="点开一项，就能看趋势和详情。" file="monitor.png" step={1} expandMonitor />
      </Series.Sequence>
      <Series.Sequence durationInFrames={150} name="菜单栏金价">
        <VerticalProductScene feature="菜单栏金价" title={"抬眼看报价\n点开看走势"} subtitle="价格、来源与更新时间都在手边。" file="gold.png" step={2} showQuote />
      </Series.Sequence>
      <Series.Sequence durationInFrames={150} name="剪贴板">
        <VerticalProductScene feature="剪贴板" title={"刚复制的\n随手找回"} subtitle="搜索历史、置顶常用内容，再复制一次。" file="clipboard.png" step={3} />
      </Series.Sequence>
      <Series.Sequence durationInFrames={150} name="备忘录">
        <VerticalProductScene feature="备忘录" title={"临时想到的\n马上记下"} subtitle="短记、分组、置顶，都在菜单栏。" file="notes.png" step={4} />
      </Series.Sequence>
      <Series.Sequence durationInFrames={150} name="项目主页">
        <VerticalClosing />
      </Series.Sequence>
    </Series>
  </AbsoluteFill>
);

registerRoot(() => (
  <>
    <Composition id="CoolRunPromo" component={CoolRunPromo} durationInFrames={900} fps={30} width={1920} height={1080} />
    <Composition id="CoolRunPromoVertical" component={CoolRunPromoVertical} durationInFrames={900} fps={30} width={1080} height={1920} />
  </>
));
