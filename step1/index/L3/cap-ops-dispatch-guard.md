# cap-ops-dispatch-guard

## 一句话
GitHub 批量采集防重守卫（007 独立版）：有在跑/排队或同版本同层指纹一律禁发，查表输出贴回执。

## 怎么调
/root/super-agent-007/tools/dispatch-guard check --repo OWNER/REPO --workflow <工作流名> --layers "层1,层2" [--ref main]
  # 检查后打印查表；退出码 0=放行（ALLOW），1=禁发（BLOCK），2=查不到（ERROR，按禁发处理）
/root/super-agent-007/tools/dispatch-guard record --repo OWNER/REPO --workflow <工作流名> --layers "层1,层2" [--ref main] --run-id <id>
  # 派单成功后登记指纹（供下次 check 比对）

## 坑
- 指纹 = sha256(工作流 + 分支 + 层列表）前 16 位；同一指纹 24 小时内登记过即禁发。
- gh 对不存在的工作流返回退出码 0 但 stderr 有 HTTP 404——脚本已按失败处理（fail-closed），工作流名写错也会禁发。
- gh 须先认证（已配好，ip9988001，repo+workflow 权限）；gh 未认证时 check 一律 exit 2。
- 只读检查（gh run list）不触发、不改任何 run；record 只写本地台账。

## 实际效果
实测 2026-11-23：真实工作流无在跑+全新指纹 → ALLOW（exit 0）；同指纹 24 小时内 → BLOCK；工作流不存在 → BLOCK（exit 2）。

## SOP
- 输入：仓库、工作流名、层列表、分支。
- 步骤：1）派单前先跑 check，查表贴回执；2）BLOCK 就停手不上报重复派单；3）派单成功后跑 record 登记指纹。
- 验收：`dispatch-guard check` → 查表 + 结论 ALLOW/BLOCK；退出码 0 为放行，1/2 为禁发；失败返回 code 与 stderr 头 600 字；输出截断 8MB

来源：007 改革 2026-11-23 第 4 阶段（第 8 项）· 核实：2026-11-23（实测三路）
> 注意：E-20 宪法规则要求批量采集前必跑；不跨机调三号的 dispatch-guard.sh。
