using Microsoft.Win32;
using System;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Threading;

namespace TokenQuota;

internal sealed class Desktop : IDisposable
{
    private readonly Settings settings = new();
    private readonly QuotaClient client = new();
    private readonly Badge badge = new();
    private readonly DetailWindow details = new();
    private readonly Tray tray;
    private readonly DispatcherTimer clock = new() { Interval = TimeSpan.FromSeconds(1) };
    private readonly DispatcherTimer hide = new() { Interval = TimeSpan.FromMilliseconds(400) };
    private Snapshot data;
    private string error;
    private bool loading, held, fromTray, menuOpen, closed;
    private DateTime nextSync, lastScroll;
    private bool Stale => error != null || data == null || (DateTime.Now - data.FetchedAt).TotalSeconds > 180;

    public Desktop()
    {
        tray = new Tray(() => Toggle(true), OpenMenu);
        badge.MouseEnter += (_, _) => { if (!held) Show(false, false); };
        badge.MouseLeave += (_, _) => hide.Start();
        details.MouseLeave += (_, _) => hide.Start();
        details.MouseEnter += (_, _) => hide.Stop();
        hide.Tick += (_, _) =>
        {
            hide.Stop();
            if (!held && !menuOpen && !details.IsMouseOver && !badge.IsMouseOver) Hide();
        };
        badge.Clicked += () => Toggle(false);
        badge.Reset += ResetPosition;
        badge.Moved += () => { Hide(); SavePosition(); };
        badge.MouseRightButtonUp += (_, _) => OpenMenu();
        badge.MouseWheel += (_, _) =>
        {
            if ((DateTime.Now - lastScroll).TotalMilliseconds < 400) return;
            lastScroll = DateTime.Now;
            settings.Appearance = (settings.Appearance + 1) % Theme.Names.Length;
            Apply();
        };
        details.Pin.Click += (_, _) => TogglePin();
        details.More.Click += (_, _) => OpenMenu();
        details.Refresh.Click += (_, _) => Refresh();
        details.SizeChanged += (_, _) => { if (details.IsVisible) Position(); };
        details.Deactivated += (_, _) => { if (!menuOpen && !badge.IsMouseOver) Hide(); };
        details.KeyDown += (_, e) =>
        {
            if (e.Key == Key.Escape) Hide();
            if (e.Key == Key.F5) Refresh();
        };
        Placement.Badge(badge, settings);
        Theme.Apply(settings.Appearance);
        Render();
        SystemEvents.PowerModeChanged += PowerChanged;
        SystemEvents.UserPreferenceChanged += PreferenceChanged;
        SystemEvents.DisplaySettingsChanged += DisplayChanged;
        clock.Tick += (_, _) => Tick();
        clock.Start();
        badge.Dispatcher.InvokeAsync(Refresh);
    }

    private void Tick()
    {
        var now = DateTime.Now;
        if (now >= nextSync || (nextSync - now).TotalSeconds > 60) Refresh();
        if (now.Second % 5 == 0) UpdateVisibility();
        if (details.IsVisible)
        {
            if (now.Second % 15 == 0) details.Render(data, error, loading, settings.Pinned);
            else details.UpdateStatus(data, error, loading);
        }
    }

    private async void Refresh()
    {
        if (loading || closed) return;
        loading = true;
        nextSync = DateTime.Now.AddSeconds(60);
        Render();
        try { data = await Task.Run(client.Fetch); error = null; }
        catch (QuotaError ex) { error = ex.Message; }
        finally { loading = false; if (!closed) Render(); }
    }

    private void Render()
    {
        details.Topmost = badge.Topmost = settings.Pinned;
        details.Render(data, error, loading, settings.Pinned);
        badge.Render(data?.Main, Stale);
        tray.Update(data?.Main, Stale);
        UpdateVisibility();
    }

    private void UpdateVisibility()
    {
        bool visible = settings.Floating && (!settings.FollowHost || Settings.HostRunning());
        if (visible == badge.IsVisible) return;
        if (visible) badge.Show();
        else { badge.Hide(); if (!fromTray) Hide(); }
    }

    private void Apply()
    {
        try { settings.Save(); }
        catch (UnauthorizedAccessException) { MessageBox.Show("无法保存当前设置。", "Token额度"); }
        Theme.Apply(settings.Appearance);
        Render();
    }

    private void Position() => Placement.Details(details, badge, fromTray);
    private void Hide() { hide.Stop(); held = false; details.Hide(); }
    private void Toggle(bool trayClick)
    {
        if (details.IsVisible && held && fromTray == trayClick) Hide();
        else Show(trayClick, true);
    }

    private void Show(bool trayClick, bool hold)
    {
        hide.Stop();
        fromTray = trayClick;
        held = hold;
        details.Render(data, error, loading, settings.Pinned);
        details.ShowActivated = hold;
        details.Show();
        Position();
        if (hold) details.Activate();
        if (Stale) Refresh();
    }

    private void SavePosition()
    {
        settings.X = badge.Left;
        settings.Y = badge.Top;
        Placement.Badge(badge, settings);
        settings.X = badge.Left;
        settings.Y = badge.Top;
        Apply();
        if (details.IsVisible) Position();
    }

    private void ResetPosition() { Placement.Badge(badge, settings, true); SavePosition(); }
    private void TogglePin() { settings.Pinned = !settings.Pinned; Apply(); }

    private void OpenMenu()
    {
        var menu = new ContextMenu { Placement = System.Windows.Controls.Primitives.PlacementMode.MousePoint };
        void Add(string text, Action action, bool check = false)
        {
            var item = new MenuItem { Header = text, IsChecked = check };
            item.Click += (_, _) => action();
            menu.Items.Add(item);
        }
        Add("查看详情", () => Show(true, true));
        Add("立即刷新", Refresh);
        menu.Items.Add(new Separator());
        Add("显示悬浮胶囊", () => { settings.Floating = !settings.Floating; Apply(); }, settings.Floating);
        Add("窗口置顶", TogglePin, settings.Pinned);
        Add("仅在 Codex / ChatGPT 运行时显示", () => { settings.FollowHost = !settings.FollowHost; Apply(); }, settings.FollowHost);
        Add("恢复默认位置", ResetPosition);
        menu.Items.Add(new Separator());
        foreach (string name in Theme.Names)
            Add(name, () => { settings.Appearance = Array.IndexOf(Theme.Names, name); Apply(); },
                name == Theme.Names[settings.Appearance]);
        menu.Items.Add(new Separator());
        Add("登录时启动", () =>
        {
            try { Settings.StartAtLogin = !Settings.StartAtLogin; }
            catch (UnauthorizedAccessException) { MessageBox.Show("无法设置登录启动，请检查系统权限。", "Token额度"); }
        }, Settings.StartAtLogin);
        Add("关于 Token额度", () => MessageBox.Show($"Token额度 {Program.Version} · Windows\n\n" +
            "每 60 秒只读查询 Codex 额度，不使用重置机会。\n第三方工具，非 OpenAI 官方产品。\n灵感来源：returnk/codex-usage-badge（MIT）", "Token额度"));
        Add("退出 Token额度", () => Application.Current.Shutdown());
        menuOpen = true;
        menu.Closed += (_, _) => { menuOpen = false; hide.Start(); };
        menu.IsOpen = true;
    }

    private void DisplayChanged(object sender, EventArgs e) => badge.Dispatcher.InvokeAsync(() =>
    {
        Placement.Badge(badge, settings);
        if (details.IsVisible) Position();
    });

    private void PreferenceChanged(object sender, UserPreferenceChangedEventArgs e) =>
        badge.Dispatcher.InvokeAsync(() => { Theme.Apply(settings.Appearance); Render(); });

    private void PowerChanged(object sender, PowerModeChangedEventArgs e)
    {
        if (e.Mode == PowerModes.Resume) badge.Dispatcher.InvokeAsync(Refresh);
    }

    public void Dispose()
    {
        closed = true;
        SystemEvents.PowerModeChanged -= PowerChanged;
        SystemEvents.UserPreferenceChanged -= PreferenceChanged;
        SystemEvents.DisplaySettingsChanged -= DisplayChanged;
        clock.Stop();
        hide.Stop();
        tray.Dispose();
        client.Dispose();
    }
}
