# CHI 01 - perseus_cb_cpu_chi / perseus_cb_sys_chi

结论：`perseus_cb_cpu_chi` 和 `perseus_cb_sys_chi` 是 CHI 异步桥的核心集成层。前面 08-11 课讲的是 FIFO、单通道 async、powerdown 模板；这一课看这些基础块如何被组合成完整 CHI bridge：CPU 发出的 `TXREQ/TXRSP/TXDAT` 写入 CPU->SYS FIFO，SYS 发出的 `RXSNP/RXRSP/RXDAT` 写入 SYS->CPU FIFO，两个 wrapper 同时负责 CHI credit、linkactive、Q-channel、FIFO pointer reset 和 drain。

这一课重点看这些文件：

- [verilog/perseus_cb_cpu_chi.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:22)
- [verilog/perseus_cb_sys_chi.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:22)
- [verilog/perseus_cb_cpu.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:575)
- [verilog/perseus_cb_sys.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:674)
- [verilog/perseus_cb_chi_channel_async_tx.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:22)
- [verilog/perseus_cb_chi_channel_async_rx.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:22)
- [verilog/perseus_cb_async_cpu_pwrctl.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:22)
- [verilog/perseus_cb_async_sys_pwrctl.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:22)

## 1. 模块定位

`perseus_cb_cpu_chi` 在 CPU half 中实例化，位置是 [verilog/perseus_cb_cpu.sv:575](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:575)。它靠近 CPU complex 的 CHI-facing 端口，例如：

- `cpu_txreqflit*` / `cb_txreqlcrdv`
- `cpu_txrspflit*` / `cb_txrsplcrdv`
- `cpu_txdatflit*` / `cb_txdatlcrdv`
- `cb_rxsnpflit*` / `cpu_rxsnplcrdv`
- `cb_rxrsp*flit*` / `cpu_rxrsp*lcrdv`
- `cb_rxdatflit*` / `cpu_rxdatlcrdv`

`perseus_cb_sys_chi` 在 SYS half 中实例化，位置是 [verilog/perseus_cb_sys.sv:674](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:674)。它靠近 system interconnect / CMN-facing CHI 端口，例如：

- `cb_txreqflit*` / `sys_txreqlcrdv`
- `cb_txrspflit*` / `sys_txrsplcrdv`
- `cb_txdatflit*` / `sys_txdatlcrdv`
- `sys_rxsnpflit*` / `cb_rxsnplcrdv`
- `sys_rxrsp*flit*` / `cb_rxrsp*lcrdv`
- `sys_rxdatflit*` / `cb_rxdatlcrdv`

整体结构：

```text
CPU complex CHI port
        |
        v
perseus_cb_cpu_chi
  TXREQ/TXRSP/TXDAT async_tx write side
  RXSNP/RXRSP/RXDAT async_rx read side
        |
        | cross-domain FIFO data/pointers
        v
perseus_cb_sys_chi
  TXREQ/TXRSP/TXDAT async_rx read side
  RXSNP/RXRSP/RXDAT async_tx write side
        |
        v
SYS / interconnect CHI port
```

## 2. 解决什么问题

单个 `perseus_cb_chi_channel_async_tx/rx` 只能处理一条 CHI channel。真实 CHI bridge 要同时处理多条通道，并且各通道方向不同：

| CHI channel | 逻辑方向 | CPU wrapper | SYS wrapper |
|---|---|---|---|
| `TXREQ` | CPU -> SYS | async TX write side | async RX read side |
| `TXRSP` | CPU -> SYS | async TX write side | async RX read side |
| `TXDAT` | CPU -> SYS | async TX write side | async RX read side |
| `RXSNP` | SYS -> CPU | async RX read side | async TX write side |
| `RXRSP0/1` | SYS -> CPU | async RX read side | async TX write side |
| `RXDAT` | SYS -> CPU | async RX read side | async TX write side |

所以 `cpu_chi/sys_chi` 的核心作用不是“新发明一个 FIFO”，而是把每条 channel 放到正确方向，并把所有 channel 的 activity 汇总给低功耗控制。

## 3. CPU side 端口分组

`perseus_cb_cpu_chi` 的端口可以分成五组，见 [verilog/perseus_cb_cpu_chi.sv:27](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:27)。

| 端口组 | 代表信号 | 含义 |
|---|---|---|
| local clock/reset | `clk`、`reset_n`、`force_rcg_enable`、`cb_mbistreq` | CPU-side CHI wrapper 工作条件 |
| Q-channel/power | `chi_cpu_powerdown_*`、`chi_sys_powerdown_*`、`chi_clk_*` | CPU local/SYS forwarded/clock Q-channel |
| CHI linkactive | `chi_linkactive_stop`、`idle_linkdeactivation_req` | CHI link deactivate/run/stop 编排 |
| CPU-facing flit | `cpu_tx*`、`cb_rx*`、`lcrdv` | 接 CPU complex 的 CHI flit/credit |
| cross-domain FIFO | `cpu_sys_chi_*`、`sys_cpu_chi_*` | 连接 SYS half 的 FIFO data/pointer/control |

CPU side 还有一个重要 drain 接口：

- `tx_drain_request`
- `tx_drain_ready`

`tx_drain_ready = &tx_disc_drained`，见 [verilog/perseus_cb_cpu_chi.sv:293](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:293)。这里聚合的是 CPU 发起方向的 `TXREQ/TXRSP/TXDAT` drain 完成状态。

## 4. SYS side 端口分组

`perseus_cb_sys_chi` 的端口见 [verilog/perseus_cb_sys_chi.sv:28](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:28)。它和 CPU side 是镜像关系，但 SYS side 多了一些 system-level 信号：

| 端口组 | 代表信号 | 含义 |
|---|---|---|
| SYS CHI flit | `sys_tx*lcrdv`、`cb_tx*flit`、`sys_rx*flit`、`cb_rx*lcrdv` | 接 system interconnect |
| SCLK Q-channel | `chi_sclk_qreqn`、`chi_sclk_qacceptn`、`chi_sclk_qactive`、`chi_sclk_qdeny` | SYS CHI clock low-power |
| wake/syscoh | `chi_cpu_wakeup`、`cb_syscoreq`、`sys_cpu_syscoack` | wakeup 和 system coherency handshake |
| CPU/SYS CDC | `cpu_sys_chi_*`、`sys_cpu_chi_*` | 和 CPU half 相连的 FIFO/power/linkactive |
| CPM block | `block_interface_pwrdn` | SYS CPM 关断阶段阻止接口继续活动 |

SYS wrapper 的 power control 实例是 `perseus_cb_async_sys_pwrctl`，见 [verilog/perseus_cb_sys_chi.sv:244](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:244)。它接收 CPU side 的 `cpu_sys_chi_powerdown_qreqn`、`cpu_sys_chi_txsactive`，并输出 `sys_cpu_chi_powerdown_qacceptn/qdeny/qactive`。

## 5. CPU -> SYS 数据流

CPU 发出的 `TXREQ/TXRSP/TXDAT` 在 CPU side 进入 async TX：

- `u_txreq_tx`：见 [verilog/perseus_cb_cpu_chi.sv:419](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:419)
- `u_txrsp_tx`：见 [verilog/perseus_cb_cpu_chi.sv:449](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:449)
- `u_txdat_tx`：见 [verilog/perseus_cb_cpu_chi.sv:479](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:479)

这些实例做三件事：

- 从 CPU complex 接收 `cpu_tx*flitpend/flitv/flit`。
- 产生本地 credit `cb_tx*lcrdv`。
- 写入 `cpu_sys_chi_tx*_fifo_data`，推进 `cpu_sys_chi_tx*_wptr`。

同一批 FIFO 在 SYS side 被 async RX 读出：

- `u_txreq_rx`：见 [verilog/perseus_cb_sys_chi.sv:344](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:344)
- `u_txrsp_rx`：见 [verilog/perseus_cb_sys_chi.sv:369](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:369)
- `u_txdat_rx`：见 [verilog/perseus_cb_sys_chi.sv:394](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:394)

读出后输出到 system side：

- `cb_txreqflit`
- `cb_txrspflit`
- `cb_txdatflit`

并接收 system side 返回的 link credit：

- `sys_txreqlcrdv`
- `sys_txrsplcrdv`
- `sys_txdatlcrdv`

这条路径的硬件意义是：CPU domain 可以按自己的 `sharedclk` 写 FIFO，SYS domain 可以按 `sclk` 独立读取，两个 domain 不需要同频同相。

## 6. SYS -> CPU 数据流

SYS 发出的 `RXSNP/RXRSP/RXDAT` 在 SYS side 进入 async TX：

- `u_rxsnp_tx`：见 [verilog/perseus_cb_sys_chi.sv:419](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:419)
- `u_rxrsp0_tx`：见 [verilog/perseus_cb_sys_chi.sv:449](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:449)
- `u_rxrsp1_tx`：见 [verilog/perseus_cb_sys_chi.sv:479](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:479)
- `u_rxdat_tx`：见 [verilog/perseus_cb_sys_chi.sv:523](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:523)

这些实例写入 `sys_cpu_chi_rx*_fifo_data`，推进 `sys_cpu_chi_rx*_wptr`。

CPU side 用 async RX 读出：

- `u_rxsnp_rx`：见 [verilog/perseus_cb_cpu_chi.sv:509](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:509)
- `u_rxrsp0_rx`：见 [verilog/perseus_cb_cpu_chi.sv:534](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:534)
- `u_rxrsp1_rx`：见 [verilog/perseus_cb_cpu_chi.sv:559](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:559)
- `u_rxdat_rx`：见 [verilog/perseus_cb_cpu_chi.sv:597](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:597)

读出后输出给 CPU complex：

- `cb_rxsnpflit`
- `cb_rxrsp0flit`
- `cb_rxrsp1flit`
- `cb_rxdatflit`

并接收 CPU complex 返回的 credit：

- `cpu_rxsnplcrdv`
- `cpu_rxrsp0lcrdv`
- `cpu_rxrsp1lcrdv`
- `cpu_rxdatlcrdv`

## 7. credit 和 spec credit

CHI channel 的普通 credit 是 `lcrdv`。在 RX 方向，模块还保留了 `speclcrdv`：

- CPU side 输出 `cpu_sys_chi_rxsnpspeclcrdv`、`cpu_sys_chi_rxrsp*speclcrdv`、`cpu_sys_chi_rxdatspeclcrdv`，见 [verilog/perseus_cb_cpu_chi.sv:163](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:163)。
- SYS side 对应接收并向 system side 输出 `cb_rxsnpspeclcrdv`、`cb_rxrsp*speclcrdv`、`cb_rxdatspeclcrdv`，见 [verilog/perseus_cb_sys_chi.sv:46](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:46)。

在 sync bridge 分支中，CPU TX credit 会把 ordinary credit 和 speculative credit 合成：

```text
cb_txreqlcrdv = cb_txreqlcrdv_int | (cb_txreqspeclcrdv_int & cpu_txreqflitv)
```

对应代码在 [verilog/perseus_cb_cpu_chi.sv:938](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:938)。async bridge 分支下，TX credit 由 `perseus_cb_chi_channel_async_tx` 直接输出。

## 8. linkactive 控制

CHI 不只传 flit，还要维护 link active 状态。

CPU side 端口：

- `cpu_sys_chi_txlinkactivereq`
- `sys_cpu_chi_txlinkactiveack`
- `sys_cpu_chi_rxlinkactivereq`
- `cpu_sys_chi_rxlinkactiveack`
- `chi_linkactive_stop`

端口位置见 [verilog/perseus_cb_cpu_chi.sv:187](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:187)。

SYS side 对应连接：

- `sys_rxlinkactivereq`
- `cb_rxlinkactiveack`
- `cb_txlinkactivereq`
- `sys_txlinkactiveack`

端口位置见 [verilog/perseus_cb_sys_chi.sv:77](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:77)。

在 async SYS wrapper 中，`perseus_cb_async_tx_pwrdn` 同时接 `rxlinkactivereq`、`txlinkactiveack`，并输出 `linkactive_run/linkactive_stop/linkactive_deactivate`，见 [verilog/perseus_cb_sys_chi.sv:288](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:288)。这些信号又被送入 SYS->CPU 方向的 async TX channel，用来控制 link flit 和低功耗停链条件。

## 9. powerdown 和 pointer reset

CPU side 的 async power control 实例是 `u_cpu_pwrctl`，见 [verilog/perseus_cb_cpu_chi.sv:315](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:315)。它接收：

- local CPU power request：`chi_cpu_powerdown_qreqn`
- forwarded SYS power request：`chi_sys_powerdown_qreqn`
- clock request：`chi_clk_qreqn`
- channel activity：`in_qactive/out_qactive/rx_qactive/tx_qactive`
- SYS half 返回：`sys_cpu_chi_powerdown_qacceptn/qdeny/qactive`

输出包括：

- `cpu_sys_chi_powerdown_qreqn`
- `chi_cpu_powerdown_qacceptn/qdeny/qactive`
- `chi_sys_powerdown_qacceptn/qdeny/qactive`
- `chi_clk_qacceptn/qdeny/qactive`

CPU side 的 TX/RX pointer reset 分别由：

- `u_tx_pwrdn`：见 [verilog/perseus_cb_cpu_chi.sv:361](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:361)
- `u_rx_pwrdn`：见 [verilog/perseus_cb_cpu_chi.sv:403](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:403)

SYS side 对称地使用：

- `u_sys_pwrctl`：见 [verilog/perseus_cb_sys_chi.sv:244](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:244)
- `u_tx_pwrdn`：见 [verilog/perseus_cb_sys_chi.sv:288](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:288)
- `u_rx_pwrdn`：见 [verilog/perseus_cb_sys_chi.sv:328](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:328)

这就是 09/11 课里讨论的 powerdown 请求最终落地的位置：wrapper 聚合所有 channel 的 empty/qactive/zero，然后统一让 pointer reset handshake 发生。

## 10. async 和 sync 两种配置

两个 wrapper 都有 `generate if (ASYNC_BRIDGE == 1)` 分支。

async 分支：

- 使用 `perseus_cb_chi_channel_async_tx/rx`。
- 真实输出 FIFO data、write pointer、read pointer。
- 使用 `perseus_cb_async_*_pwrctl` 和 `async_tx/rx_pwrdn`。
- 需要跨 CPU/SYS domain 同步 pointer。

sync 分支：

- 使用 `perseus_cb_sync_chi` 或直接 assign。
- 不需要真实跨域 FIFO。
- FIFO data/pointer 多数 tie off。
- power control 使用 `perseus_cb_sync_chi_pwrctl` 或简化 Q-channel。

CPU sync 分支从 [verilog/perseus_cb_cpu_chi.sv:647](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:647) 开始，SYS sync 分支从 [verilog/perseus_cb_sys_chi.sv:575](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:575) 开始。

这个配置说明设计既能支持真正异步 CPU/SYS 时钟，也能在同频/同域场景下复用同一个顶层接口。

## 11. replicated RXRSP 和 double-pumped

`RXRSP` 有额外参数化：

- `REPLICATED_RXRSP`：是否存在 `RXRSP1`。
- `DOUBLE_PUMPED`：SYS side TXREQ/TXDAT/RXRSP/RXDAT 可按两个 lane 组织。

CPU side 如果 `REPLICATED_RXRSP==0`，会把 `rxrsp1` 相关输出 tie off，见 [verilog/perseus_cb_cpu_chi.sv:585](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:585)。

SYS side 对外端口大量使用 `[1:0]` lane，例如 `sys_txreqlcrdv[1:0]`、`cb_txreqflit[1:0]`、`sys_rxdatflit[1:0]`，见 [verilog/perseus_cb_sys_chi.sv:28](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:28)。`perseus_cb_sys` 顶层还根据 `REPLICATED_RXRSP` 和 `DOUBLE_PUMPED` 做 RXRSP alias，见 [verilog/perseus_cb_sys.sv:558](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:558)。

简化学习时，可以先按“单 CHI link、非 double-pumped、保留 RXRSP0，视配置决定 RXRSP1”理解。

## 12. 为什么这样设计

这个 wrapper 写法看起来端口很多，但它有几个明确目的：

- CHI 每条 channel 独立保序，所以每条 channel 独立 FIFO。
- CPU->SYS 和 SYS->CPU 方向相反，必须在 CPU/SYS wrapper 中镜像实例化 TX/RX。
- Q-channel 不能只看单条 FIFO，要聚合所有 channel 的 qactive、empty 和 pending。
- pointer reset 必须按方向分 TX/RX 执行，避免一端 reset 后另一端还认为 FIFO 有数据。
- linkactive 和 flit channel 共享低功耗时序，不能孤立处理。
- async/sync 配置共用一套顶层接口，便于集成不同 SoC 时钟拓扑。

代价是 wrapper 非常宽，端口和 tie-off 很多。学习时不要逐个端口死记，而是按通道方向和功能分组看。

## 13. 最终硬件行为

综合成硬件后：

- CPU 发 `TXREQ/TXRSP/TXDAT` 时，CPU side 在有 credit 且未 powerdown block 的情况下写 FIFO。
- SYS side 同步到 CPU write pointer 后，从 FIFO 读出 flit，送到 system CHI 端口。
- SYS 发 `RXSNP/RXRSP/RXDAT` 时，SYS side 写另一个方向的 FIFO。
- CPU side 同步到 SYS write pointer 后，从 FIFO 读出 flit，送到 CPU complex。
- 任一 channel 有 pending/flit/FIFO 非空/credit 等活动时，qactive 会阻止低功耗过早 accept。
- powerdown 请求到来时，wrapper block 新输入、等待 drain、执行 pointer reset、再给 accept/deny。
- linkactive deactivate 时，SYS side 通过 linkactive 相关信号协调 CHI link stop/run。

## 14. 建议波形/debug 信号

CPU->SYS TXREQ：

- `cpu_txreqflitpend`
- `cpu_txreqflitv`
- `cpu_txreqflit`
- `cb_txreqlcrdv`
- `cpu_sys_chi_txreq_wptr`
- `cpu_sys_chi_txreq_fifo_data`
- `sys_cpu_chi_txreq_rptr`
- `cb_txreqflitv`
- `cb_txreqflit`
- `sys_txreqlcrdv`

SYS->CPU RXSNP：

- `sys_rxsnpflitpend`
- `sys_rxsnpflitv`
- `sys_rxsnpflit`
- `cb_rxsnplcrdv`
- `sys_cpu_chi_rxsnp_wptr`
- `sys_cpu_chi_rxsnp_fifo_data`
- `cpu_sys_chi_rxsnp_rptr`
- `cb_rxsnpflitv`
- `cb_rxsnpflit`
- `cpu_rxsnplcrdv`

low-power/pointer reset：

- `chi_cpu_powerdown_qreqn`
- `chi_sys_powerdown_qreqn`
- `cpu_sys_chi_powerdown_qreqn`
- `sys_cpu_chi_powerdown_qacceptn`
- `powerdown_qreqn`
- `powerdown_qacceptn`
- `block_fifo_input_pwrdn`
- `block_fifo_output_pwrdn`
- `fifo_reset_wptr`
- `fifo_reset_rptr`
- `cpu_sys_chi_fifo_ptr_reset_req`
- `sys_cpu_chi_fifo_ptr_reset_ack`
- `sys_cpu_chi_fifo_ptr_reset_req`
- `cpu_sys_chi_fifo_ptr_reset_ack`

linkactive：

- `cpu_sys_chi_txlinkactivereq`
- `sys_cpu_chi_txlinkactiveack`
- `sys_cpu_chi_rxlinkactivereq`
- `cpu_sys_chi_rxlinkactiveack`
- `linkactive_run`
- `linkactive_stop`
- `linkactive_deactivate`
- `chi_linkactive_stop`

## 15. 自检问题

1. `TXREQ` 在 CPU side 为什么是 async TX，而在 SYS side 为什么是 async RX？
2. `RXSNP` 和 `RXDAT` 的方向为什么和 `TXREQ/TXDAT` 相反？
3. `cpu_sys_chi_txreq_wptr` 和 `sys_cpu_chi_txreq_rptr` 分别在哪个 domain 产生？
4. 为什么 `tx_drain_ready` 只聚合 CPU 发起方向的 `TXREQ/TXRSP/TXDAT`？
5. `block_fifo_input_pwrdn` 和 `block_fifo_output_pwrdn` 分别阻止什么？
6. `REPLICATED_RXRSP==0` 时，`RXRSP1` 为什么要完整 tie off？
7. `DOUBLE_PUMPED` 为什么主要体现在 SYS side 的 `[1:0]` flit/lcrdv lane？
8. 为什么 Q-channel accept 不能只看一个 FIFO empty？
9. `linkactive_stop` 和普通 `powerdown_qacceptn` 是同一类信号吗？
10. 如果 CPU 发出的 TXREQ 卡住，应该先查 CPU side `cb_txreqlcrdv`，还是 SYS side `sys_txreqlcrdv`，为什么？

下一课建议继续看 `perseus_cb_cpu_cmpx` 如何使用 `tx_drain_request/tx_drain_ready`、`chi_linkactive_stop` 和各类 CHI qactive 来决定 CPU complex 是否能进入 idle/low-power。
