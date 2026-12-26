import Foundation
import Combine

final class BadgeModel: ObservableObject {
    @Published var showCredits = false
    @Published var snapshot: Snapshot?
    @Published var error: String?
    @Published var loading = false
    @Published var now = Date()
    @Published var pinned = UserDefaults.standard.object(forKey: "pinned") as? Bool ?? true
    @Published var theme = UserDefaults.standard.string(forKey: "theme") ?? "system"
    @Published var floating = UserDefaults.standard.object(forKey: "floating") as? Bool ?? true
    @Published var followHost = UserDefaults.standard.bool(forKey: "followHost")
    let client = QuotaClient()
    private let worker = DispatchQueue(label: "local.codexbadge.quota", qos: .utility)
    var onUpdate: (() -> Void)?
    var stale: Bool { isStale(at: now) }
    func isStale(at date: Date) -> Bool {
        guard let snapshot else { return true }
        return error != nil || date.timeIntervalSince(snapshot.fetchedAt) > 180
    }
    var displayMain: QuotaWindow? { snapshot?.main }
    var status: String { status(at: now) }
    func status(at date: Date) -> String {
        if loading { return "正在同步" }
        if snapshot == nil { return "等待连接" }
        if isStale(at: date) { return "旧读数 · 待同步" }
        return QuotaDates.syncedAgo(snapshot?.fetchedAt, relativeTo: date)
    }
    func refresh() {
        guard !loading else { return }
        loading = true
        worker.async { [weak self] in
            guard let self else { return }
            let result = Result { try self.client.fetch() }
            DispatchQueue.main.async {
                self.loading = false
                switch result {
                case .success(let snapshot): self.snapshot = snapshot; self.error = nil
                case .failure(let error): self.error = error.localizedDescription
                }
                self.now = Date(); self.onUpdate?()
            }
        }
    }
    func save() {
        let defaults = UserDefaults.standard
        defaults.set(pinned, forKey: "pinned"); defaults.set(theme, forKey: "theme")
        defaults.set(floating, forKey: "floating"); defaults.set(followHost, forKey: "followHost")
        onUpdate?()
    }
}
