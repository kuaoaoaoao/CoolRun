using System;
using System.Collections.Generic;
using System.Linq;
using CoolRun.Core;

namespace CoolRun.Services;

public sealed class NoteGroupRecord
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Name { get; set; } = "";
    public DateTimeOffset CreatedAt { get; set; } = DateTimeOffset.Now;
    public DateTimeOffset UpdatedAt { get; set; } = DateTimeOffset.Now;
}

public sealed class NoteRecord
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Title { get; set; } = "";
    public string Body { get; set; } = "";
    public Guid? GroupId { get; set; }
    public bool IsPinned { get; set; }
    public DateTimeOffset CreatedAt { get; set; } = DateTimeOffset.Now;
    public DateTimeOffset UpdatedAt { get; set; } = DateTimeOffset.Now;

    /// <summary>列表里显示的一行摘要：取正文首行，过长截断。</summary>
    public string Preview
    {
        get
        {
            var source = string.IsNullOrWhiteSpace(Body) ? Title : Body;
            var line = source.Split('\n').FirstOrDefault()?.Trim() ?? "";
            return line.Length > 60 ? line[..60] + "…" : line;
        }
    }
}

/// <summary>分组过滤：全部 / 未分组 / 指定分组。</summary>
public readonly record struct NoteFilter(Guid? GroupId, bool All)
{
    public static NoteFilter AllNotes => new(null, true);
    public static NoteFilter Ungrouped => new(null, false);
    public static NoteFilter Group(Guid id) => new(id, false);
}

/// <summary>
/// 备忘录存储。数据模型对齐 macOS 版 NotesStore（NoteRecord / NoteGroupRecord），
/// 落盘走 <see cref="JsonStore{T}"/> 的原子写入。
/// </summary>
public sealed class NotesStore
{
    public static readonly NotesStore Shared = new();

    private readonly JsonStore<NotesArchive> _store = new("notes.json");
    private NotesArchive _data;

    private NotesStore()
    {
        _data = _store.Load();
    }

    public string? LastError => _store.LastError;

    public IReadOnlyList<NoteGroupRecord> Groups => _data.Groups;

    public IReadOnlyList<NoteRecord> Notes => _data.Notes;

    // MARK: - 笔记

    public NoteRecord Add(string title, string body, Guid? groupId)
    {
        var now = Clock.Now;
        var note = new NoteRecord
        {
            Title = title,
            Body = body,
            GroupId = groupId,
            CreatedAt = now,
            UpdatedAt = now,
        };

        _data.Notes.Add(note);
        Persist();
        return note;
    }

    public void Update(NoteRecord note)
    {
        var index = _data.Notes.FindIndex(item => item.Id == note.Id);
        if (index < 0)
        {
            return;
        }

        note.UpdatedAt = Clock.Now;
        _data.Notes[index] = note;
        Persist();
    }

    public void Delete(Guid id)
    {
        _data.Notes.RemoveAll(item => item.Id == id);
        Persist();
    }

    public void TogglePin(Guid id)
    {
        var note = _data.Notes.FirstOrDefault(item => item.Id == id);
        if (note is null)
        {
            return;
        }

        note.IsPinned = !note.IsPinned;
        note.UpdatedAt = Clock.Now;
        Persist();
    }

    /// <summary>按过滤条件 + 关键词取列表：置顶优先，其余按更新时间倒序。</summary>
    public List<NoteRecord> Query(NoteFilter filter, string? keyword = null)
    {
        IEnumerable<NoteRecord> source = _data.Notes;

        if (!filter.All)
        {
            source = filter.GroupId is { } groupId
                ? source.Where(note => note.GroupId == groupId)
                : source.Where(note => note.GroupId is null);
        }

        if (!string.IsNullOrWhiteSpace(keyword))
        {
            var needle = keyword.Trim();
            source = source.Where(note =>
                note.Title.Contains(needle, StringComparison.OrdinalIgnoreCase) ||
                note.Body.Contains(needle, StringComparison.OrdinalIgnoreCase));
        }

        return source
            .OrderByDescending(note => note.IsPinned)
            .ThenByDescending(note => note.UpdatedAt)
            .ToList();
    }

    // MARK: - 分组

    public NoteGroupRecord AddGroup(string name)
    {
        var now = Clock.Now;
        var group = new NoteGroupRecord { Name = name, CreatedAt = now, UpdatedAt = now };
        _data.Groups.Add(group);
        Persist();
        return group;
    }

    public void RenameGroup(Guid id, string name)
    {
        var group = _data.Groups.FirstOrDefault(item => item.Id == id);
        if (group is null)
        {
            return;
        }

        group.Name = name;
        group.UpdatedAt = Clock.Now;
        Persist();
    }

    /// <summary>删分组不删笔记：组内笔记退回未分组，避免用户误删内容。</summary>
    public void DeleteGroup(Guid id)
    {
        _data.Groups.RemoveAll(item => item.Id == id);
        foreach (var note in _data.Notes.Where(note => note.GroupId == id))
        {
            note.GroupId = null;
        }
        Persist();
    }

    private void Persist() => _store.Save(_data);

    private sealed class NotesArchive
    {
        public int Version { get; set; } = 1;
        public List<NoteGroupRecord> Groups { get; set; } = [];
        public List<NoteRecord> Notes { get; set; } = [];
    }
}
