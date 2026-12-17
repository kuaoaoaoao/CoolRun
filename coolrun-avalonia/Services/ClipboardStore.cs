using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using CoolRun.Core;

namespace CoolRun.Services;

public enum ClipboardKind
{
    Text,
    Image,
    Files,
}

public sealed class ClipboardEntry
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Text { get; set; } = "";
    public bool IsPinned { get; set; }
    public DateTimeOffset CapturedAt { get; set; } = DateTimeOffset.Now;
    public string? ImageFileName { get; set; }
    public int? ImageWidth { get; set; }
    public int? ImageHeight { get; set; }
    public List<string>? FilePaths { get; set; }

    public ClipboardKind Kind
    {
        get
        {
            if (FilePaths is { Count: > 0 }) return ClipboardKind.Files;
            if (!string.IsNullOrEmpty(ImageFileName)) return ClipboardKind.Image;
            return ClipboardKind.Text;
        }
    }

    /// <summary>去重键：与核心 ClipboardHistoryEntry 的 dedupeKey 规则一致。</summary>
    public string DedupeKey => Kind switch
    {
        ClipboardKind.Files => "files:" + string.Join("\n", (FilePaths ?? []).OrderBy(path => path, StringComparer.Ordinal)),
        ClipboardKind.Image => "image:" + (ImageFileName ?? ""),
        _ => "text:" + Text,
    };

    /// <summary>一行预览：换行压成空格，过长截断。</summary>
    public string Preview
    {
        get
        {
            var flat = Text.Replace("\r", " ").Replace("\n", " ").Trim();
            return flat.Length > 80 ? flat[..80] + "…" : flat;
        }
    }

    public string KindLabel => Kind switch
    {
        ClipboardKind.Image => "图片",
        ClipboardKind.Files => "文件",
        _ => ClassifyText(Text),
    };

    private static string ClassifyText(string text)
    {
        var trimmed = text.Trim();
        if (trimmed.Length == 0) return "";
        if (trimmed.StartsWith("http://", StringComparison.OrdinalIgnoreCase) ||
            trimmed.StartsWith("https://", StringComparison.OrdinalIgnoreCase)) return "链接";
        if (trimmed.StartsWith('{') || trimmed.StartsWith('[')) return "JSON";
        if (trimmed.StartsWith("$ ") || trimmed.StartsWith("sudo ") || trimmed.StartsWith("git ")) return "命令";
        if (trimmed.Length > 200) return "长文";
        return "文本";
    }
}

/// <summary>
/// 剪贴板历史。对齐 macOS / Swift 核心规则：
/// 去重、置顶优先、可调条数、未固定媒体按保留天数过期、文本 64KB 截断、图片 1600px 落盘。
/// </summary>
public sealed class ClipboardStore
{
    public static readonly ClipboardStore Shared = new();

    public const int EntryLimit = 200;
    public const int TextByteLimit = 64 * 1024;
    public const int ImageMaxPixelDimension = 1600;
    public const int ImageByteLimit = 8 * 1024 * 1024;

    private readonly JsonStore<ClipboardArchive> _store = new("clipboard.json");
    private ClipboardArchive _data;
    private string? _lastText;
    private string? _lastMediaKey;

    private ClipboardStore()
    {
        _data = _store.Load();
        _lastText = _data.Entries.FirstOrDefault()?.Text;
        PruneExpired();
    }

    public IReadOnlyList<ClipboardEntry> Entries => _data.Entries;

    public string ImagesDirectory => AppPaths.Directory("clipboard_images");

    public string? ImagePath(ClipboardEntry entry) =>
        string.IsNullOrEmpty(entry.ImageFileName) ? null : Path.Combine(ImagesDirectory, entry.ImageFileName);

    public bool Capture(string text)
    {
        if (!AppSettings.Shared.ClipboardCaptureEnabled) return false;
        if (string.IsNullOrWhiteSpace(text)) return false;
        if (_lastText == text) return false;
        _lastText = text;
        _lastMediaKey = null;

        var clamped = ClampText(text);
        return Insert(new ClipboardEntry { Text = clamped, CapturedAt = Clock.Now });
    }

    public bool CaptureFiles(IEnumerable<string> paths)
    {
        if (!AppSettings.Shared.ClipboardCaptureEnabled) return false;
        var list = paths.Where(path => !string.IsNullOrWhiteSpace(path)).Select(Path.GetFullPath).Distinct().ToList();
        if (list.Count == 0) return false;
        var key = "files:" + string.Join("\n", list.OrderBy(path => path, StringComparer.Ordinal));
        if (_lastMediaKey == key) return false;
        _lastMediaKey = key;
        _lastText = null;
        var text = string.Join(", ", list.Select(Path.GetFileName));
        return Insert(new ClipboardEntry
        {
            Text = text,
            FilePaths = list,
            CapturedAt = Clock.Now,
        });
    }

    public bool CaptureImage(byte[] data)
    {
        if (!AppSettings.Shared.ClipboardCaptureEnabled) return false;
        if (data.Length == 0 || data.Length > ImageByteLimit) return false;
        var hash = Convert.ToHexString(SHA256.HashData(data))[..16].ToLowerInvariant();
        var fileName = hash + ".png";
        var key = "image:" + fileName;
        if (_lastMediaKey == key) return false;
        _lastMediaKey = key;
        _lastText = null;
        var path = Path.Combine(ImagesDirectory, fileName);
        if (!File.Exists(path))
        {
            try { File.WriteAllBytes(path, data); }
            catch { return false; }
        }
        var (width, height) = ReadPngSize(data);
        var label = width > 0 && height > 0 ? $"Image {width}×{height}" : "Image";
        return Insert(new ClipboardEntry
        {
            Text = label,
            ImageFileName = fileName,
            ImageWidth = width > 0 ? width : null,
            ImageHeight = height > 0 ? height : null,
            CapturedAt = Clock.Now,
        });
    }

    public void TogglePin(Guid id)
    {
        var entry = _data.Entries.FirstOrDefault(item => item.Id == id);
        if (entry is null) return;
        entry.IsPinned = !entry.IsPinned;
        Persist();
    }

    public void Delete(Guid id)
    {
        var entry = _data.Entries.FirstOrDefault(item => item.Id == id);
        if (entry is not null) DeleteImageFile(entry);
        _data.Entries.RemoveAll(item => item.Id == id);
        Persist();
    }

    public void ClearUnpinned()
    {
        foreach (var entry in _data.Entries.Where(item => !item.IsPinned)) DeleteImageFile(entry);
        _data.Entries.RemoveAll(item => !item.IsPinned);
        Persist();
    }

    public void ClearUnpinnedMedia()
    {
        var removed = _data.Entries.Where(item => !item.IsPinned && item.Kind != ClipboardKind.Text).ToList();
        foreach (var entry in removed) DeleteImageFile(entry);
        _data.Entries.RemoveAll(item => !item.IsPinned && item.Kind != ClipboardKind.Text);
        Persist();
    }

    public int PruneExpired(DateTimeOffset? now = null)
    {
        var days = AppSettings.Shared.ClipboardRetentionDays;
        if (days <= 0) return 0;
        var cutoff = (now ?? DateTimeOffset.Now).AddDays(-days);
        var expired = _data.Entries
            .Where(item => !item.IsPinned && item.Kind != ClipboardKind.Text && item.CapturedAt < cutoff)
            .ToList();
        if (expired.Count == 0) return 0;
        foreach (var entry in expired) DeleteImageFile(entry);
        _data.Entries.RemoveAll(expired.Contains);
        Persist();
        return expired.Count;
    }

    public List<ClipboardEntry> Query(string? keyword = null)
    {
        IEnumerable<ClipboardEntry> source = _data.Entries;
        if (!string.IsNullOrWhiteSpace(keyword))
        {
            var needle = keyword.Trim();
            source = source.Where(entry => entry.Text.Contains(needle, StringComparison.OrdinalIgnoreCase));
        }
        return source
            .OrderByDescending(entry => entry.IsPinned)
            .ThenByDescending(entry => entry.CapturedAt)
            .ToList();
    }

    private bool Insert(ClipboardEntry entry)
    {
        var existing = _data.Entries.FirstOrDefault(item => item.DedupeKey == entry.DedupeKey);
        if (existing is not null)
        {
            existing.CapturedAt = entry.CapturedAt;
            _data.Entries.Remove(existing);
            _data.Entries.Insert(0, existing);
            Trim();
            Persist();
            return true;
        }

        _data.Entries.Insert(0, entry);
        Trim();
        Persist();
        return true;
    }

    private void Trim()
    {
        var limit = AppSettings.Shared.ClipboardHistoryLimit;
        if (_data.Entries.Count <= limit) return;

        var pinned = _data.Entries.Where(entry => entry.IsPinned).ToList();
        var unpinned = _data.Entries.Where(entry => !entry.IsPinned).ToList();
        var keepUnpinned = Math.Max(0, limit - pinned.Count);
        var dropped = unpinned.Skip(keepUnpinned).ToList();
        foreach (var entry in dropped) DeleteImageFile(entry);
        unpinned = unpinned.Take(keepUnpinned).ToList();

        _data.Entries = pinned.Concat(unpinned)
            .OrderByDescending(entry => entry.IsPinned)
            .ThenByDescending(entry => entry.CapturedAt)
            .ToList();
    }

    private void DeleteImageFile(ClipboardEntry entry)
    {
        if (ImagePath(entry) is { } path && File.Exists(path))
        {
            try { File.Delete(path); } catch { }
        }
    }

    private static string ClampText(string text)
    {
        var bytes = Encoding.UTF8.GetBytes(text);
        if (bytes.Length <= TextByteLimit) return text;
        return Encoding.UTF8.GetString(bytes, 0, TextByteLimit) + "\n…";
    }

    private static (int Width, int Height) ReadPngSize(byte[] data)
    {
        if (data.Length < 24) return (0, 0);
        if (data[0] != 0x89 || data[1] != 0x50 || data[2] != 0x4E || data[3] != 0x47) return (0, 0);
        var width = (data[16] << 24) | (data[17] << 16) | (data[18] << 8) | data[19];
        var height = (data[20] << 24) | (data[21] << 16) | (data[22] << 8) | data[23];
        return (width, height);
    }

    private void Persist() => _store.Save(_data);

    private sealed class ClipboardArchive
    {
        public List<ClipboardEntry> Entries { get; set; } = [];
    }
}
