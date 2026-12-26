# Token额度 1.0

在 Windows 托盘或 Mac 菜单栏查看 Codex 剩余额度和重置时间。

| 系统 | 下载与安装 |
| --- | --- |
| Windows 10 / 11（.NET Framework 4.8） | [下载 Windows 版](https://github.com/GirderZ/token-quota-mac/releases/download/v1.0/TokenQuotaWindows-v1.0.zip)，完整解压后运行 `TokenQuota.exe`。 |
| macOS 13 及以上（Apple 芯片） | [下载 Mac 版](https://github.com/GirderZ/token-quota-mac/releases/download/v1.0/TokenQuotaMac-v1.0-arm64.zip)，解压后将 `Token额度.app` 放入「应用程序」。 |

先安装并登录 Codex CLI，或使用内置该工具的桌面应用。首次打开可能出现系统安全提示，两个版本均未使用开发者证书签名。

## 使用

- 数字表示**剩余百分比**。点击数字或悬停在悬浮窗上，查看 5 小时、本周额度和可用重置次数。显示内容取决于账号。
- 每分钟自动刷新。同步失败时保留上次读数并提示，未知额度显示为「—%」。
- 拖动悬浮窗调整位置，双击复位。右键可设置主题、置顶和登录启动。

<img src="docs/images/panel-light.png" width="280" alt="Windows 浅色界面，示例数据"> <img src="docs/images/panel.png" width="280" alt="Mac 深色界面，示例数据">

本工具只读查询 Codex 额度，不发起模型请求，不使用重置机会，不读取登录凭据。第三方项目，与 OpenAI 无隶属关系。

[安装指南](docs/AGENT_INSTALL.md) · [版本记录](CHANGELOG.md) · [源码构建](CONTRIBUTING.md) · [反馈问题](https://github.com/GirderZ/token-quota-mac/issues)

[MIT 许可](LICENSE) · 灵感来自 [returnk/codex-usage-badge](https://github.com/returnk/codex-usage-badge)（[许可声明](THIRD_PARTY_LICENSE.txt)）
