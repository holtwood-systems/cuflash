# Agent Note: 格式检查不覆盖 docs/ 下按原样归档的证据脚本

Status: implemented

## Problem

`Format Check` 作业以仓库根为范围扫描 C/C++/CUDA 源文件，把
`docs/performance/results/` 证据包里随结果一并归档的基准脚本也纳入格式校验。
2026-11-29 入库的 `2026-11-29-rtx4090-wmma-hd128-tile-audit` 证据包在 `data/` 下带一份
实验现场写成的 `bench_cuflash_wmma_audit.cu`，自此该作业持续失败。让它通过只有两条路：
改写证据文件的字节，或收窄检查范围；前者与证据包报告里"原始文件在 `data/`"的承诺冲突。

## Decision

格式检查范围排除 `docs/`：`ci.yml` 中 `exclude-regex` 增加 `docs`。
`docs/` 下没有参与构建的库或测试源码，只有文档与归档证据；证据包里的脚本是产生同目录
CSV 的现场原稿，保持入库时的字节。格式校验只约束源码目录。

## Alternatives considered

- **用 clang-format 重排该证据脚本** — 改动仅限空白与换行，语义不变，现有证据包立即通过；
  但证据文件不再是产生结果时的原稿，而且每新增一个带脚本的证据包都会再次触发同一问题。
- **把证据脚本移出 `docs/`** — 检查范围不用动；但该证据包路径已被本仓 `CHANGELOG.md`、
  同批笔记与组织证据索引引用，迁移要同步改全部链接，只为适配一条检查规则。

## Consequences

- **收益**：证据文件保持原样；`Format Check` 恢复为对源码的有效门禁。
- **代价**：`docs/` 下的代码不再受格式校验。当前该目录唯一的源文件就是证据脚本，代价为零；
  将来若在 `docs/` 放可编译示例，需把它放到受检目录，或为该路径单独加检查。

## Verification

用 CI 同版本的 clang-format 17，按 `ci.yml` 里的 `exclude-regex` 在本地复现该作业的文件筛选：
`docs/` 移出后格式化不产生任何差异。`npm run verify-notes` 通过。
