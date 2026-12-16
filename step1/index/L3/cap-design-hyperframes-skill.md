# cap-design-hyperframes-skill

## 一句话
HyperFrames 核心 skill 集（6 个 skill，CLI 0.9.63）：HTML 写视频，渲染成确定性 MP4。主入口 /hyperframes；另有 cli（命令用法）、registry（素材库）、media-use（接媒体）、reverse-any-video（反推任意视频）、style-sampling（抽风格）。本地渲染免费，不用 API key。

## 怎么调
S=/root/super-agent-007/tools/skills/hyperframes sed -n '1,79p' $S/SKILL.md # 主入口 + 原则 hyperframes init <项目> # 建项目（index.html + hyperframes.json） hyperframes render # 渲染成 MP4 hyperframes lint/check/validate # 检查 hyperframes preview # 预览 具体命令与参数见 $S/../hyperframes-cli/SKILL.md；素材与风格见 hyperframes-registry / style-sampling

## 坑
渲染要 Node 22+ 与 FFmpeg（都在）。root 跑 Chrome 渲染要 --no-sandbox（hyperframes 自带处理，实测已通）。CLI 0.9.63，最新 0.9.69，skill 与 CLI 版本配套，别混用（init 时会提示可升级）。本地渲染免费；云端功能才可能要 HeyGen 账号。不要直接改上游 skill（更新会覆盖）。

## 实际效果
实测 2026-11-19：init + render 跑通，出真 MP4（10 秒，29 KB，23.8 秒渲染完，/tmp/sa007-skill-verify/hftest/renders/hftest_2026-11-19_14-12-50.mp4）。渲染走软件 GPU + 截图捕获，慢是正常的（“Screenshot capture (slower)”提示）。

## SOP
- 输入：任务目标 + 视频需求（时长、画面、文案）。
- 步骤：1）读 SKILL.md，按“怎么调”执行；2）核对输出与“实际效果”一致；3）遇“坑”按坑内办法处理，处理不了就上报，不硬编结果。
- 验收：render 有真实 MP4 文件（非空，有时长）；退出码 0 为成功；失败返回 code 与 stderr 头 600 字；输出截断 8MB

来源：tools/skills/hyperframes/SKILL.md · 核实：2026-11-19（hyperframes skills update，CLI 0.9.63，Apache-2.0）
> 注意：CLI 与 skill 版本配套（0.9.63）；本地渲染免费，不用 API key
