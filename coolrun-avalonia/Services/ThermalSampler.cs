using System;
using System.Runtime.Versioning;
using System.Threading.Tasks;

namespace CoolRun.Services;

/// <summary>
/// CPU 温度采样。
///
/// Windows 上没有统一的温度 API，能走的路只有两条：WMI 的
/// <c>MSAcpi_ThermalZoneTemperature</c>，或者 LibreHardwareMonitor 那套要装内核驱动的方案。
/// 后者需要管理员权限，而 CoolRun 是 user 级安装（装个托盘小工具不该弹 UAC），所以走 WMI。
///
/// 代价是覆盖率：笔记本和一部分主板会暴露这个 WMI 类，不少台式机主板压根不实现，
/// 那就读不到，界面留空。这比为了一个温度值去要管理员权限合理。
///
/// 查一次 WMI 要几百毫秒，所以放后台线程、30 秒节流，UI 只读缓存值。
/// </summary>
public static class ThermalSampler
{
    private static readonly TimeSpan Interval = TimeSpan.FromSeconds(30);
    private static readonly object Gate = new();

    private static double? _latest;
    private static DateTimeOffset _fetchedAt = DateTimeOffset.MinValue;
    private static bool _busy;

    /// <summary>最近一次读到的温度（℃，多个热区取最高）；读不到时为 null。</summary>
    public static double? Latest => _latest;

    /// <summary>请求一次采样。节流到 30 秒、同一时刻只跑一个查询，不阻塞调用方。</summary>
    public static void RequestRefresh()
    {
        if (!OperatingSystem.IsWindows())
        {
            return;
        }

        lock (Gate)
        {
            if (_busy || DateTimeOffset.UtcNow - _fetchedAt < Interval)
            {
                return;
            }
            _busy = true;
        }

        _ = Task.Run(() =>
        {
            double? celsius = null;

            // 平台判断在这里再写一次：分析器只认同一方法内的守卫，
            // 外层那次 IsWindows() 管不到线程池上跑的这段。
            if (OperatingSystem.IsWindows())
            {
                try
                {
                    celsius = ReadWmiTemperature();
                }
                catch
                {
                    // 读不到就算了。这个 WMI 类在很多机器上不存在，
                    // 不该让监控页跟着一起挂。
                }
            }

            lock (Gate)
            {
                _latest = celsius;
                _fetchedAt = DateTimeOffset.UtcNow;
                _busy = false;
            }
        });
    }

    [SupportedOSPlatform("windows")]
    private static double? ReadWmiTemperature()
    {
        using var searcher = new System.Management.ManagementObjectSearcher(
            @"root\WMI",
            "SELECT CurrentTemperature FROM MSAcpi_ThermalZoneTemperature");

        double? hottest = null;
        foreach (var zone in searcher.Get())
        {
            using (zone)
            {
                if (zone["CurrentTemperature"] is not { } raw)
                {
                    continue;
                }

                // 单位是 0.1 开尔文
                var celsius = Convert.ToDouble(raw) / 10.0 - 273.15;
                if (celsius is < -20 or > 150)
                {
                    continue;
                }

                if (hottest is null || celsius > hottest)
                {
                    hottest = celsius;
                }
            }
        }

        return hottest;
    }
}
