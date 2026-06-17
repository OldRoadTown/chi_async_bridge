# 02 - perseus_cb_cpu

本篇学习 `verilog/perseus_cb_cpu.sv`。

结论：`perseus_cb_cpu` 是 Perseus CPU Bridge 的 CPU/complex 时钟域半桥集成层。它不是单个 CPU core，也不是所有 CPU 域逻辑的最终实现文件；它把 CPU-facing 端口、来自 SYS half 的跨域信号、CPU 域低功耗/复位/CHI/ATB/AXI-stream/event/timestamp 子模块连接起来。

和 `perseus_cb_top` 一样，本文件本身没有 `always` block，没有本地 FSM。它只有少量组合 `assign` 和一个 generate flatten。真正寄存器、同步器、FIFO、FSM 在它实例化的子模块中。

## 1. 模块定位

源码位置：

- module 声明：[verilog/perseus_cb_cpu.sv:21](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:21)
- 参数宏：[verilog/perseus_cb_cpu.sv:24](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:24)
- 端口区：[verilog/perseus_cb_cpu.sv:26](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:26)
- 内部信号区：[verilog/perseus_cb_cpu.sv:416](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:416)
- 子模块实例区：[verilog/perseus_cb_cpu.sv:552](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:552)

在上一级 `perseus_cb_top` 中，`perseus_cb_cpu` 被实例化为 `u_cpu`，位置是 [verilog/perseus_cb_top.sv:652](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_top.sv:652)。

结构视图：

```text
perseus_cb_cpu
  u_cpu_crg       clocks/resets/reset sync
  u_slice         DFT/MBIST/VPU/discache/IRQ/eventstream simple slice
  u_cmpx          complex idle, WFI/WFE, P-channel, powerdown orchestration
  u_cpu_gluelogic CHI multi-instance glue/aggregation
  u_chi0          CPU-facing CHI bridge half
  u_axistream     CPU-side AXI-stream async half
  u_atb           CPU-side ATB async half
  u_timestamp     timestamp/SPCNT request capture
  u_event         event/coreinstrret/VPU qactive event logic
```

本文件的核心价值是建立 CPU 域各子模块之间的责任边界。

## 2. 解决什么问题

`perseus_cb_cpu` 解决的是 CPU half 内部的集成问题：

1. 接收 `complexclk` 和 SYS 侧送来的 CPU clock/reset 控制，输出真正给 CPU complex 的 `coreclk`、`sharedclk`、`warmreset_n`、`dbgreset_n`。
2. 接收 CPU-facing CHI TX/RX flit/credit/link 信号，接到 `perseus_cb_cpu_chi`。
3. 维护 CPU 端的 async FIFO owner 关系：CPU->SYS FIFO 写端、SYS->CPU FIFO 读端。
4. 把 WFI/WFE、idle、debug no powerdown、warm reset request、P-channel 结果交给 `perseus_cb_cpu_cmpx`。
5. 把 ATB、AXI-stream、event、timestamp/SPCNT 等 CPU 域功能各自接到独立子模块。
6. 汇总各功能块的 Q-channel/powerdown 状态，交给 complex power/idle 控制。

硬件结果：CPU half 成为“CPU 域资源拥有者”。它负责告诉 SYS half：CPU 域是否 idle、是否可以停钟/断电、FIFO 是否 drain、reset 是否同步完成、CPU-facing flit 是否已经消费。

## 3. 参数来源

本模块用宏 `PERSEUS_CB_CPU_PARAM_DECL` 声明参数，位置：[verilog/perseus_cb_cpu.sv:24](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:24)。

宏定义在 [verilog/perseus_cb_params.sv:87](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:87)，包括：

- topology: `CMPXABLE`、`NUM_CHI`、`NUM_CMPXCORES`、`NUM_CMPXPES`
- CHI CPU-facing width: `TXREQ_CPU_FLIT_WIDTH`、`RXDAT_CPU_FLIT_WIDTH` 等
- CHI internal FIFO width: `TXREQ_INT_FLIT_WIDTH`、`RXDAT_INT_FLIT_WIDTH` 等
- CDC behavior: `ASYNC_BRIDGE`、`CPU_SYNC_LEVELS`、`SYS_SYNC_LEVELS`
- FIFO depth: `TXREQ_FIFO_DEPTH`、`RXRSP_FIFO_DEPTH`、`AXI_STREAM_FIFO_DEPTH`、`ATB_FIFO_DEPTH`
- features: `DOUBLE_PUMPED`、`REPLICATED_RXRSP`、`SPCNT_EN`
- protocol width: `PA_W`、`CPU_DATA_W`、`SPCNT_WIDTH`

为什么用宏而不是直接在文件里列参数：

- CPU half、SYS half、CHI 子模块、async 子模块共享大量参数。
- 宏保证声明集合在多个模块中一致，减少漏传参数。
- 顶层仍会显式传入 localparam，因此最终配置由 `perseus_cb_top` 统一决定。

## 4. 端口分组

### 4.1 clock/reset 输入输出

位置：[verilog/perseus_cb_cpu.sv:26](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:26)

输入：

```text
complexclk
sys_cpu_clk[NUM_CMPXCORES-1:0]
sys_cpu_sharedclk
sys_cpu_sharedvpuclk
sys_cpu_ncomplexporeset
sys_cpu_ncomplexreset
sys_cpu_nsharedporeset
sys_cpu_nsharedreset
sys_cpu_nvpureset
```

输出：

```text
coreclk[NUM_CMPXCORES-1:0]
sharedclk
sharedvpuclk
warmreset_n[NUM_CMPXCORES-1:0]
dbgreset_n[NUM_CMPXCORES-1:0]
sharedwarmreset_n
shareddbgreset_n
sharedvpureset_n
cpu_sys_reset_sync_done
cpu_sys_sharedreset_sync_done
cpu_sys_vpureset_sync_done
```

责任归属：

- `perseus_cb_cpu_crg` 真正处理 clock/reset，实例在 [verilog/perseus_cb_cpu.sv:1200](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:1200)。
- `perseus_cb_cpu` 只负责把来自 SYS half 的 clock/reset 控制接进去，并把结果输出到 CPU complex。

为什么这部分在 CPU half：

- reset 同步完成信号必须在 CPU clock domain 观察。
- WFX 状态会影响 clock gating，`u_cpu_crg` 需要 `wfx_qstate_run`。
- DFT/MBIST 对 reset/clock 有覆盖路径，必须靠近 CRG。

### 4.2 DFT/MBIST/slice 类控制

位置：[verilog/perseus_cb_cpu.sv:51](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:51)

SYS->CPU 输入：

```text
sys_cpu_dftcgen
sys_cpu_dftrstdisable[1:0]
sys_cpu_dftcoreclkdisable
sys_cpu_dftramhold
sys_cpu_dftmcphold
sys_cpu_dftholddisable
sys_cpu_dftstretchclkbypass
sys_cpu_mbistreq
sys_cpu_nmbistreset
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

实现位置：

- `u_slice` 负责大部分 DFT/MBIST/control slice，实例在 [verilog/perseus_cb_cpu.sv:1144](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:1144)。
- `u_cpu_crg` 也接收 DFT/MBIST，因为 clock/reset 生成必须受测试控制影响。

关键点：

- `cb_dftrstdisable` 是 1 bit，输入 `sys_cpu_dftrstdisable` 是 2 bit。实际选择在 `perseus_cb_cpu_slice.sv`，不是本文件硬编码。
- `dftcgen` 是内部版本，很多子模块用它做 clock gating/test override。
- `force_rcg_enable` 来自 slice/CRG 相关路径，用于强制 enable RCG，避免测试或特定状态下 clock 被错误关闭。

### 4.3 WFI/WFE/idle/P-channel

位置：[verilog/perseus_cb_cpu.sv:70](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:70)

CPU 输入：

```text
cpu_wfireq
cpu_wfereq
cpu_wfxwake
cpu_intfidle
cpu_dbgidle
cpu_sharedintfidle
cpu_shareddbgidle
cpu_warmrstreq
cpu_dbgnopwrdwn
```

CB 输出给 CPU：

```text
cb_wfiack
cb_wfeack
cb_wfxqreqn
cb_thread_nwarmrst
cb_thread_pwrdwn_status
```

与 SYS half 的内部握手：

```text
sys_cpu_idle_preq
sys_cpu_idle_pstate
cpu_sys_idle_paccept
cpu_sys_idle_pdeny
cpu_sys_idle_pactive_run
cpu_sys_idle_pactive_warmrst
cpu_sys_idle_dbgnopwrdwn
cpu_sys_idle_wfireqn
cpu_sys_idle_wfereq
cpu_sys_wfx_qstate_run
cpu_sys_wfx_qstate_run_ns
sys_cpu_idle_reset_req
cpu_sys_idle_reset_ack
```

主要实现模块：`u_cmpx`，实例在 [verilog/perseus_cb_cpu.sv:988](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:988)。

理解方式：

- SYS half 发出目标 idle/power state request。
- CPU half 判断 CPU 是否真的满足 WFI/WFE、debug idle、interface idle、ATB/CHI/AXI/event/timestamp drain 条件。
- 如果满足，`cpu_sys_idle_paccept` 返回 accept。
- 如果不满足，`cpu_sys_idle_pdeny` 返回 deny。

顶层 `perseus_cb_cpu` 不直接判断 accept/deny，它只是把所有资源状态接进 `u_cmpx`。

### 4.4 CHI CPU-facing 端口

位置：[verilog/perseus_cb_cpu.sv:200](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:200)

CPU 发向 CHI/SYS 的通道：

```text
cpu_txreq0flitpendm0_i / cpu_txreq0flitvm0_i / cpu_txreq0flitm0_i / cb_txreq0lcrdvm0_o
cpu_txrsp0flitpendm0_i / cpu_txrsp0flitvm0_i / cpu_txrsp0flitm0_i / cb_txrsp0lcrdvm0_o
cpu_txdat0flitpendm0_i / cpu_txdat0flitvm0_i / cpu_txdat0flitm0_i / cb_txdat0lcrdvm0_o
```

SYS/CHI 返回给 CPU 的通道：

```text
cb_rxsnp0flitpendm0_o / cb_rxsnp0flitvm0_o / cb_rxsnp0flitm0_o / cpu_rxsnp0lcrdvm0_i
cb_rxrsp0flitpendm0_o / cb_rxrsp0flitvm0_o / cb_rxrsp0flitm0_o / cpu_rxrsp0lcrdvm0_i
cb_rxrsp1flitpendm0_o / cb_rxrsp1flitvm0_o / cb_rxrsp1flitm0_o / cpu_rxrsp1lcrdvm0_i
cb_rxdat0flitpendm0_o / cb_rxdat0flitvm0_o / cb_rxdat0flitm0_o / cpu_rxdat0lcrdvm0_i
```

实现模块：`u_chi0`，实例在 [verilog/perseus_cb_cpu.sv:575](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:575)。

方向不变量：

- CPU->SYS TX 通道：CPU half 是 FIFO 写端，输出 `cpu_sys_chi_tx*_wptr` 和 `cpu_sys_chi_tx*_fifo_data`。
- SYS->CPU RX 通道：CPU half 是 FIFO 读端，输出 `cpu_sys_chi_rx*_rptr` 和 `cpu_sys_chi_rx*lcrdv`。
- `lcrdv` 是接收端释放 credit 的信号，方向常常和 flit 数据方向相反。

### 4.5 CHI link/powerdown/reset sideband

位置：[verilog/perseus_cb_cpu.sv:240](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:240)

主要信号：

```text
cpu_sys_chi_txsactivem0_o
sys_cpu_syscoackm0_i
cpu_sys_syscoreqm0_o
sys_cpu_chi_rxlinkactivereqm0_i
sys_cpu_chi_txlinkactiveackm0_i
cpu_sys_chi_txlinkactivereqm0_o
cpu_sys_chi_rxlinkactiveackm0_o
cpu_sys_chi_powerdown_qreqnm0_o
sys_cpu_chi_powerdown_qacceptnm0_i
sys_cpu_chi_powerdown_qactivem0_i
sys_cpu_chi_powerdown_qdenym0_i
sys_cpu_chi_fifo_ptr_reset_reqm0_i
cpu_sys_chi_fifo_ptr_reset_ackm0_o
cpu_sys_chi_fifo_ptr_reset_reqm0_o
sys_cpu_chi_fifo_ptr_reset_ackm0_i
```

这些不是普通 flit 数据，而是 CHI link/低功耗/FIFO reset 控制。设计上把它们和 flit FIFO 分开，是为了：

- link active 可以先于 flit 数据控制链路状态。
- powerdown 可以要求 drain FIFO 后再停。
- pointer reset 必须独立握手，不能靠数据 valid 间接推断。

### 4.6 ATB trace

位置：[verilog/perseus_cb_cpu.sv:338](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:338)

CPU-facing ATB：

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

内部 CDC FIFO：

```text
cpu_sys_atb_wptr
cpu_sys_atb_fifo_data
sys_cpu_atb_rptr
cpu_sys_atb_fifo_ptr_reset_req
sys_cpu_atb_fifo_ptr_reset_ack
```

实现模块：`u_atb`，实例在 [verilog/perseus_cb_cpu.sv:854](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:854)。

CPU half 的角色：

- 接收 CPU trace flit。
- 写入 CPU->SYS ATB FIFO。
- 根据 SYS 返回的 rptr 判断 FIFO 空间。
- 响应 SYS 发来的 flush/syncreq。
- 输出 CPU 侧 ATB clock/powerdown qactive 给 complex idle 控制。

### 4.7 AXI-stream

位置：[verilog/perseus_cb_cpu.sv:369](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:369)

CPU->SYS stream：

```text
cpu_cstvalid_i
cpu_cstdata_i
cpu_cstlast_i
cpu_cstuser_i
cpu_cstid_i
cb_cstready_o
cpu_sys_axistream_cs_wptr
cpu_sys_axistream_cs_fifo_data
sys_cpu_axistream_cs_rptr
```

SYS->CPU stream：

```text
cb_sctvalid_o
cb_sctdata_o
cb_sctlast_o
cb_sctuser_o
cb_sctid_o
cpu_sctready_i
sys_cpu_axistream_sc_wptr
sys_cpu_axistream_sc_fifo_data
cpu_sys_axistream_sc_rptr
```

实现模块：`u_axistream`，实例在 [verilog/perseus_cb_cpu.sv:760](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:760)。

本文件中有 AXI payload 打包/解包组合逻辑：

- CPU-facing `cpu_axi_tid_t` 宽度较小。
- XPT/internal `xpt_axi_tid_t` 宽度较大。
- CPU->SYS 时把 CPU PEID 前面补零，形成 XPT PEID 宽度。
- SYS->CPU 时截回 CPU 需要的低位 ID。

代码位置：

- pack: [verilog/perseus_cb_cpu.sv:743](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:743)
- unpack: [verilog/perseus_cb_cpu.sv:750](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:750)

硬件结果：这里会综合成纯组合连线/补零/截位，不产生寄存器。

### 4.8 event/timestamp/SPCNT

event 端口位置：[verilog/perseus_cb_cpu.sv:171](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:171)

timestamp/SPCNT 端口位置：[verilog/perseus_cb_cpu.sv:404](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:404)

实现模块：

- `u_event`: [verilog/perseus_cb_cpu.sv:948](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:948)
- `u_timestamp`: [verilog/perseus_cb_cpu.sv:913](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:913)

event 方向：

- SYS->CPU: `sys_cpu_eventi_req`，CPU half ack 为 `cpu_sys_eventi_ack`，输出 `cb_eventi`。
- CPU->SYS: `cpu_evento`，CPU half 发出 `cpu_sys_evento_req`，SYS half ack 为 `sys_cpu_evento_ack`。
- CPU retired instruction event: `cpu_coreinstrret` -> `cpu_sys_coreinstrret_req`。

timestamp/SPCNT 方向：

- SYS 发 `sys_cpu_timestamp_req` 和 `sys_cpu_timestamp_payload`。
- CPU half 输出 `cb_tsvalueb` 和 `cb_tsvalueb_en`。
- CPU half 返回 `cpu_sys_timestamp_ack`。
- 如果 `SPCNT_EN` 使能，`sys_cpu_spcnt_payload` 会更新 `cb_spcnt`、`cb_spcnten`、`cb_spcntpct`。

为什么这些功能独立成模块：

- 都涉及跨域 req/ack。
- 都需要 low-power qactive/qacceptn 配合。
- event 还会影响 WFE wake/block，timestamp/SPCNT 影响 CPU architected counter 可见值。

## 5. 内部信号和局部组合逻辑

### 5.1 `NUM_THREADS`

位置：[verilog/perseus_cb_cpu.sv:416](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:416)

```systemverilog
localparam NUM_THREADS = NUM_CMPXCORES/NUM_CMPXPES;
```

这个 localparam 只传给 `u_cmpx`。不要在不了解项目参数约束前改动它。直觉上线程数经常和 PE/core 比例有关，但这里代码明确写成 `NUM_CMPXCORES/NUM_CMPXPES`，后续学习 `perseus_cb_cpu_cmpx` 时需要确认项目对 `NUM_CMPXCORES` 和 `NUM_CMPXPES` 的合法组合约束。

### 5.2 CHI drain 聚合

位置：[verilog/perseus_cb_cpu.sv:541](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:541)

```systemverilog
logic [NUM_CHI-1:0] tx_drain_ready_int;
logic       tx_drain_ready;
assign tx_drain_ready = &tx_drain_ready_int[NUM_CHI-1:0];
```

含义：

- 每个 CHI instance 返回一个 `tx_drain_ready_int[i]`。
- 只有所有 CHI instance 都 ready，整体 `tx_drain_ready` 才为 1。
- `u_cmpx` 用这个信号判断 shared flush/powerdown 是否可以继续。

硬件结果：综合为一个 `NUM_CHI` 输入 AND-reduction。

为什么要这样：

- 低功耗/flush 不能只看某一路 CHI drain。
- 任意一个 CHI TX 仍有在途数据，都可能导致断电后协议丢包。

### 5.3 CHI m1 tie-off

位置：[verilog/perseus_cb_cpu.sv:728](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:728)

```systemverilog
assign chi_clk_qacceptnm1 = 1'b1;
assign chi_clk_qactivem1  = 1'b0;
assign cpu_sys_chi_clk_qactivem1 = 1'b0;
assign chi_clk_qdenym1    = 1'b0;
assign chi_linkactive_stopm1  = 1'b1;
assign chi_cpu_powerdown_qactivem1  = 1'b0;
assign chi_cpu_powerdown_qacceptnm1 = 1'b1;
assign chi_cpu_powerdown_qdenym1    = 1'b0;
assign chi_sys_powerdown_qactivem1  = 1'b0;
assign chi_sys_powerdown_qacceptnm1 = 1'b1;
assign chi_sys_powerdown_qdenym1    = 1'b0;
```

含义：

- 本文件只实例化 `u_chi0`。
- `m1` 相关信号用常量表示“无活动、可接受停钟/低功耗、无 deny、link 已 stop”。
- 这些常量仍会被 `u_cpu_gluelogic`/`u_cmpx` 聚合，因此必须给出协议安全的 idle 值。

为什么不能随意 tie 成 0 或 1：

- `qacceptn` 是低有效 accept，空闲运行态应为 1。
- `qactive` 表示有活动，空实例应为 0。
- `qdeny` 表示拒绝请求，空实例应为 0。
- `chi_linkactive_stop` 最终要 AND 聚合，空实例应贡献 1，表示它不阻塞 link stop。

### 5.4 AXI-stream payload pack/unpack

位置：[verilog/perseus_cb_cpu.sv:743](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:743)

CPU->SYS:

```systemverilog
assign cpu_cs_payld_i.tid = { {(XPT_PEID_W-CPU_PEID_W){1'b0}},
                              cpu_cstid_i[CPU_PEID_W+PKTID_W-1:0]};
assign cpu_cs_payld_i.tuser = cpu_cstuser_i[TUSER_W-1:0];
assign cpu_cs_payld_i.tdata = cpu_cstdata_i[TDATA_W-1:0];
assign cpu_cs_payld_i.tlast = cpu_cstlast_i;
```

SYS->CPU:

```systemverilog
assign cb_sctid_o   = cb_sc_payld_o.tid[CPU_PEID_W+PKTID_W-1:0];
assign cb_sctuser_o = cb_sc_payld_o.tuser[TUSER_W-1:0];
assign cb_sctdata_o = cb_sc_payld_o.tdata[TDATA_W-1:0];
assign cb_sctlast_o = cb_sc_payld_o.tlast;
```

设计原因：

- `u_axistream` 内部使用 `xpt_axi_payld_t`，它带 `XPT_PEID_W` 宽度的 PEID。
- CPU-facing ID 只有 `CPU_PEID_W + PKTID_W`。
- 从 CPU 到 SYS 时要扩展到 XPT 格式；从 SYS 到 CPU 时只保留 CPU 能理解的字段。

重构约束：

- 不能直接把 `cpu_cstid_i` 赋给 `xpt` 的 `tid`，否则 PEID 高位宽度不匹配。
- 不能把 `cb_sc_payld_o.tid` 全宽输出到 CPU 侧，CPU-facing port 宽度较小。

### 5.5 MPMM/PDP state flatten

位置：[verilog/perseus_cb_cpu.sv:755](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:755)

```systemverilog
for(genvar pe = 0; pe < NUM_CMPXCORES; pe++) begin : g_flatten_mpmm
  assign cb_mpmmstate[(pe*2)+:2] = cb_mpmmstate_2d[pe];
  assign cb_pdpstate [(pe*4)+:4] = cb_pdpstate_2d [pe];
end
```

`u_axistream` 输出二维数组：

```text
cb_mpmmstate_2d[NUM_CMPXCORES][1:0]
cb_pdpstate_2d[NUM_CMPXCORES][3:0]
```

顶层端口需要扁平向量：

```text
cb_mpmmstate[(NUM_CMPXCORES*2)-1:0]
cb_pdpstate[(NUM_CMPXCORES*4)-1:0]
```

硬件结果：纯连线重排。

重构约束：`(pe*2)+:2` 和 `(pe*4)+:4` 的方向定义了 core index 到 bit slice 的映射，软件/验证如果按该顺序解码，就不能随便改成反向拼接。

## 6. 子模块逐个理解

### 6.1 `u_cpu_gluelogic`

实例位置：[verilog/perseus_cb_cpu.sv:552](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:552)

输入来自整体 idle/control：

```text
idle_sysclk_req
idle_syscoh_handshake
```

输出到 CHI m0/m1：

```text
idle_sysclk_reqm0
idle_syscoh_handshakem0
idle_sysclk_reqm1
idle_syscoh_handshakem1
```

聚合回来：

```text
cpu_sys_chi_clk_qactivem0
cpu_sys_chi_clk_qactivem1
cpu_sys_chi_clk_qactive_o
chi_linkactive_stopm0
chi_linkactive_stopm1
chi_linkactive_stop
```

设计作用：

- 当 `NUM_CHI > 1` 时，对多个 CHI instance 做分发和聚合。
- 当只有一路 CHI 时，m1 tie-off 不应影响 m0。
- `cpu_sys_chi_clk_qactive_o` 是给 SYS half 的整体 CHI clock active 指示。

### 6.2 `u_chi0`

实例位置：[verilog/perseus_cb_cpu.sv:575](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:575)

责任：

- CPU-facing CHI flit/credit/link。
- CPU->SYS TXREQ/TXRSP/TXDAT async FIFO 写端。
- SYS->CPU RXSNP/RXRSP/RXDAT async FIFO 读端。
- CHI link active 和 powerdown handshake。
- CHI FIFO pointer reset req/ack。
- CHI drain ready。

关键连接：

- CPU TXREQ 输入接到 `cpu_txreqflit*`，输出 `cb_txreqlcrdv`。
- SYS->CPU RXRSP FIFO data/wptr 输入，CPU 侧输出 rptr/lcrdv。
- CPU->SYS TX FIFO data/wptr 输出，SYS 侧 rptr/lcrdv 输入。

为什么 `u_chi0` 接 `sharedclk` 而不是 per-core `coreclk`：

- CHI interface 属于 CPU complex/shared coherency boundary，不是某个单 core 的局部时钟。
- 它需要和 shared reset、shared low-power 状态配合。

### 6.3 `u_axistream`

实例位置：[verilog/perseus_cb_cpu.sv:760](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:760)

责任：

- CPU->SYS control stream 写端。
- SYS->CPU control stream 读端。
- AXI-stream powerdown/clock qactive。
- PMU snapshot、debug/security/IRQ control outputs。
- 输出 `axist_dbgidle`、`axist_intfidle` 给 complex idle 判断。

为什么 AXI-stream 模块还输出 IRQ/debug/security 类信号：

- 在该设计中，这些控制信息通过 AXI-stream/SRI 类控制路径到达 CPU half。
- `u_axistream` 解出控制 payload 后，直接产生 CPU-facing sideband。

### 6.4 `u_atb`

实例位置：[verilog/perseus_cb_cpu.sv:854](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:854)

责任：

- CPU trace 输入打入 ATB async FIFO。
- 处理 ATB flush/syncreq。
- 输出 ATB clock/powerdown active/accept/deny。
- 接收 `idle_atb_wfxreq` 和 `idle_sysclk_req`，配合低功耗。

为什么 ATB 要独立：

- ATB 有自己的 trace ready/valid/flush/sync 语义。
- trace 数据不能和 CHI/AXI-stream 共用 FIFO，否则 low-power drain 条件会混乱。

### 6.5 `u_timestamp`

实例位置：[verilog/perseus_cb_cpu.sv:913](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:913)

责任：

- 捕获 SYS half 发来的 timestamp payload。
- 输出 `cb_tsvalueb`、`cb_tsvalueb_en`。
- 在 `SPCNT_EN` 打开时输出 `cb_spcnt`、`cb_spcnten`、`cb_spcntpct`。
- 维护 timestamp powerdown handshake。

关键理解：

- timestamp 是 SYS->CPU 的控制信息，不能假设两个域同频同相。
- 用 `sys_cpu_timestamp_req`/`cpu_sys_timestamp_ack` 保证更新可见。

### 6.6 `u_event`

实例位置：[verilog/perseus_cb_cpu.sv:948](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:948)

责任：

- SYS->CPU event 输入和 CPU->SYS event 输出。
- `cpu_coreinstrret` 跨域请求。
- WFE event block。
- VPU/NEON qactive request/ack。
- event clock/powerdown qactive。

为什么 event 要参与低功耗：

- WFE/WFI 和 event wakeup 直接相关。
- 如果 event 正在跨域传输，不能随便关掉 event clock。
- VPU qactive 也通过 event 相关路径进入 aggregate idle 判断。

### 6.7 `u_cmpx`

实例位置：[verilog/perseus_cb_cpu.sv:988](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:988)

这是 CPU half 内最重要的复杂控制模块之一，后续应单独学习。

它接收：

- CPU idle/WFI/WFE/debug/warm reset request。
- SYS half P-channel request 和 pstate。
- CHI/ATB/AXI/event/timestamp clock/powerdown qactive/accept/deny。
- reset sync、timer reset、syscoh handshake。
- flush core/shared flcore handshake。

它输出：

- `cpu_sys_idle_paccept`、`cpu_sys_idle_pdeny`。
- `cb_wfiack`、`cb_wfeack`。
- `cb_wfxqreqn`。
- `idle_sysclk_req`。
- `idle_syscoh_handshake`。
- 各功能块的 qreqn。
- `tx_drain_request`。
- `idle_linkdeactivation_req`。

本文件层面要掌握的重点：

- `u_cmpx` 是 CPU 域低功耗编排中心。
- 它不自己完成 CHI/ATB/AXI drain，而是向各子模块发 qreq/drain request，再看它们返回 accept/deny/active。
- 它决定 CPU half 是否可以向 SYS half 回复 P-channel accept。

### 6.8 `u_slice`

实例位置：[verilog/perseus_cb_cpu.sv:1144](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:1144)

责任：

- DFT/MBIST/control 信号切片。
- interrupt/error/fault 信号同步或转换。
- VPU/NEON Q-channel 简单转换。
- `cpu_eventstrmdisable` 转为 `cpu_sys_eventstrmdisable`。
- `sys_cpu_discacheinvld` 转为 `cb_discacheinvld`。

为什么叫 slice：

- 它不像 `u_cmpx` 那样是复杂状态机中心，也不像 `u_chi0` 那样是协议桥。
- 它更像一组 CPU-facing sideband 的同步/整形/简单寄存器切片。

### 6.9 `u_cpu_crg`

实例位置：[verilog/perseus_cb_cpu.sv:1200](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:1200)

责任：

- 生成/选择 `coreclk`、`sharedclk`、`sharedvpuclk`。
- 生成 `warmreset_n`、`dbgreset_n`、`sharedwarmreset_n`、`shareddbgreset_n`、`sharedvpureset_n`。
- 处理 DFT clock disable、MBIST reset、reset sync done。
- 根据 `ASYNC_BRIDGE` 和 `CMPXABLE` 选择不同 clock/reset 结构。

为什么 CRG 放在 CPU half 最后实例化也没问题：

- SystemVerilog 连接是并发 elaboration，不按文本顺序执行。
- `sharedclk` 在前面被多个模块连接，但实际硬件连接由 elaboration 统一解析。

## 7. 本文件的真实寄存器/FSM 边界

对 `perseus_cb_cpu.sv` 搜索可以确认：本文件没有 `always_ff`、`always_comb`，只有组合 `assign` 和实例化。

但它实例化的子模块有大量寄存器/FSM：

- `perseus_cb_cpu_cmpx.sv`: complex power/idle 主 FSM、debug recovery、flush FSM。
- `perseus_cb_cpu_chi.sv`: CHI async TX/RX、credit、link active、drain。
- `perseus_cb_cpu_crg.sv`: reset synchronizer、clock/reset generation。
- `perseus_cb_cpu_atb.sv`: ATB FIFO/flush/syncreq/powerdown。
- `perseus_cb_cpu_axistream.sv`: AXI-stream FIFO 和控制 payload。
- `perseus_cb_cpu_event.sv`: event req/ack、qactive。
- `perseus_cb_cpu_timestamp.sv`: timestamp/SPCNT capture。
- `perseus_cb_cpu_slice.sv`: sideband synchronizer/register slice。
- `perseus_cb_cpu_gluelogic.sv`: CHI aggregate glue。

学习时不要把这些子模块的行为硬塞进 `perseus_cb_cpu.sv`。本文件要吃透的是“谁连谁、谁拥有哪个方向、哪些信号用于低功耗编排”。

## 8. 为什么这么设计

### 8.1 CPU half 集中管理 CPU 域资源

CPU 域能可靠判断：

- CPU 是否 `intfidle`/`dbgidle`。
- CPU 是否发出 WFI/WFE。
- CPU trace 是否仍有数据。
- CPU-facing CHI credit 是否释放。
- CPU reset 是否同步完成。

这些信息如果放到 SYS half 判断，需要大量跨域采样，风险更高。因此 CPU half 先在本域收敛，再用明确的 `cpu_sys_*` 握手返回 SYS half。

### 8.2 功能块独立，低功耗集中编排

CHI、ATB、AXI-stream、event、timestamp 都有自己的 qactive/powerdown 条件。把它们各自做成模块，再由 `u_cmpx` 集中编排，优点是：

- 单个功能块可以独立验证。
- complex power FSM 不需要知道每个 FIFO 的内部实现。
- qreq/qaccept/qdeny/qactive 语义统一，方便低功耗验证。

### 8.3 CPU-facing payload 在边界打包

AXI-stream ID 宽度在 CPU-facing 和 XPT/internal 格式不同。边界处打包/解包有两个好处：

- 子模块内部只处理统一 payload 类型。
- 外部端口仍保持 CPU 侧真实接口宽度。

### 8.4 空 CHI instance 必须协议安全 tie-off

m1 tie-off 不是随便填常数，而是按低功耗/clock/link 语义给出“空闲且不阻塞”的值。这样聚合逻辑可以统一处理 `NUM_CHI`，而不用每条路径都写特殊 case。

## 9. 最终硬件行为

综合后，`perseus_cb_cpu` 本身主要贡献：

- 组合 AND reduction：`tx_drain_ready`。
- CHI m1 tie-off 常量网络。
- AXI-stream payload 补零/截位/字段连线。
- MPMM/PDP state flatten 连线。
- 9 个 CPU 域子模块实例。

不会在本文件层级生成独立寄存器或 FSM。

最终从系统行为看：

- CPU TX CHI flit 被 `u_chi0` 接收并写入 CPU->SYS async 通道。
- SYS 返回的 RX CHI flit 被 `u_chi0` 从 SYS->CPU async 通道取出并送给 CPU。
- CPU trace 被 `u_atb` 写入 ATB async FIFO。
- CPU/SYS AXI-stream 由 `u_axistream` 维护双向 FIFO。
- SYS event/timestamp/SPCNT 通过 req/ack 更新到 CPU 域。
- `u_cmpx` 根据所有功能块状态决定 CPU complex 是否能接受低功耗请求。
- `u_cpu_crg` 输出 CPU complex 最终 clock/reset。

## 10. 重构不变量

1. `cpu_sys_*` 和 `sys_cpu_*` 方向不能改反。
2. CPU->SYS FIFO 的 `wptr/fifo_data` 必须由 CPU half 产生。
3. SYS->CPU FIFO 的 `rptr/lcrdv` 必须由 CPU half 产生。
4. `tx_drain_ready` 必须是所有有效 CHI instance 的 AND 聚合。
5. 空 CHI m1 的 `qacceptn/qactive/qdeny/linkactive_stop` tie-off 必须符合协议 idle 语义。
6. AXI-stream `tid` 扩展必须保留 `XPT_PEID_W-CPU_PEID_W` 的高位补零。
7. `cb_sctid_o` 只能输出 CPU-facing 宽度。
8. `cb_mpmmstate`、`cb_pdpstate` 的 flatten bit order 不能随意反转。
9. `u_cmpx` 必须看到 CHI/ATB/AXI/event/timestamp 的 qactive/accept/deny，否则低功耗 accept 会失真。
10. `u_cpu_crg` 的 reset sync done 输出必须继续回到 SYS half，不能在本层吞掉。

## 11. 建议波形/debug 信号

先看 CPU half 总体低功耗：

```text
sys_cpu_idle_preq
sys_cpu_idle_pstate
cpu_sys_idle_paccept
cpu_sys_idle_pdeny
cpu_sys_idle_pactive_run
cpu_sys_idle_pactive_warmrst
idle_sysclk_req
idle_syscoh_handshake
tx_drain_request
tx_drain_ready
```

看 CHI CPU->SYS：

```text
cpu_txreq0flitvm0_i
cb_txreq0lcrdvm0_o
cpu_sys_chi_txreq0_wptrm0_o
sys_cpu_chi_txreq0_rptrm0_i
cpu_sys_chi_txreq0flitvm0_o
sys_cpu_chi_txreq0lcrdvm0_i
```

看 CHI SYS->CPU：

```text
sys_cpu_chi_rxrsp0_wptrm0_i
cpu_sys_chi_rxrsp0_rptrm0_o
sys_cpu_chi_rxrsp0flitvm0_i
cb_rxrsp0flitvm0_o
cpu_rxrsp0lcrdvm0_i
cpu_sys_chi_rxrsp0lcrdvm0_o
```

看 ATB：

```text
cpu_atvalid
cb_atready
cpu_sys_atb_wptr
sys_cpu_atb_rptr
sys_cpu_atb_flushreq
cpu_sys_atb_flushack
cpu_sys_atb_clk_qactive
```

看 AXI-stream：

```text
cpu_cstvalid_i
cb_cstready_o
cpu_sys_axistream_cs_wptr
sys_cpu_axistream_cs_rptr
sys_cpu_axistream_sc_wptr
cpu_sys_axistream_sc_rptr
cb_sctvalid_o
cpu_sctready_i
```

看 reset/clock：

```text
complexclk
sys_cpu_clk
coreclk
sharedclk
sys_cpu_ncomplexreset
warmreset_n
dbgreset_n
cpu_sys_reset_sync_done
cpu_sys_sharedreset_sync_done
```

## 12. 自检问题

1. `perseus_cb_cpu` 是 CPU core 顶层吗？它真正实例化了哪些 CPU 域桥模块？
2. 为什么本文件没有本地 FSM，但仍然是 CPU half 的关键模块？
3. CPU->SYS CHI TXREQ 的 data/wptr/rptr 分别由谁产生？
4. SYS->CPU CHI RXRSP 的 data/wptr/rptr 分别由谁产生？
5. `tx_drain_ready = &tx_drain_ready_int` 为什么必须是 AND？
6. m1 CHI tie-off 中为什么 `qacceptn=1`、`qactive=0`、`qdeny=0`、`linkactive_stop=1`？
7. AXI-stream `cpu_cs_payld_i.tid` 为什么要补零？
8. `u_cmpx` 为什么必须接收 ATB/AXI/event/timestamp/CHI 的 qactive？
9. `u_cpu_crg` 为什么需要 `wfx_qstate_run`？
10. 下一步深入时，你更想先拆 `u_cmpx` 的低功耗 FSM，还是先拆 `u_chi0` 的 CHI async 通路？

## 13. 本模块学习边界

本篇已经完成的是：

- `perseus_cb_cpu` 的模块定位。
- CPU half 的端口族和方向。
- 9 个子模块的责任划分。
- 本文件少量组合逻辑的硬件含义。
- CPU half 对 CDC、low-power、reset、CHI/ATB/AXI/event/timestamp 的集成契约。

还没有展开的是：

- `perseus_cb_cpu_cmpx.sv` 的 complex power FSM。
- `perseus_cb_cpu_chi.sv` 的 CHI async TX/RX 和 credit 逻辑。
- `perseus_cb_cpu_crg.sv` 的 reset/clock gating 细节。
- ATB/AXI/event/timestamp 子模块内部寄存器和 FSM。

这些应作为后续模块继续逐个学习。
