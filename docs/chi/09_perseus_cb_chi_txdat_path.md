# CHI 09 - perseus_cb_chi TXDAT path

本课沿 `TXDAT CPU -> SYS` 真实路径走读。它和上一课 `TXREQ` 同方向，但 `TXDAT` 是 data channel，payload 更宽，并且 SYS 侧输出可能是 double-pumped 双 lane。

结论：在 `ASYNC_BRIDGE == 1` 时，`TXDAT` 主路径是：

```text
CPU CHI endpoint
  cpu_txdatflitpend / cpu_txdatflitv / cpu_txdatflit
        |
        v
perseus_cb_cpu_chi.u_txdat_tx
  perseus_cb_chi_channel_async_tx
        |
        v
perseus_cb_async_cpu_chi_in
  CHI input -> valid/spec_valid/payload
        |
        v
perseus_cb_async_tx
  write-side async FIFO storage + wptr
        |
        | cpu_sys_chi_txdat_fifo_data / cpu_sys_chi_txdat_wptr
        v
perseus_cb_sys_chi.u_txdat_rx
  perseus_cb_chi_channel_async_rx
        |
        v
perseus_cb_async_rx
  read-side async FIFO read + rptr
        |
        v
perseus_cb_async_chi_out per lane
  valid/payload -> CHI flitpend/flitv/flit
        |
        v
SYS CHI endpoint
  cb_txdatflitpend[1:0] / cb_txdatflitv[1:0] / cb_txdatflit[1:0]
```

## 1. 这个路径解决什么问题

`TXDAT` 搬的是 CPU 发往 system side 的 data flit。相比 `TXREQ`，它的压力更大，因为 payload 包含真正的数据和 byte enable 等字段。

`chi_txdat_flit_t` 的字段定义在 [verilog/perseus_cb_chi_pkg.sv:402](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:402) 到 [verilog/perseus_cb_chi_pkg.sv:423](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:423)，里面包含：

- `data`
- `be`
- `poison`
- `tag`
- `dataid`
- `dbid`
- `opcode`
- `txnid/srcid/tgtid`
- `qos`

bridge 需要保证这些 data flit 在 CPU/SYS 异步边界上不丢、不重排，并且 SYS 侧只在 `sys_txdatlcrdv` 给出 credit 后才输出。

## 2. 它在整个 CHI bridge 中的位置

CPU 侧 TXDAT 端口在 [verilog/perseus_cb_cpu_chi.sv:80](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:80) 到 [verilog/perseus_cb_cpu_chi.sv:83](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:83)：

- `cpu_txdatflitpend`
- `cpu_txdatflitv`
- `cpu_txdatflit`
- `cb_txdatlcrdv`

跨 CPU/SYS half 的 async FIFO 接口在 [verilog/perseus_cb_cpu_chi.sv:117](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:117) 到 [verilog/perseus_cb_cpu_chi.sv:119](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:119)：

- `cpu_sys_chi_txdat_wptr`
- `cpu_sys_chi_txdat_fifo_data`
- `sys_cpu_chi_txdat_rptr`

SYS 侧对外 TXDAT 端口在 [verilog/perseus_cb_sys_chi.sv:40](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:40) 到 [verilog/perseus_cb_sys_chi.sv:44](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:44)：

- `sys_txdatlcrdv[1:0]`
- `cb_txdatflit[1:0]`
- `cb_txdatflitpend[1:0]`
- `cb_txdatlinkflit[1:0]`
- `cb_txdatflitv[1:0]`

## 3. 关键实例和参数

### 3.1 CPU half 的 TXDAT write side

CPU half 的 async bridge 分支从 [verilog/perseus_cb_cpu_chi.sv:313](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:313) 开始。

TXDAT write side 实例是 `u_txdat_tx`，见 [verilog/perseus_cb_cpu_chi.sv:479](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:479) 到 [verilog/perseus_cb_cpu_chi.sv:507](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:507)。

关键连接：

| 方向 | 信号 | 含义 |
| --- | --- | --- |
| 输入 | `cpu_txdatflitpend` | CPU 侧 TXDAT pending |
| 输入 | `cpu_txdatflitv` | CPU 侧 TXDAT flit valid |
| 输入 | `cpu_txdatflit` | CPU 侧 TXDAT payload |
| 输出 | `cb_txdatlcrdv` | bridge 返回给 CPU 的 TXDAT credit |
| 输出 | `cpu_sys_chi_txdat_fifo_data` | 写入 async FIFO 的 TXDAT storage |
| 输出 | `cpu_sys_chi_txdat_wptr` | TXDAT FIFO write pointer |
| 输入 | `sys_cpu_chi_txdat_rptr` | SYS half 返回的 TXDAT read pointer |

CPU TXDAT 参数宏在 [verilog/perseus_cb_params.sv:445](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:445) 到 [verilog/perseus_cb_params.sv:454](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:454)：

- `PAYLD_T = chi_cb_txdat_flit_t`
- `INPUT_WIDTH = TXDAT_CPU_FLIT_WIDTH`
- `OUTPUT_WIDTH = TXDAT_CPU_FLIT_WIDTH`
- `DEPTH = TXDAT_FIFO_DEPTH`
- `SYS_CHI = 0`
- `DOUBLE_PUMPED = 0`

所以 CPU TXDAT input side 是单 lane，使用 `perseus_cb_async_cpu_chi_in`，和 TXREQ 一样不会实例化 `perseus_cb_skid_fifo`。

### 3.2 SYS half 的 TXDAT read side

SYS half 的 async bridge 分支从 [verilog/perseus_cb_sys_chi.sv:241](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:241) 开始。

TXDAT read side 实例是 `u_txdat_rx`，见 [verilog/perseus_cb_sys_chi.sv:394](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:394) 到 [verilog/perseus_cb_sys_chi.sv:417](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:417)。

关键连接：

| 方向 | 信号 | 含义 |
| --- | --- | --- |
| 输入 | `cpu_sys_chi_txdat_fifo_data` | CPU half 写好的 FIFO storage |
| 输入 | `cpu_sys_chi_txdat_wptr` | CPU half 写指针 |
| 输出 | `sys_cpu_chi_txdat_rptr` | SYS half 读指针，返回 CPU half |
| 输入 | `sys_txdatlcrdv[1:0]` | SYS endpoint 给 bridge 的 TXDAT credit |
| 输出 | `cb_txdatflitpend[1:0]` | bridge 给 SYS endpoint 的 TXDAT pending |
| 输出 | `cb_txdatflitv[1:0]` | bridge 给 SYS endpoint 的 TXDAT valid |
| 输出 | `cb_txdatflit[1:0]` | bridge 给 SYS endpoint 的 TXDAT payload |

SYS TXDAT 参数宏在 [verilog/perseus_cb_params.sv:560](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:560) 到 [verilog/perseus_cb_params.sv:571](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:571)。这里 `DOUBLE_PUMPED = DOUBLE_PUMPED`，所以 SYS 侧可能一拍输出两个 TXDAT flit。

注意这个宏没有覆盖 `DOUBLE_PUMPED_TX`，而 `perseus_cb_chi_channel_async_rx` 的参数默认 `DOUBLE_PUMPED_TX = 0`，见 [verilog/perseus_cb_params.sv:201](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:201) 到 [verilog/perseus_cb_params.sv:213](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:213)。所以这一路的 double-pumped 是 read side 有两个 output lane，不是 payload 里额外携带 lane-valid mask。

如果 `DOUBLE_PUMPED == 0`，SYS half 会把 TXDAT lane1 输出 tie off，见 [verilog/perseus_cb_sys_chi.sv:663](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:663) 到 [verilog/perseus_cb_sys_chi.sv:674](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:674)。

## 4. TXDAT payload 宽度和 typedef

TXDAT 的 CPU/CB flit 类型是 `chi_cb_txdat_flit_t`，定义在 [verilog/perseus_cb_chi_pkg.sv:495](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:495) 到 [verilog/perseus_cb_chi_pkg.sv:498](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:498)：

```systemverilog
typedef struct packed {
  dat_rsvdc_t       attr;
  chi_txdat_flit_t  std_flit;
} chi_cb_txdat_flit_t;
```

TXDAT 的 internal typedef 是 `chi_cb_int_txdat_flit_t`，定义在 [verilog/perseus_cb_chi_pkg.sv:524](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:524) 到 [verilog/perseus_cb_chi_pkg.sv:527](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:527)：

```systemverilog
typedef struct packed {
  dat_rsvdc_t       attr;
  chi_txdat_flit_t  int_flit;
} chi_cb_int_txdat_flit_t;
```

这里字段名是 `std_flit` 和 `int_flit`，但结构都是 `dat_rsvdc_t attr + chi_txdat_flit_t`。所以 TXDAT path 中 `TXDAT_CPU_FLIT_WIDTH` 和 `TXDAT_INT_FLIT_WIDTH` 的语义非常接近；代码接口仍然保留两个名字，是为了和其他 channel 的统一参数体系保持一致。

## 5. 主数据/control flow

### 5.1 CPU CHI input 转 FIFO write 语义

`u_txdat_tx` 是 `perseus_cb_chi_channel_async_tx`。由于 TXDAT CPU 参数 `SYS_CHI = 0`，它在 [verilog/perseus_cb_chi_channel_async_tx.sv:107](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:107) 到 [verilog/perseus_cb_chi_channel_async_tx.sv:130](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:130) 选择 `perseus_cb_async_cpu_chi_in`。

这个 adapter 输出给 `async_tx` 的核心语义仍然是：

```text
valid      = flitv | skid_valid_q
spec_valid = flitpend_q | skid_valid_q
payload    = skid_valid_q ? skid_data_q : flit
```

源码在 [verilog/perseus_cb_async_cpu_chi_in.sv:94](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:94) 到 [verilog/perseus_cb_async_cpu_chi_in.sv:99](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:99)。

CPU TXDAT 的 `linkflit` 在 async path 中被固定为 `1'b0`，见 [verilog/perseus_cb_cpu_chi.sv:495](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:495)。也就是说，CPU TXDAT 正常输入不携带 link flit；link deactivate 相关 link flit 是 SYS output adapter 根据 `linkactive_deactivate` 另行生成的。

### 5.2 async_tx 写 TXDAT FIFO

`u_txdat_tx` 把 `valid/spec_valid/payload` 接给 `perseus_cb_async_tx`，这个连接模式和 TXREQ 相同，模块连接在 [verilog/perseus_cb_chi_channel_async_tx.sv:135](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:135) 到 [verilog/perseus_cb_chi_channel_async_tx.sv:155](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:155)。

`perseus_cb_async_tx` 在 write side 做三件事：

- 根据 `spec_valid` 和 `fifo_full` 生成 `spec_fifo_alloc`，见 [verilog/perseus_cb_async_tx.sv:72](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:72)。
- 写入 `fifo_q[i]`，见 [verilog/perseus_cb_async_tx.sv:131](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:131) 到 [verilog/perseus_cb_async_tx.sv:135](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:135)。
- 推进 `wptr_q/wptr_1hot_q`，见 [verilog/perseus_cb_async_tx.sv:74](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:74) 到 [verilog/perseus_cb_async_tx.sv:100](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:100)。

最终 `fifo_data` 和 `wptr` 通过 `cpu_sys_chi_txdat_fifo_data/cpu_sys_chi_txdat_wptr` 送到 SYS half。

### 5.3 SYS async_rx 双 lane 读出

SYS side 的 `u_txdat_rx` 先调用 `perseus_cb_async_rx`，连接在 [verilog/perseus_cb_chi_channel_async_rx.sv:67](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:67) 到 [verilog/perseus_cb_chi_channel_async_rx.sv:88](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:88)。

当 `DOUBLE_PUMPED == 1` 时，`perseus_cb_async_rx` 的 `g_dp` 分支允许一拍最多推进两个 read pointer 位置，见 [verilog/perseus_cb_async_rx.sv:135](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:135) 到 [verilog/perseus_cb_async_rx.sv:146](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:146)。

双 lane payload 的来源：

- `payload0` 从当前 `rptr_1hot_q` 指向的 FIFO entry 读出。
- `payload1` 通常从 `rptr_1hot_plus1` 指向的下一个 entry 读出；如果 lane0 不能 speculative 接收，则 lane1 可以选择当前 entry。

对应 mux 控制在 [verilog/perseus_cb_async_rx.sv:148](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:148) 到 [verilog/perseus_cb_async_rx.sv:165](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:165)。

这说明 TXDAT 的 double-pumped 不是把一个 data flit 切成两半，而是 SYS 侧一拍可能输出两个完整 TXDAT flit。

### 5.4 SYS CHI output 恢复 flitpend/flitv/flit

`perseus_cb_chi_channel_async_rx` 对每个 lane 实例化一个 `perseus_cb_async_chi_out`，见 [verilog/perseus_cb_chi_channel_async_rx.sv:90](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:90) 到 [verilog/perseus_cb_chi_channel_async_rx.sv:109](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:109)。

每个 output adapter 接收：

- 同一个 FIFO `pend`
- 本 lane 的 `valid`
- 本 lane 的 `payload`
- 本 lane 的 `sys_txdatlcrdv`

然后输出本 lane 的：

- `cb_txdatflitpend`
- `cb_txdatflitv`
- `cb_txdatflit`
- `cb_txdatlinkflit`

`async_chi_out` 的核心输出逻辑在 [verilog/perseus_cb_async_chi_out.sv:62](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:62) 到 [verilog/perseus_cb_async_chi_out.sv:95](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:95)：

```text
flitpend = pend | linkactive_deactivate
flitv_in = valid | linkflit_in
flit     = cdc_fifo_payload
linkflit = linkflit_q
```

普通 TXDAT 输出是否能 pop FIFO，最终由 `ready/spec_ready` 决定。`ready` 依赖当前 lane 的 `sys_txdatlcrdv` 和 adapter 内部 credit 计数，见 [verilog/perseus_cb_async_chi_out.sv:109](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:109) 到 [verilog/perseus_cb_async_chi_out.sv:115](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:115)。

## 6. 关键寄存器和状态

CPU input side：

- `u_txdat_tx.flitpend_q`
- `u_txdat_tx.g_cpu.g_sys_chi_in_block[0].u_chi_in.skid_data_q`
- `u_txdat_tx.g_cpu.g_sys_chi_in_block[0].u_chi_in.skid_valid_q`
- `u_txdat_tx.g_cpu.g_sys_chi_in_block[0].u_chi_in.credit_count_q`

CDC FIFO write side：

- `u_txdat_tx.u_tx.fifo_q`
- `u_txdat_tx.u_tx.wptr_q`
- `u_txdat_tx.u_tx.wptr_1hot_q`
- `u_txdat_tx.u_tx.rptr_sync_q`
- `u_txdat_tx.u_tx.fifo_full_int`

SYS read/output side：

- `u_txdat_rx.u_rx.wptr_sync_q`
- `u_txdat_rx.u_rx.rptr_q`
- `u_txdat_rx.u_rx.rptr_1hot_q`
- `u_txdat_rx.u_rx.rptr_1hot_plus1`
- `u_txdat_rx.u_rx.rptr_advance`
- `u_txdat_rx.g_chi_out_block[0].u_chi_out.credit_count_q`
- `u_txdat_rx.g_chi_out_block[0].u_chi_out.flitv_q`

如果 `DOUBLE_PUMPED == 1`，再看 lane1：

- `u_txdat_rx.g_chi_out_block[1].u_chi_out.credit_count_q`
- `u_txdat_rx.g_chi_out_block[1].u_chi_out.flitv_q`

## 7. 为什么这样写

TXDAT 的设计沿用 TXREQ 的四层结构：

```text
async_cpu_chi_in:
  CPU CHI input credit/skid

async_tx:
  CPU side FIFO write and wptr

async_rx:
  SYS side FIFO read and rptr

async_chi_out:
  SYS CHI output credit/flit
```

原因是 data flit 更宽，不能为了简单而直接跨时钟打一拍。用 FIFO 分层后：

- CDC 安全性由 `async_tx/async_rx` 负责。
- CHI credit 语义由 input/output adapter 负责。
- powerdown/drain 可以直接观察 FIFO empty、qactive、pend。
- SYS side double-pumped 能在不改变 CPU input 语义的情况下提高输出吞吐。

## 8. 好处和代价

好处：

- 宽 data flit 跨异步边界时不需要做复杂 multi-bit CDC 同步。
- SYS 侧如果 `DOUBLE_PUMPED == 1`，可以一拍输出两个完整 TXDAT flit。
- CPU 侧仍然保持单 lane 输入，接口简单。
- 和 TXREQ/TXRSP 共享同一套 async FIFO 机制，便于复用和验证。

代价：

- TXDAT payload 宽，FIFO storage 面积更大。
- double-pumped output 下 debug 要同时看 lane0/lane1 的 `lcrdv/ready/valid/payload`。
- `pend` 是 FIFO 级别 pending，而 `valid` 是 lane/pop 级别动作，不能混为一谈。
- `TXDAT_CPU_FLIT_WIDTH` 和 `TXDAT_INT_FLIT_WIDTH` 名字不同，读接口时要回到 package typedef 确认字段关系。

## 9. `ASYNC_BRIDGE == 0` 时的区别

本课主线是 `ASYNC_BRIDGE == 1`。

如果 `ASYNC_BRIDGE == 0`：

- CPU half 进入 `g_chi_sync_bridge`，实例化 `perseus_cb_sync_chi u_txdat`，见 [verilog/perseus_cb_cpu_chi.sv:708](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:708) 到 [verilog/perseus_cb_cpu_chi.sv:734](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:734)。
- CPU half 的 async FIFO `cpu_sys_chi_txdat_wptr/fifo_data` 被 tie off，见 [verilog/perseus_cb_cpu_chi.sv:946](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:946) 到 [verilog/perseus_cb_cpu_chi.sv:947](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:947)。
- SYS half 直接把 `cpu_sys_chi_txdat*` 连接到 `cb_txdat*[0]`，并把 `sys_txdatlcrdv[0]` 返回给 CPU half，见 [verilog/perseus_cb_sys_chi.sv:590](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:590) 到 [verilog/perseus_cb_sys_chi.sv:594](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:594)。

所以在 sync bridge 模式下，`TXDAT` 不走 async FIFO，也不会通过 `u_txdat_rx` 的 double-pumped read logic。

## 10. 最终硬件行为

当 CPU 发出一个 TXDAT flit：

1. CPU 拉高 `cpu_txdatflitpend`。
2. bridge 在 CPU side 根据本地 credit、skid 和 FIFO space 返回 `cb_txdatlcrdv`。
3. CPU 拉高 `cpu_txdatflitv` 并给出完整 `cpu_txdatflit`。
4. `perseus_cb_async_cpu_chi_in` 生成 `valid/spec_valid/payload`。
5. `perseus_cb_async_tx` 把 payload 写入 TXDAT FIFO storage，并推进 `cpu_sys_chi_txdat_wptr`。
6. SYS side 同步看到新的 `wptr` 后，`perseus_cb_async_rx` 认为 TXDAT FIFO 有 entry。
7. SYS endpoint 对 lane0/lane1 给 `sys_txdatlcrdv`。
8. `perseus_cb_async_chi_out` 根据 credit 输出 `cb_txdatflitpend/cb_txdatflitv/cb_txdatflit`。
9. 如果 double-pumped 且两个 entry/credit 都满足，SYS side 一拍可以推进两个 read positions。
10. `sys_cpu_chi_txdat_rptr` 返回 CPU side，释放 FIFO 空间。

## 11. 建议观察的 waveform/debug 信号

CPU endpoint：

- `cpu_txdatflitpend`
- `cpu_txdatflitv`
- `cpu_txdatflit`
- `cb_txdatlcrdv`

CPU TXDAT adapter：

- `u_txdat_tx.flitpend_q`
- `u_txdat_tx.valid`
- `u_txdat_tx.spec_valid`
- `u_txdat_tx.payload`
- `u_txdat_tx.fifo_full`
- `u_txdat_tx.g_cpu.g_sys_chi_in_block[0].u_chi_in.skid_valid_q`
- `u_txdat_tx.g_cpu.g_sys_chi_in_block[0].u_chi_in.credit_count_q`

async FIFO write side：

- `cpu_sys_chi_txdat_fifo_data`
- `cpu_sys_chi_txdat_wptr`
- `sys_cpu_chi_txdat_rptr`
- `u_txdat_tx.u_tx.wptr_q`
- `u_txdat_tx.u_tx.wptr_1hot_q`
- `u_txdat_tx.u_tx.rptr_sync_q`
- `u_txdat_tx.u_tx.fifo_valid`
- `u_txdat_tx.u_tx.fifo_full_int`

SYS RX/output side：

- `u_txdat_rx.u_rx.wptr_sync_q`
- `u_txdat_rx.u_rx.rptr_q`
- `u_txdat_rx.u_rx.rptr_advance`
- `u_txdat_rx.u_rx.valid`
- `u_txdat_rx.u_rx.payload0`
- `u_txdat_rx.u_rx.payload1`
- `u_txdat_rx.g_chi_out_block[0].u_chi_out.ready`
- `u_txdat_rx.g_chi_out_block[0].u_chi_out.credit_count_q`
- `sys_txdatlcrdv[1:0]`
- `cb_txdatflitpend[1:0]`
- `cb_txdatflitv[1:0]`
- `cb_txdatflit[1:0]`

如果 `DOUBLE_PUMPED == 1`，再看 lane1 adapter：

- `u_txdat_rx.g_chi_out_block[1].u_chi_out.ready`
- `u_txdat_rx.g_chi_out_block[1].u_chi_out.credit_count_q`

低功耗相关：

- `txdat_in_qactive`
- `txdat_tx_qactive`
- `txdat_rx_qactive`
- `txdat_out_qactive`
- `txdat_input_empty`
- `txdat_fifo_empty`
- `txdat_rx_pend`
- `tx_disc_drained[2]`

## 12. 自检问题

1. `TXDAT` 和 `TXREQ` 在 CPU -> SYS async path 上哪些模块相同？
2. 为什么 `TXDAT` 更需要关注 FIFO storage 面积？
3. `cpu_txdatflitv` 为什么不能直接接到 `cb_txdatflitv[0]`？
4. `sys_txdatlcrdv[1:0]` 分别影响哪两个 output lane？
5. double-pumped TXDAT 是把一个 flit 拆成两半，还是一拍输出两个完整 flit？
6. `u_txdat_rx.u_rx.rptr_advance[1]` 成立需要哪些条件？
7. 为什么 `pend` 和 `valid` 不能混为一谈？
8. 如果 `cpu_sys_chi_txdat_wptr` 变化了，但 `cb_txdatflitv` 没有出来，你会先看 SYS side 的哪些信号？
9. 如果 `cb_txdatflitv[1]` 不出，但 `cb_txdatflitv[0]` 正常，你会先查 `sys_txdatlcrdv[1]` 还是 FIFO entry 数量？
10. `ASYNC_BRIDGE == 0` 时 TXDAT 路径为什么不走 async FIFO？

下一课建议走 `RXSNP SYS -> CPU`。这条路径方向相反，会首次把 SYS input adapter `perseus_cb_async_sys_chi_in`、`perseus_cb_skid_fifo` 和 CPU output adapter 串成完整真实路径。
