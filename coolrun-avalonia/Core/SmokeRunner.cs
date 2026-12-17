using System;
using System.Collections.Generic;
using CoolRun.Modules.Agent;
using CoolRun.Modules.Calendar;
using CoolRun.Modules.Clipboard;
using CoolRun.Modules.Diagnostics;
using CoolRun.Modules.English;
using CoolRun.Modules.Gold;
using CoolRun.Modules.Monitor;
using CoolRun.Modules.Notes;
using CoolRun.Modules.Today;
using CoolRun.Settings;

namespace CoolRun.Core;

/// <summary>
/// 冒烟自检：把每个页面和设置窗口都构造一遍，然后退出。
///
/// 存在的理由：页面是懒加载的，正常启动只会构造「今天」那一页，
/// 其余页面的 XAML 写错（漏 StaticResource、事件签名不对）要等用户点到才炸。
/// 设 COOLRUN_SMOKE=1 跑一次，就能在打包前把所有 XAML 过一遍。
/// </summary>
public static class SmokeRunner
{
    public static bool IsRequested =>
        Environment.GetEnvironmentVariable("COOLRUN_SMOKE") == "1";

    /// <summary>构造所有页面，返回逐个结果；任一项抛异常都会记下来而不是中断。</summary>
    public static IReadOnlyList<(string Name, string? Error)> Run()
    {
        var targets = new (string Name, Func<object> Factory)[]
        {
            ("Today", () => new TodayPage()),
            ("Monitor", () => new MonitorPage()),
            ("Gold", () => new GoldPage()),
            ("Calendar", () => new CalendarPage()),
            ("English", () => new EnglishPage()),
            ("Notes", () => new NotesPage()),
            ("Clipboard", () => new ClipboardPage()),
            ("Agent", () => new AgentPage()),
            ("Diagnostics", () => new DiagnosticsPage()),
            ("Settings", () => new SettingsWindow()),
        };

        var results = new List<(string, string?)>();

        foreach (var (name, factory) in targets)
        {
            try
            {
                var page = factory();
                if (page is IDisposable disposable)
                {
                    disposable.Dispose();
                }

                results.Add((name, null));
            }
            catch (Exception ex)
            {
                results.Add((name, ex.Message));
            }
        }

        return results;
    }
}
