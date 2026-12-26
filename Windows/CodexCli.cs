using System;
using System.Diagnostics;
using System.IO;
using System.Linq;

namespace TokenQuota;

internal static class CodexCli
{
    public static ProcessStartInfo Command()
    {
        var path = Find();
        if (path == null) throw new QuotaError("未找到 Codex CLI，请安装并登录 Codex");
        var info = new ProcessStartInfo(path, "app-server --stdio")
        {
            UseShellExecute = false, CreateNoWindow = true,
            RedirectStandardInput = true, RedirectStandardOutput = true, RedirectStandardError = true,
            StandardOutputEncoding = System.Text.Encoding.UTF8
        };
        // npm 的启动器是 .cmd，路径通过独立的环境变量传入。
        if (path.EndsWith(".cmd", StringComparison.OrdinalIgnoreCase))
        {
            info.FileName = Path.Combine(Environment.SystemDirectory, "cmd.exe");
            info.EnvironmentVariables["TOKEN_QUOTA_CLI"] = path;
            info.Arguments = "/d /v:off /s /c \"\"%TOKEN_QUOTA_CLI%\" app-server --stdio\"";
        }
        return info;
    }

    private static string Find()
    {
        var custom = Environment.GetEnvironmentVariable("CODEX_BADGE_CLI");
        if (custom != null && File.Exists(custom)) return Path.GetFullPath(custom);
        var directories = (Environment.GetEnvironmentVariable("PATH") ?? "").Split(';')
            .Select(p => p.Trim().Trim('"'))
            .Concat(new[] { @"%APPDATA%\npm", @"%USERPROFILE%\.local\bin",
                @"%LOCALAPPDATA%\Programs\Codex\resources", @"%LOCALAPPDATA%\Microsoft\WinGet\Links" })
            .Select(Environment.ExpandEnvironmentVariables)
            .Where(p => p.Length > 2 && p[1] == ':' && (p[2] == '\\' || p[2] == '/'));
        foreach (var dir in directories)
            foreach (var name in new[] { "codex.exe", "codex.cmd" })
            {
                var file = Path.Combine(dir, name);
                if (File.Exists(file)) return file;
            }

        // 商店安装目录带版本号，向系统查询，避免硬编码版本或扫描 WindowsApps。
        var ps = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
        var info = new ProcessStartInfo(ps,
            "-NoProfile -NonInteractive -Command \"(Get-AppxPackage OpenAI.Codex | Select-Object -First 1).InstallLocation\"")
        {
            UseShellExecute = false, CreateNoWindow = true, RedirectStandardOutput = true
        };
        if (!File.Exists(ps)) return null;
        using var query = Process.Start(info);
        if (!query.WaitForExit(5000)) { query.Kill(); return null; }
        var root = query.StandardOutput.ReadLine();
        if (string.IsNullOrWhiteSpace(root)) return null;
        var exe = Path.Combine(root, @"app\resources\codex.exe");
        return File.Exists(exe) ? exe : null;
    }
}
