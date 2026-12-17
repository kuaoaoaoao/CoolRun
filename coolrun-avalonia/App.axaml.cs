using System;
using System.Threading.Tasks;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Markup.Xaml;
using Avalonia.Platform;
using CoolRun.Core;
using CoolRun.Services;
using CoolRun.Settings;

namespace CoolRun;

public class App : Application
{
    private MainWindow? _mainWindow;
    private SettingsWindow? _settingsWindow;
    private TrayIcon? _trayIcon;

    public override void Initialize()
    {
        AvaloniaXamlLoader.Load(this);
    }

    public override void OnFrameworkInitializationCompleted()
    {
        if (ApplicationLifetime is IClassicDesktopStyleApplicationLifetime desktop)
        {
            // 托盘常驻：关闭最后一个窗口不退出
            desktop.ShutdownMode = ShutdownMode.OnExplicitShutdown;

            // 打包前自检：把所有页面构造一遍，任一处 XAML 有问题都会在这里暴露。
            if (Core.SmokeRunner.IsRequested)
            {
                var failures = 0;
                foreach (var (name, error) in Core.SmokeRunner.Run())
                {
                    if (error is null)
                    {
                        Console.WriteLine($"SMOKE ok   {name}");
                    }
                    else
                    {
                        failures++;
                        Console.WriteLine($"SMOKE FAIL {name}: {error}");
                    }
                }

                Console.WriteLine(failures == 0 ? "SMOKE RESULT: PASS" : $"SMOKE RESULT: {failures} FAILED");

                // 不能在初始化过程中直接 Shutdown：托盘图标等还在收尾，
                // 排到消息循环起来之后再关，才能干净退出。
                base.OnFrameworkInitializationCompleted();
                Avalonia.Threading.Dispatcher.UIThread.Post(
                    () => desktop.Shutdown(failures == 0 ? 0 : 1),
                    Avalonia.Threading.DispatcherPriority.Background);
                return;
            }

            _mainWindow = new MainWindow();

            var icons = TrayIcon.GetIcons(this);
            if (icons is { Count: > 0 })
            {
                _trayIcon = icons[0];
            }

            // 无托盘环境（部分 Linux 桌面）时直接显示主窗口，避免启动后找不到入口。
            if (OperatingSystem.IsLinux() && (icons is null || icons.Count == 0))
            {
                _mainWindow.Show();
            }

            _ = UpdateTrayTooltipLoopAsync();
        }

        base.OnFrameworkInitializationCompleted();
    }

    private void OnTrayClicked(object? sender, EventArgs e) => ToggleMainWindow();

    private void OnToggleMenuClicked(object? sender, EventArgs e) => ToggleMainWindow();

    private void OnSettingsMenuClicked(object? sender, EventArgs e)
    {
        if (_settingsWindow is { IsVisible: true } existing)
        {
            existing.Activate();
            return;
        }

        _settingsWindow = new SettingsWindow();
        _settingsWindow.Closed += (_, _) => _settingsWindow = null;
        _settingsWindow.Show();
    }

    private void OnQuitMenuClicked(object? sender, EventArgs e)
    {
        if (ApplicationLifetime is IClassicDesktopStyleApplicationLifetime desktop)
        {
            desktop.Shutdown();
        }
    }

    private void ToggleMainWindow()
    {
        if (_mainWindow is null)
        {
            return;
        }

        if (_mainWindow.IsVisible)
        {
            _mainWindow.Hide();
            return;
        }

        PositionNearTray(_mainWindow);
        _mainWindow.Show();
        _mainWindow.Activate();
    }

    /// <summary>面板停靠到主屏工作区右下角（Windows 任务栏托盘附近）。</summary>
    private static void PositionNearTray(Window window)
    {
        var screen = window.Screens.Primary ?? (window.Screens.All.Count > 0 ? window.Screens.All[0] : null);
        if (screen is null)
        {
            return;
        }

        var area = screen.WorkingArea;
        var scale = screen.Scaling;
        var width = (int)(window.Width * scale);
        var height = (int)(window.Height * scale);
        var x = area.X + area.Width - width - (int)(12 * scale);
        var y = area.Y + area.Height - height - (int)(12 * scale);
        window.Position = new PixelPoint(Math.Max(area.X, x), Math.Max(area.Y, y));
    }

    /// <summary>后台每 2 分钟刷新金价，更新托盘悬停提示（对应 macOS 菜单栏价格）。</summary>
    private async Task UpdateTrayTooltipLoopAsync()
    {
        while (true)
        {
            if (_trayIcon is not null)
            {
                if (AppSettings.Shared.ShowGoldInTray)
                {
                    try
                    {
                        var quote = await GoldService.Shared.FetchQuoteAsync();
                        var change = quote.ChangeRatePercent is { } rate ? $" ({rate:+0.00;-0.00}%)" : "";
                        _trayIcon.ToolTipText = L.T($"CoolRun · 金价 ¥{quote.CnyPerGram:F2}/克{change}", $"CoolRun · Gold ¥{quote.CnyPerGram:F2}/g{change}", $"CoolRun · 金価格 ¥{quote.CnyPerGram:F2}/g{change}", $"CoolRun · 금 시세 ¥{quote.CnyPerGram:F2}/g{change}");
                    }
                    catch
                    {
                        // 网络失败时保持上一次提示
                    }
                }
                else
                {
                    _trayIcon.ToolTipText = "CoolRun";
                }
            }

            await Task.Delay(TimeSpan.FromMinutes(2));
        }
    }
}
