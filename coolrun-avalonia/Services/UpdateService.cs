using System;
using System.Diagnostics;
using System.IO;
using System.Net.Http;
using System.Reflection;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;

namespace CoolRun.Services;

/// <summary>一个可安装的版本。</summary>
public sealed record UpdateInfo(Version Version, string Url, string? Notes);

/// <summary>
/// 自更新。
///
/// 没有引入 Velopack 之类的框架：它在 macOS 上打不了 Windows 包（vpk 会按当前平台
/// 判定目标，报 "not a mach-o executable"），而我们要的只是"有新版本就换掉自己"。
/// 这里的做法是查一个 JSON、下安装包、用 NSIS 的 /S 静默覆盖安装、然后退出。
/// NSIS 脚本的 .onInit 已经会读旧安装路径，覆盖安装不会留下两份。
///
/// 更新源是用户自己填的 URL（设置页），格式：
///   { "version": "0.2.0", "url": "https://…/CoolRun-Setup-0.2.0.exe", "notes": "…" }
/// 留空就完全不联网——不填的人不会被偷偷检查版本。
/// </summary>
public static class UpdateService
{
    private static readonly HttpClient Http = new() { Timeout = TimeSpan.FromSeconds(20) };

    /// <summary>当前运行版本（取自程序集版本，跟安装包一致）。</summary>
    public static Version CurrentVersion { get; } = ReadCurrentVersion();

    /// <summary>
    /// 查更新源。有更新的版本返回 <see cref="UpdateInfo"/>；已是最新或没配更新源返回 null。
    /// 网络/格式错误会抛异常，交给调用方显示。
    /// </summary>
    public static async Task<UpdateInfo?> CheckAsync(string? feedUrl, CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(feedUrl))
        {
            return null;
        }

        using var response = await Http.GetAsync(feedUrl.Trim(), ct);
        response.EnsureSuccessStatusCode();

        await using var stream = await response.Content.ReadAsStreamAsync(ct);
        using var document = await JsonDocument.ParseAsync(stream, cancellationToken: ct);

        var root = document.RootElement;
        var versionText = root.TryGetProperty("version", out var v) ? v.GetString() : null;
        var url = root.TryGetProperty("url", out var u) ? u.GetString() : null;

        if (!Version.TryParse(versionText, out var version) || string.IsNullOrWhiteSpace(url))
        {
            throw new InvalidDataException("更新源返回的 JSON 缺少 version 或 url。");
        }

        if (version <= CurrentVersion)
        {
            return null;
        }

        var notes = root.TryGetProperty("notes", out var n) ? n.GetString() : null;
        return new UpdateInfo(version, url!, notes);
    }

    /// <summary>下载安装包到临时目录，返回文件路径。进度是 0..1。</summary>
    public static async Task<string> DownloadAsync(
        UpdateInfo info,
        IProgress<double>? progress = null,
        CancellationToken ct = default)
    {
        var dir = Path.Combine(Path.GetTempPath(), "CoolRun-Update");
        Directory.CreateDirectory(dir);

        var target = Path.Combine(dir, $"CoolRun-Setup-{info.Version}.exe");

        using var response = await Http.GetAsync(info.Url, HttpCompletionOption.ResponseHeadersRead, ct);
        response.EnsureSuccessStatusCode();

        var total = response.Content.Headers.ContentLength ?? -1;

        await using var source = await response.Content.ReadAsStreamAsync(ct);
        await using var destination = File.Create(target);

        var buffer = new byte[81920];
        long received = 0;
        int read;
        while ((read = await source.ReadAsync(buffer, ct)) > 0)
        {
            await destination.WriteAsync(buffer.AsMemory(0, read), ct);
            received += read;
            if (total > 0)
            {
                progress?.Report((double)received / total);
            }
        }

        return target;
    }

    /// <summary>
    /// 静默运行安装包。NSIS 的 /S 不带任何界面，装完不会自己启动应用，
    /// 所以调用方应该紧接着退出，让用户重新点图标（或由这里再拉起）。
    /// </summary>
    public static void LaunchInstaller(string setupPath)
    {
        Process.Start(new ProcessStartInfo(setupPath)
        {
            UseShellExecute = true,
            Arguments = "/S",
        });
    }

    private static Version ReadCurrentVersion()
    {
        var assembly = Assembly.GetExecutingAssembly();

        var informational = assembly
            .GetCustomAttribute<AssemblyInformationalVersionAttribute>()?
            .InformationalVersion;

        // InformationalVersion 可能带 "+commitsha" 后缀
        if (!string.IsNullOrEmpty(informational))
        {
            var plus = informational.IndexOf('+');
            var clean = plus > 0 ? informational[..plus] : informational;
            if (Version.TryParse(clean, out var parsed))
            {
                return parsed;
            }
        }

        return assembly.GetName().Version ?? new Version(0, 1, 0);
    }
}
