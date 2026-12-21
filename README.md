# cuflash

cuflash 是一个从零实现的 CUDA FlashAttention 项目。它覆盖标量 kernel、WMMA Tensor Core 前向、FlashDecoding/Split-KV 和完整反向传播，目标是把这个算法的实现细节、数值验证和性能分析讲清楚。

项目状态：**stable**（当前版本 `0.6.0`）。后续主要修正确性问题和文档，不再快速扩展功能。

## 已实现

- FlashAttention 前向和反向，支持 FP32、FP16、BF16 与 causal mask
- FP16/BF16 WMMA Tensor Core 前向（`m16n16k16`，FP32 accumulate），并提供标量回退路径
- tiling + online softmax + FA2 延迟归一化，辅助内存为 O(N)，不物化完整注意力矩阵
- decode 场景的 FlashDecoding / Split-KV 两阶段实现
- C++ API 和 C ABI，可通过 `ctypes` 从 Python 调用
- 单元测试、集成测试、PyTorch SDPA 对照、Google Benchmark 和 Roofline 分析

源码可按 sm_70 到 sm_90 配置构建；BF16 Tensor Core 路径需要 sm_80 及以上。仓库当前的主要性能实测硬件是 RTX 3060 Laptop（sm_86）和 RTX 4090（sm_89）。2026-12-22 又在 RTX 5070 Ti（sm_120）/ CUDA 13.3 上用 native sm_120 Release build 通过 72/72 CTest（含 PyTorch forward/backward 对照，[证据](docs/performance/results/2026-12-22-rtx5070ti-sm120/report.md)）；该 lane 只作为 Blackwell consumer 兼容性证据，不作为性能结论。

## 快速开始

要求：NVIDIA GPU（compute capability 7.0+）、CUDA 11.8+、CMake 3.18+、支持 C++17 的编译器。

```bash
git clone https://github.com/holtwood-systems/cuflash.git
cd cuflash

cmake --preset release
cmake --build --preset release
ctest --preset release --output-on-failure
```

运行 benchmark：

```bash
./build/release/cuflash_bench
```

也可以用 Docker 做快速验证：

```bash
docker build -t cuflash .
docker run --gpus all -it cuflash
```

## 使用示例

CMake install/export/package-config 与 package smoke 消费验证是本仓有意的库工程能力展示，面向下游 `find_package(cuflash)` 消费场景。

- C++ 示例：[`examples/basic_usage.cu`](examples/basic_usage.cu)
- Python ctypes 示例：[`examples/python_binding.py`](examples/python_binding.py)
- 公共 API：[`include/cuflash/flash_attention.h`](include/cuflash/flash_attention.h)

## 性能口径

FlashAttention 的实际收益取决于 GPU、CUDA 版本、dtype、shape 和 causal 模式。仓库里的 kernel 计时使用 CUDA Event，带宽指标是按数据移动模型估算的 logical HBM，不等同于 ncu 实测物理带宽。

两份有代表性的结果：

- [`2026-11-06-rtx4090`](docs/performance/results/2026-11-06-rtx4090/report.md)：RTX 4090 / CUDA 12.8 / commit `6c4f310`，串行 ctest 71/71（PyTorch 对照按 skip 语义跳过），保留 forward、backward、decode 的原始 Google Benchmark JSON。
- [`compute_D` warp-row 优化](docs/performance/results/2026-11-29-rtx4090-compute-d-warp/report.md)：隔离 kernel 加速 2.34×–3.11×，但端到端 backward 没有明显改善，报告按实际边界记录，没有把它写成整体收益。

这些数字说明实现内部的优化差异，不代表生产库性能。完整口径、限制和复现方式见 [`docs/performance/benchmarks.md`](docs/performance/benchmarks.md)。

## 实现结构

```text
include/cuflash/       # 公共 API
src/api/               # 参数校验、dtype 分派和 launch 配置
src/forward/           # 前向 kernel，包括 WMMA 与 FlashDecoding
src/backward/          # 反向 kernel
src/kernels/           # online softmax 等内部组件
tests/                 # 单元、集成和包冒烟测试
benchmarks/            # Google Benchmark
docs/                  # 算法、设计、性能和故障排除文档
```

推荐阅读：

- [算法说明](docs/algorithm.md)
- [kernel 深潜](docs/design/kernel-deep-dive.md)
- [FlashDecoding 设计](docs/design/flash-decoding.md)
- [Roofline 分析](docs/performance/roofline-analysis.md)

## 项目边界

cuflash 是学习型的独立 kernel 库，不试图替代 PyTorch SDPA、FlashAttention-2 或 CUTLASS 的生产实现。它也不负责完整模型加载、采样和 token 生成；这些内容在 [tiny-llm](https://github.com/holtwood-systems/tiny-llm) 中。

如果需要 Triton 参考实现，看 [trifuse](https://github.com/holtwood-systems/trifuse)。

## License

[MIT](LICENSE)
