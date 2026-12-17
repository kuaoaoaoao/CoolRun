using System;
using System.Threading.Tasks;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using CoolRun.Core;
using CoolRun.Services;

namespace CoolRun.Modules.Diagnostics;

public partial class DiagnosticsPage : UserControl
{
    private static readonly IBrush OkBrush = new SolidColorBrush(Color.FromRgb(0x2E, 0xC2, 0x6B));
    private static readonly IBrush WarnBrush = new SolidColorBrush(Color.FromRgb(0xE8, 0xA8, 0x3C));
    private static readonly IBrush FailBrush = new SolidColorBrush(Color.FromRgb(0xF2, 0x52, 0x52));
    private static readonly IBrush PrimaryBrush = new SolidColorBrush(Color.FromRgb(0xE8, 0xEA, 0xF0));
    private static readonly IBrush SecondaryBrush = new SolidColorBrush(Color.FromRgb(0xA6, 0xAB, 0xBB));

    private bool _running;

    public DiagnosticsPage()
    {
        InitializeComponent();
        Reload();
    }

    public void Reload()
    {
        TitleText.Text = L.T("诊断", "Diagnostics", "診断", "진단");
        RunButton.Content = L.T("运行检查", "Run checks", "チェック実行", "검사 실행");
        HintText.Text = L.T(
            "检查网络分层、磁盘占用与 Claude 环境变量（不会显示密钥内容）。",
            "Checks network layers, disk usage and Claude environment variables (secrets are never shown).",
            "ネットワーク、ディスク使用量、Claude 環境変数を確認します（秘密情報は表示しません）。",
            "네트워크, 디스크 사용량, Claude 환경 변수를 점검합니다(비밀 값은 표시하지 않음).");
        if (ResultList.Children.Count == 0)
        {
            ResultList.Children.Add(new TextBlock
            {
                Text = L.T("点击「运行检查」开始。", "Click \"Run checks\" to start.", "「チェック実行」を押して開始します。", "\"검사 실행\"을 눌러 시작하세요."),
                Foreground = SecondaryBrush,
                FontSize = 11.5,
            });
        }
    }

    private async void OnRunClicked(object? sender, RoutedEventArgs e)
    {
        if (_running) return;
        _running = true;
        RunButton.IsEnabled = false;
        ResultList.Children.Clear();
        ResultList.Children.Add(new TextBlock { Text = L.T("检查中…", "Running…", "実行中…", "실행 중…"), Foreground = SecondaryBrush, FontSize = 11.5 });
        try
        {
            var items = await DiagnosticsService.Shared.RunAsync();
            ResultList.Children.Clear();
            foreach (var item in items)
            {
                var dot = new TextBlock
                {
                    Text = "●",
                    Foreground = item.Ok ? OkBrush : (item.Warning ? WarnBrush : FailBrush),
                    FontSize = 11,
                    VerticalAlignment = VerticalAlignment.Top,
                    Margin = new Thickness(0, 2, 6, 0),
                };
                var stack = new StackPanel { Spacing = 2 };
                stack.Children.Add(new TextBlock { Text = item.Name, Foreground = PrimaryBrush, FontSize = 12.5, FontWeight = FontWeight.SemiBold });
                stack.Children.Add(new TextBlock { Text = item.Detail, Foreground = SecondaryBrush, FontSize = 11, TextWrapping = TextWrapping.Wrap });
                var row = new DockPanel();
                row.Children.Add(dot);
                row.Children.Add(stack);
                ResultList.Children.Add(row);
            }
        }
        catch (Exception ex)
        {
            ResultList.Children.Clear();
            ResultList.Children.Add(new TextBlock { Text = ex.Message, Foreground = FailBrush, FontSize = 11.5, TextWrapping = TextWrapping.Wrap });
        }
        finally
        {
            _running = false;
            RunButton.IsEnabled = true;
        }
    }
}
