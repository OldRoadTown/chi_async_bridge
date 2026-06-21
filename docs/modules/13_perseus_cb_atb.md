# 13 - perseus_cb_cpu_atb / perseus_cb_sys_atb

结论：ATB trace path 是 Perseus CPU Bridge 里专门承载 trace 数据的 CPU->SYS 单向 CDC 通路。它复用 `perseus_cb_async_tx/rx` FIFO kernel，但又在普通 trace payload 之外增加了 flush marker、flush request/ack/enable、SYS->CPU syncreq 事件 CDC，以及一套独立的 ATB clock/power Q-channel 低功耗控制。

这一课重点看这些文件：

- [verilog/perseus_cb_cpu_atb.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_atb.sv:27)
- [verilog/perseus_cb_sys_atb.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_atb.sv:22)
- [verilog/perseus_cb_async_atb_in.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_atb_in.sv:22)
- [verilog/perseus_cb_async_atb_out.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_atb_out.sv:22)
- [verilog/perseus_cb_async_tx.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:22)
- [verilog/perseus_cb_async_rx.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:22)
- [verilog/perseus_cb_async_event_slave.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_event_slave.sv:22)
- [verilog/perseus_cb_async_event_master.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_event_master.sv:22)

## 1. 模块定位

`perseus_cb_cpu_atb` 在 CPU half，靠近 CPU trace source 和 `sharedclk`。它负责把 CPU 侧 ATB 数据打包成 CDC FIFO payload，并处理从 SYS side 反向来的 flush request 和 sync request。实例位置在 [verilog/perseus_cb_cpu.sv:854](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:854)。

`perseus_cb_sys_atb` 在 SYS half，靠近 system ATB sink 和 `atclk`。它负责从 CDC FIFO 读出 payload，恢复成 `cb_atdata/cb_atbytes/cb_atid/cb_atvalid`，并把 system-facing flush/syncreq 语义转换成跨域 request/ack。实例位置在 [verilog/perseus_cb_sys.sv:940](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:940)。

这条路径的主方向是：

```text
CPU trace source
  cpu_atvalid / cpu_atdata / cpu_atbytes / cpu_atid
        |
        v
perseus_cb_cpu_atb
        |
        | cpu_sys_atb_wptr / cpu_sys_atb_fifo_data
        v
perseus_cb_sys_atb
        |
        v
system ATB sink
  cb_atvalid / cb_atdata / cb_atbytes / cb_atid
```

同时有两条反向控制路径：

```text
Flush:
  sys_afvalid -> sys_cpu_atb_flushreq -> CPU-side cb_afvalid/cpu_afready
              -> cpu_sys_atb_flushack/cpu_sys_atb_flushen
              -> optional flush marker in FIFO -> cb_afready

Sync request:
  sys_syncreq -> sys_cpu_atb_syncreq_req
              -> cpu_sys_atb_syncreq_ack -> cb_syncreq pulse
```

## 2. 解决什么问题

ATB 不是简单的“把数据从 CPU 打到 SYS”的 FIFO，它同时要解决四类问题。

第一，trace 数据跨时钟域。CPU trace source 在 CPU/shared clock 侧，system ATB sink 在 `atclk` 侧。数据需要 CDC FIFO，而不是直接同步每个 bit。

第二，flush 需要顺序语义。SYS side 收到 `sys_afvalid` 时，不能只向 CPU side 发一个独立 pulse，然后马上向 SYS sink 回 `cb_afready`。如果 FIFO 里已有 trace 数据，flush 完成必须排在这些数据之后，否则 system side 可能误以为 trace 已经全部排空。

第三，syncreq 是反向事件。`sys_syncreq` 从 SYS side 来，最终要在 CPU side 变成 `cb_syncreq` pulse。它不是 trace 数据，所以走 event req/ack CDC，而不是塞进 ATB trace FIFO。

第四，低功耗进入时要保证 trace/flush/syncreq 都收尾。ATB 没有 CHI 的 linkactive/credit 协议，但仍有 FIFO pointer、flush handshake、syncreq FSM、Q-channel 和 clock gate，因此必须有自己的 powerdown drain 条件。

硬件上得到的结果是：

- trace payload 用 `async_tx/rx` FIFO 保序跨域。
- flush marker 和 trace payload 共享同一个 FIFO，从而天然保序。
- syncreq 使用 request/ack event CDC，避免把 pulse 丢在跨域边界。
- ATB 的 clock/power Q-channel 可以独立于 CHI/AXI-stream 被 CPU complex 编排。

## 3. 参数和 payload layout

ATB 宽度来自 [verilog/perseus_cb_pkg.sv:360](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:360) 和 [verilog/perseus_cb_params.sv:32](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:32)：

| 名称 | 默认值 | 含义 |
|---|---:|---|
| `ATB_TDATA_W` | 32 | ATB trace data |
| `ATB_BYTES_W` | 2 | 当前 beat 有效 byte 数 |
| `ATB_ID_W` | 7 | trace source id |
| `ATB_DATA_W` / `PERSEUS_CB_ATB_FIFO_WIDTH` | 42 | FIFO payload 宽度 |
| `PERSEUS_CB_ATB_FIFO_DEPTH` | `2+CPU_SYNC_LEVELS+SYS_SYNC_LEVELS` | 吸收两侧 pointer 同步延迟 |

42 bit payload 的布局是：

```text
payload[41]      : flush marker
payload[40:34]   : atid
payload[33:32]   : atbytes
payload[31:0]    : atdata
```

这个最高位很关键。它不是外部 ATB 协议的数据位，而是 bridge 内部插入的 marker。`perseus_cb_async_atb_in` 在 [verilog/perseus_cb_async_atb_in.sv:101](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_atb_in.sv:101) 用 `insert_pkt` 作为最高位。`perseus_cb_async_atb_out` 在 [verilog/perseus_cb_async_atb_out.sv:103](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_atb_out.sv:103) 用这个 bit 区分 `flush_vld` 和 `trace_vld`。

## 4. CPU wrapper 接口分组

`perseus_cb_cpu_atb` 的端口可以分成六组，见 [verilog/perseus_cb_cpu_atb.sv:31](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_atb.sv:31)。

| 端口族 | 代表信号 | 含义 |
|---|---|---|
| clock/reset | `clk`、`poreset_n`、`dftcgen`、`force_rcg_enable` | CPU side local clock/reset/clock gate 控制 |
| CPU-facing ATB | `cpu_atvalid`、`cpu_atdata`、`cpu_atbytes`、`cpu_atid`、`cb_atready` | CPU trace source 到 bridge 的数据入口 |
| CPU-facing flush | `cb_afvalid`、`cpu_afready` | bridge 向 CPU trace source 发 flush request，并等待 source ready |
| CPU-facing syncreq | `cb_syncreq` | SYS syncreq 跨域后在 CPU side 形成单拍事件 |
| ATB FIFO | `cpu_sys_atb_wptr`、`cpu_sys_atb_fifo_data`、`sys_cpu_atb_rptr` | CPU write pointer/data 和 SYS read pointer |
| ATB flush/syncreq CDC | `sys_cpu_atb_flushreq`、`cpu_sys_atb_flushack`、`cpu_sys_atb_flushen`、`sys_cpu_atb_syncreq_req`、`cpu_sys_atb_syncreq_ack` | SYS->CPU 控制 handshake |
| low power | `atb_*_qreqn/qacceptn/qdeny/qactive`、`cpu_sys_atb_powerdown_qreqn`、pointer reset | ATB clock/power Q-channel 和 FIFO pointer reset |

CPU wrapper 本身不直接实现 trace 数据寄存，它主要实例化：

- syncreq master：[verilog/perseus_cb_cpu_atb.sv:129](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_atb.sv:129)
- CPU power controller：[verilog/perseus_cb_cpu_atb.sv:148](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_atb.sv:148)
- TX powerdown drain：[verilog/perseus_cb_cpu_atb.sv:195](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_atb.sv:195)
- ATB input adapter：[verilog/perseus_cb_cpu_atb.sv:234](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_atb.sv:234)
- async TX FIFO：[verilog/perseus_cb_cpu_atb.sv:265](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_atb.sv:265)
- local RCG：[verilog/perseus_cb_cpu_atb.sv:292](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_atb.sv:292)

## 5. SYS wrapper 接口分组

`perseus_cb_sys_atb` 的端口见 [verilog/perseus_cb_sys_atb.sv:25](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_atb.sv:25)。

| 端口族 | 代表信号 | 含义 |
|---|---|---|
| clock/reset | `atclk`、`natreset`、`sys_dftcgen` | system ATB clock/reset |
| system-facing clock Q | `sys_atclkqreqn`、`cb_atclkqacceptn`、`cb_atclkqdeny`、`cb_atclkqactive` | SYS ATB clock gate Q-channel |
| ATB output | `sys_atready`、`cb_atvalid`、`cb_atdata`、`cb_atbytes`、`cb_atid`、`cb_atwakeup` | bridge 到 system trace sink 的 ATB beat |
| flush input | `sys_afvalid`、`cb_afready` | system side flush request 和 bridge ready |
| syncreq input | `sys_syncreq` | system side sync request |
| ATB FIFO | `cpu_sys_atb_wptr`、`cpu_sys_atb_fifo_data`、`sys_cpu_atb_rptr` | SYS read pointer 和 CPU write pointer/data |
| low power | `cpu_sys_atb_powerdown_qreqn`、`sys_cpu_atb_powerdown_qacceptn/qdeny/qactive`、pointer reset | CPU->SYS powerdown Q-channel 和 FIFO pointer reset |

`cb_atwakeup` 直接等于 `cb_atvalid`，见 [verilog/perseus_cb_sys_atb.sv:111](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_atb.sv:111)。也就是说，只要 bridge 正在向 system ATB sink 输出 trace beat，就同时声明 wakeup。

SYS wrapper 主要实例化：

- async RX FIFO：[verilog/perseus_cb_sys_atb.sv:115](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_atb.sv:115)
- ATB output adapter：[verilog/perseus_cb_sys_atb.sv:142](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_atb.sv:142)
- syncreq slave：[verilog/perseus_cb_sys_atb.sv:173](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_atb.sv:173)
- SYS power controller：[verilog/perseus_cb_sys_atb.sv:191](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_atb.sv:191)
- RX pointer reset powerdown helper：[verilog/perseus_cb_sys_atb.sv:237](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_atb.sv:237)
- local RCG：[verilog/perseus_cb_sys_atb.sv:271](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_atb.sv:271)

## 6. 主数据流

普通 trace beat 的路径如下：

```text
cpu_atvalid/cpu_atdata/cpu_atbytes/cpu_atid
        |
        v
perseus_cb_async_atb_in
  payload = {1'b0, atid, atbytes, atdata}
  valid[0] = atvalid
  atready = ~fifo_full[0] and no pending flush marker
        |
        v
perseus_cb_async_tx
  stores payload in CPU clock domain FIFO RAM
  toggles cpu_sys_atb_wptr
        |
        | cpu_sys_atb_fifo_data + cpu_sys_atb_wptr
        v
perseus_cb_async_rx
  synchronizes wptr into atclk domain
  reads entry when ready
  toggles sys_cpu_atb_rptr
        |
        v
perseus_cb_async_atb_out
  trace_vld = stored valid and marker bit is 0
  cb_atvalid = trace_vld
  ready = atready when holding trace
        |
        v
system ATB sink
```

CPU side 的 `async_tx` 实际只用单 lane。`perseus_cb_cpu_atb` 把 `valid[1:0]` 接进 `async_tx`，但 `perseus_cb_async_atb_in` 在 [verilog/perseus_cb_async_atb_in.sv:99](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_atb_in.sv:99) 始终驱动 `valid[1]=0`。`payload0` 和 `payload1` 在 [verilog/perseus_cb_cpu_atb.sv:280](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_atb.sv:280) 都接同一个 payload，但 lane 1 不会真正写入。

SYS side 的 `async_rx` 也只消费 lane 0。`ready` 在 [verilog/perseus_cb_sys_atb.sv:133](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_atb.sv:133) 接成 `{1'b0, ready}`，`valid[0]` 在 [verilog/perseus_cb_sys_atb.sv:151](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_atb.sv:151) 送入 `async_atb_out`。

## 7. CPU input adapter

`perseus_cb_async_atb_in` 是 CPU trace source 和 async FIFO 之间的适配器。

普通数据路径的核心信号：

| 信号 | 含义 |
|---|---|
| `fifo_ready` | FIFO 当前 lane 0 可写，且没有 flush marker 要优先插入 |
| `atready` | 直接等于 `fifo_ready`，反馈给 CPU trace source |
| `valid[0]` | 有普通 trace beat，或者要插入 flush marker |
| `payload` | `{insert_pkt, atid, atbytes, atdata}` |
| `in_qactive` | 当前 CPU input 有 `atvalid` |
| `input_empty` | 当前 CPU input 没有 `atvalid` |

注意 `input_empty = ~atvalid`，见 [verilog/perseus_cb_async_atb_in.sv:111](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_atb_in.sv:111)。它只描述外部 trace input 是否空，不等价于整个 ATB path 空。真正 powerdown drain 还要同时看 `tx_fifo_empty`、pointer reset 和 SYS side ack。

`insert_pkt` 是 flush marker 插入条件，见 [verilog/perseus_cb_async_atb_in.sv:94](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_atb_in.sv:94)。它来自两个来源：

- `flush_done`：CPU side 已经把 `cb_afvalid` 送给 trace source，并看到 `cpu_afready`。
- `hold_pkt`：flush_done 时 FIFO lane 0 满了，marker 不能当拍写入，需要保留到之后写入。

因此 flush marker 和普通 trace beat 的优先级是：

```text
if flush_done or hold_pkt:
    write marker payload
    block ordinary atready
else if atvalid and FIFO has space:
    write trace payload
```

这样做的原因是 flush marker 必须表达“flush 已经到达 CPU trace source 并完成”，而不是普通 trace 数据。marker 写进同一个 FIFO 后，SYS side 只有在读到它时才知道此前所有 trace entry 都已经过桥。

## 8. Flush handshake

Flush 是 ATB path 最容易误读的部分。

SYS side 的入口是 `sys_afvalid`。`perseus_cb_async_atb_out` 在 [verilog/perseus_cb_async_atb_out.sv:133](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_atb_out.sv:133) 生成 `flushreq`：

```text
sys_afvalid high and CPU-side flushack not seen
        |
        v
sys_cpu_atb_flushreq stays high until cb_afready
```

CPU side 的 `perseus_cb_async_atb_in` 把 `flushreq` 同步到 CPU domain，见 [verilog/perseus_cb_async_atb_in.sv:115](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_atb_in.sv:115)，然后决定是否向 CPU trace source 发 `cb_afvalid`。

普通 flush 成功路径：

```text
SYS: sys_afvalid = 1
SYS: flushreq = 1
CPU: flushreq_sync = 1
CPU: cb_afvalid = 1
CPU: cpu_afready = 1
CPU: flush_done = 1
CPU: cpu_sys_atb_flushack = 1
CPU: insert_pkt = 1
CPU: write marker payload into FIFO
SYS: read marker, flush_vld = 1
SYS: cb_afready = 1
```

这里有一个关键保序点：`cb_afready` 不是在 CPU side `flushack` 返回时就立刻无条件给 SYS side。`perseus_cb_async_atb_out` 的 `afready` 在 [verilog/perseus_cb_async_atb_out.sv:144](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_atb_out.sv:144) 由三类条件产生：

| 条件 | 含义 |
|---|---|
| `flush_vld` | 读到了 FIFO 中的 flush marker，可以完成 SYS side flush |
| `~flushen_sync` | CPU side 声明当前 flush 可以 bypass，不需要等 marker |
| `block_interface_cg` | clock gate block 期间直接让接口收尾 |

所以普通情况下，SYS side 要等 marker 真正经过 FIFO 才会看到 `cb_afready`。这保证了 flush marker 前面的 trace data 已经按 FIFO 顺序输出或被消费。

### 8.1 `flushen` 和 WFX

`perseus_cb_async_atb_in` 中 `block_flush` 的定义在 [verilog/perseus_cb_async_atb_in.sv:130](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_atb_in.sv:130)：

```text
block_flush = wfxreq & afready & ~afvalid_q
```

这里的 `wfxreq` 来自 CPU complex 的 `idle_atb_wfxreq`，实例连接在 [verilog/perseus_cb_cpu_atb.sv:261](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_atb.sv:261)。CPU complex 在所有 core 都处于 WFX request 条件时拉起它，见 [verilog/perseus_cb_cpu_cmpx.sv:684](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:684)。

当 `block_flush=1` 且 ATB FIFO/input 都空时，`flushen` 会变 0，见 [verilog/perseus_cb_async_atb_in.sv:133](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_atb_in.sv:133)。这表示：

- CPU trace side 正在进入 WFX 相关低功耗场景。
- 当前没有 trace input，也没有 FIFO activity。
- 这次 SYS flush 不需要再强行打到 CPU trace source，也不需要插入 marker。
- SYS side 可以通过 `~flushen_sync` 直接产生 `cb_afready`。

这不是丢 flush，而是在“没有待 flush trace”的条件下把 flush 变成可旁路的 handshake。

## 9. SYS output adapter

`perseus_cb_async_atb_out` 做两件事：

1. 把 `async_rx` 的 payload 保持成一拍或多拍可输出的 ATB beat。
2. 识别 flush marker，并把它转成 `cb_afready`，而不是 `cb_atvalid`。

关键寄存器：

| 寄存器 | 位置 | 含义 |
|---|---|---|
| `cdc_fifo_payload` | [verilog/perseus_cb_async_atb_out.sv:76](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_atb_out.sv:76) | 保存从 FIFO 读出的 42-bit payload |
| `atb_rdata_vld` | [verilog/perseus_cb_async_atb_out.sv:94](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_atb_out.sv:94) | 当前 output adapter 内是否有未消费 payload |
| `flushreq` | [verilog/perseus_cb_async_atb_out.sv:136](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_atb_out.sv:136) | SYS side flush request 正在跨域请求 CPU side |

`trace_vld` 和 `flush_vld` 互斥：

| 信号 | 生成条件 | 结果 |
|---|---|---|
| `trace_vld` | `atb_rdata_vld` 且 marker bit 为 0 | 驱动 `cb_atvalid` |
| `flush_vld` | `atb_rdata_vld` 且 marker bit 为 1 | 驱动 `cb_afready` |

`ready = ~trace_vld | atready`，见 [verilog/perseus_cb_async_atb_out.sv:113](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_atb_out.sv:113)。这句话的硬件意义是：

- 当前没有 trace beat 时，可以继续从 FIFO 读。
- 当前是 flush marker 时，也可以继续读，因为 marker 不需要等待 `sys_atready`。
- 当前是普通 trace beat 且 `sys_atready=0` 时，必须 hold payload，不能推进 `rptr`。

## 10. Syncreq CDC

Syncreq 和 trace FIFO 是两条独立路径。

SYS side 使用 `perseus_cb_async_event_slave`，实例在 [verilog/perseus_cb_sys_atb.sv:173](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_atb.sv:173)。它接收 `sys_syncreq`，通过 `sys_cpu_atb_syncreq_req` 发起跨域 request，并等待 `cpu_sys_atb_syncreq_ack`。

CPU side 使用 `perseus_cb_async_event_master`，实例在 [verilog/perseus_cb_cpu_atb.sv:129](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_atb.sv:129)。它把同步后的 request 转成 `cb_syncreq` pulse。

event slave 的 FSM 在 [verilog/perseus_cb_async_event_slave.sv:66](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_event_slave.sv:66)：

| 状态 | 行为 |
|---|---|
| `EVENTS_FSM_IDLE` | 等待 `sys_syncreq` 或 pending event |
| `EVENTS_FSM_REQ` | 拉起 async request，等待 ack 同步回来 |
| `EVENTS_FSM_ACK` | request 已放下，等待 ack 也放下，回到 idle |

event master 的核心行为在 [verilog/perseus_cb_async_event_master.sv:83](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_event_master.sv:83)。它只有在未被 `block_activity` 阻断时才 ack request，并用 `next_event_ack & ~event_ack` 生成单拍 `eventm`，也就是 `cb_syncreq`。

为什么 syncreq 不塞进 ATB FIFO：

- syncreq 是一个控制事件，不是 trace data。
- 它的目标是 CPU trace source 的 sync request 输入，不需要和 trace payload 按 FIFO 顺序输出到 SYS sink。
- request/ack CDC 能保证 pulse 不丢，并能在 clock gate/powerdown block 时挂起。

## 11. Low Power 和 Q-channel

ATB 的低功耗由 CPU complex 编排。`perseus_cb_cpu_cmpx` 把 ATB clock Q-channel 放在非 CHI clock group 里，见 [verilog/perseus_cb_cpu_cmpx.sv:1283](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1283)，把 ATB CPU/SYS powerdown Q-channel 放在 power group 3，见 [verilog/perseus_cb_cpu_cmpx.sv:1333](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1333)。

ATB 被认为 drain 完成的条件在 CPU complex 里和 debug idle 相关：

- `CMPXABLE=1` 时，`atb_drained = cpu_shareddbgidle_i & ~pwr_grp3_qactive`，见 [verilog/perseus_cb_cpu_cmpx.sv:658](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:658)。
- `CMPXABLE=0` 时，`atb_drained = cpu_dbgidle_all & ~pwr_grp3_qactive`，见 [verilog/perseus_cb_cpu_cmpx.sv:674](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:674)。

这说明 ATB trace path 的深低功耗不是只看 FIFO 空，而是还要看 CPU/debug trace source 侧是否已经 idle。

### 11.1 CPU side power

CPU side `perseus_cb_async_cpu_pwrctl` 接收：

- `in_qactive`：CPU trace input 当前有 `atvalid`。
- `tx_qactive`：ATB TX FIFO 非空。
- `misc_qactive`：flush master 或 syncreq master 仍活跃。
- `idle_sysclk_req`：CPU idle/complex 对 SYS clock 的要求。
- `cpu_etmenabled`：trace source 使能状态。

连接位置在 [verilog/perseus_cb_cpu_atb.sv:148](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_atb.sv:148)。在 `async_cpu_pwrctl` 内，`cpu_etmenabled` 会参与 `cpu_sys_clk_qactive`，见 [verilog/perseus_cb_async_cpu_pwrctl.sv:171](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:171)。这让 SYS side 能知道 CPU trace enable 对跨域时钟活跃性的影响。

CPU side pointer reset 和 drain 由 `perseus_cb_async_tx_pwrdn` 完成，连接在 [verilog/perseus_cb_cpu_atb.sv:195](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_atb.sv:195)。它检查：

- `input_empty`
- `tx_fifo_empty`
- `tx_rptr_sync_zero`
- `sys_cpu_atb_fifo_ptr_reset_ack`

和 CHI 不同，ATB 没有 linkactive，所以 `SYS_CHI=0`，`rx_any_link_credits`、`linkdeactivation_req` 等都接常量。

### 11.2 SYS side power

SYS side `perseus_cb_async_sys_pwrctl` 接收：

- `rx_qactive`：RX FIFO 有活动。
- `out_qactive`：output adapter holding payload。
- `misc_qactive`：flush slave 或 syncreq slave 有活动。
- `cpu_sys_atb_clk_qactive`：CPU side 跨域来的 clock active。

连接位置在 [verilog/perseus_cb_sys_atb.sv:191](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_atb.sv:191)。

SYS side 的 `powerdown_qacceptn` 不是 `async_sys_pwrctl` 自己决定，而是在 `perseus_cb_sys_atb` 本地生成后喂给 power controller。关键逻辑在 [verilog/perseus_cb_sys_atb.sv:255](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_atb.sv:255)：

| 信号 | 含义 |
|---|---|
| `syncreq_slv_fsm_idle` | syncreq event slave 没有未完成 req/ack |
| `flush_hs_idle` | flush request/ack/enable 都回到 idle |
| `flush_syncreq_idle` | ATB SYS side 控制面可安全接受 powerdown |
| `powerdown_qacceptn` | 返回给 CPU side 的 SYS powerdown accept |

`powerdown_qdeny` 被固定为 0，见 [verilog/perseus_cb_sys_atb.sv:267](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_atb.sv:267)。这表示 SYS ATB 不通过 deny 拒绝 powerdown，而是等 flush/syncreq 条件满足后 accept。

CPU complex 对 group3 deny 还加了 `atb_sys_powerdown_done` 限定，见 [verilog/perseus_cb_cpu_cmpx.sv:1125](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1125) 和 [verilog/perseus_cb_cpu_cmpx.sv:1552](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1552)。这是为了避免 ATB SYS powerdown request/accept 关系还没稳定时过早判断 group3 deny。

## 12. Clock Gate

CPU side local RCG enable 在 [verilog/perseus_cb_cpu_atb.sv:292](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_atb.sv:292)：

| 条件 | 为什么需要开 CPU ATB local clock |
|---|---|
| `tx_qactive` | FIFO 中还有 trace/marker entry |
| `in_qactive` | CPU trace input 有新 beat |
| `misc_qactive` | flush 或 syncreq master 未完成 |
| `fifo_reset_wptr` | pointer reset 正在进行 |
| `force_rcg_enable` | DFT/复位后强制开钟 |

SYS side local RCG enable 在 [verilog/perseus_cb_sys_atb.sv:271](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_atb.sv:271)：

| 条件 | 为什么需要开 SYS ATB local clock |
|---|---|
| `rx_qactive` | RX FIFO 看到 pending entry |
| `out_qactive` | output adapter holding trace/marker |
| `misc_qactive` | flush slave 或 syncreq slave 未完成 |
| `sys_syncreq` | 有新的 system sync request |
| `fifo_reset_rptr` | pointer reset 正在进行 |
| `force_rcg_enable` | SYS power controller 复位后强制开钟 |

这个设计让 ATB path 在没有 trace、flush、syncreq、power handshake 时可以关本地 gated clock，但不会在握手未完成时把状态机时钟关掉。

## 13. 关键寄存器和状态

| 模块 | 寄存器/FSM | 作用 |
|---|---|---|
| `async_atb_in` | `hold_pkt` | flush marker 因 FIFO full 无法写入时保持 pending |
| `async_atb_in` | `afvalid_q` | CPU-facing flush request 保持到 `cpu_afready` |
| `async_atb_in` | `flushack` | CPU side 完成 flush 后返回 SYS side 的 ack |
| `async_atb_in` | `flushen` | 告诉 SYS side flush 是否必须等 marker |
| `async_tx` | `wptr_q`、`wptr_1hot_q` | CPU side FIFO 写指针和当前写 slot |
| `async_rx` | `rptr_q`、`rptr_1hot_q` | SYS side FIFO 读指针和当前读 slot |
| `async_atb_out` | `cdc_fifo_payload` | 保存当前从 FIFO 取出的 42-bit payload |
| `async_atb_out` | `atb_rdata_vld` | output adapter 是否 holding payload |
| `async_atb_out` | `flushreq` | SYS flush request 跨域请求 CPU side |
| `async_event_slave` | `event_slv_state` | syncreq request/ack FSM |
| `sys_atb` | `powerdown_qacceptn` | SYS ATB powerdown accept 条件寄存 |

## 14. 为什么这样设计

### 14.1 Flush marker 放进同一个 FIFO

Flush 不是普通数据，但它需要和普通数据保持顺序。如果用独立 CDC request/ack 表示 flush 完成，就很难证明 flush 和 FIFO 中已有 trace entry 的先后关系。

把 flush marker 写进同一个 FIFO 后，硬件不需要额外的全局顺序比较：

- marker 前面的 entry 一定是更早的 trace beat。
- SYS side 读到 marker 时，说明 FIFO 顺序上已经到达 flush point。
- `cb_afready` 可以用 `flush_vld` 直接产生。

代价是 FIFO payload 多 1 bit，flush 完成也要等 marker 跨域和排队。

### 14.2 Syncreq 不进 FIFO

Syncreq 是控制 pulse，不是 trace payload。它需要可靠跨域，但不需要在 SYS ATB output 上排序。因此用 `async_event_slave/master` 比塞进 FIFO 更简单：

- request/ack 保证 pulse 不丢。
- `block_activity` 可以在 clock gate 时阻断 ack。
- event FSM 的 qactive 可以加入 low-power 条件。

### 14.3 ATB power 和 CHI power 分开

CHI powerdown 要处理 linkactive、credit、snoop coherency。ATB 不需要这些，但 ATB 有自己的 trace drain、flush、debug idle。把 ATB 放在独立 Q-channel group 里，可以让 CPU complex 按资源类型安排进入顺序。

从 `cpu_cmpx` 看，ATB 属于 power group 3，CHI 属于更深的 group 4。这样 OFF 路径可以先确认 trace/debug 相关资源收尾，再继续处理 coherency/link 相关资源。

### 14.4 `flushen` 让空路径 flush 可旁路

如果 CPU 已在 WFX 低功耗入口，且 ATB input/FIFO 都空，那么把 SYS flush 再送到 CPU trace source 没有实际数据意义，还可能阻塞低功耗进入。`flushen=0` 允许 SYS side 直接完成 flush handshake。

这里的关键是旁路条件很保守：必须 `wfxreq`、`cpu_afready`、无 outstanding `afvalid_q`，并且 FIFO/input 空。否则仍走正常 flush marker 路径。

## 15. 收益和取舍

收益：

- trace 数据 CDC 使用统一 FIFO kernel，行为和 CHI/AXI-stream 的 CDC 基础一致。
- flush marker 保证 flush 与 trace 数据严格保序。
- syncreq 独立 event CDC，pulse 不依赖 trace FIFO 是否有空间。
- qactive 覆盖 input、FIFO、output、flush、syncreq、pointer reset，低功耗状态可调试。
- ATB path 与 CHI path 低功耗分层，避免 trace/debug drain 和 coherency/link drain 混在一起。

取舍：

- Flush 完成可能要等 marker 排队穿过 FIFO，延迟比简单 ack 更大。
- ATB FIFO payload 多 1 bit，所有宽度计算必须保持 `ATB_TDATA_W + ATB_BYTES_W + ATB_ID_W + 1`。
- `flushen/block_flush` 使波形理解更复杂，需要同时看 WFX、FIFO empty 和 flush request。
- SYS side `powerdown_qacceptn` 还受 flush/syncreq idle 影响，不能只看 `rx_qactive/out_qactive` 判断是否会 accept。

## 16. 最终硬件行为

普通 trace：

1. CPU trace source 拉起 `cpu_atvalid`，提供 `cpu_atdata/cpu_atbytes/cpu_atid`。
2. CPU ATB input adapter 在 FIFO 未满时拉起 `cb_atready`。
3. adapter 写入 payload `{1'b0, atid, atbytes, atdata}`。
4. `async_tx` toggle `cpu_sys_atb_wptr`，SYS side `async_rx` 同步后读出。
5. SYS output adapter 看到 marker bit 为 0，拉起 `cb_atvalid`。
6. system sink 拉起 `sys_atready` 后，`sys_cpu_atb_rptr` 推进。

Flush：

1. SYS side `sys_afvalid` 触发 `sys_cpu_atb_flushreq`。
2. CPU side 同步 request，向 CPU trace source 拉起 `cb_afvalid`。
3. CPU trace source 通过 `cpu_afready` 响应。
4. CPU side 拉起 `cpu_sys_atb_flushack`，并插入 marker payload。
5. SYS side 读到 marker 时拉起 `cb_afready`，flush 完成。
6. 如果 WFX 且 ATB path 空，CPU side 可通过 `flushen=0` 让 SYS side 旁路完成 flush。

Syncreq：

1. SYS side `sys_syncreq` 进入 event slave。
2. event slave 拉起 `sys_cpu_atb_syncreq_req`。
3. CPU side event master 同步 request，产生单拍 `cb_syncreq`。
4. CPU side 返回 `cpu_sys_atb_syncreq_ack`。
5. SYS side FSM 等 ack 释放后回 idle。

Powerdown：

1. CPU complex 对 ATB clock/power group 发 Q-channel request。
2. CPU ATB pwrctl 汇总 input/FIFO/flush/syncreq qactive。
3. CPU TX powerdown helper 等 input/FIFO empty，并发起 FIFO pointer reset。
4. SYS RX powerdown helper reset read pointer 并 ack pointer reset。
5. SYS wrapper 等 flush 和 syncreq FSM idle 后拉低 `powerdown_qacceptn`。
6. CPU complex 看到 group3 stopped 后，才认为 ATB/debug trace path drain 完成。

## 17. 建议波形和 debug 信号

### 17.1 普通 trace

```text
cpu_atvalid
cb_atready
cpu_atdata
cpu_atbytes
cpu_atid
valid[0] inside u_atb_in
payload[41:0] inside u_atb_in
fifo_full[0]
cpu_sys_atb_wptr
cpu_sys_atb_fifo_data
sys_cpu_atb_rptr
valid[0] inside u_rx
ready inside u_atb_out
cb_atvalid
sys_atready
cb_atdata
cb_atbytes
cb_atid
```

### 17.2 Flush

```text
sys_afvalid
sys_cpu_atb_flushreq
flushreq_sync inside u_atb_in
cb_afvalid
cpu_afready
flush_done
cpu_sys_atb_flushack
cpu_sys_atb_flushen
insert_pkt
hold_pkt
payload[41]
flush_vld
cb_afready
flush_hs_idle
```

### 17.3 WFX flush bypass

```text
idle_atb_wfxreq
wfxreq inside u_atb_in
block_flush
fifo_empty
tx_qactive
block_fifo_tx_qactive
in_qactive
flushen
flushen_sync
afready inside u_atb_out
```

### 17.4 Syncreq

```text
sys_syncreq
sys_cpu_atb_syncreq_req
cpu_sys_atb_syncreq_ack
cb_syncreq
event_slv_state
pend_event
syncreq_slv_qactive
syncreq_mst_qactive
```

### 17.5 Low Power

```text
atb_clk_qreqn
atb_clk_qacceptn
atb_clk_qdeny
atb_clk_qactive
atb_cpu_powerdown_qreqn
atb_cpu_powerdown_qacceptn
atb_cpu_powerdown_qdeny
atb_cpu_powerdown_qactive
atb_sys_powerdown_qreqn
atb_sys_powerdown_qacceptn
atb_sys_powerdown_qdeny
atb_sys_powerdown_qactive
cpu_sys_atb_powerdown_qreqn
sys_cpu_atb_powerdown_qacceptn
sys_cpu_atb_powerdown_qdeny
sys_cpu_atb_powerdown_qactive
cpu_sys_atb_fifo_ptr_reset_req
sys_cpu_atb_fifo_ptr_reset_ack
fifo_reset_wptr
fifo_reset_rptr
tx_fifo_empty
rx_wptr_sync_zero
flush_syncreq_idle
```

## 18. 常见误读

1. `ATB_FIFO_WIDTH=42` 不是因为外部 ATB data 是 42 bit，而是 32 data + 2 bytes + 7 id + 1 marker。
2. `payload[41]=1` 的 entry 不会产生 `cb_atvalid`，它是 flush marker。
3. `cb_afready` 通常要等 marker 到 SYS side，而不是 CPU side 一 ack 就返回。
4. `sys_syncreq` 不走 trace FIFO，而是走 event request/ack CDC。
5. `cb_atwakeup` 只是跟随 `cb_atvalid`，不是额外的复杂 wakeup FSM。
6. ATB powerdown 不需要 CHI linkactive，但仍需要 pointer reset 和 flush/syncreq idle。
7. `input_empty` 只看 `cpu_atvalid`，不能单独表示 ATB path 已 drain。
8. `ready` 在 `async_atb_out` 中对 flush marker 恒可推进，不受 `sys_atready` 限制。
9. SYS ATB 的 `powerdown_qdeny` 固定为 0，不代表它会立即 accept，它会等 `flush_syncreq_idle`。
10. `idle_atb_wfxreq` 不是来自 ATB 模块内部，而是 CPU complex 对所有 core WFX request 的聚合。

## 19. 自检问题

1. `ATB_FIFO_WIDTH` 为什么比 `ATB_TDATA_W + ATB_BYTES_W + ATB_ID_W` 多 1 bit？
2. `insert_pkt` 什么时候为 1？它为什么要比普通 `atvalid` 更优先写 FIFO？
3. 如果 `sys_afvalid=1`，为什么 SYS side 不一定立刻看到 `cb_afready=1`？
4. `flush_vld` 和 `trace_vld` 分别如何由 marker bit 产生？
5. `ready = ~trace_vld | atready` 对 flush marker 有什么影响？
6. `flushen=0` 表示什么？为什么它要求 WFX 和 FIFO/input empty？
7. `sys_syncreq` 为什么不用 ATB FIFO 传？
8. `syncreq_slv_fsm_idle` 为什么会影响 ATB SYS powerdown accept？
9. ATB CPU side 的 `misc_qactive` 包含哪两类活动？
10. `cpu_etmenabled` 为什么会进入 `cpu_sys_atb_clk_qactive`？
11. `atb_drained` 为什么还要看 `cpu_dbgidle_all` 或 `cpu_shareddbgidle_i`？
12. 如果 ATB powerdown 卡住，你应该先看 `tx_fifo_empty`、`flush_hs_idle`、`syncreq_slv_fsm_idle` 还是 pointer reset req/ack？

## 20. 本模块学习边界

本篇已经完成：

- ATB CPU->SYS trace 数据流。
- 42-bit payload 的 marker/data/id/bytes layout。
- CPU side `async_atb_in` 的 `insert_pkt/hold_pkt/afvalid_q/flushack/flushen`。
- SYS side `async_atb_out` 的 `trace_vld/flush_vld/ready/afready`。
- SYS->CPU syncreq event CDC。
- ATB clock/power Q-channel、pointer reset、flush/syncreq idle 对 powerdown 的影响。
- ATB 与 CPU complex group3 低功耗编排的关系。

还没有展开：

- `perseus_cb_cpu_event.sv` / `perseus_cb_sys_event.sv` 的普通 event CDC。
- `perseus_cb_cpu_timestamp.sv` / `perseus_cb_sys_timestamp.sv` 的 timestamp CDC。
- `perseus_cb_timer.sv` 和 `perseus_cb_sys_timers.sv` 的 timer/SRI 行为。

下一篇建议进入 event 和 timestamp path。ATB 已经展示了 event req/ack CDC 的一个用法，继续看 event/timestamp 可以把“pulse/event CDC”和“多 bit timestamp CDC”两类非 FIFO 跨域方式串起来。
