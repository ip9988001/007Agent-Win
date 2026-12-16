# 007 工具链 Windows 适配清单（39 个工具）

> 口径：与 `README.md` 的「007 自带什么」和 `install-toolchain.sh` 的 39 个工具一致
> （抓取与浏览器 10 + 代码与审计 11 + SEO 脚本 3 + 设计 2 + 基础运行环境 13 = 39）。
> 机器可读版本：`install/windows-tools.json`（`install-007.ps1` 直接按它执行）。
> 更新：2026-12-16（L2）。

## 0. 安装脚本与参数

```powershell
# 根目录转发脚本（等价于 install\install-007.ps1）
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install-windows.ps1 -DryRun
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install-windows.ps1 -Tools core
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install\install-007.ps1 -Tools "rg,jq,node"
```

兼容 Windows PowerShell 5.1 与 PowerShell 7；不依赖 winget/scoop/choco（winget 有则优先）。

| 参数 | 默认 | 说明 |
| --- | --- | --- |
| `-InstallDir` | `C:\sa007` | 组件目录（短路径避开 MAX_PATH）；二进制放 `bin\` |
| `-DataDir` | `%ProgramData%\super-agent\data` | 数据目录（registry/index/ledger.db/memory） |
| `-Tools` | `core` | `all` \| `core` \| 逗号/空格分隔的工具名（如 `rg,jq,node`） |
| `-DryRun` | 关 | 只检查与打印计划，不写文件、不下载、不改 PATH |
| `-SkipTools` | 关 | 跳过 39 工具安装（只装组件/数据种子/.env 模板/shim/PATH） |
| `-NoService` | 关 | 服务化留 L3；L2 不注册常驻服务（当前等价默认行为） |
| `-ToolsDir` | `C:\tools` | 工具根目录（`<ToolsDir>\<tool>` 与 `<ToolsDir>\bin`） |
| `-SkipOllama` | 关 | 跳过 `install\install-ollama.ps1` |
| `-EnvFile` | `%ProgramData%\super-agent\.env` | `.env` 模板路径（已存在不覆盖） |

安装脚本执行顺序：清单校验 → 种子一致性（registry:index/L3 = 131:131）→ 建目录 →
`go build`（`super-agent.exe` / `ctxread.exe`）→ 复制 `install\seed-data`（不覆盖已有）→
写 `.env` 模板（已存在跳过，ACL 收紧）→ 按清单安装工具（单工具失败不阻断）→
生成 shim → PATH 写入（管理员写 Machine；非管理员降级 User 并提示）→ Ollama（可选）→
逐项自检（`--version` 等）→ 打印汇总并写 `InstallDir\install-report.json`。

`core` 子集（10 项）：`yt-dlp, curl, gitleaks, rg, git, python3, node, npm, uv, jq`。

### 数据目录种子（131:131）

`install/seed-data/` 是构建时从 `data/registry/registry.json` + `data/index/{L1.md,L2,L3}`
取的一致快照（131 条 registry、131 份 L3）。**不是** `step1/` 的 86 条冻结快照；
`registry.Load` 的 1:1 校验（`checkL3Correspondence`）保持原样不放宽，安装脚本复制前
校验 `total == entries == index/L3 md 数`，不一致直接退出码 2。

### shim

| shim | 位置 | 作用 |
| --- | --- | --- |
| `python3.cmd` / `python3.exe` | `C:\tools\python311\python3.exe`（`python.exe` 硬链接）+ `C:\sa007\bin\python3.cmd` | 绕开 `%LOCALAPPDATA%\Microsoft\WindowsApps\python3.exe` 的 Microsoft Store 占位；`python3` 前置进 PATH 后优先命中真解释器 |
| `chrome-nosandbox.cmd` | `C:\sa007\bin\chrome-nosandbox.cmd` | 定位 playwright chromium（或 `CHROME_PATH`/`CHROME_EXE`），加 `--headless=new --no-sandbox --disable-dev-shm-usage --disable-gpu` |
| `ghidra.cmd` | `C:\sa007\bin\ghidra.cmd` | 包装 `<ghidra>\ghidra_*_PUBLIC\support\analyzeHeadless.bat`（安装 ghidra 时生成） |
| `ast-grep.cmd` | `C:\tools\bin\ast-grep.cmd` | 若官方 zip 只带 `sg.exe`，补一个 `ast-grep.cmd → sg.exe` |

入口分派（Go 代码层，见 `internal/winenv` + `internal/registry/probe_path_windows.go`）：
`.sh` → Git Bash `bash.exe`；`.py` → `python3/python/py`（跳过 WindowsApps 占位）；
`.js/.cjs/.mjs` → `node`；`.ps1` → `powershell.exe -File`；registry 里 Linux 绝对路径
（`/usr/local/bin/xxx`、`/root/.local/bin/xxx`、`/opt/007-venv/bin/xxx`）按 basename 映射成
Windows 命令名再 `LookPath`（`/root/super-agent-007/tools/scripts/ghidra-headless.sh` → `ghidra`，
`lean-ctx-wrapper.sh` → `lean-ctx`，`tools/dispatch-guard` → `dispatch-guard`），映射不到 /
命令不在 PATH 时探针明确失败（不把 Linux 路径坏条目当正常）。

## 1. 39 个工具逐条适配表

分流口径：**原样用** = Windows 原生 .exe/.cmd 直接跑；**shim** = 安装脚本生成包装脚本或
解释器 shim；**脚本化** = 需要 Git Bash / python 解释器调用种子脚本；**不可用** = Windows 无官方构建。

| # | 名称 | 类别 | Linux 原版本 | Windows 获取方式（winget → 直链/包源） | 安装后可执行文件 | 验证命令 | 适配分流 |
|---|---|---|---|---|---|---|---|
| 1 | agent-reach | fetch | 1.6.0 | winget 无 → `uv tool install git+https://github.com/Panniantong/agent-reach.git@v1.6.0` | `C:\tools\bin\agent-reach.exe` | `agent-reach help` | 原样用（uv 装） |
| 2 | playwright | fetch | 1.64.1 | npm `playwright@1.64.1`（需 node）；浏览器 `npx playwright install chromium` | `node\node_modules\.bin\playwright.cmd`、`npx.cmd` | `playwright --version` | 原样用（.cmd） |
| 3 | lightpanda | fetch | 1.1.0-nightly | **无 Windows 构建**（官方 nightly 仅 linux/macos） | — | `lightpanda version`（预期失败） | 不可用（WSL2/源码自建） |
| 4 | scrapling | fetch | 0.5 | `uv tool install "scrapling[all]==0.5"` | `C:\tools\bin\scrapling.exe` | `scrapling --version` | 原样用（uv 装） |
| 5 | httpx | fetch | 0.28.1 | `uv tool install "httpx[cli]==0.28.1"`（安装脚本写机器级 `PYTHONUTF8=1`，避免 GBK 管道下打印 emoji 崩溃） | `C:\tools\bin\httpx.exe` | `httpx --help` | 原样用（uv 装） |
| 6 | yt-dlp | fetch | 2026.10.21 | GitHub release `yt-dlp.exe` 单文件 | `C:\tools\bin\yt-dlp.exe` | `yt-dlp --version` | 原样用 |
| 7 | curl | fetch | 7.88.1 | Windows 10/Server 2019+ 自带 `System32\curl.exe`（winget `curl.curl` 兜底） | `C:\Windows\System32\curl.exe` | `curl --version` | 原样用（版本随系统） |
| 8 | gh | fetch | 2.103.2 | winget `GitHub.cli` → 直链 `gh_2.103.2_windows_amd64.zip` | `C:\tools\gh\...\bin\gh.exe` | `gh --version` | 原样用 |
| 9 | camoufox | fetch | 0.5.9 | `uv tool install camoufox==0.5.9`（Linux 为 Python API） | `C:\tools\bin\camoufox.exe` | `camoufox version` | 原样用（uv 装） |
| 10 | chrome-nosandbox | fetch | playwright chromium 封装 | 安装脚本生成 shim（定位 playwright chromium） | `C:\sa007\bin\chrome-nosandbox.cmd` | `chrome-nosandbox --version` | shim |
| 11 | rea | code | 6.8.0 | npm `rea-agents@6.8.0` | `...\node_modules\.bin\rea.cmd` | `rea --version` | 原样用（.cmd） |
| 12 | codegraph | code | 1.6.2 | npm `@colbymchenry/codegraph@1.6.2` | `...\bin\codegraph.cmd` | `codegraph --version` | 原样用（.cmd） |
| 13 | semgrep | code | 1.182.1 | `uv tool install semgrep==1.182.1` | `C:\tools\bin\semgrep.exe` | `semgrep --version` | 原样用（uv 装） |
| 14 | ast-grep | code | 0.51.0 | 直链 `app-x86_64-pc-windows-msvc.zip` | `ast-grep.exe` / `sg.exe`（必要时 `ast-grep.cmd` shim） | `ast-grep --version` | 原样用 / shim |
| 15 | trivy | code | 0.76.1 | 直链 `trivy_0.76.1_windows-64bit.zip` | `C:\tools\trivy\...\trivy.exe` | `trivy --version` | 原样用 |
| 16 | gitleaks | code | 8.30.1 | 直链 `gitleaks_8.30.1_windows_x64.zip` | `C:\tools\gitleaks\...\gitleaks.exe` | `gitleaks version` | 原样用 |
| 17 | bandit | code | 1.9.4 | `uv tool install bandit==1.9.4` | `C:\tools\bin\bandit.exe` | `bandit --version` | 原样用（uv 装） |
| 18 | pip-audit | code | 2.10.1 | `uv tool install pip-audit==2.10.1` | `C:\tools\bin\pip-audit.exe` | `pip-audit --version` | 原样用（uv 装） |
| 19 | ghidra | code | 12.2 | 直链 `ghidra_12.2_PUBLIC_20261016.zip`（约 570MB，需 JDK 25） | `C:\tools\ghidra\...\support\analyzeHeadless.bat` + `ghidra.cmd` | `ghidra --version` | shim（+JDK） |
| 20 | rg | code | 13.0.0 | winget `BurntSushi.ripgrep.MSVC` → 直链 `ripgrep-13.0.0-x86_64-pc-windows-msvc.zip` | `C:\tools\rg\...\rg.exe` | `rg --version` | 原样用 |
| 21 | git | code | 2.39.5 | winget `Git.Git` → 直链 PortableGit 2.56.1 `7z.exe`；本机已装 2.56.1 时跳过 | `C:\tools\PortableGit\cmd\git.exe`、`bin\bash.exe` | `git --version` | 原样用（Git Bash 供 .sh） |
| 22 | claude-seo | seo | 无独立版本号（种子） | 私密种子 `tools/seo-toolkit/claude-seo/scripts/claude-seo` | 种子文件 | —（文件存在性） | 脚本化（Git Bash） |
| 23 | geo-seo-aeo | seo | 无独立版本号（种子） | 私密种子 `tools/seo-toolkit/geo-seo-aeo-skill/scripts/audit.py` | 种子文件 | `python3 ...\audit.py` | 脚本化（python3） |
| 24 | content-scorers | seo | 无独立版本号（种子） | 私密种子 `tools/seo-toolkit/claude-seo/scripts/content_quality.py` | 种子文件 | `python3 ...\content_quality.py` | 脚本化（python3） |
| 25 | hyperframes | design | 0.9.63 | npm `hyperframes@0.9.63` | `...\bin\hyperframes.cmd` | `hyperframes --version` | 原样用（.cmd） |
| 26 | impeccable | design | 4.7.0 | 私密种子 `tools/skills/impeccable/scripts/impeccable` | 种子文件 | —（文件存在性） | 脚本化（Git Bash） |
| 27 | python3 | runtime | 3.11.2 | winget `Python.Python.3.11` → 直链 `python-3.11.2-amd64.exe /quiet TargetDir=C:\tools\python311` | `C:\tools\python311\python.exe` + `python3.exe` 硬链接 + `C:\sa007\bin\python3.cmd` | `python3 --version` | shim（绕 Store 占位） |
| 28 | node | runtime | v22.23.4 | 直链 `node-v22.23.4-win-x64.zip`（约 35MB，自带 npm/npx） | `C:\tools\node\node-v22.23.4-win-x64\node.exe` | `node --version` | 原样用 |
| 29 | npm | runtime | 10.9.9 | 随 node 官方 zip 自带（npm.cmd/npx.cmd） | `...\npm.cmd` | `npm --version` | 原样用（.cmd） |
| 30 | uv | runtime | 0.13.5 | 直链 `uv-x86_64-pc-windows-msvc.zip`（约 15MB） | `C:\tools\uv\...\uv.exe`、`uvx.exe` | `uv --version` | 原样用 |
| 31 | yarn | runtime | 1.22.22 | npm `yarn@1.22.22` | `...\yarn.cmd` | `yarn --version` | 原样用（.cmd） |
| 32 | java | runtime | Temurin 25.0.5 | Adoptium API `latest/25/ga/windows/x64/jdk`（约 190MB zip） | `C:\tools\jdk25\...\bin\java.exe` | `java -version` | 原样用 |
| 33 | pandoc | runtime | 2.17.1.1 | 直链 `pandoc-2.17.1.1-windows-x86_64.zip`（约 22MB） | `C:\tools\pandoc\...\pandoc.exe` | `pandoc --version` | 原样用 |
| 34 | ffmpeg | runtime | 5.1.9 | winget `Gyan.FFmpeg` → 回退 gyan.dev release zip（版本随源） | `ffmpeg.exe`、`ffprobe.exe` | `ffmpeg -version` | 原样用 |
| 35 | edge-tts | runtime | 7.3.1 | `uv tool install edge-tts==7.3.1` | `C:\tools\bin\edge-tts.exe` | `edge-tts --version` | 原样用（uv 装） |
| 36 | jq | runtime | 1.6 | winget `jqlang.jq` → 直链 `jq-win64.exe` 单文件 | `C:\tools\bin\jq.exe` | `jq --version` | 原样用 |
| 37 | tesseract | runtime | 5.3.0 | winget `UB-Mannheim.TesseractOCR`（无稳定直链；缺失时手工装） | `tesseract.exe` | `tesseract --version` | 原样用 |
| 38 | magick | runtime | 6.9.11-60 | winget `ImageMagick.ImageMagick`（Windows 为 7.x） | `magick.exe` | `magick --version` | 原样用（主版本不同） |
| 39 | mpv | runtime | 0.35.1 | winget `mpv`（id 以 `winget search mpv` 为准；否则手工 shinchiro 构建） | `mpv.exe` | `mpv --version` | 原样用 |

### 说明

- 版本钉死以 Linux 口径为准；标记「版本随源 / 主版本不同」的项（curl、git、ffmpeg、java、magick、mpv、
  tesseract）在 `install-report.json` 里记录本机实际版本。Java 用 Adoptium API `latest/25/ga`（期望 25.0.5）。
- `lightpanda` 无 Windows 二进制：registry 探针在 Windows 上失败，watchdog 标 broken、规划器自动剔除，
  不会假装可用。
- 3 个 SEO 脚本 + impeccable 来自私密种子（`scripts/seed-tools.sh` 恢复），公开源没有；缺种子时报表记 `skipped`。
- 本机实测状态见 `L2-REPORT.md` 第 4 节（已实装验证 / 仅 DryRun / 未安装）。

## 2. Ollama qwen3-embedding:0.6b（本地语义检索）

`internal/memory/semantic.go` 固定访问 `http://127.0.0.1:11434/api/embed`，默认模型
`qwen3-embedding:0.6b`，超时 120s，失败降级回词法检索。Windows 接入脚本：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install\install-ollama.ps1 -DryRun
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install\install-ollama.ps1
```

- 安装：winget `Ollama.Ollama` 优先；缺失时下载官方 `https://ollama.com/download/OllamaSetup.exe`
  `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART`（v0.40.22 实际约 2.0GB，GitHub release 单连接仅几十 KB/s；
  本机 L3 阶段 B 用多连接分段下载后手动 `OllamaSetup.exe /VERYSILENT ...` 静默安装，再跑本脚本接管）。
- PATH：安装器只写 User PATH；脚本在管理员下幂等把 `ollama.exe` 所在目录补进 **Machine PATH**，
  新进程 `where.exe ollama` 可解析（SYSTEM 计划任务用绝对路径，不依赖 PATH）。
- 拉模型：`ollama pull qwen3-embedding:0.6b`；模型目录统一到 `%ProgramData%\super-agent\ollama-models`
  （`OLLAMA_MODELS` 机器级环境变量）。
- 开机自启 / 无登录可用：管理员下创建计划任务 `sa007-ollama`（`ONSTART`，`SYSTEM` 运行
  `%ProgramData%\super-agent\bin\ollama-serve.cmd` → `ollama serve`）；非管理员降级为 Ollama 默认的
  当前用户登录自启并提示（留 L3 服务化统一管理）。
- 验证：POST `/api/embed` `{"model":"qwen3-embedding:0.6b","input":["..."]}` → 检查 `embeddings[0]` 非空并打印维度（1024）。
- 单测覆盖：`internal/memory/semantic_http_test.go` 用 `httptest` 构造 Ollama `/api/embed` mock
  （1024 维向量 + 404 错误），走真实 HTTP 代码路径验证 Rebuild/Search/QueryInstruction 与错误传播。
- 真实服务验收测试：`internal/memory/semantic_live_test.go` 的 `TestLiveSemanticRecall` 默认 skip，
  本机已装 Ollama 时用 `SA007_LIVE_OLLAMA=1 go test ./internal/memory -run TestLiveSemanticRecall -v -count=1`
  跑真实 `qwen3-embedding:0.6b`：Rebuild 4 篇 → `Dim()==1024` → 零词法重叠问句经 `Recall` 命中语义最近页。

## 3. 本机验证状态（L3 收尾验收 阶段 B，2026-12-16）

`install\install-007.ps1 -Tools all` 全量重跑：exit 0，**43 项记录 = ok 4（super-agent.exe / seed-data /
chrome-nosandbox / ollama）+ present 38（.env + 37 工具）+ unavailable 1（lightpanda），需关注 0**；
`C:\sa007\install-report.json` 为本次结果。39 工具口径：**PASS 38 / FAIL 0 / SKIP 1（lightpanda）**。
所有 PATH 目录已写入 Machine PATH，新进程（仅 Machine PATH）`where.exe <tool>` 全部可解析。

| # | 工具 | 结果 | 实测版本 / 关键输出（`verify` 命令） | 实装方式 / 备注 |
|---|---|---|---|---|
| 1 | agent-reach | PASS | `agent-reach help` → `agent-reach — internet access for AI agents` | uv tool `git+…@v1.6.0`（首次网络失败，重试成功） |
| 2 | playwright | PASS | `playwright --version` → `Version 1.64.1`；Chromium 156.0.8078.4 已装，`chromium.launch()` 实测出 `pw-ok-js` | npm -g；浏览器包 curl 分段下载后解压到 `%LOCALAPPDATA%\ms-playwright\chromium-1248` 等 4 个目录 + `INSTALLATION_COMPLETE`（node 下载器卡 0%，见 §11 报告） |
| 3 | lightpanda | **SKIP** | — | 无 Windows 官方二进制（manifest `method=unavailable`） |
| 4 | scrapling | PASS | `scrapling --version` → `Scrapling, version 0.5` | uv tool `scrapling[all]==0.5` |
| 5 | httpx | PASS | `httpx --help` → `HTTPX 🦋 …` | uv tool；中文 Windows GBK 管道下打印 emoji 会 `UnicodeEncodeError`，安装脚本已写机器级 `PYTHONUTF8=1` |
| 6 | yt-dlp | PASS | `yt-dlp --version` → `2026.10.21` | 单文件 exe → `C:\tools\bin\yt-dlp.exe` |
| 7 | curl | PASS | `curl --version` → `curl 8.9.1 (Windows)` | 系统内置 `System32\curl.exe` |
| 8 | gh | PASS | `gh --version` → `gh version 2.103.2 (2026-10-23)` | zip → `C:\tools\gh\bin\gh.exe` |
| 9 | camoufox | PASS | `camoufox version` → `Camoufox v0.5.9 / Playwright v1.62.0` | uv tool；上游无 `--version`，manifest 验证命令已改 `camoufox version` |
| 10 | chrome-nosandbox | PASS | `chrome-nosandbox.cmd --dump-dom file:///…/cn-test.html` → `<h1 id="t">sa007-chrome-ok-js</h1>` | shim；注意 `--version` 会被 headless Chrome 当普通参数挂起，功能验证用 `--dump-dom` |
| 11 | rea | PASS | `rea --version` → `6.8.0` | npm -g `rea-agents@6.8.0` |
| 12 | codegraph | PASS | `codegraph --version` → `1.6.2` | npm -g `@colbymchenry/codegraph@1.6.2`（L2 既有 1.6.7 在批量 npm -g 重排全局树后丢失，已按清单固定版本重装） |
| 13 | semgrep | PASS | `semgrep --version` → `1.182.1` | uv tool |
| 14 | ast-grep | PASS | `ast-grep --version` → `ast-grep 0.51.0` | zip → `C:\tools\ast-grep`（含 `ast-grep.exe`、`sg.exe`，无需 shim） |
| 15 | trivy | PASS | `trivy --version` → `Version: 0.76.1` | zip → `C:\tools\trivy\trivy.exe` |
| 16 | gitleaks | PASS | `gitleaks version` → `8.30.1` | zip → `C:\tools\gitleaks\gitleaks.exe` |
| 17 | bandit | PASS | `bandit --version` → `bandit 1.9.4` | uv tool（L2 已装） |
| 18 | pip-audit | PASS | `pip-audit --version` → `pip-audit 2.10.1` | uv tool |
| 19 | ghidra | PASS | `ghidra --version` → `Ghidra 12.2`；`ghidra.cmd <proj> TestProj -import C:\Windows\System32\hostname.exe -noanalysis` → `Import succeeded`（24s） | zip → `C:\tools\ghidra\ghidra_12.2_PUBLIC`；shim 对 `--version/-version` 读 `Ghidra\application.properties` 输出，其余参数转发 `analyzeHeadless.bat` |
| 20 | rg | PASS | `rg --version` → `ripgrep 13.0.0` | L2 已装 |
| 21 | git | PASS | `git --version` → `git version 2.56.1.windows.2` | L2 已装（PortableGit） |
| 22 | claude-seo | PASS | 种子文件存在 `tools/seo-toolkit/claude-seo/scripts/claude-seo` | 私密种子 |
| 23 | geo-seo-aeo | PASS | 种子文件存在 `tools/seo-toolkit/geo-seo-aeo-skill/scripts/audit.py` | 私密种子 |
| 24 | content-scorers | PASS | 种子文件存在 `tools/seo-toolkit/claude-seo/scripts/content_quality.py` | 私密种子 |
| 25 | hyperframes | PASS | `hyperframes --version` → `0.9.63` | npm -g |
| 26 | impeccable | PASS | 种子文件存在 `tools/skills/impeccable/scripts/impeccable` | 私密种子 |
| 27 | python3 | PASS | `python3 --version` → `Python 3.11.2` | L2 已装（`C:\sa007\bin\python3.cmd` shim） |
| 28 | node | PASS | `node --version` → `v22.23.4` | L2 已装 |
| 29 | npm | PASS | `npm --version` → `10.9.9` | L2 已装 |
| 30 | uv | PASS | `uv --version` → `uv 0.13.5` | L2 已装 |
| 31 | yarn | PASS | `yarn --version` → `1.22.22` | npm -g |
| 32 | java | PASS | `java -version` → `openjdk version "25.0.5.1" … Temurin-25.0.5.1+2` | Adoptium zip → `C:\tools\jdk25\jdk-25.0.5.1+2`（Ghidra 依赖） |
| 33 | pandoc | PASS | `pandoc --version` → `pandoc.exe 2.17.1.1` | zip → `C:\tools\pandoc\pandoc-2.17.1.1` |
| 34 | ffmpeg | PASS | `ffmpeg -version` → `ffmpeg version N-129999-g28c10b376f-20261215`（BtbN master-latest gpl） | gyan.dev 实测 ~50KB/s（25 分钟下不完 119MB），改用 BtbN/FFmpeg-Builds 镜像下载 → `C:\tools\ffmpeg\ffmpeg-master-latest-win64-gpl\bin`（版本随源，与清单「版本随源」口径一致） |
| 35 | edge-tts | PASS | `edge-tts --version` → `7.3.1` | uv tool（L2 已装） |
| 36 | jq | PASS | `jq --version` → `jq-1.6` | L2 已装 |
| 37 | tesseract | PASS | `tesseract --version` → `tesseract v5.4.0.20240606` / `leptonica-1.84.1` | 无 winget、digi.bib 403 → GitHub `UB-Mannheim/tesseract` v5.4.0.20240606 安装器 `/S` 静默装到默认 `C:\Program Files\Tesseract-OCR`（`/D=` 未生效），已加入 Machine PATH |
| 38 | magick | PASS | `magick --version` → `ImageMagick 7.1.2-38 Q16 x64` | `download.imagemagick.org` portable 7z（12.3MB，分段下载）→ `C:\tools\magick`（7zr 解压） |
| 39 | mpv | PASS | `mpv --version` → `mpv v0.42.0-269-gafd386480` | shinchiro 20261210 7z → `C:\tools\mpv`（7zr 解压） |

补充：本机无 winget/scoop/choco；大文件（OllamaSetup.exe 2.04GB、ghidra 570MB、jdk 141MB、ffmpeg 119MB、
playwright 浏览器 330MB、模型 639MB）均先 HEAD 测速，用 `curl.exe` 多连接 Range 分段 + 续传下载；
GitHub 直连不稳时回退 `ghfile.geekertao.top` / `gh-proxy.com` 镜像。`7zr.exe`（7-Zip 26.04，602KB）仅作
ImageMagick/mpv 解压工具，未纳入 39 工具清单（位于临时下载目录，验收后已清理；系统 `tar.exe` 的
libarchive 不支持 7z 的 LZMA 编码）。
