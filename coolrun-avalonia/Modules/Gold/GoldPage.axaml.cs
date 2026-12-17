using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using CoolRun.Core;
using CoolRun.Services;

namespace CoolRun.Modules.Gold;

/// <summary>
/// 金价分析页。数据全部来自 <see cref="GoldService"/>（HTTP）与
/// <see cref="TechnicalIndicators"/>（纯计算），没有任何平台绑定，可直接沿用。
/// </summary>
public partial class GoldPage : UserControl
{
    // 中国市场惯例：涨红、跌绿。和「系统健康」的绿好红坏语义相反，不要混用。
    private static readonly IBrush RisingBrush = new SolidColorBrush(Color.FromRgb(0xF2, 0x52, 0x52));
    private static readonly IBrush FallingBrush = new SolidColorBrush(Color.FromRgb(0x2E, 0xC2, 0x6B));
    private static readonly IBrush NeutralBrush = new SolidColorBrush(Color.FromRgb(0x8C, 0x8F, 0x99));
    private static readonly IBrush ValueBrush = new SolidColorBrush(Color.FromRgb(0xE8, 0xEA, 0xF0));

    private string _range = "today";
    private bool _loadedOnce;

    public GoldPage()
    {
        InitializeComponent();
    }

    /// <summary>最近一次成功拿到的现价，供「今天」模块和托盘复用。</summary>
    public GoldQuote? LastQuote { get; private set; }

    /// <summary>首次进入或按刷新节奏调用。已经在加载时不重复发起。</summary>
    public async Task RefreshAsync(bool force = false)
    {
        if (!force && _loadedOnce && !IsEffectivelyVisible)
        {
            return;
        }
        _loadedOnce = true;

        await Task.WhenAll(
            RefreshQuoteAsync(),
            RefreshChartAsync(_range),
            RefreshTechnicalAsync(),
            RefreshMultiSourceAsync());
    }

    /// <summary>切区间时只重画走势，不必把现价和指标一起重拉。</summary>
    public Task RefreshChartOnlyAsync() => RefreshChartAsync(_range);

    private async Task RefreshQuoteAsync()
    {
        try
        {
            var quote = await GoldService.Shared.FetchQuoteAsync();
            LastQuote = quote;

            GoldPriceText.Text = $"¥{quote.CnyPerGram:F2}";
            var stamp = quote.UpdatedAt.ToLocalTime().ToString("HH:mm:ss");
            GoldUpdatedText.Text = quote.IsMarketClosed
                ? L.T($"更新于 {stamp} · 休市", $"Updated {stamp} · Closed", $"更新 {stamp} · 休場", $"업데이트 {stamp} · 장 마감")
                : L.T($"更新于 {stamp}", $"Updated {stamp}", $"更新 {stamp}", $"업데이트 {stamp}");

            if (quote is { ChangeAmount: { } amount, ChangeRatePercent: { } rate })
            {
                GoldChangeText.Text = $"{amount:+0.00;-0.00} ({rate:+0.00;-0.00}%)";
                GoldChangeText.Foreground = amount > 0 ? RisingBrush : amount < 0 ? FallingBrush : NeutralBrush;
            }
            else
            {
                GoldChangeText.Text = "--";
                GoldChangeText.Foreground = NeutralBrush;
            }

            HideError();
        }
        catch (Exception error)
        {
            ShowError(L.T($"现价加载失败：{error.Message}", $"Failed to load quote: {error.Message}", $"現在値の読み込みに失敗：{error.Message}", $"현재가 불러오기 실패: {error.Message}"));
        }
    }

    private async Task RefreshChartAsync(string range)
    {
        try
        {
            var points = range == "today"
                ? await GoldService.Shared.FetchTodayPricesAsync()
                : await GoldService.Shared.FetchHistoryPricesAsync(range);

            if (points.Count == 0)
            {
                Chart.Points = [];
                ChartStartText.Text = "--";
                ChartEndText.Text = "--";
                return;
            }

            Chart.Points = points;
            var format = range == "today" ? "HH:mm" : "MM-dd";
            ChartStartText.Text = points[0].Timestamp.ToLocalTime().ToString(format);
            ChartEndText.Text = points[^1].Timestamp.ToLocalTime().ToString(format);
        }
        catch (Exception error)
        {
            ShowError(L.T($"走势加载失败：{error.Message}", $"Failed to load chart: {error.Message}", $"チャートの読み込みに失敗：{error.Message}", $"차트 불러오기 실패: {error.Message}"));
        }
    }

    private async Task RefreshTechnicalAsync()
    {
        try
        {
            var history = await GoldService.Shared.FetchHistoryPricesAsync("q");
            var quote = await GoldService.Shared.FetchQuoteAsync();
            var prices = history.Select(point => point.Price).ToList();
            var snapshot = TechnicalIndicators.BuildSnapshot(prices, quote.CnyPerGram);

            IndicatorGrid.Children.Clear();
            AddIndicator("MA5", Format(snapshot.Sma5));
            AddIndicator("MA20", Format(snapshot.Sma20));
            AddIndicator("RSI(14)", Format(snapshot.Rsi14));
            AddIndicator("MACD", Format(snapshot.MacdHistogram, "F3"));
            AddIndicator(L.S("布林上轨"), Format(snapshot.BollingerUpper));
            AddIndicator(L.S("布林下轨"), Format(snapshot.BollingerLower));
            AddIndicator(L.S("支撑位"), Format(snapshot.SupportLevel));
            AddIndicator(L.S("压力位"), Format(snapshot.ResistanceLevel));

            TechHintText.Text = BuildHint(snapshot);
        }
        catch
        {
            TechHintText.Text = L.S("技术指标加载失败");
        }
    }

    private async Task RefreshMultiSourceAsync()
    {
        try
        {
            var prices = await GoldService.Shared.FetchMultiSourcePricesAsync();
            MultiSourceList.Children.Clear();

            if (prices.Count == 0)
            {
                MultiSourceList.Children.Add(new TextBlock
                {
                    Text = L.S("暂无多平台报价"),
                    Classes = { "hint" },
                });
                return;
            }

            foreach (var item in prices)
            {
                var row = new DockPanel { Margin = new Thickness(0, 3) };
                row.Children.Add(new TextBlock
                {
                    Text = item.Name,
                    Foreground = NeutralBrush,
                    FontSize = 12,
                });
                row.Children.Add(new TextBlock
                {
                    Text = item.ChangeRatePercent is { } rate
                        ? $"¥{item.Price:F2}  {rate:+0.00;-0.00}%"
                        : $"¥{item.Price:F2}",
                    Foreground = item.ChangeRatePercent switch
                    {
                        > 0 => RisingBrush,
                        < 0 => FallingBrush,
                        _ => ValueBrush,
                    },
                    FontSize = 12,
                    FontWeight = FontWeight.SemiBold,
                    HorizontalAlignment = HorizontalAlignment.Right,
                });
                MultiSourceList.Children.Add(row);
            }
        }
        catch
        {
            // 多源接口失败不影响主功能
        }
    }

    private void OnRangeClicked(object? sender, RoutedEventArgs e)
    {
        if (sender is not Button button || button.Tag is not string range)
        {
            return;
        }

        _range = range;
        foreach (var child in RangeSelector.Children.OfType<Button>())
        {
            child.Classes.Set("active", ReferenceEquals(child, button));
        }
        _ = RefreshChartAsync(range);
    }

    private void AddIndicator(string label, string value)
    {
        var cell = new DockPanel { Margin = new Thickness(0, 3) };
        cell.Children.Add(new TextBlock { Text = label, Foreground = NeutralBrush, FontSize = 12 });
        cell.Children.Add(new TextBlock
        {
            Text = value,
            Foreground = ValueBrush,
            FontSize = 12,
            FontWeight = FontWeight.SemiBold,
            HorizontalAlignment = HorizontalAlignment.Right,
            Margin = new Thickness(0, 0, 10, 0),
        });
        IndicatorGrid.Children.Add(cell);
    }

    private static string BuildHint(TechnicalSnapshot snapshot)
    {
        var hints = new List<string>();
        if (snapshot.Rsi14 is { } rsi)
        {
            hints.Add(rsi >= 70 ? L.S("RSI 超买区") : rsi <= 30 ? L.S("RSI 超卖区") : L.S("RSI 中性"));
        }
        if (snapshot.MacdHistogram is { } histogram)
        {
            hints.Add(histogram >= 0 ? L.S("MACD 多头动能") : L.S("MACD 空头动能"));
        }
        return hints.Count > 0 ? string.Join(" · ", hints) : L.S("数据不足");
    }

    private static string Format(double? value, string format = "F2") => value?.ToString(format) ?? "--";

    private void ShowError(string message)
    {
        GoldErrorText.Text = message;
        GoldErrorText.IsVisible = true;
    }

    private void HideError() => GoldErrorText.IsVisible = false;
}
