# 12 - perseus_cb_cpu_axistream / perseus_cb_sys_axistream

结论：AXI-stream 通路是 Perseus CPU Bridge 的低带宽控制面跨域通路。它不是高吞吐数据搬运路径，而是用两个单 lane async FIFO 承载 CPU->SYS 的 `CS` 控制包和 SYS->CPU 的 `SC` 控制包；FIFO wrapper 负责 CDC、ready/valid 和低功耗 drain，两端的 `axistream_*_ctl` 负责把 packet id 解成 PMU snapshot、IRQ、SRI、低功耗过滤和错误响应等本地行为。

这一课重点看这些文件：

- [verilog/perseus_cb_cpu_axistream.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_axistream.sv:20)
- [verilog/perseus_cb_sys_axistream.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_axistream.sv:20)
- [verilog/perseus_cb_axi_channel_async_tx.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axi_channel_async_tx.sv:22)
- [verilog/perseus_cb_axi_channel_async_rx.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axi_channel_async_rx.sv:22)
- [verilog/perseus_cb_async_axi_in.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_axi_in.sv:22)
- [verilog/perseus_cb_async_axi_out.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_axi_out.sv:22)
- [verilog/perseus_cb_axistream_cpu_ctl.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:20)
- [verilog/perseus_cb_axistream_sys_ctl.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:20)
- [verilog/perseus_cb_axistream_slverr.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_slverr.sv:20)
- [verilog/perseus_cb_axistream_arb.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_arb.sv:20)

## 1. 这个模块解决什么问题

CPU half 和 SYS half 在不同 clock/power/reset 边界上，但它们需要交换很多控制信息：

- CPU 发起的控制包要到 SYS side，例如 system register/timer register 访问。
- SYS 发来的控制包要到 CPU side，例如 IRQ 状态、debug/security/static config、PMU snapshot 请求。
- CPU local IRQ 状态变化要回报到 SYS side。
- SYS timer IRQ 状态变化要回报到 CPU side。
- 低功耗或 reset 过程中，某些包不能继续进入目标 core，需要 drop 或生成 slave error。

如果每一种控制信息都单独做 CDC，会有很多零散同步器、ack、状态机和低功耗 drain 条件。AXI-stream 通路的作用是把这些小控制信息统一打成 `xpt_axi_payld_t` packet，通过两个 async FIFO 跨域。

硬件上得到的结果是：

- CDC 边界固定为两个 FIFO：`CS` 和 `SC`。
- packet 类型由 `tid.pkt_id` 标识。
- packet 目标由 `tid.peid` 标识。
- 多种控制事件共用同一套 ready/valid、低功耗、pointer reset 机制。

## 2. 它在系统里的位置

整体拓扑：

```text
CPU-facing control stream
  cpu_cs_payld_i / cpu_cstvalid_i
        |
        v
perseus_cb_axistream_cpu_ctl
        |
        v
CPU CS TX async FIFO half
        |
        | cpu_sys_cs_wptr_o / cpu_sys_cs_fifo_data_o / sys_cpu_cs_rptr_i
        v
SYS CS RX async FIFO half
        |
        v
perseus_cb_axistream_sys_ctl
        |
        v
system-facing CS stream / timer SRI


system-facing SC stream / timer SRI response
        |
        v
perseus_cb_axistream_sys_ctl
        |
        v
SYS SC TX async FIFO half
        |
        | sys_cpu_sc_wptr_o / sys_cpu_sc_fifo_data_o / cpu_sys_sc_rptr_i
        v
CPU SC RX async FIFO half
        |
        v
perseus_cb_axistream_cpu_ctl
        |
        v
CPU-facing SC stream and CPU sideband controls
```

名字可以这样记：

- `CS`：CPU to SYS，CPU 侧写，SYS 侧读。
- `SC`：SYS to CPU，SYS 侧写，CPU 侧读。

CPU wrapper 的方向在端口上很清楚：

- CPU-facing `SC` 输出：`cb_sc_payld_o`、`cb_sctvalid_o`、`cpu_sctready_i`，见 [verilog/perseus_cb_cpu_axistream.sv:39](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_axistream.sv:39)。
- CPU-facing `CS` 输入：`cpu_cs_payld_i`、`cpu_cstvalid_i`、`cb_cstready_o`，见 [verilog/perseus_cb_cpu_axistream.sv:43](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_axistream.sv:43)。
- CPU->SYS FIFO：`cpu_sys_cs_wptr_o`、`cpu_sys_cs_fifo_data_o`、`sys_cpu_cs_rptr_i`，见 [verilog/perseus_cb_cpu_axistream.sv:47](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_axistream.sv:47)。
- SYS->CPU FIFO：`sys_cpu_sc_wptr_i`、`sys_cpu_sc_fifo_data_i`、`cpu_sys_sc_rptr_o`，见 [verilog/perseus_cb_cpu_axistream.sv:51](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_axistream.sv:51)。

SYS wrapper 的方向正好相反：

- system-facing `SC` 输入：`sys_sc_payld_i`、`sys_sctvalid_i`、`cb_sctready_o`，见 [verilog/perseus_cb_sys_axistream.sv:42](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_axistream.sv:42)。
- system-facing `CS` 输出：`cb_cs_payld_o`、`cb_cstvalid_o`、`sys_cstready_i`，见 [verilog/perseus_cb_sys_axistream.sv:46](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_axistream.sv:46)。
- CPU->SYS FIFO 输入：`cpu_sys_cs_wptr_i`、`cpu_sys_cs_fifo_data_i`、`sys_cpu_cs_rptr_o`，见 [verilog/perseus_cb_sys_axistream.sv:53](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_axistream.sv:53)。
- SYS->CPU FIFO 输出：`sys_cpu_sc_wptr_o`、`sys_cpu_sc_fifo_data_o`、`cpu_sys_sc_rptr_i`，见 [verilog/perseus_cb_sys_axistream.sv:57](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_axistream.sv:57)。

## 3. Payload 格式

AXI-stream 控制包使用 `xpt_axi_payld_t`：

```systemverilog
typedef struct packed {
  xpt_axi_tid_t       tid   ;
  logic [TDATA_W-1:0] tdata ;
  logic [TLAST_W-1:0] tlast ;
  logic [TUSER_W-1:0] tuser ;
} xpt_axi_payld_t;
```

定义位置在 [verilog/perseus_cb_pkg.sv:445](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:445)。位宽来自：

- `TDATA_W = 16`，见 [verilog/perseus_cb_pkg.sv:348](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:348)。
- `TLAST_W = 1`，见 [verilog/perseus_cb_pkg.sv:351](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:351)。
- `TUSER_W = 3`，见 [verilog/perseus_cb_pkg.sv:352](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:352)。
- `PKTID_W = 6`，见 [verilog/perseus_cb_pkg.sv:353](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:353)。
- `XPT_PEID_W = 3`，见 [verilog/perseus_cb_pkg.sv:355](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:355)。
- `AXI_DATA_W = XPT_PEID_W + PKTID_W + TDATA_W + TLAST_W + TUSER_W`，见 [verilog/perseus_cb_pkg.sv:358](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:358)。

所以默认 FIFO payload 宽度是 `3 + 6 + 16 + 1 + 3 = 29` bit。两个 wrapper 也都把 `PERSEUS_AXI_SC_FIFO_WIDTH` 和 `PERSEUS_AXI_CS_FIFO_WIDTH` 写成同一表达式，CPU 侧见 [verilog/perseus_cb_cpu_axistream.sv:23](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_axistream.sv:23)，SYS 侧见 [verilog/perseus_cb_sys_axistream.sv:23](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_axistream.sv:23)。

字段语义：

| 字段 | 含义 |
| --- | --- |
| `tid.peid` | 目标 PE/core 编号，用于 per-core/per-PE 解码 |
| `tid.pkt_id` | packet 类型，例如 `IRQ`、`PMUSNAPSHOT`、`CB_SYSREG_R/W`、`SB_CORE_FLUSH` |
| `tdata` | 每拍 16-bit 数据，长事务靠多拍传输 |
| `tlast` | packet 最后一拍 |
| `tuser` | 错误/来源/响应属性等 sideband |

## 4. CPU wrapper 主结构

`perseus_cb_cpu_axistream` 是 CPU 时钟域的半边。它内部不是一个大 FSM，而是五块：

1. `perseus_cb_async_cpu_pwrctl`
2. `perseus_cb_async_tx_pwrdn`
3. `perseus_cb_async_rx_pwrdn`
4. `u_cs_tx`：CPU->SYS FIFO TX
5. `u_sc_rx`：SYS->CPU FIFO RX
6. `perseus_cb_axistream_cpu_ctl`

### 4.1 CPU pwrctl

CPU 侧用 `perseus_cb_async_cpu_pwrctl`，实例在 [verilog/perseus_cb_cpu_axistream.sv:152](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_axistream.sv:152)。

这里 `CHANNELS=1`，因为 AXI-stream wrapper 自己只维护一组 TX/RX 活跃状态。它连接：

- 本地 clock Q-channel：`clk_qreqn_i`、`clk_qacceptn_o`、`clk_qdeny_o`、`clk_qactive_o`。
- CPU powerdown Q-channel：`cpu_powerdown_qreqn_i`、`cpu_powerdown_qacceptn_o`、`cpu_powerdown_qdeny_o`、`cpu_powerdown_qactive_o`。
- SYS powerdown Q-channel：`sys_powerdown_qreqn_i`、`sys_powerdown_qacceptn_o`、`sys_powerdown_qdeny_o`、`sys_powerdown_qactive_o`。
- CPU->SYS async powerdown request：`cpu_sys_powerdown_qreqn_o`。
- FIFO/adapter 活跃信号：`in_qactive`、`tx_qactive`、`rx_qactive`、`out_qactive`。

注意它不是 CHI pwrctl。AXI-stream 没有 CHI link active 退链语义，所以这里的 `cpu_txsactive`、`idle_syscoh_handshake`、`cpu_etmenabled` 都接常量 0，见 [verilog/perseus_cb_cpu_axistream.sv:190](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_axistream.sv:190)。

### 4.2 TX/RX powerdown

TX powerdown 实例在 [verilog/perseus_cb_cpu_axistream.sv:197](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_axistream.sv:197)，参数是：

- `CHANNELS=1`
- `SYS_CHI=0`
- `CPU_DOMAIN=1`

`SYS_CHI=0` 是关键：这条路径复用 async powerdown 骨架，但关闭 CHI linkactive 相关行为。可以看到 linkactive 相关端口基本接常量或 unused，例如 `txlinkactiveack=1'b0`、`rxlinkactivereq=1'b0`、`linkdeactivation_req=1'b0`，见 [verilog/perseus_cb_cpu_axistream.sv:219](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_axistream.sv:219)。

RX powerdown 实例在 [verilog/perseus_cb_cpu_axistream.sv:232](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_axistream.sv:232)，它处理读指针 reset：

- `rx_wptr_sync_zero`
- `block_fifo_output_pwrdn`
- `fifo_reset_rptr`
- `sys_cpu_fifo_ptr_reset_req_i`
- `cpu_sys_fifo_ptr_reset_ack_o`

### 4.3 CPU CS TX 和 SC RX

CPU->SYS 的 `CS` 方向由 `u_cs_tx` 写 FIFO，实例在 [verilog/perseus_cb_cpu_axistream.sv:248](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_axistream.sv:248)：

- 输入：`cs_valid`、`cs_payload`、`cs_ready`
- FIFO 输出：`cpu_sys_cs_wptr_o`、`cpu_sys_cs_fifo_data_o`
- 远端读指针：`sys_cpu_cs_rptr_i`

SYS->CPU 的 `SC` 方向由 `u_sc_rx` 读 FIFO，实例在 [verilog/perseus_cb_cpu_axistream.sv:274](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_axistream.sv:274)：

- FIFO 输入：`sys_cpu_sc_wptr_i`、`sys_cpu_sc_fifo_data_i`
- 本地读指针输出：`cpu_sys_sc_rptr_o`
- 输出：`sc_valid`、`sc_payload`、`sc_ready`

这两个信号组再进入 `perseus_cb_axistream_cpu_ctl`，实例在 [verilog/perseus_cb_cpu_axistream.sv:299](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_axistream.sv:299)。

## 5. SYS wrapper 主结构

`perseus_cb_sys_axistream` 是 SYS 时钟域的半边。结构和 CPU wrapper 对称，但角色相反：

- 读 CPU->SYS 的 `CS` FIFO。
- 写 SYS->CPU 的 `SC` FIFO。
- 接 system-facing AXI-stream。
- 接 timer/SRI/IRQ 和 SYS low-power 状态。

### 5.1 SYS pwrctl

SYS 侧用 `perseus_cb_async_sys_pwrctl`，实例在 [verilog/perseus_cb_sys_axistream.sv:139](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_axistream.sv:139)。这里参数是：

- `CHANNELS=1`
- `SYS_CHI=0`
- `SYNC_LEVELS=SYNC_LEVELS`

这解释了为什么前面会看到两个 pwrctl 模块：

- CPU half 用 `perseus_cb_async_cpu_pwrctl`，因为 CPU side 要聚合 CPU local powerdown、SYS powerdown、CPU->SYS powerdown request 以及 CPU idle 相关约束。
- SYS half 用 `perseus_cb_async_sys_pwrctl`，因为 SYS side 要响应来自 CPU half 的 `cpu_sys_powerdown_qreqn_i`，同时管理 system-facing clock Q-channel 和 wakeup。

对 AXI-stream 来说，`SYS_CHI=0`，所以 `linkactive_stop` 接 0，`linkdeactivation_req` unused，见 [verilog/perseus_cb_sys_axistream.sv:156](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_axistream.sv:156)。这和 CHI channel 的 SYS pwrctl 不同：CHI 的 SYS pwrctl 还要处理 CHI link deactivation；AXI-stream 只需要 drain FIFO/adapter。

SYS 侧还有一个醒 CPU 的输出：`cpu_wakeup_o`，由 SYS pwrctl 产生，连接点见 [verilog/perseus_cb_sys_axistream.sv:155](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_axistream.sv:155)。`clust_clk_qactive` 使用 `sys_sctwakeup_i`，见 [verilog/perseus_cb_sys_axistream.sv:154](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_axistream.sv:154)。

### 5.2 SYS CS RX 和 SC TX

SYS 侧 `CS` RX 实例在 [verilog/perseus_cb_sys_axistream.sv:233](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_axistream.sv:233)：

- FIFO 输入：`cpu_sys_cs_wptr_i`、`cpu_sys_cs_fifo_data_i`
- 本地读指针输出：`sys_cpu_cs_rptr_o`
- 输出给 SYS control：`cs_valid`、`cs_payload`、`cs_ready`

SYS 侧 `SC` TX 实例在 [verilog/perseus_cb_sys_axistream.sv:258](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_axistream.sv:258)：

- 输入：`sc_valid`、`sc_payload`、`sc_ready`
- FIFO 输出：`sys_cpu_sc_wptr_o`、`sys_cpu_sc_fifo_data_o`
- 远端读指针：`cpu_sys_sc_rptr_i`

SYS control 实例在 [verilog/perseus_cb_sys_axistream.sv:284](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_axistream.sv:284)。它把 CDC 后的 AXI-stream packet 和 timer/SRI/IRQ 逻辑接在一起。

另一个小细节：`cb_cstwakeup_o = cb_cstvalid_o`，见 [verilog/perseus_cb_sys_axistream.sv:136](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_axistream.sv:136)。也就是说 system-facing CS valid 本身就足以作为 wakeup 指示。

## 6. AXI TX wrapper：valid/ready 到 async_tx

`perseus_cb_axi_channel_async_tx` 的职责是把 AXI-stream-like 输入变成 `perseus_cb_async_tx` 能接受的形式。

模块端口包括：

- 输入侧：`avalid`、`adata`、`aready`
- FIFO 侧：`wptr`、`fifo_data`、`rptr`
- powerdown/clock：`block_fifo_input_pwrdn`、`block_interface_cg`、`fifo_reset_wptr`
- 活跃状态：`tx_qactive`、`in_qactive`

端口定义见 [verilog/perseus_cb_axi_channel_async_tx.sv:25](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axi_channel_async_tx.sv:25)。

内部有两层：

1. `perseus_cb_async_axi_in`，把 AXI valid/data 映射成 async FIFO 的 `valid[1:0]`、`payload0/1`，见 [verilog/perseus_cb_axi_channel_async_tx.sv:64](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axi_channel_async_tx.sv:64)。
2. `perseus_cb_async_tx`，真正写 FIFO、维护写指针、同步读指针、产生 full/empty/qactive，见 [verilog/perseus_cb_axi_channel_async_tx.sv:77](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axi_channel_async_tx.sv:77)。

`perseus_cb_async_axi_in` 非常薄：

- `aready = ~fifo_full[0]`，见 [verilog/perseus_cb_async_axi_in.sv:40](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_axi_in.sv:40)。
- `valid = {1'b0, avalid}`，见 [verilog/perseus_cb_async_axi_in.sv:42](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_axi_in.sv:42)。
- `payload0 = adata`，`payload1 = payload0`，见 [verilog/perseus_cb_async_axi_in.sv:43](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_axi_in.sv:43)。
- `in_qactive = avalid`，见 [verilog/perseus_cb_async_axi_in.sv:46](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_axi_in.sv:46)。
- `input_empty = ~avalid`，见 [verilog/perseus_cb_async_axi_in.sv:48](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_axi_in.sv:48)。

重点：这是单 lane wrapper。`valid[1]` 恒为 0，`payload1` 只是镜像 `payload0`，没有 CHI 那种 double-pumped 两拍并发语义。

TX wrapper 的 gated clock 使能是：

```systemverilog
rcg_en = tx_qactive | in_qactive | fifo_reset_wptr | force_rcg_enable;
```

代码见 [verilog/perseus_cb_axi_channel_async_tx.sv:100](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axi_channel_async_tx.sv:100)。这说明 TX clock 只要在以下情况打开：

- 输入 valid 活跃。
- FIFO TX 内部还有活动。
- 正在 reset 写指针。
- 外部强制打开。

## 7. AXI RX wrapper：async_rx pulse 到 AXI hold-valid

`perseus_cb_axi_channel_async_rx` 的职责是把 `perseus_cb_async_rx` 的读出 pulse 转成标准的 valid/ready hold 行为。

模块端口包括：

- FIFO 侧：`wptr`、`fifo_data`、`rptr`
- 输出侧：`aready`、`avalid`、`adata`
- powerdown/clock：`block_fifo_output_pwrdn`、`block_interface_cg`、`fifo_reset_rptr`
- 活跃状态：`rx_qactive`、`out_qactive`

端口定义见 [verilog/perseus_cb_axi_channel_async_rx.sv:25](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axi_channel_async_rx.sv:25)。

内部也是两层：

1. `perseus_cb_async_rx` 从 FIFO 中读出 `payload0`，产生 `valid[0]`，见 [verilog/perseus_cb_axi_channel_async_rx.sv:64](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axi_channel_async_rx.sv:64)。
2. `perseus_cb_async_axi_out` 把 `valid[0]` capture 进 `valid_q/cdc_fifo_payload`，对下游保持 `avalid`，见 [verilog/perseus_cb_axi_channel_async_rx.sv:87](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axi_channel_async_rx.sv:87)。

`perseus_cb_async_axi_out` 的核心逻辑：

- `valid_en = valid[0] | valid_q`，见 [verilog/perseus_cb_async_axi_out.sv:55](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_axi_out.sv:55)。
- `valid_in = valid[0] | (valid_q & ~aready)`，见 [verilog/perseus_cb_async_axi_out.sv:57](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_axi_out.sv:57)。
- `avalid = valid_q`，见 [verilog/perseus_cb_async_axi_out.sv:59](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_axi_out.sv:59)。
- payload 在 `valid[0]` 时被捕获，见 [verilog/perseus_cb_async_axi_out.sv:62](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_axi_out.sv:62)。
- `ready = ~valid_q | aready`，见 [verilog/perseus_cb_async_axi_out.sv:73](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_axi_out.sv:73)。
- `out_qactive = valid_q`，见 [verilog/perseus_cb_async_axi_out.sv:75](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_axi_out.sv:75)。

这个 `ready = ~valid_q | aready` 很重要：输出寄存器空，或者下游愿意接收时，RX FIFO 才能继续 pop。这样 async FIFO 的短 pulse 被转换成不会丢数据的 AXI-style hold-valid。

RX wrapper 的 gated clock 使能是：

```systemverilog
rx_rcg_en = rx_qactive | out_qactive | fifo_reset_rptr | force_rcg_enable;
```

代码见 [verilog/perseus_cb_axi_channel_async_rx.sv:102](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axi_channel_async_rx.sv:102)。

## 8. CPU control：perseus_cb_axistream_cpu_ctl

CPU control 模块是 CPU half AXI-stream 的语义层。它处理三类事情：

1. 从 `SC` 流中消费 SYS->CPU 本地控制包，例如 `IRQ` 和 `PMUSNAPSHOT`。
2. 把 CPU 本地事件打成 `CS` 包发回 SYS，例如 CPU local IRQ 变化、PMU snapshot ack。
3. 根据 low-power/reset 状态过滤、drop 或生成 slave error。

端口分成几组：

- PMU snapshot：`cpu_pmusnapshotack_i`、`cb_pmusnapshotreq_o`，见 [verilog/perseus_cb_axistream_cpu_ctl.sv:32](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:32)。
- CPU local IRQ 输入：`cpu_ntrbirq_i`、`cpu_npmbirq_i`、`cpu_ncommirq_i`、`cpu_npmuirq_i`、`cpu_nvcpumntirq_i`，见 [verilog/perseus_cb_axistream_cpu_ctl.sv:35](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:35)。
- CPU-facing IRQ/config 输出：`cb_nfiq_o`、`cb_nirq_o`、`cb_nvfiq_o`、`cb_nvirq_o`、`cb_dispblk_o`、`cb_pdpstate_o`、`cb_mpmmstate_o`、`cb_mpmmen_o`、`cb_eladisable_o`、`cb_dbgen_o`、`cb_spiden_o`，见 [verilog/perseus_cb_axistream_cpu_ctl.sv:41](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:41)。
- `CS` 输入/输出 stream，见 [verilog/perseus_cb_axistream_cpu_ctl.sv:55](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:55)。
- `SC` 输入/输出 stream，见 [verilog/perseus_cb_axistream_cpu_ctl.sv:63](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:63)。
- AXI idle/low-power 状态：`axist_dbgidle`、`axist_intfidle`、`idle_axist_off_noret`、`idle_axist_semioff_noret`、`idle_axist_dbgrecov`、`warmreset_core_logical`，见 [verilog/perseus_cb_axistream_cpu_ctl.sv:70](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:70)。

### 8.1 warm reset idle override

CPU control 先对 `idle_axist_off_noret` 和 `idle_axist_semioff_noret` 做 warm reset 期间的保护：

- `warmreset_core_logical_d1`
- `warmreset_core_logical_rise`
- `warmreset_core_logical_fall`
- `idle_off_override_q`
- `axist_off_noret_qual`
- `axist_semioff_noret_qual`

逻辑见 [verilog/perseus_cb_axistream_cpu_ctl.sv:155](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:155)。效果是：warm reset 边沿附近，不直接把 low-power off 状态暴露给 AXI-stream packet filter，避免 reset 过程中的短暂状态让控制包被错误 drop/slverr。

### 8.2 SC packet filter/slverr

CPU control 实例化 `perseus_cb_axistream_slverr`，位置见 [verilog/perseus_cb_axistream_cpu_ctl.sv:177](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:177)。

CPU 侧配置：

- `HOLD_PASS=1`
- `FILTER_STATIC_CFG=1`
- `GEN_INTFIDLE=1`

它输出：

- `sc_pkt_slverr`
- `sc_pkt_drop`
- `sc_pkt_pass`
- `slverr_buf_val`
- `slverr_payld`
- `axist_dbgidle`
- `axist_intfidle`

CPU control 用 `sc_tvalid_i_qual = sc_tvalid_i & sc_pkt_pass` 得到允许继续处理的 `SC` 包，见 [verilog/perseus_cb_axistream_cpu_ctl.sv:206](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:206)。

### 8.3 PMU snapshot 请求和 ack

SYS 发来的 `PMUSNAPSHOT` 包被 CPU control 消费，不一定继续转发给 CPU-facing stream。

请求识别条件：

```systemverilog
sc_tvalid_i_qual
&& sc_payld_i.tid.pkt_id == PMUSNAPSHOT
&& sc_payld_i.tid.peid == core
```

代码见 [verilog/perseus_cb_axistream_cpu_ctl.sv:214](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:214)。请求寄存在 `sc_pmureq_q`，输出为 `cb_pmusnapshotreq_o`，见 [verilog/perseus_cb_axistream_cpu_ctl.sv:278](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:278)。

CPU 的 ack 输入是 `cpu_pmusnapshotack_i`，但低功耗状态会影响它是否更新。`cpu_pmuack_in` 逻辑见 [verilog/perseus_cb_axistream_cpu_ctl.sv:233](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:233)。当 ack 变化时，`cpu_pmuack_create` 触发一个回包，见 [verilog/perseus_cb_axistream_cpu_ctl.sv:248](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:248)。

回包 payload：

- `tid.pkt_id = PMUSNAPSHOT`
- `tid.peid = core`
- `tdata[0] = cpu_pmuack_q[core]`
- `tlast = 1`
- `tuser = 0`

代码见 [verilog/perseus_cb_axistream_cpu_ctl.sv:270](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:270)。

### 8.4 SYS->CPU IRQ/config 解码

`IRQ` 包在 CPU control 中被解成 CPU-facing interrupt/debug/static config sideband。

识别条件是：

```systemverilog
sc_irq_en = sc_tvalid_i_qual & (sc_payld_i.tid.pkt_id == IRQ)
```

代码见 [verilog/perseus_cb_axistream_cpu_ctl.sv:280](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:280)。

`sc_irq_q` 保存 active-low IRQ 状态：

- `cb_nfiq_o`
- `cb_nirq_o`
- `cb_nvfiq_o`
- `cb_nvirq_o`

代码见 [verilog/perseus_cb_axistream_cpu_ctl.sv:291](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:291)。

`sc_irqen_q` 保存配置类字段：

- `cb_dispblk_o`
- `cb_pdpstate_o`
- `cb_mpmmstate_o`
- `cb_mpmmen_o`
- `cb_eladisable_o`
- `cb_dbgen_o`
- `cb_spiden_o`

代码见 [verilog/perseus_cb_axistream_cpu_ctl.sv:306](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:306)。

所以 `IRQ` packet 的名字有点宽泛：它不仅携带 interrupt 状态，也携带一组 CPU/core control enable/static config 字段。

### 8.5 CPU local IRQ 变化回报

CPU local IRQ 输入被打包成 `cpu_irq_t`：

```systemverilog
cpu_irq_in = {
  cpu_ntrbirq_i,
  cpu_npmbirq_i,
  cpu_ncommirq_i,
  cpu_npmuirq_i,
  cpu_nvcpumntirq_i
}
```

代码见 [verilog/perseus_cb_axistream_cpu_ctl.sv:324](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:324)。

变化检测：

```systemverilog
cpu_irq_create = cpu_irq_in ^ cpu_irq_q
```

代码见 [verilog/perseus_cb_axistream_cpu_ctl.sv:336](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:336)。

一旦变化，就生成 `IRQ` packet 回 SYS：

- `tid.pkt_id = IRQ`
- `tid.peid = pe`
- `tdata = {zero, cpu_irq_t, zero_timer_irq_bits}`
- `tlast = 1`
- `tuser = 0`

代码见 [verilog/perseus_cb_axistream_cpu_ctl.sv:354](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:354)。

### 8.6 CS 仲裁和 SC 转发

CPU control 的 `CS` 输出可能来自多个来源：

- 原始 CPU `cs_tvalid_i/cs_payld_i`
- PMU snapshot ack 回包
- CPU local IRQ 变化回包
- low-power filter 生成的 `slverr_payld`
- 可选 flush response

`CS_NUM_ARB` 根据 `NUM_CMPXPES`、`NUM_CMPXCORES` 和 `FLUSH_RESP` 计算，见 [verilog/perseus_cb_axistream_cpu_ctl.sv:81](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:81)。仲裁输入连接见 [verilog/perseus_cb_axistream_cpu_ctl.sv:364](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:364)，仲裁器实例见 [verilog/perseus_cb_axistream_cpu_ctl.sv:380](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:380)。

`SC` 转发规则在最后：

```systemverilog
sc_tvalid_o = sc_tvalid_i_qual
            & ~(pkt_id == IRQ)
            & ~(pkt_id == PMUSNAPSHOT)
            & ~sc_flush_resp;
```

代码见 [verilog/perseus_cb_axistream_cpu_ctl.sv:458](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:458)。

含义：

- `IRQ` 包在 CPU control 本地消费，不往 CPU-facing stream 继续送。
- `PMUSNAPSHOT` 包在 CPU control 本地消费。
- `SB_CORE_FLUSH` 在可选 flush response 逻辑中处理。
- 其他 pass packet 才转发到 `cb_sctvalid_o/cb_sc_payld_o`。

`sc_tready_o` 也体现了这点：drop 包直接 ready，slverr 包要等 slverr buffer 可用，本地消费的 `IRQ/PMU` 不依赖 CPU-facing ready，普通 pass 包依赖 `sc_tready_i`，见 [verilog/perseus_cb_axistream_cpu_ctl.sv:460](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_cpu_ctl.sv:460)。

## 9. SYS control：perseus_cb_axistream_sys_ctl

SYS control 模块是 SYS half AXI-stream 的语义层。它处理：

1. 从 CPU->SYS 的 `CS` 流中识别 `CB_SYSREG_R/W`，转成 timer/SRI request。
2. 把 timer/SRI response 转成 SYS->CPU 的 `SC` 回包。
3. 从 SYS-facing `SC` 流中解码 system IRQ。
4. 把 timer IRQ 变化打成 `CS` 包。
5. 根据 SYS low-power/reset 状态过滤 `SC` 包或生成 slverr。

端口分组：

- timer IRQ 输入：`tm_ncnthpirq_i` 等，见 [verilog/perseus_cb_axistream_sys_ctl.sv:31](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:31)。
- AXI IRQ 输出：`axis_fiq_o`、`axis_irq_o`、`axis_vfiq_o`、`axis_virq_o`，见 [verilog/perseus_cb_axistream_sys_ctl.sv:39](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:39)。
- timer SRI：`axis_tm_srireq_o`、`tm_axis_sriresp_i`，见 [verilog/perseus_cb_axistream_sys_ctl.sv:44](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:44)。
- `CS` stream，见 [verilog/perseus_cb_axistream_sys_ctl.sv:48](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:48)。
- `SC` stream，见 [verilog/perseus_cb_axistream_sys_ctl.sv:56](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:56)。
- low-power/reset：`cpm_axist_off_noret`、`cpm_axist_semioff_noret`、`sysreset_core_logical`，见 [verilog/perseus_cb_axistream_sys_ctl.sv:63](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:63)。

### 9.1 SC skid 和 filter/slverr

SYS-facing `SC` 入口先过 1-deep skid FIFO：

- `SC_SKID_DEPTH = 1`
- `sc_skid_push = sc_tvalid_i & ~sc_skid_full`
- `sc_tready_o = ~sc_skid_full`
- `sc_skid_tvalid = ~sc_skid_empty`

代码见 [verilog/perseus_cb_axistream_sys_ctl.sv:69](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:69) 和 [verilog/perseus_cb_axistream_sys_ctl.sv:161](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:161)。

随后实例化同一个 `perseus_cb_axistream_slverr`，位置见 [verilog/perseus_cb_axistream_sys_ctl.sv:187](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:187)。SYS 侧配置是 `HOLD_PASS=0`，没有生成 `axist_dbgidle/intfidle`。

允许继续处理的包：

```systemverilog
sc_tvalid_qual = sc_skid_tvalid & sc_pkt_pass;
```

代码见 [verilog/perseus_cb_axistream_sys_ctl.sv:214](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:214)。

### 9.2 CS SYSREG 转 SRI request

SYS control 从 CPU->SYS 的 `CS` 流中识别 system register 访问：

```systemverilog
sri_rd = (cs_payld_i.tid.pkt_id == CB_SYSREG_R);
sri_wr = (cs_payld_i.tid.pkt_id == CB_SYSREG_W);
sri_en = cs_tvalid_i & (sri_rd | sri_wr);
```

代码见 [verilog/perseus_cb_axistream_sys_ctl.sv:219](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:219)。

SRI request 的多拍收集由 `sri_cs_1hot_transfer_q` 控制，位置见 [verilog/perseus_cb_axistream_sys_ctl.sv:234](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:234)。它先收地址，再按写事务需要收写数据。关键寄存器：

- `sri_req_q.srreq`
- `sri_req_q.sraddr`
- `sri_req_q.srwrite`
- `sri_req_q.srwdata`
- `sri_req_peid_q`

这些寄存器的更新见 [verilog/perseus_cb_axistream_sys_ctl.sv:248](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:248) 到 [verilog/perseus_cb_axistream_sys_ctl.sv:276](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:276)。

最终输出到 timer/SRI：

```systemverilog
axis_tm_srireq_o[i] = (i == sri_req_peid_q) ? sri_req_q : 0;
```

代码见 [verilog/perseus_cb_axistream_sys_ctl.sv:279](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:279)。

### 9.3 SRI response 转 SC 回包

SRI response 从 `tm_axis_sriresp_i` 回来后，SYS control 要把 64-bit read data 拆成多个 16-bit `SC` beat。

响应 mux 和保存逻辑：

- `sri_resp_mux_o` 选择目标 core 的 response，见 [verilog/perseus_cb_axistream_sys_ctl.sv:288](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:288)。
- `sri_resp_q[resp].srack` 和 `sri_resp_q[resp].srrdata` 保存响应，见 [verilog/perseus_cb_axistream_sys_ctl.sv:294](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:294)。
- `sri_sc_1hot_transfer_q` 跟踪当前 response beat，见 [verilog/perseus_cb_axistream_sys_ctl.sv:321](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:321)。
- reset 中的 response 可能被 drop，相关状态是 `sri_resp_drop_inprog` 和 `sri_resp_pass_inprog`，见 [verilog/perseus_cb_axistream_sys_ctl.sv:331](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:331)。

SRI response payload：

- `tid.pkt_id = CB_SYSREG_W` 或 `CB_SYSREG_R`
- `tid.peid = resp`
- `tlast = sri_ack_transfer_done`
- `tuser = 2'b10` 扩展到 `TUSER_W`
- read response 时 `tdata` 从 `srrdata[i]` 选出，write response 时 `tdata=0`

代码见 [verilog/perseus_cb_axistream_sys_ctl.sv:358](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:358)。

### 9.4 SYS-side IRQ 解码

SYS-facing `SC` 中的 `IRQ` 包也会被 SYS control 本地消费：

```systemverilog
sc_irq_en = sc_tvalid_qual & sc_taccept & (sc_skid_payld.tid.pkt_id == IRQ);
```

代码见 [verilog/perseus_cb_axistream_sys_ctl.sv:372](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:372)。

保存到 `sc_irq_q` 后输出为 active-high 的 `axis_fiq_o`、`axis_irq_o`、`axis_vfiq_o`、`axis_virq_o`：

```systemverilog
axis_fiq_o  = ~sc_irq_q.nfiq;
axis_irq_o  = ~sc_irq_q.nirq;
axis_vfiq_o = ~sc_irq_q.nvfiq;
axis_virq_o = ~sc_irq_q.nvirq;
```

代码见 [verilog/perseus_cb_axistream_sys_ctl.sv:380](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:380)。注意这里输入结构里字段是 active-low，输出 `axis_*` 是取反后的 active-high。

### 9.5 Timer IRQ 变化回报

timer IRQ 输入被打包成 `tm_irq_t`：

```systemverilog
tm_irq_in = {
  tm_ncntpnsirq_i,
  tm_ncntpsirq_i,
  tm_ncntvirq_i,
  tm_ncnthvsirq_i,
  tm_ncnthpsirq_i,
  tm_ncnthvirq_i,
  tm_ncnthpirq_i
};
```

代码见 [verilog/perseus_cb_axistream_sys_ctl.sv:397](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:397)。

变化检测：

```systemverilog
tm_irq_create = tm_irq_in ^ tm_irq_q;
```

代码见 [verilog/perseus_cb_axistream_sys_ctl.sv:408](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:408)。

一旦变化，就生成 `IRQ` packet：

- `tid.pkt_id = IRQ`
- `tid.peid = pe`
- `tdata = {zero, tm_irq_t}`
- `tlast = 1`
- `tuser[0] = 1`

代码见 [verilog/perseus_cb_axistream_sys_ctl.sv:426](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:426)。

### 9.6 CS/SC 仲裁

SYS control 有两个仲裁器：

- `u_axi_arb_cs`：在 slverr、timer IRQ 回包、普通 CS pass-through 之间仲裁，见 [verilog/perseus_cb_axistream_sys_ctl.sv:439](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:439)。
- `u_axi_arb_sc`：在 SRI response 和普通 SC pass-through 之间仲裁，见 [verilog/perseus_cb_axistream_sys_ctl.sv:456](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:456)。

普通 CS 如果是 `CB_SYSREG_R/W` 会被 SRI 逻辑消费，不继续 pass：

```systemverilog
cs_arb_tvalid = cs_tvalid_i & ~sri_en;
cs_tready_o   = sri_en ? 1'b1 : arb_cs_tready;
```

代码见 [verilog/perseus_cb_axistream_sys_ctl.sv:435](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:435)。

## 10. slverr/drop/pass 规则

`perseus_cb_axistream_slverr` 是 CPU control 和 SYS control 共用的 packet filter。它根据 packet type、目标 core 的 low-power/reset 状态决定：

- `sc_pkt_pass`：允许继续传输。
- `sc_pkt_drop`：直接吞掉，不产生响应。
- `sc_pkt_slverr`：吞掉原 packet，并生成一个 slave error response。

packet 分类包括：

- `CB_SYSREG_R/W`
- `L3_SYSREG_R/W`
- Debug APB packet
- `IRQ`
- UB packet
- `STATIC_CFG`
- `PMUSNAPSHOT`
- `GIC`

分类逻辑见 [verilog/perseus_cb_axistream_slverr.sv:102](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_slverr.sv:102) 到 [verilog/perseus_cb_axistream_slverr.sv:163](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_slverr.sv:163)。

slave error 条件：

- debug APB packet 遇到 `axist_off_noret`。
- UB packet 遇到 `axist_off_noret` 或 `axist_semioff_noret`。
- `PMUSNAPSHOT` 遇到 `axist_off_noret` 或 `axist_semioff_noret`。
- 当前已经在 slverr 多拍过程中。

代码见 [verilog/perseus_cb_axistream_slverr.sv:165](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_slverr.sv:165)。真正 `sc_pkt_slverr` 只在 `tlast` 那拍拉高，见 [verilog/perseus_cb_axistream_slverr.sv:171](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_slverr.sv:171)。

drop 条件包括：

- SRI read response 被 kill。
- SYSREG/IRQ/GIC/STATIC_CFG 在 off/semioff 状态下不应继续进入目标。
- slverr packet 的非最后拍。
- 当前已经在 drop 多拍过程中。

代码见 [verilog/perseus_cb_axistream_slverr.sv:173](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_slverr.sv:173)。

pass 条件就是：

```systemverilog
sc_pkt_pass = ~sc_pkt_drop & ~sc_pkt_slverr;
```

代码见 [verilog/perseus_cb_axistream_slverr.sv:182](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_slverr.sv:182)。

slverr response payload：

- `tid` 沿用原 packet 的 `tid`
- `tlast = 1`
- `tuser = slverr_buf_err`
- `tdata` 对 `PMUSNAPSHOT` 保留原 `tdata`，其他为 0

代码见 [verilog/perseus_cb_axistream_slverr.sv:213](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_slverr.sv:213) 和 [verilog/perseus_cb_axistream_slverr.sv:229](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_slverr.sv:229)。

CPU 侧还用它生成 interface idle/debug idle：

- `intfidle_cnt_start`
- `dbgidle_cnt_start`
- `axist_intfidle`
- `axist_dbgidle`

逻辑见 [verilog/perseus_cb_axistream_slverr.sv:234](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_slverr.sv:234)。含义是：最近若有面向某 core 的非 debug/interface control 包，就让 idle 信号保持一段 latency 后再释放，避免低功耗判断太早认为 AXI-stream 已经安静。

## 11. AXI-stream 仲裁器

`perseus_cb_axistream_arb` 是 packet-aware round-robin 仲裁器。

关键点：

- 它使用 `perseus_cb_rr_arb` 生成 one-hot grant，见 [verilog/perseus_cb_axistream_arb.sv:67](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_arb.sv:67)。
- 当 `PKT_INTERLEAVE=0` 时，一个 packet 未到 `tlast` 前不会切换 grant，见 [verilog/perseus_cb_axistream_arb.sv:75](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_arb.sv:75)。
- round-robin counter 只在 `valid_arb & ready_i & payload_arb.tlast` 时前进，见 [verilog/perseus_cb_axistream_arb.sv:56](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_arb.sv:56)。
- 非当前 grant 的输入 `ready_o[i]` 为 0，见 [verilog/perseus_cb_axistream_arb.sv:119](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_arb.sv:119)。

这对多拍 SRI read response 很重要。如果 response 有 4 个 16-bit beat，仲裁器不能在中间插入 timer IRQ 或 slverr，否则下游会看到同一个 packet 被打散。

## 12. 为什么这样设计

### 12.1 复用 async FIFO 骨架

AXI-stream、ATB、CHI 都有跨 CPU/SYS clock domain 的需求。设计复用 `perseus_cb_async_tx/rx`，让不同协议只写薄 wrapper：

- AXI-stream wrapper 只做 valid/ready 和 one-lane payload。
- CHI wrapper 处理 credit、linkactive、double-pumped。
- ATB wrapper 处理 trace payload。

这样 CDC 正确性集中在一套 FIFO 指针和同步器里，减少重复 CDC 设计。

### 12.2 控制包集中承载

PMU snapshot、IRQ、SRI、debug/static cfg 如果都用独立信号跨域，会有大量小 CDC。现在统一成 packet：

- 增加一个 packet id 就能扩展控制类型。
- ready/valid 自然提供 backpressure。
- `tlast` 支持多拍事务。
- `peid` 支持 per-core/per-PE routing。

### 12.3 本地消费减少跨域往返

CPU 侧看到 `IRQ` 和 `PMUSNAPSHOT` 后直接更新 sideband 或发起 PMU request，不必再转交给更深层模块判断 packet type。SYS 侧看到 `CB_SYSREG_R/W` 后直接转成 SRI request，不必把 SRI 作为另一套 CDC。

### 12.4 low-power filter 靠近入口

`slverr/drop/pass` 放在 control 入口处，原因是 low-power/reset 状态是本地可见的。如果目标 core 已 off，越早过滤越好：

- 避免 packet 进入不该访问的 CPU/debug/SRI 逻辑。
- 对需要响应的访问生成 `slverr`，保持协议可收尾。
- 对可以安全丢弃的 packet 直接 drop，减少无意义 backpressure。

## 13. 收益和代价

收益：

- CDC 边界少，验证重点集中。
- 控制面 packet 化，扩展性强。
- PMU/IRQ/SRI/timer 共用 ready/valid 和 FIFO drain。
- 低功耗处理和 packet 过滤在同一层完成，状态一致。
- 仲裁器按 packet 保持，不会破坏多拍事务。

代价：

- AXI-stream control 模块语义较密集，需要同时理解 packet id、low-power state、IRQ/SRI/PMU。
- 所有控制包共用一个方向 FIFO，高优先级事件可能被已有多拍 packet 阻塞。
- packet id/tdata/tuser 的编码关系集中在 package 和 control 模块中，改动编码时必须同步检查两端。
- `async_axi_in` 没有额外 skid buffer，上游必须遵守 `aready` backpressure。

## 14. 最终硬件行为

正常运行时：

1. CPU-facing 逻辑发 `CS` packet。
2. CPU control 可能插入本地回包，和原始 `CS` 一起仲裁。
3. CPU `u_cs_tx` 写 CPU->SYS async FIFO。
4. SYS `u_cs_rx` 读 FIFO。
5. SYS control 判断 packet：
   - `CB_SYSREG_R/W` 转成 `axis_tm_srireq_o`。
   - 其他普通 packet 继续送 system-facing `cb_cstvalid_o/cb_cs_payld_o`。
6. SYS-facing 逻辑或 SRI response 发 `SC` packet。
7. SYS control 可能插入 SRI response，和普通 `SC` 一起仲裁。
8. SYS `u_sc_tx` 写 SYS->CPU async FIFO。
9. CPU `u_sc_rx` 读 FIFO。
10. CPU control 判断 packet：
    - `IRQ` 更新 CPU-facing IRQ/config sideband。
    - `PMUSNAPSHOT` 更新 `cb_pmusnapshotreq_o`。
    - 其他 pass packet 继续送 CPU-facing `cb_sctvalid_o/cb_sc_payld_o`。

低功耗或 reset 过程中：

1. pwrctl 根据 `in_qactive/tx_qactive/rx_qactive/out_qactive`、FIFO empty、pointer reset 等判断是否能 accept powerdown。
2. `slverr/drop/pass` 根据 `axist_off_noret`、`axist_semioff_noret`、reset 状态过滤入口 packet。
3. 需要响应的访问生成 `slverr_payld`，经同方向仲裁器发回。
4. 不需要响应或不应继续进入目标的 packet 直接 drop。
5. FIFO pointer reset 通过 TX/RX pwrdn 模块完成握手，避免一边复位指针另一边仍认为 FIFO 有数据。

## 15. 建议波形和 debug 信号

### 15.1 CDC/FIFO 基础

CPU->SYS `CS`：

- CPU side：`cpu_cstvalid_i`、`cb_cstready_o`、`cs_valid`、`cs_ready`、`cs_payload`
- FIFO：`cpu_sys_cs_wptr_o`、`cpu_sys_cs_fifo_data_o`、`sys_cpu_cs_rptr_i`
- SYS side：`cs_valid`、`cs_ready`、`cs_payload`、`cb_cstvalid_o`、`sys_cstready_i`

SYS->CPU `SC`：

- SYS side：`sys_sctvalid_i`、`cb_sctready_o`、`sc_valid`、`sc_ready`、`sc_payload`
- FIFO：`sys_cpu_sc_wptr_o`、`sys_cpu_sc_fifo_data_o`、`cpu_sys_sc_rptr_i`
- CPU side：`sc_valid`、`sc_ready`、`sc_payload`、`cb_sctvalid_o`、`cpu_sctready_i`

### 15.2 AXI wrapper

TX：

- `avalid`
- `aready`
- `fifo_full`
- `valid[1:0]`
- `payload0`
- `wptr`
- `tx_fifo_empty`
- `tx_qactive`
- `in_qactive`
- `fifo_reset_wptr`

RX：

- `wptr`
- `rptr`
- `valid[1:0]`
- `payload0`
- `ready`
- `valid_q`
- `avalid`
- `aready`
- `adata`
- `rx_qactive`
- `out_qactive`
- `fifo_reset_rptr`

### 15.3 CPU control

- `sc_pkt_pass`
- `sc_pkt_drop`
- `sc_pkt_slverr`
- `slverr_buf_val`
- `slverr_payld`
- `sc_pmureq_vld`
- `sc_pmureq_q`
- `cb_pmusnapshotreq_o`
- `cpu_pmuack_q`
- `pmuack_arb_tvalid_q`
- `sc_irq_en`
- `sc_irq_q`
- `sc_irqen_q`
- `cpu_irq_in`
- `cpu_irq_q`
- `cpu_irq_create`
- `irq_arb_tvalid_q`
- `cs_arb_valid`
- `cs_arb_ready`
- `sc_tvalid_o`
- `sc_tready_o`
- `axist_dbgidle`
- `axist_intfidle`
- `idle_axist_off_noret`
- `idle_axist_semioff_noret`
- `warmreset_core_logical`

### 15.4 SYS control

- `sc_skid_push`
- `sc_skid_pop`
- `sc_skid_full`
- `sc_skid_empty`
- `sc_pkt_pass`
- `sc_pkt_drop`
- `sc_pkt_slverr`
- `sri_rd`
- `sri_wr`
- `sri_en`
- `sri_cs_1hot_transfer_q`
- `sri_req_q`
- `axis_tm_srireq_o`
- `tm_axis_sriresp_i`
- `sri_resp_q`
- `sri_sc_1hot_transfer_q`
- `sri_arb_tvalid`
- `sri_resp_drop_inprog`
- `sc_irq_en`
- `sc_irq_q`
- `tm_irq_in`
- `tm_irq_q`
- `tm_irq_create`
- `irq_arb_tvalid_q`
- `cs_arb_tvalid`
- `sc_tvalid_o`
- `sc_tready_i`

## 16. 自检问题

1. `CS` 和 `SC` 分别是哪两个方向？对应的 FIFO 指针信号名是什么？
2. 为什么 AXI-stream FIFO payload 默认是 29 bit？
3. `perseus_cb_async_axi_in` 为什么把 `valid[1]` 固定为 0？
4. `perseus_cb_async_axi_out` 为什么需要 `valid_q`，不能直接把 `valid[0]` 接到 `avalid`？
5. CPU control 为什么会本地消费 `IRQ` 和 `PMUSNAPSHOT` 包？
6. SYS control 为什么要把 `CB_SYSREG_R/W` 从普通 `CS` 流中拿出来转成 SRI？
7. `perseus_cb_axistream_slverr` 中 `drop` 和 `slverr` 的区别是什么？
8. 为什么 `sc_pkt_slverr` 只在 `tlast` 那拍生成？
9. AXI-stream 仲裁器为什么在 `PKT_INTERLEAVE=0` 时必须等 `tlast` 才换 grant？
10. AXI-stream 的 `perseus_cb_async_sys_pwrctl` 和 CHI 的 SYS pwrctl 最大区别是什么？
11. 如果下游 `aready=0`，`perseus_cb_async_axi_out` 如何保证 FIFO 读出的 payload 不丢？
12. 如果 CPU core 进入 `axist_off_noret`，debug APB/UB/PMUSNAPSHOT 类 packet 会如何处理？

## 17. 下一步

AXI-stream 控制路径已经把 CDC、低功耗过滤、IRQ/PMU/SRI 的主框架串起来了。下一步可以继续两条线：

- 深挖 `perseus_cb_axistream_sys_ctl.sv` 的 SRI 多拍读写和 timer register 访问。
- 按学习路线进入 ATB trace path：`perseus_cb_cpu_atb.sv`、`perseus_cb_sys_atb.sv` 和 ATB async wrapper。
