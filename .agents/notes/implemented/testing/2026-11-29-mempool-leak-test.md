# Agent Note: 用进程内 mempool 记账修复泄漏测试口径

Status: implemented

## Problem

`StressTest.RepeatedExecutionNoLeak` 原来用 device-wide `cudaMemGetInfo` 比较前后 free bytes。并行 ctest 时，同一张 GPU 上其他测试进程的分配会污染该差值；2026-11-06 RTX 4090 快照中该用例在并行 `-j8` 下误报约 400MB 增长，隔离复跑却通过。更根本的是，forward 路径本身不分配 workspace，用它做泄漏测试缺少明确对象。

## Decision

泄漏测试改为重复调用 backward，并用 CUDA default mempool 的 `cudaMemPoolAttrUsedMemCurrent` 做进程内记账。backward 的 D workspace 本来就走 `cudaMallocAsync/cudaFreeAsync`；测试在 warmup 后取 baseline，重复 50 次并要求 used bytes 回到 baseline 附近。reserved memory 允许留在池中，不作为泄漏。

## Alternatives considered

- **继续用 `cudaMemGetInfo` 并强制串行** — 最省事；但它测的是整机/整设备状态，不是本进程行为，CI 或本地并行运行时仍会误报，否决。
- **删除泄漏测试** — 能消除假阳性；但 backward/decode 都有 stream-ordered workspace，泄漏回归值得保留，否决。
- **解析 nvidia-smi 进程显存** — 能按进程区分；但依赖外部命令、驱动输出格式和权限，测试更脆，否决。

## Consequences

- **收益**：测试对象从“设备上所有进程的空闲显存”变成“本进程 stream-ordered pool 的已用字节”，可在并行 ctest 下稳定运行，同时真正覆盖 backward workspace 释放。
- **代价与已知上限**：该测试不覆盖不使用 mempool 的 `cudaMalloc` 分配；reserved cache 行为不视为泄漏，因此也不能证明 pool 最终会把显存归还给设备。

## Verification

RTX 4090 / CUDA 12.8 独立 probe 验证 `cudaMallocAsync` 后 used bytes 增加、stream-ordered free 后回到 0。修改后的 sm_89 clean build 中定向用例通过；串行与并行 `ctest -j8` 均为 71/71 passed（`cuflash_pytorch_comparison` 按 skip 语义跳过）。证据归档在 `docs/performance/results/2026-11-29-rtx4090-mempool-leak-test/`。
