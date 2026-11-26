====================================================================
  DeepSeek Harness (DSH) 插件通用一键安装包 (Windows)
====================================================================

【包含插件】
1. dsh-purge (v1.1.71，已内置 DSH 0.2 {{cwd}} 变量兼容性修复)
2. dsh-connect-workbuddy (自动获取最新稳定版并安装，接入 WorkBuddy 模型)

【适用环境】
- 任意 Windows 10 / 11 电脑（无需预先安装 Node.js 或 pnpm）。
- 前提：已安装过 DeepSeek Harness 桌面端或 Web 端。

【使用方法】
- 方式一（单文件版）：直接双击运行 `DSH-插件一键安装.exe`。
- 方式二（解压版）：解压 `DSH-插件一键安装包.zip` 后，双击运行 `一键安装.bat`。

【安装器会自动完成】
1. 自动探测 DeepSeek Harness 的安装路径（从快捷方式、注册表、常见盘符查找）及 DSH_HOME (~/.dsh)。
2. 自动识别 desktop / web 等已有的 Profile。
3. 自动备份原有 package.json，并将插件写入依赖与 bundles 列表。
4. 自动调用 DSH 内置的 pnpm 完成依赖链接（并自动处理 pnpm v10/v11 缓存冲突）。

【安装后生效步骤】
1. 彻底退出并重新打开 DeepSeek Harness 客户端。
2. 如安装了 dsh-purge，进入会话后点击会话标题旁的「dsh-purge」->「清洗」->「应用」，等待自动重启即可。
