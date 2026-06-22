# CHI 07 - perseus_cb_skid_fifo

本课专门看 [verilog/perseus_cb_skid_fifo.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:23)。

结论：`perseus_cb_skid_fifo` 不是跨时钟 CDC FIFO，而是本地时钟域里的小型 skid buffer。放在 CHI 语境里，它主要服务 [verilog/perseus_cb_async_sys_chi_in.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:84)，用于在 async FIFO 暂时 full、或者 skid 内已经有排队 flit 时，先把 SYS CHI 输入 flit 接住，避免 CHI 输入侧丢 flit 或 credit 关系乱掉。

## 1. 这个模块解决什么问题

普通 FIFO 通常只有两个动作：

```text
push: 写入一个有效 entry
pop : 读出一个有效 entry
```

但 CHI 输入 adapter 面对的是 `flitpend/flitv/flit/lcrdv/spec_lcrdv` 这一套语义。特别是 SYS CHI 输入侧，设计里需要把“可能马上会来的 flit”先和 skid 存储关联起来，同时又不能太早把 FIFO 占用指针推进。

所以 `perseus_cb_skid_fifo` 把“数据写入”和“entry 有效/指针推进”拆开：

```text
spec_push : 写 data storage
push      : 让 entry 成为有效队列成员，或者推进写指针
pop       : 消费一个有效队列成员，或者推进读指针
```

这个区别是本课最重要的点。源码接口在 [verilog/perseus_cb_skid_fifo.sv:29](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:29) 到 [verilog/perseus_cb_skid_fifo.sv:38](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:38)。

## 2. 它在 CHI 系统中的位置

`perseus_cb_skid_fifo` 是一个可复用 helper。它不认识 CHI channel 类型，也不认识 TXREQ/TXDAT/RXSNP，只认识 `data_in/data_out/push/pop/spec_push`。

在 CHI 重点路径里，它位于 SYS 侧输入 adapter 内：

```text
SYS CHI endpoint
  flitpend_q / flitv / flit / linkflit
        |
        v
perseus_cb_async_sys_chi_in
        |
        +--> perseus_cb_skid_fifo
        |
        v
valid / spec_valid / payload
        |
        v
perseus_cb_async_tx
```

实例化位置是 [verilog/perseus_cb_async_sys_chi_in.sv:84](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:84)。

它也出现在 AXI-stream 控制路径和 sync CHI 相关逻辑里，但本课只按 CHI async SYS input 的用途理解。

## 3. 输入输出接口含义

模块声明在 [verilog/perseus_cb_skid_fifo.sv:23](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:23)。

| 信号 | 方向 | 含义 |
| --- | --- | --- |
| `clk` / `reset_n` | input | 本地时钟和复位，不跨 clock domain |
| `data_in` | input | 要暂存的 payload，在 CHI SYS input 中接 `flit` |
| `data_out` | output | skid FIFO 当前 read slot 的 payload，在 CHI SYS input 中叫 `skid_data_q` |
| `valid_out` | output | 只在 `FIFO_DEPTH == 1` 时表示单 entry 有效；多 entry 时固定为 0 |
| `push` | input | 把一个 entry 纳入有效队列，单 entry 时更新 valid，多 entry 时推进写指针 |
| `pop` | input | 消费一个 entry，单 entry 时清 valid，多 entry 时推进读指针 |
| `spec_push` | input | 写数据存储，但不等同于 entry 已经有效 |
| `fifo_empty` | output | skid FIFO 没有有效 entry |
| `fifo_full` | output | skid FIFO 没有可再接收的 entry |

参数：

- `FIFO_WIDTH`：payload 宽度。
- `FIFO_DEPTH`：skid 深度。源码用 `generate if (FIFO_DEPTH == 1)` 分成单 entry 和多 entry 两套实现，见 [verilog/perseus_cb_skid_fifo.sv:59](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:59)。

## 4. 主数据和控制流

### 4.1 CHI SYS input 的入口条件

在 [verilog/perseus_cb_async_sys_chi_in.sv:81](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:81)，普通 flit 先被过滤：

```systemverilog
flitv_qual = flitv & ~linkflit_ctl
```

这表示 link flit 不作为普通 data payload 进入 skid FIFO。link flit 走 link control 相关路径；普通 data flit 才通过 `flitv_qual` 进入 skid/FIFO 选择逻辑。

### 4.2 skid push/spec_push/pop/bypass

SYS input adapter 生成四个关键控制：

```systemverilog
skid_fifo_push      = flitv_qual  & (fifo_full | ~skid_fifo_empty)
skid_fifo_spec_push = flitpend_q & (fifo_full | ~skid_fifo_empty) & ~skid_fifo_full
skid_fifo_pop       = ~fifo_full & ~skid_fifo_empty
skid_fifo_bypass    = flitv_qual & ~fifo_full & skid_fifo_empty
```

对应源码在 [verilog/perseus_cb_async_sys_chi_in.sv:102](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:102) 到 [verilog/perseus_cb_async_sys_chi_in.sv:108](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:108)。

这四个式子的硬件含义是：

- async FIFO full，或者 skid 里已经有排队数据时，新来的真实 flit 不能直接 bypass，所以 `push` 到 skid。
- 看到 `flitpend_q` 且 skid 还有空间时，可以用 `spec_push` 先写 skid storage。
- async FIFO 不 full 且 skid 里有数据时，用 `pop` 把 skid 头部送向 async FIFO。
- async FIFO 不 full 且 skid empty 时，真实 flit 直接 bypass 到 async FIFO。

注意 `push` 和 `pop` 可以同周期出现：旧 flit 从 skid FIFO 头部送出，同时当前真实 flit 写入 skid FIFO 尾部。SYS input 的 credit 计数把这种情况单独算进 `skid_count_fifo_bypass`，见 [verilog/perseus_cb_async_sys_chi_in.sv:110](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:110)。

### 4.3 payload 选择

SYS input adapter 最后输出给 async FIFO 的 `valid/spec_valid/payload` 在 [verilog/perseus_cb_async_sys_chi_in.sv:156](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:156) 到 [verilog/perseus_cb_async_sys_chi_in.sv:163](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:163)：

```systemverilog
valid      = flitv_qual | ~skid_fifo_empty
spec_valid = flitpend_q | ~skid_fifo_empty
payload    = skid_fifo_empty ? flit : skid_data_q
```

如果 skid empty，就直接用当前 `flit`；如果 skid 非空，就优先送 skid 头部 `skid_data_q`。这保证排队过的 flit 不会被后来的 flit 越过。

## 5. 关键寄存器和实现

### 5.1 单 entry 实现

当 `FIFO_DEPTH == 1` 时，模块没有读写指针，只有一个 data register 和一个 valid bit。

数据写入：

```systemverilog
always_ff @(posedge clk)
  if (spec_push)
    data_out <= data_in;
```

源码见 [verilog/perseus_cb_skid_fifo.sv:62](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:62) 到 [verilog/perseus_cb_skid_fifo.sv:64](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:64)。

valid 更新：

```systemverilog
skid_buf_valid_en = push | pop
skid_buf_valid_ns = push
```

源码见 [verilog/perseus_cb_skid_fifo.sv:66](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:66) 到 [verilog/perseus_cb_skid_fifo.sv:75](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:75)。

单 entry 的最终状态：

```systemverilog
fifo_empty = ~valid_out
fifo_full  = ~fifo_empty
```

源码见 [verilog/perseus_cb_skid_fifo.sv:77](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:77) 到 [verilog/perseus_cb_skid_fifo.sv:78](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:78)。

所以单 entry 下，`spec_push` 可以先写 `data_out`，但 `valid_out` 要等 `push` 才变成有效。这就是“数据已经被抓住”和“队列占用已经生效”分开的地方。

### 5.2 多 entry 实现

当 `FIFO_DEPTH > 1` 时，模块使用读写指针加 wrap bit。

写指针：

- `wr_ptr_q`：当前写 slot。
- `wr_wrap_q`：写指针绕回标志。
- 只有 `push` 才推进写指针和 wrap，见 [verilog/perseus_cb_skid_fifo.sv:88](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:88) 到 [verilog/perseus_cb_skid_fifo.sv:98](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:98)。

读指针：

- `rd_ptr_q`：当前读 slot。
- `rd_wrap_q`：读指针绕回标志。
- 只有 `pop` 才推进读指针和 wrap，见 [verilog/perseus_cb_skid_fifo.sv:106](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:106) 到 [verilog/perseus_cb_skid_fifo.sv:116](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:116)。

数据写入仍然看 `spec_push`：

```systemverilog
wr_en[i] = (wr_ptr_q == i) & spec_push
```

源码见 [verilog/perseus_cb_skid_fifo.sv:118](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:118) 到 [verilog/perseus_cb_skid_fifo.sv:123](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:123)。

读数据是按 `rd_ptr_q` 做 mux，见 [verilog/perseus_cb_skid_fifo.sv:126](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:126) 到 [verilog/perseus_cb_skid_fifo.sv:130](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:130)。

empty/full 判断：

```systemverilog
fifo_empty = (rd_ptr_q == wr_ptr_q) & ~(rd_wrap_q ^ wr_wrap_q)
fifo_full  = (rd_ptr_q == wr_ptr_q) &  (rd_wrap_q ^ wr_wrap_q)
```

源码见 [verilog/perseus_cb_skid_fifo.sv:136](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:136) 到 [verilog/perseus_cb_skid_fifo.sv:137](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:137)。

一个容易忽略的点：多 entry 模式里 `valid_out` 被固定为 0，见 [verilog/perseus_cb_skid_fifo.sv:134](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:134)。所以多 entry 使用者不能靠 `valid_out` 判断 FIFO 是否有数据，必须看 `fifo_empty/fifo_full`。在 SYS CHI input 中，`skidv_out_q` 主要服务 `SKID_DEPTH == 1` 的特殊 credit 逻辑，相关 generate 在 [verilog/perseus_cb_async_sys_chi_in.sv:134](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:134)。

## 6. 为什么设计成 `spec_push` 和 `push` 分离

如果只看普通 FIFO，会觉得 `spec_push` 很奇怪：为什么写数据不用 `push`？

放到 CHI 输入 adapter 里看，原因是 CHI 有 `flitpend` 这种“即将有 flit”的语义，以及 `spec_lcrdv` 这种 speculative credit 语义。设计希望在某些 backpressure 场景里尽早把 payload storage 准备好，但又不能提前把 FIFO 占用关系推进。

因此：

```text
spec_push:
  负责 data storage 的捕获

push:
  负责这个 entry 是否成为可被 pop 的队列成员
```

这让 skid FIFO 能支持“先写存储、后确认有效”的行为。`perseus_cb_skid_fifo` 自己不判断 CHI 协议条件是否满足；它只按照调用方给出的 `spec_push/push/pop` 做硬件动作。因此正确性依赖 `perseus_cb_async_sys_chi_in` 生成这些控制信号的条件。

## 7. 好处和代价

好处：

- 可以在 async FIFO `fifo_full` 时吸收输入侧 flit，避免输入 adapter 立即丢失 flit。
- 能支持 `flitpend_q` 驱动的 speculative capture 行为。
- 保持底层 `perseus_cb_async_tx` 比较通用，不把 CHI 特有的 skid/spec 逻辑塞进 CDC FIFO 内部。
- 同一个 skid FIFO helper 可被其他路径复用。

代价：

- `spec_push` 写数据、`push` 推进有效队列，这一点很容易被误读成普通 FIFO。
- 多 entry 模式下 `valid_out = 1'b0` 比较反直觉，调试时要看 `fifo_empty/fifo_full`。
- 它不是 CDC FIFO，不能替代 `perseus_cb_async_tx/rx`。
- 调用方必须保证不会在 full 时错误 `spec_push`，SYS input 里用 `~skid_fifo_full` 做了保护，见 [verilog/perseus_cb_async_sys_chi_in.sv:104](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:104)。

## 8. 最终硬件行为

从硬件行为上看，`perseus_cb_skid_fifo` 生成的是一个本地小队列：

```text
data_in
  |
  | spec_push
  v
data storage

push -> entry becomes queued / wr_ptr advances
pop  -> entry consumed       / rd_ptr advances

fifo_empty/fifo_full -> tell caller whether skid queue has occupancy/space
```

在 `perseus_cb_async_sys_chi_in` 中，最终效果是：

- 没有 backpressure 时，`flit` 可以直接 bypass 到 async FIFO payload。
- async FIFO full 时，输入 flit 会先进 skid FIFO。
- skid FIFO 非空时，后续 flit 不会越过旧 flit。
- skid FIFO 非空会让 `in_qactive` 保持高，见 [verilog/perseus_cb_async_sys_chi_in.sv:168](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:168)，避免 low-power 逻辑误认为输入侧已经 idle。

## 9. 建议观察的 waveform/debug 信号

看 `perseus_cb_async_sys_chi_in` 时建议抓：

- `flitpend_q`
- `flitv`
- `flitv_qual`
- `flit`
- `linkflit`
- `linkflit_ctl`
- `fifo_full`
- `skid_fifo_push`
- `skid_fifo_spec_push`
- `skid_fifo_pop`
- `skid_fifo_bypass`
- `skid_fifo_empty`
- `skid_fifo_full`
- `skid_data_q`
- `valid`
- `spec_valid`
- `payload`
- `lcrdv`
- `spec_lcrdv`
- `in_qactive`

看 `perseus_cb_skid_fifo` 内部时建议抓：

- `data_in`
- `data_out`
- `push`
- `pop`
- `spec_push`
- `valid_out`
- `fifo_empty`
- `fifo_full`
- `wr_ptr_q`
- `wr_wrap_q`
- `rd_ptr_q`
- `rd_wrap_q`

重点 debug 场景：

1. `fifo_full=0`、`skid_fifo_empty=1`、`flitv_qual=1`：应该走 bypass。
2. `fifo_full=1`、`flitv_qual=1`：应该 `skid_fifo_push=1`，真实 flit 进入 skid。
3. `fifo_full=0`、`skid_fifo_empty=0`：应该 `skid_fifo_pop=1`，先送 skid 里的旧 flit。
4. `skid_fifo_push=1` 且 `skid_fifo_pop=1`：应该是旧 flit 出 skid、当前 flit 进 skid，顺序不能被当前 `flit` 覆盖。
5. `flitpend_q=1`、`skid_fifo_full=0`、且需要 skid 接收时：应该看到 `skid_fifo_spec_push=1`。
6. `SKID_DEPTH > 1` 时不要用 `valid_out` 判断 skid 是否有数据，应该看 `fifo_empty/fifo_full`。

## 10. 自检问题

1. `perseus_cb_skid_fifo` 是 CDC FIFO 吗？为什么不是？
2. `spec_push` 和 `push` 分别改变哪些硬件状态？
3. 单 entry 模式下，`data_out` 和 `valid_out` 分别由什么条件更新？
4. 多 entry 模式下，为什么 `wr_ptr_q` 只由 `push` 推进，而不是由 `spec_push` 推进？
5. `valid_out` 在多 entry 模式下为什么不能作为 data valid 使用？
6. 在 `perseus_cb_async_sys_chi_in` 中，什么情况下 flit 直接 bypass，不进入 skid FIFO？
7. 为什么 link flit 不应该作为普通 payload 被 `flitv_qual` 送进 skid FIFO？
8. 如果 `skid_fifo_empty=0`，为什么 payload 要优先选择 `skid_data_q`，而不是当前 `flit`？
9. 为什么 skid FIFO 非空时 `in_qactive` 必须保持高？
10. 调试 CHI SYS input 丢 flit 或 credit 异常时，你会先看哪些 skid 信号？

下一课建议沿一条完整 CHI channel 走读，例如从 CPU 侧 `cpu_txreqflitv/cpu_txreqflit` 开始，穿过 `perseus_cb_chi_channel_async_tx`、`perseus_cb_async_cpu_chi_in`、`perseus_cb_async_tx`，再到 SYS 侧 `perseus_cb_chi_channel_async_rx` 输出 `cb_txreqflitv/cb_txreqflit`。这样可以把 adapter、skid、CDC FIFO 和 output credit 串起来。
