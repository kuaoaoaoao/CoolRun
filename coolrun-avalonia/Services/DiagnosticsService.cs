using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.NetworkInformation;
using System.Threading.Tasks;
using CoolRun.Core;

namespace CoolRun.Services;

public sealed record DiagnosticItem(string Name, string Detail, bool Ok, bool Warning = false);

/// <summary>
/// 可移植诊断：网络分层、磁盘占用、Claude 环境体检。
/// 不包含 macOS 专属的电源断言 / System Data / 应用残留清理。
/// </summary>
public sealed class DiagnosticsService
{
    public static readonly DiagnosticsService Shared = new();

    public async Task<IReadOnlyList<DiagnosticItem>> RunAsync()
    {
        var items = new List<DiagnosticItem>();

        // 网络
        var available = NetworkInterface.GetIsNetworkAvailable();
        items.Add(new DiagnosticItem(
            L.T("网络接口", "Network interface", "ネットワーク", "네트워크"),
            available ? L.T("已连接", "Connected", "接続済み", "연결됨") : L.T("未连接", "Disconnected", "未接続", "연결 안 됨"),
            available));

        try
        {
            var addresses = await Dns.GetHostAddressesAsync("api.openai.com").ConfigureAwait(false);
            items.Add(new DiagnosticItem(
                L.T("DNS 解析", "DNS lookup", "DNS 解決", "DNS 조회"),
                addresses.Length > 0 ? string.Join(", ", addresses.Take(2).Select(a => a.ToString())) : L.T("无结果", "No result", "結果なし", "결과 없음"),
                addresses.Length > 0));
        }
        catch (Exception ex)
        {
            items.Add(new DiagnosticItem(L.T("DNS 解析", "DNS lookup", "DNS 解決", "DNS 조회"), ex.Message, false, true));
        }

        var proxy = Environment.GetEnvironmentVariable("HTTPS_PROXY")
                    ?? Environment.GetEnvironmentVariable("https_proxy")
                    ?? Environment.GetEnvironmentVariable("HTTP_PROXY")
                    ?? Environment.GetEnvironmentVariable("ALL_PROXY")
                    ?? Environment.GetEnvironmentVariable("all_proxy");
        items.Add(new DiagnosticItem(
            L.T("系统代理", "System proxy", "システムプロキシ", "시스템 프록시"),
            string.IsNullOrWhiteSpace(proxy) ? L.T("未设置代理环境变量", "No proxy environment variable", "プロキシ環境変数なし", "프록시 환경 변수 없음") : proxy,
            true));

        // 磁盘
        try
        {
            foreach (var drive in DriveInfo.GetDrives().Where(d => d.IsReady && d.TotalSize > 0).Take(4))
            {
                var used = drive.TotalSize - drive.AvailableFreeSpace;
                var ratio = (double)used / drive.TotalSize;
                items.Add(new DiagnosticItem(
                    $"{L.T("磁盘", "Disk", "ディスク", "디스크")} {drive.Name}",
                    $"{used / 1024.0 / 1024 / 1024:F1} / {drive.TotalSize / 1024.0 / 1024 / 1024:F1} GB ({ratio * 100:F0}%)",
                    ratio < 0.9,
                    ratio >= 0.9));
            }
        }
        catch (Exception ex)
        {
            items.Add(new DiagnosticItem(L.T("磁盘", "Disk", "ディスク", "디스크"), ex.Message, false, true));
        }

        // Claude 环境体检（只报告是否存在，不输出密钥内容）
        var apiKey = Environment.GetEnvironmentVariable("ANTHROPIC_API_KEY");
        items.Add(new DiagnosticItem(
            "ANTHROPIC_API_KEY",
            string.IsNullOrWhiteSpace(apiKey) ? L.T("未设置", "Not set", "未設定", "설정 안 됨") : L.T("已设置（已隐藏）", "Set (hidden)", "設定済み（非表示）", "설정됨(숨김)"),
            !string.IsNullOrWhiteSpace(apiKey)));

        var baseUrl = Environment.GetEnvironmentVariable("ANTHROPIC_BASE_URL");
        items.Add(new DiagnosticItem(
            "ANTHROPIC_BASE_URL",
            string.IsNullOrWhiteSpace(baseUrl) ? L.T("使用官方默认地址", "Using official default", "公式デフォルト", "공식 기본값 사용") : baseUrl,
            true));

        var claudeDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), ".claude");
        var hasClaudeDir = Directory.Exists(claudeDir);
        items.Add(new DiagnosticItem(
            L.T("Claude 配置目录", "Claude config directory", "Claude 設定ディレクトリ", "Claude 설정 폴더"),
            hasClaudeDir ? claudeDir : L.T("未找到 ~/.claude", "~/.claude not found", "~/.claude が見つかりません", "~/.claude 없음"),
            hasClaudeDir));

        var proxyVars = new[] { "HTTP_PROXY", "HTTPS_PROXY", "ALL_PROXY", "NO_PROXY" }
            .Where(name => !string.IsNullOrWhiteSpace(Environment.GetEnvironmentVariable(name)))
            .ToList();
        items.Add(new DiagnosticItem(
            L.T("代理环境变量", "Proxy environment", "プロキシ環境変数", "프록시 환경 변수"),
            proxyVars.Count == 0 ? L.T("未设置", "None", "なし", "없음") : string.Join(", ", proxyVars),
            true));

        return items;
    }
}
