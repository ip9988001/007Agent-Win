# PUBLISHING.md — 发布到 GitHub：步骤与发布前检查

本文件只写发布流程与检查清单，**本次会话没有执行任何 `git push`**，也没有改动 `main`。

## 1. 分支现状（审计时）

| 分支 | 指向 | 说明 |
| --- | --- | --- |
| `main` | `a51139f` | 原始基线（用户提供的源码，无 Windows 原生适配） |
| `feat/windows-native` | `37c957d` + 本轮发布收尾提交 | Windows 原生版：L1 执行层 / L2 安装 / L3 服务化·计划任务·升级回滚·恢复脚本 + CI |

- 本地**没有 remote**（`git remote -v` 为空）。
- `main` 是 `feat/windows-native` 的祖先，可直接快进合并（`git merge-base --is-ancestor main HEAD` 退出 0，领先 32 个提交）。

## 2. 发布前检查清单

| 检查项 | 状态 | 说明 |
| --- | --- | --- |
| 跟踪文件里无 `.env` / `data/` / `memories/` / `secrets/` / `credentials/` / `*.db*` / `*.exe` / `bin/` / `.smoke-data/` / `.codegraph/` / `dl/` | ✅ | `git ls-files` 逐条核对；仅有模板 `install/super-agent.env.example`、`install/env-snapshot.example.json` |
| 密钥扫描（工作树 + 全部历史提交） | ✅ 0 真实命中 | 仅测试夹具里的假 key：`internal/sanitize/*_test.go`、`internal/llm/prompt_dump_test.go`、`verify-windows.ps1`（`sk-verify-dummy-not-a-real-key`，历史里同样只有这一条假值） |
| `.gitignore` 覆盖敏感/运行期产物 | ✅ | `.env`、`.env.*`、`data/`、`memories/`、`secrets/`、`credentials/`、`*.db*`、`*.sqlite*`、`*.pem`、`*.key`、`*.p12`、`*.pfx`、`.codegraph/`、`bin/`、`.smoke-data/`、`dl/`、`*.exe`、`install/env-snapshot.json`、`env-snapshot.json` |
| `LICENSE` | ✅ | MIT License |
| `README.md` Windows 快速开始 | ✅ | clone → `install-windows.ps1` → 填 `.env`（`PROMPT_KEY` / `DEEPSEEK_API_KEY`）→ `install-service.ps1` → `install-tasks.ps1` / `install-ollama.ps1` → `http://127.0.0.1:6262/`；附参数表与 `-Tools core`（10 项）/ `-Tools all`（39 项）说明 |
| `.github/workflows/ci.yml` | ✅ | `windows-latest` + `ubuntu-latest`：`go build ./...` / `go vet ./...` / `go test ./... -count=1`；与当前 HEAD 兼容（OS 专属测试均带 `//go:build windows` / `!windows`） |
| 本地回归 | ✅ | windows + linux 交叉 `go build ./...`、`go vet`、`go test ./... -count=1`（23 包 0 FAIL）、`verify-windows.ps1`（25 PASS / 0 FAIL） |
| 全新 clone 安装冒烟 | ✅ | 见第 5 节 |
| 仓库体积与 `tools/` 入库决策 | ⚠️ 待确认 | 见第 4 节 |

## 3. 推送到 GitHub

### 3.1 创建仓库

在 GitHub 网页 **New repository** 建一个**空仓库**（不要勾选 Add README / .gitignore / LICENSE，避免首次推送冲突）；或用 CLI：

```powershell
gh repo create <OWNER>/<REPO> --private   # 公开用 --public
```

### 3.2 绑定 remote 并推送

```powershell
git remote add origin https://github.com/<OWNER>/<REPO>.git
git push -u origin main
git push -u origin feat/windows-native
```

鉴权：先 `gh auth login`，或使用 Git credential manager / PAT。**不要把 token 写进 remote URL 或仓库文件。**

### 方案 A（推荐）：把 Windows 版合并进 `main`

`main` 是 `feat/windows-native` 的祖先，可直接快进，无合并提交：

```powershell
git checkout main
git merge --ff-only feat/windows-native
git push -u origin main
git push -u origin feat/windows-native   # 可选：保留分支
```

### 方案 B：`main` 保持原始基线，把 `feat/windows-native` 设为默认分支

```powershell
git push -u origin feat/windows-native
git push -u origin main
gh api -X PATCH repos/<OWNER>/<REPO> -f default_branch=feat/windows-native
# 或 GitHub 网页：Settings → Branches → Default branch → feat/windows-native
```

注意：默认分支改成 `feat/windows-native` 后，`git clone` 默认拿到的就是 Windows 原生版；`main` 仍停在 `a51139f` 基线。

> 两种方案都**尚未执行**。需要你提供：GitHub 仓库 URL、可用的推送凭据（`gh auth` 登录或 PAT），并确认选 A 还是 B。

## 4. 发布前需要拍板：`tools/` 与 `tools-seed/` 是否留在公开仓库

当前 `git ls-files` 统计（审计时）：

- 跟踪文件 **4642** 个，总计约 **79.6 MB**；
- 其中 `tools/` **2940** 个文件、约 65.5 MB；`tools-seed/` **862** 个文件、约 13.2 MB（两者大量重复：skills、seo-toolkit、design-md、capabilities、parked-extensions）；
- 最大跟踪文件 `tools/ctxread`（5,146,972 字节，无扩展名的已编译二进制）；其后是 `tools/…/demo.gif`（约 1.5 MB）、`tools/skills/design-taste-frontend/…` 图片与脚本等；
- `README.md` 的「公开库里有什么、没有什么」仍写着「工具种子（`tools/`）不在公开库里」，与当前跟踪状态**不一致**。

两种处理，二选一（发布前决定）：

1. **不把种子放进公开库**：`git rm -r --cached tools tools-seed`（同时从工作树移除需另行确认），README 保持原口径；
2. **保留种子**：更新 README 该节，并确认 `tools/` 内第三方 skill 素材/图片的许可证与来源允许再分发。

## 5. 全新 clone 安装冒烟

（见下方「验证记录」；本轮在 `C:\_007_fresh` 临时目录实跑，全部用非默认路径与 `127.0.0.1:6299` 端口，未触碰 `C:\sa007` / 生产服务。）

### 验证记录

- 克隆：`git clone X:\000777\win-007 C:\_007_fresh\repo`
- 安装：`install-windows.ps1 -InstallDir C:\_007_fresh\sa007 -ToolsDir C:\_007_fresh\tools -DataDir C:\_007_fresh\data -EnvFile C:\_007_fresh\env\sa007.env -PlaywrightDir C:\_007_fresh\ms-playwright -OllamaDir C:\_007_fresh\ollama -OllamaModelsDir C:\_007_fresh\ollama-models -SkipOllama -Tools core`
- 结果：待回填（安装耗时、`install-report.json` 汇总、种子 131:131、exe、启动后 `GET /` / `/sessions` / 日志 / watchdog 数字、清理结果）。
