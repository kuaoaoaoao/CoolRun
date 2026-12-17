using System;
using Avalonia.Controls;
using Avalonia.Media;
using CoolRun.Core;
using CoolRun.Services;

namespace CoolRun.Modules.Monitor;

/// <summary>
/// 系统监控页。数据来自 <see cref="SystemSampler"/>，刷新节奏由主窗口统一驱动，
/// 这样切到别的模块时不会继续空转采样。
/// </summary>
public partial class MonitorPage : UserControl
{
    private static readonly IBrush HealthyBrush = new SolidColorBrush(Color.FromRgb(0x33, 0xC7, 0x66));
    private static readonly IBrush WarningBrush = new SolidColorBrush(Color.FromRgb(0xF2, 0xA6, 0x26));
    private static readonly IBrush CriticalBrush = new SolidColorBrush(Color.FromRgb(0xF2, 0x4D, 0x4D));
    private static readonly IBrush AccentBrush = new SolidColorBrush(Color.FromRgb(0x4F, 0x8E, 0xF7));

    public MonitorPage()
    {
        InitializeComponent();
    }

    /// <summary>采一帧并刷新界面。主窗口按 <see cref="AppSettings.MonitorRefreshSeconds"/> 调用。</summary>
    public void Refresh()
    {
        var snapshot = SystemSampler.Shared.Sample();

        // CPU
        if (snapshot.CpuUsage is { } cpu)
        {
            CpuUsageText.Text = $"{cpu * 100:F0}%";
            CpuBar.Value = Math.Clamp(cpu, 0, 1);
            CpuBar.Foreground = HealthBrush(cpu);
        }
        else
        {
            CpuUsageText.Text = "--%";
            CpuBar.Value = 0;
            CpuBar.Foreground = AccentBrush;
        }
        CpuDetailText.Text = L.T($"{snapshot.CoreCount} 核心", $"{snapshot.CoreCount} cores", $"{snapshot.CoreCount} コア", $"{snapshot.CoreCount} 코어");

        // 内存
        if (snapshot is { MemoryUsed: { } used, MemoryTotal: { } total } && total > 0)
        {
            var ratio = (double)used / total;
            MemUsageText.Text = $"{ratio * 100:F0}%";
            MemBar.Value = ratio;
            MemBar.Foreground = HealthBrush(ratio);
            MemDetailText.Text = $"{FormatBytes(used)} / {FormatBytes(total)}";
        }
        else
        {
            MemUsageText.Text = "--%";
            MemBar.Value = 0;
            MemDetailText.Text = L.S("仅 Windows 支持");
        }

        // 磁盘
        if (snapshot.StorageTotal > 0)
        {
            var ratio = (double)snapshot.StorageUsed / snapshot.StorageTotal;
            DiskUsageText.Text = $"{ratio * 100:F0}%";
            DiskBar.Value = Math.Clamp(ratio, 0, 1);
            DiskBar.Foreground = HealthBrush(ratio);
            DiskDetailText.Text = $"{FormatBytes(snapshot.StorageUsed)} / {FormatBytes(snapshot.StorageTotal)}";
        }
        else
        {
            DiskUsageText.Text = "--%";
            DiskBar.Value = 0;
            DiskDetailText.Text = "-- / --";
        }

        // 网络 / 开机时长
        NetSpeedText.Text = $"↓ {FormatBytes(snapshot.DownloadSpeed)}/s  ↑ {FormatBytes(snapshot.UploadSpeed)}/s";
        UptimeText.Text = FormatUptime(snapshot.Uptime);

        // 温度走 WMI，异步且 30 秒节流，所以这里只是"催一下"，读到的永远是上次的值
        ThermalSampler.RequestRefresh();
        CpuLoadText.Text = ThermalSampler.Latest is { } temp ? $"{temp:F0} °C" : string.Empty;

        PlatformHintText.Text = OperatingSystem.IsWindows()
            ? string.Empty
            : L.S("当前在非 Windows 系统上预览：CPU / 内存走跨平台兜底，温度仅 Windows 可用。");
    }

    private static IBrush HealthBrush(double ratio) => ratio switch
    {
        < 0.6 => HealthyBrush,
        < 0.85 => WarningBrush,
        _ => CriticalBrush,
    };

    private static string FormatBytes(ulong bytes)
    {
        string[] units = ["B", "KB", "MB", "GB", "TB"];
        double value = bytes;
        var index = 0;
        while (value >= 1024 && index < units.Length - 1)
        {
            value /= 1024;
            index++;
        }
        return $"{value:F1} {units[index]}";
    }

    private static string FormatBytes(double bytes) => FormatBytes((ulong)Math.Max(0, bytes));

    private static string FormatUptime(TimeSpan uptime)
    {
        return uptime.Days > 0
            ? L.T($"{uptime.Days} 天 {uptime.Hours} 小时", $"{uptime.Days}d {uptime.Hours}h", $"{uptime.Days}日 {uptime.Hours}時間", $"{uptime.Days}일 {uptime.Hours}시간")
            : L.T($"{uptime.Hours} 小时 {uptime.Minutes} 分钟", $"{uptime.Hours}h {uptime.Minutes}m", $"{uptime.Hours}時間 {uptime.Minutes}分", $"{uptime.Hours}시간 {uptime.Minutes}분");
    }
}
