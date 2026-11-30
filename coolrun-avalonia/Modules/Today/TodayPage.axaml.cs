using System;
using System.Globalization;
using System.Linq;
using System.Threading.Tasks;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using CoolRun.Services;

namespace CoolRun.Modules.Today;

/// <summary>
/// Today 概览：把各模块最要紧的一行拉到一个页面上。
/// 对齐 macOS 版的口径——它不是新数据源，只是聚合视图，
/// 每张卡片都能点进对应模块看细节。
/// </summary>
public partial class TodayPage : UserControl
{
    private static readonly IBrush SecondaryBrush = new SolidColorBrush(Color.FromRgb(0xA6, 0xAB, 0xBB));
    private static readonly IBrush TertiaryBrush = new SolidColorBrush(Color.FromRgb(0x6E, 0x73, 0x83));
    private static readonly IBrush UpBrush = new SolidColorBrush(Color.FromRgb(0xF2, 0x52, 0x52));
    private static readonly IBrush DownBrush = new SolidColorBrush(Color.FromRgb(0x2E, 0xC2, 0x6B));
    private static readonly IBrush HealthyBrush = new SolidColorBrush(Color.FromRgb(0x2E, 0xC2, 0x6B));
    private static readonly IBrush WarningBrush = new SolidColorBrush(Color.FromRgb(0xE8, 0xA8, 0x3C));
    private static readonly IBrush CriticalBrush = new SolidColorBrush(Color.FromRgb(0xF2, 0x52, 0x52));

    private bool _goldLoading;

    /// <summary>点卡片要跳模块时抛给主窗口。</summary>
    public event Action<ModuleKind>? NavigateRequested;

    public TodayPage()
    {
        InitializeComponent();

        GoldCard.PointerPressed += (_, _) => NavigateRequested?.Invoke(ModuleKind.Gold);
        SystemCard.PointerPressed += (_, _) => NavigateRequested?.Invoke(ModuleKind.Monitor);
        NotesCard.PointerPressed += (_, _) => NavigateRequested?.Invoke(ModuleKind.Notes);
        ClipboardCard.PointerPressed += (_, _) => NavigateRequested?.Invoke(ModuleKind.Clipboard);

        BuildGreeting();
        RefreshLocal();
    }

    /// <summary>本地数据（系统 / 备忘录 / 剪贴板）——同步，切页时立刻刷。</summary>
    public void RefreshLocal()
    {
        BuildGreeting();
        RefreshSystem();
        RefreshNotes();
        RefreshClipboard();
    }

    /// <summary>金价要联网，单独异步拉，失败就显示上一轮的结果。</summary>
    public async Task RefreshGoldAsync()
    {
        if (_goldLoading)
        {
            return;
        }

        _goldLoading = true;
        try
        {
            var quote = await GoldService.Shared.FetchQuoteAsync().ConfigureAwait(true);
            ApplyGold(quote);
        }
        catch (Exception ex)
        {
            GoldMetaText.Text = $"金价获取失败：{ex.Message}";
        }
        finally
        {
            _goldLoading = false;
        }
    }

    private void BuildGreeting()
    {
        var hour = DateTime.Now.Hour;
        var greeting = hour switch
        {
            < 6 => "夜深了",
            < 12 => "早上好",
            < 14 => "中午好",
            < 18 => "下午好",
            _ => "晚上好",
        };

        GreetingText.Text = greeting;

        var now = DateTime.Now;
        var weekday = now.DayOfWeek switch
        {
            DayOfWeek.Monday => "星期一",
            DayOfWeek.Tuesday => "星期二",
            DayOfWeek.Wednesday => "星期三",
            DayOfWeek.Thursday => "星期四",
            DayOfWeek.Friday => "星期五",
            DayOfWeek.Saturday => "星期六",
            _ => "星期日",
        };
        SubtitleText.Text = now.ToString("yyyy年M月d日", CultureInfo.InvariantCulture) + " · " + weekday;
    }

    private void ApplyGold(GoldQuote quote)
    {
        GoldPriceText.Text = quote.CnyPerGram.ToString("F2", CultureInfo.InvariantCulture);

        if (quote.ChangeAmount is { } amount && quote.ChangeRatePercent is { } rate)
        {
            var up = amount >= 0;
            var sign = up ? "+" : "";
            GoldChangeText.Text = $"{sign}{amount:F2} ({sign}{rate:F2}%)";
            GoldChangeText.Foreground = up ? UpBrush : DownBrush;
        }
        else
        {
            GoldChangeText.Text = string.Empty;
        }

        var stamp = quote.UpdatedAt.ToLocalTime().ToString("HH:mm");
        GoldMetaText.Text = quote.IsMarketClosed
            ? $"休市 · 最后更新 {stamp} · {quote.Source}"
            : $"更新于 {stamp} · {quote.Source}";
    }

    private void RefreshSystem()
    {
        var snapshot = SystemSampler.Shared.Sample();

        // ProgressBar.meter 的 Maximum 是 1，所以 Value 一律用 0..1 的比例，不要乘 100。
        if (snapshot.CpuUsage is { } cpu)
        {
            CpuBar.Value = Math.Clamp(cpu, 0, 1);
            CpuText.Text = $"{cpu * 100:F0}%";
            CpuBar.Foreground = HealthBrush(cpu);
        }
        else
        {
            CpuBar.Value = 0;
            CpuText.Text = "—";
        }

        if (snapshot is { MemoryUsed: { } used, MemoryTotal: { } total } && total > 0)
        {
            var ratio = (double)used / total;
            MemoryBar.Value = ratio;
            MemoryText.Text = $"{ratio * 100:F0}%";
            MemoryBar.Foreground = HealthBrush(ratio);
        }
        else
        {
            MemoryBar.Value = 0;
            MemoryText.Text = "—";
        }

        if (snapshot.StorageTotal > 0)
        {
            var ratio = (double)snapshot.StorageUsed / snapshot.StorageTotal;
            StorageBar.Value = Math.Clamp(ratio, 0, 1);
            StorageText.Text = $"{ratio * 100:F0}%";
            StorageBar.Foreground = HealthBrush(ratio);
        }
        else
        {
            StorageBar.Value = 0;
            StorageText.Text = "—";
        }
    }

    private static IBrush HealthBrush(double ratio) => ratio switch
    {
        < 0.6 => HealthyBrush,
        < 0.85 => WarningBrush,
        _ => CriticalBrush,
    };

    private void RefreshNotes()
    {
        RecentNotes.Children.Clear();

        var notes = NotesStore.Shared.Query(NoteFilter.AllNotes, null).Take(3).ToList();
        if (notes.Count == 0)
        {
            RecentNotes.Children.Add(new TextBlock
            {
                Text = "还没有笔记。",
                Foreground = TertiaryBrush,
                FontSize = 11.5,
            });
            return;
        }

        foreach (var note in notes)
        {
            RecentNotes.Children.Add(new TextBlock
            {
                Text = "· " + (string.IsNullOrWhiteSpace(note.Title) ? note.Preview : note.Title),
                Foreground = SecondaryBrush,
                FontSize = 11.5,
                TextTrimming = TextTrimming.CharacterEllipsis,
            });
        }
    }

    private void RefreshClipboard()
    {
        var entries = ClipboardStore.Shared.Entries;
        ClipboardCountText.Text = $"{entries.Count} 条记录";

        var latest = entries.OrderByDescending(entry => entry.CapturedAt).FirstOrDefault();
        ClipboardPreviewText.Text = latest is null
            ? "复制点什么就会出现在这里。"
            : latest.Preview;
    }
}
