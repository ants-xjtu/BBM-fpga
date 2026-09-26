# FPGA 项目组织说明

采用 YAML 参数配置、Bender 源码管理、Makefile 统一入口和 Vivado Tcl 构建。板卡与模块名按实际项目替换；无实际内容的目录不创建。

## 1. 目录结构

```text
project/
├── README.md
├── Makefile
├── Bender.yml                       # HDL 源码、依赖和条件分组
├── Bender.lock                      # 锁定解析后的依赖版本
├── .gitignore
│
├── config/
│   ├── default.yaml
│   └── profiles/                    # 可选：默认配置的差量覆盖
│       └── debug.yaml
│
├── rtl/
│   ├── core/
│   │   ├── buffer/
│   │   ├── queue/
│   │   ├── memory/
│   │   └── design_top.sv
│   └── common/
│       ├── fifo.sv
│       └── arbiter.sv
│
├── fpga/
│   ├── common/
│   │   ├── build/
│   │   │   └── build.tcl
│   │   ├── ip/                      # hbm.tcl、cmac.tcl 等
│   │   └── rtl/                     # XPM wrapper、厂商 IP 适配器等
│   └── boards/
│       └── au50/
│           ├── board.yaml
│           ├── rtl/
│           │   ├── fpga_top.sv
│           │   └── clock_reset.sv
│           └── constraints/
│               ├── pins.xdc
│               ├── timing.xdc
│               └── placement.xdc    # 按需添加
│
├── tb/                              # 先平铺，不分 unit/system
│   ├── tb_buffer_manager.sv
│   ├── test_buffer_manager.py
│   ├── tb_design_top.sv
│   └── test_design_top.py
│
├── sim/
│   ├── run.py
│   ├── tests.yaml
│   └── xsim/
│       ├── run.tcl
│       └── waves/                   # 可选：*.wcfg 显示布局
│
├── scripts/
│   ├── config/
│   │   └── gen_config.py
│   ├── analysis/                    # 报告解析、结果绘图
│   └── experiment/                  # 可选：实验运行、数据采集
│
├── docs/                            # 可选
├── sw/                              # 可选：主机侧控制软件
├── third_party/                     # 可选：外部源码
│
└── build/                           # 生成结果，不提交 Git
    ├── au50/
    │   └── default/                 # 按构建变体隔离
    │       ├── generated/
    │       │   ├── config.svh
    │       │   ├── config.tcl
    │       │   ├── sources.tcl          # Bender 生成的 HDL 导入脚本
    │       │   └── resolved.yaml
    │       ├── vivado/
    │       ├── ip/
    │       ├── checkpoints/
    │       ├── reports/
    │       ├── logs/
    │       └── bitstream/
    └── sim/                         # 按测试、后端和配置隔离
```

## 2. 各目录职责

| 路径 | 主要职责 |
|---|---|
| 根目录 | `Makefile` 提供统一入口；`Bender.yml` 管理 HDL 源码与依赖，`Bender.lock` 锁定版本；`README.md` 说明环境和用法。 |
| `config/` | 保存人工维护的设计参数；`profiles/` 只覆盖需要变化的值。不再另设 HDL 源码清单。 |
| `rtl/core/` | 核心设计，按实际子系统划分。顶层保留参数接口，不直接依赖 YAML 或板卡配置。 |
| `rtl/common/` | 自有、平台无关的通用 RTL，例如 FIFO、仲裁器、skid buffer。 |
| `fpga/common/build/` | Vivado 工程创建、综合、实现及报告流程。先保留一个 `build.tcl`，变长后再拆分。 |
| `fpga/common/ip/` | 参数化的 IP 创建 Tcl。维护配置映射与创建逻辑，不重复保存各构建的参数值。 |
| `fpga/common/rtl/` | 依赖 FPGA/厂商资源，但可跨板复用的 RTL，例如 XPM 封装、厂商 IP 接口适配。 |
| `fpga/boards/<board>/` | `board.yaml` 保存器件、板卡能力、顶层名和约束路径；板级 HDL 清单归 Bender；`rtl/` 完成板级连接；`constraints/` 保存引脚、时序和布局约束。 |
| `tb/` | SV testbench、Cocotb 测试及必要模型。`tb_xxx.sv` 可在 Vivado 中仿真看波形；`test_xxx.py` 进行 Python 自动验证。 |
| `sim/` | 选择测试、编译与启动仿真器。`tests.yaml` 指定测试顶层、Bender 标签、Python 测试模块和后端；`xsim/` 保存 XSim 流程与波形布局。 |
| `scripts/` | 配置生成、报告分析和实验编排。不再另设 `tools/`；属于 FPGA 或仿真的流程仍留在对应目录。 |
| `sw/` | 运行中的 FPGA 所需的驱动、寄存器访问、设备配置及统计读取软件。 |
| `third_party/` | 可选的本地保留外部源码及来源记录；由 Bender 拉取的依赖不再重复复制。Vivado 自带 IP 不放这里。 |
| `docs/` | README 容纳不下的架构、构建和验证说明。 |
| `build/` | 生成配置、Vivado 工程、IP 输出、DCP、报告、日志、bitstream 和仿真结果。 |

**RTL 归属按依赖判断：** 平台无关逻辑放 `rtl/`；厂商相关且跨板复用的实现放 `fpga/common/rtl/`；具体板卡的端口、时钟和连接放 `boards/<board>/rtl/`。不预建 `pkg/`、`interfaces/` 等目录。

## 3. 配置与参数传递

所有高层配置使用 YAML；RTL、XDC 和实现流程 Tcl 保留原生格式。

| 配置文件 | 内容 |
|---|---|
| `config/default.yaml` | 默认硬件参数，例如队列数、缓存深度、IP 功能开关。 |
| `config/profiles/*.yaml` | 可选构建变体，例如只修改缓存深度或开启 ILA。 |
| `fpga/boards/<board>/board.yaml` | 板卡固有属性，例如器件型号、是否具有 HBM、顶层和约束路径。 |
| `sim/tests.yaml` | 测试任务、仿真顶层、Bender 标签、Python 测试模块和后端；不复制硬件参数或 HDL 文件清单。 |

生成器负责合并、校验和派生参数。建议 profile 对字典递归覆盖，对标量与列表整体替换；合并逻辑由项目实现。

```text
默认 YAML + 可选 profile + board.yaml
                   ↓
        scripts/config/gen_config.py
                   ↓
     ┌─────────────┼──────────────┐
     ↓             ↓              ↓
 config.svh    config.tcl    resolved.yaml
     ↓             ↓              ↓
 FPGA wrapper  IP 创建 Tcl    本次有效配置记录
     ↓             ↓
核心模块参数    Vivado IP 配置
```

`config.svh` 由板卡 wrapper 或 SV testbench 引用，再通过 `.PARAM(value)` 传给核心模块；核心模块继续向下传参。Cocotb 直接测试 DUT 时，由仿真入口从同一配置传入展开参数。[1]

**只自动生成参数，不生成整套 IP 创建逻辑。** `hbm.tcl` 等作为源码维护，将生成参数映射到实际 IP 属性。生成文件不得手改；IP 开关必须同步控制创建、RTL 实例和相关约束。

## 4. Bender 源码管理

**参数值由 `config/*.yaml` 管，HDL 源码和依赖由根目录的 `Bender.yml` 管。** `Bender.yml` 本身也是 YAML，不再同时维护 `sources.yaml` 或 Makefile 中的另一份 HDL 清单。[4]

| 文件 | 职责 |
|---|---|
| `Bender.yml` | 声明 HDL 文件、编译顺序、静态 include 路径、宏、外部依赖及条件分组。 |
| `Bender.lock` | 保存解析后的依赖版本，提交 Git；依赖变更时更新，不在每次构建时重新选版本。 |
| `Bender.local` | 可选的本地依赖覆盖，不提交 Git。 |

分组示例（仅展示结构，实际文件及依赖需补齐）：

```yaml
package:
  name: fpga_project

sources:
  - rtl/common/fifo.sv
  - rtl/common/arbiter.sv
  - rtl/core/design_top.sv

  - target: fpga
    files:
      - fpga/common/rtl/xpm_ram_wrapper.sv

  - target: all(fpga, au50)
    files:
      - fpga/boards/au50/rtl/clock_reset.sv
      - fpga/boards/au50/rtl/fpga_top.sv

  - target: all(simulation, tb_design_top)
    files:
      - tb/tb_design_top.sv
```

`target` 是文件筛选条件，不是执行综合或仿真的命令；板卡和测试标签由构建入口传入。`vivado` 格式自动启用 `fpga`、`xilinx`、`synthesis`、`vivado`，因此额外指定 `au50` 即可选中板级文件。[5]

在仓库根目录生成 Vivado HDL 清单：

```bash
# 使用已提交的 lockfile；首次建立/有意更新依赖时才运行 bender update
bender checkout
GEN_DIR=build/au50/default/generated
mkdir -p "$GEN_DIR"
bender script vivado -t au50 > "$GEN_DIR/sources.tcl"
```

`build.tcl` 创建或打开工程后加载 `sources.tcl`；`sim/run.py` 同样通过 Bender 选择 HDL，再启动对应仿真器。Bender 生成工具输入，不替代 IP 创建、综合和布局布线流程。[6]

**衔接约定：**
- 本次生成的 `config.svh` 路径由构建/仿真入口追加到 include 路径，不在 `Bender.yml` 写死某个构建目录；头文件不作为独立模块编译。
- XDC 清单保留在板卡 YAML，IP 创建逻辑保留在 `fpga/common/ip/`；Python 测试由 `sim/tests.yaml` 选择，不混入 HDL 清单。
- HDL 功能标签从有效配置派生；不要在 Bender 中另写一份 HBM 开关或硬件参数。

## 5. 构建与仿真

以下为建议实现的 Make 接口，并非目录建好后自动具备的命令。

```bash
make project BOARD=au50              # 创建可打开的 Vivado 工程
make synth BOARD=au50                # 到综合阶段
make impl BOARD=au50                 # 到实现阶段
make bitstream BOARD=au50            # 生成 bitstream
make bitstream BOARD=au50 PROFILE=debug

make wave TEST=buffer_manager        # SV testbench + XSim 波形调试
make sim TEST=buffer_manager SIM=verilator  # Cocotb 自动测试
make clean                          # 清理构建输出
```

**FPGA 流程：** Make → 生成配置 → Bender 解析依赖并生成 `sources.tcl` → `build.tcl` 创建/打开工程、设置器件 → 创建 IP、加载 HDL 清单与 XDC → 准备 IP 输出及所需综合运行 → 顶层综合 → 布局布线 → 检查时序/DRC → 报告与 bitstream。建议采用脚本驱动的 Project Mode，便于打开 GUI 调试。[2][6]

**验证流程：** Make → 同一套配置解析 → 按 `tests.yaml` 的标签调用 Bender 选择 HDL → `sim/` 传入参数并启动 SV 或 Cocotb 测试 → 结果写入 `build/sim/`。Cocotb 使用已验证的兼容后端，不默认与 XSim 绑定。[3][6]

SV TB 也可以自动判错，Cocotb 测试也可以输出波形。两者共用 HDL 装配层时，不要同时驱动同一个时钟、复位或输入。

## 6. 维护规则

- **HDL 清单只归 Bender 管。** 综合、板卡和 TB 按标签选择；Makefile、板卡 YAML、测试 YAML 不复制 HDL 文件列表。
- **输入变化必须检查下游结果。** 配置、Bender 清单/锁文件、依赖、生成器、RTL、IP Tcl、XDC 变化时检查对应输出，不能仅凭旧 DCP 存在就复用。
- **不同构建隔离输出。** 使用 `build/<board>/<variant>/`；同一目录不并发写入，仿真也按测试与配置隔离。
- **源码与生成物分开。** 提交 RTL、TB、YAML、Tcl、XDC、`Bender.yml` 和 `Bender.lock`；忽略 `build/`、Bender 默认缓存 `.bender/` 和本机 `Bender.local`。
- **保留可追踪记录。** 记录有效配置、Git 提交、工具/IP 版本、测试种子及结果。重要实验数据和发布产物单独归档，不由 `make clean` 删除。

[1]: https://docs.amd.com/r/en-US/ug901-vivado-synthesis/Verilog-Parameters
[2]: https://docs.amd.com/r/en-US/ug949-vivado-design-methodology/Using-Project-Mode-vs.-Non-Project-Mode
[3]: https://docs.cocotb.org/en/stable/simulator_support.html

[4]: https://github.com/pulp-platform/bender
[5]: https://pulp-platform.github.io/bender/targets.html
[6]: https://pulp-platform.github.io/bender/workflow/scripts.html
