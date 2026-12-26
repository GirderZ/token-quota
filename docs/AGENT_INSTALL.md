# 安装 Token额度

从 [GitHub 最新版](https://github.com/GirderZ/token-quota/releases/latest) 下载与系统匹配的 ZIP 和 `SHA256SUMS.txt`。Windows 和 macOS 的当前版本均为 1.0。升级前先退出旧版。

## Windows

1. Windows 10 / 11 需要 .NET Framework 4.8 或更新版本。下载 `TokenQuotaWindows-v1.0.zip`。
2. 在下载目录运行 `Get-FileHash .\TokenQuotaWindows-v1.0.zip -Algorithm SHA256`，与校验文件中同名的一行核对。校验失败请停止安装。
3. 完整解压，将 `TokenQuota` 文件夹放在固定位置，例如 `%LOCALAPPDATA%\Programs\TokenQuota`。升级时检查原目录，保留用户的其他文件。
4. 打开 `TokenQuota.exe`。需要时在托盘隐藏图标中找到它。程序未使用代码签名证书。

## macOS

需要 Apple 芯片和 macOS 13 或更高版本。手动安装可下载 `TokenQuotaMac-v1.0-arm64.zip`，解压后把应用移到「应用程序」。

以下安装脚本仅适用于 macOS。先下载并检查脚本，再执行。安装器会核对 ZIP 的 SHA-256、应用标识、版本和临时签名。默认安装到 `~/Applications/Token额度.app`。

```bash
curl -fL https://github.com/GirderZ/token-quota/releases/latest/download/install.sh -o token-quota-install.sh
bash token-quota-install.sh --version v1.0
```

用 `--no-open` 仅安装，`--destination` 指定应用绝对路径。从早期的 1.5.x 或之前的 1.0 构建升级时，加 `--replace` 即可保留偏好设置并替换应用。macOS 版使用临时签名，未经 Apple 公证。

## 登录与验证

- 需要已登录的 Codex CLI。也可以使用包含可用 CLI 的桌面应用。若未自动识别，可设置环境变量 `CODEX_BADGE_CLI` 指向本机 CLI 的完整路径，重启本工具。
- 两端都支持 `--self-test` 离线检查。Windows 使用 `TokenQuota.exe`，macOS 使用应用包中的 `Contents/MacOS/CodexBadge`。退出码 0 表示通过。
- 正常启动后，点击菜单栏或托盘数字查看同步状态。重置时间和重置机会由接口提供。详情中的「立即刷新」可以手动同步。

## 给安装 Agent

沿用用户已有的网络设置。由用户处理系统安全提示或登录，不要关闭系统防护、移除隔离属性、读取或索取令牌。安装后说明实际版本、安装位置、是否已启动及是否完成同步。
