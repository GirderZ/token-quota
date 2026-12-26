using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using Json = System.Collections.Generic.Dictionary<string, object>;

namespace TokenQuota;

internal static class Fields
{
    public static object Get(this Json obj, string name) =>
        obj != null && obj.TryGetValue(name, out var value) ? value : null;

    public static double? Number(this Json obj, string name) => obj.Get(name) switch
    {
        int n => n, long n => n, decimal n => (double)n, double n => n, _ => null
    };

    public static DateTime? Date(this Json obj, string name) =>
        obj.Number(name) is double n && n >= 0 && n < 253402300800
            ? DateTimeOffset.FromUnixTimeSeconds((long)n).LocalDateTime : null;
}

internal sealed class QuotaWindow
{
    public int Minutes { get; }
    public double Remaining { get; }
    public DateTime? ResetsAt { get; }
    public int Percent => (int)Math.Round(Remaining);
    public string ColorKey => Percent <= 10 ? "Danger" : Percent <= 40 ? "Warning" : "Success";
    public string Label => Minutes == 10080 ? "本周" :
        Minutes % 60 == 0 ? $"{Minutes / 60} 小时" : $"{Minutes} 分钟";

    public QuotaWindow(Json data)
    {
        if (data.Number("usedPercent") is not double used || !(used >= 0 && used <= 100) ||
            data.Get("windowDurationMins") is not int minutes || minutes <= 0)
            throw new QuotaError("收到无法识别的额度数据");
        Remaining = 100 - used;
        Minutes = minutes;
        ResetsAt = data.Date("resetsAt");
    }

    public string Countdown(DateTime now)
    {
        if (ResetsAt is not DateTime reset) return "重置时间暂不可用";
        var span = reset - now;
        if (span <= TimeSpan.Zero) return "已到重置时间，等待同步";
        if (span.Days > 0) return $"{span.Days} 天 {span.Hours} 小时后重置";
        if (span.Hours > 0) return $"{span.Hours} 小时 {span.Minutes} 分钟后重置";
        return $"{Math.Max(1, span.Minutes)} 分钟后重置";
    }

    public string ResetTime(DateTime now)
    {
        if (ResetsAt is not DateTime reset) return "";
        int days = (reset.Date - now.Date).Days;
        if (Minutes == 300 && (days == 0 || days == 1))
            return (days == 1 ? "明天 " : "") + reset.ToString("HH:mm", CultureInfo.InvariantCulture);
        return reset.ToString("M月d日（dddd）HH:mm", CultureInfo.GetCultureInfo("zh-CN"));
    }
}

internal sealed class Snapshot
{
    public List<QuotaWindow> Windows { get; } = new();
    public QuotaWindow Main => Windows.FirstOrDefault(w => w.Minutes == 300) ?? Windows.FirstOrDefault();
    public DateTime FetchedAt { get; }
    public string Plan { get; set; }
    public string PlanLabel => Plan?.Trim().ToLowerInvariant() switch
    {
        "prolite" => "PRO LITE", "promax" => "PRO MAX",
        "free" or "go" or "plus" or "pro" or "team" or "business" or "enterprise" or "edu" or "sci"
            => Plan.Trim().ToUpperInvariant(),
        _ => null
    };
    public int? ResetCount { get; }
    public List<DateTime> Expiries { get; } = new();

    public Snapshot(Json result, DateTime now)
    {
        FetchedAt = now;
        var limits = result.Get("rateLimitsByLimitId") is Json all ? all.Get("codex") : result.Get("rateLimits");
        if (limits is not Json bucket) throw new QuotaError("接口未返回 Codex 额度");
        Plan = bucket.Get("planType") as string;
        foreach (string key in new[] { "primary", "secondary" })
            if (bucket.Get(key) is object value) Windows.Add(new QuotaWindow(value as Json));
        Windows.Sort((a, b) => a.Minutes.CompareTo(b.Minutes));

        if (result.Get("rateLimitResetCredits") is not Json credits) return;
        if (credits.Get("credits") is object[] entries)
        {
            foreach (var credit in entries.OfType<Json>())
                if (credit.Get("status") as string == "available" &&
                    credit.Date("expiresAt") is DateTime date && date > now)
                    Expiries.Add(date);
            Expiries.Sort();
            ResetCount = Expiries.Count;
        }
        if (credits.Get("availableCount") is int count && count >= 0) ResetCount = count;
    }
}

internal sealed class QuotaError : Exception
{
    public QuotaError(string message) : base(message) { }
}
