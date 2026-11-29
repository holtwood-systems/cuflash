# Agent Note: compute_D 按 warp-row 合并访存

Status: implemented

## Problem

backward 第一阶段 `compute_D_kernel` 计算 `D = rowsum(dO * O)`。旧实现一个线程负责一行，warp 内相邻线程的行首地址相隔 `head_dim` 个元素，全局内存访问呈大步长跨行模式；对 contiguous Q/K/V 布局不是合并访存。虽然该 kernel 只是 backward 的辅助阶段，但它完全 memory-bound，低效访存会直接污染 backward 总耗时。

## Decision

保持 `BLOCK_SIZE=128` 线程块大小不变，把行处理改为“一个 warp 负责一行”：32 条 lane 沿 contiguous `head_dim` 维 stride 读取，warp 内 shuffle reduce 后由 lane 0 写回。每个 128-thread block 处理 4 行，grid 仍展平到 x 维。

## Alternatives considered

- **保留一线程一行** — 最简单；但 warp 访问跨行 stride，memory-bound kernel 的访存效率差，否决。
- **一个 block 只负责一行并做 block reduce** — 访存同样合并；但每行工作量很小，block 数膨胀且引入 shared-memory reduction，开销更高，否决。
- **WMMA/Tensor Core 化 backward** — 潜在收益更大；但仓库 v1.0 明确不把 backward WMMA 纳入范围，且正确性风险远高于本局部 memory-bound 修复，本次不做。

## Consequences

- **收益**：`compute_D` 的 load 变为沿 contiguous head_dim 的 warp 合并访存，减少无效 memory transaction；实现仍只用 warp shuffle，无 shared memory。
- **代价与已知上限**：block 数增加；对很短序列，调度开销可能抵消一部分收益。该优化只覆盖 backward 的 D precompute，不改变 dq/dkdv scalar 主循环，也不声称 backward 总体达到 Tensor Core 水平。

## Verification

RTX 4090 sm_89 clean build `ctest` 71/71 passed。隔离 microbenchmark 中 compute_D 加速 2.34×–3.11×；端到端 backward 因该阶段占比小，未见超噪声收益。证据归档在 `docs/performance/results/2026-11-29-rtx4090-compute-d-warp/`。
