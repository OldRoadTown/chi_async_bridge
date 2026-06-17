# 03 - perseus_cb_sys

本篇学习 `verilog/perseus_cb_sys.sv`。

结论：`perseus_cb_sys` 是 Perseus CPU Bridge 的 SYS/system 侧半桥集成层。它不是单个功能模块，而是把 system-facing CHI、ATB、AXI-stream、timer/event、P-channel/Q-channel、CRG、DFT/MBIST 和 CPU half 的跨域接口连接起来。

和 `perseus_cb_cpu.sv` 类似，本文件本身没有 `always` block，没有本地 FSM。它的本地逻辑主要是组合映射、常量 tie-off、payload 打包/解包和 Q-channel 转接。真正寄存器、FSM、同步器、FIFO 行为在它实例化的 SYS 子模块中。

## 1. 模块定位

源码位置：

- module 声明：[verilog/perseus_cb_sys.sv:21](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:21)
- 参数宏：[verilog/perseus_cb_sys.sv:24](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:24)
- 端口区：[verilog/perseus_cb_sys.sv:27](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:27)
- 内部信号区：[verilog/perseus_cb_sys.sv:448](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:448)
- RXRSP mapping：[verilog/perseus_cb_sys.sv:560](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:560)
- 子模块实例区：[verilog/perseus_cb_sys.sv:629](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:629)

在上一级 `perseus_cb_top` 中，`perseus_cb_sys` 被实例化为 `u_sys`，位置是 [verilog/perseus_cb_top.sv:1046](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:1046)。

结构视图：

```text
perseus_cb_sys
  u_sys_crg        SYS side reset/clock/control generation toward CPU half
  u_cmpx           SYS side complex power manager, P/Q-channel, CPM state
  u_chi0           SYS-facing CHI bridge half
  u_sys_gluelogic  CHI multi-instance glue/aggregation
  u_axistream      SYS-side AXI-stream half and control/SRI bridge
  u_atb            SYS-side ATB half
  u_timestamp      SYS counter/timestamp/SPCNT transfer source
  u_event          SYS event/coreinstrret/VPU qactive event logic
  u_timers         timer registers, timer IRQs, SRI response, timer wakeups
  u_slice          DFT/MBIST/eventstream/elastopclock simple slice
```

一句话定位：`perseus_cb_sys` 是“system fabric 侧的桥接总装层”。

## 2. 解决什么问题

`perseus_cb_sys` 解决的是 SYS half 的集成问题：

1. 接收 SoC/system 侧时钟、复位、DFT/MBIST、P-channel/Q-channel。
2. 生成送往 CPU half 的 `sys_cpu_clk`、`sys_cpu_ncomplexreset`、`sys_cpu_archcgen` 等 clock/reset/control。
3. 对接 external CHI fabric 端口，并和 CPU half 的 async FIFO 数据/指针连接。
4. 对接 system-side ATB、AXI-stream、timer、event。
5. 把 system power controller 的 P/Q-channel 请求转换成 CPU half 可理解的 idle/reset/powerdown 请求。
6. 收集 CPU half 返回的 accept/deny/active/reset-done，再反馈 system-facing accept/deny/active。

硬件结果：SYS half 成为 system 侧资源拥有者。它负责告诉 CPU half：系统侧请求的目标电源状态是什么、外部 CHI/ATB/AXI/timer/event 是否需要跨域传输、CPU 侧 clock/reset 应该如何打开或关闭。

## 3. 参数来源

本模块使用 `PERSEUS_CB_SYS_PARAM_DECL`，位置：[verilog/perseus_cb_sys.sv:24](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:24)。

宏定义在 [verilog/perseus_cb_params.sv:39](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:39)，包括：

- topology: `CMPXABLE`、`NUM_CHI`、`NUM_CMPXCORES`、`NUM_CMPXPES`
- SYS-facing CHI width: `TXREQ_CB_FLIT_WIDTH`、`RXDAT_CB_FLIT_WIDTH` 等
- CPU-facing CHI width: `TXREQ_CPU_FLIT_WIDTH`、`RXDAT_CPU_FLIT_WIDTH` 等
- internal FIFO width: `TXREQ_INT_FLIT_WIDTH` 等
- bridge behavior: `ASYNC_BRIDGE`、`DOUBLE_PUMPED`、`REPLICATED_RXRSP`
- FIFO/skid depth: `TXREQ_FIFO_DEPTH`、`RXRSP_FIFO_DEPTH`、`RXRSP_SKID_DEPTH` 等
- AXI/ATB/timer: `AXI_STREAM_PAYLD_W`、`ATB_FIFO_DEPTH`、`SPCNT_EN`、`SPCNT_WIDTH`
- reset/CDC: `CPU_SYNC_LEVELS`、`SYS_SYNC_LEVELS`

为什么 SYS 参数比 CPU 参数多：

- SYS half 直接面对 CHI fabric，所以需要 `*_CB_FLIT_WIDTH` 和 `RXSNP/RXRSP/RXDAT_SKID_DEPTH`。
- SYS half 负责 CHI address behavior，所以有 `CHI_ADDR_WIDTH`。
- SYS half 负责 ADV SIMD retention 和 system power policy，所以有 `ADVSIMD_RET_EN`。

## 4. 端口分组

### 4.1 SYS 时钟/复位输入和 CPU 侧输出

位置：[verilog/perseus_cb_sys.sv:27](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:27)

输入：

```text
sclk
atclk
periphclk
complexporeset_n[NUM_CMPXCORES-1:0]
complexreset_n[NUM_CMPXCORES-1:0]
sreset_n
atreset_n
mbistreset_n
```

输出到 CPU half：

```text
sys_cpu_clk[NUM_CMPXCORES-1:0]
sys_cpu_ncomplexporeset[NUM_CMPXCORES-1:0]
sys_cpu_ncomplexreset[NUM_CMPXCORES-1:0]
sys_cpu_sharedclk
sys_cpu_nsharedporeset
sys_cpu_nsharedreset
sys_cpu_sharedvpuclk
sys_cpu_nvpureset
sys_cpu_archcgen
sys_cpu_sharedarchcgen
```

主要实现：`u_sys_crg`，实例在 [verilog/perseus_cb_sys.sv:1220](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:1220)。

设计意图：

- SYS half 靠近 system power/reset controller，所以先在 SYS 域处理 reset、clock enable、blank request。
- CPU half 再在 CPU 域同步并生成最终 CPU-facing clocks/resets。
- `cpu_sys_reset_sync_done` 和 `cpu_sys_sharedreset_sync_done` 从 CPU half 回来，表示 CPU 域 reset 同步已经完成。

### 4.2 system-facing P/Q-channel

位置：

- core P-channel：[verilog/perseus_cb_sys.sv:90](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:90)
- clock Q-channel：[verilog/perseus_cb_sys.sv:47](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:47)、[verilog/perseus_cb_sys.sv:102](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:102)

P-channel:

```text
sys_core0preq_i / sys_core0pstate_i / cb_core0paccept_o / cb_core0pdeny_o / cb_core0pactive_o
sys_core1preq_i / sys_core1pstate_i / cb_core1paccept_o / cb_core1pdeny_o / cb_core1pactive_o
```

Q-channel:

```text
sys_complexclkqreqn_i / cb_complexclkqacceptn_o / cb_complexclkqdeny_o / cb_complexclkqactive_o
sys_core0clkqreqn_i   / cb_core0clkqacceptn_o   / cb_core0clkqdeny_o   / cb_core0clkqactive_o
sys_core1clkqreqn_i   / cb_core1clkqacceptn_o   / cb_core1clkqdeny_o   / cb_core1clkqactive_o
sys_sclkqreqn         / cb_sclkqacceptn         / cb_sclkqdeny         / cb_sclkqactive
sys_atclkqreqn        / cb_atclkqacceptn        / cb_atclkqdeny        / cb_atclkqactive
```

主要实现：

- `u_cmpx` 处理 complex/core P-channel 和 complex/core clock Q-channel。
- `u_chi0`/`u_sys_gluelogic` 处理 `sclk` Q-channel 的 CHI side。
- `u_atb` 处理 `atclk` Q-channel。

本文件中的直接转接：

```systemverilog
assign chi_sclk_qreqn  = sys_sclkqreqn;
assign cb_sclkqacceptn = chi_sclk_qacceptn;
assign cb_sclkqdeny    = chi_sclk_qdeny;
assign cb_sclkqactive  = chi_sclk_qactive;
```

位置：[verilog/perseus_cb_sys.sv:935](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:935)。

含义：SYS `sclk` 停钟请求在本层直接进入 CHI SYS clock Q-channel 聚合逻辑，因为 CHI link 是 `sclk` 侧最关键的停钟约束。

### 4.3 CHI system-facing 端口

位置：[verilog/perseus_cb_sys.sv:157](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:157)

外部 CHI 端口包括：

- node/link sideband: `sys_chi_nodeid_i`、`cb_txsactivem0_o`、`sys_rxsactivem0_i`
- link active: `cb_txlinkactivereqm0_o`、`sys_txlinkactiveackm0_i`、`sys_rxlinkactivereqm0_i`、`cb_rxlinkactiveackm0_o`
- TXREQ/TXRSP/TXDAT 输出到 fabric
- RXSNP/RXRSP/RXDAT 从 fabric 输入
- syscoreq/syscoack coherence sideband

内部 CPU half 接口：

- CPU->SYS TX FIFO: `cpu_sys_chi_txreq0_wptrm0_i`、`cpu_sys_chi_txreq0_fifo_datam0_i`，SYS half 输出 `sys_cpu_chi_txreq0_rptrm0_o`
- SYS->CPU RX FIFO: SYS half 输出 `sys_cpu_chi_rxrsp0_wptrm0_o`、`sys_cpu_chi_rxrsp0_fifo_datam0_o`，CPU half 输入 rptr/lcrdv
- pointer reset/powerdown/linkactive req/ack

主要实现：`u_chi0`，实例在 [verilog/perseus_cb_sys.sv:674](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:674)。

SYS half 的 CHI 角色：

- 对 CPU->SYS TX 通道，它是读端：读 CPU half 写入的 async FIFO，然后驱动 CHI fabric TX。
- 对 SYS->CPU RX 通道，它是写端：接收 CHI fabric RX，然后写入 async FIFO 给 CPU half。
- 对 system-facing CHI link，它直接处理 `txlinkactivereq/ack`、`rxlinkactivereq/ack`、`txsactive/rxsactive`。

### 4.4 ATB

位置：[verilog/perseus_cb_sys.sv:357](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:357)

system-facing ATB：

```text
sys_atready
sys_afvalid
cb_atdata
cb_atvalid
cb_atbytes
cb_afready
cb_atid
cb_atwakeup
sys_syncreq
```

CPU half crossing：

```text
cpu_sys_atb_wptr
cpu_sys_atb_fifo_data
sys_cpu_atb_rptr
sys_cpu_atb_flushreq
cpu_sys_atb_flushack
cpu_sys_atb_flushen
cpu_sys_atb_powerdown_qreqn
sys_cpu_atb_powerdown_qacceptn
sys_cpu_atb_powerdown_qdeny
sys_cpu_atb_powerdown_qactive
```

主要实现：`u_atb`，实例在 [verilog/perseus_cb_sys.sv:940](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:940)。

SYS half 的 ATB 角色：

- 它是 CPU->SYS ATB FIFO 的读端。
- 它驱动 external ATB data/valid/id/bytes/wakeup。
- 它处理 system-side `sys_syncreq`，并用 req/ack 跨给 CPU half。
- 它处理 ATB clock Q-channel 和 ATB powerdown accept/deny/active。

### 4.5 AXI-stream 和 SRI/timer 控制

位置：[verilog/perseus_cb_sys.sv:387](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:387)

SYS side stream：

```text
cb_cstvalid_o / cb_cstlast_o / cb_cstdata_o / cb_cstid_o / cb_cstuser_o / sys_cstready_i
sys_sctvalid_i / sys_sctlast_i / sys_sctdata_i / sys_sctid_i / sys_sctuser_i / cb_sctready_o
sys_sctwakeup_i / cb_cstwakeup_o
```

CPU half crossing：

```text
cpu_sys_axistream_cs_wptr
cpu_sys_axistream_cs_fifo_data
sys_cpu_axistream_cs_rptr
sys_cpu_axistream_sc_wptr
sys_cpu_axistream_sc_fifo_data
cpu_sys_axistream_sc_rptr
```

主要实现：`u_axistream`，实例在 [verilog/perseus_cb_sys.sv:860](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:860)。

SYS half 的 AXI-stream 角色：

- 对 CPU->SYS `cst`，SYS half 是 FIFO 读端，输出到 system-facing `cb_cst*`。
- 对 SYS->CPU `sct`，SYS half 是 FIFO 写端，把 system-facing `sys_sct*` 写给 CPU half。
- 它还和 timer block 连接 SRI request/response：`axis_tm_srireq`、`tm_axis_sriresp`。
- 它接收 timer IRQs，再输出 `axis_tm_irq/fiq/virq/vfiq` 给 timer block或后续 CPU-facing interrupt 控制路径。
- 它输出 `cpm_axist_off_noret`、`cpm_axist_semioff_noret`，供 `u_cmpx` 判断 AXI-stream 对低功耗状态的限制。

## 5. 本地组合逻辑

### 5.1 `NUM_THREADS`

位置：[verilog/perseus_cb_sys.sv:448](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:448)

```systemverilog
localparam NUM_THREADS = NUM_CMPXCORES/NUM_CMPXPES;
```

它传给 `u_event`、`u_cmpx`、`u_timers`。和 CPU half 一样，后续学习 complex/timer 模块时需要确认项目对 `NUM_CMPXCORES`、`NUM_CMPXPES` 合法组合的约束。

### 5.2 `DOUBLE_PUMPED_INT`

位置：[verilog/perseus_cb_sys.sv:558](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:558)

```systemverilog
localparam DOUBLE_PUMPED_INT = DOUBLE_PUMPED & ASYNC_BRIDGE;
```

含义：

- `DOUBLE_PUMPED` 只有在 `ASYNC_BRIDGE` 打开时才参与内部 RXRSP mapping。
- 如果不是 async bridge，double-pumped 内部映射没有意义。

### 5.3 RXRSP 四路 mapping

位置：[verilog/perseus_cb_sys.sv:560](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:560)

本文件把 external `sys_rxrsp0..3` 映射到内部命名：

```text
sys_rxrsp00
sys_rxrsp01
sys_rxrsp10
sys_rxrsp11
```

然后 `u_chi0` 按两组传入：

```text
rxrsp0 group = {sys_rxrsp01, sys_rxrsp00}
rxrsp1 group = {sys_rxrsp11, sys_rxrsp10}
```

当 `REPLICATED_RXRSP & ~DOUBLE_PUMPED_INT` 为真时：

```text
sys_rxrsp0 -> 00
sys_rxrsp1 -> 10
sys_rxrsp2 -> 01
sys_rxrsp3 -> 11
```

否则：

```text
sys_rxrsp0 -> 00
sys_rxrsp1 -> 01
sys_rxrsp2 -> 10
sys_rxrsp3 -> 11
```

为什么这么做：

- `REPLICATED_RXRSP` 和 `DOUBLE_PUMPED` 会改变 RXRSP lane 与内部双路结构的对应关系。
- 外部 fabric 仍提供 `rxrsp0..3`，内部 `u_chi0` 需要的是按 `{01,00}`、`{11,10}` 成组的形式。
- 在顶层集成处做 alias，可以让 `u_chi0` 接口保持稳定。

重构约束：

- 这段 mapping 不能随便“按数字顺序美化”，否则不同配置下 RXRSP lane 会错接。
- `cb_rxrsp*lcrdv` 和 `cb_rxrsp*speclcrdv` 必须跟对应 input lane 同步映射。

### 5.4 CHI m1 tie-off

位置：[verilog/perseus_cb_sys.sv:837](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:837)

```systemverilog
assign chi_cpu_wakeupm1    = 1'b0;
assign chi_syscoackm1      = 1'b0;
assign chi_sclk_qactivem1  = 1'b0;
assign chi_sclk_qacceptnm1 = 1'b1;
assign chi_sclk_qdenym1    = 1'b0;
```

含义：

- 本文件只实例化 `u_chi0`。
- m1 作为空 CHI instance，必须表现为“无 wakeup、无 active、不 deny、qacceptn idle high”。
- `u_sys_gluelogic` 会把 m0/m1 聚合，因此空 instance 的 tie-off 必须协议安全。

### 5.5 `sys_cpu_chi_clk_qactive_o` tie-off

位置：[verilog/perseus_cb_sys.sv:843](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:843)

```systemverilog
assign sys_cpu_chi_clk_qactive_o = 1'b0;
```

含义：

- SYS half 没有向 CPU half 声明额外的 CHI clock active。
- CHI `sclk` Q-channel active 在 SYS half 内部通过 `chi_sclk_qactive` 反馈给 `cb_sclkqactive`。
- CPU half 到 SYS half 的 CHI qactive 仍通过 `cpu_sys_chi_clk_qactive_i` 进入 `u_sys_gluelogic`。

### 5.6 AXI-stream payload pack/unpack

位置：[verilog/perseus_cb_sys.sv:845](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:845)

CPU->SYS stream output:

```systemverilog
assign cb_cstid_o = { {(XPT_PEID_W-CPU_PEID_W){1'b0}},
                      cb_cs_payld_o.tid.peid[CPU_PEID_W-1:0],
                      cb_cs_payld_o.tid.pkt_id[PKTID_W-1:0]};
assign cb_cstuser_o = cb_cs_payld_o.tuser[TUSER_W-1:0];
assign cb_cstdata_o = cb_cs_payld_o.tdata[TDATA_W-1:0];
assign cb_cstlast_o = cb_cs_payld_o.tlast;
```

SYS->CPU stream input:

```systemverilog
assign sys_sc_payld_i.tid = { {(XPT_PEID_W-CPU_PEID_W){1'b0}},
                              sys_sctid_i[CPU_PEID_W+PKTID_W-1:0]};
assign sys_sc_payld_i.tuser = sys_sctuser_i[TUSER_W-1:0];
assign sys_sc_payld_i.tdata = sys_sctdata_i[TDATA_W-1:0];
assign sys_sc_payld_i.tlast = sys_sctlast_i;
```

设计原因：

- `u_axistream` 内部统一使用 `xpt_axi_payld_t`。
- 外部 system-facing `cb_cstid_o` 是 `PKTID_W + XPT_PEID_W` 宽。
- SYS->CPU 输入 `sys_sctid_i` 也按 XPT 宽度声明，但本代码只取 `CPU_PEID_W + PKTID_W` 低位并补零，说明 CPU-side PEID 可见宽度仍是约束点。

硬件结果：纯组合补零、字段拼接和截位。

### 5.7 sclk Q-channel 转接

位置：[verilog/perseus_cb_sys.sv:935](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:935)

```systemverilog
assign chi_sclk_qreqn  = sys_sclkqreqn;
assign cb_sclkqacceptn = chi_sclk_qacceptn;
assign cb_sclkqdeny    = chi_sclk_qdeny;
assign cb_sclkqactive  = chi_sclk_qactive;
```

含义：

- `sys_sclkqreqn` 作为 sclk 停钟请求进入 CHI clock control。
- 停钟是否 accept/deny/active 由 CHI SYS side 聚合后返回。
- 这是因为 sclk 下最需要保护的是 CHI link/FIFO/powerdown 状态。

## 6. 子模块功能说明

这是集成层学习的重点。本节不只列实例名，还说明每个子模块的功能和结果。

### 6.1 `u_sys_gluelogic`

实例位置：[verilog/perseus_cb_sys.sv:629](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:629)

功能：

- 在 SYS 域聚合 CHI instance 的 `syscoack`、CPU wakeup、sclk Q-channel accept/deny/active。
- 把 complex power manager 发来的 `cmpx_syscoreq_async` 同步/整理为 `cmpx_syscoreq_sync` 给 CHI。
- 把 CHI 返回的 `chi_syscoackm0` 整理为 `sys_cpu_syscoackm0_o` 给 CPU half。
- 把 `cpu_sys_chi_clk_qactive_i` 分发/整理为 per-CHI active，例如 `cpu_sys_chi_clk_qactivem0`。

为什么放在 SYS half：

- `syscoack`、sclk Q-channel、CHI wakeup 都是 SYS/CHI link 侧语义。
- 多 CHI instance 聚合需要靠近 system-facing CHI link。

结果：

- `u_chi0` 不需要知道全局 `NUM_CHI` 聚合策略。
- `u_cmpx` 和外部 Q-channel 看到的是聚合后的 system-level 状态。

### 6.2 `u_chi0`

实例位置：[verilog/perseus_cb_sys.sv:674](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:674)

功能：

- 驱动 system-facing CHI TXREQ/TXRSP/TXDAT。
- 接收 system-facing RXSNP/RXRSP/RXDAT。
- 处理 CHI link active、txsactive/rxsactive、syscoreq/syscoack。
- 实现 SYS side async FIFO owner：CPU->SYS FIFO 读端，SYS->CPU FIFO 写端。
- 处理 CHI powerdown qreq/qaccept/qdeny/qactive 和 FIFO pointer reset。

为什么放在 SYS half：

- 它直接面对 CHI fabric，所以必须在 `sclk`/system side。
- CHI link deactivate、credit、skid buffer、fabric lcrdv 都属于 system-facing protocol responsibility。

结果：

- CPU half 只需看 `cpu_sys_*`/`sys_cpu_*` crossing，不直接承担 external CHI fabric 时序。
- SYS half 负责把外部 CHI channel 转成 CPU half 可消费的 async FIFO 和 flit/credit 信号。

### 6.3 `u_axistream`

实例位置：[verilog/perseus_cb_sys.sv:860](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:860)

功能：

- 对 CPU->SYS stream，读取 `cpu_sys_axistream_cs_*` FIFO 并输出 `cb_cst*`。
- 对 SYS->CPU stream，接收 `sys_sct*` 并写入 `sys_cpu_axistream_sc_*` FIFO。
- 处理 AXI-stream powerdown、FIFO pointer reset 和 wakeup。
- 连接 timer/SRI 控制面：`axis_tm_srireq`、`tm_axis_sriresp`。
- 接收 timer interrupt 输入，产生 AXI/control 侧 interrupt 输出。
- 生成 `cpm_axist_off_noret`、`cpm_axist_semioff_noret`，告诉 CPM AXI-stream 当前是否限制某些低功耗状态。

为什么放在 SYS half：

- system-facing stream 端口和 timer/SRI 控制面在 SYS/periphclk 侧。
- 它是 SYS->CPU stream 的写端，也是 CPU->SYS stream 的读端。

结果：

- AXI-stream 既承担数据/控制跨域，也参与低功耗约束。

### 6.4 `u_atb`

实例位置：[verilog/perseus_cb_sys.sv:940](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:940)

功能：

- 作为 CPU->SYS ATB FIFO 的读端。
- 驱动 external ATB `cb_atdata/cb_atvalid/cb_atid/cb_atbytes/cb_atwakeup`。
- 处理 `sys_atready/sys_afvalid` 反压。
- 处理 `sys_syncreq` 和 CPU half 的 `syncreq_ack`。
- 处理 ATB flush req/ack。
- 处理 `atclk` Q-channel 和 ATB powerdown qaccept/qdeny/qactive。

为什么放在 SYS half：

- external ATB interface 在 `atclk` 侧。
- trace 输出必须靠近 SoC trace fabric。

结果：

- CPU 侧只负责写 trace FIFO，SYS side 负责把 trace 安全送出并在停钟/flush 时保证一致性。

### 6.5 `u_timestamp`

实例位置：[verilog/perseus_cb_sys.sv:985](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:985)

功能：

- 接收 external `sys_cntvalue_i`、`sys_cntvalue_en_i`。
- 扩展/保持为 full timestamp `sys_cntvalue`。
- 通过 `sys_cpu_timestamp_req/payload` 把 timestamp 送往 CPU half。
- 在 `SPCNT_EN` 使能时，通过 `sys_cpu_spcnt_req/payload` 传送 system physical counter。
- 处理 timestamp/SPCNT powerdown accept。

为什么放在 SYS half：

- system counter 原始值来自 system/peripheral side。
- CPU half 只需要接收最终 timestamp/SPCNT payload。

结果：

- CPU-facing `cb_tsvalueb`、`cb_spcnt` 的数据源来自 SYS half，但更新通过 req/ack 保证跨域可靠。

### 6.6 `u_event`

实例位置：[verilog/perseus_cb_sys.sv:1015](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:1015)

功能：

- 接收 system event `sys_eventi`，发起 `sys_cpu_eventi_req` 给 CPU half。
- 接收 CPU half 的 `cpu_sys_evento_req`，输出 `cb_evento`。
- 处理 `cpu_sys_coreinstrret_req`，输出 `cb_coreinstrret`。
- 处理 VPU/NEON qactive request/ack。
- 根据 timer WFE event、retention allowed、CPM block event 生成 event wake/block 行为。
- 生成 `event_cpu_wakeup` 给 `u_cmpx`。

为什么放在 SYS half：

- system event 输入和 CPU wakeup 策略要结合 CPM/timer 状态。
- event 既是跨域控制，也是低功耗唤醒源。

结果：

- WFE/WFI 唤醒、event powerdown、coreinstrret 跨域都统一接入 SYS power manager。

### 6.7 `u_cmpx`

实例位置：[verilog/perseus_cb_sys.sv:1044](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:1044)

功能：

- SYS side complex power manager。
- 接收 external core P-channel request/pstate。
- 输出 external P-channel accept/deny/active。
- 生成给 CPU half 的 `sys_cpu_idle_preq` 和 `sys_cpu_idle_pstate`。
- 接收 CPU half 的 `cpu_sys_idle_paccept/pdeny/pactive`。
- 处理 complex/core clock Q-channel。
- 处理 VPU qreq、VPU reset、debug recovery、discache invalidate。
- 生成 `cpm_archcgen`、`cpm_archsharedcgen` 给 CRG。
- 管理 timer reset ack、coreinstrrun、fault/error IRQ forwarding。
- 根据 CHI/event/AXI wakeup 和 timer state 决定 wakeup/retention/off 约束。

为什么放在 SYS half：

- external power controller 的 P/Q-channel 请求先到 SYS half。
- CPM 需要结合 system timer、CHI wakeup、AXI wakeup、event wakeup、CPU half 返回的 idle 状态。

结果：

- `u_cmpx` 是 SYS half 的低功耗决策中心。
- 它把系统电源请求翻译成 CPU half idle request，并把 CPU half 的 accept/deny 转回 system-facing response。

### 6.8 `u_timers`

实例位置：[verilog/perseus_cb_sys.sv:1150](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:1150)

功能：

- 接收 timestamp/counter value `sys_cntvalue`。
- 实现 timer SRI request/response。
- 产生 timer interrupt：`ncnthpirq`、`ncnthvirq`、`ncnthpsirq`、`ncnthvsirq`、`ncntpnsirq`、`ncntpsirq`、`ncntvirq`。
- 接收 AXI/control side IRQ inputs：`axis_tm_irq/fiq/virq/vfiq`。
- 生成 timer power control register outputs：`tm0_pwr_ctlr`、`tm1_pwr_ctlr`。
- 输出 timer wakeup/retention related signals：`tm_legacy_irq_wakeup`、`tm_simd_ret_ctrl_change`、`tm_wfe_event`。
- 输出 `tm0_spcnt`、`tm0_spcnten`、`tm0_spcntpct` 给 timestamp/SPCNT path。

为什么放在 SYS half：

- timer register/control plane 和 system counter 都在 periphclk/system side。
- CPM 需要 timer wakeup 和 retention 控制信息。

结果：

- timer 既向 CPU 提供 interrupt/event，也向 CPM 提供能否 retention/off 的辅助信息。

### 6.9 `u_slice`

实例位置：[verilog/perseus_cb_sys.sv:1193](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:1193)

功能：

- 把 SYS DFT controls 转成 `sys_cpu_dft*` 送给 CPU half。
- 同步/切片 `cpu_sys_eventstrmdisable`。
- 转发 `cpu_sys_elastopclock` 到 external `cb_elastopclock`。
- 生成 `force_rcg_enable`，供多个 SYS 子模块避免 clock gating 影响测试/控制行为。

为什么放在 SYS half：

- 这些是 system side 到 CPU half 的 sideband control，不属于 CHI/ATB/AXI 协议本身。
- 集中在 slice 里，避免 DFT/sideband 同步逻辑散落在各功能块。

结果：

- DFT/hold/stretch/reset disable 等控制统一进入 CPU half。
- event stream disable 能被 timer/event 路径安全使用。

### 6.10 `u_sys_crg`

实例位置：[verilog/perseus_cb_sys.sv:1220](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:1220)

功能：

- 生成送往 CPU half 的 per-core clocks/resets。
- 生成 shared clock/reset 和 VPU reset。
- 处理 reset sync done 回传。
- 处理 `cpm_archcgen`、`cpm_archsharedcgen` 到 `sys_cpu_archcgen`。
- 处理 blank request/ack：`crg_blankreq`、`cmpx_blankack`。
- 处理 MBIST reset/request 和 DFT core clock disable。

为什么放在 SYS half：

- SYS half 接收 system reset/MBIST/DFT 原始输入。
- CPM 在 SYS half 产生 clock enable/reset policy。
- CPU half 需要的是已经过 SYS policy 处理后的 clock/reset request。

结果：

- CPU half 的 `u_cpu_crg` 收到的是 SYS side 已经整理好的 clock/reset/control。
- reset/clock/power policy 形成闭环：`u_cmpx` 决策，`u_sys_crg` 生成控制，CPU half 返回 sync done。

## 7. 本文件的真实寄存器/FSM 边界

本文件没有本地 `always_ff`、`always_comb`。本地综合结果主要是：

- RXRSP lane mapping 组合连线。
- CHI m1 idle tie-off。
- AXI-stream payload pack/unpack。
- sclk Q-channel 转接。
- 子模块实例。

真实寄存器/FSM 在：

- `perseus_cb_sys_cmpx.sv`: SYS CPM、P-channel/Q-channel、VPU、debug recovery、wakeup/reset。
- `perseus_cb_sys_chi.sv`: SYS CHI link/channel/async FIFO/powerdown。
- `perseus_cb_sys_crg.sv`: SYS-to-CPU clock/reset generation。
- `perseus_cb_sys_timers.sv`: timer registers/IRQ/SRI。
- `perseus_cb_sys_event.sv`: event req/ack/wakeup/qactive。
- `perseus_cb_sys_timestamp.sv`: timestamp/SPCNT transfer FSM。
- `perseus_cb_sys_atb.sv`: ATB FIFO/flush/syncreq/powerdown。
- `perseus_cb_sys_axistream.sv`: AXI-stream FIFO/control/SRI bridge。
- `perseus_cb_sys_slice.sv`: DFT/eventstream sideband slice。
- `perseus_cb_sys_gluelogic.sv`: CHI aggregation registers.

## 8. 为什么这么设计

### 8.1 SYS half 靠近外部 power controller

P-channel/Q-channel 的外部发起方在 system side。把 CPM 放在 SYS half，可以直接处理：

- external `sys_core*preq/pstate`
- external `sys_*clkqreqn`
- system timer wakeup
- CHI fabric activity
- AXI/ATB wakeup

然后再用 `sys_cpu_idle_*` 请求 CPU half 参与决策。

### 8.2 CHI fabric 侧和 CPU 侧解耦

SYS half 对接 external CHI link，CPU half 对接 CPU CHI port。中间用 async FIFO 和 link/control sideband 分离。

好处：

- external CHI timing 留在 `sclk`。
- CPU CHI timing 留在 `sharedclk`。
- powerdown drain、pointer reset、credit 都能按方向清晰验证。

### 8.3 timer/event/AXI 控制路径集中在 periphclk

timer、SRI、event、AXI-stream control 多数属于 peripheral/system control plane。集中在 SYS half 可以减少跨域点，让 CPU half 只接收已打包好的 req/ack/payload。

### 8.4 集成层只做结构，不做深行为

优点：

- 层次边界清楚。
- 子模块可独立验证。
- 顶层连线更适合 CDC/low-power review。

代价：

- 集成层文件较长。
- 单看本文件无法知道每个 FSM 状态转移，必须继续进入子模块。

## 9. 最终硬件行为

综合后，`perseus_cb_sys` 本层主要生成：

- 组合 lane mapping 和 payload packing。
- 常量 tie-off。
- SYS side 子模块实例。

从系统行为看：

- 外部 CHI fabric 的 TX/RX 通过 `u_chi0` 和 CPU half async FIFO 互通。
- 外部 ATB 通过 `u_atb` 读取 CPU trace FIFO 并送出。
- 外部 AXI-stream 通过 `u_axistream` 和 CPU half 双向 FIFO 互通。
- system counter/timer/event 通过 `u_timestamp`、`u_timers`、`u_event` 送到 CPU half。
- system power requests 由 `u_cmpx` 变成 CPU idle/reset/power requests，并根据 CPU half 返回决定 accept/deny。
- SYS CRG 根据 CPM 和 reset/test 输入产生 CPU half clock/reset/control。

## 10. 重构不变量

1. RXRSP mapping 不能脱离 `REPLICATED_RXRSP` 和 `DOUBLE_PUMPED_INT` 条件。
2. `cb_rxrsp*lcrdv` 必须和对应 `sys_rxrsp*flit` lane 同步映射。
3. CPU->SYS CHI FIFO 在 SYS half 必须是读端，输出 `sys_cpu_chi_tx*_rptr`。
4. SYS->CPU CHI FIFO 在 SYS half 必须是写端，输出 `sys_cpu_chi_rx*_wptr/fifo_data`。
5. `sclk` Q-channel 必须经过 CHI SYS side active/accept/deny，不应直接常量 accept。
6. m1 tie-off 必须保持“空闲且不阻塞”的语义。
7. `u_cmpx` 必须继续接收 CHI/event/AXI/timer wakeup 信息，否则 P-channel accept/deny 会失真。
8. `u_sys_crg` 和 `u_cmpx` 的 `crg_blankreq/cmpx_blankack` 不能断开。
9. AXI-stream payload pack/unpack 的 PEID 补零和截位不能随意改。
10. timer/SRI path 中 `axis_tm_srireq` 和 `tm_axis_sriresp` 必须保持一一对应 core index。

## 11. 建议波形/debug 信号

SYS P/Q-channel:

```text
sys_core0preq_i
sys_core0pstate_i
cb_core0paccept_o
cb_core0pdeny_o
cb_core0pactive_o
sys_complexclkqreqn_i
cb_complexclkqacceptn_o
cb_complexclkqdeny_o
cb_complexclkqactive_o
```

SYS->CPU idle/reset:

```text
sys_cpu_idle_preq
sys_cpu_idle_pstate
cpu_sys_idle_paccept
cpu_sys_idle_pdeny
sys_cpu_idle_reset_req
cpu_sys_idle_reset_ack
sys_cpu_archcgen
cpu_sys_reset_sync_done
```

CHI CPU->SYS:

```text
cpu_sys_chi_txreq0_wptrm0_i
sys_cpu_chi_txreq0_rptrm0_o
cpu_sys_chi_txreq0flitvm0_i
cb_txreq0flitvm0_o
sys_txreq0lcrdvm0_i
sys_cpu_chi_txreq0lcrdvm0_o
```

CHI SYS->CPU:

```text
sys_rxrsp0flitvm0_i
sys_rxrsp00flitvm0
sys_cpu_chi_rxrsp0_wptrm0_o
cpu_sys_chi_rxrsp0_rptrm0_i
sys_cpu_chi_rxrsp0flitvm0_o
cpu_sys_chi_rxrsp0lcrdvm0_i
```

ATB:

```text
cpu_sys_atb_wptr
sys_cpu_atb_rptr
cb_atvalid
sys_atready
sys_syncreq
sys_cpu_atb_syncreq_req
cpu_sys_atb_syncreq_ack
```

AXI-stream:

```text
cpu_sys_axistream_cs_wptr
sys_cpu_axistream_cs_rptr
cb_cstvalid_o
sys_cstready_i
sys_sctvalid_i
cb_sctready_o
sys_cpu_axistream_sc_wptr
cpu_sys_axistream_sc_rptr
```

timer/event:

```text
sys_cntvalue_i
sys_cntvalue_en_i
sys_cpu_timestamp_req
cpu_sys_timestamp_ack
sys_cpu_eventi_req
cpu_sys_eventi_ack
cpu_sys_evento_req
sys_cpu_evento_ack
tm_wfe_event
event_cpu_wakeup
```

## 12. 自检问题

1. `perseus_cb_sys` 和 `perseus_cb_cpu` 的职责差异是什么？
2. 为什么 SYS half 是 CHI TX FIFO 的读端、RX FIFO 的写端？
3. `REPLICATED_RXRSP & ~DOUBLE_PUMPED_INT` 时 RXRSP lane mapping 有什么变化？
4. 为什么 `sclk` Q-channel 通过 CHI 聚合，而不是直接接外部 accept？
5. `u_cmpx` 为什么需要 timer、event、AXI、CHI wakeup 信号？
6. `u_sys_crg` 为什么需要 CPU half 返回的 reset sync done？
7. `u_axistream` 为什么同时连接 AXI-stream FIFO 和 timer SRI？
8. `u_timers` 输出的 timer wakeup/retention 信息会影响哪个模块？
9. `sys_cpu_chi_clk_qactive_o` 在本层为什么被 tie 0？CPU->SYS 的 CHI qactive 又从哪里进入？
10. 下一步深入时，你想先拆 SYS side CPM `perseus_cb_sys_cmpx.sv`，还是先拆 CPU/SYS CHI 子模块？

## 13. 本模块学习边界

本篇已经完成：

- `perseus_cb_sys` 的系统侧集成定位。
- 端口族和 crossing 方向。
- 本地组合逻辑和 tie-off 的设计含义。
- 每个 SYS 子模块的功能说明、放置原因和结果。
- 低功耗/CDC/CHI/ATB/AXI/timer/event 的系统级连接契约。

还没有展开：

- `perseus_cb_sys_cmpx.sv` 的 CPM/P-channel/Q-channel FSM。
- `perseus_cb_sys_chi.sv` 的 CHI channel async 逻辑。
- `perseus_cb_sys_crg.sv` 的 reset/clock/blankreq 细节。
- timer/event/timestamp/AXI/ATB 子模块内部状态机。

这些应作为后续模块逐个学习。
