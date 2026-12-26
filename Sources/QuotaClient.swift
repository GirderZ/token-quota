import Foundation

let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "未知"

// 串行发送请求，只接收当前请求的响应，不保存通知或协议日志。
final class QuotaClient {
    private let condition = NSCondition()
    private var reply: [String: Any]?
    private var buffer = Data()
    private var sequence = 0
    private var process: Process?
    private var input: Pipe?
    private var output: Pipe?
    private var closed = true
    static func findCLI() -> String? {
        let fm = FileManager.default
        let env = ProcessInfo.processInfo.environment
        var paths = [env["CODEX_BADGE_CLI"] ?? "",
            "/Applications/Codex.app/Contents/Resources/codex",
            "/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex",
            "/opt/homebrew/bin/codex", "/usr/local/bin/codex"]
        paths += (env["PATH"] ?? "").split(separator: ":").map { String($0) + "/codex" }
        return paths.first { !$0.isEmpty && fm.isExecutableFile(atPath: $0) }
    }
    func stop() {
        condition.lock()
        closed = true
        let p = process
        process = nil
        let out = output
        output = nil
        let writer = input
        input = nil
        condition.broadcast()
        condition.unlock()
        out?.fileHandleForReading.readabilityHandler = nil
        try? writer?.fileHandleForWriting.close()
        if let p, p.isRunning {
            p.terminate()
            DispatchQueue.global().asyncAfter(deadline: .now() + 2) {
                if p.isRunning { kill(p.processIdentifier, SIGKILL) }
            }
        }
    }
    private func start() throws {
        guard let path = Self.findCLI() else { throw BadgeError.message("未找到 Codex CLI，请先打开并登录 Codex 或 ChatGPT") }
        let p = Process(), stdin = Pipe(), stdout = Pipe()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = ["app-server", "--stdio"]
        p.standardInput = stdin
        p.standardOutput = stdout
        p.standardError = FileHandle.nullDevice
        stdout.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let chunk = handle.availableData
            guard let self else { return }
            self.condition.lock()
            defer { self.condition.broadcast(); self.condition.unlock() }
            // 重连后，上一条管道迟到的 EOF 和数据均应忽略。
            guard self.output?.fileHandleForReading === handle else { return }
            if chunk.isEmpty { self.closed = true; return }
            self.buffer.append(chunk)
            while let index = self.buffer.firstIndex(of: 10) {
                let line = Data(self.buffer[..<index])
                self.buffer.removeSubrange(...index)
                if let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any], obj["id"] as? Int == self.sequence {
                    self.reply = obj
                }
            }
            if self.buffer.count > 8_000_000 { self.closed = true; self.buffer = Data() }
        }
        try condition.withLock {
            buffer = Data()
            reply = nil
            closed = false
            process = p
            input = stdin
            output = stdout
            do { try p.run() } catch { throw BadgeError.message("无法启动 Codex CLI") }
        }
        _ = try request("initialize", params: ["clientInfo": ["name": "token_quota_macos", "title": "TokenQuota", "version": appVersion]])
        try send(["method": "initialized", "params": [:]])
    }
    private func send(_ value: [String: Any]) throws {
        var data = try JSONSerialization.data(withJSONObject: value)
        data.append(10)
        guard let input = condition.withLock({ self.input }) else { throw BadgeError.message("Codex 连接已关闭") }
        try input.fileHandleForWriting.write(contentsOf: data)
    }
    private func request(_ method: String, params: [String: Any]) throws -> [String: Any] {
        let id = condition.withLock {
            sequence += 1
            reply = nil
            return sequence
        }
        try send(["id": id, "method": method, "params": params])
        let deadline = Date(timeIntervalSinceNow: 25)
        condition.lock()
        defer { reply = nil; condition.unlock() }
        while reply == nil && !closed && Date() < deadline { _ = condition.wait(until: deadline) }
        guard let reply else {
            throw BadgeError.message(closed ? "Codex 连接已断开，稍后自动重连" : "额度读取超时，请检查网络后刷新")
        }
        if let error = reply["error"] as? [String: Any] {
            let code = error["code"] as? Int ?? 0
            throw BadgeError.message("额度读取失败（\(code)），请确认 Codex 已登录且网络可用")
        }
        guard let result = reply["result"] as? [String: Any] else { throw BadgeError.message("Codex 返回的数据为空") }
        return result
    }
    func fetch() throws -> Snapshot {
        do {
            let alive = condition.withLock { !closed && process?.isRunning == true }
            if !alive { stop(); try start() }
            let result = try request("account/rateLimits/read", params: [:])
            var snapshot = try Snapshot.parse(result)
            guard PlanDisplay.normalized(snapshot.plan) == nil else { return snapshot }
            // 部分额度桶不带套餐；仅缺少时只读补查账号类型，不保存账号标识。
            if let accountResult = try? request("account/read", params: ["refreshToken": false]),
               let account = accountResult["account"] as? [String: Any],
               let plan = account["planType"] as? String {
                snapshot.plan = plan
            }
            return snapshot
        } catch { stop(); throw error }
    }
}
