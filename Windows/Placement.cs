using System;
using System.Windows;
using System.Windows.Forms;
using System.Windows.Media;

namespace TokenQuota;

internal static class Placement
{
    private static double Clamp(double x, double min, double max) => Math.Max(min + 6, Math.Min(x, max - 6));

    private static Rect WorkArea(Window window, bool atCursor)
    {
        var dpi = VisualTreeHelper.GetDpi(window);
        var screen = atCursor ? Screen.FromPoint(Cursor.Position) :
            Screen.FromPoint(new System.Drawing.Point((int)(window.Left * dpi.DpiScaleX), (int)(window.Top * dpi.DpiScaleY)));
        var r = screen.WorkingArea;
        return new Rect(r.X / dpi.DpiScaleX, r.Y / dpi.DpiScaleY, r.Width / dpi.DpiScaleX, r.Height / dpi.DpiScaleY);
    }

    public static void PlaceBadge(Badge badge, Settings settings, bool reset = false)
    {
        if (reset || settings.X == int.MinValue)
        {
            var area = WorkArea(badge, true);
            settings.X = area.Right - 150;
            settings.Y = area.Top + 60;
        }
        badge.Left = settings.X;
        badge.Top = settings.Y;
        ClampBadge(badge);
    }

    public static void ClampBadge(Badge badge)
    {
        var bounds = WorkArea(badge, false);
        badge.Left = Clamp(badge.Left, bounds.Left, bounds.Right - badge.Width);
        badge.Top = Clamp(badge.Top, bounds.Top, bounds.Bottom - badge.Height);
    }

    public static void Details(DetailWindow details, Badge badge, bool fromTray)
    {
        var area = WorkArea(badge, fromTray);
        details.MaxHeight = Math.Max(100, area.Height - 12);
        double x = fromTray ? area.Right - 10 : badge.Left + badge.Width;
        double y = fromTray ? area.Bottom - 10 : badge.Top - 9;
        y -= details.ActualHeight;
        if (y < area.Top && !fromTray) y = badge.Top + badge.Height + 9;
        details.Left = Clamp(x - details.Width, area.Left, area.Right - details.Width);
        details.Top = Clamp(y, area.Top, area.Bottom - details.ActualHeight);
    }
}
