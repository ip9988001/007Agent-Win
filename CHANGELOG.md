# Changelog

本文件记录 007-super-agent 的版本变更，格式参考 Keep a Changelog，版本号遵循语义化版本。

## [v1.0.2] - 2026-12-27

### Added
- 单文件安装器 `007Agent-Win-Setup.exe`（Inno Setup 6，`installer/007Agent-Win-Setup.iss`）：内嵌 `007Agent-Win-win64.zip` 与根 `install.ps1`，默认安装目录 `C:\sa007`、一次 UAC，向导可选工作区、工具范围（all/core）、Ollama + `qwen3-embedding:0.6b`、可留空的 `DEEPSEEK_API_KEY`，完成页默认勾选打开 WebUI；支持 `/VERYSILENT` 及 `/Tools` `/Workspace` `/SkipOllama` `/SkipService` `/SkipTasks` `/NoOpen` `/DeepSeekKey` 等自动化参数。
- `.github/workflows/release.yml` 在原有 zip 之后安装 Inno Setup、编译并随 Release 同时上传 `007Agent-Win-Setup.exe`；`README.md` / `PUBLISHING.md` 增加单文件安装器与资产说明。原有 zip 和一行式 `irm ... | iex` 保持不变。

## [v1.0.1] - 2026-12-27

### Added
- 阶段 10 工作区机制：`WORKSPACE_DIR`（Windows 默认 `C:\007-Workspace`，非 Windows 默认空=旧行为）、`WORKSPACE_STRICT`（默认 1：写/改/删只允许工作区 + `WORKSPACE_ALLOW` + 数据目录 `workspace`/`artifacts`）、`WORKSPACE_ALLOW`（`;` 分隔）、可选 `WORKSPACE_STRICT_READ=1`（读也受围栏）。
- 守护进程启动时建工作区目录并 `os.Chdir`；`internal/executor` 在 `req.Dir` 为空时默认用工作区；`internal/nativetools` 新增 `SetWorkspace` / `SetWorkspaceDataDir` / `SetWorkspaceReadStrict`，按真实路径前缀（含符号链接与悬空链接解析）拦截写/改越界，`bash` cwd 固定工作区并做 best-effort 词法越界检查（文档写明非 OS 级沙箱，`WORKSPACE_STRICT=0` 可关）。
- 安装脚本新增 `-WorkspaceDir`（install.ps1 / install-windows.ps1 / install-007.ps1 默认 `C:\007-Workspace`）：建目录、写入 `.env` 的 `WORKSPACE_DIR` 与 `WORKSPACE_STRICT=1`（已有非空值不覆盖）；`install.ps1` 新增 `-TaskPrefix` 透传；`.env` 模板与 `install/super-agent.env.example` 增补工作区键说明。
- 单测：`internal/config/workspace_test.go`、`internal/nativetools/workspace_test.go`、`internal/executor/workspace_test.go`（默认/解析、`..` 逃逸拒绝、绝对路径越界拒绝、白名单/数据目录放行、strict=0 放行、符号链接逃逸拒绝、读放开/严格读、bash cwd 与越界拦截）。
- `verify-windows.ps1` 新增工作区启动检查（隔离实例 `WORKSPACE_DIR` 建目录 + 日志 `workspace ready`），总计 26 项。

### Fixed
- Release 一行式安装持久目录 bug：`install.ps1` 原先解压到 `%TEMP%\007Agent-Win-<guid>` 并在装完删除，导致 `SUPER_AGENT_REPO_ROOT`、计划任务 wrapper 的 `cd /d`、registry 里指向仓库脚本的条目全部失效。现在解压暂存后部署到持久目录 `<InstallDir>\repo`（默认 `C:\sa007\repo`，幂等覆盖，不随临时目录删除），从 `<InstallDir>\repo\install-windows.ps1` 安装；`install-tasks.ps1` 显式传 `-WorkDir <InstallDir>\repo`；只清理 `%TEMP%` 暂存。实测隔离实例 `watchdog check: 105 checked, 105 ok, 0 broken`、`registry probe: 71 checked, 71 ok, 0 failed`。

## [Unreleased]

### Added
- 阶段 12：推荐工具六类归档——`推荐工具/推荐工具.md`（逆向/修改/游戏/编译/运环/系统 共 36 项清单 + 中文序号 ↔ Release 资产名对照 + tag 对照表）；6 个 `tools-*` Release（`tools-re-v1.0.0` / `tools-ce-v1.0.0` / `tools-game-v1.0.0` / `tools-build-v1.0.0` / `tools-runtime-v1.0.0` / `tools-sysinternals-v1.0.0`，36 个仅存储外层 zip）；GitHub Releases 服务端会剥离资产名里的中文，故资产 `name` 用 ASCII 前缀（`re-tools-N.zip` 等），中文原名写入 asset `label`（`逆向工具-N.zip` 等），本地留档文件仍用中文名；README 顶部新增「安装部署（最快上手）」：Windows 三种安装方式 + Linux（Debian 12）安装命令与未实机验证标注。
- 第 19 步第 5 批：注册表 73 → 84 条（+4 CLI：tesseract/magick/mpv/npm；+8 助手脚本条目；+1 /audit 入口 run-audit.sh）；install-toolchain.sh（公开源可重复安装脚本，版本钉死）。
- 第 19 步第 5 批：探针按 call_type 分流（cli 查命令/路径、service 查脚本文件、doc/sop/tool/mcp/data 不探针）；L2 ops 类拆成 ops.md + ops-2.md（每份 ≤25 行）。
- 第 13 步：分诊提示词带 72 条 compact 工具清单（冻结区）；费用按任务归属（task_id）；监工调用记费用；启动体检一行汇总；监工预审证据包（目标/参数核验）。
- 第 14 步（P0）：网关首封 3 秒防抖；inbox_queue 持久化队列 + (task_id, inbound_seq) 防重放；未验证工具先探针；水位超时自动重排 1 次；账本每日 03:30 热备；Fast(2)/Heavy(1) 双通道。
- 第 15 步：记忆自动备份（04:00 精炼后推私密库 memories/<server_id>/，默认关）。

### Fixed
- 第 14 步实测抓出的 fastSem 泄漏（第三条任务起不再处理）已修，加 TestSequentialThree 回归测试。
- 第 15 步验证抓出的 askpass 执行位与 remote userinfo 解析问题已修。

## [v0.1.0] - 2026-11-17

### Added
- Go 单文件骨架：`cmd/super-agent/main.go` + `go.mod`（module `007-super-agent`，go 1.22）。
- native direct mode：单静态二进制原生部署，无沙箱、无白名单，权限完整直通执行。
- build 脚本与环境说明随骨架一同入库，`go build ./cmd/super-agent` 即可产出可执行文件。
