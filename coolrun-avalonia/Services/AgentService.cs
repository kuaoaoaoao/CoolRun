using System;
using System.Collections.Generic;
using System.Linq;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using CoolRun.Core;

namespace CoolRun.Services;

public sealed record AgentMessage(string Role, string Content);

public sealed class AgentService
{
    public static readonly AgentService Shared = new();

    private readonly HttpClient _client = new() { Timeout = TimeSpan.FromSeconds(60) };

    public string CurrentProtocol => AppSettings.Shared.AgentProtocol;
    public string BaseUrl => string.IsNullOrWhiteSpace(AppSettings.Shared.AgentBaseUrl) ? DefaultBaseUrl(CurrentProtocol) : AppSettings.Shared.AgentBaseUrl;
    public string Model => string.IsNullOrWhiteSpace(AppSettings.Shared.AgentModel) ? DefaultModel(CurrentProtocol) : AppSettings.Shared.AgentModel;
    public string ApiKey => SecretStore.Get("agent:" + CurrentProtocol);

    public static string DefaultBaseUrl(string protocol) => protocol switch
    {
        "anthropicMessages" => "https://api.anthropic.com",
        "ollama" => "http://localhost:11434",
        _ => "https://api.openai.com",
    };

    public static string DefaultModel(string protocol) => protocol switch
    {
        "openAIResponses" => "gpt-4.1-mini",
        "anthropicMessages" => "claude-sonnet-4-20250514",
        "ollama" => "qwen2.5:3b",
        _ => "gpt-4o-mini",
    };

    public async Task<string> SendAsync(IReadOnlyList<AgentMessage> history, string input, CancellationToken ct = default)
    {
        var protocol = CurrentProtocol;
        if (protocol != "ollama" && string.IsNullOrWhiteSpace(ApiKey))
        {
            throw new InvalidOperationException(L.T(
                "请先在设置中填写 API Key。",
                "Please set an API key in Settings first.",
                "先に設定で API キーを入力してください。",
                "먼저 설정에서 API 키를 입력하세요."));
        }

        var messages = history.ToList();
        messages.Add(new AgentMessage("user", input));
        var system = L.T(
            "You are CoolRun's concise assistant. Reply in the user's language.",
            "You are CoolRun's concise assistant. Reply in the user's language.",
            "あなたは CoolRun の簡潔なアシスタントです。ユーザーの言語で答えてください。",
            "당신은 CoolRun의 간결한 도우미입니다. 사용자의 언어로 답하세요.");

        return protocol switch
        {
            "anthropicMessages" => await SendAnthropicAsync(messages, system, ct).ConfigureAwait(false),
            "ollama" => await SendOllamaAsync(messages, system, ct).ConfigureAwait(false),
            "openAIResponses" => await SendResponsesAsync(messages, system, ct).ConfigureAwait(false),
            _ => await SendOpenAIChatAsync(messages, system, ct).ConfigureAwait(false),
        };
    }

    private async Task<string> SendOpenAIChatAsync(List<AgentMessage> messages, string system, CancellationToken ct)
    {
        var payload = new
        {
            model = Model,
            messages = new[] { new { role = "system", content = system } }
                .Concat(messages.Select(m => new { role = m.Role, content = m.Content })),
            temperature = 0.6,
        };
        using var request = new HttpRequestMessage(HttpMethod.Post, Endpoint("/v1/chat/completions"));
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", ApiKey);
        request.Content = JsonContent(payload);
        using var doc = await SendJsonAsync(request, ct).ConfigureAwait(false);
        var content = doc.RootElement.GetProperty("choices")[0].GetProperty("message").GetProperty("content");
        return content.ValueKind == JsonValueKind.String ? content.GetString() ?? "" : content.ToString();
    }

    private async Task<string> SendResponsesAsync(List<AgentMessage> messages, string system, CancellationToken ct)
    {
        var transcript = string.Join("\n", messages.Select(m => $"{m.Role}: {m.Content}"));
        var payload = new { model = Model, input = system + "\n\n" + transcript };
        using var request = new HttpRequestMessage(HttpMethod.Post, Endpoint("/v1/responses"));
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", ApiKey);
        request.Content = JsonContent(payload);
        using var doc = await SendJsonAsync(request, ct).ConfigureAwait(false);
        if (doc.RootElement.TryGetProperty("output_text", out var text) && text.ValueKind == JsonValueKind.String)
        {
            return text.GetString() ?? "";
        }
        if (doc.RootElement.TryGetProperty("output", out var output) && output.ValueKind == JsonValueKind.Array)
        {
            var parts = new List<string>();
            foreach (var item in output.EnumerateArray())
            {
                if (!item.TryGetProperty("content", out var contents) || contents.ValueKind != JsonValueKind.Array) continue;
                foreach (var part in contents.EnumerateArray())
                {
                    if (part.TryGetProperty("text", out var value) && value.ValueKind == JsonValueKind.String)
                    {
                        parts.Add(value.GetString() ?? "");
                    }
                }
            }
            return string.Join("", parts);
        }
        return "";
    }

    private async Task<string> SendAnthropicAsync(List<AgentMessage> messages, string system, CancellationToken ct)
    {
        var payload = new
        {
            model = Model,
            max_tokens = 1024,
            system,
            messages = messages.Where(m => m.Role != "system")
                .Select(m => new { role = m.Role == "assistant" ? "assistant" : "user", content = m.Content }),
        };
        using var request = new HttpRequestMessage(HttpMethod.Post, Endpoint("/v1/messages"));
        request.Headers.Add("x-api-key", ApiKey);
        request.Headers.Add("anthropic-version", "2023-06-01");
        request.Content = JsonContent(payload);
        using var doc = await SendJsonAsync(request, ct).ConfigureAwait(false);
        if (doc.RootElement.TryGetProperty("content", out var content) && content.ValueKind == JsonValueKind.Array)
        {
            var parts = new List<string>();
            foreach (var part in content.EnumerateArray())
            {
                if (part.TryGetProperty("text", out var value) && value.ValueKind == JsonValueKind.String)
                {
                    parts.Add(value.GetString() ?? "");
                }
            }
            return string.Join("", parts);
        }
        return "";
    }

    private async Task<string> SendOllamaAsync(List<AgentMessage> messages, string system, CancellationToken ct)
    {
        var payload = new
        {
            model = Model,
            stream = false,
            messages = new[] { new { role = "system", content = system } }
                .Concat(messages.Select(m => new { role = m.Role, content = m.Content })),
        };
        using var request = new HttpRequestMessage(HttpMethod.Post, Endpoint("/api/chat"));
        request.Content = JsonContent(payload);
        using var doc = await SendJsonAsync(request, ct).ConfigureAwait(false);
        return doc.RootElement.GetProperty("message").GetProperty("content").GetString() ?? "";
    }

    private string Endpoint(string path)
    {
        var trimmed = BaseUrl.TrimEnd('/');
        if (trimmed.EndsWith("/v1", StringComparison.OrdinalIgnoreCase) && path.StartsWith("/v1/", StringComparison.OrdinalIgnoreCase))
        {
            return trimmed + path[3..];
        }
        return trimmed + path;
    }

    private static StringContent JsonContent(object payload) =>
        new(JsonSerializer.Serialize(payload), Encoding.UTF8, "application/json");

    private async Task<JsonDocument> SendJsonAsync(HttpRequestMessage request, CancellationToken ct)
    {
        using var response = await _client.SendAsync(request, ct).ConfigureAwait(false);
        var body = await response.Content.ReadAsStringAsync(ct).ConfigureAwait(false);
        if (!response.IsSuccessStatusCode)
        {
            string message = body;
            try
            {
                using var errorDoc = JsonDocument.Parse(body);
                if (errorDoc.RootElement.TryGetProperty("error", out var error) && error.TryGetProperty("message", out var text))
                {
                    message = text.GetString() ?? body;
                }
            }
            catch { }
            throw new InvalidOperationException($"HTTP {(int)response.StatusCode}: {message}");
        }
        return JsonDocument.Parse(body);
    }
}
