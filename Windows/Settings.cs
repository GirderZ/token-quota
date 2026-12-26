using Microsoft.Win32;
using System;
using System.Diagnostics;
using System.Linq;
using System.Windows;
using System.Windows.Media;

namespace TokenQuota;

internal static class Theme
{
    public static readonly string[] Names = { "跟随系统", "浅色", "深色" };
    public static Brush Brush(string key) => (Brush)Application.Current.Resources[key];

    public static void Apply(int theme)
    {
        bool dark = theme == 2 || theme == 0 && Registry.GetValue(
            @"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize",
            "AppsUseLightTheme", 1) is 0;

        void Set(string key, string light, string night)
        {
            var brush = new SolidColorBrush((Color)ColorConverter.ConvertFromString(dark ? night : light));
            brush.Freeze();
            Application.Current.Resources[key] = brush;
        }
        Set("Surface", "#FFFFFF", "#212121");
        Set("Card", "#F7F7F8", "#2F2F2F");
        Set("Track", "#E5E5E5", "#484848");
        Set("Ink", "#0D0D0D", "#ECECEC");
        Set("Secondary", "#676767", "#B4B4B4");
        Set("Success", "#078565", "#42C99A");
        Set("Warning", "#9A6B00", "#F3C752");
        Set("Danger", "#C83E3E", "#F47C7C");
    }
}

internal sealed class Settings
{
    private const string Key = @"HKEY_CURRENT_USER\Software\GirderZ\TokenQuota";
    private const string Run = @"Software\Microsoft\Windows\CurrentVersion\Run";
    private const string Name = "TokenQuota";
    private static string Command => "\"" + System.Windows.Forms.Application.ExecutablePath + "\"";
    private static int Read(string key, int fallback) => Registry.GetValue(Key, key, null) is int n ? n : fallback;

    public bool Floating = Read("Floating", 1) != 0;
    public bool Pinned = Read("Pinned", 1) != 0;
    public bool FollowHost = Read("FollowHost", 0) != 0;
    public int Appearance = Math.Max(0, Math.Min(2, Read("Appearance", 0)));
    public double X = Read("X", int.MinValue);
    public double Y = Read("Y", int.MinValue);

    public void Save()
    {
        Registry.SetValue(Key, "Floating", Floating ? 1 : 0);
        Registry.SetValue(Key, "Pinned", Pinned ? 1 : 0);
        Registry.SetValue(Key, "FollowHost", FollowHost ? 1 : 0);
        Registry.SetValue(Key, "Appearance", Appearance);
        Registry.SetValue(Key, "X", (int)X);
        Registry.SetValue(Key, "Y", (int)Y);
    }

    public static bool StartAtLogin
    {
        get => Registry.GetValue(@"HKEY_CURRENT_USER\" + Run, Name, null) as string == Command;
        set
        {
            using var key = Registry.CurrentUser.CreateSubKey(Run);
            if (value) key.SetValue(Name, Command);
            else key.DeleteValue(Name, false);
        }
    }

    public static bool HostRunning()
    {
        foreach (string name in new[] { "Codex", "ChatGPT" })
        {
            var apps = Process.GetProcessesByName(name);
            try { if (apps.Any(p => p.MainWindowHandle != IntPtr.Zero)) return true; }
            finally { foreach (var app in apps) app.Dispose(); }
        }
        return false;
    }
}
