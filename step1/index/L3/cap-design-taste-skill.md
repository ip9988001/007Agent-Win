# cap-design-taste-skill

## 一句话
taste-skill design-taste-frontend v2.5.1（SKILL.md 381 行）：给 coding agent 的美术指导，做 Figma/x.ai 水准的公司官网。一屏一块内容、左右对得整整齐齐、真实照片；做完先在真浏览器里用电脑、平板、手机好几种宽度检查一遍，过了才交给你（finish gate）。

## 怎么调
S=/root/super-agent-007/tools/skills/design-taste-frontend sed -n '1,60p' $S/SKILL.md # 原则 + 怎么做 node $S/scripts/start.mjs deal --page <kind> # 发配色与 Google Fonts 配对（kind：software/gaming/tech/product/service/place） node $S/scripts/consistency.mjs <url或文件> --page <kind> # 浏览器检查：1440/1024/768/390，出 PASS/WARN/FAIL 表 node $S/scripts/gate.mjs # 完工门：还有能修的 FAIL 就不让交 配套：photos.mjs（配图）、icons.mjs（真实品牌图标）、effects.mjs/moments.mjs（动效，只给 tech/gaming/software 页）、perf.mjs/shoot.mjs（重量与截图）

## 坑
浏览器检查要 CHROME_PATH（须指到 chrome-with-nosandbox 包装器，见下）；consistency.mjs 自己起一个 headless Chrome（raw CDP，不用 puppeteer）。root 跑 Chrome 必须 --no-sandbox（包装器已加），直接指 Chrome 二进制会起不来（Chrome exited early 1）。ffmpeg 可选（WebP 输出、hero 图手机裁剪）。不用 API key，不装任何东西。不要直接改上游 skill（更新会覆盖）；CHROME_PATH 由守护进程启动时导出。

## 实际效果
实测 2026-11-19（测试页为极简页面）：consistency.mjs 在真浏览器跑通，完整 PASS/WARN/FAIL 表（36 FAIL、13 WARN；测试页本来就不合 taste 规则，FAIL 多正说明检查器在正常工作，不是工具坏了）。CHROME_PATH=/root/super-agent-007/tools/scripts/chrome-with-nosandbox。

## SOP
- 输入：任务目标 + 待处理页面（文件/URL）。
- 步骤：1）读 SKILL.md，按“怎么调”执行；2）核对输出与“实际效果”一致；3）遇“坑”按坑内办法处理，处理不了就上报，不硬编结果。
- 验收：consistency.mjs 有明确 PASS/WARN/FAIL 表；退出码 0 为成功；失败返回 code 与 stderr 头 600 字；输出截断 8MB

来源：tools/skills/design-taste-frontend/SKILL.md · 核实：2026-11-19（上游 Leonxlnx/taste-skill commit f6b7657，MIT）
> 注意：浏览器检查需 CHROME_PATH 指到 chrome-with-nosandbox；36 FAIL 是测试页不合规则，不是工具坏了
