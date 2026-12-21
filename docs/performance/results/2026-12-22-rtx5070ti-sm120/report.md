# 2026-12-22 RTX 5070 Ti / sm_120 / CUDA 13.3 兼容性验证

## Provenance

| 项 | 值 |
|---|---|
| GPU | NVIDIA GeForce RTX 5070 Ti（compute capability 12.0），驱动 616.56 |
| CUDA Toolkit | 13.3（nvcc 13.3.73） |
| 编译器 | GCC 13.3.0 |
| 源码状态 | commit `86e2691`，构建时工作区干净 |
| 构建目录 | `/tmp/cuflash-sm120-verify`（临时目录；关键日志已随本报告归档） |
| 架构参数 | `-DCMAKE_CUDA_ARCHITECTURES=120` |
| 构建类型 | Release，`BUILD_TESTS=ON` |

## 命令

```bash
cmake -S . -B /tmp/cuflash-sm120-verify -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_TESTS=ON \
  -DCMAKE_CUDA_ARCHITECTURES=120
cmake --build /tmp/cuflash-sm120-verify -- -j2
ctest --test-dir /tmp/cuflash-sm120-verify --output-on-failure
```

## 结果

- `cuobjdump --list-elf libcuflash.so` 只列出 `libcuflash.1.sm_120.cubin`，确认不是依赖 PTX JIT 的偶然运行。
- CTest：**72/72 passed**，总耗时 13.38 s。
- PyTorch 对照测试实际执行而非跳过：9 个子项全部通过，覆盖 FP32/FP16/BF16 的 forward、backward、causal 与多个 shape；最大误差示例包括 FP32 forward `1.91e-06`、FP16 backward dV `4.86e-04`、BF16 backward dK `3.43e-03`。

## 边界

- 这是一条 **correctness/compatibility lane**，不是性能报告；没有 benchmark repetitions、ncu/nsys 或跨 GPU 对照，不能据此宣称 Blackwell 性能收益。
- 只验证 RTX 5070 Ti 的 sm_120 consumer Blackwell，不外推 sm_100/sm_103/sm_121 或数据中心 Blackwell。
- 只验证 CUDA 13.3 一条工具链；CUDA 11.8–12.x 的既有支持口径不因本报告改变。
- 本报告不修改默认架构列表，也不把 sm_120 加入 `all-architectures` preset；后者仍是 Volta-through-Hopper 的历史兼容矩阵。

## 原始文件

- `configure.log`：CMake 配置与工具链识别。
- `ctest.log`：72 个 CTest 条目的完整输出。
- `pytorch-comparison.log`：PyTorch 对照测试输出。
- `cuobjdump-libcuflash.txt`：native sm_120 cubin 证据。
