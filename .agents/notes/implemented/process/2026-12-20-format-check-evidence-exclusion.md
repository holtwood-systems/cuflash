# Agent Note: clang-format 门禁排除归档证据目录

Status: implemented

## Problem

`docs/performance/results/` 是原始 benchmark 证据归档区，里面可能包含
当时真实使用的 `.cu` probe 源码。CI 的 clang-format job 却按全仓源码
扫描它；2026-12-20 master 上
`docs/performance/results/2026-11-29-rtx4090-wmma-hd128-tile-audit/data/bench_cuflash_wmma_audit.cu`
因排版不符合 clang-format 17 使 Format Check 失败。若为了门禁回头格式化
归档文件，会把“原始证据”改成事后整理过的版本，削弱证据语义。

## Decision

CI Format Check 继续检查当前源码树，但把
`docs/performance/results/` 整体加入 exclude-regex。该目录是冻结证据，
不是维护中的产品源码；是否可读由归档报告负责，不由 clang-format 负责。

## Alternatives considered

- **格式化归档 probe 源码** — 门禁改动最小且能让全仓规则一致；但会改写
  历史证据字节，违背原始归档纪律，否决。
- **只排除单个已失败文件** — regex 更小；但以后每份证据 probe 都会重复
  同类失败，边界不稳定，否决。
- **把证据移出 docs 或仓库** — 归档与发布边界更彻底；但这会重写既有
  证据链接并超出本次 CI 修复范围，否决。

## Consequences

- **收益**：证据不可变性与源码格式门禁各归其位；docs 依赖或流程改动
  不再被历史 probe 排版噪音阻断。
- **代价**：若有人把新维护源码误放进 `docs/performance/results/`，它
  不会被格式门禁覆盖；归档纪律要求该目录只放冻结证据。
- **重访条件**：若证据目录迁移、或仓库决定把 probe 源码视为可维护
  示例而非证据，重访该排除边界。

## Verification

- `python3` + PyYAML 可解析 `.github/workflows/ci.yml`。
- jidicula/clang-format-action v4.15.0 的 `check.sh` 用 bash `=~` 应用
  exclude-regex；本地核对归档文件路径 `./docs/performance/results/...`
  能匹配新增的 `(^|/)docs/performance/results(/|$)` 分支。
- 失败证据：run `50629609874` 的 Format Check 只在上述归档 `.cu` 上报
  clang-format violation；同 run 的 Docs Build Check、clang-tidy 与全部
  Build & Test matrix 均 success。
