using System;
using System.Diagnostics;
using System.IO;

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

        if (OperatingSystem.IsLinux())
        {
            return TrySetLinuxEnabled(enabled, out error);
        }

        if (!OperatingSystem.IsWindows())
        {
            error = "当前平台不支持开机自启。";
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

    private static bool TrySetLinuxEnabled(bool enabled, out string? error)
    {
        error = null;
        var configHome = Environment.GetEnvironmentVariable("XDG_CONFIG_HOME");
        if (string.IsNullOrWhiteSpace(configHome))
        {
            configHome = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), ".config");
        }
        var autostartDir = Path.Combine(configHome, "autostart");
        var desktopFile = Path.Combine(autostartDir, "coolrun.desktop");

        if (!enabled)
        {
            if (File.Exists(desktopFile)) File.Delete(desktopFile);
            return true;
        }

        var exe = Environment.ProcessPath;
        if (string.IsNullOrEmpty(exe))
        {
            error = "取不到程序路径。";
            return false;
        }

        try
        {
            Directory.CreateDirectory(autostartDir);
            var content = $"""
                [Desktop Entry]
                Type=Application
                Name=CoolRun
                Comment=CoolRun desktop utility
                Exec="{exe}"
                Terminal=false
                X-GNOME-Autostart-enabled=true
                """;
            File.WriteAllText(desktopFile, content);
            return true;
        }
        catch (Exception ex)
        {
            error = ex.Message;
            return false;
        }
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
