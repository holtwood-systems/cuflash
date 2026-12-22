# 2026-11-29 RTX 4090 backward workspace 泄漏测试复验

## Provenance

| 项 | 值 |
|---|---|
| GPU | NVIDIA GeForce RTX 4090（sm_89），驱动 570.86.10 |
| CUDA Toolkit | 12.8（nvcc 12.8.61） |
| 构建 | CMake Release，`-DCMAKE_CUDA_ARCHITECTURES=89`，`BUILD_BENCHMARKS=OFF`，googletest v1.14.0 手动预置源码 |
| 源码状态 | 本地未提交补丁验证；随后以单独 commit 落地 |
| 远程目录 | `/root/cuflash-mempool-test`（`git archive HEAD` 后覆盖被测测试文件） |

## 结论

- 定向用例 `StressTest.RepeatedExecutionNoLeak`：通过（0.40 s）。
- 串行 `ctest`：**71/71 passed**，`cuflash_pytorch_comparison` 按 CTest skip 语义跳过；27.06 s。
- 并行 `ctest -j8`：**71/71 passed**，同一 skip；16.24 s。
- 并行输出中 `StressTest.RepeatedExecutionNoLeak` 通过（1.37 s），未再出现 2026-11-06 快照中的 device-wide `cudaMemGetInfo` 假阳性。

## 口径

新测试不再测量设备全局 free bytes，而是测量本进程 default mempool 的
`cudaMemPoolAttrUsedMemCurrent`。它验证 backward 的 stream-ordered workspace 在重复调用后释放；
不声称覆盖非 mempool 的 `cudaMalloc` 泄漏，也不把 pool reserved cache 当作泄漏。

## 原始文件

- `ctest-serial.log`（**未归档**：归档时被根 `.gitignore` 的 `*.log` 规则吞掉，
  2026-12-22 审计发现时已不可恢复；上文测试汇总是唯一记录）
- `ctest-parallel.log`（同上，未归档）
