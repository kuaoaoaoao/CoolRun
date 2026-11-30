using System;
using System.IO;

namespace CoolRun.Core;

/// <summary>
/// 应用数据目录与文件路径。对齐 macOS 版：用户数据全部落在本地 Application Support，
/// Windows 上对应 %APPDATA%\CoolRun，其余平台退到 ~/.config/CoolRun。
/// </summary>
public static class AppPaths
{
    private static readonly Lazy<string> RootLazy = new(ResolveRoot);

    /// <summary>数据根目录，首次访问时自动创建。</summary>
    public static string Root => RootLazy.Value;

    private static string ResolveRoot()
    {
        var root = Environment.OSVersion.Platform == PlatformID.Win32NT
            ? Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData, Environment.SpecialFolderOption.Create),
                "CoolRun")
            : Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.UserProfile),
                ".config",
                "CoolRun");

        // 注意：本类自己有个 Directory(string) 方法，会遮蔽 System.IO.Directory，
        // 所以这里必须写全名。
        System.IO.Directory.CreateDirectory(root);
        return root;
    }

    /// <summary>取一个数据文件的完整路径（不保证文件已存在）。</summary>
    public static string File(string name) => Path.Combine(Root, name);

    /// <summary>取一个数据目录的完整路径，按需创建。</summary>
    public static string Directory(string name)
    {
        var path = Path.Combine(Root, name);
        System.IO.Directory.CreateDirectory(path);
        return path;
    }
}
