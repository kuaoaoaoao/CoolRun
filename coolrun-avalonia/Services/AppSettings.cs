using System;
using System.Collections.Generic;
using System.Linq;
using CoolRun.Core;

namespace CoolRun.Services;

/// <summary>面板里可以出现的模块。顺序即左侧导航栏的显示顺序。</summary>
public enum ModuleKind
{
    Today,
    Monitor,
    Gold,
    Notes,
    Clipboard,
}

/// <summary>
/// 应用设置。对齐 macOS 版 AppSettings 的口径：全部落在本地 JSON，
/// 每项都给一个合理默认值——用户不需要理解每一项是什么，装完就能用。
/// </summary>
public sealed class AppSettings
{
    public static readonly AppSettings Shared = new();

    private readonly JsonStore<SettingsFile> _store = new("settings.json");

    private SettingsFile _data;

    private AppSettings()
    {
        _data = _store.Load();
        Normalize();
    }

    // MARK: - 读

    /// <summary>界面语言：zh / en。默认跟随系统，系统不是中文就退回英文。</summary>
    public string Language
    {
        get => _data.Language ?? DefaultLanguage();
        set { _data.Language = value; Save(); }
    }

    /// <summary>开机自动启动（写 HKCU Run 键）。默认关闭——装完不偷偷改系统。</summary>
    public bool LaunchAtLogin
    {
        get => _data.LaunchAtLogin;
        set { _data.LaunchAtLogin = value; Save(); }
    }

    /// <summary>系统监控刷新间隔（秒）。默认 3 秒，和 macOS 版一致。</summary>
    public int MonitorRefreshSeconds
    {
        get => _data.MonitorRefreshSeconds is >= 1 and <= 60 ? _data.MonitorRefreshSeconds : 3;
        set { _data.MonitorRefreshSeconds = Math.Clamp(value, 1, 60); Save(); }
    }

    /// <summary>金价刷新间隔（秒）。默认 60 秒。</summary>
    public int GoldRefreshSeconds
    {
        get => _data.GoldRefreshSeconds is >= 30 and <= 3600 ? _data.GoldRefreshSeconds : 60;
        set { _data.GoldRefreshSeconds = Math.Clamp(value, 30, 3600); Save(); }
    }

    /// <summary>托盘悬停提示是否显示实时金价。默认开启。</summary>
    public bool ShowGoldInTray
    {
        get => _data.ShowGoldInTray;
        set { _data.ShowGoldInTray = value; Save(); }
    }

    /// <summary>是否记录剪贴板历史。默认开启。</summary>
    public bool ClipboardCaptureEnabled
    {
        get => _data.ClipboardCaptureEnabled;
        set { _data.ClipboardCaptureEnabled = value; Save(); }
    }

    /// <summary>剪贴板历史条数上限。默认 200。</summary>
    public int ClipboardHistoryLimit
    {
        get => _data.ClipboardHistoryLimit is >= 20 and <= 2000 ? _data.ClipboardHistoryLimit : 200;
        set { _data.ClipboardHistoryLimit = Math.Clamp(value, 20, 2000); Save(); }
    }

    /// <summary>面板失焦时自动收起。默认开启（托盘面板的常规行为）。</summary>
    public bool HideOnBlur
    {
        get => _data.HideOnBlur;
        set { _data.HideOnBlur = value; Save(); }
    }

    /// <summary>
    /// 自更新检查地址。留空表示不检查——默认就是空的，
    /// 没有自己搭更新源的人不会被偷偷联网查版本。
    /// 格式见 <see cref="UpdateService"/>。
    /// </summary>
    public string UpdateFeedUrl
    {
        get => _data.UpdateFeedUrl ?? string.Empty;
        set { _data.UpdateFeedUrl = value.Trim(); Save(); }
    }

    /// <summary>可见模块，按 ModuleKind 顺序排列。</summary>
    public IReadOnlyList<ModuleKind> VisibleModules
    {
        get
        {
            var stored = _data.VisibleModules;
            if (stored is null || stored.Count == 0)
            {
                return AllModules;
            }

            var parsed = stored
                .Select(name => Enum.TryParse<ModuleKind>(name, ignoreCase: true, out var kind) ? kind : (ModuleKind?)null)
                .Where(kind => kind is not null)
                .Select(kind => kind!.Value)
                .Distinct()
                .OrderBy(kind => (int)kind)
                .ToList();

            return parsed.Count > 0 ? parsed : AllModules;
        }
        set
        {
            _data.VisibleModules = value.Select(kind => kind.ToString()).ToList();
            Save();
        }
    }

    /// <summary>
    /// 全部模块。用表达式体而不是静态字段：<see cref="Shared"/> 是类的第一个静态字段，
    /// 它的构造会走到 <see cref="Normalize"/>，那时后面声明的静态字段还没初始化（null）。
    /// 每次求值就绕开了这个初始化顺序陷阱。
    /// </summary>
    public static IReadOnlyList<ModuleKind> AllModules => Enum.GetValues<ModuleKind>();

    // MARK: - 内部

    private void Normalize()
    {
        // 老版本文件缺字段时补齐，避免读到 null 后各处再判空
        _data.VisibleModules ??= AllModules.Select(kind => kind.ToString()).ToList();
        _data.Language ??= DefaultLanguage();
    }

    private static string DefaultLanguage()
    {
        var culture = System.Globalization.CultureInfo.CurrentUICulture;
        return culture.TwoLetterISOLanguageName.Equals("zh", StringComparison.OrdinalIgnoreCase) ? "zh" : "en";
    }

    private void Save() => _store.Save(_data);

    private sealed class SettingsFile
    {
        public string? Language { get; set; }
        public bool LaunchAtLogin { get; set; }
        public int MonitorRefreshSeconds { get; set; } = 3;
        public int GoldRefreshSeconds { get; set; } = 60;
        public bool ShowGoldInTray { get; set; } = true;
        public bool ClipboardCaptureEnabled { get; set; } = true;
        public int ClipboardHistoryLimit { get; set; } = 200;
        public bool HideOnBlur { get; set; } = true;
        public List<string>? VisibleModules { get; set; }
        public string? UpdateFeedUrl { get; set; }
    }
}
