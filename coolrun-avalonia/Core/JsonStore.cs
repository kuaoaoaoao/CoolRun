using System;
using System.Collections.Generic;
using System.IO;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace CoolRun.Core;

/// <summary>
/// 把一个 JSON 文件当小型数据库用：整文件读写、原子落盘、损坏时保留备份。
///
/// 对齐 macOS 版 <c>GoldDataStorage</c> 的口径——写临时文件再 rename，
/// 中途崩溃不会把原文件写成半截。读取失败时把坏文件改名留证，然后返回默认值，
/// 不让一个坏 JSON 把整个模块打死。
/// </summary>
public sealed class JsonStore<T> where T : class, new()
{
    private static readonly JsonSerializerOptions Options = new()
    {
        WriteIndented = true,
        DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull,
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        PropertyNameCaseInsensitive = true,
        Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
    };

    private readonly string _path;

    public JsonStore(string fileName)
    {
        _path = AppPaths.File(fileName);
    }

    public string Path => _path;

    /// <summary>上一次读或写失败的原因；成功时为 null。</summary>
    public string? LastError { get; private set; }

    public T Load()
    {
        try
        {
            if (!File.Exists(_path))
            {
                return new T();
            }

            var json = File.ReadAllText(_path);
            if (string.IsNullOrWhiteSpace(json))
            {
                return new T();
            }

            return JsonSerializer.Deserialize<T>(json, Options) ?? new T();
        }
        catch (Exception error)
        {
            LastError = error.Message;
            QuarantineCorruptFile();
            return new T();
        }
    }

    public bool Save(T value)
    {
        try
        {
            var directory = System.IO.Path.GetDirectoryName(_path);
            if (!string.IsNullOrEmpty(directory))
            {
                System.IO.Directory.CreateDirectory(directory);
            }

            var json = JsonSerializer.Serialize(value, Options);
            var temporary = _path + ".tmp";
            File.WriteAllText(temporary, json);

            // 目标存在时 File.Move 默认不覆盖，先删再移，保证原子替换
            if (File.Exists(_path))
            {
                File.Replace(temporary, _path, null);
            }
            else
            {
                File.Move(temporary, _path);
            }

            LastError = null;
            return true;
        }
        catch (Exception error)
        {
            LastError = error.Message;
            return false;
        }
    }

    private void QuarantineCorruptFile()
    {
        try
        {
            if (File.Exists(_path))
            {
                File.Move(_path, _path + $".corrupt-{DateTime.Now:yyyyMMddHHmmss}", overwrite: true);
            }
        }
        catch
        {
            // 留证失败不影响主流程
        }
    }
}

/// <summary>给记录类型提供一份稳定的时间戳，避免各处重复写 DateTime.Now。</summary>
public static class Clock
{
    public static DateTimeOffset Now => DateTimeOffset.Now;

    /// <summary>ISO-8601 往返格式，用于需要人读又不想丢精度的落盘字段。</summary>
    public static string Stamp(DateTimeOffset value) => value.ToString("O");
}
