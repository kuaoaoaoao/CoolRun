using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Platform.Storage;
using Avalonia.Threading;
using CoolRun.Core;
using CoolRun.Modules.Agent;
using CoolRun.Modules.Calendar;
using CoolRun.Modules.Clipboard;
using CoolRun.Modules.Diagnostics;
using CoolRun.Modules.English;
using CoolRun.Modules.Gold;
using CoolRun.Modules.Monitor;
using CoolRun.Modules.Notes;
using CoolRun.Modules.Today;
using CoolRun.Services;

namespace CoolRun;

/// <summary>
/// 面板外壳：左侧模块导航 + 右侧内容区，对应 macOS 版 ContentView 的 rail 结构。
///
/// 刷新节奏集中在这里，而不是散在各个页面里——页面自己不知道窗口是不是收起来了，
/// 统一由外壳判断「当前可见的模块是哪个」再决定要不要采样，切走就停，省电也省接口调用。
/// </summary>
public partial class MainWindow : Window
{
    /// <summary>模块在导航栏上的呈现方式。</summary>
    private sealed record ModuleInfo(ModuleKind Kind, string Glyph, string Title, Func<Control> Factory);

    private static readonly ModuleInfo[] Modules =
    [
        new(ModuleKind.Today, "☀", L.T("今天", "Today", "今日", "오늘"), () => new TodayPage()),
        new(ModuleKind.Monitor, "▤", L.T("系统监控", "Monitor", "システム", "시스템"), () => new MonitorPage()),
        new(ModuleKind.Gold, "◈", L.T("金价分析", "Gold", "金価格", "금 시세"), () => new GoldPage()),
        new(ModuleKind.Calendar, "▦", L.T("日历", "Calendar", "カレンダー", "캘린더"), () => new CalendarPage()),
        new(ModuleKind.English, "A", L.T("英语学习", "English", "英語学習", "영어 학습"), () => new EnglishPage()),
        new(ModuleKind.Notes, "✎", L.T("备忘录", "Notes", "メモ", "메모"), () => new NotesPage()),
        new(ModuleKind.Clipboard, "⧉", L.T("剪贴板", "Clipboard", "クリップボード", "클립보드"), () => new ClipboardPage()),
        new(ModuleKind.Agent, "✦", L.T("AI 助手", "AI Assistant", "AI アシスタント", "AI 도우미"), () => new AgentPage()),
        new(ModuleKind.Diagnostics, "◎", L.T("诊断", "Diagnostics", "診断", "진단"), () => new DiagnosticsPage()),
    ];

    private readonly Dictionary<ModuleKind, Control> _pages = new();
    private readonly Dictionary<ModuleKind, Button> _railButtons = new();

    private DispatcherTimer? _monitorTimer;
    private DispatcherTimer? _goldTimer;
    private DispatcherTimer? _clipboardTimer;
    private bool _clipboardBusy;
    private ModuleKind _current = ModuleKind.Today;

    public MainWindow()
    {
        InitializeComponent();

        BuildRail();
        ShowModule(ModuleKind.Today);
        StartClipboardWatcher();

        Opened += (_, _) => OnPanelOpened();
        Deactivated += (_, _) =>
        {
            if (AppSettings.Shared.HideOnBlur)
            {
                Hide();
                PauseTimers();
            }
        };

        // 点窗口的关闭按钮等于收起面板，不是退出程序（退出走托盘菜单）。
        Closing += (_, e) =>
        {
            e.Cancel = true;
            Hide();
            PauseTimers();
        };
    }

    /// <summary>当前显示的模块，供 App 判断是否需要切换默认页。</summary>
    public ModuleKind CurrentModule => _current;

    // MARK: - 导航栏

    private void BuildRail()
    {
        RailStack.Children.Clear();
        _railButtons.Clear();

        var visible = AppSettings.Shared.VisibleModules;

        foreach (var module in Modules)
        {
            if (!visible.Contains(module.Kind))
            {
                continue;
            }

            var glyph = new TextBlock
            {
                Text = module.Glyph,
                Classes = { "glyph" },
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center,
            };

            var button = new Button
            {
                Classes = { "rail" },
                Content = glyph,
                Tag = module.Kind,
            };
            ToolTip.SetTip(button, module.Title);
            button.Click += OnRailClicked;

            _railButtons[module.Kind] = button;
            RailStack.Children.Add(button);
        }
    }

    private void OnRailClicked(object? sender, RoutedEventArgs e)
    {
        if (sender is Button { Tag: ModuleKind kind })
        {
            ShowModule(kind);
        }
    }

    // MARK: - 模块切换

    private void ShowModule(ModuleKind kind)
    {
        _current = kind;

        if (!_pages.TryGetValue(kind, out var page))
        {
            var info = Array.Find(Modules, module => module.Kind == kind);
            if (info is null)
            {
                return;
            }

            page = info.Factory();
            if (page is TodayPage today)
            {
                today.NavigateRequested += ShowModule;
            }

            _pages[kind] = page;
        }

        ContentHost.Content = page;

        foreach (var (moduleKind, button) in _railButtons)
        {
            button.Classes.Set("active", moduleKind == kind);
        }

        // 切到哪个模块就只让哪个模块的定时器跑
        UpdateTimers();
        _ = RefreshCurrentModuleAsync();
    }

    /// <summary>让外部（比如「今天」模块的跳转）也能切页。</summary>
    public void NavigateTo(ModuleKind kind) => ShowModule(kind);

    // MARK: - 刷新

    private void OnPanelOpened()
    {
        ClipboardStore.Shared.PruneExpired();
        // 设置里可能改过模块可见性，每次打开都重建导航栏。
        BuildRail();

        var visible = AppSettings.Shared.VisibleModules;
        if (!visible.Contains(_current) && visible.Count > 0)
        {
            ShowModule(visible[0]);
            return;
        }

        UpdateTimers();
        _ = RefreshCurrentModuleAsync();
    }

    private void UpdateTimers()
    {
        var visible = IsVisible;

        // 系统监控
        if (visible && _current == ModuleKind.Monitor)
        {
            if (_monitorTimer is null)
            {
                _monitorTimer = new DispatcherTimer(
                    TimeSpan.FromSeconds(AppSettings.Shared.MonitorRefreshSeconds),
                    DispatcherPriority.Background,
                    (_, _) => RefreshMonitor());
            }
            else
            {
                _monitorTimer.Interval = TimeSpan.FromSeconds(AppSettings.Shared.MonitorRefreshSeconds);
            }

            if (!_monitorTimer.IsEnabled)
            {
                _monitorTimer.Start();
            }
        }
        else
        {
            _monitorTimer?.Stop();
        }

        // 金价
        if (visible && _current == ModuleKind.Gold)
        {
            if (_goldTimer is null)
            {
                _goldTimer = new DispatcherTimer(
                    TimeSpan.FromSeconds(AppSettings.Shared.GoldRefreshSeconds),
                    DispatcherPriority.Background,
                    (_, _) => _ = RefreshGoldAsync());
            }
            else
            {
                _goldTimer.Interval = TimeSpan.FromSeconds(AppSettings.Shared.GoldRefreshSeconds);
            }

            if (!_goldTimer.IsEnabled)
            {
                _goldTimer.Start();
            }
        }
        else
        {
            _goldTimer?.Stop();
        }
    }

    private async Task RefreshCurrentModuleAsync()
    {
        switch (_current)
        {
            case ModuleKind.Monitor:
                RefreshMonitor();
                break;

            case ModuleKind.Gold:
                await RefreshGoldAsync();
                break;

            case ModuleKind.Today:
                if (_pages.TryGetValue(ModuleKind.Today, out var todayPage) && todayPage is TodayPage today)
                {
                    today.RefreshLocal();
                    await today.RefreshGoldAsync();
                }
                break;

            case ModuleKind.Notes:
                if (_pages.TryGetValue(ModuleKind.Notes, out var notesPage) && notesPage is NotesPage notes)
                {
                    notes.Reload();
                }
                break;

            case ModuleKind.Clipboard:
                if (_pages.TryGetValue(ModuleKind.Clipboard, out var clipboardPage) && clipboardPage is ClipboardPage clipboard)
                {
                    clipboard.Reload();
                }
                break;

            case ModuleKind.Calendar:
                if (_pages.TryGetValue(ModuleKind.Calendar, out var calendarPage) && calendarPage is CalendarPage calendar)
                {
                    calendar.Reload();
                }
                break;

            case ModuleKind.English:
                if (_pages.TryGetValue(ModuleKind.English, out var englishPage) && englishPage is EnglishPage english)
                {
                    english.Reload();
                }
                break;

            case ModuleKind.Agent:
                if (_pages.TryGetValue(ModuleKind.Agent, out var agentPage) && agentPage is AgentPage agent)
                {
                    agent.Reload();
                }
                break;

            case ModuleKind.Diagnostics:
                if (_pages.TryGetValue(ModuleKind.Diagnostics, out var diagnosticsPage) && diagnosticsPage is DiagnosticsPage diagnostics)
                {
                    diagnostics.Reload();
                }
                break;
        }
    }

    private void RefreshMonitor()
    {
        if (!IsVisible || _current != ModuleKind.Monitor)
        {
            return;
        }

        if (_pages.TryGetValue(ModuleKind.Monitor, out var page) && page is MonitorPage monitor)
        {
            monitor.Refresh();
        }
    }

    private async Task RefreshGoldAsync()
    {
        if (!IsVisible || _current != ModuleKind.Gold)
        {
            return;
        }

        if (_pages.TryGetValue(ModuleKind.Gold, out var page) && page is GoldPage gold)
        {
            await gold.RefreshAsync(force: true);
            UpdateFooterGold(gold.LastQuote);
        }
    }

    /// <summary>托盘与底部状态栏共用的一条金价摘要。</summary>
    public void UpdateFooterGold(GoldQuote? quote)
    {
        if (quote is null)
        {
            FooterGold.Text = string.Empty;
            return;
        }

        var change = quote.ChangeRatePercent is { } rate ? $" {rate:+0.00;-0.00}%" : string.Empty;
        FooterGold.Text = L.T($"金 ¥{quote.CnyPerGram:F2}{change}", $"Gold ¥{quote.CnyPerGram:F2}{change}", $"金 ¥{quote.CnyPerGram:F2}{change}", $"금 ¥{quote.CnyPerGram:F2}{change}");
        FooterStatus.Text = L.T($"更新 {DateTime.Now:HH:mm:ss}", $"Updated {DateTime.Now:HH:mm:ss}", $"更新 {DateTime.Now:HH:mm:ss}", $"업데이트 {DateTime.Now:HH:mm:ss}");
    }

    /// <summary>窗口收起时停掉所有定时器，避免后台空转。</summary>
    public void PauseTimers()
    {
        _monitorTimer?.Stop();
        _goldTimer?.Stop();
        // 剪贴板轮询不停：历史是常驻功能，窗口收起来也得继续记。
    }

    // MARK: - 剪贴板采集

    /// <summary>
    /// 轮询系统剪贴板。Avalonia 没有跨平台的「剪贴板变化」事件，
    /// 走 Win32 WM_CLIPBOARDUPDATE 又要把窗口句柄和消息循环接进来看不见的地方；
    /// 900ms 一次 GetTextAsync 的代价可以忽略，换来的是三端一致的行为。
    /// </summary>
    private void StartClipboardWatcher()
    {
        if (!AppSettings.Shared.ClipboardCaptureEnabled)
        {
            return;
        }

        _clipboardTimer = new DispatcherTimer(
            TimeSpan.FromMilliseconds(900),
            DispatcherPriority.Background,
            (_, _) => _ = PollClipboardAsync());
        _clipboardTimer.Start();
    }

    private async Task PollClipboardAsync()
    {
        if (_clipboardBusy)
        {
            return;
        }

        if (TopLevel.GetTopLevel(this)?.Clipboard is not { } clipboard)
        {
            return;
        }

        _clipboardBusy = true;
        try
        {
            var changed = false;

            // 1. 文件（DataFormats.Files / FileNames）
            var fileNames = await clipboard.GetDataAsync(DataFormats.FileNames) as IEnumerable<string>;
            if (fileNames is null && await clipboard.GetDataAsync(DataFormats.Files) is IEnumerable<IStorageItem> items)
            {
                fileNames = items.Select(item => item.TryGetLocalPath()).Where(path => !string.IsNullOrEmpty(path))!;
            }
            var paths = fileNames?.Where(path => !string.IsNullOrWhiteSpace(path)).ToList();
            if (paths is { Count: > 0 })
            {
                changed = ClipboardStore.Shared.CaptureFiles(paths);
            }
            else
            {
                // 2. 图片（部分平台以 PNG 格式暴露剪贴板位图）
                if (await clipboard.GetDataAsync("PNG") is { } imageData)
                {
                    byte[]? bytes = imageData switch
                    {
                        byte[] raw => raw,
                        System.IO.MemoryStream stream => stream.ToArray(),
                        _ => null,
                    };
                    if (bytes is not null)
                    {
                        changed = ClipboardStore.Shared.CaptureImage(bytes);
                    }
                }

                // 3. 纯文本
                if (!changed)
                {
                    var text = await clipboard.GetTextAsync();
                    if (!string.IsNullOrWhiteSpace(text))
                    {
                        changed = ClipboardStore.Shared.Capture(text);
                    }
                }
            }

            if (!changed)
            {
                return;
            }

            // 只有正在看这两个页时才刷新，省掉看不见的界面重建。
            switch (_current)
            {
                case ModuleKind.Clipboard when
                    _pages.TryGetValue(ModuleKind.Clipboard, out var page) && page is ClipboardPage clipboardPage:
                    clipboardPage.Reload();
                    break;

                case ModuleKind.Today when
                    _pages.TryGetValue(ModuleKind.Today, out var page) && page is TodayPage todayPage:
                    todayPage.RefreshLocal();
                    break;
            }
        }
        catch (Exception)
        {
            // 剪贴板被别的进程独占时 GetTextAsync 会抛，下一轮再试就行。
        }
        finally
        {
            _clipboardBusy = false;
        }
    }
}
