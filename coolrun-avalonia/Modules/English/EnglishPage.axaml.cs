using System;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Interactivity;
using Avalonia.Media;
using CoolRun.Core;
using CoolRun.Services;

namespace CoolRun.Modules.English;

public partial class EnglishPage : UserControl
{
    private readonly EnglishStore _store = EnglishStore.Shared;
    private int _index;
    private bool _showTranslation = true;

    private EnglishWord Word => EnglishStore.Catalog[_index];

    public EnglishPage()
    {
        InitializeComponent();
        Reload();
    }

    public void Reload()
    {
        TitleText.Text = L.T("英语学习", "English", "英語学習", "영어 학습");
        PrevButton.Content = L.T("上一个", "Previous", "前へ", "이전");
        SpeakButton.Content = L.T("朗读", "Speak", "再生", "읽기");
        NextButton.Content = L.T("下一个", "Next", "次へ", "다음");
        FavoriteButton.Content = L.T("收藏", "Favorite", "お気に入り", "즐겨찾기");
        LearningButton.Content = L.T("学习中", "Learning", "学習中", "학습 중");
        MasteredButton.Content = L.T("已掌握", "Mastered", "習得", "숙달");
        Render();
    }

    private void Render()
    {
        var word = Word;
        var progress = _store.ProgressFor(word.Id);
        var summary = _store.Summary();

        ProgressText.Text = L.T(
            $"今日 {summary.LearnedToday}/{summary.DailyTarget} · 已掌握 {summary.MasteredCount} · 连续 {summary.Streak} 天",
            $"Today {summary.LearnedToday}/{summary.DailyTarget} · Mastered {summary.MasteredCount} · Streak {summary.Streak}d",
            $"今日 {summary.LearnedToday}/{summary.DailyTarget} · 習得 {summary.MasteredCount} · 連続 {summary.Streak}日",
            $"오늘 {summary.LearnedToday}/{summary.DailyTarget} · 숙달 {summary.MasteredCount} · 연속 {summary.Streak}일");
        DailyBar.Value = Math.Clamp((double)summary.LearnedToday / Math.Max(summary.DailyTarget, 1), 0, 1);

        CounterText.Text = $"{_index + 1}/{EnglishStore.Catalog.Count}";
        WordText.Text = word.Word;
        PronunciationText.Text = $"{word.Pronunciation}  {word.PartOfSpeech}";
        TranslationText.Text = _showTranslation ? word.Translation : "•••";
        ExampleText.Text = _showTranslation ? word.Example : "";
        ExampleTranslationText.Text = _showTranslation ? word.ExampleTranslation : "";
        MeaningButton.Content = _showTranslation
            ? L.T("隐藏释义", "Hide meaning", "意味を隠す", "뜻 숨기기")
            : L.T("显示释义", "Show meaning", "意味を表示", "뜻 보기");

        PrevButton.IsEnabled = _index > 0;
        NextButton.IsEnabled = _index < EnglishStore.Catalog.Count - 1;
        FavoriteButton.Content = progress.IsFavorite
            ? L.T("已收藏", "Favorited", "お気に入り済み", "즐겨찾기됨")
            : L.T("收藏", "Favorite", "お気に入り", "즐겨찾기");
        MasteryText.Text = progress.Mastery switch
        {
            4 => L.T("已掌握", "Mastered", "習得", "숙달"),
            2 => L.T("学习中", "Learning", "学習中", "학습 중"),
            1 => L.T("陌生", "Unfamiliar", "苦手", "낯섦"),
            _ => L.T("新词", "New", "新規", "새 단어"),
        };
    }

    private void OnPrevClicked(object? sender, RoutedEventArgs e)
    {
        if (_index <= 0) return;
        _index--;
        _store.RecordShown(Word.Id);
        Render();
    }

    private void OnNextClicked(object? sender, RoutedEventArgs e)
    {
        if (_index >= EnglishStore.Catalog.Count - 1) return;
        _index++;
        _store.RecordShown(Word.Id);
        Render();
    }

    private void OnSpeakClicked(object? sender, RoutedEventArgs e)
    {
        SpeechService.Speak(Word.Word);
        _store.RecordListened(Word.Id);
        Render();
    }

    private void OnToggleMeaningClicked(object? sender, RoutedEventArgs e)
    {
        _showTranslation = !_showTranslation;
        Render();
    }

    private void OnFavoriteClicked(object? sender, RoutedEventArgs e)
    {
        _store.ToggleFavorite(Word.Id);
        Render();
    }

    private void OnLearningClicked(object? sender, RoutedEventArgs e)
    {
        _store.SetMastery(Word.Id, 2);
        Render();
    }

    private void OnMasteredClicked(object? sender, RoutedEventArgs e)
    {
        _store.SetMastery(Word.Id, 4);
        Render();
    }
}
