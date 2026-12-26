# 007-super-agent

一个跑在一台服务器上的全能 Agent：收信、分诊、执行、记忆、记账，一个 Go 进程全包。无沙箱、无白名单、无安全拦截，只有一本账。

> ## 铁律：无沙箱，无限制
>
> 007 假设你信任自己的工具。
> **没有工具白名单，没有黑名单，没有安全拦截，没有“这个不能做”。**
> 唯一保留的约束是账本：每一次调用、每一分钱花销都记下来，可查可审计。
> **能力不打折，账目不糊涂。**

---

## 先说清楚：它不适合所有人

007 是给**自己有服务器、想让 Agent 放手干活**的人准备的。它跑在你的机器上，拥有完整权限，能删文件、能调工具、能花你的模型额度——这正是它的设计，不是 bug。

- 适合：你有一台常年在线的 Linux 服务器，想让一个 Agent 长期值守、自己长记忆、每一笔花费都有账。
- 不适合：想要处处受限、每步都要确认的助手，或者只想在笔记本上随手玩玩。

如果你不信任自己的工具，那就别用它。

---

## 007 是什么

一个跑在单台服务器上的全能 Agent：接任务、分诊、执行、记账、长记忆，一台机器全包。

- **一个进程干所有活**：网关收信、分诊定路、执行落地、看护巡检、记忆精炼，全部在同一个 Go 进程里，不用拼一堆服务。
- **DeepSeek 驱动，缓存优先**：上下文按缓存友好方式组织，命中缓存的 token 价格只有未命中的 **1/50**，成本先省下来，再谈能力。
- **部署极简**：Go 单静态二进制 + 环境脚本 + systemd 守护，不用 Docker、不依赖容器，拉下来就能跑。

## 支持的系统

| 系统 | 状态 |
| --- | --- |
| Linux（Debian 12） | 一等支持：部署脚本、systemd 守护、39 个工具一键安装都按 Debian 12 做的，已在真实服务器上跑通 |
| macOS | 核心可以交叉编译（darwin/arm64 已验证编得过），但没在真机上跑过；没有一键安装脚本，工具要自己装，守护进程用 launchd 或直接跑 |
| Windows（原生，Server/10/11 amd64） | 原生可用（L1–L3）：`install/install-007.ps1` 一键安装（39 工具清单）、`install/install-service.ps1` 注册 Windows 服务（开机自启 + 崩溃重启）、`install/install-tasks.ps1` 注册每日任务与心跳、`install/upgrade-rollback.ps1` 升级失败自动回滚；`verify-windows.ps1` 本地验收 25 项全绿。详见 `L3-REPORT.md`、`install/TOOLS-WINDOWS.md`。未在真机重启后验证自启恢复、Ollama 实装，见报告“未验证项” |

为什么是 Linux 优先：007 是按“常年在线的服务器”设计的——systemd 托管、每天凌晨定时精炼备份、工具链按 Debian 打包。Go 核心本身不依赖 Linux 特性；Windows 原生适配（L1–L3）已把执行层、安装、服务化、计划任务、升级回滚补齐，日常运维仍以 Linux 为主。

## 007 自带什么

装完就有 **39 个命令行工具**，一键安装脚本在 `install-toolchain.sh`（仓库根目录），版本钉死，全部走公开源，2026-11-18 在 Debian 12 测试机上逐个实测通过。另外注册表里还有 **9 个助手脚本 + 3 个 SEO 脚本 + 14 个 skill**，这些文件不在公开库里，见下面「公开库里有什么、没有什么」。

**抓取与浏览器（10）**：agent-reach 1.6.0、playwright 1.64.1、lightpanda 1.1.0-nightly、scrapling 0.5、httpx 0.28.1、yt-dlp 2026.10.21、curl 7.88.1、gh 2.103.2、camoufox 0.5.9、chrome-nosandbox（playwright chromium 封装）

**代码与审计（11）**：rea 6.8.0、codegraph 1.6.2、semgrep 1.182.1、ast-grep 0.51.0、trivy 0.76.1、gitleaks 8.30.1、bandit 1.9.4、pip-audit 2.10.1、ghidra 12.2、rg 13.0.0、git 2.39.5

**SEO 脚本（3）**：claude-seo、geo-seo-aeo、content-scorers（随 seo-toolkit 种子走，无独立版本号）

**设计（2）**：hyperframes 0.9.63、impeccable 4.7.0

**基础运行环境（13）**：python3 3.11.2、node v22.23.4、npm 10.9.9、uv 0.13.5、yarn 1.22.22、java Temurin 25.0.5、pandoc 2.17.1.1、ffmpeg 5.1.9、edge-tts 7.3.1、jq 1.6、tesseract 5.3.0、magick 6.9.11-60、mpv 0.35.1

**助手脚本（9）**：run-audit.sh（接 `/audit` 前缀）、cap-drift.sh、cap-scan.sh、chrome-cdp.sh、chrome-nosandbox、inventory.sh、inventory2.sh、link-selftest.cjs、totp.js

**Skill（14）**：长期能力 5 个——long-term（长期记忆）、adjudicator（裁决）、retrieval（检索）、migration（迁移）、forge（锻造）；工具型 9 个——agent-reach、browser-tools、edge-tts、github-get、hyperframes、impeccable、lightpanda、reverse-engineer-anything（逆向）、scrapling

另外：注册表里还有 31 条知识条目（67 篇能力文档、84 个品牌的设计资料、SEO 工具包），只读、不占执行位；另有 26 个 skill 只存档、不加载。lightpanda 是滚动 nightly，构建号钉不死。

## 公开库里有什么、没有什么

**有的**：Go 框架全部代码、宪法 34 条、工具总账（84 条）、三级索引、一键安装脚本（装 39 个上游工具）。

**没有的**：工具种子（`tools/`，933 个文件）不在公开库里。那是另一台机器上自带的文件：9 个助手脚本、SEO 工具包的脚本、14 个 skill 的文件、67 篇能力文档、84 个品牌的设计资料、30 个停用的扩展。种子只在私有构建里。

**对你的影响**：注册表里有 11 条可执行工具的入口指着种子里的文件——2 个 SEO 脚本（content-scorers、geo-seo-aeo）、claude-seo、run-audit.sh、cap-drift.sh、cap-scan.sh、chrome-cdp.sh、chrome-nosandbox、inventory.sh、inventory2.sh、totp.js；还有 13 个 skill 的文件也在种子里。没有种子时，启动自检会把这 11 条报成坏掉（`watchdog check` 里看得到），启动探针也会把它们从规划器清单里拿掉，模型没机会挑中它们。9 个助手脚本里的 link-selftest.cjs 是三号专属、已标不可用，只存档。

## 快在哪里：分诊 + 三级索引

多数 Agent 一上来就把全部工具说明塞进上下文，token 还没干活就先烧掉一半。007 反过来：

**1. 分诊先行：不需要工具的任务，零工具加载**

- 任务先进分诊：能直接答的直接答，不加载任何工具说明。
- 需要工具才走懒加载：类别 → 子类别 → 具体工具，一层一层取，最多 1–2 次模型调用定位到工具。
- 前缀规则 0 token 先行：固定指令直接命中，不花模型调用。

**2. 三级索引：一次派单的索引成本压到全量的约 1/13**

| 怎么做 | 实测 token |
| --- | --- |
| 全量读 67 个能力文档 | 约 26,601 |
| 走三级索引，一次典型派单 | 约 2,003 |
| **省下的倍数** | **13.3 倍** |

索引分三层，每份都有行数上限，加载时只取需要的那几份，上下文永远不会被索引撑爆：

| 层 | 内容 | 实测 |
| --- | --- | --- |
| L1 总览 | 工具总览，常驻 | 214 token |
| L2 分类 | 每类一条工具一行，分两份 | 766 / 525 token |
| L3 详情 | 单个工具的完整用法 | 单份上限 700 token |

上限不是估算，是用 **DeepSeek 官方 tokenizer.json 实测**出来的。索引里没有的工具，分诊不会编造——模型编不出 `tool_id`，因为它根本看不到不存在的工具。

## 稳在哪里：网关 + 监工

**网关：信来了就接住，崩了也不丢**

- 60 秒合并窗口：同一任务的重复来信合并成一次处理，不重复干活。
- `(task_id, inbound_seq)` 去重：同一封信无论来几次，只处理一次。
- 先落盘再回执：信先写进账本数据库，写不进就报错不回执，绝不“收了信却没记账”。
- 崩溃重启能重放：重启后自动把未处理完的信捞回来接着做，实测 kill 掉进程再启动，同一任务的分诊记录不多不少正好 1 条。
- 快慢双车道：短任务走快车道，长任务（>30 秒）转重车道，短任务不等长任务。

**监工 Advisor：只审三个关口，不该管的不管**

- 只在三个关口介入：不可逆动作执行前、长任务分片后、交活前。
- 证据包随身带：每次审查都附上拟执行的命令、目标和上下文（≤3,000 token），不凭空审。
- 最多打回 2 轮：第 3 次仍不通过就直接判停，不无限扯皮。
- 监工自己的花费也进账：每一次审查调用的模型、token、费用都记进账本，监工本身也可审计。

**执行：30 秒内一定有回音**

- 30 秒内能做完的直接做完返回；超过 30 秒的转后台，30 秒内先回一个执行句柄，绝不让调用方干等。
- 超时有硬上限（1,800 秒），超时杀进程组，不留僵尸。
- 环境缺失直接报错：HOME、PATH 等关键环境变量缺了就明确拒绝，不带病执行。

## 记得住：记忆系统

Agent 的价值一半在记忆。007 的记忆不是外挂，是框架自己长的：

- **L1 日志框架内直记**：每一封来信、每一次执行，框架代码直接写进当日 L1 日志，不靠事后扫文件补记，不会漏。
- **每天凌晨精炼进 wiki**：前一天的 L1 由模型提炼成结构化知识，写进 wiki，L1 只保留最近 7 天（默认北京时间 04:00）。
- **换页 50:1**：任务内会话水位超过 300,000 token，由 deepseek-flash 写摘要（≤6,000 字符）压进 carryover/ 文件链接着走，上下文不断，成本不炸；摘要失败 2 次降级为最近 6 轮原文，失败绝不杀任务；每任务最多翻新 2 次（SESSION_ROLLOVER_TOKENS 可覆盖阈值）。
- **跨任务读缓存**：同一个文件被不同任务反复读时，第一次读完把压缩输出存盘（data/cache/file-read-cache.json），以后任务读到没变过的文件直接用缓存、不跑读工具；命中条件是修改时间 + 大小 + sha256 三者全对，文件改了就失效重读；凭证路径永不缓存。
- **召回有上限**：一次最多取 3 条，每条 ≤240 字符，记忆进上下文永远可控，不会越 Recall 越贵。
- **精炼完自动备份**：新增、改动的记忆文件可自动推送备份（默认关闭，自行开启），记忆丢不了。

## 算得清：账本 ledger.db

- 6 张表：分诊指标、索引指标、执行账本、费用账本、队列水位、收信队列。
- 费用按**整数毫分**记账，没有浮点误差，多少就是多少。
- 缓存命中价是未命中的 **1/50**：命中 20 毫分 / 百万 token，未命中 1,000 毫分 / 百万 token，输出 4,000 毫分 / 百万 token（非峰时，峰时 ×2）。
- 每笔费用都带任务号：哪次调用、哪个任务、命中还是未命中，全都能对上账。
- 账本每天 03:30 自动备份，保留最近 7 天。

第一次真实端到端跑通：6 次模型调用，总共 **11 毫分（¥0.011）**——分诊、执行、监工、精炼全走真实模型，不是桩。

## 仓库结构

```
cmd/super-agent/     主程序：网关 + 分诊 + 执行 + 看护 + 记忆，一体启动
cmd/*-verify/        各模块的独立验证程序（影子试跑、端到端回放）
internal/
  config/            环境变量加载（只记键名，不记值）
  gateway/           收信、合并、去重、重放、快慢双车道
  registry/          工具总账：注册、可用性探测、索引读写
  triage/            Tier-0 前缀分诊 + Tier-1 模型分诊
  memory/            L1 日志、wiki、召回、换页、每日精炼
  executor/          直接执行、后台句柄、超时杀组、监工接线
  advisor/           监工：三关口审查、证据包、打回上限
  llm/               DeepSeek 客户端、缓存分区、费用换算
  ledger/            SQLite 账本：6 张表、整数毫分、WAL
  watchdog/          每日巡检、账本备份、记忆精炼调度
  backup/            记忆自动备份（精炼后推送，默认关闭）
step1/               宪法 34 条、工具总账、三级索引等静态家底
```

## 快速开始

```bash
git clone https://github.com/ip9988001/007-super-agent.git
cd 007-super-agent

# 1. 配密钥：建一个 .env，只写这一行
#    DEEPSEEK_API_KEY=你的 DeepSeek API Key
#    （.env 绝不进仓库）

# 2. 编译：Go 1.26，单静态二进制
go build -o super-agent ./cmd/super-agent

# 3. 启动：Linux 上建议用 systemd 托管，监听本地端口收信
./super-agent
```

启动后先看三行日志，确认都就绪：

```
llm ready: model=deepseek-flash
advisor ready: model=deepseek-reasoner
refine loop started: daily 04:00 Beijing
```

## Windows 原生部署（管理员 PowerShell）

不再需要 WSL2。Windows 原生适配按 L1（编译/执行层）→ L2（安装/工具）→ L3（服务化/计划任务/升级回滚）完成，细节见 `L2-REPORT.md`、`L3-REPORT.md`、`install/TOOLS-WINDOWS.md`。

### 一行式安装（Release 预编译版：免 Go / 免 Git / 免 PROMPT_KEY）

前置：Windows 10/11（或 Server）64 位、联网、管理员 PowerShell（非管理员时脚本会自己弹 UAC 提权；不能提权时加 `-NoElevate`）。不需要装 Go / Git，也不需要配置 `PROMPT_KEY`。

```powershell
# 上线后把 <owner> 换成真实 GitHub 用户名/组织名（install.ps1 里 $Repo 默认值的 OWNER 占位同步替换）
irm https://raw.githubusercontent.com/<owner>/007Agent-Win/main/install.ps1 | iex
```

本地 / 离线安装（下载 `007Agent-Win-win64.zip` 并解压后）：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -ReleaseZipPath .\007Agent-Win-win64.zip
# 或者直接在解压目录里跑（自动复用 bin\super-agent.exe，不调用 go build）
powershell -NoProfile -ExecutionPolicy Bypass -File .\install-windows.ps1 -Tools core
```

`install.ps1` 流程：UAC 自提权 → 取 Release 包（`api.github.com/repos/<Repo>/releases/latest` 里找 `007Agent-Win-win64.zip`，未命中回退 `https://github.com/<Repo>/releases/download/v1.0.0/007Agent-Win-win64.zip`；也可用 `-ReleaseZipUrl` / `-ReleaseZipPath` 指定）→ 解压到 `%TEMP%\007Agent-Win-<guid>` → 调包内 `install-windows.ps1`（组件 + 数据种子 131:131 + `.env` 模板 + 工具，自动复用预编译 `bin\super-agent.exe`）→ 写 `.env` 密钥（不打印值）→ Ollama + `qwen3-embedding:0.6b` → 注册服务 → 注册计划任务 → 等 `http://127.0.0.1:6262/` 返回 200 → 清理临时目录。

密钥处理：

| 键 | Release 版行为 |
| --- | --- |
| `PROMPT_KEY` | Release 构建时已用 `-ldflags "-X 007-super-agent/internal/prompt.builtinPromptKey=..."` **内置进 `super-agent.exe`**，安装后无需配置；仅当显式传 `-PromptKey` 或环境已有 `PROMPT_KEY` 时才写入 `.env`（环境变量优先于内置值）。`.env` 模板里这一行默认是注释。 |
| `DEEPSEEK_API_KEY` | 优先级：`-DeepSeekApiKey` 参数 > `$env:DEEPSEEK_API_KEY` > 交互输入（交互终端且未 `-SkipKeys`）> `.env` 已有真值 > 占位 `sk-placeholder-set-in-webui`。占位值能过非 shadow 启动校验；真正调用模型前可在 WebUI「设置」里换成真 key 并重启服务。 |

Bootstrap 参数（全部可覆盖，默认 C: 标准位置）：

| 参数 | 默认值 | 说明 |
| --- | --- | --- |
| `-Repo` | `OWNER/007Agent-Win`（**上线前把 OWNER 换成真实 owner**） | GitHub 仓库 `owner/repo` |
| `-ReleaseZipPath` / `-ReleaseZipUrl` | 空 | 本地 zip / 指定下载地址（本地测试、离线、镜像） |
| `-InstallDir` / `-ToolsDir` | `C:\sa007` / `C:\tools` | 组件目录 / 工具根目录 |
| `-DataDir` / `-EnvFile` | `%ProgramData%\super-agent\data` / `%ProgramData%\super-agent\.env` | 数据目录 / 配置文件 |
| `-Tools` | `all` | `all`（39 项）或 `core`（10 项） |
| `-SkipOllama` | 关 | 跳过 Ollama（≈2GB 下载）与 `qwen3-embedding:0.6b` pull |
| `-OllamaDir` / `-OllamaModelsDir` | `%LOCALAPPDATA%\Programs\Ollama` / `%ProgramData%\super-agent\ollama-models` | Ollama 目录 |
| `-PlaywrightDir` | `%LOCALAPPDATA%\ms-playwright` | Playwright 浏览器目录 |
| `-DeepSeekApiKey` / `-PromptKey` | 空 | 直接传密钥（不打印）；`-PromptKey` 只在要覆盖内置 key 时用 |
| `-SkipKeys` | 关 | 不交互询问密钥（DEEPSEEK 缺省写占位 `sk-placeholder-set-in-webui`） |
| `-SkipService` / `-SkipTasks` | 关 | 跳过服务注册 / 计划任务注册 |
| `-NoElevate` | 关 | 不弹 UAC 自提权，以当前权限安装 |
| `-Interactive` / `-NonInteractive` | 自动按终端判定 | 强制交互 / 非交互 |
| `-DryRun` | 关 | 只预演（本地 zip 会解压并调用 `install-007.ps1 -DryRun`） |
| `-Listen` | 空（沿用 `.env` 的 `LISTEN_ADDR`，默认 `127.0.0.1:6262`） | 覆盖监听地址并用于就绪探测 |

Release 包 `007Agent-Win-win64.zip` 内容（顶层目录 `007Agent-Win-win64/`）：

- 仓库跟踪文件快照（`git archive HEAD`，不含 `.git`）；
- `bin/super-agent.exe`（Windows amd64 预编译，ldflags `-s -w -X 007-super-agent/internal/prompt.builtinPromptKey=$env:PROMPT_KEY` 注入内置 key；仓库若含可选 `cmd/ctxread` 则同时带 `bin/ctxread.exe`）；
- `RELEASE-WIN64.txt`：version / tag / commit / built_at / `builtin_prompt_key=yes|no`（不含 key）。

Secret `PROMPT_KEY` 未配置时构建仍成功，但 `builtin_prompt_key=no`：此时与源码构建一样需要自己设 `PROMPT_KEY`（环境变量或 `.env`）。

### 源码安装（克隆仓库 + Go 1.26+）

前置：Windows 10/11（或 Server）64 位、**管理员 PowerShell**、**Go 1.26+**（源码克隆里没有预编译 exe，`install-windows.ps1` 会本地 `go build`；除非你把编译好的 exe 放到仓库 `bin\super-agent.exe` 或传 `-PrebuiltExe`，此时不调用 go build、不需要 Go）；有 `git` 用 `git clone`，没有 `git` 就在 GitHub 页面 **Download ZIP** 解压（下面的 `git clone` 一步换成解压即可）。源码构建**必须**在 `.env` 里设置 `PROMPT_KEY`（内置 key 只存在于 CI 用 Secret 构建的 Release exe 里）。

```powershell
git clone <仓库地址> win-007
cd win-007

# 0. （可选）先看计划，不写文件、不下载：.\install-windows.ps1 -DryRun

# 1. 一键安装：组件二进制（go build）+ 数据种子(131:131) + .env 模板
#    + 工具（默认 -Tools core 共 10 项；-Tools all 为清单 39 项全量）+ Ollama 接入
#    加 -SkipOllama 可跳过 Ollama 接入与 sa007-ollama 计划任务
powershell -NoProfile -ExecutionPolicy Bypass -File .\install-windows.ps1 -Tools core

# 2. 填密钥：编辑 %ProgramData%\super-agent\.env
#    源码构建必填 PROMPT_KEY=<提示词资产解密密钥，向管理员索取，取消模板里那一行的注释>；
#    Release 预编译版已内置 PROMPT_KEY，无需填这一行。
#    DEEPSEEK_API_KEY=<你的 DeepSeek API Key>（源码安装时必填，否则非 shadow 模式启动即失败）
#    其余键（WORKER_MODEL / ADVISOR_MODEL / LISTEN_ADDR=127.0.0.1:6262 等）模板已给默认值
notepad "$env:ProgramData\super-agent\.env"

# 3. 注册 Windows 服务（LocalSystem、delayed-auto 开机自启、崩溃后 5s/60s 自动重启）
powershell -NoProfile -ExecutionPolicy Bypass -File .\install\install-service.ps1

# 4. 注册每日任务（backup 03:30 / refine 04:00 / selfevolve 04:30 / registry-sync 04:10 /
#    heartbeat + watchdog 每 5 分钟）；默认写 SUPER_AGENT_EXTERNAL_SCHEDULER=1 关闭进程内循环，避免双跑
powershell -NoProfile -ExecutionPolicy Bypass -File .\install\install-tasks.ps1
#    想先看计划不动系统：.\install\install-tasks.ps1 -DryRun（不要求 exe 已存在）
#    改完 .env 后重启服务使调度开关生效：Restart-Service super-agent

# 5. （可选）单独接入 Ollama 嵌入模型 qwen3-embedding:0.6b（第 1 步未加 -SkipOllama 时已自动调用）
powershell -NoProfile -ExecutionPolicy Bypass -File .\install\install-ollama.ps1

# 6. 打开 WebUI：http://127.0.0.1:6262/   （.env 里 LISTEN_ADDR 默认 127.0.0.1:6262）

# 7. 升级（健康门失败自动回滚旧 exe；exit 0 成功 / 2 已回滚 / 1 失败）
powershell -NoProfile -ExecutionPolicy Bypass -File .\install\upgrade-rollback.ps1 -NewExe .\bin\super-agent.exe

# 8. 本地验收（编译 + 单测 + 隔离冒烟 + L3 DryRun；约 25 项全 PASS）
powershell -NoProfile -ExecutionPolicy Bypass -File .\verify-windows.ps1
```

- `-Tools core`（默认，**10 项**：yt-dlp、curl、gitleaks、rg、git、python3、node、npm、uv、jq）；`-Tools all`（清单全部 **39 项**）；`-SkipTools`（只装组件 / 种子 / `.env` 模板）。只装 core 时，注册表里其余未装工具会在启动自检（`watchdog check`）里如实计为 broken，属预期；要尽量全绿用 `-Tools all`。
- `-SkipOllama`：跳过 Ollama 嵌入模型接入（默认会调用 `install\install-ollama.ps1`，注册 `sa007-ollama` 计划任务并拉取 `qwen3-embedding:0.6b`）。
- 想先看看会装什么、不动系统：`.\install-windows.ps1 -DryRun`（打印计划与默认路径，不写文件、不改 PATH、不下载）。
装到别的盘（例如 D:）就覆盖参数，脚本里没有任何盘符硬编码：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install-windows.ps1 `
  -InstallDir D:\sa007 -DataDir D:\sa007-data -ToolsDir D:\tools -EnvFile D:\sa007\super-agent.env `
  -PlaywrightDir D:\ms-playwright -OllamaModelsDir D:\ollama-models
```

#### 路径参数与默认值（全部可覆盖）

| 脚本 | 关键参数 | 默认值（C: 标准位置） |
| --- | --- | --- |
| `install.ps1`（仓库根，一行式 bootstrap） | `-Repo` / `-ReleaseZipPath` / `-ReleaseZipUrl` | `OWNER/007Agent-Win`（占位待替换）/ 空 / 空 |
| | `-InstallDir` / `-ToolsDir` / `-DataDir` / `-EnvFile` / `-PlaywrightDir` / `-OllamaDir` / `-OllamaModelsDir` | 同下表 `install-007` 的 C: 标准默认值 |
| | `-Tools` / `-SkipOllama` / `-SkipKeys` / `-SkipService` / `-SkipTasks` / `-NoElevate` / `-Interactive` / `-NonInteractive` / `-DryRun` / `-Listen` | `all` / 各开关 / `-Listen` 空 |
| | `-DeepSeekApiKey` / `-PromptKey` | 空（不给则按 环境变量 → 交互 → 占位 / 内置 key） |
| `install\install-007.ps1`（根转发：`install-windows.ps1`） | `-InstallDir` | `C:\sa007` |
| | `-DataDir` | `%ProgramData%\super-agent\data` |
| | `-EnvFile` | `%ProgramData%\super-agent\.env` |
| | `-ToolsDir` | `C:\tools` |
| | `-PlaywrightDir` | `%LOCALAPPDATA%\ms-playwright` |
| | `-OllamaDir` | `%LOCALAPPDATA%\Programs\Ollama` |
| | `-OllamaModelsDir` | `%ProgramData%\super-agent\ollama-models` |
| | `-OllamaTaskName` | `sa007-ollama` |
| | `-UvDir` | `<ToolsDir>\uv-tools`（`UV_TOOL_BIN_DIR=<ToolsDir>\bin`、`UV_CACHE_DIR=<ToolsDir>\uv-cache`） |
| | `-NpmPrefix` / `-NpmCacheDir` | `<ToolsDir>\node` / `%LOCALAPPDATA%\npm-cache` |
| | `-PipCacheDir` | `%LOCALAPPDATA%\pip\Cache` |
| | `-Tools` / `-SkipTools` / `-SkipOllama` / `-NoService` / `-DryRun` | `core`（10 项；`all` = 39 项） / 开关 |
| | `-PrebuiltExe` / `-ForceBuild` | 空（有 `bin\super-agent.exe` 就自动复用）/ 关（开了才强制 `go build`） |
| `install\install-service.ps1` | `-ServiceName` / `-ServiceAccount` / `-NoStart` / `-DryRun` / `-Uninstall` / `-ExternalScheduler` | `super-agent` / `LocalSystem` |
| | `-InstallDir` / `-ExePath` / `-DataDir` / `-EnvFile` / `-ToolsDir` | `C:\sa007` / `<InstallDir>\bin\super-agent.exe` / `%ProgramData%\super-agent\data` / `%ProgramData%\super-agent\.env` / `C:\tools` |
| `install\uninstall-service.ps1` | `-ServiceName`、`-DryRun`、`-InstallDir` / `-DataDir` / `-EnvFile`（透传） | `super-agent` |
| `install\install-tasks.ps1` | `-TaskPrefix` / `-RunAs` / `-KeepInProcess` / `-SkipRegistrySync` / `-DryRun` / `-Uninstall` | `sa007` / `SYSTEM` |
| | `-InstallDir` / `-ExePath` / `-DataDir` / `-EnvFile` | `C:\sa007` / `<InstallDir>\bin\super-agent.exe` / `%ProgramData%\super-agent\data` / `%ProgramData%\super-agent\.env` |
| | `-WrapperDir` / `-WorkDir` | `<InstallDir>\wrappers` / 仓库根目录 |
| `install\install-ollama.ps1` | `-OllamaDir` / `-OllamaModelsDir` / `-WrapperDir` / `-TaskName` | `%LOCALAPPDATA%\Programs\Ollama` / `%ProgramData%\super-agent\ollama-models` / 同 `-OllamaDir` / `sa007-ollama` |
| | `-Model` / `-OllamaUrl` / `-SkipAutostart` / `-DryRun` | `qwen3-embedding:0.6b` / `http://127.0.0.1:11434` |
| `install\upgrade-rollback.ps1` | `-ServiceName` / `-NewExe` / `-InstallDir` / `-ExePath` / `-DataDir` / `-EnvFile` / `-RollbackRoot` | `super-agent` / （必填）/ `C:\sa007` / `<InstallDir>\bin\super-agent.exe` / `%ProgramData%\super-agent\data` / `%ProgramData%\super-agent\.env` / `<InstallDir>\rollback` |
| `install\save-env-snapshot.ps1` | `-OutputPath` / `-Root` / `-InstallDir` / `-ToolsDir` | `%ProgramData%\super-agent\env-snapshot.json`（`-Root` 给定则为 `<Root>\env-snapshot.json`）/ 空 = 标准 C: 布局 / `C:\sa007` / `C:\tools` |
| `install\restore-session.ps1` | `-Root` | 空 = 标准 C: 布局；给定则各路径从它推导（无盘持久层用法） |
| | `-RepoDir` / `-InstallDir` / `-DataDir` / `-EnvFile` / `-SnapshotPath` / `-ToolsDir` | 仓库根 / `C:\sa007` / `%ProgramData%\super-agent\data` / `%ProgramData%\super-agent\.env` / `%ProgramData%\super-agent\env-snapshot.json` / `C:\tools` |
| | `-OllamaDir` / `-OllamaModelsDir` / `-PlaywrightDir` / `-OllamaTaskName` | `%LOCALAPPDATA%\Programs\Ollama` / `%ProgramData%\super-agent\ollama-models` / `%LOCALAPPDATA%\ms-playwright` / `sa007-ollama` |
| | `-WrapperDir` / `-WorkDir` / `-TaskPrefix` / `-ServiceName` / `-Check` / `-NoService` / `-NoTasks` / `-Foreground` | `<InstallDir>\wrappers` / `-RepoDir` / `sa007` / `super-agent` |
| `verify-windows.ps1` | `-RepoDir` / `-InstallDir` / `-ToolsDir` / `-GopathDir` / `-GocacheDir` / `-Skip*` / `-FullTests` / `-KeepTemp` | 本脚本目录 / `C:\sa007` / `C:\tools` / `<ToolsDir>\gopath` / `<ToolsDir>\gocache` |

- 环境变量快照：`install\save-env-snapshot.ps1` 生成（只收路径与开关，**不收任何密钥**）；仓库里只有模板 `install\env-snapshot.example.json`（`root=EXAMPLE-ONLY`，照抄不会生效），真实机器快照不入库。快照缺失时 `restore-session.ps1` 直接用内置默认值。
- 无盘还原机（C: 每次开机还原、所有东西都在一个持久盘根下）：`powershell -File <Root>\win-007\install\restore-session.ps1 -Root <Root>`，一参数把 PATH/环境变量/Ollama/计划任务/服务全部拉起（幂等）。示例见 `RECOVERY.md`。
- 常用子命令（Windows 与 Linux 相同，由计划任务调用）：`super-agent svc --name <服务名>`（SCM 入口，普通 `super-agent.exe` 交互运行行为不变）、`ledger-backup`、`refine-run`、`selfevolve-run`、`watchdog-run`、`heartbeat-run`、`health-gate`、`task-plan`，以及原有的 `backup-run` / `forge-run` / `registry-sync` / `index-memory`。
- 调度开关：默认（未设置 `SUPER_AGENT_EXTERNAL_SCHEDULER`）保持进程内每日循环（Linux systemd 行为不变）；`install-tasks.ps1` 默认在 `.env` 写入 `SUPER_AGENT_EXTERNAL_SCHEDULER=1`，服务重启后进程内循环全部关闭，计划任务是唯一执行者（二者共用日期 marker，传 `-KeepInProcess` 可保留进程内循环只让任务兜底，不推荐）。
- 卸载：`install\install-tasks.ps1 -Uninstall`、`install\uninstall-service.ps1`（不动 exe、数据、`.env`）。

## 验证状态

全部模块已在 Debian 12 服务器上验证通过：编译、单元测试、真实端到端、崩溃重放、快慢车道、记忆精炼与备份均已实测跑通。README 里的每一个数字都有实测来源，没有估算充数。

Windows 原生：`go build`（windows/amd64 + linux/amd64）、`go vet`、`go test ./... -count=1`（23 个有测试包全绿）、`verify-windows.ps1`（25 项 PASS / 0 FAIL）；临时服务注册→启动→WebUI 200→优雅停止→删除、临时计划任务触发（heartbeat/ledger backup/watchdog/selfevolve）、坏 exe 升级自动回滚均在隔离目录实跑通过（未重启机器，真机重启后的自启恢复待确认，见 `L3-REPORT.md`）。一行式 bootstrap 已用与 Release 同构的 zip（`git archive HEAD` + ldflags 内置 PROMPT_KEY 的 `bin/super-agent.exe`）在免 Go、免 PROMPT_KEY 环境下实跑通过：`GET /`、`/sessions` 200、`registry ready: 131 entries`、`gateway ready`，占位 `DEEPSEEK_API_KEY` 可过非 shadow 启动校验（详见 `STATUS.md` §7）。

## 开源说明

007 是干净的框架：拉下来是空白记忆，配上自己的 DeepSeek Key 就能跑。你的记忆、你的账本、你的密钥，都只留在你自己的服务器上。
