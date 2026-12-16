# forge-cloudflare-email-mailbox-provisioner

## 一句话
Renders a Cloudflare Email Worker and an ordered API plan (KV namespace, binding, per-address literal routing rule, catch-all off), plus parses KV mail dumps into text, html, links and codes.

## 怎么调
入口：`/root/super-agent-007/data/forge/staging/gap-2026-11-22-003/cf-mailbox-plan.py`

## 来源
锻造注册（蓝图 bp-gap-2026-11-22-003，风险 medium）。

## 验收
退出码 0 为成功；失败返回 code 与 stderr 头 600 字。
