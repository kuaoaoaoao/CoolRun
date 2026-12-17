using System;
using System.Linq;
using Avalonia;

namespace CoolRun;

public static class Program
{
    [STAThread]
    public static void Main(string[] args)
    {
        if (args.Contains("--contract-test"))
        {
            Environment.ExitCode = Core.ContractTests.Run();
            return;
        }
        BuildAvaloniaApp().StartWithClassicDesktopLifetime(args);
    }

    public static AppBuilder BuildAvaloniaApp() =>
        AppBuilder.Configure<App>()
            .UsePlatformDetect()
            .LogToTrace();
}
