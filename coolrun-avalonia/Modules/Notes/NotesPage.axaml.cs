using System;
using System.Collections.Generic;
using System.Linq;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using CoolRun.Controls;
using CoolRun.Core;
using CoolRun.Services;

namespace CoolRun.Modules.Notes;

/// <summary>
/// 备忘录页。窄面板里列表和编辑不并排，改成「列表 ↔ 编辑」两个视图切换，
/// 和 macOS 版在小尺寸下的行为一致。
/// </summary>
public partial class NotesPage : UserControl
{
    private static readonly IBrush SecondaryBrush = new SolidColorBrush(Color.FromRgb(0xA6, 0xAB, 0xBB));
    private static readonly IBrush TertiaryBrush = new SolidColorBrush(Color.FromRgb(0x6E, 0x73, 0x83));
    private static readonly IBrush PrimaryBrush = new SolidColorBrush(Color.FromRgb(0xE8, 0xEA, 0xF0));
    private static readonly IBrush AccentBrush = new SolidColorBrush(Color.FromRgb(0x4F, 0x8E, 0xF7));
    private static readonly IBrush GoldBrush = new SolidColorBrush(Color.FromRgb(0xDB, 0x94, 0x2E));

    private readonly NotesStore _store = NotesStore.Shared;

    private NoteFilter _filter = NoteFilter.AllNotes;
    private NoteRecord? _editing;
    private bool _isNew;

    public NotesPage()
    {
        InitializeComponent();
        Reload();
    }

    /// <summary>重新拉一遍列表与分组。主窗口切到本页时调用。</summary>
    public void Reload()
    {
        BuildFilters();
        BuildList();
    }

    // MARK: - 过滤条

    private void BuildFilters()
    {
        FilterStack.Children.Clear();

        AddFilterChip(L.S("全部"), NoteFilter.AllNotes);
        AddFilterChip(L.S("未分组"), NoteFilter.Ungrouped);

        foreach (var group in _store.Groups)
        {
            var id = group.Id;
            AddFilterChip(group.Name, NoteFilter.Group(id));
        }

        var addGroupButton = new Button
        {
            Content = L.S("＋分组"),
            Classes = { "segment" },
            Padding = new Thickness(8, 3),
            Width = double.NaN,
            FontSize = 11,
            Foreground = TertiaryBrush,
        };
        addGroupButton.Click += OnAddGroupClicked;
        FilterStack.Children.Add(addGroupButton);
    }

    private void AddFilterChip(string label, NoteFilter filter)
    {
        var button = new Button
        {
            Content = label,
            Classes = { "segment" },
            Padding = new Thickness(10, 3),
            Width = double.NaN,
            FontSize = 11,
        };

        var isActive = _filter.All == filter.All && _filter.GroupId == filter.GroupId;
        button.Classes.Set("active", isActive);

        button.Click += (_, _) =>
        {
            _filter = filter;
            BuildFilters();
            BuildList();
        };

        FilterStack.Children.Add(button);
    }

    // MARK: - 列表

    private void BuildList()
    {
        NoteList.Children.Clear();

        var keyword = SearchBox.Text;
        var notes = _store.Query(_filter, keyword);

        EmptyHint.IsVisible = notes.Count == 0;
        EmptyHint.Text = string.IsNullOrWhiteSpace(keyword)
            ? L.S("还没有笔记。点「新建」写第一条。")
            : L.T($"没有匹配「{keyword.Trim()}」的笔记。", $"No notes match \"{keyword.Trim()}\".", $"「{keyword.Trim()}」に一致するメモはありません。", $"\"{keyword.Trim()}\"와 일치하는 메모가 없습니다.");

        foreach (var note in notes)
        {
            NoteList.Children.Add(BuildNoteCard(note));
        }
    }

    private Control BuildNoteCard(NoteRecord note)
    {
        var titleRow = new DockPanel();

        var title = new TextBlock
        {
            Text = string.IsNullOrWhiteSpace(note.Title) ? L.S("（无标题）") : note.Title,
            Foreground = PrimaryBrush,
            FontSize = 13,
            FontWeight = FontWeight.SemiBold,
            TextTrimming = TextTrimming.CharacterEllipsis,
        };
        titleRow.Children.Add(title);

        if (note.IsPinned)
        {
            titleRow.Children.Add(new TextBlock
            {
                Text = "★",
                Foreground = GoldBrush,
                FontSize = 11,
                Margin = new Thickness(6, 0, 0, 0),
                HorizontalAlignment = HorizontalAlignment.Right,
            });
        }

        var stack = new StackPanel { Spacing = 3 };
        stack.Children.Add(titleRow);
        stack.Children.Add(new TextBlock
        {
            Text = note.Preview,
            Foreground = SecondaryBrush,
            FontSize = 11.5,
            TextTrimming = TextTrimming.CharacterEllipsis,
        });

        var groupName = note.GroupId is { } groupId
            ? _store.Groups.FirstOrDefault(group => group.Id == groupId)?.Name
            : null;
        var stamp = note.UpdatedAt.ToLocalTime();
        var meta = stamp.Date == DateTime.Today
            ? L.T($"今天 {stamp:HH:mm}", $"Today {stamp:HH:mm}", $"今日 {stamp:HH:mm}", $"오늘 {stamp:HH:mm}")
            : stamp.ToString("yyyy-MM-dd HH:mm");
        if (!string.IsNullOrEmpty(groupName))
        {
            meta = $"{groupName} · {meta}";
        }

        stack.Children.Add(new TextBlock
        {
            Text = meta,
            Foreground = TertiaryBrush,
            FontSize = 10.5,
        });

        var card = new Border
        {
            Classes = { "card", "interactive" },
            Child = stack,
            Tag = note.Id,
        };
        card.PointerPressed += OnNoteCardPressed;

        return card;
    }

    private void OnNoteCardPressed(object? sender, PointerPressedEventArgs e)
    {
        if (sender is not Border { Tag: Guid id })
        {
            return;
        }

        var note = _store.Notes.FirstOrDefault(item => item.Id == id);
        if (note is null)
        {
            return;
        }

        OpenEditor(note, isNew: false);
    }

    // MARK: - 编辑

    private void OpenEditor(NoteRecord note, bool isNew)
    {
        _editing = note;
        _isNew = isNew;

        TitleBox.Text = note.Title;
        BodyBox.Text = note.Body;

        BuildGroupCombo(note.GroupId);

        PinButton.Content = note.IsPinned ? L.S("已置顶") : L.S("置顶");
        DeleteButton.IsVisible = !isNew;
        EditorMetaText.Text = isNew
            ? L.S("新笔记")
            : L.T(
                $"创建 {note.CreatedAt.ToLocalTime():yyyy-MM-dd HH:mm} · 更新 {note.UpdatedAt.ToLocalTime():HH:mm}",
                $"Created {note.CreatedAt.ToLocalTime():yyyy-MM-dd HH:mm} · Updated {note.UpdatedAt.ToLocalTime():HH:mm}",
                $"作成 {note.CreatedAt.ToLocalTime():yyyy-MM-dd HH:mm} · 更新 {note.UpdatedAt.ToLocalTime():HH:mm}",
                $"작성 {note.CreatedAt.ToLocalTime():yyyy-MM-dd HH:mm} · 수정 {note.UpdatedAt.ToLocalTime():HH:mm}");

        ListRoot.IsVisible = false;
        EditorRoot.IsVisible = true;
        TitleBox.Focus();
    }

    private void BuildGroupCombo(Guid? selectedGroupId)
    {
        var options = new List<ComboBoxItem> { new() { Content = L.S("未分组"), Tag = (Guid?)null } };
        foreach (var group in _store.Groups)
        {
            options.Add(new ComboBoxItem { Content = group.Name, Tag = (Guid?)group.Id });
        }

        GroupCombo.ItemsSource = options;
        GroupCombo.SelectedIndex = options.FindIndex(item => (Guid?)item.Tag == selectedGroupId);
        if (GroupCombo.SelectedIndex < 0)
        {
            GroupCombo.SelectedIndex = 0;
        }
    }

    private void OnNewClicked(object? sender, RoutedEventArgs e)
    {
        var groupId = _filter.All ? (Guid?)null : _filter.GroupId;
        OpenEditor(_store.Add("", "", groupId), isNew: true);
    }

    private void OnBackClicked(object? sender, RoutedEventArgs e)
    {
        CommitEditor();
        CloseEditor();
    }

    private void OnSaveClicked(object? sender, RoutedEventArgs e)
    {
        CommitEditor();
        CloseEditor();
    }

    private void OnPinClicked(object? sender, RoutedEventArgs e)
    {
        if (_editing is null)
        {
            return;
        }

        CommitEditor();
        _store.TogglePin(_editing.Id);
        _editing = _store.Notes.FirstOrDefault(note => note.Id == _editing.Id) ?? _editing;
        PinButton.Content = _editing.IsPinned ? L.S("已置顶") : L.S("置顶");
    }

    private void OnDeleteClicked(object? sender, RoutedEventArgs e)
    {
        if (_editing is null)
        {
            return;
        }

        _store.Delete(_editing.Id);
        CloseEditor();
    }

    /// <summary>把编辑框内容写回存储。空笔记直接丢掉，不留空条目。</summary>
    private void CommitEditor()
    {
        if (_editing is null)
        {
            return;
        }

        var title = TitleBox.Text?.Trim() ?? "";
        var body = BodyBox.Text ?? "";
        var groupId = (GroupCombo.SelectedItem as ComboBoxItem)?.Tag as Guid?;

        var isEmpty = string.IsNullOrWhiteSpace(title) && string.IsNullOrWhiteSpace(body);

        if (_isNew)
        {
            if (isEmpty)
            {
                _store.Delete(_editing.Id);
                return;
            }

            _editing.Title = title;
            _editing.Body = body;
            _editing.GroupId = groupId;
            _store.Update(_editing);
            _isNew = false;
        }
        else
        {
            if (isEmpty)
            {
                _store.Delete(_editing.Id);
                return;
            }

            _editing.Title = title;
            _editing.Body = body;
            _editing.GroupId = groupId;
            _store.Update(_editing);
        }
    }

    private void CloseEditor()
    {
        _editing = null;
        _isNew = false;
        EditorRoot.IsVisible = false;
        ListRoot.IsVisible = true;
        Reload();
    }

    // MARK: - 搜索与分组

    private void OnSearchChanged(object? sender, TextChangedEventArgs e)
    {
        BuildList();
    }

    private async void OnAddGroupClicked(object? sender, RoutedEventArgs e)
    {
        if (TopLevel.GetTopLevel(this) is not Window owner)
        {
            return;
        }

        var dialog = new GroupNameDialog();
        var result = await dialog.ShowDialog<string?>(owner);
        if (string.IsNullOrWhiteSpace(result))
        {
            return;
        }

        _store.AddGroup(result.Trim());
        Reload();
    }
}
