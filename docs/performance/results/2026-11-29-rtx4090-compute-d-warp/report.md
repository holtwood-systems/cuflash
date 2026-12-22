# 2026-11-29 RTX 4090 compute_D warp-row 优化验证

环境：RTX 4090 sm_89，驱动 570.86.10，CUDA 12.8。源码为本地补丁验证后提交。

## 结果

隔离 microbenchmark（仅 `compute_D`，FP32，batch_heads=8，head_dim=64，每点 200 次）：

| seq_len | 旧一线程一行 ms | 新 warp-row ms | 加速 |
|---:|---:|---:|---:|
| 1024 | 0.00901 | 0.00290 | 3.11× |
| 2048 | 0.00913 | 0.00391 | 2.34× |
| 4096 | 0.01561 | 0.00592 | 2.64× |

端到端 backward FP32（30 次均值，含 dq/dkdv 主耗时）：

| seq_len | before ms | after ms |
|---:|---:|---:|
| 1024 | 4.4917 | 4.5142 |
| 2048 | 16.5124 | 16.5807 |

端到端差异在噪声/小回归范围内，因为 `compute_D` 只占 backward 很小一部分；本次采纳理由是 memory-bound 辅助 kernel 的隔离访存效率显著改善，而不是声称 backward 总体明显加速。

## 验证

- clean sm_89 重建后 `ctest`：71/71 passed（`cuflash_pytorch_comparison` 按 skip 语义跳过）
- `npm run verify-notes`：40/40 passed

原始文件：`computed-micro.txt`、`backward-before.txt`、`backward-after.txt` 在库；`ctest.log` **未归档**（归档时被根 `.gitignore` 的 `*.log` 规则吞掉，2026-12-22 审计发现时已不可恢复；上文 ctest 汇总是唯一记录）。
