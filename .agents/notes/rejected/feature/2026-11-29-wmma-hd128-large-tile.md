# Agent Note: head_dim=128 WMMA 大 tile 能力自适应

Status: rejected — RTX 4090 配对测量没有跨 shape/causal 一致收益，小序列稳定退化

## Problem

head_dim=128 的 WMMA forward 固定使用 `BLOCK_M=32, BLOCK_N=32`，以适配 48KB 默认 dynamic shared memory。RTX 4090/sm_89 opt-in 上限约 99KB，看似可以使用 `BLOCK_M=64` 减半 K/V 重载。

## Proposal

曾考虑在设备 shared memory 足够时选择 `64×32` hd128 WMMA tile，不足时回退 `32×32`。

## Alternatives considered

- **能力自适应使用 64×32** — 1023/1024 non-causal 有约 9% 收益；但 seq=512 稳定退化约 8–10%，seq=1025 causal 退化约 4%，2048 基本中性，收益不具备一致性，否决。
- **按 seq_len 启发式切换** — 可避开 512 退化；但 1025 causal 与 1024 causal 方向相反，说明收益受 wave/occupancy 边界影响而非单纯 tile 大小，启发式会过拟合本次测量，否决。
- **保持固定 32×32** — 放弃部分长序列 non-causal 小收益，换取跨 shape/causal 稳定和较低 shared memory 占用；采纳。

## Evidence

原始 A/B 归档在 `docs/performance/results/2026-11-29-rtx4090-wmma-hd128-tile-audit/`。每轮使用同一份 benchmark 二进制，交替绑定 baseline 与 large-tile `libcuflash.so`，共 3 轮取中位数。该否决不排除未来从 cp.async、occupancy 或 causal 负载均衡角度重做 forward WMMA 优化。
