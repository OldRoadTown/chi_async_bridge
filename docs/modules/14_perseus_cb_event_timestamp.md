# 14 - perseus_cb_event / perseus_cb_timestamp

结论：event 和 timestamp path 是 Perseus CPU Bridge 里两类非 FIFO CDC。event 处理单 bit 脉冲类事件，用 `async_event_slave/master` 的 request/ack FSM 保证 pulse 不丢；timestamp 处理多 bit 计数值，用 `async_ts_slave/master` 在 request/ack 期间锁住 payload，保证 CPU side 采到稳定的 64-bit timestamp 或 SPCNT payload。

这一课重点看这些文件：

- [verilog/perseus_cb_cpu_event.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_event.sv:22)
- [verilog/perseus_cb_sys_event.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_event.sv:23)
- [verilog/perseus_cb_async_event_slave.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_event_slave.sv:22)
- [verilog/perseus_cb_async_event_master.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_event_master.sv:22)
- [verilog/perseus_cb_cpu_timestamp.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_timestamp.sv:22)
- [verilog/perseus_cb_sys_timestamp.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timestamp.sv:21)
- [verilog/perseus_cb_async_ts_slave.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_ts_slave.sv:21)
- [verilog/perseus_cb_async_ts_master.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_ts_master.sv:23)
- [verilog/perseus_cb_counter_decompress.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_counter_decompress.sv:20)

## 1. 模块定位

Event path 分布在 CPU half 和 SYS half：

- `perseus_cb_cpu_event` 在 CPU side，靠近 `cb_eventi`、`cpu_evento`、`cpu_coreinstrret`、`cpu_neonqactive`，实例位置：[verilog/perseus_cb_cpu.sv:948](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:948)。
- `perseus_cb_sys_event` 在 SYS side，靠近 `sys_eventi`、`cb_evento`、`cb_coreinstrret`、timer WFE event 和 CPM event block，实例位置：[verilog/perseus_cb_sys.sv:1015](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:1015)。

Timestamp path 也分两半：

- `perseus_cb_sys_timestamp` 在 SYS side，把 compressed `sys_cntvalue_i` 解压成 full counter，并向 CPU side 发送 timestamp/SPCNT payload，实例位置：[verilog/perseus_cb_sys.sv:985](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:985)。
- `perseus_cb_cpu_timestamp` 在 CPU side，接收 `sys_cpu_timestamp_payload` 和 `sys_cpu_spcnt_payload`，输出 `cb_tsvalueb/cb_tsvalueb_en` 和 `cb_spcnt/cb_spcnten/cb_spcntpct`，实例位置：[verilog/perseus_cb_cpu.sv:913](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:913)。

整体方向：

```text
Event:
  SYS -> CPU: sys_eventi / tm_wfe_event -> cb_eventi
  CPU -> SYS: cpu_evento -> cb_evento
  CPU -> SYS: cpu_coreinstrret -> cb_coreinstrret
  CPU -> SYS: cpu_neonqactive -> neon_qactive

Timestamp:
  SYS -> CPU: sys_cntvalue_i -> cb_tsvalueb
  SYS -> CPU: tm0_spcnt/tm0_spcntpct -> cb_spcnt/cb_spcntpct
```

## 2. 解决什么问题

event/timestamp path 解决的问题和 CHI/AXI/ATB 不一样。

CHI/AXI/ATB 都有 payload stream，需要 FIFO 保序、反压和 drain。event/timestamp 主要是：

- pulse 可能只有一个周期，直接两级同步会丢事件。
- 多 bit timestamp 不能每一位独立同步，否则 CPU side 可能采到混合值。
- WFE event、coreinstrret、evento/eventi 都是低带宽事件，用 FIFO 太重。
- timestamp/SPCNT payload 需要在 powerdown 时停止发新传输，并等 outstanding handshake 回到安全状态。

硬件上得到的结果是：

- event 用 request/ack FSM，把 pulse 拉长成跨域握手。
- timestamp 用 request/ack 加 payload latch，让多 bit 数据在握手期间保持稳定。
- event 有 clock Q-channel 和 powerdown qactive，能参与 CPU complex 低功耗编排。
- timestamp 本身不声明 qactive，powerdown accept 由 SYS side timestamp slave FSM 是否回 POR 决定。

## 3. Event 总体数据流

Event path 有三条主 event CDC 和一条 NEON/VPU qactive 电平握手。

```text
SYS event input:
  sys_eventi
  tm_wfe_event
      |
      v
sys_event: async_event_slave per PE
      |
      | sys_cpu_eventi_req / cpu_sys_eventi_ack
      v
cpu_event: async_event_master per PE
      |
      v
cb_eventi

CPU event output:
  cpu_evento[NUM_CMPXPES-1:0]
      |
      v
cpu_event: OR reduce to cpu_evento_all
      |
      | cpu_sys_evento_req / sys_cpu_evento_ack
      v
sys_event: async_event_master
      |
      v
cb_evento

Core instruction retired:
  cpu_coreinstrret[i]
      |
      v
cpu_event: async_event_slave per PE
      |
      | cpu_sys_coreinstrret_req[i] / sys_cpu_coreinstrret_ack[i]
      v
sys_event: async_event_master per PE
      |
      v
cb_coreinstrret[i]
```

这里的命名规律：

- `*_req` 始终由事件源所在 domain 的 slave FSM 发起。
- `*_ack` 由目标 domain 的 master 返回。
- master 最终输出一个本地单拍 pulse。

## 4. CPU event wrapper

`perseus_cb_cpu_event` 的端口见 [verilog/perseus_cb_cpu_event.sv:30](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_event.sv:30)。

| 端口族 | 信号 | 含义 |
|---|---|---|
| CPU-facing event | `cb_eventi`、`cpu_evento` | SYS->CPU event 输入、CPU->SYS event 输出 |
| core retired | `cpu_coreinstrret` | CPU retired instruction event |
| NEON/VPU active | `cpu_neonqactive` | CPU side VPU/NEON qactive 信息 |
| SYS->CPU event CDC | `sys_cpu_eventi_req`、`cpu_sys_eventi_ack` | SYS event 到 CPU eventi |
| CPU->SYS event CDC | `cpu_sys_evento_req`、`sys_cpu_evento_ack` | CPU evento 到 SYS evento |
| CPU->SYS retired CDC | `cpu_sys_coreinstrret_req`、`sys_cpu_coreinstrret_ack` | retired pulse 到 SYS |
| WFE block | `wfe_event_block` | WFE event 不应立即放给 CPU 时的 block 条件 |
| low power | `event_clk_*`、`event_powerdown_*` | event local clock and power Q-channel |

CPU side 对 `cpu_evento` 的处理很直接：所有 PE 的 `cpu_evento` 被 OR 成 `cpu_evento_all`，见 [verilog/perseus_cb_cpu_event.sv:90](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_event.sv:90)。也就是说，CPU->SYS 的 `cb_evento` 是一个 aggregate event，不保留 PE id。

三类 CDC 实例：

- `cpu_evento_all` 进入 `async_event_slave`，生成 `cpu_sys_evento_req`：[verilog/perseus_cb_cpu_event.sv:92](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_event.sv:92)。
- 每个 PE 的 `sys_cpu_eventi_req[i]` 进入 `async_event_master`，输出 `cb_eventi[i]`：[verilog/perseus_cb_cpu_event.sv:117](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_event.sv:117)。
- 每个 PE 的 `cpu_coreinstrret[i]` 进入 `async_event_slave`，生成 `cpu_sys_coreinstrret_req[i]`：[verilog/perseus_cb_cpu_event.sv:132](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_event.sv:132)。

`wfe_event_block` 只作用于 SYS->CPU eventi master。`CMPXABLE=1` 时，`block_activity_master[i] = block_activity_cg | wfe_event_block[i]`，见 [verilog/perseus_cb_cpu_event.sv:109](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_event.sv:109)。这能防止 WFE 低功耗过渡窗口中把 event pulse 过早送给 CPU。

## 5. SYS event wrapper

`perseus_cb_sys_event` 的端口见 [verilog/perseus_cb_sys_event.sv:31](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_event.sv:31)。

| 端口族 | 信号 | 含义 |
|---|---|---|
| system event | `sys_eventi`、`cb_evento` | system event input、CPU event output |
| timer WFE event | `tm_wfe_event` | timer 产生的 WFE event |
| retired output | `cb_coreinstrret` | CPU retired pulse 跨到 SYS 后输出 |
| eventi CDC | `sys_cpu_eventi_req`、`cpu_sys_eventi_ack` | SYS->CPU eventi |
| evento CDC | `cpu_sys_evento_req`、`sys_cpu_evento_ack` | CPU->SYS evento |
| coreinstrret CDC | `cpu_sys_coreinstrret_req`、`sys_cpu_coreinstrret_ack` | CPU->SYS retired event |
| VPU qactive | `cpu_sys_neon_qactive_req`、`sys_cpu_neon_qactive_ack`、`neon_qactive` | CPU qactive 同步到 SYS |
| low power | `cpu_sys_event_powerdown_qreqn`、`sys_cpu_event_powerdown_qacceptn` | event powerdown cross-domain Q-channel |

SYS side 先把 `sys_eventi`打一拍成为 `sys_eventi_q`，再和 timer WFE event 合并，见 [verilog/perseus_cb_sys_event.sv:92](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_event.sv:92) 和 [verilog/perseus_cb_sys_event.sv:99](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_event.sv:99)：

```text
sys_eventi_int[i] = sys_eventi_q | tm_wfe_event[i]
```

每个 PE 一个 `async_event_slave` 把 `sys_eventi_int[i]` 转成 `sys_cpu_eventi_req[i]`，位置：[verilog/perseus_cb_sys_event.sv:119](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_event.sv:119)。

CPU->SYS 的两个方向在 SYS side 用 master 接收：

- `cpu_sys_evento_req` 进入 `async_event_master`，输出 `cb_evento`：[verilog/perseus_cb_sys_event.sv:103](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_event.sv:103)。
- `cpu_sys_coreinstrret_req[i]` 进入 `async_event_master`，输出 `cb_coreinstrret[i]`：[verilog/perseus_cb_sys_event.sv:135](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_event.sv:135)。

## 6. Event req/ack FSM

`perseus_cb_async_event_slave` 是事件源侧，FSM 在 [verilog/perseus_cb_async_event_slave.sv:66](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_event_slave.sv:66)。

| 状态 | 行为 |
|---|---|
| `EVENTS_FSM_IDLE` | 等待 `events` 或 `pend_event`，如果未被 block 就拉起 request |
| `EVENTS_FSM_REQ` | request 已发出，等待对端 ack 同步回来 |
| `EVENTS_FSM_ACK` | request 已放下，等待 ack 也放下，回到 idle |

关键寄存器和信号：

| 信号 | 含义 |
|---|---|
| `event_async_req` | 发给目标 domain 的 request |
| `event_async_ack_sync` | 同步回源 domain 的 ack |
| `pend_event` | block 或 busy 期间捕获到的新 event |
| `events_ready` | FSM idle 且没有 block，可以接收新事件 |
| `event_slv_qactive` | FSM 非 idle 或有 pending event，用于低功耗 |
| `event_slv_fsm_idle` | powerdown accept 的 idle 条件 |

`pend_event` 解决的问题是：事件输入可能只有一拍，但当前 FSM 可能被 `block_activity` 阻断，或者还在处理上一个 request。`next_pend_event = (set_pend_event | pend_event) & ~events_ready`，见 [verilog/perseus_cb_async_event_slave.sv:100](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_event_slave.sv:100)。这样事件不会因为源 pulse 结束而消失。

`perseus_cb_async_event_master` 是目标侧，核心逻辑在 [verilog/perseus_cb_async_event_master.sv:83](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_event_master.sv:83)：

```text
next_event_ack = event_async_req_sync & (~block_activity | event_ack)
eventm         = next_event_ack & ~event_ack
```

含义：

- request 同步到目标 domain 后，master 拉起 ack。
- ack 从 0 到 1 的那一拍产生本地 `eventm` pulse。
- 如果 `block_activity=1`，新的 request 不会被 ack，除非 ack 已经处于保持状态。

## 7. Event block 和 wakeup

SYS side 有两个 block 来源，见 [verilog/perseus_cb_sys_event.sv:175](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_event.sv:175)：

| block | 含义 |
|---|---|
| `block_activity_pwrdn` | event powerdown request 已经进入 stop 方向，不再接受新 SYS->CPU event |
| `block_activity_ret` | CPM 指示当前 core event 需要被阻断 |

`stall_eventi = wfx_ret_allowed_int | cpm_block_event_int`，见 [verilog/perseus_cb_sys_event.sv:90](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_event.sv:90)。stall 会让 event slave 保留 pending event，而不是马上丢弃。

SYS side 还用 `event_slv_qactive` 生成 `event_cpu_wakeup`，见 [verilog/perseus_cb_sys_event.sv:196](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_event.sv:196)。这个信号送到 SYS complex/CPM，表示有 pending SYS->CPU event，可能需要唤醒 CPU。

## 8. NEON/VPU qactive 跨域

`cpu_neonqactive` 不是 pulse event，而是一个 activity level。CPU side 用一个简单 request/ack 保持它，见 [verilog/perseus_cb_cpu_event.sv:150](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_event.sv:150)：

```text
cpu_sys_neon_qactive_req =
  cpu_neonqactive |
  (cpu_sys_neon_qactive_req & ~sys_cpu_neon_qactive_ack_sync)
```

也就是说，只要 CPU side 看到 `cpu_neonqactive=1`，就把 request 拉起；直到 SYS side ack 同步回来才释放。

SYS side 只是同步 request 并打一拍 ack，见 [verilog/perseus_cb_sys_event.sv:151](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_event.sv:151)。`neon_qactive = cpu_sys_neon_qactive_req_sync`，见 [verilog/perseus_cb_sys_event.sv:166](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_event.sv:166)。

这个路径的作用是把 CPU side VPU/NEON activity 可靠送到 SYS side power manager，而不是生成一个 pulse。

## 9. Event low power

CPU side event 模块有完整的 clock Q-channel：

- `event_clk_qreqn/event_clk_qacceptn/event_clk_qdeny/event_clk_qactive`
- Q-channel slave 实例：[verilog/perseus_cb_cpu_event.sv:200](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_event.sv:200)
- local gated clock `clk_g`：[verilog/perseus_cb_cpu_event.sv:222](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_event.sv:222)

`event_powerdown_qactive` 的来源在 [verilog/perseus_cb_cpu_event.sv:179](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_event.sv:179)：

| 来源 | 意义 |
|---|---|
| `event_slv_qactive` | CPU->SYS `cpu_evento` request 未完成 |
| `coreinstrret_slv_qactive` | CPU->SYS retired event 未完成 |
| `cpu_sys_neon_qactive_req/sys_cpu_neon_qactive_ack_sync` | NEON qactive handshake 未完成 |
| `cpu_evento_all/cpu_neonqactive/cpu_coreinstrret` | 源侧当前仍有新 activity |

`event_clk_qactive = |event_mst_qactive | nxt_event_powerdown_qactive`，见 [verilog/perseus_cb_cpu_event.sv:191](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_event.sv:191)。这表示即使只有 SYS->CPU eventi master 正在等待，也要保持 event clock active。

SYS side event powerdown accept 由 `event_idle` 控制，见 [verilog/perseus_cb_sys_event.sv:182](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_event.sv:182) 和 [verilog/perseus_cb_sys_event.sv:192](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_event.sv:192)：

```text
event_idle =
  ~event_mst_qactive
  & ~(|coreinstrret_mst_qactive)
  & (&event_slv_fsm_idle)
```

SYS side 没有 deny。它在 powerdown request 期间等 event idle 后再返回 accept。

在 CPU complex 中，event/timestamp powerdown 属于 group2，见 [verilog/perseus_cb_cpu_cmpx.sv:1501](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1501)。clock group 中 event 和 timestamp 也和 AXI-stream、ATB 一起被聚合，见 [verilog/perseus_cb_cpu_cmpx.sv:1283](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1283)。

## 10. Eventstrmdisable 边界

`cpu_eventstrmdisable` 不是 req/ack event path。它是 CPU side 输入到 timer 的配置电平。

路径是：

```text
cpu_eventstrmdisable
  -> perseus_cb_cpu_slice register
  -> cpu_sys_eventstrmdisable
  -> perseus_cb_sys_slice synchronizer
  -> cpu_sys_eventstrmdisable_sync
  -> perseus_cb_sys_timers
```

CPU slice 寄存位置：[verilog/perseus_cb_cpu_slice.sv:165](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_slice.sv:165)。SYS slice 同步位置：[verilog/perseus_cb_sys_slice.sv:67](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_slice.sv:67)。Timer 使用位置：[verilog/perseus_cb_sys_timers.sv:101](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timers.sv:101)。

这条路径放在 slice 而不是 event module，说明它是配置/电平同步，不是 pulse event CDC。

## 11. Timestamp 总体数据流

Timestamp 有两条 SYS->CPU 多 bit CDC：

```text
Timestamp:
  sys_cntvalue_i[TSTMP_CMPR_W-1:0]
      |
      v
counter_decompress
      |
      v
sys_cntvalue[63:0] + sys_cntvalue_en/init_transfer
      |
      v
async_ts_slave
      |
      | sys_cpu_timestamp_req / cpu_sys_timestamp_ack
      | sys_cpu_timestamp_payload[63:0]
      v
async_ts_master
      |
      v
cb_tsvalueb[63:0] + cb_tsvalueb_en

SPCNT:
  tm0_spcnt[SPCNT_WIDTH-1:0] + tm0_spcntpct
      |
      v
async_ts_slave
      |
      | sys_cpu_spcnt_req / cpu_sys_spcnt_ack
      | sys_cpu_spcnt_payload[SPCNT_WIDTH:0]
      v
async_ts_master
      |
      v
cb_spcnt + cb_spcntpct + cb_spcnten
```

SPCNT 的输入来自 SYS timers。`perseus_cb_sys_timers` 把 full `sys_cntvalue_i[63:0]` 寄存成 `cntvalue_rs`，并输出 `tm0_spcnt_o`、`tm0_spcnten_o`、`tm0_spcntpct_o`，见 [verilog/perseus_cb_sys_timers.sv:166](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timers.sv:166)。

## 12. Counter decompress

SYS timestamp module 输入的 `sys_cntvalue_i` 是 compressed counter，宽度由 `TSTMP_CMPR_W` 决定。`perseus_cb_sys_timestamp` 先实例化 `perseus_cb_counter_decompress`，位置：[verilog/perseus_cb_sys_timestamp.sv:84](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timestamp.sv:84)。

`perseus_cb_counter_decompress` 的状态：

| 状态 | 行为 |
|---|---|
| `IDLE` | 等待新 compressed counter packet |
| `UPR_UPDATE` | 高位差值更新 |
| `LWR_UPDATE` | 低位差值更新 |
| `FULL` | 多拍拼接 full counter |

关键输出：

- `counter_o = counter_full`
- `counter_valid_o = counter_valid_q`

位置：[verilog/perseus_cb_counter_decompress.sv:132](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_counter_decompress.sv:132)。

对 bridge 学习来说，不需要先掌握所有压缩编码细节。重要的是：SYS side 把 compressed `sys_cntvalue_i` 还原成稳定的 full `sys_cntvalue`，并用 `sys_cntvalue_en` 作为 timestamp change pulse。

## 13. Timestamp SYS slave

`perseus_cb_sys_timestamp` 中 timestamp change 条件在 [verilog/perseus_cb_sys_timestamp.sv:101](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timestamp.sv:101)：

```text
sys_tsvalueb_ch = sys_cntvalue_en | init_transfer
```

`init_transfer` 在 timestamp slave 处于 POR 且 powerdown request 是 run 状态时产生，见 [verilog/perseus_cb_sys_timestamp.sv:103](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timestamp.sv:103)。这保证 CPU side 在上电/恢复后至少能收到一次当前 timestamp。

timestamp slave 实例：[verilog/perseus_cb_sys_timestamp.sv:111](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timestamp.sv:111)。它把 `sys_cntvalue` 锁进 `sys_cpu_timestamp_payload`，并发出 `sys_cpu_timestamp_req`。

SPCNT slave 只在 `SPCNT_EN=1` 时实例化，位置：[verilog/perseus_cb_sys_timestamp.sv:130](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timestamp.sv:130)。它的 change 条件：

```text
spcnt_ch = ((SPCNT_EN == 1) & tm0_spcnten) | mpmm_transfer_en
```

当前 RTL 中 `mpmm_transfer_en = 1'b0`，见 [verilog/perseus_cb_sys_timestamp.sv:127](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timestamp.sv:127)，所以 SPCNT 主要由 timer 侧 `tm0_spcnten` 驱动。

## 14. Timestamp slave FSM

`perseus_cb_async_ts_slave` 是多 bit payload 的源侧 FSM，状态在 [verilog/perseus_cb_async_ts_slave.sv:50](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_ts_slave.sv:50)。

| 状态 | 行为 |
|---|---|
| `TIMESTAMP_FSM_POR` | 复位/低功耗恢复入口，等 `ts_pwrdn_qreqn_sync=1` |
| `TIMESTAMP_FSM_IDLE` | 等 `ts_ch`，如果 powerdown 请求到来则进 PWRDN |
| `TIMESTAMP_FSM_REQ` | request 已发出，等目标侧 ack 匹配 |
| `TIMESTAMP_FSM_PWRDN` | 等 req/ack 都回 idle，再回 POR |

关键机制：

| 信号 | 含义 |
|---|---|
| `ts_payload_en` | 只有 idle 且 powerdown 运行态时，才锁存新的 `ts_in` |
| `ts_req` | 源侧发给目标侧的 request |
| `ts_ack_sync` | 目标侧 ack 同步回来 |
| `ts_transfer_complete` | `ts_ack_sync` 和 `ts_req` 相等，说明握手完成 |
| `ts_slave_por` | powerdown accept 使用的“已经回到 POR 安全点” |
| `ts_slave_idle` | 当前可以接收新的 `ts_ch` |

`ts_payload_en = ts_ch & ts_pwrdn_qreqn_sync & state==IDLE`，见 [verilog/perseus_cb_async_ts_slave.sv:61](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_ts_slave.sv:61)。这保证 payload 只在安全状态锁存，锁存后直到 handshake 完成之前保持稳定。

## 15. Timestamp CPU master

`perseus_cb_async_ts_master` 是目标侧，实例在 CPU timestamp module 内：

- timestamp master：[verilog/perseus_cb_cpu_timestamp.sv:94](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_timestamp.sv:94)
- SPCNT master：[verilog/perseus_cb_cpu_timestamp.sv:108](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_timestamp.sv:108)

master 的核心逻辑在 [verilog/perseus_cb_async_ts_master.sv:50](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_ts_master.sv:50)：

```text
sample = ts_req_sync ^ ts_ack
```

当 `sample=1` 时：

- `ts_ack <= ts_req_sync`
- `cdc_req_payload <= ts_payload`
- `ts_ch <= 1`

也就是说，CPU side 每次看到 request 和本地 ack 不一致，就采样一次 payload，并把 ack 更新到 request 的相同值。这里的 request/ack 更像 toggle handshake，而不是单纯脉冲。

CPU timestamp 输出：

| 输出 | 来源 |
|---|---|
| `cb_tsvalueb` | timestamp master 的 `ts_out` |
| `cb_tsvalueb_en` | timestamp master 的 `ts_ch` |
| `cb_spcnt` | SPCNT master payload 低 `SPCNT_WIDTH` bit |
| `cb_spcntpct` | SPCNT payload 最高 bit |
| `cb_spcnten` | `cb_spcnten_int & timestamp_clk_qreqn & timestamp_powerdown_qreqn` |

`cb_spcnten` 的 gating 在 [verilog/perseus_cb_cpu_timestamp.sv:123](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_timestamp.sv:123)。这防止 timestamp clock stop 或 powerdown request 期间继续向 CPU side 声明 SPCNT 更新有效。

## 16. Timestamp low power

CPU timestamp module 的 low-power 很轻：

- `timestamp_clk_qacceptn` 直接跟随 `timestamp_clk_qreqn`，见 [verilog/perseus_cb_cpu_timestamp.sv:75](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_timestamp.sv:75)。
- `timestamp_clk_qdeny = 0`。
- `timestamp_clk_qactive = 0`。
- `timestamp_powerdown_qactive = 0`。
- `timestamp_powerdown_qdeny = 0`。

这说明 timestamp CPU side 不用本地 clock qactive 阻止关钟；真正 powerdown accept 在 SYS side 等 timestamp/SPCNT slave FSM 进入 POR。

SYS timestamp powerdown accept 逻辑在 [verilog/perseus_cb_sys_timestamp.sv:154](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timestamp.sv:154)：

```text
fsm_in_por = timestamp_slave_por & spcnt_slave_por
sys_cpu_timestamp_powerdown_qacceptn =
  cpu_sys_powerdown_qreqn_sync |
  (old_acceptn & ~fsm_in_por)
```

低有效 Q-channel 语义下，`qacceptn=0` 表示 accept stop。这个表达式的意思是：

- CPU side 请求 run 时，`qacceptn` 保持 1。
- CPU side 请求 powerdown 时，SYS side 等两个 slave FSM 都回到 POR，再允许 `qacceptn` 变 0。

event/timestamp powerdown 在 CPU complex 里属于 group2，见 [verilog/perseus_cb_cpu_cmpx.sv:1514](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1514)。

## 17. 为什么这样设计

### 17.1 Pulse event 用 req/ack，而不是同步 pulse

单拍 pulse 直接跨域同步很容易丢。`async_event_slave` 把源 pulse 转成 level request，`async_event_master` ack 后再在目标域产生单拍 pulse。这样事件不会依赖两个时钟的相位关系。

### 17.2 Pending event 解决 block 窗口

WFE、retention、powerdown、clock gate 都可能暂时阻断 event delivery。`pend_event` 让事件在阻断期间保留，等 `events_ready` 后再发 request。

### 17.3 Timestamp payload 必须被锁住

64-bit timestamp 如果逐 bit 同步，CPU side 可能采到新旧 bit 混合。`async_ts_slave` 在源域锁住完整 payload，然后通过 request/ack 告诉目标域什么时候采样。只要源域在 ack 前保持 payload 不变，目标域采样就是一致的。

### 17.4 Init transfer 保证恢复后 CPU 有时间基准

`init_transfer` 让 timestamp slave 从 POR 回到运行时主动发一次当前 counter。这样 CPU side 不需要等下一次 `sys_cntvalue_en` 才知道当前时间值。

### 17.5 Event/timestamp power group 放在 ATB/CHI 之前

event/timestamp 属于控制和时间基准，不涉及大 payload FIFO 或 CHI link。把它们放在 group2，早于 ATB group3 和 CHI group4，能先清掉轻量控制 CDC，再进入更深层 trace/coherency drain。

## 18. 收益和取舍

收益：

- 不用为每个 event 建 FIFO，面积和控制复杂度低。
- pulse 不会因为跨域相位关系丢失。
- event block/pending 能和 WFE/retention/powerdown 协同。
- timestamp 多 bit payload 有稳定采样协议。
- timestamp/SPCNT powerdown 能等 outstanding transfer 退出安全状态。

取舍：

- Event req/ack 每次只能处理一个 outstanding event，连续高频 pulse 会被合并或排队成 pending。
- CPU `cpu_evento` 多 PE 被 OR 成一个 aggregate event，SYS side 看不到具体 PE 来源。
- timestamp 不是 FIFO，如果 source 在 handshake busy 时继续产生变化，只能等 FSM 回到 idle 后接受下一次 `ts_ch`。
- qactive/debug 要同时看源事件、slave FSM、master ack 和 block 条件，不能只看最终 pulse。

## 19. 最终硬件行为

SYS->CPU eventi：

1. SYS side `sys_eventi` 或 `tm_wfe_event[i]` 产生。
2. SYS side event slave 锁住 pending event 并拉起 `sys_cpu_eventi_req[i]`。
3. CPU side event master 同步 request。
4. 如果未被 `block_activity_master[i]` 阻断，CPU side 拉起 ack 并产生单拍 `cb_eventi[i]`。
5. SYS side 看到 ack 后释放 request，等待 ack 释放后回 idle。

CPU->SYS evento：

1. CPU side 把 `cpu_evento` OR 成 `cpu_evento_all`。
2. CPU side event slave 发 `cpu_sys_evento_req`。
3. SYS side event master 输出单拍 `cb_evento`。
4. SYS side ack 回 CPU side，完成握手。

CPU->SYS coreinstrret：

1. 每个 PE 的 `cpu_coreinstrret[i]` 进入独立 event slave。
2. SYS side 对应 master 输出 `cb_coreinstrret[i]`。
3. 这个路径保留 PE 粒度，不像 `cpu_evento` 那样 OR 聚合。

Timestamp：

1. SYS side 解压 `sys_cntvalue_i`，产生 `sys_cntvalue` 和 `sys_cntvalue_en`。
2. timestamp slave 在 idle 且 powerdown run 时锁存 payload。
3. slave 发 `sys_cpu_timestamp_req`。
4. CPU master 看到 `ts_req_sync ^ ts_ack` 后采样 `sys_cpu_timestamp_payload`。
5. CPU master 输出 `cb_tsvalueb`，并打一拍 `cb_tsvalueb_en`。
6. CPU master 更新 ack，SYS slave 完成本次传输。

SPCNT：

1. SYS timers 输出 `tm0_spcnt/tm0_spcntpct/tm0_spcnten`。
2. SYS timestamp 的 SPCNT slave 锁存 `{tm0_spcntpct, tm0_spcnt}`。
3. CPU timestamp 的 SPCNT master 输出 `cb_spcntpct/cb_spcnt`。
4. `cb_spcnten` 只在 clock/power 都 run 时有效。

## 20. 建议波形和 debug 信号

### 20.1 SYS->CPU eventi

```text
sys_eventi
tm_wfe_event
sys_eventi_q
sys_eventi_int
stall_eventi
block_activity
event_slv_state
pend_event
sys_cpu_eventi_req
cpu_sys_eventi_ack
block_activity_master
event_mst_qactive
cb_eventi
event_cpu_wakeup
```

### 20.2 CPU->SYS evento

```text
cpu_evento
cpu_evento_all
cpu_sys_evento_req
sys_cpu_evento_ack
event_slv_qactive
cb_evento
```

### 20.3 Coreinstrret

```text
cpu_coreinstrret
cpu_sys_coreinstrret_req
sys_cpu_coreinstrret_ack
coreinstrret_slv_qactive
coreinstrret_mst_qactive
cb_coreinstrret
```

### 20.4 NEON/VPU qactive

```text
cpu_neonqactive
cpu_sys_neon_qactive_req
sys_cpu_neon_qactive_ack
cpu_sys_neon_qactive_req_sync
neon_qactive
```

### 20.5 Timestamp

```text
sys_cntvalue_i
sys_cntvalue_en_i
counter_full
counter_valid_o
sys_cntvalue
sys_cntvalue_en
init_transfer
sys_tsvalueb_ch
ts_slv_state
ts_payload
sys_cpu_timestamp_req
cpu_sys_timestamp_ack
ts_req_sync
sample
cb_tsvalueb
cb_tsvalueb_en
```

### 20.6 SPCNT

```text
tm0_spcnt
tm0_spcntpct
tm0_spcnten
spcnt_ch
sys_cpu_spcnt_payload
sys_cpu_spcnt_req
cpu_sys_spcnt_ack
cb_spcnt
cb_spcntpct
cb_spcnten_int
cb_spcnten
```

### 20.7 Low power

```text
event_clk_qreqn
event_clk_qacceptn
event_clk_qdeny
event_clk_qactive
event_powerdown_qreqn
event_powerdown_qacceptn
event_powerdown_qdeny
event_powerdown_qactive
cpu_sys_event_powerdown_qreqn
sys_cpu_event_powerdown_qacceptn
event_idle
timestamp_powerdown_qreqn
timestamp_powerdown_qacceptn
cpu_sys_timestamp_powerdown_qreqn
sys_cpu_timestamp_powerdown_qacceptn
timestamp_slave_por
spcnt_slave_por
fsm_in_por
pwr_grp2_qreqn
pwr_grp2_qacceptn
pwr_grp2_qactive
```

## 21. 常见误读

1. `async_event_master` 不是事件源，它是目标域输出 pulse 的一侧。
2. `async_event_slave` 不是低功耗 slave，它是事件源侧 request FSM。
3. `cpu_evento` 多 PE 被 OR 后才跨到 SYS side，因此 `cb_evento` 没有 PE id。
4. `cpu_coreinstrret` 是 per PE 独立跨域，不是 OR 聚合。
5. `wfe_event_block` 会阻止 CPU side 立即 ack `eventi`，但 pending event 不会丢。
6. `event_cpu_wakeup` 来自 SYS side event slave qactive，不是最终 `cb_eventi` pulse。
7. `cpu_neonqactive` 不是 event pulse，它走 level request/ack。
8. `cb_tsvalueb_en` 是 CPU side master 采样 payload 的 pulse，不是 SYS side `sys_cntvalue_en` 的直接同步。
9. timestamp powerdown accept 要等 slave FSM 回 POR，而不是只看 `ts_req=0`。
10. `timestamp_clk_qactive=0` 不代表 timestamp CDC 没有状态，只是 CPU timestamp wrapper 不用 qactive 阻止 clock Q-channel。

## 22. 自检问题

1. `async_event_slave` 和 `async_event_master` 哪一侧是事件源？
2. `pend_event` 解决什么问题？
3. 为什么 `cpu_evento` 要 OR 成 `cpu_evento_all`？这会丢掉什么信息？
4. 为什么 `cpu_coreinstrret` 不 OR 聚合？
5. `wfe_event_block` 为什么只作用在 CPU side `eventi` master？
6. `event_idle` 为什么要同时检查 `event_mst_qactive`、`coreinstrret_mst_qactive` 和所有 `event_slv_fsm_idle`？
7. `cpu_neonqactive` 为什么不能用普通 event pulse CDC？
8. timestamp 为什么不能逐 bit 同步？
9. `async_ts_master` 中 `sample = ts_req_sync ^ ts_ack` 表示什么？
10. `init_transfer` 为什么在 timestamp slave 从 POR 回 run 时需要？
11. `cb_spcnten` 为什么还要被 `timestamp_clk_qreqn` 和 `timestamp_powerdown_qreqn` gate？
12. 如果 CPU 收不到 `cb_eventi`，你会先检查 `sys_cpu_eventi_req`、`cpu_sys_eventi_ack`、`wfe_event_block` 还是 `pend_event`？
13. 如果 timestamp powerdown 不 accept，应该看 `timestamp_slave_por`、`spcnt_slave_por` 还是 `cpu_sys_powerdown_qreqn_sync`？

## 23. 本模块学习边界

本篇已经完成：

- eventi、evento、coreinstrret 三类 event CDC。
- `async_event_slave/master` 的 req/ack FSM、pending event 和 block 语义。
- NEON/VPU qactive 的 level request/ack。
- event clock/power Q-channel 和 SYS side powerdown accept 条件。
- timestamp counter decompress 到 SYS full counter 的边界。
- `async_ts_slave/master` 的多 bit payload request/ack 机制。
- timestamp/SPCNT 输出到 CPU side 的行为和 low-power gating。
- eventstrmdisable 作为 slice 电平同步的边界。

还没有展开：

- `perseus_cb_sys_timers.sv` / `perseus_cb_timer.sv` 的 timer register、IRQ、WFE event、SRI 行为。
- `perseus_cb_thread_reset_ctl.sv` 的 thread/timer reset 时序。
- `perseus_cb_crg.sv`、`perseus_cb_reset_cntr.sv`、`perseus_cb_sys_crg.sv`、`perseus_cb_cpu_crg.sv` 的 reset/clock 细节。

下一篇建议进入 timer 和 SRI path。前面的 AXI-stream 已经解释了 SRI request/response 如何过桥，本篇解释了 timestamp/SPCNT 如何进入 CPU side；下一步把 `perseus_cb_sys_timers.sv` 和 `perseus_cb_timer.sv` 接起来，就能完整理解 timer register、timer IRQ、WFE event 和 reset interaction。
