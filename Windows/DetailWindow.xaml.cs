using System;
using System.Linq;
using System.Windows;
using System.Windows.Media;

namespace TokenQuota;

public partial class DetailWindow : Window
{
    private bool expanded;

    public DetailWindow()
    {
        InitializeComponent();
        Credits.Click += (_, _) =>
        {
            expanded = !expanded;
            ExpiryList.Visibility = expanded ? Visibility.Visible : Visibility.Collapsed;
        };
    }

    internal void Render(Snapshot data, string error, bool loading, bool pinned)
    {
        var now = DateTime.Now;
        Pin.Content = pinned ? "\uE840" : "\uE718";
        Pin.Foreground = Theme.Brush(pinned ? "Success" : "Secondary");
        Plan.Text = data?.PlanLabel;
        PlanBadge.Visibility = Plan.Text.Length > 0 ? Visibility.Visible : Visibility.Collapsed;
        Empty.Visibility = data?.Windows.Count > 0 ? Visibility.Collapsed : Visibility.Visible;
        EmptyTitle.Text = loading ? "正在连接 Codex" : "暂无可显示的额度";
        Rows.ItemsSource = data?.Windows.Select(w => new {
            Label = w.Label + "剩余", Percent = w.Percent + "%",
            Filled = new GridLength(w.Remaining, GridUnitType.Star),
            Empty = new GridLength(100 - w.Remaining, GridUnitType.Star),
            Color = Theme.Brush(w.ColorKey), Countdown = w.Countdown(now), ResetTime = w.ResetTime(now)
        }).ToList();
        Error.Text = error;
        Error.Visibility = error == null ? Visibility.Collapsed : Visibility.Visible;
        Credits.IsEnabled = data?.Expiries.Count > 0;
        Credits.Content = data?.ResetCount is int n ? n + " 次" + (Credits.IsEnabled ? "  ⌄" : "") : "未知";
        Credits.Foreground = Theme.Brush(data?.ResetCount > 0 ? "Success" : "Ink");
        ExpiryList.Visibility = expanded && Credits.IsEnabled ? Visibility.Visible : Visibility.Collapsed;
        Expiries.Text = data == null ? "" : string.Join("\n", data.Expiries.Select((d, i) =>
            $"第 {i + 1} 次 · {d:yyyy年M月d日 HH:mm} 到期"));
        Refresh.IsEnabled = !loading;
        UpdateStatus(data, error, loading);
    }

    internal void UpdateStatus(Snapshot data, string error, bool loading)
    {
        int age = data == null ? 0 : Math.Max(0, (int)(DateTime.Now - data.FetchedAt).TotalSeconds);
        bool stale = data == null || error != null || age > 180;
        Status.Foreground = Theme.Brush(loading ? "Secondary" : stale ? "Warning" : "Success");
        Status.Text = "●  " + (loading ? "正在同步" : data == null ? "等待连接" :
            stale ? "旧读数 · 待同步" : $"{age}秒前同步");
    }
}
