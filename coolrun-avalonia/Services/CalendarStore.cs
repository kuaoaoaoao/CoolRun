using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using CoolRun.Core;

namespace CoolRun.Services;

public sealed class BirthdayRecord
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Name { get; set; } = "";
    public int LunarMonth { get; set; } = 1;
    public int LunarDay { get; set; } = 1;
    public bool IsLeapMonth { get; set; }
    public string Note { get; set; } = "";

    public string LunarText => LunarMath.LunarText(LunarMonth, LunarDay, IsLeapMonth);

    public bool IsBirthday(DateTime date)
    {
        var lunar = LunarMath.ToLunar(date);
        return lunar.Month == LunarMonth && lunar.Day == LunarDay && lunar.IsLeap == IsLeapMonth;
    }
}

public sealed class CountdownRecord
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Name { get; set; } = "";
    public bool IsLunar { get; set; }
    public int Month { get; set; } = 1;
    public int Day { get; set; } = 1;
    public bool IsLeapMonth { get; set; }
    public bool RepeatsAnnually { get; set; } = true;
    public int? TargetYear { get; set; }
    public string Note { get; set; } = "";

    public DateTime? NextOccurrence(DateTime now)
    {
        var today = now.Date;

        if (IsLunar)
        {
            if (RepeatsAnnually)
            {
                var lunarYear = LunarMath.ToLunar(now).Year;
                for (var offset = 0; offset <= 3; offset++)
                {
                    if (LunarMath.ToSolar(lunarYear + offset, Month, Day, IsLeapMonth) is { } solar && solar.Date >= today)
                    {
                        return solar.Date;
                    }
                }
                return null;
            }
            return TargetYear is { } target ? LunarMath.ToSolar(target, Month, Day, IsLeapMonth)?.Date : null;
        }

        if (RepeatsAnnually)
        {
            for (var year = today.Year; year <= today.Year + 2; year++)
            {
                var date = SafeSolarDate(year, Month, Day);
                if (date >= today) return date;
            }
            return null;
        }

        return TargetYear is { } targetYear ? SafeSolarDate(targetYear, Month, Day) : null;
    }

    public int? DaysRemaining(DateTime now) =>
        NextOccurrence(now) is { } next ? (int)(next.Date - now.Date).TotalDays : null;

    private static DateTime SafeSolarDate(int year, int month, int day)
    {
        var safeMonth = Math.Clamp(month, 1, 12);
        var safeDay = Math.Clamp(day, 1, DateTime.DaysInMonth(year, safeMonth));
        return new DateTime(year, safeMonth, safeDay);
    }
}

/// <summary>农历换算：使用 .NET 内置的 ChineseLunisolarCalendar，跨 Windows / Linux / macOS。</summary>
public static class LunarMath
{
    private static readonly string[] MonthNames = ["正", "二", "三", "四", "五", "六", "七", "八", "九", "十", "冬", "腊"];
    private static readonly string[] DayNames =
    [
        "初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",
        "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",
        "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十"
    ];

    public static (int Year, int Month, int Day, bool IsLeap) ToLunar(DateTime date)
    {
        try
        {
            var calendar = new ChineseLunisolarCalendar();
            var year = calendar.GetYear(date);
            var month = calendar.GetMonth(date);
            var day = calendar.GetDayOfMonth(date);
            var leapMonth = calendar.GetLeapMonth(year);
            var isLeap = leapMonth > 0 && month == leapMonth;
            if (leapMonth > 0 && month >= leapMonth)
            {
                month--;
            }
            return (year, month, day, isLeap);
        }
        catch
        {
            return (date.Year, date.Month, date.Day, false);
        }
    }

    public static DateTime? ToSolar(int lunarYear, int lunarMonth, int lunarDay, bool isLeap)
    {
        try
        {
            var calendar = new ChineseLunisolarCalendar();
            var leapMonth = calendar.GetLeapMonth(lunarYear);
            var monthArg = lunarMonth;
            if (isLeap)
            {
                if (leapMonth <= 0) return null;
                monthArg = leapMonth;
            }
            else if (leapMonth > 0 && lunarMonth >= leapMonth)
            {
                monthArg = lunarMonth + 1;
            }
            return calendar.ToDateTime(lunarYear, monthArg, lunarDay, 0, 0, 0, 0);
        }
        catch
        {
            return null;
        }
    }

    public static string LunarText(int month, int day, bool isLeap)
    {
        var monthName = month is >= 1 and <= 12 ? MonthNames[month - 1] : month.ToString();
        var dayName = day is >= 1 and <= 30 ? DayNames[day - 1] : day.ToString();
        return $"{(isLeap ? "闰" : "")}{monthName}月{dayName}";
    }
}

public sealed class CalendarStore
{
    public static readonly CalendarStore Shared = new();

    private readonly JsonStore<CalendarArchive> _store = new("calendar.json");
    private CalendarArchive _data;

    private CalendarStore()
    {
        _data = _store.Load();
    }

    public IReadOnlyList<BirthdayRecord> Birthdays => _data.Birthdays;
    public IReadOnlyList<CountdownRecord> Countdowns => _data.Countdowns;

    public BirthdayRecord AddBirthday(string name, int lunarMonth, int lunarDay, bool isLeapMonth, string note = "")
    {
        var birthday = new BirthdayRecord
        {
            Name = name.Trim(),
            LunarMonth = Math.Clamp(lunarMonth, 1, 12),
            LunarDay = Math.Clamp(lunarDay, 1, 30),
            IsLeapMonth = isLeapMonth,
            Note = note.Trim(),
        };
        _data.Birthdays.Add(birthday);
        _store.Save(_data);
        return birthday;
    }

    public void DeleteBirthday(Guid id)
    {
        _data.Birthdays.RemoveAll(item => item.Id == id);
        _store.Save(_data);
    }

    public CountdownRecord AddCountdown(string name, bool isLunar, int month, int day, bool repeatsAnnually = true)
    {
        var record = new CountdownRecord
        {
            Name = name.Trim(),
            IsLunar = isLunar,
            Month = Math.Clamp(month, 1, 12),
            Day = Math.Clamp(day, 1, isLunar ? 30 : 31),
            RepeatsAnnually = repeatsAnnually,
        };
        _data.Countdowns.Add(record);
        _store.Save(_data);
        return record;
    }

    public void DeleteCountdown(Guid id)
    {
        _data.Countdowns.RemoveAll(item => item.Id == id);
        _store.Save(_data);
    }

    public List<(CountdownRecord Event, DateTime Next, int Days)> Upcoming(DateTime? now = null)
    {
        var current = now ?? DateTime.Now;
        var result = new List<(CountdownRecord, DateTime, int)>();
        foreach (var record in _data.Countdowns)
        {
            if (record.NextOccurrence(current) is { } next && record.DaysRemaining(current) is { } days)
            {
                result.Add((record, next, days));
            }
        }
        return result.OrderBy(item => item.Item3).ToList();
    }

    public List<BirthdayRecord> TodayBirthdays(DateTime date) =>
        _data.Birthdays.Where(item => item.IsBirthday(date)).ToList();

    private sealed class CalendarArchive
    {
        public List<BirthdayRecord> Birthdays { get; set; } = [];
        public List<CountdownRecord> Countdowns { get; set; } = [];
    }
}
