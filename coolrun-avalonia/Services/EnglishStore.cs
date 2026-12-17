using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using CoolRun.Core;

namespace CoolRun.Services;

public sealed class EnglishWord
{
    public string Id { get; init; } = "";
    public string Word { get; init; } = "";
    public string Pronunciation { get; init; } = "";
    public string PartOfSpeech { get; init; } = "";
    public string Translation { get; init; } = "";
    public string Example { get; init; } = "";
    public string ExampleTranslation { get; init; } = "";
}

public sealed class EnglishProgress
{
    public int ViewCount { get; set; }
    public int ListenCount { get; set; }
    public int Mastery { get; set; }
    public bool IsFavorite { get; set; }
    public DateTimeOffset? LastStudiedAt { get; set; }
}

public sealed record EnglishSummary(int LearnedToday, int DailyTarget, int MasteredCount, int Streak);

public sealed class EnglishStore
{
    public static readonly EnglishStore Shared = new();

    public static readonly IReadOnlyList<EnglishWord> Catalog =
    [
        Word("apple", "苹果", "ˈæpəl", "n.", "An apple a day keeps the doctor away.", "一天一个苹果，医生远离我。"),
        Word("abandon", "放弃", "əˈbændən", "v.", "They had to abandon the plan.", "他们不得不放弃这个计划。"),
        Word("achieve", "实现；达到", "əˈtʃiːv", "v.", "She worked hard to achieve her goal.", "她努力工作以实现目标。"),
        Word("benefit", "益处；受益", "ˈbenɪfɪt", "n./v.", "Regular exercise brings many benefits.", "规律运动带来很多益处。"),
        Word("challenge", "挑战", "ˈtʃælɪndʒ", "n./v.", "Learning a language is a challenge.", "学习一门语言是一项挑战。"),
        Word("consistent", "一致的；持续的", "kənˈsɪstənt", "adj.", "Consistent effort leads to progress.", "持续的努力带来进步。"),
        Word("curious", "好奇的", "ˈkjʊəriəs", "adj.", "Children are naturally curious.", "孩子天生好奇。"),
        Word("determine", "决定；确定", "dɪˈtɜːmɪn", "v.", "We need to determine the cause.", "我们需要确定原因。"),
        Word("efficient", "高效的", "ɪˈfɪʃənt", "adj.", "This method is simple and efficient.", "这个方法简单高效。"),
        Word("focus", "专注；焦点", "ˈfəʊkəs", "n./v.", "Turn off notifications to focus.", "关掉通知以便专注。"),
        Word("improve", "改善；提高", "ɪmˈpruːv", "v.", "Practice will improve your pronunciation.", "练习会改善你的发音。"),
        Word("knowledge", "知识", "ˈnɒlɪdʒ", "n.", "Knowledge is power.", "知识就是力量。"),
        Word("patient", "有耐心的", "ˈpeɪʃnt", "adj.", "Be patient with yourself.", "对自己有耐心。"),
        Word("perspective", "视角；观点", "pəˈspektɪv", "n.", "Try to see it from her perspective.", "试着从她的角度看这件事。"),
        Word("quality", "质量", "ˈkwɒləti", "n.", "Quality matters more than quantity.", "质量比数量更重要。"),
        Word("resilient", "有韧性的", "rɪˈzɪliənt", "adj.", "She is resilient in difficult times.", "她在困难时期很有韧性。"),
        Word("simplify", "简化", "ˈsɪmplɪfaɪ", "v.", "We should simplify the process.", "我们应该简化流程。"),
        Word("unique", "独特的", "juːˈniːk", "adj.", "Every person has a unique story.", "每个人都有独特的故事。"),
        Word("valuable", "有价值的", "ˈvæljuəbl", "adj.", "That was valuable advice.", "那是很有价值的建议。"),
        Word("accomplish", "完成；实现", "əˈkʌmplɪʃ", "v.", "We accomplished the task on time.", "我们按时完成了任务。"),
    ];

    private readonly JsonStore<EnglishArchive> _store = new("english-progress.json");
    private EnglishArchive _data;

    private EnglishStore()
    {
        _data = _store.Load();
    }

    public EnglishProgress ProgressFor(string id) =>
        _data.Records.TryGetValue(id, out var progress) ? progress : new EnglishProgress();

    public void RecordShown(string id, DateTime? at = null)
    {
        var progress = Ensure(id);
        progress.ViewCount++;
        progress.LastStudiedAt = Clock.Now;
        RecordActivity(id, at ?? DateTime.Now);
        _store.Save(_data);
    }

    public void RecordListened(string id)
    {
        var progress = Ensure(id);
        progress.ListenCount++;
        progress.LastStudiedAt = Clock.Now;
        if (progress.Mastery == 0) progress.Mastery = 2;
        _store.Save(_data);
    }

    public void SetMastery(string id, int mastery)
    {
        var progress = Ensure(id);
        progress.Mastery = Math.Clamp(mastery, 0, 4);
        progress.LastStudiedAt = Clock.Now;
        _store.Save(_data);
    }

    public bool ToggleFavorite(string id)
    {
        var progress = Ensure(id);
        progress.IsFavorite = !progress.IsFavorite;
        _store.Save(_data);
        return progress.IsFavorite;
    }

    public EnglishSummary Summary(DateTime? now = null)
    {
        var date = now ?? DateTime.Now;
        var key = DayKey(date);
        var learned = _data.LearnedByDay.TryGetValue(key, out var ids) ? ids.Count : 0;
        var mastered = _data.Records.Values.Count(item => item.Mastery == 4);
        var streak = 0;
        var cursor = date.Date;
        while (_data.ActivityDays.Contains(DayKey(cursor)))
        {
            streak++;
            cursor = cursor.AddDays(-1);
        }
        return new EnglishSummary(learned, AppSettings.Shared.EnglishDailyTarget, mastered, streak);
    }

    private EnglishProgress Ensure(string id)
    {
        if (!_data.Records.TryGetValue(id, out var progress))
        {
            progress = new EnglishProgress();
            _data.Records[id] = progress;
        }
        return progress;
    }

    private void RecordActivity(string id, DateTime date)
    {
        var key = DayKey(date);
        _data.ActivityDays.Add(key);
        if (!_data.LearnedByDay.TryGetValue(key, out var ids))
        {
            ids = [];
            _data.LearnedByDay[key] = ids;
        }
        if (!ids.Contains(id)) ids.Add(id);
    }

    private static string DayKey(DateTime date) => date.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);

    private static EnglishWord Word(string word, string translation, string pronunciation, string partOfSpeech, string example, string exampleTranslation) => new()
    {
        Id = "avalonia-sample-" + word,
        Word = word,
        Translation = translation,
        Pronunciation = pronunciation,
        PartOfSpeech = partOfSpeech,
        Example = example,
        ExampleTranslation = exampleTranslation,
    };

    private sealed class EnglishArchive
    {
        public Dictionary<string, EnglishProgress> Records { get; set; } = [];
        public HashSet<string> ActivityDays { get; set; } = [];
        public Dictionary<string, List<string>> LearnedByDay { get; set; } = [];
    }
}
