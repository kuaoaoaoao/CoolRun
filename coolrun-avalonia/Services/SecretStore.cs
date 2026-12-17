using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.Json;
using CoolRun.Core;

namespace CoolRun.Services;

/// <summary>
/// 密钥存储：Windows 使用 DPAPI（当前用户范围），Linux / macOS 退化为权限 0600 的本地文件。
/// 与 macOS / iOS 的 Keychain 对应，API Key 不进入 settings.json。
/// </summary>
public static class SecretStore
{
    private static readonly object Gate = new();

    private static string FilePath => AppPaths.File("secrets.json");

    public static string Get(string key)
    {
        lock (Gate)
        {
            var values = Load();
            if (!values.TryGetValue(key, out var encoded) || string.IsNullOrEmpty(encoded))
            {
                return string.Empty;
            }
            try
            {
                var bytes = Convert.FromBase64String(encoded);
                var plain = OperatingSystem.IsWindows() ? UnprotectWindows(bytes) : bytes;
                return Encoding.UTF8.GetString(plain);
            }
            catch
            {
                return string.Empty;
            }
        }
    }

    public static void Set(string key, string value)
    {
        lock (Gate)
        {
            var values = Load();
            if (string.IsNullOrEmpty(value))
            {
                values.Remove(key);
            }
            else
            {
                var bytes = Encoding.UTF8.GetBytes(value);
                var stored = OperatingSystem.IsWindows() ? ProtectWindows(bytes) : bytes;
                values[key] = Convert.ToBase64String(stored);
            }
            Save(values);
        }
    }

    private static Dictionary<string, string> Load()
    {
        try
        {
            if (!File.Exists(FilePath)) return [];
            return JsonSerializer.Deserialize<Dictionary<string, string>>(File.ReadAllText(FilePath)) ?? [];
        }
        catch
        {
            return [];
        }
    }

    private static void Save(Dictionary<string, string> values)
    {
        var json = JsonSerializer.Serialize(values);
        var temp = FilePath + ".tmp";
        File.WriteAllText(temp, json);
        if (File.Exists(FilePath)) File.Replace(temp, FilePath, null);
        else File.Move(temp, FilePath);
        if (!OperatingSystem.IsWindows())
        {
            try { File.SetUnixFileMode(FilePath, UnixFileMode.UserRead | UnixFileMode.UserWrite); } catch { }
        }
    }

    // MARK: - Windows DPAPI

    [StructLayout(LayoutKind.Sequential)]
    private struct DataBlob
    {
        public int cbData;
        public IntPtr pbData;
    }

    [DllImport("crypt32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern bool CryptProtectData(ref DataBlob pDataIn, string? szDataDescr, IntPtr pOptionalEntropy, IntPtr pvReserved, IntPtr pPromptStruct, int dwFlags, out DataBlob pDataOut);

    [DllImport("crypt32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern bool CryptUnprotectData(ref DataBlob pDataIn, IntPtr ppszDataDescr, IntPtr pOptionalEntropy, IntPtr pvReserved, IntPtr pPromptStruct, int dwFlags, out DataBlob pDataOut);

    [DllImport("kernel32.dll")]
    private static extern IntPtr LocalFree(IntPtr hMem);

    private static byte[] ProtectWindows(byte[] plain)
    {
        var input = ToBlob(plain);
        try
        {
            if (!CryptProtectData(ref input, null, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, 0, out var output))
            {
                throw new InvalidOperationException("DPAPI encrypt failed");
            }
            try { return FromBlob(output); }
            finally { LocalFree(output.pbData); }
        }
        finally
        {
            Marshal.FreeHGlobal(input.pbData);
        }
    }

    private static byte[] UnprotectWindows(byte[] encrypted)
    {
        var input = ToBlob(encrypted);
        try
        {
            if (!CryptUnprotectData(ref input, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, 0, out var output))
            {
                throw new InvalidOperationException("DPAPI decrypt failed");
            }
            try { return FromBlob(output); }
            finally { LocalFree(output.pbData); }
        }
        finally
        {
            Marshal.FreeHGlobal(input.pbData);
        }
    }

    private static DataBlob ToBlob(byte[] data)
    {
        var ptr = Marshal.AllocHGlobal(data.Length);
        Marshal.Copy(data, 0, ptr, data.Length);
        return new DataBlob { cbData = data.Length, pbData = ptr };
    }

    private static byte[] FromBlob(DataBlob blob)
    {
        var result = new byte[blob.cbData];
        Marshal.Copy(blob.pbData, result, 0, blob.cbData);
        return result;
    }
}
