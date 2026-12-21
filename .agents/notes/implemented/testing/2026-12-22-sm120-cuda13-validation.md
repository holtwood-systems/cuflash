# Agent Note: sm_120 / CUDA 13 兼容性验证入册

Status: implemented

## Problem

仓库既有公开实测主要停留在 RTX 3060/4090 与 CUDA 12.x，而当前开发机已是
RTX 5070 Ti（sm_120）+ CUDA 13.3。若只在本机临时验证而不归档，公开展示仍缺少
Blackwell/CUDA 13 的可审计兼容性证据。与此同时，构建文档把默认架构描述成
“所有架构”，但 CMake 实际 fallback 是 `80;86`，`all-architectures` 也只是
Volta-through-Hopper 的历史矩阵；这个表述会误导用户和评审。另一个同域问题是
根 `.gitignore` 的 `*.log` 会静默排除结果目录中的原始日志，使报告引用看似存在、
实际未入库的 evidence 文件。

## Decision

用 native `-DCMAKE_CUDA_ARCHITECTURES=120` 在 RTX 5070 Ti / CUDA 13.3 上执行一条
Release correctness/compatibility lane，并把 configure、CTest、PyTorch 对照和
`cuobjdump` cubin 证据归档到
[2026-12-22-rtx5070ti-sm120](../../../../docs/performance/results/2026-12-22-rtx5070ti-sm120/report.md)。
公开文档只把该结果写成 sm_120 consumer Blackwell 的兼容性证据，并同步修正
“默认构建支持所有架构”的错误表述；不改变默认 `80;86` fallback，也不修改
`all-architectures` preset 的架构列表。`.gitignore` 只为
`docs/performance/results/**/*.log` 增加窄例外，让正式结果包中的日志按普通文件入库；
其他 transient log 仍保持忽略。

## Alternatives considered

- **直接宣称支持 Blackwell / CUDA 13** — 展示效果最强；但当前只验证了
  sm_120 consumer GPU 和 CUDA 13.3 一条组合，不能外推 sm_100/sm_121 或所有
  CUDA 13 minor 版本，否决。
- **把 sm_120 加入默认或 `all-architectures`** — 可以让新机器开箱即编译 native
  cubin；但 sm_120 不能被 CUDA 11.8/12.x 编译，静态 preset 无法同时服务最低
  支持版本和最新架构，还会扩大旧机器编译矩阵，否决。
- **顺手做 Blackwell benchmark 并公开性能数字** — 对展示更有吸引力；但本 lane
  没有 benchmark repetitions、基线对照或 profiler 产物，性能结论不符合仓库既有
  证据门槛，否决。
- **只在本地跑完测试，不写公开证据** — 改动最小；但评审无法审计，文档中的
  架构错误也会继续存在，否决。
- **逐个 `git add -f` 本次三份日志，不改 `.gitignore`** — 本次最省事；但下一
  份结果包会重复同一陷阱，而且已跟踪状态依赖人工记忆，不如把“正式结果目录例外”
  显式编码，否决。
- **完全移除 `*.log` 忽略规则** — 可以一劳永逸避免漏入库；但会把构建、调试和
  临时运行日志全部暴露给 git status，噪声过大，否决。

## Consequences

- **收益**：公开仓库获得一条可复查的 native sm_120 / CUDA 13.3 correctness
  lane，且包含实际执行的 PyTorch forward/backward 对照；构建文档不再把默认
  `80;86` 误写成“所有架构”。证据边界明确，不把兼容性包装成性能结论。正式
  结果目录中的 raw log 不再被通用忽略规则静默吞掉。
- **代价与已知上限**：结果目录增加少量日志；lane 只覆盖单一 GPU、单一 CUDA
  minor 版本和当前 commit，不能替代 CUDA 11.8–12.x、其他 Blackwell 变体或性能
  复验。`all-architectures` 名称仍偏宽，只能靠文档说明其 Volta-through-Hopper
  边界；彻底改名会破坏既有用户命令。`docs/performance/results/` 下的日志此后需要
  按证据标准人工策展，不能把大型或含敏感路径的调试日志随意放入该目录。

## Verification

在 commit `86e2691`、工作区干净时执行：

```bash
cmake -S . -B /tmp/cuflash-sm120-verify -G Ninja \
  -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTS=ON \
  -DCMAKE_CUDA_ARCHITECTURES=120
cmake --build /tmp/cuflash-sm120-verify -- -j2
ctest --test-dir /tmp/cuflash-sm120-verify --output-on-failure
```

结果为 72/72 passed；`cuobjdump --list-elf libcuflash.so` 只列出
`libcuflash.1.sm_120.cubin`。单独复跑的 PyTorch comparison 为 9/9 passed，
不是 skip。日志已归档在上述结果目录（仅去除 CMake 状态行末尾无意义空格）。
文档与笔记落地后，`npm run verify-notes`（16 篇）、`git diff --cached --check`
与 `cd docs && npm ci && npm run docs:build` 均通过；docs build 只有既有的大 chunk
提示与 npm 低风险 audit 提示，无新增 dead link 失败。`.gitignore` 例外生效后，
`git status` 能直接看到三份结果日志，且不再需要用 `-f` 强制加入。
