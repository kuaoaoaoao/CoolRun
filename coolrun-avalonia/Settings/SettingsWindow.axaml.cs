using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Avalonia;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Controls;
using Avalonia.Interactivity;
using CoolRun.Core;
using CoolRun.Services;

namespace CoolRun.Settings;

/// <summary>
/// 设置窗口。所有改动立即写盘（AppSettings 的 setter 自带持久化），
/// 不设「保存」按钮——托盘小工具的设置页没人愿意多按一次。
/// </summary>
public partial class SettingsWindow : Window
{
    private static readonly (ModuleKind Kind, string Label)[] ModuleLabels =
    [
        (ModuleKind.Today, "今天"),
        (ModuleKind.Monitor, "系统监控"),
        (ModuleKind.Gold, "金价分析"),
        (ModuleKind.Notes, "备忘录"),
        (ModuleKind.Clipboard, "剪贴板"),
    ];

    private readonly Dictionary<ModuleKind, CheckBox> _moduleBoxes = new();
    private readonly AppSettings _settings = AppSettings.Shared;

    /// <summary>初始化期间把控件填值，不能让这些赋值反向写回设置。</summary>
    private bool _loading = true;

    public SettingsWindow()
    {
        InitializeComponent();

        BuildModuleChecks();
        LoadValues();

        MonitorIntervalSlider.PropertyChanged += (_, e) =>
        {
            if (e.Property == Slider.ValueProperty)
            {
                OnMonitorIntervalChanged();
            }
        };

        GoldIntervalSlider.PropertyChanged += (_, e) =>
        {
            if (e.Property == Slider.ValueProperty)
            {
                OnGoldIntervalChanged();
            }
        };

        ClipboardLimitSlider.PropertyChanged += (_, e) =>
        {
            if (e.Property == Slider.ValueProperty)
            {
                OnClipboardLimitChanged();
            }
        };

        LanguageCombo.SelectionChanged += OnLanguageChanged;

        _loading = false;
    }

    private void LoadValues()
    {
        LaunchAtLoginBox.IsChecked = _settings.LaunchAtLogin;
        HideOnBlurBox.IsChecked = _settings.HideOnBlur;
        TrayGoldBox.IsChecked = _settings.ShowGoldInTray;
        ClipboardCaptureBox.IsChecked = _settings.ClipboardCaptureEnabled;

        MonitorIntervalSlider.Value = _settings.MonitorRefreshSeconds;
        GoldIntervalSlider.Value = _settings.GoldRefreshSeconds;
        ClipboardLimitSlider.Value = _settings.ClipboardHistoryLimit;

        UpdateIntervalTexts();

        // 语言：stored 为空表示跟随系统
        LanguageCombo.SelectedIndex = _settings.Language switch
        {
            "zh" => 1,
            "en" => 2,
            _ => 0,
        };
        LanguageHint.Text = $"当前 {_settings.Language}";

        var visible = _settings.VisibleModules;
        foreach (var (kind, box) in _moduleBoxes)
        {
            box.IsChecked = visible.Contains(kind);
        }

        VersionText.Text = $"CoolRun for Windows · {AppVersion()}";
        UpdateFeedBox.Text = _settings.UpdateFeedUrl;
        DataPathText.Text = $"数据目录：{AppPaths.Root}";
    }

    private static string AppVersion()
    {
        var version = typeof(SettingsWindow).Assembly.GetName().Version;
        return version is null ? "dev" : $"{version.Major}.{version.Minor}.{version.Build}";
    }

    private void BuildModuleChecks()
    {
        ModuleChecks.Children.Clear();
        _moduleBoxes.Clear();

        foreach (var (kind, label) in ModuleLabels)
        {
            var box = new CheckBox
            {
                Content = label,
                FontSize = 12.5,
                Foreground = Avalonia.Media.Brushes.Gainsboro,
                Tag = kind,
            };
            box.IsCheckedChanged += OnModuleVisibilityChanged;

            _moduleBoxes[kind] = box;
            ModuleChecks.Children.Add(box);
        }
    }

    // MARK: - 变更

    private void OnLaunchAtLoginChanged(object? sender, RoutedEventArgs e)
    {
        if (_loading)
        {
            return;
        }

        var enabled = LaunchAtLoginBox.IsChecked == true;
        if (StartupRegistrar.TrySetEnabled(enabled, out var error))
        {
            _settings.LaunchAtLogin = enabled;
            return;
        }

        // 写注册表失败就把勾退回去，别让界面显示一个不生效的状态。
        _loading = true;
        LaunchAtLoginBox.IsChecked = !enabled;
        _loading = false;
        ToolTip.SetTip(LaunchAtLoginBox, error);
    }

    private void OnHideOnBlurChanged(object? sender, RoutedEventArgs e)
    {
        if (!_loading)
        {
            _settings.HideOnBlur = HideOnBlurBox.IsChecked == true;
        }
    }

    private void OnTrayGoldChanged(object? sender, RoutedEventArgs e)
    {
        if (!_loading)
        {
            _settings.ShowGoldInTray = TrayGoldBox.IsChecked == true;
        }
    }

    private void OnClipboardCaptureChanged(object? sender, RoutedEventArgs e)
    {
        if (!_loading)
        {
            _settings.ClipboardCaptureEnabled = ClipboardCaptureBox.IsChecked == true;
        }
    }

    private void OnMonitorIntervalChanged()
    {
        if (_loading)
        {
            return;
        }

        _settings.MonitorRefreshSeconds = (int)Math.Round(MonitorIntervalSlider.Value);
        UpdateIntervalTexts();
    }

    private void OnGoldIntervalChanged()
    {
        if (_loading)
        {
            return;
        }

        _settings.GoldRefreshSeconds = (int)Math.Round(GoldIntervalSlider.Value);
        UpdateIntervalTexts();
    }

    private void OnClipboardLimitChanged()
    {
        if (_loading)
        {
            return;
        }

        _settings.ClipboardHistoryLimit = (int)Math.Round(ClipboardLimitSlider.Value);
        UpdateIntervalTexts();
    }

    private void UpdateIntervalTexts()
    {
        MonitorIntervalText.Text = $"{_settings.MonitorRefreshSeconds}s";
        GoldIntervalText.Text = $"{_settings.GoldRefreshSeconds}s";
        ClipboardLimitText.Text = $"{_settings.ClipboardHistoryLimit}";
    }

    private void OnModuleVisibilityChanged(object? sender, RoutedEventArgs e)
    {
        if (_loading)
        {
            return;
        }

        var selected = _moduleBoxes
            .Where(pair => pair.Value.IsChecked == true)
            .Select(pair => pair.Key)
            .OrderBy(kind => (int)kind)
            .ToList();

        // 一个都不选会让导航栏空掉，直接拒绝并回勾当前这个。
        if (selected.Count == 0)
        {
            _loading = true;
            if (sender is CheckBox { Tag: ModuleKind kind })
            {
                _moduleBoxes[kind].IsChecked = true;
            }
            _loading = false;
            return;
        }

        _settings.VisibleModules = selected;
    }

    private void OnLanguageChanged(object? sender, SelectionChangedEventArgs e)
    {
        if (_loading)
        {
            return;
        }

        if (LanguageCombo.SelectedItem is not ComboBoxItem { Tag: string tag })
        {
            return;
        }

        _settings.Language = tag == "auto" ? DefaultLanguage() : tag;
        LanguageHint.Text = $"当前 {_settings.Language}";
    }

    private static string DefaultLanguage() =>
        System.Globalization.CultureInfo.CurrentUICulture.TwoLetterISOLanguageName
            .Equals("zh", StringComparison.OrdinalIgnoreCase)
            ? "zh"
            : "en";

    private void OnCloseClicked(object? sender, RoutedEventArgs e) => Close();

    // MARK: - 更新

    /// <summary>查到但还没装的版本；非 null 时按钮变成「安装 x.y.z」。</summary>
    private UpdateInfo? _pendingUpdate;

    private void OnUpdateFeedChanged(object? sender, TextChangedEventArgs e)
    {
        if (_loading)
        {
            return;
        }

        _settings.UpdateFeedUrl = UpdateFeedBox.Text ?? string.Empty;

        // 换了地址，之前查到的结果就作废了
        _pendingUpdate = null;
        CheckUpdateButton.Content = "检查更新";
        UpdateStatusText.Text = string.Empty;
    }

    private async void OnCheckUpdateClicked(object? sender, RoutedEventArgs e)
    {
        if (_pendingUpdate is { } ready)
        {
            await InstallAsync(ready);
            return;
        }

        var feed = _settings.UpdateFeedUrl;
        if (string.IsNullOrWhiteSpace(feed))
        {
            UpdateStatusText.Text = "先填更新源地址。";
            return;
        }

        CheckUpdateButton.IsEnabled = false;
        UpdateStatusText.Text = "检查中…";
        try
        {
            var info = await UpdateService.CheckAsync(feed);
            if (info is null)
            {
                UpdateStatusText.Text = $"已是最新版本（{UpdateService.CurrentVersion}）。";
                return;
            }

            _pendingUpdate = info;
            CheckUpdateButton.Content = $"安装 {info.Version}";
            UpdateStatusText.Text = $"发现新版本 {info.Version}，点按钮下载安装。";
        }
        catch (Exception ex)
        {
            UpdateStatusText.Text = $"检查失败：{ex.Message}";
        }
        finally
        {
            CheckUpdateButton.IsEnabled = true;
        }
    }

    private async Task InstallAsync(UpdateInfo info)
    {
        CheckUpdateButton.IsEnabled = false;
        try
        {
            var progress = new Progress<double>(p => UpdateStatusText.Text = $"下载中 {p * 100:F0}%");
            var path = await UpdateService.DownloadAsync(info, progress);

            UpdateStatusText.Text = "安装程序已就绪，CoolRun 即将退出并更新…";
            UpdateService.LaunchInstaller(path);

            // 安装器要覆盖的正是当前在跑的 exe，先让出文件锁再退出
            await Task.Delay(600);
            (Application.Current?.ApplicationLifetime as IClassicDesktopStyleApplicationLifetime)?.Shutdown();
        }
        catch (Exception ex)
        {
            UpdateStatusText.Text = $"更新失败：{ex.Message}";
            CheckUpdateButton.IsEnabled = true;
        }
    }
}
