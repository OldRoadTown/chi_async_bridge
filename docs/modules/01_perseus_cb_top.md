# 01 - perseus_cb_top

本篇学习 `verilog/perseus_cb_top.sv`。

结论先放前面：`perseus_cb_top` 是 Perseus CPU Bridge 的顶层集成文件，不是单个 CPU core 的顶层文件。它把 CPU complex 侧、system fabric 侧、CHI、ATB、AXI-stream、timer/event、reset/low-power/DFT/MBIST 等接口统一接到两个大子模块：

- `u_cpu`: `perseus_cb_cpu`，CPU/complex 时钟域侧逻辑。
- `u_sys`: `perseus_cb_sys`，system/sclk/atclk/periphclk 时钟域侧逻辑。

这个顶层自己没有 `always` block、没有本地寄存器、没有本地 FSM。它的主要硬件作用是：固定系统边界、派生一致的位宽/深度参数、声明两侧之间的 CDC 共享线网、保证 CPU 侧和 SYS 侧用同一套参数连接。

## 1. 模块定位

源码位置：

- module 声明：[verilog/perseus_cb_top.sv:21](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:21)
- 顶层参数：[verilog/perseus_cb_top.sv:25](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:25)
- 顶层端口：[verilog/perseus_cb_top.sv:48](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:48)
- localparam 派生：[verilog/perseus_cb_top.sv:408](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:408)
- 内部 CDC 线网：[verilog/perseus_cb_top.sv:438](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:438)
- `u_cpu` 实例：[verilog/perseus_cb_top.sv:652](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:652)
- `u_sys` 实例：[verilog/perseus_cb_top.sv:1046](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:1046)

层级关系可以先理解成：

```text
SoC/system side
  CHI / ATB / AXI-stream / timer / event / P-channel / Q-channel / DFT
        |
        v
perseus_cb_top
  u_sys: system-side bridge half
        |
        | explicit async/sync crossing buses
        |
  u_cpu: CPU-side bridge half
        |
        v
CPU complex side
  CPU CHI ports / clocks / resets / WFI-WFE / IRQ / debug / trace
```

为什么这样分层：

- CPU complex 常用 `complexclk`，system fabric 常用 `sclk`，ATB trace 用 `atclk`，外设/控制路径还可能用 `periphclk`。
- 异步桥最容易出错的地方是两侧位宽、FIFO depth、读写指针方向不一致。顶层集中声明所有跨域线网，可以让 CPU/SYS 两半的连接关系一眼可审。
- 顶层不写行为逻辑，可以减少 timing/CDC 边界混乱。真正的同步器、FIFO、FSM 放在 `perseus_cb_cpu`、`perseus_cb_sys` 和更底层 async 模块里。

## 2. 这个模块解决什么问题

`perseus_cb_top` 解决的是“CPU complex 和 system fabric 之间的结构性拼接问题”。

具体包括：

1. 把所有外部端口分成 CPU 侧和 SYS 侧。
2. 从 package 类型自动计算 CHI flit 宽度。
3. 从 `perseus_cb_params.sv` 宏计算异步 FIFO 深度。
4. 声明 CPU->SYS 和 SYS->CPU 的共享 FIFO 数据、写指针、读指针。
5. 把低功耗 Q-channel、P-channel、reset sync、event/timestamp 等握手成对接起来。
6. 实例化 `perseus_cb_cpu` 和 `perseus_cb_sys`，并把参数完整传下去。

结果是：SoC 顶层只需要实例化 `perseus_cb_top`，不用直接知道内部 CPU half 和 SYS half 怎么分工。

## 3. import/include 的意义

文件开头 include 和 import：

```systemverilog
`include "perseus_cb_params.sv"

module perseus_cb_top
  import perseus_cb_pkg::*;
  import perseus_cb_chi_pkg::*;
```

设计意图：

- `perseus_cb_pkg::*` 提供非 CHI 类型和参数，例如 `TDATA_W`、`TUSER_W`、`AXI_DATA_W`、`ATB_DATA_W`、`cpu_pstate_t`。
- `perseus_cb_chi_pkg::*` 提供 CHI flit 类型，例如 `chi_cb_txreq_flit_t`、`chi_cb_int_txreq_flit_t`。
- `perseus_cb_params.sv` 提供 FIFO depth 宏，例如 `PERSEUS_CB_TXREQ_FIFO_DEPTH`。

文件尾部重新 include：

```systemverilog
`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
```

这是宏清理模式。`perseus_cb_params.sv` 在普通 include 时定义宏，在 `PERSEUS_CB_UNDEFINE` 打开时 undef 宏。好处是避免这些宏泄漏到后续编译单元，降低不同文件 include 顺序造成的污染风险。

## 4. 参数逐项理解

参数定义在 [verilog/perseus_cb_top.sv:25](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:25) 到 [verilog/perseus_cb_top.sv:44](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:44)。

| 参数 | 默认值 | 含义 | 为什么在顶层配置 |
|---|---:|---|---|
| `CMPXABLE` | 0 | complex 是否支持特定多核/complex 能力配置 | CPU/SYS 两侧都要知道 core/complex 拓扑能力 |
| `NUM_CMPXCORES` | 1 | complex 内 core 数 | 决定 per-core reset/clock/idle/P-channel 向量宽度 |
| `NUM_CMPXPES` | 1 | processing element/thread 数 | 决定 WFI/WFE/event/IRQ/thread reset 向量宽度 |
| `NUM_CHI` | 2 | CHI instance/channel 配置参数 | 传给 CPU/SYS CHI 子层，保持两侧一致 |
| `RXDAT_CB_SKID_DEPTH` | 1 | SYS/CB 侧 RXDAT skid buffer 深度 | skid 深度影响反压吸收能力和面积 |
| `RXSNP_CB_SKID_DEPTH` | 1 | SYS/CB 侧 RXSNP skid buffer 深度 | 同上 |
| `RXRSP_CB_SKID_DEPTH` | 1 | SYS/CB 侧 RXRSP skid buffer 深度 | 同上 |
| `RXDAT_CPU_MAX_CREDITS` | 1 | CPU 侧 RXDAT 最大 credit | 约束 CPU 接收侧 outstanding credit |
| `RXRSP_CPU_MAX_CREDITS` | 1 | CPU 侧 RXRSP 最大 credit | 同上 |
| `RXSNP_CPU_MAX_CREDITS` | 1 | CPU 侧 RXSNP 最大 credit | 同上 |
| `DOUBLE_PUMPED` | 1 | 是否启用 double-pumped 相关数据转换 | 影响 CHI/async 通路吞吐和位宽转换 |
| `REPLICATED_RXRSP` | 1 | RXRSP 是否复制/多路化实现 | SYS 侧有 `rxrsp0..3`，CPU 侧有 `rxrsp0..1`，该参数影响映射策略 |
| `ASYNC_BRIDGE` | 1 | 是否作为异步桥实现 | 决定 CDC FIFO/sync 逻辑是否真正启用 |
| `PA_W` | 40 | CPU/系统物理地址宽度配置 | 传到下游地址相关逻辑 |
| `ADVSIMD_RET_EN` | 0 | Advanced SIMD retention 能力 | SYS 低功耗控制需要知道 |
| `CPU_DATA_W` | `CHI_DATA_W` | CPU 数据宽度 | CHI 数据通道和 CPU 数据通路一致性约束 |
| `SPCNT_EN` | 0 | system physical counter 功能使能 | timer/counter 通路使用 |
| `CPU_SYNC_LEVELS` | 2 | SYS->CPU 或 CPU 域同步级数相关配置 | 参与 FIFO depth 公式 |
| `SYS_SYNC_LEVELS` | 2 | CPU->SYS 或 SYS 域同步级数相关配置 | 参与 FIFO depth 公式 |
| `SPCNT_WIDTH` | 64 | system physical counter 宽度 | 决定 `cb_spcnt` 和 payload 宽度 |

关键理解：这些参数不是只影响顶层端口宽度。顶层把它们同时传给 `u_cpu` 和 `u_sys`，确保两个半桥对“FIFO 多深、payload 多宽、同步延迟多少、credit 多少”的理解一致。

## 5. 顶层端口分组

### 5.1 时钟和复位

位置：[verilog/perseus_cb_top.sv:48](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:48)

```text
complexclk
sclk
atclk
periphclk
complexporeset_n[NUM_CMPXCORES-1:0]
complexreset_n[NUM_CMPXCORES-1:0]
sreset_n
atreset_n
```

含义：

- `complexclk`: CPU complex 主时钟，进入 `u_cpu`。
- `sclk`: system/CHI/control 主时钟，进入 `u_sys`。
- `atclk`: ATB trace 时钟，进入 `u_sys`。
- `periphclk`: 外设/控制相关时钟，进入 `u_sys`。
- `complexporeset_n`/`complexreset_n`: per-core CPU complex reset 输入，先由 SYS 侧处理后再通过 `sys_cpu_ncomplex*` 送给 CPU 侧。
- `sreset_n`/`atreset_n`: SYS/ATB 域 reset。

为什么 reset 从 SYS 侧进再送 CPU 侧：

- reset 释放经常要配合 power/clock/control 状态。
- `u_sys` 更靠近 SoC 电源管理和 Q-channel/P-channel 控制，因此由 SYS 侧产生 `sys_cpu_ncomplexporeset`、`sys_cpu_ncomplexreset`、`sys_cpu_nsharedreset` 等内部 reset 信号更合理。

### 5.2 timer/event

位置：[verilog/perseus_cb_top.sv:58](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:58)

```text
sys_cntvalue_i[TSTMP_CMPR_W-1:0]
sys_cntvalue_en_i
sys_eventi
cb_evento
cb_eventi[NUM_CMPXPES-1:0]
cpu_evento[NUM_CMPXPES-1:0]
```

方向：

- SYS 输入 timestamp/counter，经 `u_sys` 发起 `sys_cpu_timestamp_req` 和 `sys_cpu_timestamp_payload`，CPU 侧 ack 后输出 `cb_tsvalueb`、`cb_tsvalueb_en`。
- `sys_eventi` 是系统给 CPU 的事件输入，最终成为 per-PE `cb_eventi`。
- `cpu_evento` 是 CPU 产生的事件输出，经 `cpu_sys_evento_req`/`sys_cpu_evento_ack` 到 SYS 侧，最后输出 `cb_evento`。

为什么用 req/ack：

- event/timestamp 跨时钟域，不能只拉一拍 pulse。
- `*_req`/`*_ack` 可以保证慢时钟域也能看到事件，并且不会因为 pulse 宽度不足丢失。

### 5.3 SYS core P-channel 和 clock Q-channel

位置：

- P-channel: [verilog/perseus_cb_top.sv:64](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:64)
- Q-channel: [verilog/perseus_cb_top.sv:76](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:76)

P-channel 端口：

```text
sys_core0preq_i / sys_core0pstate_i / cb_core0paccept_o / cb_core0pdeny_o / cb_core0pactive_o
sys_core1preq_i / sys_core1pstate_i / cb_core1paccept_o / cb_core1pdeny_o / cb_core1pactive_o
```

Q-channel 端口：

```text
sys_complexclkqreqn_i / cb_complexclkqacceptn_o / cb_complexclkqdeny_o / cb_complexclkqactive_o
sys_core0clkqreqn_i   / cb_core0clkqacceptn_o   / cb_core0clkqdeny_o   / cb_core0clkqactive_o
sys_core1clkqreqn_i   / cb_core1clkqacceptn_o   / cb_core1clkqdeny_o   / cb_core1clkqactive_o
sys_sclkqreqn_i       / cb_sclkqacceptn_o       / cb_sclkqdeny_o       / cb_sclkqactive_o
sys_atclkqreqn_i      / cb_atclkqacceptn_o      / cb_atclkqdeny_o      / cb_atclkqactive_o
```

理解规则：

- P-channel 管电源状态请求，例如 ON、OFF、RET、warm reset/debug recovery 等。
- Q-channel 管 clock/power idle 请求，`qreqn`/`qacceptn` 是低有效握手。
- `qactive` 表示该域仍有活动，power controller 不应贸然停钟或断电。
- `qdeny` 表示本次请求被拒绝，通常因为 FIFO 未 drain、link 未 deactivate、reset 条件不满足。

顶层没有判断 accept/deny；它只是把外部 Q/P-channel 接给 `u_sys`，再把 `u_sys` 和 `u_cpu` 之间的内部 idle/reset/powerdown 握手接起来。

### 5.4 SYS 侧 CHI m0 接口

位置：[verilog/perseus_cb_top.sv:107](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:107)

主要端口族：

- link/system coherence: `cb_syscoreqm0_o`、`sys_syscoackm0_i`
- activity/link active: `cb_txsactivem0_o`、`sys_rxsactivem0_i`、`cb_txlinkactivereqm0_o`、`sys_txlinkactiveackm0_i`、`sys_rxlinkactivereqm0_i`、`cb_rxlinkactiveackm0_o`
- TXREQ: `cb_txreq0*`、`cb_txreq1*`
- TXRSP: `cb_txrsp0*`
- TXDAT: `cb_txdat0*`、`cb_txdat1*`
- RXSNP: `sys_rxsnp0*`、`cb_rxsnp0lcrdvm0_o`、`cb_rxsnp0speclcrdvm0_o`
- RXRSP: `sys_rxrsp0*` 到 `sys_rxrsp3*`
- RXDAT: `sys_rxdat0*`、`sys_rxdat1*`

设计含义：

- 从 CB 输出到 SYS 的 `tx*` 是 CPU 发起或响应后送往 CHI fabric 的方向。
- 从 SYS 输入到 CB 的 `rx*` 是 CHI fabric 返回给 CPU 的方向。
- `flitv` 表示 flit valid。
- `flitpend` 表示有 flit pending/即将发送，通常用于 CHI link activity。
- `linkflit` 和 CHI link 层活动相关。
- `lcrdv` 是 link credit valid，表示接收侧释放 credit。
- `speclcrdv` 是 speculative credit 相关信号。

注意：顶层端口命名使用 `m0` 后缀，但内部仍传递 `NUM_CHI` 参数给子模块。不要仅凭顶层端口数量推断整个设计只能支持一个内部 CHI 配置；需要继续看 `perseus_cb_cpu`/`perseus_cb_sys` 的 generate 和 tie-off 逻辑。

### 5.5 ATB trace 接口

位置：[verilog/perseus_cb_top.sv:203](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:203)

SYS 侧 ATB 外部端口：

```text
sys_atready_i
sys_afvalid_i
cb_atdata_o[31:0]
cb_atvalid_o
cb_atbytes_o[1:0]
cb_afready_o
cb_atid_o[6:0]
cb_atwakeup_o
sys_syncreq_i
```

CPU 侧 ATB 端口：

```text
cpu_atdata
cpu_atvalid
cpu_atbytes
cpu_afready
cpu_atid
cpu_etmenabled
cb_atready
cb_afvalid
cb_syncreq
```

内部跨域线：

```text
cpu_sys_atb_fifo_data
cpu_sys_atb_wptr
sys_cpu_atb_rptr
cpu_sys_atb_flushack / cpu_sys_atb_flushen / sys_cpu_atb_flushreq
cpu_sys_atb_syncreq_ack / sys_cpu_atb_syncreq_req
```

硬件行为：

- CPU trace 数据在 CPU/complex 域进入 ATB async FIFO。
- SYS/ATB 域从 FIFO 读出并驱动外部 ATB interface。
- flush、syncreq、powerdown、fifo pointer reset 都有独立握手，避免 trace 数据在停钟或 reset 时半包丢失。

### 5.6 AXI-stream 控制/数据流

位置：[verilog/perseus_cb_top.sv:213](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:213) 和 [verilog/perseus_cb_top.sv:384](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:384)

SYS 侧外部流：

```text
cb_cstvalid_o / sys_cstready_i / cb_cstlast_o / cb_cstdata_o / cb_cstid_o / cb_cstuser_o
sys_sctvalid_i / cb_sctready_o / sys_sctlast_i / sys_sctdata_i / sys_sctid_i / sys_sctuser_i
sys_sctwakeup_i / cb_cstwakeup_o
```

CPU 侧外部流：

```text
cpu_cstvalid_i / cpu_cstdata_i / cpu_cstlast_i / cpu_cstuser_i / cpu_cstid_i / cb_cstready_o
cb_sctvalid_o / cb_sctdata_o / cb_sctlast_o / cb_sctuser_o / cb_sctid_o / cpu_sctready_i
```

命名可按方向理解：

- `cst`: CPU to SYS stream。
- `sct`: SYS to CPU stream。
- `cs`: CPU->SYS 内部 FIFO 简写。
- `sc`: SYS->CPU 内部 FIFO 简写。

内部 FIFO 线：

```text
cpu_sys_axistream_cs_fifo_data
cpu_sys_axistream_cs_wptr
sys_cpu_axistream_cs_rptr

sys_cpu_axistream_sc_fifo_data
sys_cpu_axistream_sc_wptr
cpu_sys_axistream_sc_rptr
```

为什么 payload 宽度是 `AXI_STREAM_PAYLD_W = AXI_DATA_W`：

- `AXI_DATA_W` 在 package 中由 `XPT_PEID_W + PKTID_W + TDATA_W + TLAST_W + TUSER_W` 组成。
- 顶层不拆字段，只按 packed payload 总宽度跨域，字段打包/解包在 CPU/SYS 子模块中完成。

### 5.7 CPU idle、WFI/WFE、reset、debug、interrupt

位置：[verilog/perseus_cb_top.sv:250](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:250)

重要端口族：

- thread warm reset: `cb_thread_nwarmrst`
- debug/security: `cb_eladisable`、`cb_spiden`、`cb_dbgen`
- interrupt: `cb_nvirq`、`cb_nvfiq`、`cb_nirq`、`cb_nfiq`
- CPU maintenance interrupt input: `cpu_nvcpumntirq`
- WFI/WFE: `cpu_wfireq`、`cb_wfiack`、`cpu_wfereq`、`cb_wfeack`、`cpu_wfxwake`
- core idle: `cpu_intfidle`、`cpu_dbgidle`、`cpu_sharedintfidle`、`cpu_shareddbgidle`
- WFX Q-channel: `cb_wfxqreqn`、`cpu_wfxqacceptn`、`cpu_wfxqdeny`
- powerdown status: `cb_thread_pwrdwn_status`

内部和 SYS 侧连接的 idle 线：

```text
sys_cpu_idle_preq
sys_cpu_idle_pstate
cpu_sys_idle_paccept
cpu_sys_idle_pdeny
cpu_sys_idle_pactive_run
cpu_sys_idle_pactive_warmrst
cpu_sys_idle_wfereq
cpu_sys_idle_wfireqn
cpu_sys_wfx_qstate_run
cpu_sys_wfx_qstate_run_ns
sys_cpu_idle_reset_req
cpu_sys_idle_reset_ack
```

设计好处：

- CPU 侧直接知道 core 是否真的 idle、WFI/WFE 是否进入、debug 是否阻止掉电。
- SYS 侧负责把外部 P-channel request 转换成内部 idle/reset 请求。
- 顶层把这两类信息成对连接，避免 P-channel 控制和 CPU 实际 idle 状态脱节。

### 5.8 DFT/MBIST

位置：[verilog/perseus_cb_top.sv:230](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:230) 和 [verilog/perseus_cb_top.sv:398](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:398)

SYS 输入：

```text
sys_dftcgen
sys_dftrstdisable[1:0]
sys_dftcomplexclkdisable
sys_dftramhold
sys_dftmcphold
sys_dftholddisable
sys_dftstretchclkbypass
mbistreset_n
sys_mbistreq
```

CPU/CB 输出：

```text
cb_dftcgen
cb_dftrstdisable
cb_dftramhold
cb_dftmcphold
cb_dftholddisable
cb_dftstretchclkbypass
cb_mbistreq
```

设计意图：

- DFT/MBIST 通常从系统测试控制侧进入。
- CPU 侧需要收到经过桥处理后的测试控制信号。
- `dftrstdisable` SYS 侧是 2 bit，CPU 侧输出是 1 bit；具体压缩/选择逻辑在 `u_cpu`/`u_sys` 子层，不在顶层做。

## 6. localparam 派生

位置：[verilog/perseus_cb_top.sv:408](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:408)

### 6.1 flit width

```systemverilog
localparam TXREQ_CPU_FLIT_WIDTH = $bits(chi_cb_txreq_flit_t);
localparam TXDAT_CPU_FLIT_WIDTH = $bits(chi_cb_txdat_flit_t);
...
localparam TXREQ_INT_FLIT_WIDTH = $bits(chi_cb_int_txreq_flit_t);
```

这里有三类宽度：

- `*_CPU_FLIT_WIDTH`: CPU-facing CHI wrapper flit 宽度。
- `*_CB_FLIT_WIDTH`: CB/system-facing CHI wrapper flit 宽度。
- `*_INT_FLIT_WIDTH`: async FIFO 内部 flit 宽度。

为什么 CPU 和 CB width 当前都来自同一组 `chi_cb_*_flit_t`：

- 顶层用同一类型保证外部 CPU 侧和 CB/SYS 侧 flit 语义一致。
- 仍保留 `CPU`/`CB` 两套 localparam 名字，是为了子模块接口清晰，也给将来两侧封装不同预留结构。

为什么还需要 `INT` 宽度：

- 异步 FIFO 里可能存的是内部格式，不一定等于外部 CHI flit。
- 例如内部格式可能加入 route/tag/control 位，或者经过 double-pumped packing。

### 6.2 FIFO depth

位置：[verilog/perseus_cb_top.sv:428](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:428)

```systemverilog
localparam TXREQ_FIFO_DEPTH      = `PERSEUS_CB_TXREQ_FIFO_DEPTH;
localparam TXDAT_FIFO_DEPTH      = `PERSEUS_CB_TXDAT_FIFO_DEPTH;
...
localparam ATB_FIFO_DEPTH        = `PERSEUS_CB_ATB_FIFO_DEPTH;
```

宏公式在 `verilog/perseus_cb_params.sv`：

```text
TXREQ/TXRSP/TXDAT/RXRSP/RXDAT/ATB = 2 + CPU_SYNC_LEVELS + SYS_SYNC_LEVELS
RXSNP                              = 1 + CPU_SYNC_LEVELS
AXI_STREAM                         = 2 + CPU_SYNC_LEVELS
```

为什么 FIFO depth 和 sync levels 绑定：

- 异步 FIFO 的写指针、读指针跨域同步需要多个周期。
- 同步延迟越大，写端看到“读端释放空间”的时间越晚，读端看到“写端新增数据”的时间也越晚。
- FIFO 深度必须覆盖同步延迟造成的在途 flit，否则容易误判满/空或造成吞吐下降。

默认 `CPU_SYNC_LEVELS=2`、`SYS_SYNC_LEVELS=2` 时：

- 大多数 CHI/ATB FIFO depth 为 6。
- RXSNP FIFO depth 为 3。
- AXI-stream FIFO depth 为 4。

### 6.3 CHI address width

```systemverilog
localparam CHI_ADDR_WIDTH = CHI_PA_W;
```

`CHI_PA_W` 来自 CHI package。顶层 `PA_W` 和 `CHI_ADDR_WIDTH` 都传给下游，区别是：

- `PA_W`: 项目/CPU 物理地址配置。
- `CHI_ADDR_WIDTH`: CHI flit 地址字段实际宽度。

重构时不能随意把二者合并。一个是配置语义，一个是协议类型宽度。

## 7. 内部线网命名规律

顶层内部信号从 [verilog/perseus_cb_top.sv:438](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:438) 开始。

命名规律非常重要：

| 前缀 | 含义 |
|---|---|
| `cpu_sys_*` | CPU side 产生，送往 SYS side |
| `sys_cpu_*` | SYS side 产生，送往 CPU side |
| `*_wptr` | FIFO 写指针，由写端产生 |
| `*_rptr` | FIFO 读指针，由读端产生 |
| `*_fifo_data` | FIFO 数据阵列/打包数据，由写端维护，读端读取 |
| `*_ptr_reset_req/ack` | FIFO 指针复位握手 |
| `*_powerdown_qreqn/qacceptn/qdeny/qactive` | 低功耗 Q-channel 语义 |
| `*_clk_qactive` | clock/power controller 看到的活动状态 |

### 7.1 CHI async FIFO 方向

CPU->SYS 方向：

```text
TXREQ: cpu_sys_chi_txreq0_fifo_datam0 / cpu_sys_chi_txreq0_wptrm0 / sys_cpu_chi_txreq0_rptrm0
TXRSP: cpu_sys_chi_txrsp0_fifo_datam0 / cpu_sys_chi_txrsp0_wptrm0 / sys_cpu_chi_txrsp0_rptrm0
TXDAT: cpu_sys_chi_txdat0_fifo_datam0 / cpu_sys_chi_txdat0_wptrm0 / sys_cpu_chi_txdat0_rptrm0
```

SYS->CPU 方向：

```text
RXSNP: sys_cpu_chi_rxsnp0_fifo_datam0 / sys_cpu_chi_rxsnp0_wptrm0 / cpu_sys_chi_rxsnp0_rptrm0
RXRSP: sys_cpu_chi_rxrsp0_fifo_datam0 / sys_cpu_chi_rxrsp0_wptrm0 / cpu_sys_chi_rxrsp0_rptrm0
RXRSP: sys_cpu_chi_rxrsp1_fifo_datam0 / sys_cpu_chi_rxrsp1_wptrm0 / cpu_sys_chi_rxrsp1_rptrm0
RXDAT: sys_cpu_chi_rxdat0_fifo_datam0 / sys_cpu_chi_rxdat0_wptrm0 / cpu_sys_chi_rxdat0_rptrm0
```

关键不变量：

- `wptr` 永远由写端拥有。
- `rptr` 永远由读端拥有。
- FIFO data 总线方向跟写端一致。
- 读写指针方向不能因为信号前缀看起来像“回传”而接反。

例子：

- `cpu_sys_chi_txreq0_wptrm0`: CPU 是 TXREQ 写端，所以 CPU->SYS。
- `sys_cpu_chi_txreq0_rptrm0`: SYS 是 TXREQ 读端，读指针要回给 CPU，所以 SYS->CPU。

### 7.2 direct flit 和 FIFO flit 同时存在

你会看到两类同方向信号：

```text
cpu_sys_chi_txreq0_fifo_datam0
cpu_sys_chi_txreq0flitm0
cpu_sys_chi_txreq0flitpendm0
cpu_sys_chi_txreq0flitvm0
```

理解方式：

- `*_fifo_data/wptr/rptr` 是 async FIFO 存储/指针层。
- `*flit*`、`*flitv`、`*flitpend`、`*linkflit` 是 CHI link/channel 语义层。
- 顶层同时连接这两层，是因为 CPU half 和 SYS half 之间既要传“FIFO 状态”，也要传“协议握手/credit/link 状态”。

### 7.3 idle/reset/power 线

低功耗相关线大多成对出现：

```text
sys_cpu_idle_preq
sys_cpu_idle_pstate
cpu_sys_idle_paccept
cpu_sys_idle_pdeny
cpu_sys_idle_pactive_run
cpu_sys_idle_pactive_warmrst

sys_cpu_idle_reset_req
cpu_sys_idle_reset_ack

cpu_sys_chi_powerdown_qreqnm0
sys_cpu_chi_powerdown_qacceptnm0
sys_cpu_chi_powerdown_qactivem0
sys_cpu_chi_powerdown_qdenym0
```

设计好处：

- request 从电源管理/系统侧发起。
- accept/deny/active 从实际资源拥有者返回。
- 顶层让每条通路都显式命名，方便 CDC waiver、波形 debug 和低功耗验证。

## 8. `u_cpu` 实例责任边界

`u_cpu` 从 [verilog/perseus_cb_top.sv:652](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:652) 开始。

它接收：

- `complexclk`
- SYS 侧生成的 CPU clocks/resets: `sys_cpu_clk`、`sys_cpu_sharedclk`、`sys_cpu_ncomplexreset` 等
- CPU 外部 idle/WFI/WFE/debug/IRQ/trace/CHI 端口
- SYS->CPU 的 async FIFO 写指针、数据、请求

它输出：

- CPU core clocks/resets: `clk`、`sharedclk`、`warmreset_n`、`dbgreset_n`
- CPU-facing control: `cb_wfiack`、`cb_wfeack`、`cb_eventi`、IRQ/debug/security
- CPU->SYS async FIFO 写指针、数据、请求
- 对 SYS->CPU FIFO 的读指针/credit/ack

可以把 `u_cpu` 视为“CPU 域资源拥有者”：

- 它知道 CPU 是否 idle。
- 它知道 CPU 是否接收了 CHI flit。
- 它知道 CPU trace/AXI-stream 输入是否 valid/ready。
- 它负责在 CPU 域生成或消费对应 FIFO 指针。

顶层参数传递给 `u_cpu` 的重点：

- `TXREQ_CPU_FLIT_WIDTH` 等 CPU-facing flit width。
- `AXI_STREAM_PAYLD_W`、`AXI_STREAM_FIFO_DEPTH`。
- `ASYNC_BRIDGE`、`DOUBLE_PUMPED`、`REPLICATED_RXRSP`。
- 各 CHI FIFO depth。
- `RXDAT_CPU_MAX_CREDITS`、`RXSNP_CPU_MAX_CREDITS`、`RXRSP_CPU_MAX_CREDITS`。
- `CPU_SYNC_LEVELS`、`SYS_SYNC_LEVELS`。

## 9. `u_sys` 实例责任边界

`u_sys` 从 [verilog/perseus_cb_top.sv:1046](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:1046) 开始。

它接收：

- `sclk`、`atclk`、`periphclk`
- SoC/system reset and test controls
- SYS 侧 CHI、ATB、AXI-stream、timer/event、P-channel/Q-channel 端口
- CPU->SYS async FIFO 写指针、数据、请求

它输出：

- 给 CPU 侧的 clocks/resets/test controls
- SYS 侧 CHI TX flits、RX credits、link active response
- ATB/AXI-stream system-facing outputs
- SYS->CPU async FIFO 写指针、数据、请求
- 对 CPU->SYS FIFO 的读指针/credit/ack

可以把 `u_sys` 视为“system 域资源拥有者”：

- 它靠近 SoC power controller，因此负责外部 P/Q-channel 对接。
- 它靠近 CHI fabric，因此负责 system-facing CHI link/channel。
- 它靠近 timer/event/ATB/system AXI-stream 控制面。

## 10. 顶层没有本地寄存器/FSM

对 `perseus_cb_top.sv` 搜索 `always`、`assign` 可以看到：这个文件没有本地行为逻辑，主要是声明和实例化。

这意味着：

- 没有 `*_q`/`*_d` 形式的本地寄存器需要解释。
- 没有本地 FSM 状态转移需要解释。
- 所有真正的寄存器、同步器、FIFO 状态、P/Q-channel FSM 都在子模块中。

但这不代表顶层“不重要”。它的重要性在于结构约束：

- 它决定哪些信号跨 CPU/SYS 域。
- 它决定 FIFO data/wptr/rptr 的宽度和方向。
- 它决定 CPU half 和 SYS half 是否使用完全一致的参数。
- 它决定外部 SoC 集成时看到的所有接口形状。

## 11. 为什么这么设计

### 11.1 参数集中派生

如果 CPU side 自己算 `TXREQ_FIFO_DEPTH`，SYS side 也自己算一次，只要某个 include 或参数覆盖不同，就可能出现写端认为 FIFO 是 6 deep、读端认为 FIFO 是 4 deep 的灾难性错误。

顶层统一派生后再传给两侧，硬件结果是：

- 写端和读端指针宽度一致。
- FIFO data packed 宽度一致。
- credit/backpressure 计算基础一致。

### 11.2 CDC 线网显式暴露

顶层没有把 CPU/SYS 两半包进一个黑盒，而是把跨域线网全部命名出来。

好处：

- CDC 分析工具更容易识别 crossing boundary。
- 波形 debug 可以直接抓 `cpu_sys_*`、`sys_cpu_*`。
- low-power 验证可以检查每条通路是否 drain 后才 accept。
- 重构时可以按方向审查，不需要跳进深层模块猜谁是 owner。

### 11.3 顶层只集成，不写行为逻辑

好处：

- 层级边界干净。
- 顶层不会混入某个 clock domain 的 always block，减少多时钟 timing 约束混乱。
- 复用和验证可以分别围绕 `perseus_cb_cpu`、`perseus_cb_sys` 展开。

代价：

- 顶层文件很长，端口和 wire 数量多。
- 初学时容易被连线淹没，看不出行为。
- 真正理解还必须继续学习 `perseus_cb_cpu`、`perseus_cb_sys` 和 async 子模块。

## 12. 最终硬件行为

综合后，`perseus_cb_top` 本身主要变成互连线和两个子模块实例边界。

它不会单独生成寄存器或组合逻辑大网；但它会决定：

- CPU complex 的 clocks/resets/control 输出来自 `u_cpu`。
- System CHI/ATB/AXI-stream/PQ-channel 输出来自 `u_sys`。
- CPU->SYS 的 CHI/ATB/AXI/event/interrupt/idle 状态通过 `cpu_sys_*` 线进入 SYS half。
- SYS->CPU 的 reset/clock/event/timestamp/CHI/control 通过 `sys_cpu_*` 线进入 CPU half。
- 所有 async FIFO 的 data/wptr/rptr 宽度由同一套 localparam 约束。

一句话：这个顶层生成的是“桥的骨架和跨域接口契约”。

## 13. 重构不变量

如果未来你要重构这个顶层，下面这些规则不能破坏。

1. `u_cpu` 和 `u_sys` 的 FIFO depth 参数必须来自同一个 localparam。
2. `*_fifo_data` 的位宽必须是 `DEPTH * *_INT_FLIT_WIDTH` 或对应 payload width。
3. CPU->SYS 方向的写指针必须由 CPU half 输出，读指针必须由 SYS half 输出。
4. SYS->CPU 方向的写指针必须由 SYS half 输出，读指针必须由 CPU half 输出。
5. `qreqn/qacceptn/qdeny/qactive` 语义不能混淆，尤其 `qreqn/qacceptn` 是低有效。
6. `NUM_CMPXCORES` 的 vector slicing 必须覆盖 per-core 信号。
7. `NUM_CMPXPES` 的 vector slicing 必须覆盖 per-PE/thread 信号。
8. `cpu_axi_tid_t` 和 `xpt_axi_tid_t` 的 PEID 宽度不同，AXI-stream ID 拼接/截断不能随便改。
9. `sys_dftrstdisable[1:0]` 到 CPU 侧单 bit DFT reset disable 的处理不能在顶层随意简化。
10. 文件尾部的 macro undef cleanup 不能删除，除非整个 include/macro 策略被系统性替换。

## 14. 建议波形/debug 信号

学习顶层时，建议先抓这些信号看“方向和握手”。

CHI CPU->SYS:

```text
cpu_txreq0flitvm0_i
cb_txreq0lcrdvm0_o
cpu_sys_chi_txreq0_wptrm0
sys_cpu_chi_txreq0_rptrm0
cpu_sys_chi_txreq0_fifo_datam0
```

CHI SYS->CPU:

```text
sys_rxrsp0flitvm0_i
cb_rxrsp0lcrdvm0_o
sys_cpu_chi_rxrsp0_wptrm0
cpu_sys_chi_rxrsp0_rptrm0
sys_cpu_chi_rxrsp0_fifo_datam0
cb_rxrsp0flitvm0_o
cpu_rxrsp0lcrdvm0_i
```

AXI-stream:

```text
cpu_cstvalid_i
cb_cstready_o
cpu_sys_axistream_cs_wptr
sys_cpu_axistream_cs_rptr
cb_cstvalid_o
sys_cstready_i

sys_sctvalid_i
cb_sctready_o
sys_cpu_axistream_sc_wptr
cpu_sys_axistream_sc_rptr
cb_sctvalid_o
cpu_sctready_i
```

ATB:

```text
cpu_atvalid
cb_atready
cpu_sys_atb_wptr
sys_cpu_atb_rptr
cb_atvalid_o
sys_atready_i
sys_cpu_atb_flushreq
cpu_sys_atb_flushack
```

低功耗和 reset:

```text
sys_complexclkqreqn_i
cb_complexclkqacceptn_o
cb_complexclkqdeny_o
cb_complexclkqactive_o

cpu_sys_chi_powerdown_qreqnm0
sys_cpu_chi_powerdown_qacceptnm0
sys_cpu_chi_powerdown_qdenym0
sys_cpu_chi_powerdown_qactivem0

sys_cpu_idle_preq
sys_cpu_idle_pstate
cpu_sys_idle_paccept
cpu_sys_idle_pdeny
cpu_sys_idle_pactive_run
cpu_sys_reset_sync_done
```

## 15. 自检问题

1. `perseus_cb_top` 是 CPU core 顶层还是 CPU bridge 顶层？依据是哪两处实例化？
2. 为什么顶层用 `$bits(chi_cb_*_flit_t)`，而不是手写 flit 宽度？
3. `cpu_sys_chi_txreq0_wptrm0` 和 `sys_cpu_chi_txreq0_rptrm0` 分别由谁产生？为什么方向不同？
4. `sys_cpu_chi_rxrsp0_wptrm0` 和 `cpu_sys_chi_rxrsp0_rptrm0` 对应哪个数据方向？
5. 为什么 FIFO depth 要包含 `CPU_SYNC_LEVELS` 和 `SYS_SYNC_LEVELS`？
6. 顶层为什么没有本地寄存器和 FSM？这样做有什么好处和代价？
7. `qreqn` 和 `qacceptn` 为什么要特别注意低有效语义？
8. `cst` 和 `sct` 分别代表哪个 AXI-stream 方向？
9. 如果你把 `TXREQ_FIFO_DEPTH` 只改给 `u_cpu` 不改给 `u_sys`，会出现什么类型的硬件问题？
10. 学下一层时，应该先看 `perseus_cb_cpu` 还是 `perseus_cb_sys`？你希望从 CPU-facing 行为还是 SYS-facing 行为进入？

## 16. 本模块学习边界

本篇已经吃透的是 `perseus_cb_top` 作为结构顶层的设计意图和连线契约。

还没有展开的是：

- `perseus_cb_cpu` 内部如何实现 CPU 域寄存器、CHI TX/RX、idle/reset/event/ATB/AXI-stream。
- `perseus_cb_sys` 内部如何实现 SYS 域 P/Q-channel、CHI link、timer/event、ATB/AXI-stream。
- `perseus_cb_async_tx/rx` 如何实现真正的 CDC FIFO、pointer sync、powerdown drain。

这些要放到后续模块逐个拆。
