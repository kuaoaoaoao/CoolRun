using System;
using System.Globalization;
using System.Linq;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using CoolRun.Core;
using CoolRun.Services;

namespace CoolRun.Modules.Calendar;

public partial class CalendarPage : UserControl
{
    private static readonly IBrush SecondaryBrush = new SolidColorBrush(Color.FromRgb(0xA6, 0xAB, 0xBB));
    private static readonly IBrush TertiaryBrush = new SolidColorBrush(Color.FromRgb(0x6E, 0x73, 0x83));
    private static readonly IBrush PrimaryBrush = new SolidColorBrush(Color.FromRgb(0xE8, 0xEA, 0xF0));
    private static readonly IBrush AccentBrush = new SolidColorBrush(Color.FromRgb(0x4F, 0x8E, 0xF7));

    private readonly CalendarStore _store = CalendarStore.Shared;

    public CalendarPage()
    {
        InitializeComponent();
        Reload();
    }

    public void Reload()
    {
        TitleText.Text = L.T("日历", "Calendar", "カレンダー", "캘린더");
        var lunar = LunarMath.ToLunar(DateTime.Now);
        SubtitleText.Text = DateTime.Now.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture) + " · " + LunarMath.LunarText(lunar.Month, lunar.Day, lunar.IsLeap);
        CountdownTitle.Text = L.T("倒数日", "Countdowns", "カウントダウン", "디데이");
        BirthdayTitle.Text = L.T("生日（农历）", "Birthdays (lunar)", "誕生日（旧暦）", "생일(음력)");
        AddCountdownButton.Content = L.T("添加", "Add", "追加", "추가");
        AddBirthdayButton.Content = L.T("添加", "Add", "追加", "추가");

        BuildCountdowns();
        BuildBirthdays();
    }

    private void BuildCountdowns()
    {
        CountdownList.Children.Clear();
        var upcoming = _store.Upcoming();
        if (upcoming.Count == 0)
        {
            CountdownList.Children.Add(new TextBlock { Text = L.T("还没有倒数日。", "No countdowns yet.", "カウントダウンはまだありません。", "아직 디데이가 없습니다."), Foreground = TertiaryBrush, FontSize = 11.5 });
            return;
        }

        foreach (var (item, next, days) in upcoming)
        {
            var row = new DockPanel();
            var left = new StackPanel { Spacing = 2 };
            left.Children.Add(new TextBlock { Text = item.Name, Foreground = PrimaryBrush, FontSize = 13, FontWeight = FontWeight.SemiBold });
            left.Children.Add(new TextBlock { Text = next.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture), Foreground = SecondaryBrush, FontSize = 11 });
            row.Children.Add(left);

            var right = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8, HorizontalAlignment = HorizontalAlignment.Right };
            right.Children.Add(new TextBlock
            {
                Text = days == 0 ? L.T("今天", "Today", "今日", "오늘") : L.T($"{days} 天", $"{days}d", $"{days}日", $"{days}일"),
                Foreground = AccentBrush,
                FontWeight = FontWeight.Bold,
                VerticalAlignment = VerticalAlignment.Center,
            });
            var delete = new Button { Content = "×", Classes = { "segment" }, Padding = new Thickness(6, 1), FontSize = 11 };
            var id = item.Id;
            delete.Click += (_, _) => { _store.DeleteCountdown(id); BuildCountdowns(); };
            right.Children.Add(delete);
            row.Children.Add(right);
            CountdownList.Children.Add(row);
        }
    }

    private void BuildBirthdays()
    {
        BirthdayList.Children.Clear();
        if (_store.Birthdays.Count == 0)
        {
            BirthdayList.Children.Add(new TextBlock { Text = L.T("还没有生日。", "No birthdays yet.", "誕生日はまだありません。", "아직 생일이 없습니다."), Foreground = TertiaryBrush, FontSize = 11.5 });
            return;
        }

        foreach (var birthday in _store.Birthdays)
        {
            var row = new DockPanel();
            var left = new StackPanel { Spacing = 2 };
            left.Children.Add(new TextBlock { Text = birthday.Name, Foreground = PrimaryBrush, FontSize = 13, FontWeight = FontWeight.SemiBold });
            left.Children.Add(new TextBlock { Text = birthday.LunarText, Foreground = SecondaryBrush, FontSize = 11 });
            row.Children.Add(left);

            var delete = new Button { Content = "×", Classes = { "segment" }, Padding = new Thickness(6, 1), FontSize = 11, HorizontalAlignment = HorizontalAlignment.Right };
            var id = birthday.Id;
            delete.Click += (_, _) => { _store.DeleteBirthday(id); BuildBirthdays(); };
            row.Children.Add(delete);
            BirthdayList.Children.Add(row);
        }
    }

    private void OnAddCountdownClicked(object? sender, RoutedEventArgs e)
    {
        var name = CountdownNameBox.Text?.Trim();
        if (string.IsNullOrEmpty(name)) return;
        var isLunar = (CountdownTypeCombo.SelectedItem as ComboBoxItem)?.Tag as string == "lunar";
        _store.AddCountdown(name, isLunar, (int)(CountdownMonthBox.Value ?? 1), (int)(CountdownDayBox.Value ?? 1));
        CountdownNameBox.Text = string.Empty;
        BuildCountdowns();
    }

    private void OnAddBirthdayClicked(object? sender, RoutedEventArgs e)
    {
        var name = BirthdayNameBox.Text?.Trim();
        if (string.IsNullOrEmpty(name)) return;
        _store.AddBirthday(name, (int)(BirthdayMonthBox.Value ?? 1), (int)(BirthdayDayBox.Value ?? 1), false);
        BirthdayNameBox.Text = string.Empty;
        BuildBirthdays();
    }
}
