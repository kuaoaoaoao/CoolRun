using System;
using System.Diagnostics;

namespace CoolRun.Services;

/// <summary>
/// 开机自启。Windows 上写 HKCU\...\Run（当前用户，不需要管理员权限）。
///
/// 走 reg.exe 而不是 Microsoft.Win32.Registry 包：本机 NuGet 缓存不可写，
/// 加包会卡住构建；reg.exe 是系统自带的，行为一样可靠。
/// 非 Windows 一律返回 false 并给出原因，让设置页把勾退回去。
/// </summary>
public static class StartupRegistrar
{
    private const string RunKeyPath = @"HKCU\Software\Microsoft\Windows\CurrentVersion\Run";
    private const string ValueName = "CoolRun";

    public static bool TrySetEnabled(bool enabled, out string? error)
    {
        error = null;

        if (!OperatingSystem.IsWindows())
        {
            error = "仅 Windows 支持开机自启。";
            return false;
        }

        if (enabled)
        {
            var exe = Environment.ProcessPath;
            if (string.IsNullOrEmpty(exe))
            {
                error = "取不到程序路径。";
                return false;
            }

            var (ok, message) = Run(
                ["add", RunKeyPath, "/v", ValueName, "/t", "REG_SZ", "/d", $"\"{exe}\"", "/f"]);

            if (!ok)
            {
                error = message;
            }

            return ok;
        }

        var (deleted, deleteMessage) = Run(["delete", RunKeyPath, "/v", ValueName, "/f"]);
        if (!deleted)
        {
            error = deleteMessage;
        }

        return deleted;
    }

    private static (bool Ok, string? Message) Run(string[] arguments)
    {
        try
        {
            var startInfo = new ProcessStartInfo("reg.exe")
            {
                UseShellExecute = false,
                CreateNoWindow = true,
                RedirectStandardOutput = true,
                RedirectStandardError = true,
            };

            foreach (var argument in arguments)
            {
                startInfo.ArgumentList.Add(argument);
            }

            using var process = Process.Start(startInfo);
            if (process is null)
            {
                return (false, "无法启动 reg.exe。");
            }

            var stderr = process.StandardError.ReadToEnd();
            process.WaitForExit(5000);

            if (process.ExitCode == 0)
            {
                return (true, null);
            }

            return (false, string.IsNullOrWhiteSpace(stderr)
                ? $"reg.exe 返回 {process.ExitCode}"
                : stderr.Trim());
        }
        catch (Exception ex)
        {
            return (false, ex.Message);
        }
    }
}
