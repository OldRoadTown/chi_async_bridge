# CHI 04 - perseus_cb_async_tx / perseus_cb_async_rx foundation

本篇重点学习 `verilog/perseus_cb_async_tx.sv` 和 `verilog/perseus_cb_async_rx.sv`。

结论：这两个模块是 Perseus CPU Bridge 里最基础的异步 FIFO 数据通路。`async_tx` 是写端，保存 payload、维护写指针、同步读指针并判断 full/empty；`async_rx` 是读端，同步写指针、维护读指针、从 FIFO 存储体中 mux 出 payload 并产生读出 pulse。CHI、AXI-stream、ATB 等通路最终都复用这套核心。

这套 FIFO 不是普通二进制指针 FIFO，也不是常见 Gray pointer FIFO。它使用“每个 entry 一个 toggle bit 的指针 + 一个 one-hot 当前 slot 指针”。写某个 entry 时 toggle 对应 `wptr` bit；读某个 entry 时 toggle 对应 `rptr` bit。某 entry 的 valid 状态由：

```text
fifo_valid[entry] = wptr[entry] ^ rptr[entry]
```

得到。这个结构的核心优点是跨时钟同步后，读写双方都能用逐 bit XOR 判断每个 slot 是否有未消费数据。

## 1. 模块定位

源码位置：

- `perseus_cb_async_tx` module 声明：[verilog/perseus_cb_async_tx.sv:22](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:22)
- `perseus_cb_async_rx` module 声明：[verilog/perseus_cb_async_rx.sv:22](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:22)
- `perseus_cb_async_rx_mux` module 声明：[verilog/perseus_cb_async_rx_mux.sv:22](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx_mux.sv:22)
- async 参数宏定义：[verilog/perseus_cb_params.sv:222](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:222)
- FIFO depth 默认公式：[verilog/perseus_cb_params.sv:23](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:23)

典型实例：

- AXI-stream TX wrapper 实例化 `async_tx`：[verilog/perseus_cb_axi_channel_async_tx.sv:77](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axi_channel_async_tx.sv:77)
- AXI-stream RX wrapper 实例化 `async_rx`：[verilog/perseus_cb_axi_channel_async_rx.sv:59](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axi_channel_async_rx.sv:59)
- ATB CPU side 实例化 `async_tx`：[verilog/perseus_cb_cpu_atb.sv:265](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_atb.sv:265)
- CHI channel TX wrapper 实例化 `async_tx`：[verilog/perseus_cb_chi_channel_async_tx.sv:135](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:135)
- CHI channel RX wrapper 实例化 `async_rx`：[verilog/perseus_cb_chi_channel_async_rx.sv:67](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:67)

结构视图：

```text
write clock domain                            read clock domain
------------------                            -----------------
producer
  valid/spec_valid/payload
        |
        v
perseus_cb_async_tx
  fifo_q[DEPTH]
  wptr_q
  wptr_1hot_q
  rptr_sync_q <------ sync rptr -------------- rptr_q
        |                                      ^
        | fifo_data / wptr                    |
        v                                      |
    async wires --------------------------> perseus_cb_async_rx
                                             wptr_sync_q
                                             rptr_q
                                             rptr_1hot_q
                                             payload/valid pulse
                                                  |
                                                  v
                                               consumer
```

## 2. 它解决什么问题

CPU Bridge 里很多数据要跨 CPU clock domain 和 SYS/peripheral clock domain：

- CHI TXREQ/TXRSP/TXDAT/RXSNP/RXRSP/RXDAT flit。
- AXI-stream 控制包。
- ATB trace payload。

这些通路都需要满足：

- 写端和读端时钟异步。
- 写端不能覆盖未读 entry。
- 读端不能读取未写 entry。
- 低功耗前能判断 FIFO 是否为空。
- reset/powerdown 时两端指针能协同复位。
- 某些 CHI path 支持 double-pumped，一拍最多处理两个 flit。

`async_tx/rx` 的职责就是提供统一的 CDC FIFO 核心，让上层 CHI/AXI/ATB wrapper 只需要处理协议握手、credit、skid、link active 等细节。

最终硬件行为：

- 写端有空间时把 payload 写入当前 FIFO entry，并 toggle 对应 `wptr` bit。
- 读端看到 `wptr_sync_q ^ rptr_q` 后，从当前 entry 读 payload，并 toggle 对应 `rptr` bit。
- 任一 entry 的 `wptr` 和 `rptr` bit 不同，说明该 entry 有未读数据。
- 所有 bit 相同，说明 FIFO 空。
- 当前写 slot valid，说明写端 full。

## 3. 参数和端口

参数宏位置：[verilog/perseus_cb_params.sv:222](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:222)

| 参数 | 作用 |
|---|---|
| `WIDTH` | 单个 payload 宽度 |
| `DEPTH` | FIFO entry 数，也是 `wptr/rptr` bit 数 |
| `SYNC_LEVELS` | 跨域同步器级数 |
| `CPU_DOMAIN` | 选择 CPU CDC sync cell 还是 SYS CDC sync cell |
| `DOUBLE_PUMPED` | 是否支持一拍最多两 entry 写/读 |

写端 `async_tx` 端口分组：

| 端口 | 方向 | 含义 |
|---|---|---|
| `valid[1:0]` | 输入 | 实际写入/推进请求 |
| `spec_valid[1:0]` | 输入 | speculative 可写请求，主要给 CHI credit/skid 逻辑使用 |
| `pend[1:0]` | 输入 | double-pumped 两端口仲裁提示 |
| `payload0/payload1` | 输入 | 两个候选 payload |
| `fifo_full[1:0]` | 输出 | 写端对上游的 full/backpressure |
| `wptr` | 输出 | 写指针 toggle vector，跨到读端 |
| `fifo_data` | 输出 | FIFO 存储体展平后的 payload 数据 |
| `rptr` | 输入 | 读端读指针 toggle vector |
| `wptr_1hot_q` | 输出 | 当前写 slot one-hot，CHI drain 会使用 |
| `block_fifo_input_pwrdn` | 输入 | powerdown 阶段阻止写入 |
| `block_interface_cg` | 输入 | clock-gate/interface block 阶段阻止写入 |
| `fifo_reset_wptr` | 输入 | 指针 reset handshake 完成后清写指针 |
| `tx_fifo_empty` | 输出 | 写端视角 FIFO empty |
| `tx_rptr_sync_zero` | 输出 | 同步过来的读指针是否归零 |
| `tx_qactive` | 输出 | FIFO 中有数据，低功耗不能认为 idle |

读端 `async_rx` 端口分组：

| 端口 | 方向 | 含义 |
|---|---|---|
| `wptr` | 输入 | 写端写指针 toggle vector |
| `fifo_data` | 输入 | 写端 FIFO 存储体数据 |
| `rptr` | 输出 | 读指针 toggle vector，跨回写端 |
| `ready[1:0]` | 输入 | 下游可以接收 payload |
| `spec_ready[1:0]` | 输入 | double-pumped 时下游 lane 的 speculative 选择 |
| `valid[1:0]` | 输出 | 本拍实际读出 pulse，不是传统保持型 valid |
| `payload0/payload1` | 输出 | 从当前/下一 entry mux 出的 payload |
| `pend/rx_pend` | 输出 | FIFO 有 pending 数据 |
| `block_fifo_output_pwrdn` | 输入 | powerdown 阶段阻止读出 |
| `block_interface_cg` | 输入 | clock-gate/interface block 阶段阻止读出 |
| `fifo_reset_rptr` | 输入 | 指针 reset handshake 后清读指针 |
| `rx_wptr_sync_zero` | 输出 | 同步过来的写指针是否归零 |
| `rx_qactive` | 输出 | 读端视角 FIFO 中有 pending 数据 |

## 4. FIFO 不是二进制指针

普通 FIFO 常用二进制读写 pointer：

```text
wptr_bin = 0, 1, 2, 3, ...
rptr_bin = 0, 1, 2, 3, ...
```

跨异步域时，二进制 pointer 多 bit 可能同时翻转，直接同步会有中间态风险。常见方案是 Gray code。本设计用另一种方案：

```text
wptr_q[DEPTH-1:0]      // 每个 entry 一个 toggle bit
wptr_1hot_q[DEPTH-1:0] // 当前写 entry 的 one-hot index
rptr_q[DEPTH-1:0]      // 每个 entry 一个 toggle bit
rptr_1hot_q[DEPTH-1:0] // 当前读 entry 的 one-hot index
```

以 `DEPTH=4` 为例，初始：

```text
wptr_q      = 0000
wptr_1hot_q = 0001   // 当前写 slot0
rptr_q      = 0000
rptr_1hot_q = 0001   // 当前读 slot0
```

写 slot0 后：

```text
wptr_q      = 0001   // slot0 toggle
wptr_1hot_q = 0010   // 下次写 slot1
```

写 slot1 后：

```text
wptr_q      = 0011   // slot0/slot1 都 toggle
wptr_1hot_q = 0100   // 下次写 slot2
```

读 slot0 后：

```text
rptr_q      = 0001   // slot0 被读掉
rptr_1hot_q = 0010   // 下次读 slot1
```

entry valid 判断：

```text
fifo_valid = wptr ^ rptr
```

此时：

```text
wptr_q      = 0011
rptr_q      = 0001
fifo_valid  = 0010   // 只有 slot1 有未读数据
```

这个结构的关键是：每次写/读只改变对应 entry 的一个 toggle bit。同步到对端后，每个 bit 可以独立判断这个 slot 是否“写过但未读”。

## 5. `async_tx` 写端寄存器

关键寄存器位置：

- `wptr_q` 更新：[verilog/perseus_cb_async_tx.sv:74](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:74)
- `wptr_1hot_q` 更新：[verilog/perseus_cb_async_tx.sv:82](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:82)
- FIFO payload `fifo_q` 写入：[verilog/perseus_cb_async_tx.sv:131](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:131)
- 读指针同步 `rptr_sync_q`：[verilog/perseus_cb_async_tx.sv:137](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:137)

| 寄存器 | 含义 |
|---|---|
| `fifo_q[DEPTH]` | FIFO 存储体，保存 payload |
| `wptr_q` | 写端 toggle pointer |
| `wptr_1hot_q` | 当前写 slot |
| `rptr_sync_q` | 同步到写域的读指针 |
| `pri_port1_q` | double-pumped 时两个输入端口的公平性优先级 |

写端每次真正分配 entry 时：

```text
wptr_q[current_slot] toggles
wptr_1hot_q rotates to next slot
fifo_q[current_slot] captures payload
```

`wptr_en`：

```text
wptr_en = |{fifo_alloc[1:0], fifo_reset_wptr}
```

位置：[verilog/perseus_cb_async_tx.sv:80](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:80)。

含义：

- 有实际 allocation 时推进写指针。
- 指针 reset 时强制回到初始状态。

## 6. `async_tx` 非 double-pumped 写入

非 double-pumped 逻辑位置：[verilog/perseus_cb_async_tx.sv:95](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:95)

写指针更新：

```text
wptr_in = fifo_reset_wptr ? 0 : rotate_and_toggle_one_slot(wptr_q)
```

代码里的形式是：

```text
{wptr_q[DEPTH-2:0], ~wptr_q[DEPTH-1]}
```

这等价于“当前 one-hot 指向哪个 slot，就 toggle 哪个 slot 的 pointer bit，并把 one-hot 移到下一个 slot”。它不是普通 shift counter。

写使能：

```text
fifo_we = spec_fifo_alloc[0] & wptr_1hot_q
```

full 判断：

```text
fifo_full_int[0] =
  block_fifo_input_pwrdn
  | block_interface_cg
  | current_write_slot_is_valid
```

位置：[verilog/perseus_cb_async_tx.sv:161](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:161)。

如果当前写 slot 仍 valid，说明读端还没读掉它，写端不能覆盖。

## 7. `async_tx` double-pumped 写入

double-pumped 逻辑位置：[verilog/perseus_cb_async_tx.sv:111](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:111)

double-pumped 支持一拍最多写两个 entry：

- `payload0_int` 写当前 slot。
- `payload1_int` 写下一个 slot。

指针推进：

```text
if both lanes allocated:
  wptr advances by 2 slots
else:
  wptr advances by 1 slot
```

对应：

```text
(& spec_fifo_alloc[1:0])
```

写使能：

```text
fifo_we0 = spec_fifo_alloc[0] & current_wptr_1hot
fifo_we1 = spec_fifo_alloc[1] & next_wptr_1hot
fifo_we  = fifo_we0 | fifo_we1
```

位置：[verilog/perseus_cb_async_tx.sv:119](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:119)。

full 判断有两级：

```text
fifo_full_int[0] = current slot full or block
fifo_full_int[1] = fifo_full_int[0] or next slot full
```

位置：[verilog/perseus_cb_async_tx.sv:161](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:161)。

含义：

- lane0 只需要当前 slot 可写。
- 若一拍要写两个 entry，还必须保证下一 slot 也可写。

## 8. `valid` 和 `spec_valid`

这是本 FIFO 比普通 valid/ready 更容易误读的地方。

写端有两个相关信号：

```text
spec_fifo_alloc = spec_valid_int & ~fifo_full_int
fifo_alloc      = valid_int      & ...
```

`spec_valid` 用于：

- speculative FIFO write enable。
- full/ready 相关提前判断。
- CHI credit/skid 场景中，有 `flitpend` 但真正 `flitv` 还没到时，提前保留/更新当前 slot 内容。

`valid` 用于：

- 真正推进 `wptr_q/wptr_1hot_q`。
- 使 entry 对读端可见。

如果 `spec_valid=1` 但 `valid=0`，写端可能把 payload 写入当前 `fifo_q`，但 `wptr` 不 toggle。由于 `fifo_valid = wptr ^ rptr` 不变，读端看不到这个 entry。等真正 `valid=1` 时，指针才推进，entry 才变成可读。

在 AXI/ATB 简单 wrapper 中，`spec_valid` 通常直接等于 `valid`。例如 AXI TX wrapper 连接位置：[verilog/perseus_cb_axi_channel_async_tx.sv:89](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axi_channel_async_tx.sv:89)。

在 CHI input adapter 中，`spec_valid` 更有协议意义：

- CPU CHI input 中，`spec_valid = flitpend_q | skid_valid_q`，位置：[verilog/perseus_cb_async_cpu_chi_in.sv:101](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:101)。
- SYS CHI input 中，`spec_valid = flitpend_q | ~skid_fifo_empty`，位置：[verilog/perseus_cb_async_sys_chi_in.sv:154](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:154)。

所以读 `async_tx` 时要记住：

```text
spec_valid can prepare/reserve/write storage
valid makes the write visible by advancing wptr
```

## 9. double-pumped 输入仲裁

double-pumped 写端有两个输入 lane，但不一定两个 lane 同时有效。仲裁逻辑位置：[verilog/perseus_cb_async_tx.sv:198](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:198)

关键寄存器：

```text
pri_port1_q
```

`pend[1:0]` 决定下一拍优先级：

| `pend` | 下一优先级 |
|---|---|
| `2'b00` | 保持 |
| `2'b01` | port0 优先 |
| `2'b10` | port1 优先 |
| `2'b11` | 翻转优先级 |

`ready[0]` / `ready[1]` 根据 FIFO 空间和优先级生成，位置：[verilog/perseus_cb_async_tx.sv:211](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:211)。

`psel` 决定哪个输入 payload 被放到 FIFO lane0/lane1：

```text
payload0_int = selected first payload
payload1_int = selected second payload
```

为什么要这样：

- double-pumped FIFO 每拍最多两个 entry，但可能只有一个空位。
- 如果两个输入都 pending，不能长期偏向 port0。
- `pri_port1_q` 提供简单公平性。

## 10. `async_rx` 读端寄存器

关键寄存器位置：

- 写指针同步 `wptr_sync_q`：[verilog/perseus_cb_async_rx.sv:69](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:69)
- `rptr_q` 更新：[verilog/perseus_cb_async_rx.sv:91](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:91)
- `rptr_1hot_q` 更新：[verilog/perseus_cb_async_rx.sv:99](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:99)

| 寄存器 | 含义 |
|---|---|
| `wptr_sync_q` | 同步到读域的写指针 |
| `rptr_q` | 读端 toggle pointer |
| `rptr_1hot_q` | 当前读 slot |

读端核心判断：

```text
any_entry_valid = (wptr_sync_q != rptr_q)
fifo_valid      = wptr_sync_q ^ rptr_q
```

位置：[verilog/perseus_cb_async_rx.sv:172](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:172)。

当前读 slot 有效：

```text
fifo_valid_at_rptr_1hot = |(fifo_valid & rptr_1hot_q)
```

位置：[verilog/perseus_cb_async_rx.sv:176](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:176)。

## 11. `async_rx` 的 `valid` 是读出 pulse

这是另一个容易误读点。

`async_rx` 输出：

```text
valid[1:0] = rptr_advance[1:0]
```

位置：[verilog/perseus_cb_async_rx.sv:179](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:179)。

这说明 `valid` 不是“FIFO 当前有数据”的保持型 valid。它是“本拍已被下游 ready 接收，因此读指针推进”的 pulse。

传统 ready/valid 模型是：

```text
valid = data_available
transfer = valid & ready
```

本模块内部更接近：

```text
rptr_advance = data_available & ready & not_blocked
valid        = rptr_advance
```

所以 `payload0/payload1` 是从当前 FIFO entry 组合 mux 出来，`valid` 告诉下游“本拍捕获它”。AXI output wrapper 就是这样使用的：`valid[0]` 置位时把 `payload0` 存入输出寄存器，位置：[verilog/perseus_cb_async_axi_out.sv:38](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_axi_out.sv:38)。

为什么这样写：

- 下游 wrapper 一般有自己的 output register/skid/credit 逻辑。
- `async_rx` 只负责在下游可接收时推进 FIFO。
- 避免在 FIFO core 内再做一层保持型 valid buffer。

## 12. `async_rx` 非 double-pumped 读出

非 double-pumped 逻辑位置：[verilog/perseus_cb_async_rx.sv:112](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:112)

读推进：

```text
rptr_advance[0] =
  fifo_valid_at_rptr_1hot
  & ready[0]
  & ~block_interface_cg
  & ~block_fifo_output_pwrdn
```

位置：[verilog/perseus_cb_async_rx.sv:119](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:119)。

读指针更新：

```text
rptr_in = fifo_reset_rptr ? 0 : rotate_and_toggle_one_slot(rptr_q)
```

payload mux：

```text
payload0 = fifo_data[current rptr_1hot slot]
payload1 = 0
```

`payload0` 由 `perseus_cb_async_rx_mux` 实现。

## 13. `async_rx_mux` 为什么用 NAND tree

`perseus_cb_async_rx_mux` 位置：[verilog/perseus_cb_async_rx_mux.sv:22](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx_mux.sv:22)

逻辑上它等价于 one-hot mux：

```text
data_o = OR over i (data_i[i] & ctrl_i[i])
```

源码用 `perseus_cdc_nand2` 和最终 NAND reduction 实现：

```text
data_i_filtered_t[j][i] = ~(data_i_bit & ctrl_i[i])
data_o[j] = ~AND(data_i_filtered_t[j])
```

根据 De Morgan：

```text
~AND(~(data_i_bit & ctrl_i[i])) = OR(data_i_bit & ctrl_i[i])
```

为什么不用普通 `case` mux：

- one-hot select 来自读域寄存器，数据来自写域 FIFO flops。
- 这种门级结构更容易被 CDC/DFT cell 约束识别。
- `perseus_cdc_nand2` 明确表达这是 CDC 数据 mux 的一部分。

## 14. `async_rx` double-pumped 读出

double-pumped 逻辑位置：[verilog/perseus_cb_async_rx.sv:136](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:136)

一拍最多读两个 entry。

读指针推进：

```text
if valid[0] and valid[1]:
  rptr advances by 2 slots
else if valid[0] or valid[1]:
  rptr advances by 1 slot
```

对应代码：

```text
(& valid[1:0])
```

位置：[verilog/perseus_cb_async_rx.sv:137](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:137)。

lane0：

```text
rptr_advance[0] =
  current entry valid
  & ready[0]
  & not blocked
```

lane1 有两种情况：

1. lane0 已经拿当前 entry，则 lane1 可以拿 next entry：

```text
rptr_advance[1] =
  rptr_advance[0]
  & next entry valid
  & ready[1]
  & spec_ready[0]
```

2. lane0 没有拿当前 entry，并且 `spec_ready[0]` 没有占用当前 entry，则 lane1 可以拿当前 entry：

```text
rptr_advance[1] =
  current entry valid
  & ready[1]
  & not blocked
  & ~spec_ready[0]
```

位置：[verilog/perseus_cb_async_rx.sv:143](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:143)。

payload mux：

```text
payload0 = current entry
payload1 = spec_ready[0] ? next entry : current entry
```

位置：[verilog/perseus_cb_async_rx.sv:148](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:148)。

`spec_ready[0]` 的意义：

- 下游 lane0 如果已经 speculatively 选择/准备当前 entry，lane1 就应该看 next entry。
- 如果 lane0 不准备当前 entry，lane1 可以消费当前 entry。

这主要服务 CHI double-pumped 输出场景。AXI/ATB 单 lane wrapper 通常把 lane1 tie off。

## 15. empty、pending、qactive

写端：

```text
tx_fifo_empty = ~(|fifo_valid)
tx_qactive    = ~tx_fifo_empty
```

位置：[verilog/perseus_cb_async_tx.sv:172](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:172)。

读端：

```text
any_entry_valid = (wptr_sync_q != rptr_q)
pend/rx_pend    = any_entry_valid & ~block_fifo_output_pwrdn
rx_qactive      = any_entry_valid
```

位置：[verilog/perseus_cb_async_rx.sv:183](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:183)。

区别：

- `pend/rx_pend` 会被 `block_fifo_output_pwrdn` 屏蔽，表示当前是否允许对外输出 pending。
- `rx_qactive` 不被 powerdown block 屏蔽，只要 FIFO 内有未读 entry，就说明这个通路仍 active。

这个区别对低功耗很关键：

- powerdown 阶段可以阻止继续输出数据。
- 但不能因为阻止输出就假装 FIFO 空了。

## 16. reset 和 zero 检查

写端 reset：

```text
fifo_reset_wptr -> wptr_q = 0, wptr_1hot_q = 1
```

读端 reset：

```text
fifo_reset_rptr -> rptr_q = 0, rptr_1hot_q = 1
```

zero 检查：

- `tx_rptr_sync_zero`：写端看到同步来的 `rptr` 已归零，位置：[verilog/perseus_cb_async_tx.sv:174](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:174)
- `rx_wptr_sync_zero`：读端看到同步来的 `wptr` 已归零，位置：[verilog/perseus_cb_async_rx.sv:187](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:187)

这些 zero 信号不是普通数据流需要的，而是给 powerdown pointer reset handshake 使用。下一篇 `perseus_cb_async_tx_pwrdn/rx_pwrdn` 会详细解释。

## 17. block 信号的含义

写端：

```text
fifo_full_int[0] includes:
  block_fifo_input_pwrdn
  block_interface_cg
```

位置：[verilog/perseus_cb_async_tx.sv:161](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:161)。

效果：

- 对上游表现为 full。
- 阻止新数据进入 FIFO。
- 但不会清掉已有数据。

读端：

```text
rptr_advance requires:
  ~block_interface_cg
  ~block_fifo_output_pwrdn
```

位置：[verilog/perseus_cb_async_rx.sv:119](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:119)。

效果：

- 阻止读指针推进。
- `pend` 被 powerdown block 屏蔽。
- `rx_qactive` 仍反映 FIFO 内真实 pending。

## 18. 为什么 FIFO depth 要和同步级数相关

参数默认公式位置：[verilog/perseus_cb_params.sv:23](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:23)

常见默认：

```text
TXREQ/TXRSP/TXDAT/RXRSP/RXDAT/ATB = 2 + CPU_SYNC_LEVELS + SYS_SYNC_LEVELS
RXSNP                              = 1 + CPU_SYNC_LEVELS
AXI-stream                         = 2 + CPU_SYNC_LEVELS
```

原因：

1. 写端写入后，读端要等 `wptr` 多级同步后才看到 entry valid。
2. 读端读掉后，写端要等 `rptr` 多级同步后才看到 slot 释放。
3. 如果 FIFO 太浅，反压会被同步延迟放大，吞吐下降。
4. powerdown drain 时，需要足够空间和延迟预算来可靠判断 FIFO 真空。

这里的 depth 不是只为 burst buffering，而是 CDC latency compensation。

## 19. 和上层 wrapper 的边界

`async_tx/rx` 不知道 CHI、AXI、ATB 协议。它只看：

```text
payload
valid/spec_valid
ready/spec_ready
full
pointer
block/reset
```

协议相关逻辑在 wrapper：

| wrapper | 负责 |
|---|---|
| `perseus_cb_async_axi_in/out` | AXI-stream ready/valid 保持和 payload register |
| `perseus_cb_async_cpu_chi_in` | CPU CHI credit、skid、flitpend/flitv |
| `perseus_cb_async_sys_chi_in` | SYS CHI double-pumped skid、linkflit、spec credit |
| `perseus_cb_async_chi_out` | CHI output credit、flitpend、linkflit |
| `perseus_cb_async_atb_in/out` | ATB trace/flush marker 顺序 |

这就是为什么 `async_tx/rx` 看起来“valid 语义不典型”：它是 CDC FIFO kernel，不是完整协议 adapter。

## 20. 读波形时的核心不变量

### 20.1 entry valid 不变量

任何 entry：

```text
entry_valid == (wptr_bit != rptr_bit)
```

如果你看到某 slot 的 `wptr` toggle 了，而 `rptr` 还没 toggle，这个 slot 就应该有未读数据。

### 20.2 写不能覆盖 valid slot

写端当前 slot：

```text
fifo_full_int[0] == 1
```

表示当前写 slot 仍 valid，不能写。

double-pumped 时：

```text
fifo_full_int[1] == 1
```

表示当前或下一 slot 不可写，不能同时接收两个 payload。

### 20.3 读不能越过 invalid slot

读端：

```text
rptr_advance[0] requires fifo_valid_at_rptr_1hot
```

如果当前 slot 没 valid，读指针不能推进。

### 20.4 pointer reset 必须两端配合

只 reset `wptr` 或只 reset `rptr` 会破坏：

```text
fifo_valid = wptr ^ rptr
```

所以 pointer reset 要由 powerdown handshake 确认两端都进入 reset 阶段。这个属于下一篇 powerdown 模板。

## 21. 常见误读

### 21.1 把 `wptr_q` 当二进制数

错误理解：

```text
wptr_q = binary write index
```

正确理解：

```text
wptr_q[entry] = this entry has been toggled by writer some number of times
wptr_1hot_q   = actual current write index
```

### 21.2 把 `valid` 当保持型 valid

在 `async_rx` 中：

```text
valid = rptr_advance
```

它是读出 pulse。下游如果不能接收，应该拉低 `ready`，而不是期待 FIFO core 保持 `valid=1`。

### 21.3 忽略 `spec_valid/spec_ready`

这些信号对 AXI/ATB 看起来没用，但对 CHI double-pumped/credit/skid 很重要。

### 21.4 看到 `pend=0` 就认为 FIFO 空

`pend` 可能被 `block_fifo_output_pwrdn` 屏蔽。判断真实 FIFO 是否还有数据，要看：

```text
rx_qactive
any_entry_valid
wptr_sync_q != rptr_q
```

### 21.5 低功耗 block 不是 reset

`block_fifo_input_pwrdn` / `block_fifo_output_pwrdn` 只是阻止新输入/输出。已有 FIFO 内容仍在，指针也没有自动清零。

## 22. 最终硬件行为

写入一个 payload：

1. 上游给 `valid/spec_valid/payload`。
2. `async_tx` 检查当前 slot 是否 full。
3. 若可写，payload 写入 `fifo_q[current_slot]`。
4. `wptr_q[current_slot]` toggle。
5. `wptr_1hot_q` 移到下一个 slot。
6. 读端同步 `wptr` 后看到该 slot valid。

读出一个 payload：

1. 读端同步到新的 `wptr_sync_q`。
2. `fifo_valid = wptr_sync_q ^ rptr_q`。
3. 当前读 slot valid 且下游 `ready` 时，`payload0` mux 出该 entry。
4. `valid[0]` pulse 给下游。
5. `rptr_q[current_slot]` toggle。
6. 写端同步 `rptr` 后看到该 slot 释放。

double-pumped：

- 若当前和下一 slot 都可用，写端一拍可写两个 entry。
- 若当前和下一 slot 都 valid 且两个下游 lane ready，读端一拍可读两个 entry。
- 如果只有一个 slot/one lane 可用，优先级和 `spec_ready/spec_valid` 决定哪个 lane 消费。

powerdown block：

- 写端表现为 full，不再接收。
- 读端停止推进，不再输出。
- qactive 仍反映真实未清空状态。

## 23. 建议波形观察点

写端基础：

```text
clk
reset_n
valid
spec_valid
pend
payload0
payload1
fifo_full
fifo_full_int
fifo_alloc
spec_fifo_alloc
fifo_we
fifo_sel
fifo_q
wptr_q
wptr_1hot_q
wptr_in
wptr_1hot_in
rptr
rptr_sync_q
fifo_valid
tx_fifo_empty
tx_qactive
```

读端基础：

```text
clk_rx
clk_wptr
reset_n
wptr
wptr_sync_q
rptr_q
rptr_1hot_q
rptr_1hot_plus1
fifo_valid
any_entry_valid
fifo_valid_at_rptr_1hot
fifo_valid_at_rptr_1hot_plus1
ready
spec_ready
rptr_advance
valid
payload0
payload1
pend
rx_pend
rx_qactive
```

power/reset 相关：

```text
block_fifo_input_pwrdn
block_fifo_output_pwrdn
block_interface_cg
fifo_reset_wptr
fifo_reset_rptr
tx_rptr_sync_zero
rx_wptr_sync_zero
```

double-pumped：

```text
pri_port1_q
pri_port1_in
psel
ready[1:0]
spec_ready[1:0]
fifo_full_int[1:0]
rptr_advance[1:0]
```

## 24. 自检问题

1. 为什么本 FIFO 没有二进制 write pointer？
2. `wptr_q` 和 `wptr_1hot_q` 分别表达什么？
3. 为什么 `fifo_valid = wptr ^ rptr` 可以判断每个 entry 是否有数据？
4. 写端为什么要同步 `rptr`，读端为什么要同步 `wptr`？
5. `fifo_full_int[0]` 和 `fifo_full_int[1]` 有什么区别？
6. `tx_fifo_empty` 是写端视角还是读端视角？
7. `async_rx.valid` 为什么不是保持型 valid？
8. 如果读端 `ready=0`，`payload0` 可能已经 mux 出数据，为什么 `rptr` 不能推进？
9. `spec_valid=1` 但 `valid=0` 时，为什么读端仍看不到新 entry？
10. double-pumped 写端为什么需要 `pri_port1_q`？
11. double-pumped 读端 `spec_ready[0]` 为什么会影响 `payload1` 选择当前 entry 还是下一 entry？
12. `pend` 和 `rx_qactive` 的差别是什么？
13. 为什么 `block_fifo_output_pwrdn` 会屏蔽 `pend`，但不屏蔽 `rx_qactive`？
14. pointer reset 为什么不能只 reset 一端？
15. FIFO depth 为什么包含 `CPU_SYNC_LEVELS/SYS_SYNC_LEVELS`？

## 25. 本篇学习边界

本篇已经完成：

- `perseus_cb_async_tx` 写端 FIFO 存储、写指针、full 判断。
- `perseus_cb_async_rx` 读端写指针同步、读指针、payload mux、读出 pulse。
- 每 entry toggle pointer 和 one-hot 当前 slot 的设计。
- `valid/spec_valid`、`ready/spec_ready` 的核心语义。
- double-pumped 一拍两 entry 的写/读行为。
- qactive、pend、block、zero-check 的基本含义。

还没有展开：

- `perseus_cb_async_tx_pwrdn.sv` / `perseus_cb_async_rx_pwrdn.sv` 的 pointer reset handshake。
- CHI input/output adapter 如何把 credit/flitpend/flitv 映射到 `valid/spec_valid/ready/spec_ready`。
- ATB flush marker 如何通过同一个 FIFO 保持顺序。
- AXI-stream control packet 如何通过 wrapper 使用这套 FIFO。

下一篇建议专门拆 `perseus_cb_async_tx_pwrdn.sv` 和 `perseus_cb_async_rx_pwrdn.sv`，因为低功耗 drain 是否正确，完全依赖本篇的 pointer valid 不变量。
