# CHI 06 - perseus_cb_async_cpu_chi_in / async_sys_chi_in / async_chi_out

本篇学习 CHI channel wrapper 内部的三个协议适配器：

- `verilog/perseus_cb_async_cpu_chi_in.sv`
- `verilog/perseus_cb_async_sys_chi_in.sv`
- `verilog/perseus_cb_async_chi_out.sv`

结论：这三个模块是 CHI 信号和 async FIFO 信号之间的语义转换层。`async_cpu_chi_in` 和 `async_sys_chi_in` 把输入侧 CHI 的 `flitpend/flitv/flit/linkflit/lcrdv` 转成 FIFO 写端的 `valid/spec_valid/payload/fifo_full`；`async_chi_out` 把 FIFO 读端的 `pend/valid/payload/ready` 转回输出侧 CHI 的 `flitpend/flitv/flit/linkflit/lcrdv`。

它们不是 CDC FIFO 本体，也不是完整 CHI wrapper。它们解决的是 CHI 协议语义和 FIFO valid/ready 语义不一致的问题，尤其是 credit、speculative credit、flitpend、skid、double-pumped lane valid 和 linkactive deactivate。

## 1. 模块定位

源码位置：

- `perseus_cb_async_cpu_chi_in` module 声明：[verilog/perseus_cb_async_cpu_chi_in.sv:22](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:22)
- `perseus_cb_async_sys_chi_in` module 声明：[verilog/perseus_cb_async_sys_chi_in.sv:22](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:22)
- `perseus_cb_async_chi_out` module 声明：[verilog/perseus_cb_async_chi_out.sv:22](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:22)
- `perseus_cb_skid_fifo` module 声明：[verilog/perseus_cb_skid_fifo.sv:23](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:23)
- 参数宏定义：[verilog/perseus_cb_params.sv:236](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:236)
- 参数实例宏：[verilog/perseus_cb_params.sv:607](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:607)

它们不直接在 `cpu_chi/sys_chi` 中实例化，而是在 `perseus_cb_chi_channel_async_tx/rx` 中实例化：

- `SYS_CHI==1` 时，TX wrapper 使用 `perseus_cb_async_sys_chi_in`，见 [verilog/perseus_cb_chi_channel_async_tx.sv:81](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:81)。
- `SYS_CHI==0` 时，TX wrapper 使用 `perseus_cb_async_cpu_chi_in`，见 [verilog/perseus_cb_chi_channel_async_tx.sv:107](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:107)。
- RX wrapper 每个 output lane 使用一个 `perseus_cb_async_chi_out`，见 [verilog/perseus_cb_chi_channel_async_rx.sv:90](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:90)。

层次关系：

```text
perseus_cb_chi_channel_async_tx
  |
  +-- async_cpu_chi_in or async_sys_chi_in
  |     CHI input protocol -> async_tx valid/spec_valid/payload
  |
  +-- perseus_cb_async_tx
        actual CDC FIFO write side

perseus_cb_chi_channel_async_rx
  |
  +-- perseus_cb_async_rx
  |     actual CDC FIFO read side
  |
  +-- async_chi_out
        async_rx pend/valid/payload -> CHI output protocol
```

## 2. 为什么要单独有 adapter

async FIFO 只认识简单接口：

```text
write side:
  valid
  spec_valid
  payload
  fifo_full

read side:
  pend
  valid
  payload
  ready
  spec_ready
```

CHI channel 看到的是另一套语义：

```text
input side:
  flitpend
  flitv
  flit
  linkflit
  lcrdv
  spec_lcrdv

output side:
  flitpend
  flitv
  flit
  linkflit
  downstream lcrdv
```

差异主要有五点：

1. `flitpend` 可以早于 `flitv` 出现，FIFO 侧要用 `spec_valid` 提前表达“可能要占位/有 pending”。
2. CHI credit 是 `lcrdv/spec_lcrdv`，FIFO 侧是 `fifo_full/ready/spec_ready`。
3. SYS CHI 输入侧需要 skid FIFO，因为 system-facing CHI 可能有更强的 credit/skid 要求。
4. linkactive deactivate 时会出现 `linkflit`，它不是普通 payload，但会影响 credit/link state。
5. double-pumped 场景下，FIFO payload 里可能需要携带 lane-valid bit，防止空 lane 被当成真实 flit。

这就是为什么 `perseus_cb_chi_channel_async_tx/rx` 不直接把 CHI flit 接到 `async_tx/rx`，中间必须有这些 adapter。

## 3. 参数和配置

adapter 参数宏定义在 [verilog/perseus_cb_params.sv:236](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:236) 到 [verilog/perseus_cb_params.sv:259](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:259)。

| 参数 | 用在哪些模块 | 含义 |
|---|---|---|
| `INPUT_WIDTH` | 三个 adapter | 输入 payload 宽度 |
| `OUTPUT_WIDTH` | 三个 adapter | 输出 payload/flit 宽度 |
| `SKID_DEPTH` | input adapter | skid FIFO 深度 |
| `SYS_CHI` | input/output adapter | 当前是否按 SYS CHI/linkflit 语义处理 |
| `DOUBLE_PUMPED` | input adapter | 输入侧是否有两个 lane |
| `DOUBLE_PUMPED_TX` | output adapter | 写入 FIFO 的 TX 侧是否 double-pumped |
| `MAX_CREDITS` | output adapter | 输出侧最多可累计的 downstream credits |

CPU/SYS channel 参数实例在 [verilog/perseus_cb_params.sv:423](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:423) 到 [verilog/perseus_cb_params.sv:604](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:604)。关键点：

- CPU 发出的 `TXREQ/TXRSP/TXDAT` 使用 `SYS_CHI=0`，因此 TX wrapper 选择 `async_cpu_chi_in`。
- SYS 发出的 `RXSNP/RXRSP/RXDAT` 使用 `SYS_CHI=1`，因此 TX wrapper 选择 `async_sys_chi_in`。
- SYS 侧读出 CPU->SYS `TXREQ/TXRSP/TXDAT` 时，RX wrapper 的 `MAX_CREDITS=0`，见 [verilog/perseus_cb_params.sv:534](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:534)。
- CPU 侧读出 SYS->CPU `RXSNP/RXRSP/RXDAT` 时，RX wrapper 的 `MAX_CREDITS` 来自 `RXSNP/RXRSP/RXDAT_CPU_MAX_CREDITS`，见 [verilog/perseus_cb_params.sv:456](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:456)。

## 4. 输入侧共同接口

`async_cpu_chi_in` 和 `async_sys_chi_in` 的端口形态基本一致。

输入侧 CHI 信号：

| 信号 | 含义 |
|---|---|
| `flitpend_q` | 上层 TX wrapper 对 `flitpend` 打一拍后的 pending |
| `flitv` | 当前拍真实 flit valid |
| `flit` | CHI flit payload |
| `linkflit` | linkactive deactivate 相关 link flit |
| `fifo_full` | async FIFO 当前 lane 是否 full |
| `linkactive_run` | CHI link 当前允许正常 credit/traffic |
| `linkactive_stop` | CHI link stop 状态 |

输出给 CHI source：

| 信号 | 含义 |
|---|---|
| `lcrdv` | normal credit |
| `spec_lcrdv` | speculative credit |
| `any_link_credits` | 当前是否有 outstanding link credit |
| `max_credits_supplied` | 是否已经发满本 adapter 管理的 credit |

输出给 async FIFO：

| 信号 | 含义 |
|---|---|
| `valid` | 可以向 FIFO 写真实 payload |
| `spec_valid` | 可能有 pending，需要 FIFO/spec 侧考虑 |
| `payload` | 写入 async FIFO 的 payload |
| `input_empty` | 输入适配器是否没有 pending/skid |
| `in_qactive` | 输入适配器是否有 activity |

## 5. `async_cpu_chi_in`

`perseus_cb_async_cpu_chi_in` 用在 CPU 侧写 `TXREQ/TXRSP/TXDAT`，也就是 CPU complex 发出 CHI request/response/data 的方向。

源码核心：

- skid capture：[verilog/perseus_cb_async_cpu_chi_in.sv:62](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:62)
- credit counter：[verilog/perseus_cb_async_cpu_chi_in.sv:77](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:77)
- `lcrdv/spec_lcrdv`：[verilog/perseus_cb_async_cpu_chi_in.sv:89](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:89)
- `valid/spec_valid/in_qactive`：[verilog/perseus_cb_async_cpu_chi_in.sv:94](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:94)
- `payload` mux：[verilog/perseus_cb_async_cpu_chi_in.sv:99](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:99)

### 5.1 简单 skid

CPU 输入侧只有一个简单 skid register：

```text
spec_skid_write = flitpend_q & fifo_full & ~skid_valid_q
```

对应代码在 [verilog/perseus_cb_async_cpu_chi_in.sv:62](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:62)。当上游已经 pending，但 async FIFO 当前 full，且 skid 里还没有数据时，先把 `flit` 存到 `skid_data_q`。

`skid_valid_q` 的更新逻辑：

```text
skid_valid_ns = (flitv | skid_valid_q) & fifo_full
```

对应代码在 [verilog/perseus_cb_async_cpu_chi_in.sv:68](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:68)。含义是：只要当前 FIFO full，真实 flit 或已有 skid 都要继续保留；一旦 FIFO 不 full，skid 会被释放到 FIFO。

### 5.2 credit 只有 0/1

CPU 输入侧的 `credit_count_q` 只有 1 bit，见 [verilog/perseus_cb_async_cpu_chi_in.sv:53](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:53)。它表示当前是否已经给出一个 outstanding credit。

```text
lcrdv_v0 = linkactive_run & (~credit_count_q & (~skid_valid_q | ~fifo_full))
lcrdv_v1 = linkactive_run & ~fifo_full
lcrdv    = flitv ? lcrdv_v1 : lcrdv_v0
```

对应代码在 [verilog/perseus_cb_async_cpu_chi_in.sv:89](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:89) 到 [verilog/perseus_cb_async_cpu_chi_in.sv:91](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:91)。

可以这样理解：

- 没有 outstanding credit，且 FIFO/skid 有空间时，可以给一个 `lcrdv`。
- 如果本拍 `flitv=1`，说明上游正在消耗 credit；只要 FIFO 不 full，可以继续补一个 credit。
- `spec_lcrdv` 固定为 0，见 [verilog/perseus_cb_async_cpu_chi_in.sv:92](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:92)。

### 5.3 valid 和 spec_valid

```text
valid      = flitv | skid_valid_q
spec_valid = flitpend_q | skid_valid_q
in_qactive = spec_valid
input_empty = ~in_qactive
```

对应代码见 [verilog/perseus_cb_async_cpu_chi_in.sv:94](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:94) 到 [verilog/perseus_cb_async_cpu_chi_in.sv:101](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:101)。

这说明 CPU 输入侧只要看到 `flitpend_q`，就认为 adapter active。即使真实 `flitv` 还没来，low-power 也不能把输入侧当成 empty。

## 6. `async_sys_chi_in`

`perseus_cb_async_sys_chi_in` 用在 SYS 侧写 `RXSNP/RXRSP/RXDAT` 到 SYS->CPU FIFO。它比 CPU 版本复杂，因为 system-facing CHI 输入侧要处理 skid FIFO、speculative credit 和 linkflit。

源码核心：

- linkflit 过滤：[verilog/perseus_cb_async_sys_chi_in.sv:76](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:76)
- skid FIFO 实例：[verilog/perseus_cb_async_sys_chi_in.sv:84](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:84)
- skid push/pop/bypass：[verilog/perseus_cb_async_sys_chi_in.sv:102](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:102)
- credit count：[verilog/perseus_cb_async_sys_chi_in.sv:123](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:123)
- `lcrdv/spec_lcrdv`：[verilog/perseus_cb_async_sys_chi_in.sv:134](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:134)
- payload formatting：[verilog/perseus_cb_async_sys_chi_in.sv:160](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:160)

### 6.1 linkflit 不作为普通 payload

```text
linkflit_ctl  = (SYS_CHI == 1) ? linkflit : 1'b0
linkflit_qual = flitv & linkflit_ctl
flitv_qual    = flitv & ~linkflit_ctl
```

对应代码见 [verilog/perseus_cb_async_sys_chi_in.sv:76](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:76) 到 [verilog/perseus_cb_async_sys_chi_in.sv:81](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:81)。

含义：

- 普通 data flit 用 `flitv_qual` 进入 skid/FIFO。
- linkflit 是 linkactive 控制 flit，不写成普通 async FIFO payload。
- 但 `linkflit_qual` 仍参与 skid/credit count，避免 credit/link 状态失真。

### 6.2 skid FIFO

SYS 输入侧实例化 `perseus_cb_skid_fifo`，见 [verilog/perseus_cb_async_sys_chi_in.sv:84](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:84)。

关键控制：

```text
skid_fifo_push      = flitv_qual & (fifo_full | ~skid_fifo_empty)
skid_fifo_spec_push = flitpend_q & (fifo_full | ~skid_fifo_empty) & ~skid_fifo_full
skid_fifo_pop       = ~fifo_full & ~skid_fifo_empty
skid_fifo_bypass    = flitv_qual & ~fifo_full & skid_fifo_empty
```

对应代码见 [verilog/perseus_cb_async_sys_chi_in.sv:102](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:102) 到 [verilog/perseus_cb_async_sys_chi_in.sv:108](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:108)。

几种情况：

- FIFO full 或 skid 非空时，真实 flit 进入 skid。
- `flitpend_q` 可触发 `spec_push`，提前把数据写入 skid 存储。
- FIFO 不 full 且 skid 非空时，从 skid pop 到 async FIFO。
- FIFO 不 full 且 skid empty 时，当前 flit 直接 bypass 到 async FIFO。

### 6.3 `perseus_cb_skid_fifo` 的关键点

`perseus_cb_skid_fifo` 不是 CDC FIFO，只是本地 skid buffer。它的接口位置见 [verilog/perseus_cb_skid_fifo.sv:23](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:23)。

一个容易误读的点是：数据写入用 `spec_push`，而有效性/指针推进主要用 `push`。

- 单 entry 时，`spec_push` 写 `data_out`，`push/pop` 更新 `valid_out`，见 [verilog/perseus_cb_skid_fifo.sv:62](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:62) 到 [verilog/perseus_cb_skid_fifo.sv:75](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:75)。
- 多 entry 时，`spec_push` 写当前 `wr_ptr_q` 指向的存储，`push` 才推进 `wr_ptr_q`，见 [verilog/perseus_cb_skid_fifo.sv:88](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:88) 和 [verilog/perseus_cb_skid_fifo.sv:118](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:118)。

这就是 speculative 行为：先把可能到来的数据抓住，但只有真实 push 时才推进有效队列。

### 6.4 credit 和 spec_lcrdv

SYS 输入侧的 credit count 是 2-bit：

```text
credit_count_ns = credit_count_q + lcrdv_ns - (flitv & ~speclcrdv_ns)
```

对应代码见 [verilog/perseus_cb_async_sys_chi_in.sv:123](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:123)。

当 `SYS_CHI==1` 且 `SKID_DEPTH==1` 时，有特殊 speculative credit 路径：

```text
lcrdv_ns     = linkactive_run & (credit_count_q == 0) & (~skidv_out_q | ~fifo_full)
speclcrdv_ns = linkactive_run & (credit_count_q != 0) & ~skidv_out_q & ~fifo_full
```

对应代码见 [verilog/perseus_cb_async_sys_chi_in.sv:134](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:134) 到 [verilog/perseus_cb_async_sys_chi_in.sv:138](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:138)。

普通路径则根据 skid 空间产生 credit：

```text
lcrdv_ns = linkactive_run & ((skid_count_q != 0) | skid_count_fifo_bypass | skid_count_fifo_pop)
speclcrdv_ns = 0
```

对应代码见 [verilog/perseus_cb_async_sys_chi_in.sv:139](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:139) 到 [verilog/perseus_cb_async_sys_chi_in.sv:144](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:144)。

### 6.5 valid、qactive 和 double-pumped payload

```text
valid      = flitv_qual | ~skid_fifo_empty
spec_valid = flitpend_q | ~skid_fifo_empty
input_empty = ~valid
in_qactive  = ~skid_fifo_empty
```

对应代码见 [verilog/perseus_cb_async_sys_chi_in.sv:156](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:156) 到 [verilog/perseus_cb_async_sys_chi_in.sv:168](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:168)。

如果 `DOUBLE_PUMPED==1`，payload 会拼上 `valid` bit：

```text
payload = skid_fifo_empty ? {valid, flit} : {valid, skid_data_q}
```

对应代码见 [verilog/perseus_cb_async_sys_chi_in.sv:160](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:160)。

这个 valid bit 会在输出侧 `async_chi_out` 中变成 `flitv_mask`，防止 double-pumped 的空 lane 被误当成真实 flit。

## 7. `async_chi_out`

`perseus_cb_async_chi_out` 用在 async RX 读出侧，把 FIFO `pend/valid/payload` 转回 CHI `flitpend/flitv/flit/linkflit`。

源码核心：

- `flitpend/linkflit/flitv` 生成：[verilog/perseus_cb_async_chi_out.sv:62](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:62)
- payload latch：[verilog/perseus_cb_async_chi_out.sv:75](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:75)
- double-pumped flit mask：[verilog/perseus_cb_async_chi_out.sv:87](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:87)
- credit counter：[verilog/perseus_cb_async_chi_out.sv:97](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:97)
- `ready/spec_ready`：[verilog/perseus_cb_async_chi_out.sv:113](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:113)

### 7.1 flitpend、flitv、linkflit

```text
flitpend    = pend | linkactive_deactivate
linkflit_in = linkactive_deactivate & (credit_count_in != 0)
flitv_in    = valid | linkflit_in
```

对应代码见 [verilog/perseus_cb_async_chi_out.sv:62](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:62) 到 [verilog/perseus_cb_async_chi_out.sv:64](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:64)。

含义：

- FIFO 有 pending 时，输出 `flitpend=1`。
- linkactive deactivate 时，即使没有普通 FIFO pending，也会拉 `flitpend`。
- 如果 deactivate 时还有 downstream credit，需要发 `linkflit` 做链路收尾。

### 7.2 payload 和 double-pumped valid mask

payload 只在 `valid=1` 时锁存：

```text
if (valid)
  cdc_fifo_payload <= payload
```

对应代码见 [verilog/perseus_cb_async_chi_out.sv:75](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:75) 到 [verilog/perseus_cb_async_chi_out.sv:79](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:79)。

如果 `DOUBLE_PUMPED_TX==1`：

```text
flitv_mask = cdc_fifo_payload[INPUT_WIDTH-1]
```

对应代码见 [verilog/perseus_cb_async_chi_out.sv:87](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:87)。最终：

```text
flitv = flitv_q & flitv_mask
```

对应代码见 [verilog/perseus_cb_async_chi_out.sv:93](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:93)。

这和 SYS 输入侧 `{valid, flit}` 的 payload 拼接配套，用来屏蔽 double-pumped 空 lane。

### 7.3 downstream credit 转成 FIFO ready

`async_chi_out` 用 downstream CHI sink 返回的 `lcrdv` 来决定是否可以从 `async_rx` pop：

```text
credit_count_in = credit_count_q + lcrdv_q - (flitv_q & flitv_mask)
spec_ready = |(credit_count_in + lcrdv_q)
ready = (credit_count_in != 0 or lcrdv) & ~linkactive_deactivate
```

对应代码见 [verilog/perseus_cb_async_chi_out.sv:109](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:109) 到 [verilog/perseus_cb_async_chi_out.sv:115](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:115)。

这说明 FIFO 读出不是“FIFO 有数据就读”，而是“下游 CHI sink 有 credit 才读”。这保持 CHI credit backpressure。

`ready` 在 `linkactive_deactivate` 时被关掉，见 [verilog/perseus_cb_async_chi_out.sv:115](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:115)。也就是说退链时停止普通 payload 继续出 FIFO，但仍允许通过 `flitpend/linkflit` 处理 link 收尾。

### 7.4 out_qactive

```text
out_qactive = flitv_q & ~linkflit_q
```

对应代码见 [verilog/perseus_cb_async_chi_out.sv:117](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:117)。

这里故意排除了 `linkflit`。因为 linkflit 是 linkactive deactivate 的控制收尾，不应被当作普通 payload output activity。

## 8. 三个 adapter 的差异总结

| 模块 | 方向 | 典型通道 | 关键能力 |
|---|---|---|---|
| `async_cpu_chi_in` | CHI source -> async_tx | CPU TXREQ/TXRSP/TXDAT | 简单 skid、1-bit credit、无 `spec_lcrdv` |
| `async_sys_chi_in` | CHI source -> async_tx | SYS RXSNP/RXRSP/RXDAT | skid FIFO、`spec_lcrdv`、linkflit 过滤、double-pumped lane-valid |
| `async_chi_out` | async_rx -> CHI sink | 两个方向的 RX wrapper | downstream credit count、`ready/spec_ready`、linkflit output、double-pumped valid mask |

从系统方向看：

```text
CPU -> SYS TXREQ/TXRSP/TXDAT:
  CPU side: async_cpu_chi_in
  SYS side: async_chi_out

SYS -> CPU RXSNP/RXRSP/RXDAT:
  SYS side: async_sys_chi_in
  CPU side: async_chi_out
```

## 9. 为什么这样设计

### 9.1 让 async FIFO 保持协议无关

`perseus_cb_async_tx/rx` 只处理 payload、valid、ready、pointer 和 CDC，不需要知道 CHI credit/linkflit/flitpend。这样同一套 FIFO kernel 可以复用到 CHI、AXI-stream、ATB 等路径。

### 9.2 CPU 和 SYS 输入侧不完全对称

CPU 发起的 TXREQ/TXRSP/TXDAT 走 `async_cpu_chi_in`，逻辑相对简单。SYS 发起的 RXSNP/RXRSP/RXDAT 面向 system CHI link，需要 skid FIFO、speculative credit、linkflit 控制，所以走 `async_sys_chi_in`。

这就是为什么不能只写一个通用 `chi_in`。

### 9.3 flitpend 和 flitv 必须分开

`flitpend` 是 pending/即将有 flit 的提示，`flitv` 是真实 flit valid。输入 adapter 用 `spec_valid` 把 `flitpend` 的影响传给 async FIFO 和 low-power 控制。否则低功耗可能在 `flitpend=1`、`flitv` 尚未到达时误判 input empty。

### 9.4 linkactive deactivate 不能当普通数据流

退链阶段会有 `linkflit`。输入侧不能把 SYS linkflit 当普通 payload 写进 FIFO；输出侧也不能在 deactivate 时继续普通 payload read。`async_sys_chi_in` 和 `async_chi_out` 分别在输入/输出方向处理这个特殊语义。

### 9.5 double-pumped lane valid 要随 payload 过桥

double-pumped 场景下，一个 FIFO entry 可能对应两个 lane，但并非每个 lane 都一定有真实 flit。SYS 输入侧把 `{valid, flit}` 写进 payload，输出侧用 payload MSB 作为 `flitv_mask`。这避免空 lane 产生假 `flitv`。

## 10. 最终硬件行为

综合后，这三个 adapter 产生的硬件大致是：

- `async_cpu_chi_in`：一个 skid data register、一个 skid valid bit、一个 1-bit credit counter、若干 mux/comb logic。
- `async_sys_chi_in`：一个本地 skid FIFO、一个 skid space counter、一个 2-bit credit counter、linkflit filter、payload formatter。
- `async_chi_out`：payload output register、flitv/linkflit register、downstream credit counter、ready/spec_ready comb logic。

系统行为：

- CHI source 看到的是标准 `lcrdv/spec_lcrdv` credit。
- async FIFO 看到的是 `valid/spec_valid/payload`。
- CHI sink 的 `lcrdv` 被转换成 FIFO `ready/spec_ready`。
- linkactive deactivate 阶段可以停止普通 payload，并发必要 linkflit。
- low-power controller 可以通过 `input_empty/in_qactive/out_qactive` 判断 adapter 是否安全 idle。

## 11. 建议波形/debug 信号

看 CPU input adapter：

```text
flitpend_q
flitv
flit
fifo_full
skid_valid_q
skid_data_q
valid
spec_valid
payload
lcrdv
credit_count_q
in_qactive
input_empty
```

看 SYS input adapter：

```text
flitpend_q
flitv
linkflit
linkflit_ctl
linkflit_qual
flitv_qual
skid_fifo_push
skid_fifo_spec_push
skid_fifo_pop
skid_fifo_bypass
skid_fifo_empty
skid_fifo_full
skid_count_q
credit_count_q
lcrdv
spec_lcrdv
valid
spec_valid
payload
in_qactive
```

看 output adapter：

```text
pend
valid
payload
ready
spec_ready
lcrdv
lcrdv_q
credit_count_q
credit_count_in
flitpend
flitv
flitv_mask
flit
linkactive_deactivate
linkflit_in
linkflit
out_qactive
```

调试建议：

1. CHI source 有 `flitv` 但 FIFO 没写入，先看 `fifo_full`、`valid`、`skid_valid_q/skid_fifo_empty`。
2. 上游拿不到 credit，先看 `linkactive_run`、`fifo_full`、`credit_count_q`、`skid_count_q`。
3. SYS 输入侧 link deactivate 异常，先看 `linkflit/linkflit_qual/flitv_qual` 是否把 linkflit 排除出普通 payload。
4. 输出侧 FIFO 有 pending 但不出 flit，先看 downstream `lcrdv` 是否产生，以及 `ready` 是否被 `linkactive_deactivate` 关掉。
5. double-pumped lane 出现假 flit，检查 payload MSB 和 `flitv_mask`。

## 12. 自检问题

1. 为什么 `flitpend` 不能直接等同于 FIFO `valid`？
2. `async_cpu_chi_in` 中 `spec_lcrdv` 为什么固定为 0？
3. `async_sys_chi_in` 为什么需要 `perseus_cb_skid_fifo`？
4. `linkflit_qual` 和 `flitv_qual` 分别表示什么？
5. 为什么 `linkflit` 不应该作为普通 payload 写入 async FIFO？
6. `skid_fifo_spec_push` 和 `skid_fifo_push` 的区别是什么？
7. `async_chi_out` 为什么用 downstream `lcrdv` 生成 FIFO `ready`？
8. `linkactive_deactivate` 时为什么 `ready=0`，但 `flitpend` 仍可能为 1？
9. `DOUBLE_PUMPED_TX` 下 `flitv_mask` 从哪里来？
10. 如果 `in_qactive=1`，低功耗控制为什么不能认为 input empty？

下一课建议继续看 `perseus_cb_skid_fifo.sv`，因为 SYS CHI 输入侧的 skid/speculative 行为依赖它。如果你更想沿完整 CHI 数据路径走，也可以回到 `perseus_cb_cpu_chi.sv` 的 TXREQ 实例，从 `cpu_txreqflitv` 一路追到 `cb_txreqflitv`。
