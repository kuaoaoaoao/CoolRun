using System;
using System.Diagnostics;

namespace CoolRun.Services;

/// <summary>
/// 跨平台朗读：Windows 走 PowerShell + SAPI，Linux 尝试 espeak / spd-say，macOS 用 say。
/// 失败时静默忽略——没有语音引擎不影响单词卡其他功能。
/// </summary>
public static class SpeechService
{
    public static void Speak(string text)
    {
        if (string.IsNullOrWhiteSpace(text)) return;
        try
        {
            if (OperatingSystem.IsWindows())
            {
                var escaped = text.Replace("'", "''");
                Start("powershell", ["-NoProfile", "-Command", $"Add-Type -AssemblyName System.Speech; (New-Object System.Speech.Synthesis.SpeechSynthesizer).Speak('{escaped}')"]);
            }
            else if (OperatingSystem.IsMacOS())
            {
                Start("say", [text]);
            }
            else
            {
                if (!TryStart("espeak", [text]))
                {
                    TryStart("spd-say", [text]);
                }
            }
        }
        catch
        {
            // 忽略 TTS 失败
        }
    }

    private static bool TryStart(string file, string[] args)
    {
        try
        {
            return Start(file, args);
        }
        catch
        {
            return false;
        }
    }

    private static bool Start(string file, string[] args)
    {
        var info = new ProcessStartInfo(file)
        {
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
        };
        foreach (var arg in args) info.ArgumentList.Add(arg);
        return Process.Start(info) is not null;
    }
}
