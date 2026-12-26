import Cocoa
import SwiftUI

// 参考 ChatGPT 的黑白灰层级；保持 macOS 原生系统字体与交互。
// 动态颜色随 macOS 外观切换；系统菜单继续使用原生外观。
enum Palette {
    static func rgb(_ hex: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255,
                green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
    static func adaptiveNS(_ light: UInt32, _ dark: UInt32) -> NSColor {
        NSColor(name: nil) { appearance in
            rgb(appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light)
        }
    }
    static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(nsColor: adaptiveNS(light, dark))
    }
    static let surface = adaptive(0xFFFFFF, 0x212121)
    static let card = adaptive(0xF7F7F8, 0x2F2F2F)
    static let ink = adaptive(0x0D0D0D, 0xECECEC)
    static let secondary = adaptive(0x676767, 0xB4B4B4)
    static let track = adaptive(0xE5E5E5, 0x484848)
    static let border = adaptive(0xE5E5E5, 0x424242)
    static let successNS = adaptiveNS(0x078565, 0x42C99A)
    static let warningNS = adaptiveNS(0x9A6B00, 0xF3C752)
    static let dangerNS = adaptiveNS(0xC83E3E, 0xF47C7C)
    static let success = Color(nsColor: successNS)
    static let active = Color(nsColor: rgb(0x10A37F))
    static let warning = Color(nsColor: warningNS)
}

struct TokenSymbol: Shape {
    func path(in rect: CGRect) -> Path { Path(TokenGlyphGeometry.path(in: TokenGlyphGeometry.glyphRect(in: rect))) }
}
struct TokenMark: View {
    var body: some View {
        Circle().fill(Palette.ink)
            .overlay {
                TokenSymbol().fill(.black).blendMode(.destinationOut)
            }
            .compositingGroup()
            .frame(width: 30, height: 30).accessibilityHidden(true)
    }
}

func quotaNSColor(_ remaining: Double?) -> NSColor {
    switch QuotaLevel.classify(remaining) {
    case .critical: return Palette.dangerNS
    case .warning: return Palette.warningNS
    case .healthy: return Palette.successNS
    case .unknown: return Palette.adaptiveNS(0x676767, 0xB4B4B4)
    }
}
func quotaColor(_ remaining: Double?) -> Color { Color(nsColor: quotaNSColor(remaining)) }
struct CapsuleView: View {
    @ObservedObject var model: BadgeModel
    var body: some View {
        HStack(spacing: 9) {
            ZStack {
                Circle().stroke(Palette.track, lineWidth: 3)
                Circle().trim(from: 0, to: (model.displayMain?.remaining ?? 0) / 100)
                    .stroke(quotaColor(model.displayMain?.remaining), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }.frame(width: 19, height: 19)
            Text(model.displayMain?.percent ?? "—%")
                .font(.system(size: 17, weight: .semibold)).monospacedDigit()
                .foregroundStyle(quotaColor(model.displayMain?.remaining))
            if model.stale {
                Circle().fill(Palette.warning).frame(width: 5, height: 5).accessibilityLabel("尚未同步")
            }
        }
        .foregroundStyle(Palette.ink)
        .tint(Palette.active)
        .frame(width: 126, height: 42)
        .background(Palette.surface).clipShape(Capsule())
        .overlay(Capsule().stroke(Palette.border.opacity(0.8), lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Codex \(model.displayMain?.label ?? "额度")剩余 \(model.displayMain?.percent ?? "未知")，\(model.status)")
        .help("悬停查看详情 · 拖动调整位置 · 右键设置")
    }
}
struct WindowRow: View {
    let window: QuotaWindow
    let now: Date
    var resetText: String {
        guard let date = window.resetsAt else { return "重置时间暂不可用" }
        if date <= now { return "已到重置时间，等待同步" }
        let delta = Int(date.timeIntervalSince(now))
        let relative: String
        if delta >= 86400 { relative = "\(delta / 86400) 天 \((delta % 86400) / 3600) 小时后" }
        else if delta >= 3600 { relative = "\(delta / 3600) 小时 \((delta % 3600) / 60) 分钟后" }
        else { relative = "\(max(1, delta / 60)) 分钟后" }
        return relative + "重置"
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .firstTextBaseline) {
                Text(window.label + "剩余").font(.system(size: 13, weight: .medium)).foregroundStyle(Palette.secondary)
                Spacer()
                Text(window.percent).font(.system(size: 31, weight: .semibold)).monospacedDigit().foregroundStyle(quotaColor(window.remaining))
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.track)
                    Capsule().fill(quotaColor(window.remaining)).frame(width: max(0, geo.size.width * window.remaining / 100))
                }
            }.frame(height: 6).accessibilityLabel("剩余 \(window.percent)")
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Image(systemName: "clock").font(.system(size: 10))
                    Text(resetText).font(.system(size: 11))
                }
                if let date = window.resetsAt {
                    Text(window.minutes == 300 ? QuotaDates.shortReset(date, relativeTo: now) : QuotaDates.timestamp(date))
                        .font(.system(size: 10)).monospacedDigit()
                }
            }.foregroundStyle(Palette.secondary)
        }.padding(16)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
    }
}
struct DetailView: View {
    @ObservedObject var model: BadgeModel
    let delegate: AppDelegate
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 8) {
                TokenMark()
                VStack(alignment: .leading, spacing: 2) {
                    Text("Token额度").font(.system(size: 17, weight: .semibold)).lineLimit(1).fixedSize(horizontal: true, vertical: false)
                    Text("Codex 用量").font(.system(size: 10)).foregroundStyle(Palette.secondary).lineLimit(1)
                }.frame(width: 102, alignment: .leading)
                Spacer(minLength: 0)
                if let plan = model.snapshot?.planLabel {
                    Text(plan).font(.system(size: 8, weight: .semibold)).tracking(0.5)
                        .lineLimit(1).truncationMode(.middle).help(plan)
                        .foregroundStyle(Palette.secondary)
                        .padding(.horizontal, 8).padding(.vertical, 5)
                        .background(Palette.card, in: Capsule()).fixedSize()
                }
                Button { model.pinned.toggle(); model.save() } label: {
                    Image(systemName: model.pinned ? "pin.fill" : "pin").foregroundStyle(model.pinned ? Palette.success : Palette.secondary)
                }.buttonStyle(.plain).frame(width: 26, height: 28).help("窗口置顶").accessibilityLabel("窗口置顶").accessibilityValue(model.pinned ? "已开启" : "已关闭")
                Button {
                    delegate.contextMenu().popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
                } label: {
                    Image(systemName: "ellipsis").frame(width: 24, height: 26)
                }.buttonStyle(.plain).help("设置").accessibilityLabel("设置")
            }
            if let snapshot = model.snapshot, !snapshot.windows.isEmpty {
                VStack(spacing: 10) {
                    ForEach(Array(snapshot.windows.enumerated()), id: \.offset) { _, window in
                        WindowRow(window: window, now: model.now)
                    }
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: model.loading ? "arrow.triangle.2.circlepath" : "antenna.radiowaves.left.and.right.slash")
                        .font(.system(size: 28)).foregroundStyle(Palette.secondary)
                    Text(model.loading ? "正在连接 Codex" : "暂无可显示的额度").font(.system(size: 14, weight: .medium))
                    Text("打开已登录的 Codex 或 ChatGPT，\n然后刷新额度。")
                        .font(.system(size: 12)).foregroundStyle(Palette.secondary).multilineTextAlignment(.center)
                    Button("打开 Codex / ChatGPT") { delegate.openHost() }.buttonStyle(.bordered)
                }.frame(maxWidth: .infinity).padding(.vertical, 22)
            }
            if let error = model.error {
                Label(error, systemImage: "exclamationmark.circle")
                    .font(.system(size: 11)).foregroundStyle(Palette.warning).fixedSize(horizontal: false, vertical: true)
            }
            if model.error != nil && model.snapshot != nil {
                Text("当前显示上次成功同步的读数").font(.system(size: 10)).foregroundStyle(Palette.secondary)
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label("重置机会", systemImage: "arrow.counterclockwise").font(.system(size: 12)).foregroundStyle(Palette.secondary)
                    Spacer()
                    Text(model.snapshot?.resetCount.map { "\($0) 次" } ?? "未知").font(.system(size: 12, weight: .medium))
                        .foregroundStyle((model.snapshot?.resetCount ?? 0) > 0 ? Palette.success : Palette.ink)
                    if !(model.snapshot?.expiries.isEmpty ?? true) {
                        Button { model.showCredits.toggle(); delegate.resizeDetails(); delegate.positionDetails() } label: { Image(systemName: model.showCredits ? "chevron.up" : "chevron.down") }
                            .buttonStyle(.plain).accessibilityLabel("查看重置机会到期时间")
                    }
                }.padding(.horizontal, 3)
                Text("可提前恢复额度次数")
                    .font(.system(size: 10)).foregroundStyle(Palette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 3)
            }
            if model.showCredits, let snapshot = model.snapshot {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(snapshot.expiries.enumerated()), id: \.offset) { index, date in
                        Text("第 \(index + 1) 次 · \(QuotaDates.timestamp(date, includeYear: true)) 到期")
                    }
                }.font(.system(size: 10)).foregroundStyle(Palette.secondary)
            }
            Divider().opacity(0.5)
            SyncStatusView(model: model)
        }
        .foregroundStyle(Palette.ink)
        .tint(Palette.active)
        .padding(20).frame(width: 342)
        .background(Palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Palette.border.opacity(0.8), lineWidth: 1))
    }
}

// 每秒只更新底部这一行，沿用原来的同步状态颜色。
struct SyncStatusView: View {
    @ObservedObject var model: BadgeModel
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let statusColor = model.loading ? Palette.secondary : model.isStale(at: context.date) ? Palette.warning : Palette.success
            HStack(spacing: 5) {
                Circle().fill(statusColor).frame(width: 5, height: 5)
                Text(model.status(at: context.date))
                    .font(.system(size: 10)).monospacedDigit().foregroundStyle(statusColor)
                Spacer()
                Button { model.refresh() } label: {
                    Label("立即刷新", systemImage: "arrow.clockwise")
                        .font(.system(size: 10, weight: .medium)).foregroundStyle(Palette.secondary)
                }.buttonStyle(.plain).disabled(model.loading).keyboardShortcut("r")
            }
        }
    }
}
