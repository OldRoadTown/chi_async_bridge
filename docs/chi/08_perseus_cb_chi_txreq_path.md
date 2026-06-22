# CHI 08 - perseus_cb_chi TXREQ path

本课沿一条真实 CHI channel 走读：`TXREQ` 从 CPU 侧进入 bridge，跨到 SYS 侧，再输出给系统 CHI endpoint。

结论：在 `ASYNC_BRIDGE == 1` 时，`TXREQ` 主路径是：

```text
CPU CHI endpoint
  cpu_txreqflitpend / cpu_txreqflitv / cpu_txreqflit
        |
        v
perseus_cb_cpu_chi.u_txreq_tx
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
        | cpu_sys_chi_txreq_fifo_data / cpu_sys_chi_txreq_wptr
        v
perseus_cb_sys_chi.u_txreq_rx
  perseus_cb_chi_channel_async_rx
        |
        v
perseus_cb_async_rx
  read-side async FIFO read + rptr
        |
        v
perseus_cb_async_chi_out
  valid/payload -> CHI flitpend/flitv/flit
        |
        v
SYS CHI endpoint
  cb_txreqflitpend / cb_txreqflitv / cb_txreqflit
```

## 1. 这个路径解决什么问题

`TXREQ` 是 CPU 发往 system interconnect 的请求通道。CPU half 和 SYS half 可能处在不同 clock/reset/power domain，所以不能直接把 `cpu_txreqflitv/cpu_txreqflit` 接到 `cb_txreqflitv/cb_txreqflit`。

这个路径要同时解决三件事：

1. 把 CPU 侧 CHI credit/flit 语义转换成 FIFO 写入语义。
2. 用 async FIFO 把 request flit 从 CPU clock domain 安全送到 SYS clock domain。
3. 在 SYS 侧根据 `sys_txreqlcrdv` 恢复 CHI 输出握手，保证只有有 credit 时才拉高 `cb_txreqflitv`。

## 2. 它在整个 CHI bridge 中的位置

CPU 侧顶层端口在 [verilog/perseus_cb_cpu_chi.sv:70](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:70) 到 [verilog/perseus_cb_cpu_chi.sv:73](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:73)：

- `cpu_txreqflitpend`
- `cpu_txreqflitv`
- `cpu_txreqflit`
- `cb_txreqlcrdv`

跨 CPU/SYS half 的 async FIFO 接口在 [verilog/perseus_cb_cpu_chi.sv:109](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:109) 到 [verilog/perseus_cb_cpu_chi.sv:111](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:111)：

- `cpu_sys_chi_txreq_wptr`
- `cpu_sys_chi_txreq_fifo_data`
- `sys_cpu_chi_txreq_rptr`

SYS 侧对外 CHI 输出端口在 [verilog/perseus_cb_sys_chi.sv:28](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:28) 到 [verilog/perseus_cb_sys_chi.sv:32](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:32)：

- `sys_txreqlcrdv`
- `cb_txreqflit`
- `cb_txreqflitpend`
- `cb_txreqlinkflit`
- `cb_txreqflitv`

## 3. 关键实例和参数

### 3.1 CPU half 的 TXREQ write side

`ASYNC_BRIDGE == 1` 分支从 [verilog/perseus_cb_cpu_chi.sv:313](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:313) 开始。

CPU half 实例化 `u_txreq_tx`，见 [verilog/perseus_cb_cpu_chi.sv:419](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:419) 到 [verilog/perseus_cb_cpu_chi.sv:447](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:447)。

关键连接：

| 方向 | 信号 | 含义 |
| --- | --- | --- |
| 输入 | `cpu_txreqflitpend` | CPU 侧 TXREQ pending |
| 输入 | `cpu_txreqflitv` | CPU 侧 TXREQ flit valid |
| 输入 | `cpu_txreqflit` | CPU 侧 TXREQ payload |
| 输出 | `cb_txreqlcrdv` | bridge 返回给 CPU 的 TXREQ credit |
| 输出 | `cpu_sys_chi_txreq_fifo_data` | 写入 async FIFO 的 TXREQ 存储数据 |
| 输出 | `cpu_sys_chi_txreq_wptr` | 写指针，跨到 SYS half |
| 输入 | `sys_cpu_chi_txreq_rptr` | SYS half 返回的读指针 |

TXREQ 的参数宏在 [verilog/perseus_cb_params.sv:423](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:423) 到 [verilog/perseus_cb_params.sv:432](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:432)。对 CPU TXREQ 来说：

- `SYS_CHI = 0`，所以 input adapter 选 `perseus_cb_async_cpu_chi_in`。
- `CPU_DOMAIN = 1`，所以 write side 同步返回的 `rptr` 时使用 CPU domain synchronizer。
- `DOUBLE_PUMPED = 0`，所以 CPU 输入侧 TXREQ 是单 lane。
- `SKID_DEPTH = 1`，CPU input adapter 内部只有一个 skid register。

### 3.2 SYS half 的 TXREQ read side

`perseus_cb_sys_chi` 的 async 分支从 [verilog/perseus_cb_sys_chi.sv:241](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:241) 开始。

SYS half 实例化 `u_txreq_rx`，见 [verilog/perseus_cb_sys_chi.sv:344](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:344) 到 [verilog/perseus_cb_sys_chi.sv:367](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:367)。

关键连接：

| 方向 | 信号 | 含义 |
| --- | --- | --- |
| 输入 | `cpu_sys_chi_txreq_fifo_data` | CPU half 写好的 FIFO storage |
| 输入 | `cpu_sys_chi_txreq_wptr` | CPU half 写指针 |
| 输出 | `sys_cpu_chi_txreq_rptr` | SYS half 读指针，返回 CPU half |
| 输入 | `sys_txreqlcrdv` | SYS endpoint 给 bridge 的 TXREQ credit |
| 输出 | `cb_txreqflitpend` | bridge 给 SYS endpoint 的 TXREQ pending |
| 输出 | `cb_txreqflitv` | bridge 给 SYS endpoint 的 TXREQ valid |
| 输出 | `cb_txreqflit` | bridge 给 SYS endpoint 的 TXREQ payload |

SYS TXREQ RX 参数宏在 [verilog/perseus_cb_params.sv:534](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:534) 到 [verilog/perseus_cb_params.sv:545](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:545)。这里 `DOUBLE_PUMPED = DOUBLE_PUMPED`，所以 SYS 侧输出可能是 `[1:0]` 双 lane。

## 4. 主数据/control flow

### 4.1 CPU CHI input 转 FIFO write 语义

`perseus_cb_chi_channel_async_tx` 在 `SYS_CHI == 0` 时实例化 `perseus_cb_async_cpu_chi_in`，见 [verilog/perseus_cb_chi_channel_async_tx.sv:107](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:107) 到 [verilog/perseus_cb_chi_channel_async_tx.sv:130](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:130)。

CPU input adapter 主要生成：

```text
valid      = flitv | skid_valid_q
spec_valid = flitpend_q | skid_valid_q
payload    = skid_valid_q ? skid_data_q : flit
```

源码在 [verilog/perseus_cb_async_cpu_chi_in.sv:94](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:94) 到 [verilog/perseus_cb_async_cpu_chi_in.sv:99](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:99)。

当 async FIFO full 且 `flitpend_q` 有效时，CPU input adapter 会用 `spec_skid_write` 把 `flit` 暂存进 `skid_data_q`，见 [verilog/perseus_cb_async_cpu_chi_in.sv:62](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:62) 到 [verilog/perseus_cb_async_cpu_chi_in.sv:66](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:66)。

### 4.2 async_tx 写 FIFO storage 和 wptr

`perseus_cb_chi_channel_async_tx` 把 `valid/spec_valid/payload` 接给 `perseus_cb_async_tx`，见 [verilog/perseus_cb_chi_channel_async_tx.sv:135](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:135) 到 [verilog/perseus_cb_chi_channel_async_tx.sv:155](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:155)。

`perseus_cb_async_tx` 的核心行为：

- `spec_fifo_alloc = spec_valid_int & ~fifo_full_int`，表示可以预占/写入 FIFO entry，见 [verilog/perseus_cb_async_tx.sv:72](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:72)。
- `wptr_q` 在有 `fifo_alloc` 或 pointer reset 时推进，见 [verilog/perseus_cb_async_tx.sv:74](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:74) 到 [verilog/perseus_cb_async_tx.sv:80](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:80)。
- `fifo_q[i]` 在对应 `fifo_we[i]` 时写入 payload，见 [verilog/perseus_cb_async_tx.sv:131](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:131) 到 [verilog/perseus_cb_async_tx.sv:135](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:135)。
- `rptr` 从 SYS half 同步回 CPU half，用来判断 FIFO valid/full，见 [verilog/perseus_cb_async_tx.sv:138](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:138) 到 [verilog/perseus_cb_async_tx.sv:157](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:157)。
- `fifo_full` 根据 `wptr_1hot_q` 和同步回来的 `rptr_sync_q` 计算，见 [verilog/perseus_cb_async_tx.sv:159](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:159) 到 [verilog/perseus_cb_async_tx.sv:162](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:162)。

### 4.3 SYS half async_rx 读 FIFO

SYS half 的 `perseus_cb_chi_channel_async_rx` 先用 `perseus_cb_async_rx` 读 FIFO storage，见 [verilog/perseus_cb_chi_channel_async_rx.sv:67](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:67) 到 [verilog/perseus_cb_chi_channel_async_rx.sv:88](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:88)。

`perseus_cb_async_rx` 的核心行为：

- `wptr` 从 CPU half 同步到 SYS half，见 [verilog/perseus_cb_async_rx.sv:70](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:70) 到 [verilog/perseus_cb_async_rx.sv:89](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:89)。
- `fifo_valid = wptr_sync_q ^ rptr_q` 判断哪些 entry 可读，见 [verilog/perseus_cb_async_rx.sv:172](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:172) 到 [verilog/perseus_cb_async_rx.sv:177](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:177)。
- `rptr_advance` 由 FIFO valid、`ready/spec_ready`、power block 条件共同决定，见 [verilog/perseus_cb_async_rx.sv:119](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:119) 到 [verilog/perseus_cb_async_rx.sv:146](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:146)。
- `pend = any_entry_valid & ~block_fifo_output_pwrdn`，告诉 CHI output adapter FIFO 中有待输出数据，见 [verilog/perseus_cb_async_rx.sv:183](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:183)。

### 4.4 SYS CHI output 恢复 flitpend/flitv/flit

`perseus_cb_chi_channel_async_rx` 对每个 lane 实例化 `perseus_cb_async_chi_out`，见 [verilog/perseus_cb_chi_channel_async_rx.sv:90](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:90) 到 [verilog/perseus_cb_chi_channel_async_rx.sv:109](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:109)。

`perseus_cb_async_chi_out` 的关键行为：

- `flitpend = pend | linkactive_deactivate`，见 [verilog/perseus_cb_async_chi_out.sv:62](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:62)。
- `flitv_in = valid | linkflit_in`，见 [verilog/perseus_cb_async_chi_out.sv:64](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:64)。
- `flitv` 由 `flitv_q` 和 `flitv_mask` 决定，见 [verilog/perseus_cb_async_chi_out.sv:87](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:87) 到 [verilog/perseus_cb_async_chi_out.sv:95](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:95)。
- `ready` 由已接收 credit 和当前 `lcrdv` 决定，且 link deactivate 时禁止普通 ready，见 [verilog/perseus_cb_async_chi_out.sv:113](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:113) 到 [verilog/perseus_cb_async_chi_out.sv:115](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:115)。

所以 SYS endpoint 给 `sys_txreqlcrdv` 后，bridge 才能从 async FIFO pop 对应 entry，并在 `cb_txreqflitv/cb_txreqflit` 上输出。

## 5. 关键寄存器和状态

TXREQ 这条 async 路径没有一个大 FSM，主要是多级寄存器和 pointer 状态共同完成。

CPU input side：

- `flitpend_q`：`perseus_cb_chi_channel_async_tx` 对 `flitpend` 打拍，见 [verilog/perseus_cb_chi_channel_async_tx.sv:190](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:190) 到 [verilog/perseus_cb_chi_channel_async_tx.sv:194](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:194)。
- `skid_data_q/skid_valid_q`：CPU input adapter 的单 entry skid，见 [verilog/perseus_cb_async_cpu_chi_in.sv:56](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:56) 到 [verilog/perseus_cb_async_cpu_chi_in.sv:75](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:75)。
- `credit_count_q`：CPU input adapter 用来决定何时给 CPU `lcrdv`，见 [verilog/perseus_cb_async_cpu_chi_in.sv:77](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:77) 到 [verilog/perseus_cb_async_cpu_chi_in.sv:91](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:91)。

CDC FIFO write side：

- `fifo_q`：真正保存 TXREQ payload 的 storage。
- `wptr_q/wptr_1hot_q`：写指针和 one-hot 写位置。
- `rptr_sync_q`：SYS read pointer 同步回 CPU side 后的值。

SYS read/output side：

- `wptr_sync_q`：CPU write pointer 同步到 SYS side 后的值。
- `rptr_q/rptr_1hot_q`：SYS read pointer。
- `flitv_q`：output adapter 对输出 `flitv` 的寄存。
- `cdc_fifo_payload`：output adapter 把 FIFO payload 锁存成 CHI output flit。
- `credit_count_q`：output adapter 统计 SYS endpoint 给过但尚未消耗的 credits。

## 6. 为什么这样写

`TXREQ` 不是简单打一拍就能跨过去，原因是：

- CPU clock 和 SYS clock 可能异步。
- CHI 的 `lcrdv` credit 是接收端反压机制，不等同于 FIFO 的 full/empty。
- powerdown/drain 时必须知道 input side、FIFO storage、output side 是否真的空。
- double-pumped SYS 输出可能一拍输出两个 lane，但 CPU TXREQ input 参数这里是单 lane。

所以设计把功能分层：

```text
async_cpu_chi_in:
  CHI input credit/skid 语义

async_tx:
  CDC FIFO write side

async_rx:
  CDC FIFO read side

async_chi_out:
  CHI output credit/flit 语义
```

这样 CHI 协议细节和 CDC pointer 细节不会混在同一个模块里。

## 7. 好处和代价

好处：

- CPU 和 SYS clock domain 解耦。
- CPU 可以在 SYS 暂时无 credit 时继续由本地 skid/FIFO 吸收有限请求。
- SYS 侧只在 `sys_txreqlcrdv` 允许时输出 `cb_txreqflitv`。
- power controller 可以通过 `input_empty/tx_fifo_empty/rx_pend/qactive` 判断是否能安全进入低功耗。

代价：

- 信号路径长，debug 时必须区分 CHI credit、FIFO full、wptr/rptr 三种状态。
- `flitpend_q` 和 `spec_valid` 使“pending”和“真实 valid”不是同一个时刻。
- `ASYNC_BRIDGE==0` 时会切到另一套 sync path，读代码时必须先确认当前参数。

## 8. `ASYNC_BRIDGE == 0` 时的区别

本课主线是 `ASYNC_BRIDGE == 1`。

如果 `ASYNC_BRIDGE == 0`：

- CPU half 进入 `g_chi_sync_bridge`，实例化 `perseus_cb_sync_chi`，见 [verilog/perseus_cb_cpu_chi.sv:647](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:647) 到 [verilog/perseus_cb_cpu_chi.sv:677](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:677)。
- CPU half 的 async FIFO `wptr/fifo_data` 被 tie off，见 [verilog/perseus_cb_cpu_chi.sv:942](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:942) 到 [verilog/perseus_cb_cpu_chi.sv:943](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:943)。
- SYS half 直接把 `cpu_sys_chi_txreq*` 连接到 `cb_txreq*`，并把 `sys_txreqlcrdv[0]` 返回给 CPU half，见 [verilog/perseus_cb_sys_chi.sv:575](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:575) 到 [verilog/perseus_cb_sys_chi.sv:582](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:582)。

所以看 waveform 前，第一步要确认 `ASYNC_BRIDGE` 参数，否则同名 `cpu_sys_chi_txreq*` 信号的意义会不同。

## 9. 最终硬件行为

当 CPU 发起一个 TXREQ：

1. CPU 拉高 `cpu_txreqflitpend`，bridge 根据本地 credit/skid/FIFO 状态返回 `cb_txreqlcrdv`。
2. CPU 在拿到 credit 后拉高 `cpu_txreqflitv` 并给出 `cpu_txreqflit`。
3. CPU input adapter 生成 `valid/spec_valid/payload`。
4. `perseus_cb_async_tx` 写入 `fifo_q`，推进 `cpu_sys_chi_txreq_wptr`。
5. SYS side 同步看到新的 `wptr`，`perseus_cb_async_rx` 认为 FIFO 有 entry。
6. SYS endpoint 给 `sys_txreqlcrdv` 后，`perseus_cb_async_chi_out` 允许 pop。
7. SYS side 输出 `cb_txreqflitpend/cb_txreqflitv/cb_txreqflit`。
8. SYS side 推进 `sys_cpu_chi_txreq_rptr`，CPU side 同步回读指针后释放 FIFO 空间。

## 10. 建议观察的 waveform/debug 信号

CPU endpoint：

- `cpu_txreqflitpend`
- `cpu_txreqflitv`
- `cpu_txreqflit`
- `cb_txreqlcrdv`

CPU TX adapter：

- `u_txreq_tx.flitpend_q`
- `u_txreq_tx.valid`
- `u_txreq_tx.spec_valid`
- `u_txreq_tx.payload`
- `u_txreq_tx.fifo_full`
- `u_txreq_tx.g_cpu.g_sys_chi_in_block[0].u_chi_in.skid_valid_q`
- `u_txreq_tx.g_cpu.g_sys_chi_in_block[0].u_chi_in.credit_count_q`

async FIFO write side：

- `cpu_sys_chi_txreq_fifo_data`
- `cpu_sys_chi_txreq_wptr`
- `sys_cpu_chi_txreq_rptr`
- `u_txreq_tx.u_tx.wptr_q`
- `u_txreq_tx.u_tx.rptr_sync_q`
- `u_txreq_tx.u_tx.fifo_valid`
- `u_txreq_tx.u_tx.fifo_full_int`

SYS RX/output side：

- `u_txreq_rx.u_rx.wptr_sync_q`
- `u_txreq_rx.u_rx.rptr_q`
- `u_txreq_rx.u_rx.fifo_valid`
- `u_txreq_rx.u_rx.pend`
- `u_txreq_rx.g_chi_out_block[0].u_chi_out.flitv_q`
- `u_txreq_rx.g_chi_out_block[0].u_chi_out.credit_count_q`
- `sys_txreqlcrdv`
- `cb_txreqflitpend`
- `cb_txreqflitv`
- `cb_txreqflit`

低功耗相关：

- `txreq_in_qactive`
- `txreq_tx_qactive`
- `txreq_rx_qactive`
- `txreq_out_qactive`
- `txreq_input_empty`
- `txreq_fifo_empty`
- `txreq_rx_pend`

## 11. 自检问题

1. `cpu_txreqflitv` 为什么不能直接接到 `cb_txreqflitv`？
2. `cb_txreqlcrdv` 是从哪个方向返回给 CPU endpoint 的？
3. CPU TXREQ async path 为什么使用 `perseus_cb_async_cpu_chi_in`，而不是 `perseus_cb_async_sys_chi_in`？
4. `cpu_sys_chi_txreq_wptr` 和 `sys_cpu_chi_txreq_rptr` 分别在哪个 clock domain 产生？
5. SYS side 为什么必须等 `sys_txreqlcrdv` 才能 pop FIFO？
6. `flitpend` 和 `flitv` 在 output adapter 里分别对应什么硬件含义？
7. 如果 `cpu_sys_chi_txreq_wptr` 改变了，但 SYS side 没有输出 `cb_txreqflitv`，你会先查哪些信号？
8. 如果 CPU 侧一直拿不到 `cb_txreqlcrdv`，你会先查 `fifo_full`、`skid_valid_q` 还是 SYS side `rptr`？
9. `ASYNC_BRIDGE==0` 时，这条路径和 async path 最大区别是什么？
10. TXREQ path 的 qactive 为什么需要区分 input、tx FIFO、rx FIFO 和 output？

下一课建议继续沿 `TXDAT CPU -> SYS` 或 `RXSNP SYS -> CPU` 走读。`TXDAT` 能补上 data channel 的宽 payload 和 double-pumped 影响；`RXSNP` 则能看到反方向 SYS input adapter 和 `perseus_cb_skid_fifo` 的实际用法。
