# 2026-11-29 RTX 4090 WMMA head_dim=128 tile audit

## Provenance

| 项 | 值 |
|---|---|
| GPU | NVIDIA GeForce RTX 4090（sm_89） |
| CUDA | 12.8 |
| 构建 | Release，`-DCMAKE_CUDA_ARCHITECTURES=89`，shared `libcuflash.so` |
| 方法 | 同一 benchmark 二进制交替绑定 baseline 与实验 large-tile 库；3 轮 A/B，取中位数 |
| 实验 | hd128 WMMA tile 从 `32×32` 改为设备 smem 足够时的 `64×32` |

## 结果

`ratio = baseline_ms / large_ms`，>1 表示 large tile 更快：

| seq | causal | baseline ms | large ms | ratio |
|---:|---:|---:|---:|---:|
| 512 | 0 | 0.324958 | 0.353092 | 0.920× |
| 512 | 1 | 0.321434 | 0.354441 | 0.907× |
| 1023 | 0 | 0.750071 | 0.687855 | 1.090× |
| 1023 | 1 | 0.704461 | 0.683996 | 1.030× |
| 1024 | 0 | 0.750285 | 0.688147 | 1.090× |
| 1024 | 1 | 0.714470 | 0.681933 | 1.048× |
| 1025 | 0 | 1.209786 | 1.150498 | 1.052× |
| 1025 | 1 | 0.710938 | 0.741981 | 0.958× |
| 2048 | 0 | 2.754628 | 2.713191 | 1.015× |
| 2048 | 1 | 2.237320 | 2.258958 | 0.990× |
| 4096 | 0 | 10.858292 | 10.782345 | 1.007× |
| 4096 | 1 | 7.204898 | 7.021944 | 1.026× |

## 结论

不采纳 large tile。它在 1023/1024 non-causal 有真实收益，但小序列稳定退化，1025 causal 也退化；2048 基本中性。方向不一致说明主要受 CTA wave、shared-memory occupancy 和 causal 工作分布共同影响，而不是简单“更大 tile 更好”。固定 `32×32` 继续作为稳健默认。

## 边界

- kernel-level microbenchmark；输入为零初始化，无数据分支依赖，主要用于时延/occupancy 比较。
- 未测 end-to-end 训练/推理收益。
- baseline 其他 head_dim 数据也保留在 raw CSV，可用于控制实验外 drift。

原始文件在 `data/`：benchmark 源码、baseline/large 各 3 轮 CSV。
