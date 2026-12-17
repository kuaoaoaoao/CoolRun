using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;

namespace CoolRun.Core;

/// <summary>
/// 跨语言契约夹具测试：读取仓库根目录的 tests/fixtures，验证与 Swift / iOS / watchOS 共用的 JSON 形状。
/// 用法：dotnet run -- --contract-test
/// </summary>
public static class ContractTests
{
    public static int Run()
    {
        var failures = new List<string>();
        var fixtures = FindFixturesDirectory();
        if (fixtures is null)
        {
            Console.WriteLine("CONTRACT FAIL: tests/fixtures not found");
            return 1;
        }

        Check(fixtures, "clipboard_history.json", failures, root =>
        {
            Expect(root.GetProperty("version").GetInt32() == 1, "clipboard version == 1");
            var entries = root.GetProperty("entries");
            Expect(entries.GetArrayLength() >= 3, "clipboard has >= 3 entries");
            Expect(entries[0].GetProperty("isPinned").GetBoolean(), "first entry pinned");
            Expect(entries[1].TryGetProperty("imageFileName", out _), "image entry has imageFileName");
            Expect(entries[1].TryGetProperty("imageWidth", out _), "image entry has imageWidth");
            Expect(entries[2].TryGetProperty("filePaths", out var paths) && paths.ValueKind == JsonValueKind.Array, "file entry has filePaths");
        });

        Check(fixtures, "notes.json", failures, root =>
        {
            Expect(root.GetProperty("version").GetInt32() == 1, "notes version == 1");
            var groups = root.GetProperty("groups");
            var notes = root.GetProperty("notes");
            Expect(groups.GetArrayLength() >= 1, "notes has groups");
            Expect(notes.GetArrayLength() >= 1, "notes has notes");
            var groupId = groups[0].GetProperty("id").GetString();
            Expect(notes[0].GetProperty("groupID").GetString() == groupId, "note references group");
        });

        Check(fixtures, "calendar.json", failures, root =>
        {
            var birthday = root.GetProperty("birthdays")[0];
            Expect(birthday.TryGetProperty("lunarMonth", out _), "birthday has lunarMonth");
            var countdown = root.GetProperty("countdowns")[0];
            Expect(countdown.TryGetProperty("isLunar", out _), "countdown has isLunar");
            Expect(countdown.TryGetProperty("targetYear", out _), "countdown has targetYear");
        });

        Check(fixtures, "portable_backup.json", failures, root =>
        {
            Expect(root.GetProperty("schemaVersion").GetInt32() == 1, "backup schemaVersion == 1");
            Expect(root.GetProperty("notes").GetProperty("notes").GetArrayLength() >= 1, "backup has notes");
            Expect(root.GetProperty("clipboard").GetProperty("entries").GetArrayLength() >= 1, "backup has clipboard");
        });

        if (failures.Count == 0)
        {
            Console.WriteLine("CONTRACT RESULT: PASS (4 fixtures)");
            return 0;
        }

        foreach (var failure in failures)
        {
            Console.WriteLine("CONTRACT FAIL: " + failure);
        }
        return 1;
    }

    private static void Check(string directory, string fileName, List<string> failures, Action<JsonElement> validate)
    {
        var path = Path.Combine(directory, fileName);
        if (!File.Exists(path))
        {
            failures.Add($"{fileName}: missing");
            return;
        }
        try
        {
            using var doc = JsonDocument.Parse(File.ReadAllText(path));
            validate(doc.RootElement);
        }
        catch (Exception ex)
        {
            failures.Add($"{fileName}: {ex.Message}");
        }
    }

    private static void Expect(bool condition, string message)
    {
        if (!condition) throw new InvalidOperationException(message);
    }

    private static string? FindFixturesDirectory()
    {
        foreach (var start in new[] { Environment.CurrentDirectory, AppContext.BaseDirectory })
        {
            var current = new DirectoryInfo(start);
            while (current is not null)
            {
                var candidate = Path.Combine(current.FullName, "tests", "fixtures");
                if (Directory.Exists(candidate)) return candidate;
                current = current.Parent;
            }
        }
        return null;
    }
}
