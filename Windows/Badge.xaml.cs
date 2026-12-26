using System;
using System.Windows;
using System.Windows.Input;
using System.Windows.Media;

namespace TokenQuota;

public partial class Badge : Window
{
    public event Action Clicked, Moved, Reset;
    private Point start;
    private bool dragged;

    public Badge() => InitializeComponent();

    internal void Render(QuotaWindow main, bool stale)
    {
        Percent.Text = main == null ? "—%" : main.Percent + "%";
        Percent.Foreground = Arc.Stroke = Theme.Brush(main?.ColorKey ?? "Secondary");
        Arc.StrokeDashArray = new DoubleCollection { (main?.Remaining ?? 0) / 100 * Math.PI * 19 / 3, 24 };
        Stale.Visibility = stale ? Visibility.Visible : Visibility.Collapsed;
    }

    protected override void OnMouseLeftButtonDown(MouseButtonEventArgs e)
    {
        if (e.ClickCount == 2) { Reset?.Invoke(); return; }
        start = e.GetPosition(this);
        dragged = false;
        CaptureMouse();
    }

    protected override void OnMouseMove(MouseEventArgs e)
    {
        if (!IsMouseCaptured) return;
        var offset = e.GetPosition(this) - start;
        if (!dragged && offset.Length < SystemParameters.MinimumHorizontalDragDistance) return;
        dragged = true;
        Left += offset.X;
        Top += offset.Y;
    }

    protected override void OnMouseLeftButtonUp(MouseButtonEventArgs e)
    {
        if (!IsMouseCaptured) return;
        ReleaseMouseCapture();
        if (dragged) Moved?.Invoke();
        else Clicked?.Invoke();
    }
}
