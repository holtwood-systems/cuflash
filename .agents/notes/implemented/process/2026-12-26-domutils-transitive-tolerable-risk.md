# Agent Note: domutils 传递依赖 5 个 CVE 按 tolerable risk 关闭（无可用升级路径）

Status: implemented

## Problem

2026-12-24 Dependabot 对 `docs/package-lock.json` 的 domutils 2.8.0 连开 5 个 alert
（2 high + 3 medium，补丁均只在 4.1.0）：

- GHSA-67qx-9g9r-35qr（high）：`getFeed()` 嵌套 item 放大 media 对象，内存耗尽；
- GHSA-42h4-gpjh-8xhf（high）：`removeSubsets()` 对深嵌套/宽文档 CPU 放大；
- GHSA-5pwf-qwq7-cwxj（medium）：`findOne()/existsOne()/getElementById()` 深嵌套栈溢出；
- GHSA-f3vc-4w2g-4762（medium）：文本提取递归栈溢出；
- GHSA-pvqx-4ghw-x6gp（medium）：节点位置比较二次复杂度。

domutils 不是直接依赖，链路为 vitepress `math: true` → markdown-it-mathjax3@4.3.2
→ juice@8 → cheerio@1.0.0-rc.10/htmlparser2 → domutils@^2.8.0。

升级路径评估（2026-12-26，逐条实测否决）：

- **markdown-it-mathjax3@5.2.0**（2025-09 发布，已换掉 juice 链、无 domutils）——
  vitepress@1.6.4（连 2.0.0-alpha 也是）peer 锁定 `markdown-it-mathjax3: ^4`，
  升 5.x 破坏 peer 约束，构建行为无上游保证，否决；
- **npm overrides 强制 domutils@^4.1.2** —— cheerio/htmlparser2 声明范围是
  `^2.8.0`，强钉到 4.x 是上游从未测试过的组合，正是
  [katex 笔记](2026-12-22-katex-transitive-tolerable-risk.md)已否决的 hack 类，否决；
- **换掉 math 渲染器（mathjax→katex）** —— math 用于 algorithm/roofline 等 4 个以上
  核心页面，stable 仓为构建期传递依赖做渲染器移植，回归风险与收益完全不成比例，否决。

## Decision

按 tolerable risk 关闭全部 5 个 alert，理由比 katex 案例更强：

1. **构建期依赖**：整条链只在 docs 静态构建/SSR 路径，不进入任何运行时产物
   或服务端攻击面；文档站无不可信输入（全部 Markdown 源由仓内提交控制）；
2. **漏洞前提不可达**：5 个 CVE 全部是算法复杂度/栈深度类 DoS，触发前提是
   攻击者控制的深嵌套/宽文档输入；mathjax SSR 的输入是仓内 LaTeX 源码，
   嵌套深度由作者控制，不存在对抗性输入通道；GHSA-67qx 的 `getFeed()`
   在 juice/cheerio HTML 处理路径中根本不被调用；
3. Dependabot alert 仅管理员可见，不构成公开展示风险。

重访触发条件：vitepress 正式版放宽 markdown-it-mathjax3 peer 范围、docs 开始
渲染仓外不可信输入、或 domutils 2.x 线获得 backport 补丁时，重新评估升级。

## Alternatives considered

- **overrides 强制 domutils@^4.1.2** — 见上，上游未测组合 + 先例已否决。
- **升级 vitepress 到 2.0.0-alpha** — alpha 同样 peer 锁 `^4`，不解决根因，
  且 stable 仓不应为传递依赖追踪上游 alpha，否决。
- **保持 alert open 不处理** — 5 个 alert（2 high）常驻会让 alert 队列失去
  信噪比，真正的可修告警被淹没，否决。

## Consequences

- **收益**：alert 队列清零且留下可审计的决策链；未引入依赖 hack 或文档渲染回归。
- **代价**：lock 中仍存在有已知 CVE 的传递依赖版本；重访触发条件已写明。
- **验证**：alert 状态 dismissed/tolerable_risk，dismissed_comment 指向本篇；
  `npm run verify-notes` 通过。
