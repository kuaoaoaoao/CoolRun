using System;
using System.Globalization;
using System.Linq;
using System.Threading.Tasks;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using CoolRun.Core;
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
        CalendarCard.PointerPressed += (_, _) => NavigateRequested?.Invoke(ModuleKind.Calendar);
        EnglishCard.PointerPressed += (_, _) => NavigateRequested?.Invoke(ModuleKind.English);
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
        RefreshCalendar();
        RefreshEnglish();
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
            GoldMetaText.Text = L.T($"金价获取失败：{ex.Message}", $"Gold price failed: {ex.Message}", $"金価格の取得に失敗：{ex.Message}", $"금 시세 가져오기 실패: {ex.Message}");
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
            < 6 => L.S("夜深了"),
            < 12 => L.S("早上好"),
            < 14 => L.S("中午好"),
            < 18 => L.S("下午好"),
            _ => L.S("晚上好"),
        };

        GreetingText.Text = greeting;

        var now = DateTime.Now;
        var weekday = now.DayOfWeek switch
        {
            DayOfWeek.Monday => L.S("星期一"),
            DayOfWeek.Tuesday => L.S("星期二"),
            DayOfWeek.Wednesday => L.S("星期三"),
            DayOfWeek.Thursday => L.S("星期四"),
            DayOfWeek.Friday => L.S("星期五"),
            DayOfWeek.Saturday => L.S("星期六"),
            _ => L.S("星期日"),
        };
        var dateText = L.T(
            now.ToString("yyyy年M月d日", CultureInfo.InvariantCulture),
            now.ToString("MMMM d, yyyy", L.Culture),
            now.ToString("yyyy年M月d日", L.Culture),
            now.ToString("yyyy년 M월 d일", L.Culture));
        SubtitleText.Text = dateText + " · " + weekday;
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
            ? L.T($"休市 · 最后更新 {stamp} · {quote.Source}", $"Closed · last update {stamp} · {quote.Source}", $"休場 · 最終更新 {stamp} · {quote.Source}", $"장 마감 · 마지막 업데이트 {stamp} · {quote.Source}")
            : L.T($"更新于 {stamp} · {quote.Source}", $"Updated {stamp} · {quote.Source}", $"更新 {stamp} · {quote.Source}", $"업데이트 {stamp} · {quote.Source}");
    }

    private void RefreshCalendar()
    {
        CalendarTitle.Text = L.T("日历", "Calendar", "カレンダー", "캘린더");
        var upcoming = CalendarStore.Shared.Upcoming().FirstOrDefault();
        if (upcoming.Event is null)
        {
            CalendarNextText.Text = L.T("暂无倒数日", "No countdowns", "予定なし", "디데이 없음");
            CalendarMetaText.Text = L.T("在日历模块添加", "Add one in Calendar", "カレンダーで追加", "캘린더에서 추가");
            return;
        }
        CalendarNextText.Text = upcoming.Event.Name;
        CalendarMetaText.Text = upcoming.Days == 0
            ? L.T("就是今天", "Today", "今日です", "오늘")
            : L.T($"{upcoming.Days} 天后", $"in {upcoming.Days} days", $"{upcoming.Days}日後", $"{upcoming.Days}일 후");
    }

    private void RefreshEnglish()
    {
        EnglishTitle.Text = L.T("英语学习", "English", "英語学習", "영어 학습");
        var summary = EnglishStore.Shared.Summary();
        EnglishProgressText.Text = $"{summary.LearnedToday}/{summary.DailyTarget}";
        EnglishMetaText.Text = L.T(
            $"已掌握 {summary.MasteredCount} · 连续 {summary.Streak} 天",
            $"Mastered {summary.MasteredCount} · Streak {summary.Streak}d",
            $"習得 {summary.MasteredCount} · 連続 {summary.Streak}日",
            $"숙달 {summary.MasteredCount} · 연속 {summary.Streak}일");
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
                Text = L.S("还没有笔记。"),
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
        ClipboardCountText.Text = L.T($"{entries.Count} 条记录", $"{entries.Count} items", $"{entries.Count} 件", $"{entries.Count}개");

        var latest = entries.OrderByDescending(entry => entry.CapturedAt).FirstOrDefault();
        ClipboardPreviewText.Text = latest is null
            ? L.S("复制点什么就会出现在这里。")
            : latest.Preview;
    }
}
