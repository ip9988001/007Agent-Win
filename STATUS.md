# Windows 原生适配 · L1 阶段状态

- 分支：`feat/windows-native`
- 基线：`a51139f`（Windows 适配前源码）
- L1 收尾代码提交：`d787e81`（文档随 L1 收口一并提交）
- 最终验证环境：Windows Server（amd64）、Go 工具链在 `C:\tools\go\bin`、`GOFLAGS=-mod=readonly`

## 一、L1 阶段状态

### 已完成

1. Windows 下可编译：`internal/procgroup` 抽象、`nativetools`/`executor`/`gateway`/`super-agent`/`007-mode`/`filecache` 等平台化改造（L1 前置提交 `25434d8`、`9fa0381`、`5c72261`、`3767d0a`）。
2. `.env` 注入进程环境（`PROMPT_KEY` 等），Windows 上对齐 Linux systemd 的 `EnvironmentFile` 语义（`3767d0a`）。
3. 修复 51 个 `orphan L3 file` fixture 失败：将 `step1/index/L3/` 中 6 个不属于 86 条快照的过期文件移出，fixture 恢复 86:86；未改 `registry.Load` 的 1:1 校验、未改任何测试断言数量（`b6d2b70`）。
4. 修复 `PROMPT_KEY` 缺失导致的断言失败：`internal/prompt`、`internal/llm`、`internal/forge`（5 项）、`internal/triage` 的无 key 场景显式 `t.Skip`，有 key 时原断言照常执行（`77cfbd4`、`d787e81`）。
5. Windows 环境相关测试适配：`rg` 未安装时跳过真实 ripgrep 直出测试、triage 探针改用 `cmd /c echo`、gateway 异步落盘文件轮询（`d787e81`）。
6. 归因确认：用 `a51139f` 独立 worktree 在 Windows 上跑全量测试，并与 HEAD（`3767d0a`）70 项失败逐项对照，确认无 L1 适配引入的新失败。

### 验证命令与结果（最终一次）

```powershell
$env:Path='C:\tools\go\bin;C:\tools\PortableGit\cmd;'+$env:Path
Set-Location <repo>
$env:GOFLAGS='-mod=readonly'
$env:GOOS='windows'; $env:GOARCH='amd64'; go build ./... ; go build -o .\bin\super-agent.exe .\cmd\super-agent ; go vet ./...
go test ./... -count=1
$env:GOOS='linux'; $env:GOARCH='amd64'; go build ./...
Remove-Item Env:GOOS,Env:GOARCH
```

| 命令 | 结果 |
| --- | --- |
| `go build ./...`（windows/amd64） | exit 0 |
| `go build -o .\bin\super-agent.exe .\cmd\super-agent` | exit 0 |
| `go vet ./...` | exit 0 |
| `go test ./... -count=1` | 仅 `internal/backup` FAIL（12 项 askpass，归 L2），其余 18 个有测试包全部 `ok` |
| `go build ./...`（linux/amd64） | exit 0 |

## 二、归因表（基线 `a51139f` → HEAD `3767d0a` → 修复后）

| 包 | 基线 a51139f | HEAD 3767d0a（修复前） | 根因 | 修复后 |
| --- | --- | --- | --- | --- |
| `internal/backup` | 12 FAIL（askpass） | 12 FAIL（askpass） | Windows 下 askpass 脚本权限/执行方式未适配 | 12 FAIL（保留，归 L2） |
| `internal/memory` | 5 FAIL | 0 | Windows 反斜杠路径导致 source 归一化不一致（已由 `3767d0a` 修复） | ok |
| `internal/watchdog` | 2 FAIL | 0 | Windows 文件占用/路径语义（已由 L1 前置提交修复） | ok |
| `internal/prompt` | 1 FAIL | 1 FAIL | 缺 `PROMPT_KEY`，内置提示词解密为空 | ok（无 key 时 SKIP） |
| `internal/registry` | 19 FAIL | 14 FAIL | `step1/index/L3` 多 6 个孤儿 md，`Load` 的 1:1 校验拒绝 | ok |
| `internal/triage` | 12 FAIL | 12 FAIL | 同上（fixture 加载失败）；修复后另暴露 2 项环境依赖（PROMPT_KEY、`echo` 不在 PATH） | ok（无 key 时 SKIP） |
| `internal/llm` | build failed（nativetools） | 1 FAIL | 缺 `PROMPT_KEY` | ok（无 key 时 SKIP） |
| `internal/forge` | build failed（nativetools） | 5 FAIL | 缺 `PROMPT_KEY`，stubModel 收到空提示词 | ok（无 key 时 SKIP） |
| `cmd/super-agent` | build failed（nativetools） | 19 FAIL | orphan L3 fixture | ok |
| `internal/agent` | build failed（nativetools） | 6 FAIL | orphan L3 fixture；修复后另暴露 3 项真实 `rg` 环境依赖 | ok（无 key/rg 时 SKIP） |
| `internal/gateway` | build failed（nativetools） | 0（偶发 1 FAIL） | 测试等在 inbox 终态后立即读异步落盘文件，Windows 上偶发竞态 | ok（轮询等待后稳定） |
| `cmd/*` 其余、`internal/executor`、`internal/nativetools`、`internal/selfevolve` 等 | build failed（nativetools） | 0 | nativetools Windows syscall 编译失败，随 L1 前置提交修复 | ok |

失败数：基线 51 个测试失败 + 16 个包 build failed；HEAD 修复前 70 FAIL；修复后 **12 FAIL（全部 `internal/backup`）**。

## 三、剩余失败：12 项（归属阶段：L2）

原因：Windows 原生备份链路（askpass 脚本需可执行权限、git 调用方式、文件锁）未适配，`internal/backup` 12 个用例失败；按分工保留到 L2。

| # | 测试名 | 失败原因摘要 |
| --- | --- | --- |
| 1 | `TestDisabledDoesNothing` | Windows 下 backup 禁用路径仍触发 git/askpass 假设 |
| 2 | `TestRemoteMismatchRefuses` | 远程仓库不一致判断依赖 git 行为/权限，Windows 下失败 |
| 3 | `TestAskpassScriptHasNoToken` | askpass 脚本要求可执行位（0666→需 +x 等价物），Windows 文件权限模型不匹配 |
| 4 | `TestPushRetriesOnceThenSucceeds` | push 重试链路在 Windows 下未走通（askpass/git） |
| 5 | `TestPushFailsTwiceRecordsFailure` | 同上（失败记账断言未达成） |
| 6 | `TestPullRunsBeforePushWhenUpstreamExists` | pull/push 顺序依赖 git 远端与凭据注入 |
| 7 | `TestPullGetsAskpassEnvForHTTPRemote` | HTTP remote 的 askpass 环境变量注入在 Windows 下未生效 |
| 8 | `TestTokenFallbackToEnvFile` | token 从 env 文件回退读取路径/权限问题 |
| 9 | `TestTokenEnvVarWinsOverEnvFile` | token 环境变量优先级用例受 askpass/路径影响 |
| 10 | `TestPullCarriesIdentityFlags` | pull 携带身份参数用例失败（git 参数/askpass） |
| 11 | `TestNotAGitRepoFails` | 非 git 仓库错误识别在 Windows 下不符合预期 |
| 12 | `TestRealGitEndToEnd` | 真实 git 端到端用例因 askpass 脚本不可执行失败 |

## 四、L2 待办与验收清单

1. **12 个 askpass 测试转绿（Windows 备份 askpass 改造）**
   - 验收：`go test ./internal/backup -count=1` 全绿；Windows 上 askpass 脚本可被 git 调用（等价可执行方案），不弱化原有 12 项断言。
2. **PowerShell 一键安装脚本**
   - 验收：新机器 PowerShell 单命令完成依赖检查/安装、配置写入与基本自检，失败有明确提示与回滚说明。
3. **39 个工具逐项 Windows 适配**
   - 验收：39 个工具逐条给出 Windows 可用入口/替换方案与验证记录，探针（`registry.Probe`）在 Windows 上通过。
4. **Ollama `qwen3-embedding:0.6b` 本地接入**
   - 验收：本地 ollama 拉取并服务该模型，语义检索（`internal/memory` 语义召回）走上本地 embedding，断网/无云端 API 可用。
5. **`cap-ops-bash` 适配（Git Bash / PowerShell 分流）**
   - 验收：Windows 下 bash 类工具自动走 Git Bash，PowerShell 原生工具走 PS；路径与退出码正确处理，有回归测试。
6. **新机器一条命令装完跑通核心任务**
   - 验收：全新 Windows 机器执行安装脚本后，核心任务（分诊→直出/工具执行→回执落盘）端到端跑通并留下可复现记录。
