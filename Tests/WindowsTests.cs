using System;
using System.IO;
using System.Web.Script.Serialization;
using System.Windows;
using System.Windows.Media;
using System.Windows.Controls;
using System.Windows.Media.Imaging;
using Json = System.Collections.Generic.Dictionary<string, object>;

namespace TokenQuota;

internal static class WindowsTests
{
    public static void Run(string output)
    {
        var now = DateTime.Now;
        var json = new JavaScriptSerializer();
        Snapshot Parse(string value) => new((Json)json.DeserializeObject(value), now);
        void Check(bool ok, string name)
        {
            if (!ok) throw new Exception("检查失败：" + name);
        }
        var sample = Parse("""
            {"rateLimits":{"planType":"plus",
              "primary":{"windowDurationMins":10080,"usedPercent":72},
              "secondary":{"windowDurationMins":300,"usedPercent":24}},
              "rateLimitResetCredits":{"availableCount":2}}
            """);
        Check(sample.Main.Percent == 76 && sample.Windows[1].Percent == 28, "顺序");
        Check(sample.PlanLabel == "PLUS" && sample.ResetCount == 2, "套餐与重置");
        Check(Parse("""{"rateLimits":{"primary":null}}""").Main == null, "未知");
        Check(Parse("""{"rateLimits":{"planType":"future"}}""").PlanLabel == null, "未知套餐");
        Check(Parse("""{"rateLimits":{"primary":{"usedPercent":100,"windowDurationMins":10080}}}""").Main.Percent == 0, "真实零值");
        foreach (var bad in new[] { "true", "-1", "101", "null", "\"18\"" })
        {
            try
            {
                Parse("{\"rateLimits\":{\"primary\":{\"usedPercent\":" + bad + ",\"windowDurationMins\":300}}}");
                throw new Exception("接受了异常额度");
            }
            catch (QuotaError) { }
        }
        foreach (var test in new[] { (10.4, "Danger"), (11, "Warning"), (40.4, "Warning"), (41, "Success") })
            Check(new QuotaWindow(new Json { ["windowDurationMins"] = 300, ["usedPercent"] = 100 - test.Item1 })
                .ColorKey == test.Item2, "颜色边界");

        long epoch = DateTimeOffset.Now.ToUnixTimeSeconds();
        var preview = Parse(json.Serialize(new {
            rateLimitsByLimitId = new { codex = new { planType = "plus",
                primary = new { usedPercent = 24, windowDurationMins = 300, resetsAt = epoch + 7210 },
                secondary = new { usedPercent = 72, windowDurationMins = 10080, resetsAt = epoch + 172810 }
            } },
            rateLimitResetCredits = new { credits = new[] {
                new { status = "available", expiresAt = epoch + 86400 },
                new { status = "consumed", expiresAt = epoch + 100 },
                new { status = "available", expiresAt = epoch - 10 }
            } }
        }));
        Check(preview.ResetCount == 1 && preview.Expiries.Count == 1, "重置机会过期");
        var details = new DetailWindow();
        var badge = new Badge();
        foreach (var mode in new[] { 1, 2 })
        {
            Theme.Apply(mode);
            details.Render(preview, null, false, true);
            badge.Render(preview.Main, false);
            details.Show();
            badge.Show();
            details.UpdateLayout();
            badge.UpdateLayout();
            Check(details.ActualHeight > 400 && details.ActualHeight < 620, "窗口高度");
            Check(details.Rows.Items.Count == 2 && badge.Percent.Text == "76%", "窗口内容");
            for (int i = 0; i < 2; i++)
            {
                var row = (ContentPresenter)details.Rows.ItemContainerGenerator.ContainerFromIndex(i);
                var fill = (Border)details.Rows.ItemTemplate.FindName("Fill", row);
                var width = ((Grid)fill.Parent).ActualWidth;
                Check(Math.Abs(width * preview.Windows[i].Remaining / 100 - fill.ActualWidth) < 1, "额度条宽度");
            }
            if (output != null)
            {
                Directory.CreateDirectory(output);
                Save((FrameworkElement)details.Content, Path.Combine(output, $"panel-{mode}.png"));
                Save((FrameworkElement)badge.Content, Path.Combine(output, $"badge-{mode}.png"));
            }
            details.Render(preview, "读取失败", false, true);
            Check(details.Status.Text.Contains("旧读数"), "保留旧读数");
            details.Render(null, null, false, false);
            Check(details.Empty.IsVisible && details.Status.Text.Contains("等待连接"), "无数据");
        }
        badge.Close();
        details.Close();
    }

    private static void Save(FrameworkElement view, string file)
    {
        var bitmap = new RenderTargetBitmap((int)view.ActualWidth * 2, (int)view.ActualHeight * 2, 192, 192, PixelFormats.Pbgra32);
        bitmap.Render(view);
        var png = new PngBitmapEncoder();
        png.Frames.Add(BitmapFrame.Create(bitmap));
        using var stream = File.Create(file);
        png.Save(stream);
    }
}
