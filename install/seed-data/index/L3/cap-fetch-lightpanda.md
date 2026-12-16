# cap-fetch-lightpanda

## 一句话
Headless JS-capable browser engine that fetches pages into markdown, HTML, or semantic trees.

## 何时用
抓取可执行JS的网页并转Markdown/HTML/语义树

## 怎么调
```bash
lightpanda help fetch                 # 全部参数
lightpanda fetch <url> --dump markdown          # 正文 markdown（最常用）
lightpanda fetch <url> --dump html              # 渲染后的序列化 DOM
lightpanda fetch <url> --dump semantic_tree     # 给 LLM 用的语义树 JSON
lightpanda fetch <url> --dump markdown --json   # 带状态码/headers 的结构化输出
lightpanda fetch <url> --dump markdown --dump-max-bytes 20000
lightpanda fetch URL1 URL2 --json               # 多 URL 必须加 --json
lightpanda serve --port 9222                    # 起 CDP，给 Playwright/puppeteer 连
lightpanda mcp                                  # 当 MCP server（stdio）
# 需要登录态：
lightpanda fetch <url> --cookie cookies.txt --cookie-jar /tmp/jar.json --dump markdown
```

## 来源
锻造注册（蓝图 ，风险 ）。

## 验收
退出码 0 为成功；失败返回 code 与 stderr 头 600 字。
