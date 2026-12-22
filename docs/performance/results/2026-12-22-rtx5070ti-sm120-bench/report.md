# 2026-12-22 RTX 5070 Ti sm_120 benchmark 快照

本目录记录 cuflash 在 RTX 5070 Ti（Blackwell, sm_120 原生 cubin）上的首次
benchmark 采集。姊妹包 [`../2026-12-22-rtx5070ti-sm120/report.md`](../2026-12-22-rtx5070ti-sm120/report.md)
为同日 correctness/compatibility 验证（72/72 CTest、PyTorch 对照 9/9）；
本包补其明确缺失的性能维度。**单次快照，不构成优化声明。**

## 环境

| 项 | 值 |
|---|---|
| GPU | NVIDIA GeForce RTX 5070 Ti（16303 MiB，驱动 616.56） |
| CUDA | 13.3；`-DCMAKE_CUDA_ARCHITECTURES=120` 原生构建（`cuobjdump` 验证 sm_120 cubin） |
| 构建 | Release，google benchmark `manual_time` |

完整环境见 `environment.txt`；全量输出见 `cuflash-bench.log`。

## 摘要（FP16 forward，hdim 64）

| seq | 时延 | 吞吐 | LogicalHBM |
|---|---|---|---|
| 256 | 0.062 ms | — | 42.3 GB/s |
| 1024 | 0.317 ms | 6.8 TFLOPS/s | 113 GB/s |
| 2048 | 1.23 ms | — | 112 GB/s |
| 4096 | 4.89 ms | 7.0 TFLOPS/s | 111 GB/s |
| 4096 (hdim 128) | 11.2 ms | — | 193 GB/s |

- BF16 与 FP16 数字基本一致（差 <3%）；causal 变体同形状显著更慢（访存模式恶化）。
- backward 比 forward 慢一个数量级（4096/64: 117 ms vs 4.89 ms），符合 FA backward 的
  计算/访存结构，无异常。
- **Decode 内核扩展性**：ctx 1024→65536 时延 0.58→0.96 ms（chunks 8→512），
  长上下文下增长亚线性——split 策略按设计工作。

## 分析

- forward 在 seq≥1024 后 LogicalHBM 稳定于 ~112 GB/s（hdim 64），远低于 5070 Ti
  理论显存带宽（896 GB/s GDDR7）——hdim 64 形状下 kernel 未达带宽饱和，
  与 sm_89 归档相比的相对位置需同形状对照，**不做跨代直接结论**。
- hdim 128 带宽利用率几乎翻倍（193 GB/s），head dimension 对 sm_120 上
  的带宽利用影响显著，与归档 WMMA hd128 大 tile 否决笔记联读有参考价值。

## 边界

- 单 GPU 单形状集单次采集；manual_time 自报计时；未做跨 run 方差分析。
- 不代表 sm_120 调优上限——本构建未做任何 Blackwell 专项调优。
- 与 RTX 4090 归档数字的对比必须同形状同精度进行，且需注意 toolchain 差异
  （本机 CUDA 13.3 vs 归档 CUDA 12.x）。
