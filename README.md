# Ant Browser 定制内核

为 Apple Silicon 构建带窗口标识的 Chromium 148.0.7778.215。Ant Browser 在实例启动时传入标识文字，定制内核在主页按钮和地址栏之间显示。

在 **Actions → Build Chromium core (macOS arm64) → Run workflow** 中启动构建，checkpoint 留空。工作流使用 GitHub 公开仓库的标准 macOS 运行器，在达到时限前保存进度并自动续编。成功后可在 **Releases** 的草稿中下载 ZIP 和 SHA-256，使用 Ant Browser 的「内核管理 → 导入本地」导入。

在「编辑配置 → 常规 → 窗口标识」填写文字，勾选「在工具栏显示」，保存并重新启动实例。

[补丁和构建说明](chrome/README.md)
