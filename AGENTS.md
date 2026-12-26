# 项目协作约定

- 「Token额度」同时支持 Windows 和 macOS。界面、README、使用说明和 Issue 模板使用中文。
- 安装任务请先读 `docs/AGENT_INSTALL.md`；macOS 用 `./build.sh`，Windows 用 `Windows/build.ps1` 构建及自检。
- 保持额度只读，不创建模型请求，不自动兑换重置机会。
- 不读取、打印、提交 auth.json、令牌、邮箱或用户协议日志。
- `.app`、安装 ZIP、个人验证记录、原始设计参考和开发临时文件不提交到 Git。
- 保留上游 MIT 声明。新增发布资产放入 Release，校验文件由 `Tools/package-release.sh` 生成。
- 界面和协议变更保持未知数据与 0% 的区别，不把错误同步标记为成功。
