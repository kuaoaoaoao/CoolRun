using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Interactivity;
using CoolRun.Core;
using CoolRun.Services;

namespace CoolRun.Modules.Agent;

public partial class AgentPage : UserControl
{
    private readonly AgentService _service = AgentService.Shared;
    private readonly List<AgentMessage> _history = [];
    private bool _busy;

    public AgentPage()
    {
        InitializeComponent();
        Reload();
    }

    public void Reload()
    {
        TitleText.Text = L.T("AI 助手", "AI Assistant", "AI アシスタント", "AI 도우미");
        ClearButton.Content = L.T("清空", "Clear", "クリア", "지우기");
        SendButton.Content = L.T("发送", "Send", "送信", "보내기");
        ModelText.Text = $"{_service.CurrentProtocol} · {_service.Model}";
        if (string.IsNullOrWhiteSpace(ChatLog.Text))
        {
            ChatLog.Text = L.T(
                "在设置里配置模型接入后，就可以在这里对话。",
                "Configure a model provider in Settings to start chatting.",
                "設定でモデルを設定すると、ここで会話できます。",
                "설정에서 모델 제공자를 구성하면 여기서 대화할 수 있습니다.");
        }
    }

    private async void OnSendClicked(object? sender, RoutedEventArgs e) => await SendAsync();

    private async void OnInputKeyDown(object? sender, KeyEventArgs e)
    {
        if (e.Key == Key.Enter && !e.KeyModifiers.HasFlag(KeyModifiers.Shift))
        {
            e.Handled = true;
            await SendAsync();
        }
    }

    private async Task SendAsync()
    {
        if (_busy) return;
        var text = InputBox.Text?.Trim();
        if (string.IsNullOrEmpty(text)) return;

        _busy = true;
        SendButton.IsEnabled = false;
        InputBox.Text = string.Empty;
        StatusText.Text = L.T("思考中…", "Thinking…", "考え中…", "생각 중…");
        AppendLine("You", text);
        try
        {
            var reply = await _service.SendAsync(_history, text);
            _history.Add(new AgentMessage("user", text));
            _history.Add(new AgentMessage("assistant", reply));
            AppendLine("Assistant", reply);
            StatusText.Text = string.Empty;
        }
        catch (Exception ex)
        {
            StatusText.Text = ex.Message;
        }
        finally
        {
            _busy = false;
            SendButton.IsEnabled = true;
        }
    }

    private void AppendLine(string role, string text)
    {
        ChatLog.Text = string.IsNullOrEmpty(ChatLog.Text) ? $"{role}: {text}" : $"{ChatLog.Text}\n\n{role}: {text}";
        ChatLog.CaretIndex = ChatLog.Text.Length;
    }

    private void OnClearClicked(object? sender, RoutedEventArgs e)
    {
        _history.Clear();
        ChatLog.Text = string.Empty;
        StatusText.Text = string.Empty;
    }
}
