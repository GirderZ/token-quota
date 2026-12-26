using System;
using System.Linq;
using System.Reflection;
using System.Threading;
using System.Windows;

namespace TokenQuota;

internal static class Program
{
    public static readonly string Version = Assembly.GetExecutingAssembly()
        .GetCustomAttribute<AssemblyInformationalVersionAttribute>().InformationalVersion;

    [STAThread]
    public static int Main(string[] args)
    {
        try
        {
            if (args.Contains("--probe"))
            {
                using var client = new QuotaClient();
                var data = client.Fetch().GetAwaiter().GetResult();
                Console.WriteLine(string.Join(",", data.Windows.Select(w => $"{w.Minutes}={w.Percent}%")));
                return 0;
            }
            var app = new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown };
            if (args.Contains("--self-test"))
            {
                WindowsTests.Run(args.Skip(1).FirstOrDefault());
                return 0;
            }
            using var instance = new Mutex(true, @"Local\GirderZ.TokenQuota", out bool first);
            if (!first) return 0;
            using var desktop = new Desktop();
            return app.Run();
        }
        catch (Exception ex)
        {
            if (args.Contains("--self-test")) Console.Error.WriteLine(ex);
            else if (args.Contains("--probe")) Console.Error.WriteLine("无法读取 Codex 额度");
            else MessageBox.Show("启动失败，请检查应用文件与当前用户权限。", "Token额度");
            return 1;
        }
    }
}
