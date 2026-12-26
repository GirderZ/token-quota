using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace TokenQuota;

internal sealed class Tray : IDisposable
{
    private readonly NotifyIcon icon = new();
    private int? last;
    private Icon image;

    [DllImport("user32.dll")]
    private static extern bool DestroyIcon(IntPtr handle);

    public Tray(Action show, Action menu)
    {
        icon.MouseClick += (_, e) =>
        {
            if (e.Button == MouseButtons.Left) show();
            if (e.Button == MouseButtons.Right) menu();
        };
    }

    public void Update(QuotaWindow main, bool stale)
    {
        var value = main?.Percent;
        var percent = value.HasValue ? value + "%" : "未知";
        icon.Text = $"Token额度 · {main?.Label ?? "Codex"}剩余 {percent}" + (stale ? " · 待同步" : "");
        if (image != null && value == last) return;
        last = value;
        using var bmp = new Bitmap(32, 32);
        using var canvas = Graphics.FromImage(bmp);
        canvas.SmoothingMode = SmoothingMode.AntiAlias;
        canvas.FillEllipse(Brushes.White, 0, 0, 32, 32);
        using var font = new Font("Segoe UI", value == 100 ? 15 : 20, FontStyle.Bold, GraphicsUnit.Pixel);
        using var format = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center };
        canvas.DrawString(value?.ToString() ?? "–", font, Brushes.Black, new RectangleF(0, 0, 32, 31), format);
        var handle = bmp.GetHicon();
        try
        {
            var old = image;
            image = (Icon)Icon.FromHandle(handle).Clone();
            icon.Icon = image;
            icon.Visible = true;
            old?.Dispose();
        }
        finally { DestroyIcon(handle); }
    }

    public void Dispose()
    {
        icon.Dispose();
        image?.Dispose();
    }
}
