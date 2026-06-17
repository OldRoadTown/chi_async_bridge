# 00 - Foundation Packages And Parameters

本篇只学习三个基础文件：

- `verilog/perseus_cb_pkg.sv`
- `verilog/perseus_cb_chi_pkg.sv`
- `verilog/perseus_cb_params.sv`

它们本身几乎没有寄存器和时序逻辑，但它们决定了后面所有模块的接口形状、FSM 编码、payload 位宽、FIFO 深度、参数传递方式。要达到可重构级理解，第一步不是看某个 always block，而是先知道“这些类型和宏约束了哪些硬件行为不能变”。

## 1. 模块定位

这三份文件是整个 bridge 的类型层和参数层。

```text
perseus_cb_pkg.sv
  非 CHI 的系统类型：
  power/idle/reset FSM state
  AXI-stream packet id
  timer/SRI address
  interrupt/debug/control payload struct

perseus_cb_chi_pkg.sv
  CHI 协议类型：
  CHI opcode
  CHI flit struct
  CB wrapper flit
  internal async flit

perseus_cb_params.sv
  参数宏层：
  FIFO depth formula
  module parameter declaration macro
  module parameter instance macro
  macro undef cleanup
```

后续 `perseus_cb_top.sv` 会直接 import 两个 package，并 include params，然后用 `$bits(...)` 和宏生成宽度，例如 [perseus_cb_top.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:408) 到 [perseus_cb_top.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:435)。

## 2. 解决什么问题

这三份文件解决四类问题。

第一，统一协议语义。

低功耗状态、timer register 地址、AXI-stream packet id、CHI opcode 都不能散落在模块里手写常数。否则任何一处编码错误都会变成协议级 bug。

第二，统一 packed payload。

CHI flit、AXI payload、SRI request/response 都定义成 `struct packed`。这让 RTL 可以用 `$bits(type)` 自动得到位宽，也能把复杂字段整体塞进 async FIFO。

第三，统一配置参数。

CPU side、SYS side、CHI channel、AXI channel、ATB channel 都有大量共同参数。如果每个实例手写参数，很容易 CPU/SYS 两端深度、宽度、double-pumped 配置不一致。

第四，统一 CDC buffer 深度。

异步桥不是只要一个 FIFO 就够了。写指针、读指针、反压、powerdown drain 都有 CDC 同步延迟，所以 FIFO 深度公式要和 `CPU_SYNC_LEVELS`、`SYS_SYNC_LEVELS` 绑定。

## 3. `perseus_cb_pkg.sv`

### 3.1 文件结构

`perseus_cb_pkg.sv` 是普通 SystemVerilog package，头部有 include guard：

```systemverilog
`ifndef PERSEUS_CB_PKG
`define PERSEUS_CB_PKG
package perseus_cb_pkg;
...
endpackage
`endif
```

设计意义：

- 防止同一个 package 在复杂 include/import 路径下重复定义。
- package 中的 enum/struct 可被多个模块 `import perseus_cb_pkg::*;` 共享。

### 3.2 debug/static/warm reset 小状态

位置：[perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:26)

| 类型 | 状态 | 用途 |
|---|---|---|
| `dbgrecov_fsm_t` | `IDLE`, `DBGRECOV_CORE`, `DBGRECOV_CMPX` | debug recovery 在 core 级和 complex 级之间切换 |
| `static_config_fsm_t` | `PRE_ENTRY`, `ENTRY`, `DONE` | static config 进入/完成状态 |
| `warmrst_fsm_t` | `IDLE`, `ASSERT`, `DEASSERT`, `SEQ_DONE` | warm reset sequence |

为什么这么设计：

- 这些状态机规模小，用 2 bit 足够。
- reset/debug/static config 都是控制平面状态，编码必须稳定，因为它们会影响 reset release、power accept、debug recovery。

重构约束：

- 可以重命名状态，但不能改变状态语义。
- 如果改编码，要检查所有 case、比较、debug reset override 是否依赖具体编码。

### 3.3 SYS core power state: `cpm_pstate_t`

位置：[perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:45)

```text
CPM_P_OFF      = 0000
CPM_P_EMUOFF   = 0001
CPM_P_FULLRET  = 0101
CPM_P_FUNCRET  = 0111
CPM_P_ON       = 1000
CPM_P_WARMRST  = 1001
CPM_P_DBGRECOV = 1010
```

这是 SYS side CPM 的外部/架构电源状态。后续 `perseus_cb_sys_cpm.sv` 会用这些值判断 power request 目标是否合法、当前 core 是否 ON/RET/OFF/debug。

设计要点：

- 它不是连续递增编码。
- 高位带有状态类别意味，例如 ON/WARMRST/DBGRECOV 都在 `1xxx` 范围，retention 在 `01xx` 范围，off/emuoff 在低编码。
- `cpm_fsm_t` 会把这个 4-bit pstate 拼上 4-bit substate。

重构约束：

- 不能随意把这些状态改成 0、1、2、3 连续编码，因为 `cpm_fsm_t` 用 `{CPM_P_*, 4'b...}` 把 pstate 嵌入高 4 bit。
- 任何基于 `cpm_fsm[7:4]` 提取当前 pstate 的逻辑都会受影响。

### 3.4 异步通路 powerdown FSM: `pwr_fsm_t`

位置：[perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:55)

| 状态 | 语义 | 后续主要使用 |
|---|---|---|
| `PWR_FSM_POR` | power-on/reset 初始状态 | `perseus_cb_async_tx_pwrdn.sv` |
| `PWR_FSM_RUN` | 正常运行，可收发 payload | `block_fifo_input_pwrdn=0` |
| `PWR_FSM_DEACTIVATE` | CHI link deactivate 阶段 | SYS CHI linkactive |
| `PWR_FSM_RESET_REQ` | 发起 FIFO pointer reset | 写端请求读端复位 |
| `PWR_FSM_RESET_ACK` | 等 reset ack 完成 | 等对端确认和指针归零 |
| `PWR_FSM_DONE` | reset 完成准备 accept | 进入低功耗前中间态 |
| `PWR_FSM_DENY` | FIFO/input 非空，拒绝低功耗 | `qdeny` |
| `PWR_FSM_ACCEPT` | 接受低功耗请求 | `qacceptn` 拉低 |

为什么在 package 里定义：

- powerdown 模板被 CHI、AXI-stream、ATB 复用。
- 统一状态定义后，每个通路 powerdown 文档都能用同一套语言。

结果：

- 后续看到 `state_q` 是 `pwr_fsm_t` 时，马上知道这是“关电前 drain + pointer reset + Q-channel accept/deny”状态机。

### 3.5 SYS CHI clock FSM: `sclk_fsm_t`

位置：[perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:66)

| 状态 | 语义 |
|---|---|
| `SCLK_STOPPED` | SYS clock Q-channel 已停 |
| `SCLK_RUN` | SYS clock 正常运行 |
| `SCLK_DEAC` | CHI link deactivate 中 |
| `SCLK_DENY` | 因有活动拒绝停钟 |

这个 FSM 和普通 `qch_slave` 不同。SYS CHI 停 clock 前需要 link deactivate，不能只看 `qactive`。所以 `perseus_cb_async_sys_pwrctl.sv` 在 `SYS_CHI=1` 时使用这个专门 FSM。

重构约束：

- `SCLK_DEAC` 不能被普通 stopped 逻辑吞掉，否则 CHI link 可能还没安全关闭就停钟。

### 3.6 CPM 主 FSM: `cpm_fsm_t`

位置：[perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:73)

`cpm_fsm_t` 是 8-bit，编码形式是：

```text
{4-bit architectural pstate, 4-bit transition substate}
```

例子：

```text
CPM_ON         = {CPM_P_ON,      4'b000}
CPM_ON2FUNCRET = {CPM_P_ON,      4'b001}
CPM_FUNCRET    = {CPM_P_FUNCRET, 4'b000}
CPM_OFF2ON     = {CPM_P_OFF,     4'b010}
```

为什么这样设计：

- FSM 同时保存“当前对外 pstate”和“内部过渡步骤”。
- 下游可以用高 4 bit 快速得到当前 coarse power state。
- case 语句仍能区分具体过渡路径，例如 ON->OFF 和 ON->FULLRET。

结果：

- `perseus_cb_sys_cpm.sv` 可以用 `cur_cpm_pstate = cpm_fsm[7:4]` 这类方式导出当前 power state。
- power accept/deny 条件可以同时看目标 request 和当前过渡状态。

重构约束：

- 不能把 `cpm_fsm_t` 改成任意 one-hot，除非同步重写所有从高位提取 pstate 的逻辑。
- 不能把 `CPM_WARMRST2DBGRECOV` 这类过渡状态误归入普通 warm reset 处理，因为 debug recovery 会覆盖 reset/idle 行为。

### 3.7 SYS complex one-hot pstate

位置：[perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:116)

`cpm_pstate_1hot_t` 定义：

```text
CMPX_SYS_OFF      bit0
CMPX_SYS_EMUOFF   bit1
CMPX_SYS_FULLRET  bit2
CMPX_SYS_FUNCRET  bit3
CMPX_SYS_ON       bit4
CMPX_SYS_DBGRECOV bit5
```

为什么用 one-hot：

- SYS complex 聚合多个 core 的状态时，one-hot 很容易 OR/reduce。
- 优先级判断清晰：debug recovery、ON、retention、off 可以按 bit 做组合逻辑。

结果：

- `perseus_cb_sys_cmpx.sv` 能把多个 `perseus_cb_sys_cpm` 的状态聚合成 complex 级 pstate。

### 3.8 CPU complex one-hot idle pstate

位置：[perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:133)

```text
CMPX_CPU_OFF
CMPX_CPU_EMU
CMPX_CPU_WFXRET
CMPX_CPU_WFX
CMPX_CPU_WFX_WARM
CMPX_CPU_RUN_NOCHI
CMPX_CPU_RUN
```

为什么 RUN 在最高 bit：

- CPU complex 聚合时，RUN 是最高优先级状态。
- 只要任意 core RUN，complex 不能整体进入 WFX/retention/off。
- RUN_NOCHI 比 WFX/OFF 更高，因为 CPU 仍在运行，只是不使用 CHI。

重构约束：

- 如果改变 one-hot bit 位置，必须同步修改所有优先级编码和 bit 检查。
- 不能把 `RUN_NOCHI` 当作 WFX，它对 CHI power/clock 策略不同。

### 3.9 CPU complex FSM: `cmpx_cpu_fsm_t`

位置：[perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:151)

状态名已经透露执行顺序：

```text
PWRUP_BRDG
PWRUP_SNPCON
WFX_BRDG
WFXRET_BRDG
PWRDN_FLUSH
PWRDN_SNPDISC
PWRDN_GRP1_GRP2
PWRDN_GRP3_GRP4
QEXIT...
CHI_OPEN / CHI_OFF
```

关键理解：

- CPU complex 低功耗不是单一步骤。
- 它按 bridge group 关闭 AXI-stream、timestamp/event、ATB、CHI。
- CHI 相关状态单独出现，因为 snoop connect/disconnect 和 link active 需要协议顺序。

后续读 `perseus_cb_cpu_cmpx.sv` 时，这个 enum 是主索引。

### 3.10 per-core idle pstate 与 idle FSM

位置：

- `idle_pstate_t`：[perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:183)
- `idle_fsm_t`：[perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:220)

`idle_pstate_t` 是对外/当前状态：

```text
OFF
EMU
WFI_CG
WFI_RET
WFE_CG
WFE_RET
RUN_NOCHI
RUN
```

`idle_fsm_t` 是内部过程：

```text
PWRUP_BRDG
RUN
WFI_CG_BRDG -> WFI_CG
WFI_RET_BRDG -> WFI_RET
WFE_CG_BRDG -> WFE_CG
CACHE_FLUSH
SNP_DISC
PWRDN
THREAD_MGMT
RUN_NOCHI_BRDG -> RUN_NOCHI
```

为什么分两套：

- `idle_pstate_t` 表示稳定状态，给 SYS CPM/complex 观察。
- `idle_fsm_t` 表示进入稳定状态前的具体操作步骤。

重构约束：

- 不能把 `*_BRDG` 过渡态直接删掉。它们通常用于让 bridge 先进入相应 power/clock/snoop 状态。
- `RUN_NOCHI` 不是普通 RUN，也不是 OFF。它允许 CPU 运行但 CHI 不参与。

### 3.11 WFX Q-channel state

位置：[perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:206)

`wfx_qstate_t` 描述 CPU WFI/WFE clock/power Q-channel：

```text
QSTOPPED
QRUN
QREQUEST
QEXIT
QRUN_NOACK
CLKSTOP
CLKRUN
LOGRESET
QCONTINUE
EMU_ENTRY
EMU_RESET
```

后续读 `perseus_cb_cpu_idle_ctl.sv` 时，看到 `wfx_qstate` 不要把它当作普通 idle state。它是专门管理 WFX Q-channel 交互、clock stop/run、logical reset 的子状态机。

### 3.12 Timer SRI address

位置：[perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:246)

`sri_addr_t` 是 16-bit enum，编码 Arm timer system register 地址，例如：

- `TIMER_CNTFRQ_EL0`
- `TIMER_CNTPCT_EL0`
- `TIMER_CNTVCT_EL0`
- `TIMER_CNTP_TVAL_EL0`
- `TIMER_CNTV_CTL_EL0`
- `TIMER_CNTVOFF_EL2`
- `TIMER_PWRCTLR_EL1`

为什么这些在 bridge package 中：

- Timer 位于 SYS/peripheral side。
- CPU 通过 AXI-stream 控制包发 SRI 请求。
- SYS side AXI-stream control 解包后，用这些地址驱动 `perseus_cb_timer.sv`。

重构约束：

- 地址编码必须保持与外部架构寄存器一致。
- 如果改动 `sri_addr_t` 位宽，`SRIADDR_W=$bits(sri_addr_t)` 和 `xpt_sri_req_t.sraddr` 都会变化，AXI-stream 多拍组包也要重算。

### 3.13 AXI-stream packet id

位置：[perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:278)

`xpt_pkt_type_id_t` 是 6-bit 控制包类型。关键 id：

| Packet | 用途 |
|---|---|
| `CB_SYSREG_R/W` | CPU bridge system register read/write |
| `L3_SYSREG_R/W` | L3 system register access |
| `STATIC_CFG` | static configuration |
| `GIC` | interrupt controller related |
| `IRQ` | 中断状态同步 |
| `PMUSNAPSHOT` | PMU snapshot 请求/响应 |
| `SB_CORE_FLUSH` | core flush |
| `APB_*` / `UB_*` | debug/APB/utility bus 类访问 |

为什么 packet id 是控制面核心：

- AXI-stream 在这个项目里不是大吞吐数据流，而是控制包流。
- CPU/SYS 两侧 control module 根据 `tid.pkt_id` 决定本地消费、转发、生成 response、drop 或 slverr。

重构约束：

- `PKTID_W=6` 依赖这个 enum 的宽度。
- `xpt_axi_tid_t` 和 `cpu_axi_tid_t` 都包含 `xpt_pkt_type_id_t`。
- 改 packet id 编码会直接影响 `perseus_cb_axistream_cpu_ctl.sv` 和 `perseus_cb_axistream_sys_ctl.sv` 的译码。

### 3.14 AXI-stream/SRI/ATB 位宽

位置：[perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:345)

| 参数 | 值 | 含义 |
|---|---:|---|
| `SRIDATA_W` | 64 | SRI 读写数据宽度 |
| `SRIADDR_W` | `$bits(sri_addr_t)` | SRI 地址宽度 |
| `TDATA_W` | 16 | AXI-stream 每拍数据宽度 |
| `TUSER_W` | 3 | AXI-stream user 宽度 |
| `PKTID_W` | 6 | packet id 宽度 |
| `XPT_PEID_W` | 3 | bridge/system packet PEID 宽度 |
| `CPU_PEID_W` | 1 | CPU-facing PEID 宽度 |
| `AXI_DATA_W` | 29 | `peid + pkt_id + tdata + tlast + tuser` |
| `ATB_TDATA_W` | 32 | ATB trace data |
| `ATB_BYTES_W` | 2 | ATB bytes |
| `ATB_ID_W` | 7 | ATB id |
| `ATB_DATA_W` | 42 | ATB FIFO payload width，含 1-bit marker |

`AXI_DATA_W = 3 + 6 + 16 + 1 + 3 = 29`。

`ATB_DATA_W = 32 + 2 + 7 + 1 = 42`。多出的 1 bit 是 ATB async path 中的 flush marker，不是 ATB 协议普通字段。

### 3.15 interrupt/debug payload struct

位置：[perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:372)

| 类型 | 字段 | 作用 |
|---|---|---|
| `xpt_irq_t` | `nvirq/nvfiq/nirq/nfiq` | SYS->CPU 中断状态，active-low |
| `xpt_irqen_t` | `dispblk/pdpstate/mpmmstate/mpmmen/eladisable/dbgen/spiden` | debug/MPMM/PDP/ELA 配置 |
| `tm_irq_t` | timer IRQ active-low 字段 | timer->AXI-stream->CPU |
| `cpu_irq_t` | CPU local IRQ active-low 字段 | CPU->AXI-stream->SYS |

为什么用 struct：

- 控制包 `tdata[15:0]` 内部字段要稳定。
- struct 让代码按名字赋值，减少位切片错误。

重构约束：

- packed struct 字段顺序会影响最终 bit layout。
- 如果改变字段顺序，需要同步检查 AXI-stream payload 打包/解包。

### 3.16 SRI request/response struct

位置：[perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:408)

```text
xpt_sri_req_t:
  srreq
  sraddr
  srdest
  srwdata[SRIDATA_W/TDATA_W]  // 64-bit data split into four 16-bit chunks
  srwrite

xpt_sri_resp_t:
  srrdata[SRIDATA_W/TDATA_W]
  srack
```

为什么 `srwdata/srrdata` 是数组：

- AXI-stream `TDATA_W=16`。
- SRI 数据是 64 bit。
- 所以一个 SRI 数据需要 4 个 16-bit beat 搬运。

结果：

- `perseus_cb_axistream_sys_ctl.sv` 里会用 one-hot transfer register 跟踪当前是地址拍、写数据第几拍、读响应第几拍。

### 3.17 CPU/SYS pstate struct

位置：[perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:425)

| 类型 | 字段 | 含义 |
|---|---|---|
| `cpu_pstate_t` | `cthread[1:0]`, `cstate` | CPU idle side state |
| `core_pstate_t` | `pthread[1:0]`, `pstate` | SYS CPM side power state |

为什么带 thread 字段：

- 一个 core 可能有多个 thread/PE。
- power/idle 请求需要表达“哪个 thread 参与/目标是什么”。

### 3.18 AXI payload struct

位置：[perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:435)

| 类型 | PEID 宽度 | 用途 |
|---|---:|---|
| `xpt_axi_tid_t` | `XPT_PEID_W=3` | bridge/system side |
| `cpu_axi_tid_t` | `CPU_PEID_W=1` | CPU-facing side |
| `xpt_axi_payld_t` | 3-bit PEID | async FIFO/control internal |
| `cpu_axi_payld_t` | 1-bit PEID | CPU port |

为什么有两套 PEID：

- CPU-facing interface 只需要较窄 PEID。
- Bridge/system side 需要更宽 PEID 容纳更多目标。
- CPU side 模块会在两者之间做 zero-extension 或截断。

重构约束：

- 修改 `CPU_PEID_W` 或 `XPT_PEID_W` 会影响 AXI-stream ID 打包、解包和 packet routing。

### 3.19 L3 config helper functions

位置：[perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:477)

三个函数：

- `l3_present_from_scfg`
- `l3_numsets_from_scfg`
- `l3_assoc_from_scfg`

它们用于从 static config 字段推导 L3 是否存在、set 数和 associativity。

为什么放在 package：

- 这是纯组合函数，没有状态。
- 多个模块可能要用同一套 static config 解释。

## 4. `perseus_cb_chi_pkg.sv`

### 4.1 文件结构

`perseus_cb_chi_pkg.sv` 只定义 CHI 相关内容：

- opcode enum
- response/data state enum
- CHI 全局宽度
- 标准 CHI flit struct
- CB wrapper flit struct
- internal flit struct

后续 CHI channel 模块靠 `PAYLD_T`、`OPCODE_T` 参数适配不同 flit。

### 4.2 CHI opcode enum

位置：

- request opcode：[perseus_cb_chi_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:26)
- snoop opcode：[perseus_cb_chi_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:101)
- data opcode：[perseus_cb_chi_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:126)
- response opcode：[perseus_cb_chi_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:139)

| 类型 | 宽度 | 通道 |
|---|---:|---|
| `chi_req_opcode_t` | 7 | TXREQ |
| `chi_snp_opcode_t` | 5 | RXSNP |
| `chi_dat_opcode_t` | 4 | TXDAT/RXDAT |
| `chi_rsp_opcode_t` | 5 | TXRSP/RXRSP |

为什么各自宽度不同：

- CHI 协议本身为不同 flit 类型定义不同 opcode 空间。
- 用不同 enum type 可以让模块参数 `OPCODE_T` 匹配通道，减少把 DAT opcode 当 RSP opcode 用的风险。

### 4.3 response/data state enum

位置：[perseus_cb_chi_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:159)

这里定义：

- `chi_rsp_resp_t`
- `chi_dat_snprespdata_resp_t`
- `chi_dat_compdata_resp_t`
- `chi_dat_writedata_resp_t`
- `chi_resperr_t`
- `chi_size_t`
- forward state/data pull/data source 相关类型

设计意义：

- CHI flit 字段不只是 opcode，还有 resp、resperr、size、datasource、fwdstate。
- 用 enum 表达可读性比裸 bit 强。

重构约束：

- 不要把这些字段统一改成 `logic [N:0]` 除非你准备牺牲类型检查和可读性。
- 字段宽度与 CHI flit layout 绑定。

### 4.4 CHI 全局宽度

位置：[perseus_cb_chi_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:250)

| 参数 | 值 | 含义 |
|---|---:|---|
| `MAX_PA_W` | 52 | 最大物理地址宽度 |
| `DATA_W` | 256 | CHI data width |
| `TXNID_W` | 12 | transaction ID 宽度 |
| `TGTID_W` | 11 | source/target node ID 宽度 |
| `LPID_W` | 5 | logical processor ID 宽度 |
| `CHI_PA_W` | 52 | 实际 CHI PA width |
| `CHI_DATA_W` | 256 | 实际 CHI data width |

为什么重要：

- TXDAT/RXDAT 的 `data`、`be`、`poison` 都从 `DATA_W` 推导。
- TXREQ/RXSNP 的地址从 `CHI_PA_W` 推导。
- 所有 flit `$bits(...)` 会随这些值变化。

重构约束：

- 修改 `DATA_W` 会级联影响 TXDAT/RXDAT flit width、FIFO width、top-level data bus。
- 修改 `CHI_PA_W` 会影响 TXREQ/RXSNP address field 和 `PA_W/CHI_ADDR_WIDTH` 相关逻辑。

### 4.5 union 字段的意义

位置：[perseus_cb_chi_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:266)

文件中多处使用 `union packed`，例如：

- `cf_chi_req_returnnid_t`
- `cf_chi_req_endian_t`
- `cf_chi_req_returntxnid_t`
- `cf_chi_rsp_fwdstate_t`
- `cf_chi_dat_fwdstate_t`
- `cf_chi_snp_fwdtxnid_t`

为什么用 union：

- CHI 某些 bit 在不同 opcode 下有不同含义。
- 物理位宽相同，但语义不同。
- union 让同一组 bit 可以用不同字段名解释。

例子：

`cf_chi_dat_fwdstate_t` 同一字段可以解释为：

- forward state
- data pull
- data source

重构约束：

- union packed 的所有成员必须同宽或由工具按 packed union 规则处理。
- 不能随便添加更宽成员，否则会改变 flit layout。
- 后续模块如果根据 opcode 解释 union 字段，必须保持语义一致。

### 4.6 标准 CHI flit struct

位置：

- `chi_txreq_flit_t`：[perseus_cb_chi_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:360)
- `chi_txrsp_flit_t`：[perseus_cb_chi_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:386)
- `chi_txdat_flit_t`：[perseus_cb_chi_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:402)
- `chi_rxsnp_flit_t`：[perseus_cb_chi_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:425)
- `chi_rxrsp_flit_t`：[perseus_cb_chi_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:440)
- `chi_rxdat_flit_t`：[perseus_cb_chi_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:456)

通道含义：

| Flit | 方向语义 | 主要字段 |
|---|---|---|
| TXREQ | CPU/Requester 发请求 | addr, size, opcode, txnid, srcid, tgtid |
| TXRSP | CPU/Requester 发响应 | opcode, resp, resperr, txnid, dbid |
| TXDAT | CPU/Requester 发数据 | data, be, poison, opcode, resp, dbid |
| RXSNP | SYS 发 snoop 到 CPU | addr, opcode, fwdnid, txnid |
| RXRSP | SYS 发响应到 CPU | opcode, resp, resperr, txnid |
| RXDAT | SYS 发数据到 CPU | data, be, poison, opcode, resp |

为什么字段顺序重要：

- `struct packed` 的字段顺序决定最终 bit layout。
- `$bits(chi_cb_txreq_flit_t)` 只告诉总宽度，不告诉语义；语义来自字段顺序。

重构约束：

- 不能随意调整字段顺序。
- 如果重构为更分层 struct，需要验证 packed layout bit-for-bit 等价。

### 4.7 `is_fwd_snp` helper

位置：[perseus_cb_chi_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:480)

```systemverilog
function automatic logic is_fwd_snp(chi_snp_opcode_t snp_op);
  return snp_op[4];
endfunction
```

设计意义：

- CHI snoop opcode 的 bit4 用于区分 forwarded snoop。
- 用函数封装，后续逻辑不用散落 `opcode[4]`。

重构约束：

- 如果 CHI opcode enum 或协议版本改变，统一改这个函数更安全。

### 4.8 CB wrapper flit

位置：[perseus_cb_chi_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:485)

| 类型 | 包装内容 |
|---|---|
| `chi_cb_txreq_flit_t` | `srcattr`, `pbha`, `std_flit` |
| `chi_cb_txrsp_flit_t` | `std_flit` |
| `chi_cb_txdat_flit_t` | `attr`, `std_flit` |
| `chi_cb_rxsnp_flit_t` | `pbha`, `std_flit` |
| `chi_cb_rxrsp_flit_t` | `std_flit` |
| `chi_cb_rxdat_flit_t` | `std_flit` |

为什么有 wrapper：

- CPU bridge 需要在标准 CHI flit 外补充 CB/implementation-specific sideband。
- 对 TXREQ，补充 `srcattr` 和 `pbha`。
- 对 TXDAT，补充 data reserved/attribute。
- 对 RXSNP，补充 `pbha`。

结果：

- 外部 CHI flit 和 bridge 内部携带的扩展信息分层清楚。

### 4.9 internal flit

位置：[perseus_cb_chi_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:514)

internal flit 与 CB wrapper 大体对应，但字段名从 `std_flit` 变成 `int_flit`。另外：

- `chi_cb_int_rxrsp_flit_t` 多了 `flitv`
- `chi_cb_int_rxdat_flit_t` 多了 `flitv`

为什么 RXRSP/RXDAT internal 多 `flitv`：

- 在 double-pumped 或 replicated response 场景下，SYS->CPU 的内部 FIFO payload 可能需要携带每个 lane 是否有效。
- `flitv` 作为 payload 的一部分跨 FIFO，而不是只靠 FIFO entry valid。

重构约束：

- 不要把 internal flit 和 external wrapper 混用。
- `*_INT_FLIT_WIDTH` 与 `*_CPU_FLIT_WIDTH` 可能不同，尤其 RXRSP/RXDAT。

## 5. `perseus_cb_params.sv`

### 5.1 文件结构与 include/undef 模式

`perseus_cb_params.sv` 不是 package，而是一组 preprocessor macros。

文件开头：

```systemverilog
`ifndef PERSEUS_CB_UNDEFINE
  define macros
`else
  undef macros
`endif
```

后续很多模块底部会这样清理：

```systemverilog
`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
```

为什么这样做：

- 参数声明宏很长，不能全局永久污染编译环境。
- 每个模块 include 后得到需要的宏，模块结束再 undef，降低宏重名风险。

重构约束：

- 如果把宏改成 package localparam，需要同步修改所有 `` `PERSEUS_CB_* `` 使用点。
- 如果删除 undef 机制，可能造成后续文件宏重复定义或错误复用。

### 5.2 FIFO 深度公式

位置：[perseus_cb_params.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:23)

| FIFO | 深度公式 | 默认 sync=2/2 时 |
|---|---|---:|
| TXREQ | `2+CPU_SYNC_LEVELS+SYS_SYNC_LEVELS` | 6 |
| TXRSP | `2+CPU_SYNC_LEVELS+SYS_SYNC_LEVELS` | 6 |
| TXDAT | `2+CPU_SYNC_LEVELS+SYS_SYNC_LEVELS` | 6 |
| RXSNP | `1+CPU_SYNC_LEVELS` | 3 |
| RXRSP | `2+CPU_SYNC_LEVELS+SYS_SYNC_LEVELS` | 6 |
| RXDAT | `2+CPU_SYNC_LEVELS+SYS_SYNC_LEVELS` | 6 |
| AXI-stream | `2+CPU_SYNC_LEVELS` | 4 |
| ATB | `2+CPU_SYNC_LEVELS+SYS_SYNC_LEVELS` | 6 |

为什么不是统一深度：

- TXREQ/TXRSP/TXDAT/RXRSP/RXDAT/ATB 需要吸收双向 pointer 同步和 backpressure 往返延迟。
- AXI-stream 控制流较简单，只按 CPU sync latency 配置默认深度。
- RXSNP 默认更浅，因为它的流控和方向性不同，公式只包含 CPU side sync。

硬件结果：

- async FIFO entry 数随同步级数增加。
- 同步级数越高，CDC 更安全但延迟更大，所以 FIFO 也要更深。

重构约束：

- 不能只改 `CPU_SYNC_LEVELS/SYS_SYNC_LEVELS` 而忘记 FIFO 深度，否则可能出现吞吐下降或关电 drain 判断过早。
- 如果改公式，要重新验证 full/empty、powerdown reset、CHI credit 往返。

### 5.3 ATB 固定宽度宏

位置：[perseus_cb_params.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:32)

```text
ATB_DATA_WIDTH  = 32
ATB_BYTES_WIDTH = 2
ATB_ID_WIDTH    = 7
ATB_FIFO_WIDTH  = 42
```

`42 = 32 + 2 + 7 + 1`。

多出的 1 bit 是 async ATB path 中用来标识 flush packet 的 marker。这个 marker 不是 ATB 标准字段，但它必须跟 trace payload 走同一个 FIFO，保证 flush 和 trace 顺序一致。

### 5.4 CPU/SYS 顶层参数声明宏

位置：

- SYS 参数声明：[perseus_cb_params.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:38)
- CPU 参数声明：[perseus_cb_params.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:86)

这些宏生成模块 parameter list，包含：

- topology：`CMPXABLE`, `NUM_CHI`, `NUM_CMPXCORES`, `NUM_CMPXPES`
- CHI flit width：CPU/CB/INT 三组 width
- mode：`DOUBLE_PUMPED`, `REPLICATED_RXRSP`, `ASYNC_BRIDGE`
- FIFO depth
- AXI/ATB payload width/depth
- address/data width
- low-power/timestamp options
- sync levels

为什么 CPU/SYS 两边都声明：

- CPU side 和 SYS side 都需要知道同一组桥接配置。
- 但 SYS side 多 CB-facing flit width 和 skid depth；CPU side 多 CPU max credits。

重构约束：

- CPU/SYS 参数必须成对一致，否则中间 FIFO data 总线宽度或 pointer 深度会不匹配。
- 顶层 `perseus_cb_top.sv` 是参数一致性的汇合点。

### 5.5 CHI channel 参数宏

位置：

- async TX channel declaration：[perseus_cb_params.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:190)
- async RX channel declaration：[perseus_cb_params.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:201)
- CPU CHI channel inst macros：[perseus_cb_params.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:423)
- SYS CHI channel inst macros：[perseus_cb_params.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:534)

关键参数：

| 参数 | 含义 |
|---|---|
| `PAYLD_T` | flit payload type |
| `OPCODE_T` | opcode enum type |
| `INPUT_WIDTH` | input side flit width |
| `OUTPUT_WIDTH` | output side flit width |
| `DEPTH` | async FIFO depth |
| `SKID_DEPTH` | input skid depth |
| `MAX_CREDITS` | output credit limit |
| `SYNC_LEVELS` | CDC synchronizer levels |
| `CPU_DOMAIN` | 当前实例是否在 CPU domain |
| `SYS_CHI` | 当前实例是否是 SYS CHI side |
| `DOUBLE_PUMPED` | 是否每周期双 lane |
| `DOUBLE_PUMPED_TX` | 输出侧是否面对 double-pumped writer |
| `WPTR_RCG` | 是否为 write pointer clock gate 做特殊处理 |

为什么宏区分 CPU/SYS 和 TX/RX：

- 同一个 CHI 通道，从 CPU 侧看是 TX，从 SYS 侧看是 RX。
- CPU side 和 SYS side 的 `INPUT_WIDTH/OUTPUT_WIDTH` 可能相反。
- RXRSP/RXDAT internal flit 可能携带 `flitv`，所以 INT width 和 CPU width 不一定相同。

重构约束：

- 不要只看通道名 TX/RX，要结合当前 domain 判断数据方向。
- 宽度必须跟 `chi_cb_*_flit_t` 和 `chi_cb_int_*_flit_t` 对齐。

### 5.6 async FIFO/channel 参数宏

位置：

- generic async RX/TX declaration：[perseus_cb_params.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:222)
- generic async RX/TX instance：[perseus_cb_params.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:662)

`PERSEUS_CB_ASYNC_TX_PARAM_INST` 和 `PERSEUS_CB_ASYNC_RX_PARAM_INST` 都把 `DOUBLE_PUMPED` 固定为 0。CHI 专用宏 `PERSEUS_CB_ASYNC_TX_CHI_PARAM_INST`、`PERSEUS_CB_ASYNC_RX_CHI_PARAM_INST` 才传递 `DOUBLE_PUMPED`。

设计意义：

- AXI/ATB 默认单 lane。
- CHI 才需要 double-pumped 配置。

重构约束：

- 如果想让 AXI/ATB 支持 double-pumped，不能只改 generic async FIFO，需要同步改 AXI/ATB adapter 的 valid/ready/payload 结构。

### 5.7 power control 参数宏

位置：

- CPU pwrctl declaration：[perseus_cb_params.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:265)
- SYS pwrctl declaration：[perseus_cb_params.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:269)
- TX powerdown declaration：[perseus_cb_params.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:308)
- RX powerdown declaration：[perseus_cb_params.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:315)

关键参数：

- `CHANNELS`：一次聚合几个 FIFO/channel 的 qactive、empty、reset。
- `SYS_CHI`：是否需要 CHI link active/deactivate 处理。
- `SYNC_CHI`：sync CHI 模式下的特殊处理。
- `CPU_DOMAIN`：选择 CPU CDC synchronizer 还是 SYS CDC synchronizer。

设计意义：

- powerdown 逻辑要跨很多通路复用。
- CHI 和非 CHI 的 low-power 收尾不同，靠 `SYS_CHI` 分支。

### 5.8 CPU/SYS 参数实例宏

位置：

- SYS instance macro：[perseus_cb_params.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:320)
- CPU instance macro：[perseus_cb_params.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:340)

这些宏用于顶层实例化 `perseus_cb_cpu` 和 `perseus_cb_sys` 时统一传参。

重点：

- FIFO depth 实例参数使用宏公式结果，而不是默认 6。
- `CPU_SYNC_LEVELS`、`SYS_SYNC_LEVELS` 被同时传给两侧。
- `PA_W`、`SPCNT_EN`、`SPCNT_WIDTH` 也统一传递。

结果：

- 顶层参数改变时，CPU/SYS 两侧同时跟着变。

重构约束：

- 如果绕开这些宏手动实例化，要保证 CPU/SYS 参数完全一致。

### 5.9 macro undef 清理区

位置：[perseus_cb_params.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:682)

从 684 行开始，所有前面 define 的宏都被逐个 `undef`。

为什么不是文件末尾自动 undef：

- 因为第一次 include 时需要 define。
- 只有调用方先定义 `PERSEUS_CB_UNDEFINE` 再 include，才进入 undef 分支。

重构约束：

- 新增宏时，要同时在 undef 分支补上。
- 否则宏可能泄漏到后续编译单元。

## 6. 类型到硬件的推导链

理解后续模块时，始终按这个链条走：

```text
package typedef/struct
  -> $bits(type)
  -> localparam WIDTH
  -> FIFO data bus width = WIDTH * DEPTH
  -> async_tx/async_rx payload width
  -> channel adapter flit packing/unpacking
```

以 CHI TXREQ 为例：

```text
chi_txreq_flit_t
  -> chi_cb_txreq_flit_t
  -> $bits(chi_cb_txreq_flit_t)
  -> TXREQ_CPU_FLIT_WIDTH
  -> cpu_sys_chi_txreq_fifo_data[TXREQ_FIFO_DEPTH*TXREQ_INT_FLIT_WIDTH-1:0]
  -> SYS side async rx
```

以 AXI-stream 为例：

```text
xpt_axi_payld_t
  -> AXI_DATA_W = 29
  -> AXI_STREAM_PAYLD_W
  -> AXI_STREAM_FIFO_DEPTH = 2 + CPU_SYNC_LEVELS
  -> cpu_sys_axistream_cs_fifo_data[AXI_STREAM_PAYLD_W*DEPTH-1:0]
```

以 ATB 为例：

```text
ATB data/bytes/id + flush marker
  -> ATB_DATA_W = 42
  -> PERSEUS_CB_ATB_FIFO_WIDTH
  -> PERSEUS_CB_ATB_FIFO_DEPTH
  -> async FIFO payload
```

## 7. 为什么这样设计

### 7.1 package 管语义，params 管实例化

package 用于类型和函数，宏用于参数声明和实例化模板。

好处：

- 类型可被 SystemVerilog type system 检查。
- 宏能解决“很多模块需要相同长参数列表”的机械问题。

代价：

- 宏不受类型检查，调试错误较难。
- 宏 include/undef 规则必须严格遵守。

### 7.2 packed struct 管 layout

好处：

- 字段有名字，读写更清楚。
- `$bits()` 自动推导宽度。
- 可以整体通过 FIFO 跨域。

代价：

- 字段顺序就是硬件 bit layout，重构时必须验证 bit 等价。

### 7.3 enum 管协议编码

好处：

- 避免 magic number。
- FSM 和 packet decoder 可读性更强。

代价：

- 某些 enum 编码承载设计假设，例如 `cpm_fsm_t` 高 4 bit 是 pstate。

### 7.4 FIFO 深度公式绑定同步级数

好处：

- 同步级数改变时，buffer 能跟着补偿 CDC latency。
- powerdown drain 和 pointer reset 更可靠。

代价：

- FIFO 面积随 sync levels 增长。

## 8. 可重构时不能破坏的行为

1. `cpm_fsm_t` 的高 4 bit 必须仍能表示 `cpm_pstate_t`，除非重写所有提取逻辑。
2. `xpt_pkt_type_id_t` 的编码必须与 AXI-stream control decoder 保持一致。
3. `sri_addr_t` 必须与 timer register decode 保持一致。
4. `xpt_sri_req_t.srwdata` 和 `xpt_sri_resp_t.srrdata` 的 4-beat 结构必须与 `TDATA_W=16`、`SRIDATA_W=64` 对齐。
5. CHI packed flit 字段顺序不能随意改变。
6. `chi_cb_int_rxrsp_flit_t` 和 `chi_cb_int_rxdat_flit_t` 的 `flitv` 不能丢。
7. FIFO depth 公式不能脱离 `CPU_SYNC_LEVELS/SYS_SYNC_LEVELS` 随意写死。
8. `PERSEUS_CB_UNDEFINE` 清理模式新增宏时必须同步维护。
9. `CPU_DOMAIN` 不能乱传，它决定使用 CPU CDC sync cell 还是 SYS CDC sync cell。
10. `DOUBLE_PUMPED` 只在支持双 lane 的 CHI path 中传递，不能随意扩展到 adapter 未支持的通路。

## 9. 后续读代码时的使用方法

看到一个信号或参数时，先按下面规则查：

- 状态名以 `CPM_` 开头：查 `cpm_pstate_t` 或 `cpm_fsm_t`。
- 状态名以 `IDLE_` 开头：查 `idle_pstate_t` 或 `idle_fsm_t`。
- 状态名以 `CPU_WFX_` 开头：查 `wfx_qstate_t`。
- AXI packet id：查 `xpt_pkt_type_id_t`。
- timer register 地址：查 `sri_addr_t`。
- CHI opcode：查 `perseus_cb_chi_pkg.sv` 对应 opcode enum。
- FIFO 宽度：找 `$bits(type)`。
- FIFO 深度：找 `PERSEUS_CB_*_FIFO_DEPTH`。
- 通道参数：找 `PERSEUS_CB_*_PARAM_INST`。

## 10. 建议 waveform/debug 信号

基础文件没有 waveform 信号，但它们决定后续应抓哪些类型化信号。

后续模块优先抓：

| 类型来源 | 建议抓取 |
|---|---|
| `pwr_fsm_t` | `state_q`, `next_state`, `qacceptn_q`, `qdeny_q` |
| `sclk_fsm_t` | `clk_state`, `next_clk_state`, `linkdeactivation_req` |
| `cpm_fsm_t` | `cpm_fsm`, `cur_cpm_pstate`, `cpm_paccept`, `cpm_pdeny` |
| `idle_fsm_t` | `idle_fsm`, `cur_pstate`, `idle_paccept`, `idle_pdeny` |
| `wfx_qstate_t` | `wfx_qstate`, `cb_wfxqreqn_int`, `cpu_wfxqacceptn_q` |
| `xpt_axi_payld_t` | `tid.pkt_id`, `tid.peid`, `tdata`, `tlast`, `tuser` |
| `xpt_sri_req_t` | `srreq`, `sraddr`, `srwrite`, `srwdata`, `srdest` |
| CHI flit | `opcode`, `txnid`, `srcid`, `tgtid`, `addr`, `dataid`, `resp` |

## 11. 自检问题

1. 为什么 `cpm_fsm_t` 用 `{pstate, substate}` 编码，而不是简单递增？
2. `idle_pstate_t` 和 `idle_fsm_t` 的区别是什么？
3. 为什么 `xpt_sri_req_t.srwdata` 是 4 个 16-bit chunk？
4. `AXI_DATA_W` 为什么是 29？
5. `ATB_FIFO_WIDTH` 为什么是 42，而不是 41？
6. `chi_cb_int_rxrsp_flit_t` 为什么比 `chi_cb_rxrsp_flit_t` 多 `flitv`？
7. 为什么 CHI flit struct 的字段顺序不能随便调整？
8. `CPU_DOMAIN` 参数会影响什么？
9. 为什么 FIFO depth 要包含 `CPU_SYNC_LEVELS` 和 `SYS_SYNC_LEVELS`？
10. 新增一个宏时，为什么还要在 `PERSEUS_CB_UNDEFINE` 分支里 `undef`？

## 12. 本篇结论

这三份基础文件不是“普通定义文件”，而是整个项目的结构骨架。

- `perseus_cb_pkg.sv` 定义控制面语义。
- `perseus_cb_chi_pkg.sv` 定义 CHI 数据面语义。
- `perseus_cb_params.sv` 定义如何把这些语义变成可配置模块参数。

后续学习任何模块，都要先把它的状态类型、payload 类型、FIFO width/depth 从这里追出来。否则看 always block 时只能看到信号翻转，看不到设计意图。
