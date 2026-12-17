using System;
using System.Linq;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using CoolRun.Core;
using CoolRun.Services;

namespace CoolRun.Modules.Clipboard;

/// <summary>
/// 剪贴板历史页。点一条直接写回系统剪贴板——这是这个模块唯一的用途，
/// 所以整张卡片都是点击目标，不做「选中再操作」的两步。
/// </summary>
public partial class ClipboardPage : UserControl
{
    private static readonly IBrush SecondaryBrush = new SolidColorBrush(Color.FromRgb(0xA6, 0xAB, 0xBB));
    private static readonly IBrush TertiaryBrush = new SolidColorBrush(Color.FromRgb(0x6E, 0x73, 0x83));
    private static readonly IBrush PrimaryBrush = new SolidColorBrush(Color.FromRgb(0xE8, 0xEA, 0xF0));
    private static readonly IBrush GoldBrush = new SolidColorBrush(Color.FromRgb(0xDB, 0x94, 0x2E));

    private readonly ClipboardStore _store = ClipboardStore.Shared;

    public ClipboardPage()
    {
        InitializeComponent();
        Reload();
    }

    public void Reload()
    {
        EntryList.Children.Clear();

        var entries = _store.Query(SearchBox.Text);
        var total = _store.Entries.Count;
        var pinned = _store.Entries.Count(entry => entry.IsPinned);
        var unpinnedMedia = _store.Entries.Count(entry => !entry.IsPinned && entry.Kind != ClipboardKind.Text);
        var retentionDays = AppSettings.Shared.ClipboardRetentionDays;

        SummaryText.Text = total == 0
            ? L.S("还没有记录。复制点什么就会出现在这里。")
            : L.T($"共 {total} 条 · 置顶 {pinned} 条", $"{total} items · {pinned} pinned", $"合計 {total} 件 · 固定 {pinned} 件", $"총 {total}개 · 고정 {pinned}개");

        MediaBanner.IsVisible = unpinnedMedia > 0 && retentionDays > 0;
        MediaBannerText.Text = L.T(
            $"有 {unpinnedMedia} 条未固定的图片/文件，将在 {retentionDays} 天后自动清理。",
            $"{unpinnedMedia} unpinned image/file items will expire after {retentionDays} days.",
            $"固定されていない画像/ファイル {unpinnedMedia} 件は {retentionDays} 日後に自動削除されます。",
            $"고정되지 않은 이미지/파일 {unpinnedMedia}개는 {retentionDays}일 후 자동 삭제됩니다.");
        ClearMediaButton.Content = L.S("清理未固定媒体");

        if (entries.Count == 0 && total > 0)
        {
            EntryList.Children.Add(new TextBlock
            {
                Text = L.S("没有匹配的内容。"),
                Foreground = TertiaryBrush,
                FontSize = 12,
                Margin = new Thickness(0, 8, 0, 0),
            });
            return;
        }

        foreach (var entry in entries)
        {
            EntryList.Children.Add(BuildEntryCard(entry));
        }
    }

    private Control BuildEntryCard(ClipboardEntry entry)
    {
        var text = new TextBlock
        {
            Text = entry.Preview,
            Foreground = PrimaryBrush,
            FontSize = 12,
            TextWrapping = TextWrapping.Wrap,
            MaxLines = 3,
            TextTrimming = TextTrimming.CharacterEllipsis,
        };
        var content = new StackPanel { Spacing = 4 };
        if (entry.Kind == ClipboardKind.Image && _store.ImagePath(entry) is { } imagePath && System.IO.File.Exists(imagePath))
        {
            try
            {
                var bitmap = new Bitmap(imagePath);
                var image = new Image
                {
                    Source = bitmap,
                    MaxWidth = 120,
                    MaxHeight = 90,
                    Stretch = Stretch.Uniform,
                    HorizontalAlignment = HorizontalAlignment.Left,
                };
                content.Children.Add(image);
            }
            catch { }
        }
        content.Children.Add(text);

        var meta = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 8,
            Margin = new Thickness(0, 4, 0, 0),
        };
        meta.Children.Add(new TextBlock
        {
            Text = KindLabel(entry),
            Foreground = TertiaryBrush,
            FontSize = 10,
        });
        meta.Children.Add(new TextBlock
        {
            Text = FormatStamp(entry.CapturedAt),
            Foreground = TertiaryBrush,
            FontSize = 10,
        });

        var stack = new StackPanel { Spacing = 2 };
        stack.Children.Add(content);
        stack.Children.Add(meta);

        // 右侧竖排：置顶 / 删除
        var actions = new StackPanel
        {
            Orientation = Orientation.Vertical,
            Spacing = 4,
            Margin = new Thickness(8, 0, 0, 0),
            VerticalAlignment = VerticalAlignment.Center,
        };

        var pinButton = new Button
        {
            Content = entry.IsPinned ? "★" : "☆",
            Classes = { "segment" },
            Width = 26,
            Height = 22,
            Padding = new Thickness(0),
            FontSize = 11,
            Foreground = entry.IsPinned ? GoldBrush : TertiaryBrush,
        };
        pinButton.Click += (_, e) =>
        {
            e.Handled = true;
            _store.TogglePin(entry.Id);
            Reload();
        };

        var deleteButton = new Button
        {
            Content = "✕",
            Classes = { "segment" },
            Width = 26,
            Height = 22,
            Padding = new Thickness(0),
            FontSize = 10,
            Foreground = TertiaryBrush,
        };
        deleteButton.Click += (_, e) =>
        {
            e.Handled = true;
            _store.Delete(entry.Id);
            Reload();
        };

        actions.Children.Add(pinButton);
        actions.Children.Add(deleteButton);

        var grid = new Grid { ColumnDefinitions = new ColumnDefinitions("*,Auto") };
        Grid.SetColumn(stack, 0);
        Grid.SetColumn(actions, 1);
        grid.Children.Add(stack);
        grid.Children.Add(actions);

        var card = new Border
        {
            Classes = { "card", "interactive" },
            Child = grid,
            Tag = entry.Text,
        };
        card.PointerPressed += OnEntryPressed;

        return card;
    }

    private static string KindLabel(ClipboardEntry entry)
    {
        if (entry.Kind == ClipboardKind.Image) return L.S("图片");
        if (entry.Kind == ClipboardKind.Files) return L.S("文件");
        var label = entry.KindLabel;
        return label switch
        {
            "链接" => L.S("链接"),
            "命令" => L.S("命令"),
            "长文" => L.S("长文"),
            "文本" => L.S("文本"),
            _ => label,
        };
    }

    private static string FormatStamp(DateTimeOffset stamp)
    {
        var local = stamp.ToLocalTime();
        var delta = DateTimeOffset.Now - local;
        if (delta.TotalMinutes < 1)
        {
            return L.S("刚刚");
        }

        if (delta.TotalMinutes < 60)
        {
            return L.T($"{(int)delta.TotalMinutes} 分钟前", $"{(int)delta.TotalMinutes}m ago", $"{(int)delta.TotalMinutes} 分前", $"{(int)delta.TotalMinutes}분 전");
        }

        if (local.Date == DateTime.Today)
        {
            return L.T($"今天 {local:HH:mm}", $"Today {local:HH:mm}", $"今日 {local:HH:mm}", $"오늘 {local:HH:mm}");
        }

        return local.ToString("MM-dd HH:mm");
    }

    private async void OnEntryPressed(object? sender, PointerPressedEventArgs e)
    {
        if (sender is not Border { Tag: string text })
        {
            return;
        }

        if (TopLevel.GetTopLevel(this)?.Clipboard is { } clipboard)
        {
            await clipboard.SetTextAsync(text);
        }

        // 写回之后更新一下时间戳并刷新，让刚用过的那条浮到最前。
        _store.Capture(text);
        Reload();
    }

    private void OnSearchChanged(object? sender, TextChangedEventArgs e) => Reload();

    private void OnClearClicked(object? sender, RoutedEventArgs e)
    {
        _store.ClearUnpinned();
        Reload();
    }

    private void OnClearMediaClicked(object? sender, RoutedEventArgs e)
    {
        _store.ClearUnpinnedMedia();
        Reload();
    }
}
