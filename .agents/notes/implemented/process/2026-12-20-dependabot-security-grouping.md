# Agent Note: Dependabot 恢复为 security-only，并按生态合并安全更新

Status: implemented

## Problem

仓库曾在 2026-08-06 删除每周 Dependabot version-updates 配置，以避免
自动依赖追逐 PR。2026-12-20 复核到当前仍有 6 个打开的 Dependabot
PR，全部针对 `docs/` npm 依赖；PR 尾部明确写着可通过 Security Alerts
页面禁用 “automated security fix PRs”。也就是说，删除 version-updates
配置确实停止了普通版本追逐，但不能阻止安全修复；当前噪音来自未分组
的 security updates，而不是原先删除的 weekly version updates。

## Decision

新增 `.github/dependabot.yml`，只恢复安全更新的组织方式，不恢复普通
版本追逐：

1. 覆盖现有依赖面：npm `/docs`、pip `/tests/integration` 与 GitHub
   Actions `/`。
2. `open-pull-requests-limit: 0` 禁用普通 version updates；安全更新不受
   该限制影响，保持 security-only。
3. 每个生态设置 `applies-to: security-updates`、`patterns: ["*"]` 的
   单一分组，让同生态可用安全修复合并为一个分组 PR。
4. `schedule.interval` 采用 monthly；由于 version updates 已禁用，它
   不是噪音来源，只是 Dependabot 配置必填项与将来重访时的低频率默认值。
5. 现有单独安全 PR 先等待 Dependabot 识别分组配置并 supersede/重组，
   避免在替代修复尚未出现时丢掉安全修复入口；
6. 配置落地后未出现分组 PR，且 GitHub Dependabot Updates API 只触发
   version updates——security-only 条目返回 422，不能用来强制安全更新重组。
   因此对 `/docs` 做一次人工合并安全修复：`npm update` 刷新可在声明范围内
   移动的 transitive 依赖；直接依赖 vite 提升到 6.4.6，并用 npm `overrides`
   同时覆盖 VitePress 1.6.4 内部声明为 vite 5 的传递依赖；再用同机制把
   mathjax 链路中精确固定的 `@xmldom/xmldom` 从 0.9.10 提升到 0.9.12。
7. 对 css-select/css-what/cheerio 链使用 `css-what` 8.1.0 override。初版
   判断“CommonJS 消费方不能加载 ESM-only css-what 8”过于保守；复核
   css-what 8 release 与导出后发现唯一 breaking change 是 ESM-only，
   `parse`/`stringify`/`isTraversal`/类型导出保持同名，Node >=20.19 的
   `require()` 可加载该 ESM 包。CI 已使用 Node 20 最新线，因此把 docs
   engine 明确收窄到 `>=20.19.0` 并验证整条 `juice`/`cheerio`/`css-select`
   require 链。docs engine 的 Node 18 兼容是有意放弃的次要代价。
8. 不强迫 katex/mermaid 链升级。完整修复需要 katex 0.18 或 mermaid 12/13，
   超出 mermaid 11 声明范围并与 `vitepress-plugin-mermaid@2.0.17` 的
   `mermaid: 10 || 11` peer 合同冲突。docs 输入是仓内受信静态内容，
   不渲染外部用户输入；因此接受剩余 low 风险，等上游出现兼容修复再处理。
9. Pages workflow 保留 pull_request 触发，但 PR 只安装并构建 docs；
   `configure-pages`、`.nojekyll`、upload artifact 与 deploy 只在非 PR
   事件执行，github-pages environment 也只绑定非 PR 事件。PR 不再尝试
   部署 Pages，避免把部署语义错误表现为依赖更新失败。

## Alternatives considered

- **维持无配置现状** — 不违背 2026-08 停止普通更新的决定，也不增加
  仓内配置；但安全更新仍会逐依赖开 PR，6 个 docs PR 已证明噪音会持续，
  否决。
- **直接关闭 Dependabot 安全修复** — PR 噪音最低；但 docs 构建与
  Python/GPU 测试供应链仍有真实安全面，关闭修复只是把风险移出视野，
  否决。
- **恢复 monthly grouped version updates** — 比原 weekly 安静，也能
  主动减少陈旧依赖；但 2026-08 已明确不要普通依赖追逐，当前问题只需
  整理安全更新，否决。
- **手工一次性合并/关闭现有队列，不写配置** — 能清掉当前积压；但下一
  个安全公告仍会恢复逐个开 PR 的模式，问题会复发，否决。
- **升级到 VitePress 2 alpha** — 可原生吸收新 Vite 线；但 2.x 在本仓决策
  时点仍是 alpha，把文档发布面绑到预发布框架比 npm override 的局部越界
  风险更大，否决。
- **升级 markdown-it-mathjax3 到 5.x** — 可能消除 cheerio/css-what 链；
  但 5.x 用 `mathxyjax3` 替换了原 MathJax 依赖并引入新的 deasync 依赖，
  对数学公式密集的文档是更大的行为与供应链变化，否决。
- **升级 mermaid 到 12/13 或直接改写 mermaid 集成** — 可消除 katex 低危
  提醒；但当前插件 peer 只支持 mermaid 10/11，绕过 peer 或重写集成都比
  静态受信文档上的低危收益更大，否决。
- **从 Pages workflow 删除 pull_request 触发** — 配置更短；但仓内主 CI
  对 docs-only PR 被 `paths-ignore` 排除，删除后依赖 PR 将完全没有 docs
  build 验证，否决。

## Consequences

- **收益**：普通依赖追逐保持关闭；安全修复仍保留，但从“每依赖一 PR”
  降为“每生态尽量一 PR”，并保留 2026-08 降噪决定的原意。
- **代价**：分组 PR 的 blast radius 比单依赖 PR 大，无法只凭标题判断
  每个漏洞的独立兼容性；需要依靠 docs build、CI/GPU 层适用测试判定
  整体可合并性。
- **已知上限**：Dependabot 何时重组既有 PR 由 GitHub 服务端决定，仓内
  配置不能保证既有 6 个 PR 立即消失；人工合并修复后，被吸收的 PR 逐个
  关闭并注明替代 commit，不静默关闭。
- **代价**：docs 构建的 Node 下限从 >=18 收窄到 >=20.19；这是 css-what 8
  ESM-only 的直接要求，CI Node 20 最新线已覆盖。
- **残余风险**：katex/mermaid 的 low 提醒仍会在 audit/alert 中存在；这是
  基于受信静态输入与上游兼容性的有意接受，不是遗漏。
- **重访条件**：分组 PR 因依赖冲突长期红、或安全修复延迟到不可接受时，
  重访是否拆分 production/development 或恢复少量 targeted version
  updates。

## Verification

- `python3` + PyYAML 可解析 `.github/dependabot.yml`；配置包含 3 个
  update 块，均为 `open-pull-requests-limit: 0` 且含 security-only 分组。
- `npm run verify-notes` 通过。
- 现有 PR 证据：`gh pr list -R holtwood-systems/cuflash --state open`
  显示 6/6 为 Dependabot PR，路径均为 `/docs`。
- 人工合并修复验证：`npm ci` 后 `npm run docs:build` 以 VitePress 1.6.4
  + vite 6.4.6 完成；lockfile 中 esbuild 0.25.12、vue 3.5.48、
  dompurify 3.5.2、`@xmldom/xmldom` 0.9.12、source-map-js 1.3.0。
- 修复后 `npm audit` 从 high/critical 非零降为 0 critical / 0 high /
  0 moderate，剩余 2 low（katex/mermaid 链），与上面的有意接受一致。
- css-what override 验证：lockfile 中 css-what 8.1.0、css-select 4.3.0、
  cheerio-select 1.6.0、cheerio 1.0.0-rc.10、juice 8.1.0；本地 Node 24
  下 `require()` 这五层包全部成功。`npm ci` 后 `npm run docs:build` 完成；
  输出中 `algorithm.html` 有 170 个 `mjx-container`，`architecture.html`
  有 28 个，`performance/roofline-analysis.html` 有 386 个，说明数学
  渲染链路没有因 override 变成空输出。
- `.github/workflows/pages.yml` 与 `.github/workflows/ci.yml` 可被 PyYAML
  解析；PR 路径仍执行 install/build，部署相关步骤均带
  `github.event_name != 'pull_request'` guard。
