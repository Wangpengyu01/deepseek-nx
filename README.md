# deepseek-nx

DeepSeek Harness (DSH) 插件通用一键安装包（支持任意 Windows 10 / 11）。

## 功能特性

- **零全局依赖**：自动定位本机 DeepSeek Harness 自带的 `dsh.cmd`（支持检索 `PATH`、开始菜单/桌面快捷方式、注册表卸载项及常见盘符路径），无需预先安装 Node.js 或 pnpm。
- **开箱即用**：
  - 内置已修复 DSH 0.2 `{{cwd}}` 变量冲突的 `dsh-purge` 离线包。
  - 自动拉取并安装最新稳定版 `dsh-connect-workbuddy`（接入本机 WorkBuddy 模型与额度）。
- **智能识别与自愈**：自动识别 `desktop` / `web` 等 Profile，自动备份 `package.json`，并自动处理 pnpm v10/v11 `node_modules` 缓存冲突。

## 使用方法

### 方式一：直接下载单文件安装程序（推荐）
前往本仓库右侧 **[Releases](../../releases)** 下载 `DSH-插件一键安装.exe`，双击运行即可。

### 方式二：克隆或下载源码压缩包
1. 克隆本仓库或点击 `Code -> Download ZIP` 并解压：
   ```powershell
   git clone https://github.com/Wangpengyu01/deepseek-nx.git
   ```
2. 双击运行目录中的 `一键安装.bat`。

### 安装后生效步骤
1. 彻底退出并重新打开 DeepSeek Harness 客户端（或重启 `dsh web`）。
2. 如安装了 `dsh-purge`，进入会话后点击标题旁的 **`dsh-purge` -> `清洗` -> `应用`**，等待自动重启即可。
3. 如本机已登录 WorkBuddy，模型选择器中将自动出现 WorkBuddy 模型列表。
