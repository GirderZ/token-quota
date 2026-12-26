import Foundation

// 与界面显示的整数百分比保持一致；10% 属于红色，40% 属于黄色。
enum QuotaLevel: Equatable {
    case unknown, critical, warning, healthy
    static func classify(_ remaining: Double?) -> QuotaLevel {
        guard let remaining, remaining.isFinite else { return .unknown }
        let displayed = remaining.rounded(.toNearestOrEven)
        if displayed <= 10 { return .critical }
        if displayed <= 40 { return .warning }
        return .healthy
    }
}

struct QuotaWindow {
    let remaining: Double
    let minutes: Int
    let resetsAt: Date?
    var label: String {
        if minutes == 300 { return "5 小时" }
        if minutes == 10080 { return "本周" }
        return minutes % 60 == 0 ? "\(minutes / 60) 小时" : "\(minutes) 分钟"
    }
    var percent: String { String(Int(remaining.rounded(.toNearestOrEven))) + "%" }
}
enum PlanDisplay {
    // 面板只显示简短常见套餐；复杂、未知和未来类型保留原值但隐藏标签。
    static let known: [String: String] = [
        "free": "FREE", "go": "GO", "plus": "PLUS", "pro": "PRO",
        "prolite": "PRO LITE", "promax": "PRO MAX", "team": "TEAM",
        "business": "BUSINESS", "enterprise": "ENTERPRISE", "edu": "EDU", "sci": "SCI"
    ]
    static func normalized(_ raw: String?) -> String? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        return raw.lowercased()
    }
    static func label(_ raw: String?) -> String? {
        guard let key = normalized(raw) else { return nil }
        return known[key]
    }
}

struct Snapshot {
    let windows: [QuotaWindow]
    var plan: String?
    let resetCount: Int?
    let expiries: [Date]
    let fetchedAt: Date
    var planLabel: String? { PlanDisplay.label(plan) }
    var main: QuotaWindow? { windows.first(where: { $0.minutes == 300 }) ?? windows.first }

    // JSONSerialization 会把布尔值桥接为 NSNumber，不能把 true 当成已用 1%。
    private static func number(_ value: Any?) -> NSNumber? {
        guard let n = value as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
        return n
    }

    private static func date(_ value: Any?) -> Date? {
        guard let epoch = number(value)?.doubleValue, (0..<253402300800).contains(epoch) else { return nil }
        return Date(timeIntervalSince1970: epoch)
    }

    static func parse(_ result: [String: Any], now: Date = Date()) throws -> Snapshot {
        let limits: [String: Any]?
        if let all = result["rateLimitsByLimitId"] as? [String: Any] {
            limits = all["codex"] as? [String: Any]
        } else { limits = result["rateLimits"] as? [String: Any] }
        guard let limits else { throw BadgeError.message("接口未返回 Codex 额度") }
        var windows = [QuotaWindow]()
        for key in ["primary", "secondary"] {
            guard let value = limits[key], !(value is NSNull) else { continue }
            guard let w = value as? [String: Any],
                  let used = number(w["usedPercent"])?.doubleValue, (0...100).contains(used),
                  let minutes = number(w["windowDurationMins"]) as? Int, minutes > 0 else {
                throw BadgeError.message("收到无法识别的额度数据")
            }
            let reset = date(w["resetsAt"])
            windows.append(QuotaWindow(remaining: 100 - used, minutes: minutes, resetsAt: reset))
        }
        windows.sort { $0.minutes < $1.minutes }
        let credits = result["rateLimitResetCredits"] as? [String: Any]
        let entries = credits?["credits"] as? [[String: Any]]
        let expiries = (entries ?? []).compactMap { credit -> Date? in
            guard credit["status"] as? String == "available",
                  let expiry = date(credit["expiresAt"]), expiry > now else { return nil }
            return expiry
        }.sorted()
        let count = (number(credits?["availableCount"]) as? Int).flatMap { $0 >= 0 ? $0 : nil }
        return Snapshot(windows: windows, plan: limits["planType"] as? String,
                        resetCount: count ?? entries.map { _ in expiries.count },
                        expiries: expiries, fetchedAt: now)
    }
}

enum BadgeError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let text): return text }
    }
}
