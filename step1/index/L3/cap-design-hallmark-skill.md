# cap-design-hallmark-skill

## 一句话
Hallmark v2 设计 skill（SKILL.md 154 行，50 套主题）：做看起来像设计过的网页，不像 AI 生成的。`/hallmark redesign <路径>` 改版（内容与接线不动，只换设计与布局），`/hallmark audit <路径>` 只出报告；sloplint 在真浏览器 8 个宽度检查。

## 怎么调
S=/root/super-agent-007/tools/skills/hallmark sed -n '1,60p' $S/SKILL.md # 原则 + 怎么做 node $S/scripts/theme.mjs deal # 挑 3 套合用的主题 node $S/scripts/sloplint.mjs <文件或目录> # 静态检查 node $S/scripts/sloplint.mjs <文件或目录> --render # 浏览器检查：8 个宽度 + 截图，见 .hallmark/shots 主题在 $S/references/themes/（50 套，每套一个文件 + 一张图）；照片清单 $S/scripts/photos.json

## 坑
浏览器检查要 puppeteer-core（已全局装 25.18.1，sloplint-render.mjs 自己用 npm root -g 找得到）+ CHROME_PATH（须指到 chrome-with-nosandbox 包装器，见下）。没有它们只跑静态检查，不报错。root 跑 Chrome 必须 --no-sandbox（包装器已加），直接指 Chrome 二进制会起不来。不要直接改上游 skill（更新会覆盖）；CHROME_PATH 由守护进程启动时导出。

## 实际效果
实测 2026-11-19（测试页为极简页面）：sloplint 静态 2 FAIL、1 REFLEX、1 WARN；--render 跑通，5 张截图（1280x800、1440x900、1920x1080 折叠；1440 与 375 整页），3 FAIL、1 REFLEX、3 WARN。CHROME_PATH=/root/super-agent-007/tools/scripts/chrome-with-nosandbox。

## SOP
- 输入：任务目标 + 待处理页面（文件/URL/目录）。
- 步骤：1）读 SKILL.md，按“怎么调”执行；2）核对输出与“实际效果”一致；3）遇“坑”按坑内办法处理，处理不了就上报，不硬编结果。
- 验收：sloplint 有明确 FAIL/REFLEX/WARN 计数；--render 有截图目录 .hallmark/shots；退出码 0 为成功；失败返回 code 与 stderr 头 600 字；输出截断 8MB

来源：tools/skills/hallmark/SKILL.md · 核实：2026-11-19（上游 Nutlope/hallmark commit 04977e1，MIT）
> 注意：浏览器检查需 CHROME_PATH 指到 chrome-with-nosandbox；静态检查不需要浏览器
