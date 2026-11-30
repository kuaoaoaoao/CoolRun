using System;
using System.Collections.Generic;
using System.Linq;
using CoolRun.Core;

namespace CoolRun.Services;

public sealed class ClipboardEntry
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Text { get; set; } = "";
    public bool IsPinned { get; set; }
    public DateTimeOffset CapturedAt { get; set; } = DateTimeOffset.Now;

    /// <summary>一行预览：换行压成空格，过长截断。</summary>
    public string Preview
    {
        get
        {
            var flat = Text.Replace("\r", " ").Replace("\n", " ").Trim();
            return flat.Length > 80 ? flat[..80] + "…" : flat;
        }
    }

    /// <summary>大致判断内容类型，用于列表上给个小标记。</summary>
    public string KindLabel
    {
        get
        {
            var trimmed = Text.Trim();
            if (trimmed.Length == 0)
            {
                return "";
            }

            if (trimmed.StartsWith("http://", StringComparison.OrdinalIgnoreCase) ||
                trimmed.StartsWith("https://", StringComparison.OrdinalIgnoreCase))
            {
                return "链接";
            }

            if (trimmed.StartsWith('{') || trimmed.StartsWith('['))
            {
                return "JSON";
            }

            if (trimmed.Length > 200)
            {
                return "长文";
            }

            return "文本";
        }
    }
}

/// <summary>
/// 剪贴板历史。对齐 macOS 版 ClipboardHistoryStore 的口径：
/// 重复内容不重复入栈（提到最前）、置顶项不被容量裁剪、上限可配。
/// </summary>
public sealed class ClipboardStore
{
    public static readonly ClipboardStore Shared = new();

    private readonly JsonStore<ClipboardArchive> _store = new("clipboard.json");
    private ClipboardArchive _data;
    private string? _lastText;

    private ClipboardStore()
    {
        _data = _store.Load();
        _lastText = _data.Entries.FirstOrDefault()?.Text;
    }

    public IReadOnlyList<ClipboardEntry> Entries => _data.Entries;

    /// <summary>
    /// 记一条新内容。返回 true 表示确实是新内容（调用方可以据此刷新列表）。
    /// 和上一条完全相同的内容直接跳过——很多应用会在复制时重复写剪贴板。
    /// </summary>
    public bool Capture(string text)
    {
        if (!AppSettings.Shared.ClipboardCaptureEnabled)
        {
            return false;
        }

        if (string.IsNullOrWhiteSpace(text))
        {
            return false;
        }

        if (_lastText == text)
        {
            return false;
        }
        _lastText = text;

        var existing = _data.Entries.FirstOrDefault(entry => entry.Text == text);
        if (existing is not null)
        {
            existing.CapturedAt = Clock.Now;
            _data.Entries.Remove(existing);
            _data.Entries.Insert(0, existing);
            Trim();
            Persist();
            return true;
        }

        _data.Entries.Insert(0, new ClipboardEntry { Text = text, CapturedAt = Clock.Now });
        Trim();
        Persist();
        return true;
    }

    public void TogglePin(Guid id)
    {
        var entry = _data.Entries.FirstOrDefault(item => item.Id == id);
        if (entry is null)
        {
            return;
        }

        entry.IsPinned = !entry.IsPinned;
        Persist();
    }

    public void Delete(Guid id)
    {
        _data.Entries.RemoveAll(item => item.Id == id);
        Persist();
    }

    public void ClearUnpinned()
    {
        _data.Entries.RemoveAll(item => !item.IsPinned);
        Persist();
    }

    /// <summary>按关键词过滤：置顶优先，其余按时间倒序。</summary>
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

    /// <summary>裁到上限，但置顶项不计入淘汰范围。</summary>
    private void Trim()
    {
        var limit = AppSettings.Shared.ClipboardHistoryLimit;
        if (_data.Entries.Count <= limit)
        {
            return;
        }

        var pinned = _data.Entries.Where(entry => entry.IsPinned).ToList();
        var unpinned = _data.Entries.Where(entry => !entry.IsPinned).ToList();

        var keepUnpinned = Math.Max(0, limit - pinned.Count);
        if (unpinned.Count > keepUnpinned)
        {
            unpinned = unpinned.Take(keepUnpinned).ToList();
        }

        _data.Entries = pinned.Concat(unpinned)
            .OrderByDescending(entry => entry.IsPinned)
            .ThenByDescending(entry => entry.CapturedAt)
            .ToList();
    }

    private void Persist() => _store.Save(_data);

    private sealed class ClipboardArchive
    {
        public int Version { get; set; } = 1;
        public List<ClipboardEntry> Entries { get; set; } = [];
    }
}
