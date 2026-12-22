# Agent Note: 历史证据包缺失日志的如实披露（不回填、不伪造）

Status: implemented

## Problem

2026-12-22 跨仓证据审计发现：sm_120 证据包修复 `.gitignore` 窄例外（见
[sm_120 验证笔记](../testing/2026-12-22-sm120-cuda13-validation.md)）只防住了
新归档，**历史证据包没有回填**。核实（`git ls-files` + 磁盘对照）以下被引用
日志从未入库且不可恢复：

- `2026-11-06-rtx4090/report.md` 的 `ctest-serial.log`、`ctest-parallel-j8.log`——
  该报告原文甚至写着"两份日志均保留"，是失实陈述；
- `2026-11-29-rtx4090-mempool-leak-test/report.md` 的 `ctest-serial.log`、
  `ctest-parallel.log`；
- `2026-11-29-rtx4090-compute-d-warp/report.md` 的 `ctest.log`。

缺失原因与 sm_120 包相同：归档时根 `.gitignore` 的 `*.log` 规则吞掉了它们。
历史硬件（RTX 4090 远程环境）与当时软件状态不可复原，无法补缺。

## Decision

不伪造、不以重跑冒充历史证据；在三份报告就地如实标注"未归档"及原因，
明确汇总是唯一记录、证据强度降级的边界。`2026-11-06` 报告的"两份日志均
保留"失实陈述改写为如实口径。portfolio 证据索引中相关声明在 portfolio 仓
同批修正。

## Alternatives considered

- **在 RTX 5070 Ti 上重跑 ctest 补进历史包** — 能制造"完整"外观；但硬件、
  commit、日期都与原运行不同，放进历史证据包混淆 provenance，违背证据冻结
  原则。sm_120 兼容性 lane 已经是更完整的现行证据。
- **删除引用行而不解释** — 最省事；但隐藏证据曾经缺失的事实，reviewer 无法
  分辨"从未归档"与"引用笔误"。
- **只在 portfolio 索引层降级措辞** — 索引与原始报告会互相矛盾；披露必须在
  证据本体层完成。

## Consequences

- **收益**：三份历史报告的全部引用与库内实际文件一致；"均保留"失实陈述消除；
  证据缺口对 reviewer 透明，与 tiny-llm/cuda-foundations 同批修复口径一致。
- **代价**：报告视觉上暴露历史归档失误——这正是意图所在；71/71 等 ctest
  汇总数字的证据强度永久低于原始日志，引用时应附带该边界。
- **验证**：`npm run verify-notes` 通过；三份报告的引用清单与磁盘实际文件
  逐一相符。
