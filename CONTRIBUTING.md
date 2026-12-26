# 参与贡献

请先阅读 [AGENTS.md](AGENTS.md)。反馈问题时写明版本、系统、芯片和复现步骤。请遮挡截图中的个人信息，不要上传凭据或原始协议日志。

## 构建

在仓库根目录运行。版本号由 `VERSION` 统一管理。

| 平台 | 工具 | 构建与自检 |
| --- | --- | --- |
| macOS | Xcode Command Line Tools | `./build.sh` |
| Windows | .NET SDK 8 或更新版本、.NET Framework 4.8 开发包 | `.\Windows\build.ps1` |

macOS 生成 `Token额度.app`，以 arm64 为目标并临时签名。Windows 生成 `dist/TokenQuotaWindows-v1.0.zip`。两端的 `--self-test` 均使用模拟数据。

使用 Python 3 运行跨平台协议测试。macOS 执行 `python3 Tests/check_protocol.py ./Token额度.app/Contents/MacOS/CodexBadge`，Windows 执行 `python Tests/check_protocol.py dist/TokenQuota/TokenQuota.exe`。

## 发布

在 macOS 构建后运行 `./Tools/package-release.sh /路径/TokenQuotaWindows-v1.0.zip`，将同一提交的 Windows 包和 macOS 包放入 `dist` 并生成统一校验文件。省略 Windows 路径时只打包 macOS 版。

发布双平台版本时将两个 ZIP、`install.sh` 和 `SHA256SUMS.txt` 一起上传到 GitHub Release。应用包和个人验证记录不要提交到 Git。详见[验证范围](docs/VALIDATION.md)。
