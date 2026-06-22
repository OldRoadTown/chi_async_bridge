# CHI 02 - perseus_cb_chi_channel_async_tx / rx

本篇重点学习 CHI 异步通道 wrapper：

- `verilog/perseus_cb_chi_channel_async_tx.sv`
- `verilog/perseus_cb_chi_channel_async_rx.sv`
- `verilog/perseus_cb_async_sys_chi_in.sv`
- `verilog/perseus_cb_async_cpu_chi_in.sv`
- `verilog/perseus_cb_async_chi_out.sv`

结论：`perseus_cb_chi_channel_async_tx/rx` 是 CHI 协议层和前两篇异步 FIFO kernel 之间的适配层。`async_tx` 只懂 `valid/spec_valid/payload/fifo_full`；`async_rx` 只懂 `ready/spec_ready/payload/valid`。CHI 通道实际使用的是 `flitpend/flitv/flit/linkflit/lcrdv/spec_lcrdv`、linkactive、credit、skid 和 low-power block。这个 wrapper 的价值就是把 CHI 语义转换成 FIFO 语义，并把 FIFO empty/pending/qactive/reset 状态返回给 power controller。

## 1. 模块定位

源码位置：

- `perseus_cb_chi_channel_async_tx` module 声明：[verilog/perseus_cb_chi_channel_async_tx.sv:22](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:22)
- `perseus_cb_chi_channel_async_rx` module 声明：[verilog/perseus_cb_chi_channel_async_rx.sv:22](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:22)
- SYS CHI 输入适配器 `perseus_cb_async_sys_chi_in`：[verilog/perseus_cb_async_sys_chi_in.sv:22](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:22)
- CPU CHI 输入适配器 `perseus_cb_async_cpu_chi_in`：[verilog/perseus_cb_async_cpu_chi_in.sv:22](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:22)
- CHI 输出适配器 `perseus_cb_async_chi_out`：[verilog/perseus_cb_async_chi_out.sv:22](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:22)
- CHI async 参数宏：[verilog/perseus_cb_params.sv:190](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:190)

典型实例：

- CPU 侧把 TXREQ/TXRSP/TXDAT 写入 CPU->SYS FIFO：[verilog/perseus_cb_cpu_chi.sv:419](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:419)
- CPU 侧从 SYS->CPU FIFO 读出 RXSNP/RXRSP/RXDAT：[verilog/perseus_cb_cpu_chi.sv:509](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:509)
- SYS 侧从 CPU->SYS FIFO 读出 TXREQ/TXRSP/TXDAT：[verilog/perseus_cb_sys_chi.sv:344](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:344)
- SYS 侧把 RXSNP/RXRSP/RXDAT 写入 SYS->CPU FIFO：[verilog/perseus_cb_sys_chi.sv:419](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:419)

方向关系：

```text
CPU side TX wrapper                         SYS side RX wrapper
-------------------                         -------------------
CPU CHI TXREQ/TXRSP/TXDAT
  flitpend/flitv/flit
        |
        v
perseus_cb_chi_channel_async_tx
        |
        v
async_tx FIFO storage  ---- wptr/data ----> perseus_cb_chi_channel_async_rx
                                           SYS CHI TXREQ/TXRSP/TXDAT


SYS side TX wrapper                         CPU side RX wrapper
-------------------                         -------------------
SYS CHI RXSNP/RXRSP/RXDAT
  flitpend/flitv/linkflit/flit
        |
        v
perseus_cb_chi_channel_async_tx
        |
        v
async_tx FIFO storage  ---- wptr/data ----> perseus_cb_chi_channel_async_rx
                                           CPU CHI RXSNP/RXRSP/RXDAT
```

`TX wrapper` 的意思是“本地这一侧向异步 FIFO 写入 CHI flit”。`RX wrapper` 的意思是“本地这一侧从异步 FIFO 读出 CHI flit”。它不是固定指 CPU->SYS 或 SYS->CPU。

## 2. 它解决什么问题

前两篇的 FIFO kernel 只有简单语义：

```text
async_tx:
  valid/spec_valid/payload -> fifo_data/wptr

async_rx:
  fifo_data/wptr + ready/spec_ready -> payload/valid/rptr
```

但 CHI 通道需要处理：

- credit：`lcrdv` 表示可以接收一个 flit。
- speculative credit：`spec_lcrdv` 提前给 credit，用于某些 SYS CHI skid 场景。
- pending：`flitpend` 表示 flit 即将或正在 pending。
- actual valid：`flitv` 表示本拍 flit 有效。
- link control flit：`linkflit` 在 linkactive deactivate 时用于链路收尾。
- linkactive：`linkactive_run/stop/deactivate` 决定是否发 credit、是否发 linkflit、是否允许继续 pop FIFO。
- double-pumped：部分通道一拍有两个 lane。
- low power：需要输出 `input_empty/tx_fifo_empty/rx_pend/qactive` 给 powerdown FSM。

所以这一层 wrapper 的职责是：

```text
CHI input protocol  -> FIFO write protocol
FIFO read protocol  -> CHI output protocol
FIFO qactive/empty  -> power controller
CHI linkactive      -> credit/linkflit/clock-gate
```

## 3. `chi_channel_async_tx` 顶层接口

端口定义在 [verilog/perseus_cb_chi_channel_async_tx.sv:27](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:27) 到 [verilog/perseus_cb_chi_channel_async_tx.sv:57](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:57)。

| 端口 | 含义 |
|---|---|
| `flitpend/flitv/flit/linkflit` | 本地 CHI 输入侧来的通道信号 |
| `lcrdv/spec_lcrdv` | wrapper 返回给本地 CHI 输入侧的 credit |
| `valid/spec_valid/payload` | 内部适配后送入 `async_tx` 的 FIFO 写接口 |
| `fifo_full` | `async_tx` 返回给输入适配器的 backpressure |
| `wptr/fifo_data/rptr` | 与对侧 RX wrapper 相连的异步 FIFO 指针和数据 |
| `tx_fifo_empty` | 写端视角 FIFO 是否为空 |
| `tx_rptr_sync_zero` | 写端同步到的读指针是否为 0 |
| `input_empty` | 输入适配器/skid 是否为空 |
| `block_fifo_input_pwrdn` | powerdown 期间禁止继续写 FIFO |
| `fifo_reset_wptr` | powerdown reset handshake 中复位写指针 |
| `linkactive_run/stop` | CHI linkactive 状态，控制 credit 和 clock gate |
| `tx_drain_request/tx_disc_drained` | CPU TX 断连/idle drain 辅助信号 |

内部结构：

```text
flitpend/flitv/flit/linkflit
        |
        v
+---------------------------+
| async_sys_chi_in          |  when SYS_CHI == 1
| or async_cpu_chi_in       |  when SYS_CHI == 0
+---------------------------+
        | valid/spec_valid/payload
        | lcrdv/spec_lcrdv back to CHI source
        v
+---------------------------+
| perseus_cb_async_tx       |
+---------------------------+
        | fifo_data/wptr
        v
remote async_rx wrapper
```

选择输入适配器的 generate 在 [verilog/perseus_cb_chi_channel_async_tx.sv:81](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:81) 到 [verilog/perseus_cb_chi_channel_async_tx.sv:133](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:133)。真正的 FIFO 写端实例在 [verilog/perseus_cb_chi_channel_async_tx.sv:135](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:135)。

## 4. `chi_channel_async_rx` 顶层接口

端口定义在 [verilog/perseus_cb_chi_channel_async_rx.sv:27](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:27) 到 [verilog/perseus_cb_chi_channel_async_rx.sv:53](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:53)。

| 端口 | 含义 |
|---|---|
| `wptr/fifo_data/rptr` | 从远端 TX wrapper 来的 FIFO 指针和数据 |
| `valid/payload/pend` | 内部 `async_rx` 读出的 FIFO 协议 |
| `ready/spec_ready` | `async_chi_out` 给 `async_rx` 的可读条件 |
| `lcrdv` | 本地 CHI 下游返回的 credit |
| `flitpend/flitv/linkflit/flit` | 输出到本地 CHI 下游 |
| `rx_pend` | FIFO 读端视角是否有 pending |
| `rx_wptr_sync_zero` | 读端同步到的写指针是否为 0 |
| `block_fifo_output_pwrdn` | powerdown/reset 期间禁止读 FIFO |
| `fifo_reset_rptr` | powerdown reset handshake 中复位读指针 |
| `linkactive_deactivate` | CHI link deactivate 期间输出 linkflit/阻止正常 ready |

内部结构：

```text
remote fifo_data/wptr
        |
        v
+---------------------------+
| perseus_cb_async_rx       |
+---------------------------+
        | payload/valid/pend
        v
+---------------------------+
| perseus_cb_async_chi_out  |
+---------------------------+
        | flitpend/flitv/linkflit/flit
        v
local CHI sink
```

`async_rx` 实例在 [verilog/perseus_cb_chi_channel_async_rx.sv:67](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:67)。`async_chi_out` 每个 lane 一个实例，在 [verilog/perseus_cb_chi_channel_async_rx.sv:90](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:90)。

## 5. TX 输入适配：SYS 版本

`perseus_cb_async_sys_chi_in` 用在 `SYS_CHI=1` 的 TX wrapper，也就是 SYS 侧写 RXSNP/RXRSP/RXDAT 到 SYS->CPU FIFO。参数宏把 SYS 版本接到 `PERSEUS_CB_ASYNC_SYS_CHI_IN_PARAM_INST`，位置在 [verilog/perseus_cb_params.sv:607](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:607)。

关键输入输出：

| 信号 | 含义 |
|---|---|
| `flitv/flit/linkflit` | CHI 输入 flit |
| `flitpend_q` | wrapper 用 ungated `clk` 延迟一拍后的 `flitpend` |
| `fifo_full` | async FIFO 当前 lane 是否 full |
| `valid` | 送入 FIFO 的实际写请求 |
| `spec_valid` | 送入 FIFO 的 speculative 写/占位提示 |
| `payload` | 送入 FIFO 的数据 |
| `lcrdv/spec_lcrdv` | 返回给本地 CHI source 的 credit |
| `input_empty/in_qactive` | 给 power/clock gating 使用 |
| `any_link_credits/max_credits_supplied` | 给 linkactive/power/clock gating 使用 |

SYS 版本有一个 `perseus_cb_skid_fifo`，见 [verilog/perseus_cb_async_sys_chi_in.sv:84](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:84)。它解决的问题是：上游 CHI 已经因为 credit 可能送来 flit，但异步 FIFO 当前 entry full，此时要先把 flit 放入本地 skid，再等 FIFO 有空间时 pop 进 `async_tx`。

几个关键公式：

```text
linkflit_ctl  = SYS_CHI ? linkflit : 0
linkflit_qual = flitv & linkflit_ctl
flitv_qual    = flitv & ~linkflit_ctl
```

代码位置：[verilog/perseus_cb_async_sys_chi_in.sv:77](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:77) 到 [verilog/perseus_cb_async_sys_chi_in.sv:81](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:81)。

含义：

- 普通 data flit 用 `flitv_qual` 进入 FIFO/skid。
- `linkflit` 是 linkactive 控制 flit，不作为普通 payload 写入 FIFO。
- 但 `linkflit_qual` 会进入 skid/credit 计数，让 credit/link 状态保持一致。

skid push/pop：

```text
skid_fifo_push      = flitv_qual & (fifo_full | ~skid_fifo_empty)
skid_fifo_spec_push = flitpend_q & (fifo_full | ~skid_fifo_empty) & ~skid_fifo_full
skid_fifo_pop       = ~fifo_full & ~skid_fifo_empty
skid_fifo_bypass    = flitv_qual & ~fifo_full & skid_fifo_empty
```

代码位置：[verilog/perseus_cb_async_sys_chi_in.sv:102](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:102) 到 [verilog/perseus_cb_async_sys_chi_in.sv:108](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:108)。

直观理解：

- FIFO full 或 skid 已经非空时，新的普通 flit 进 skid。
- FIFO 不 full 且 skid 非空时，从 skid pop 到 FIFO。
- FIFO 不 full 且 skid 空时，当前 flit 可以 bypass 直接进 FIFO。
- `flitpend_q` 可以触发 speculative skid push，提前保留/跟踪即将来的 flit。

credit 相关：

```text
credit_count_ns = credit_count_q + lcrdv_ns - (flitv & ~speclcrdv_ns)
any_link_credits = |credit_count_q
```

代码位置：[verilog/perseus_cb_async_sys_chi_in.sv:123](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:123) 到 [verilog/perseus_cb_async_sys_chi_in.sv:131](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:131)。

`lcrdv` 只在 `linkactive_run` 时发出。`SKID_DEPTH==1` 且 `SYS_CHI==1` 时有 `spec_lcrdv` 特殊路径，见 [verilog/perseus_cb_async_sys_chi_in.sv:134](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:134) 到 [verilog/perseus_cb_async_sys_chi_in.sv:154](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:154)。

FIFO 写请求：

```text
valid      = flitv_qual | ~skid_fifo_empty
spec_valid = flitpend_q | ~skid_fifo_empty
input_empty = ~valid
in_qactive  = ~skid_fifo_empty
```

代码位置：[verilog/perseus_cb_async_sys_chi_in.sv:156](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:156) 到 [verilog/perseus_cb_async_sys_chi_in.sv:168](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:168)。

double-pumped 时，payload 会把 `valid` 作为额外 bit 拼进去：

```text
payload = {valid, flit}
```

这是为了让对侧 `async_chi_out` 在 double-pumped TX 场景下知道某个 lane 读出来的 entry 是否真的有 flit。对应代码在 [verilog/perseus_cb_async_sys_chi_in.sv:160](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:160)。

## 6. TX 输入适配：CPU 版本

`perseus_cb_async_cpu_chi_in` 用在 `SYS_CHI=0` 的 TX wrapper，也就是 CPU 侧写 TXREQ/TXRSP/TXDAT 到 CPU->SYS FIFO。参数宏把 CPU 版本接到 `PERSEUS_CB_ASYNC_CPU_CHI_IN_PARAM_INST`，位置在 [verilog/perseus_cb_params.sv:615](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:615)。

CPU 版本比 SYS 版本轻很多：

- 没有 `perseus_cb_skid_fifo`，只有一个 `skid_valid_q` 和 `skid_data_q`。
- `linkflit` 输入存在，但没有参与逻辑。
- `spec_lcrdv` 固定为 0。
- `credit_count_q` 是 1 bit。

关键逻辑：

```text
spec_skid_write = flitpend_q & fifo_full & ~skid_valid_q
skid_valid_ns   = (flitv | skid_valid_q) & fifo_full
valid           = flitv | skid_valid_q
spec_valid      = flitpend_q | skid_valid_q
in_qactive      = spec_valid
input_empty     = ~in_qactive
```

代码位置：[verilog/perseus_cb_async_cpu_chi_in.sv:62](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:62) 到 [verilog/perseus_cb_async_cpu_chi_in.sv:101](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:101)。

credit 逻辑：

```text
lcrdv_v0 = linkactive_run & (~credit_count_q & (~skid_valid_q | ~fifo_full))
lcrdv_v1 = linkactive_run & ~fifo_full
lcrdv    = flitv ? lcrdv_v1 : lcrdv_v0
```

代码位置：[verilog/perseus_cb_async_cpu_chi_in.sv:77](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:77) 到 [verilog/perseus_cb_async_cpu_chi_in.sv:92](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:92)。

直观理解：

- 没有 outstanding credit 时，如果 FIFO/skid 有接收空间，可以发一个 `lcrdv`。
- 如果本拍已经收到 `flitv`，下一次 credit 计算要减掉这个消耗。
- `fifo_full` 会直接抑制继续发 credit，避免上游继续送 flit 而 FIFO 没位置。

## 7. `async_tx` 如何被 CHI wrapper 驱动

`perseus_cb_chi_channel_async_tx` 把输入适配器产出的信号接入 `perseus_cb_async_tx`：

```text
payload0/payload1 <- payload[0]/payload[1]
valid             <- valid[1:0]
spec_valid        <- spec_valid[1:0]
pend              <- flitpend
fifo_full         -> input adapter
wptr/fifo_data    -> remote RX wrapper
```

实例位置：[verilog/perseus_cb_chi_channel_async_tx.sv:135](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:135) 到 [verilog/perseus_cb_chi_channel_async_tx.sv:155](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:155)。

几个聚合输出：

```text
pend             = flitpend
in_qactive       = OR of per-lane in_qactive
any_link_credits = OR of per-lane any_link_credits
input_empty      = AND of per-lane input_empty
max_credits_supplied = AND of per-lane max_credits_supplied
```

代码位置：[verilog/perseus_cb_chi_channel_async_tx.sv:182](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:182) 到 [verilog/perseus_cb_chi_channel_async_tx.sv:187](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:187)。

这些聚合信号会被上一节的 powerdown 控制使用：

- `input_empty` 和 `tx_fifo_empty` 一起决定 powerdown 能不能继续。
- `any_link_credits` 参与 linkactive deactivate 收尾。
- `tx_qactive/in_qactive` 参与 clock/power idle 判断。

## 8. RX 输出适配：`async_chi_out`

`perseus_cb_async_chi_out` 把 `async_rx` 的 FIFO 读出协议转换回 CHI 输出协议。

输入：

```text
pend/valid/payload  from async_rx
lcrdv               from local CHI sink
linkactive_deactivate
```

输出：

```text
ready/spec_ready    to async_rx
flitpend/flitv/flit/linkflit to local CHI sink
```

核心公式：

```text
flitpend  = pend | linkactive_deactivate
linkflit_in = linkactive_deactivate & (credit_count_in != 0)
flitv_in  = valid | linkflit_in
```

代码位置：[verilog/perseus_cb_async_chi_out.sv:62](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:62) 到 [verilog/perseus_cb_async_chi_out.sv:64](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:64)。

含义：

- FIFO 有 pending 时，输出侧拉 `flitpend`。
- linkactive deactivate 时，即使没有普通 FIFO payload，也要通过 `flitpend/linkflit` 做链路收尾。
- 如果 deactivate 时还有 credit 需要消耗/回收，`linkflit_in` 会让输出产生 link flit。

输出 flit 保存和 valid：

- `cdc_fifo_payload` 在 `valid` 时锁存 payload，见 [verilog/perseus_cb_async_chi_out.sv:75](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:75)。
- `flitv_q` 根据 `flitv_in` 产生输出 valid，见 [verilog/perseus_cb_async_chi_out.sv:66](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:66)。
- `linkflit_q` 跟随 `linkflit_in`，见 [verilog/perseus_cb_async_chi_out.sv:81](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:81)。

double-pumped TX 的 mask：

```text
if DOUBLE_PUMPED_TX:
  flitv_mask = cdc_fifo_payload[INPUT_WIDTH-1]
else:
  flitv_mask = 1

flitv = flitv_q & flitv_mask
flit  = cdc_fifo_payload[OUTPUT_WIDTH-1:0]
```

代码位置：[verilog/perseus_cb_async_chi_out.sv:87](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:87) 到 [verilog/perseus_cb_async_chi_out.sv:95](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:95)。

这和 SYS 输入适配器中 `{valid, flit}` 的拼接对应。它允许 double-pumped FIFO entry 携带一个 lane-valid bit，防止空 lane 在输出侧误报 `flitv`。

credit 到 FIFO ready 的转换：

```text
credit_count_in = credit_count_q + lcrdv_q - (flitv_q & flitv_mask)
spec_ready = |(credit_count_in + lcrdv_q)
ready = (credit_count_in != 0 or lcrdv) & ~linkactive_deactivate
```

代码位置：[verilog/perseus_cb_async_chi_out.sv:97](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:97) 到 [verilog/perseus_cb_async_chi_out.sv:115](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:115)。

直观理解：

- 本地 CHI sink 给了 `lcrdv`，输出侧才允许从 FIFO pop 新 payload。
- `ready` 在 `linkactive_deactivate` 时被关掉，避免普通 payload 在退链阶段继续流出。
- `spec_ready` 给 `async_rx` 做 speculative read/lane 判断。

## 9. Clock Gate 和 Low Power 接口

TX wrapper 有一个本地 clock gate，`clk_g` 使能条件在 [verilog/perseus_cb_chi_channel_async_tx.sv:198](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:198)：

```text
rcg_en =
    tx_qactive
  | in_qactive
  | rcg_flitpend
  | ~(max_credits_supplied | linkactive_stop)
  | fifo_reset_wptr
  | tx_drain_request
  | tx_disc_drained
  | force_rcg_enable
```

这表示 TX wrapper 不只是有 FIFO 数据时开时钟。只要还有输入 pending、credit 没供应到最大、linkactive 没 stop、正在 reset 写指针、或者正在 drain，都需要开时钟。

RX wrapper 的 clock gate 在 [verilog/perseus_cb_chi_channel_async_rx.sv:120](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:120)：

```text
rx_rcg_en =
    rx_qactive
  | out_qactive
  | linkactive_deactivate
  | fifo_reset_rptr
  | force_rcg_enable
```

这表示 RX wrapper 在 FIFO pending、输出 flit 还活跃、linkactive deactivate 或读指针 reset 时都不能关时钟。

`clk_wptr` 还有一个选择：

```text
clk_wptr = WPTR_RCG ? clk_chi_wptr : clk
```

代码位置：[verilog/perseus_cb_chi_channel_async_rx.sv:132](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:132)。这允许某些 RX 通道用专门的写指针同步 clock-gating 路径。

## 10. `tx_disc_drained`

CPU 侧 CHI TXREQ/TXRSP/TXDAT 把 `tx_disc_drained[2:0]` 接到上层，最终 `tx_drain_ready = &tx_disc_drained`，见 [verilog/perseus_cb_cpu_chi.sv:293](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:293) 到 [verilog/perseus_cb_cpu_chi.sv:295](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:295)。

wrapper 内部逻辑在 [verilog/perseus_cb_chi_channel_async_tx.sv:157](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:157) 到 [verilog/perseus_cb_chi_channel_async_tx.sv:170](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:170)：

```text
tx_disc_drained_nxt =
  (tx_disc_drained
   | tx_fifo_empty
   | ((wptr_snapshot == wptr_1hot_q) & wptr_drain))
  & tx_drain_request

wptr_snapshot_nxt = tx_drain_request ? wptr_snapshot : wptr_1hot_q
wptr_drain_nxt    = (wptr_drain | (wptr_snapshot != wptr_1hot_q)) & tx_drain_request
```

按 RTL 行为理解：

- `tx_drain_request=0` 时，`wptr_snapshot` 持续跟踪当前 `wptr_1hot_q`。
- `tx_drain_request=1` 后，snapshot 固定，开始观察写指针是否离开过 snapshot。
- 如果 FIFO 已空，直接认为 drained。
- 如果写指针离开过 snapshot 并回到 snapshot，也认为 drain 条件完成。
- request 拉低后，`tx_disc_drained` 清 0。

这个信号只在部分 TX 通路接出。SYS 侧 RXSNP/RXRSP/RXDAT TX 实例里 `tx_drain_request` 常接 0。

## 11. 为什么这样写

这个设计把 CHI 和异步 FIFO 解耦：

- `async_tx/rx` 保持通用，不需要知道 CHI credit、linkactive 或 flitpend。
- CHI 适配器负责协议语义，包括 credit 发放、skid、linkflit、double-pumped lane valid。
- powerdown 控制器只看统一的 `input_empty/tx_fifo_empty/rx_pend/qactive/pointer zero`。

收益：

- TXREQ/TXRSP/TXDAT/RXSNP/RXRSP/RXDAT 可以复用同一套 wrapper。
- CPU 侧和 SYS 侧只通过参数选择不同适配器和宽度。
- low-power、CDC reset、linkactive 的边界清晰。
- double-pumped 支持集中在 payload/valid lane 处理，不污染基础 FIFO kernel。

代价：

- 信号层次多：CHI 信号、adapter 信号、FIFO 信号、power 信号需要一起看。
- `valid/spec_valid` 和 `flitv/flitpend` 不是同一个概念，调试时容易混淆。
- `linkflit` 不是普通 payload，必须结合 `linkactive_deactivate` 和 credit counter 看。
- clock gate 使能条件较复杂，不能只凭 FIFO empty 判断模块是否 idle。

## 12. 最终硬件行为

TX wrapper 最终硬件行为：

```text
local CHI source has flitpend/flitv
  input adapter checks linkactive_run and FIFO space
  emits lcrdv/spec_lcrdv when it can accept traffic
  buffers into skid when FIFO full
  converts normal flit into async_tx valid/spec_valid/payload
  async_tx writes payload into CDC FIFO and advances wptr
  tx_fifo_empty/input_empty/qactive feed power controller
```

RX wrapper 最终硬件行为：

```text
remote TX wrapper has written FIFO entry
  async_rx sees synced wptr and asserts pend/valid when ready
  async_chi_out counts local lcrdv credits
  when credit is available, ready lets async_rx pop FIFO
  payload becomes flit, valid becomes flitv, pending becomes flitpend
  during linkactive_deactivate, normal ready is blocked and linkflit can be emitted
  rptr returns to remote TX wrapper
```

Powerdown 结合上一节：

```text
async_tx_pwrdn sees input_empty and tx_fifo_empty
async_rx_pwrdn controls block_fifo_output_pwrdn and fifo_reset_rptr
CHI channel wrappers obey block/reset signals
linkactive_run/stop/deactivate shape credit and linkflit behavior
```

## 13. 建议波形观察信号

TX wrapper 输入侧：

- `flitpend`
- `flitpend_q`
- `flitv`
- `flit`
- `linkflit`
- `lcrdv`
- `spec_lcrdv`
- `fifo_full`
- `valid`
- `spec_valid`
- `payload`
- `input_empty`
- `in_qactive`
- `any_link_credits`
- `max_credits_supplied`

TX wrapper FIFO/low-power：

- `wptr`
- `wptr_1hot_q`
- `rptr`
- `tx_fifo_empty`
- `tx_rptr_sync_zero`
- `block_fifo_input_pwrdn`
- `fifo_reset_wptr`
- `tx_qactive`
- `tx_drain_request`
- `tx_disc_drained`
- `rcg_en`
- `clk_g`

RX wrapper：

- `wptr`
- `rptr`
- `rx_pend`
- `pend`
- `valid`
- `payload`
- `ready`
- `spec_ready`
- `lcrdv`
- `flitpend`
- `flitv`
- `flit`
- `linkflit`
- `rx_wptr_sync_zero`
- `block_fifo_output_pwrdn`
- `fifo_reset_rptr`
- `rx_qactive`
- `out_qactive`
- `rx_rcg_en`
- `clk_rx`

linkactive 相关：

- `linkactive_run`
- `linkactive_stop`
- `linkactive_deactivate`
- `rx_any_link_credits`
- `linkflit_in`
- `linkflit_q`
- `credit_count_q`
- `credit_count_in`

一个正常 TX 写入期望：

```text
linkactive_run = 1
fifo_full = 0
lcrdv pulses
flitpend may assert before flitv
flitv = 1
valid = 1
async_tx writes payload
wptr toggles
tx_qactive rises until remote rptr catches up
```

一个 RX 输出期望：

```text
remote wptr toggles
rx_pend/pend rises after sync
local lcrdv arrives
ready = 1
async_rx valid pulses
flitpend = 1 while pend
flitv pulses with payload
rptr toggles
```

一个 linkactive deactivate 期望：

```text
linkactive_deactivate = 1
ready = 0 for normal payload
flitpend = 1 due to deactivate
if credit_count_in != 0:
  linkflit = 1
  flitv may pulse as link flit
out_qactive excludes linkflit_q normal payload activity
```

## 14. 自检问题

1. 为什么 `chi_channel_async_tx` 要分 `async_sys_chi_in` 和 `async_cpu_chi_in` 两种输入适配器？
2. `flitpend`、`flitv`、`valid`、`spec_valid` 四个信号分别代表什么阶段？
3. 为什么 SYS 版本要把 `linkflit` 从普通 `flitv_qual` 中剔除？
4. 为什么 double-pumped 时 SYS 输入适配器要把 `{valid, flit}` 写进 FIFO？
5. `async_chi_out` 为什么用 `lcrdv` 生成 `ready`，而不是直接让 FIFO 有数据就输出？
6. `linkactive_deactivate` 时为什么 `ready` 要关掉，但 `flitpend/linkflit` 可能仍然产生？
7. `input_empty` 和 `tx_fifo_empty` 分别代表哪个层级为空？
8. 如果 CHI 通道无法进入 powerdown，你会先检查 `input_empty`、`tx_fifo_empty`、`any_link_credits` 还是 `linkactive_stop`？
9. `rcg_en` 里为什么有 `~(max_credits_supplied | linkactive_stop)`？
10. `tx_disc_drained` 为什么需要 `wptr_snapshot` 和 `wptr_drain`，而不是只看 `tx_fifo_empty`？

## 15. 下一步建议

下一步建议继续看 CHI power/controller wrapper：

- `verilog/perseus_cb_async_cpu_pwrctl.sv`
- `verilog/perseus_cb_async_sys_pwrctl.sv`
- `verilog/perseus_cb_sync_chi_pwrctl.sv`

这样可以把这几篇串起来：CHI channel wrapper 产生 qactive/empty/linkactive 状态，power controller 汇总这些状态，再驱动 Q-channel、clock gate 和 powerdown reset handshake。
