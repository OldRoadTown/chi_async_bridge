# CHI 10 - perseus_cb_chi RXSNP path

本课沿 `RXSNP SYS -> CPU` 真实路径走读。它是前面 `TXREQ/TXDAT CPU -> SYS` 的反方向，也是第一次把 `perseus_cb_async_sys_chi_in` 和 `perseus_cb_skid_fifo` 放进完整真实 channel 中看。

结论：在 `ASYNC_BRIDGE == 1` 时，`RXSNP` 主路径是：

```text
SYS CHI endpoint
  sys_rxsnpflitpend / sys_rxsnpflitv / sys_rxsnpflit / sys_rxsnplinkflit
        |
        v
perseus_cb_sys_chi.u_rxsnp_tx
  perseus_cb_chi_channel_async_tx
        |
        v
perseus_cb_async_sys_chi_in
  SYS CHI input -> valid/spec_valid/payload
        |
        v
perseus_cb_skid_fifo
  local skid/spec_push/push/pop
        |
        v
perseus_cb_async_tx
  write-side async FIFO storage + wptr
        |
        | sys_cpu_chi_rxsnp_fifo_data / sys_cpu_chi_rxsnp_wptr
        v
perseus_cb_cpu_chi.u_rxsnp_rx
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
CPU CHI endpoint
  cb_rxsnpflitpend / cb_rxsnpflitv / cb_rxsnpflit
```

## 1. 这个路径解决什么问题

`RXSNP` 是 system side 发给 CPU side 的 snoop request channel。它和 `TXREQ/TXDAT` 的方向相反：

```text
TXREQ/TXDAT:
  CPU -> SYS

RXSNP:
  SYS -> CPU
```

bridge 要解决的问题是：

1. SYS 侧输入的 `sys_rxsnpflitpend/flitv/flit/linkflit` 需要先转成 FIFO 写入语义。
2. SYS clock domain 写入 async FIFO，CPU clock domain 读取 async FIFO。
3. CPU endpoint 用 `cpu_rxsnplcrdv` 给 bridge 返回 credit，bridge 才能输出 `cb_rxsnpflitv/cb_rxsnpflit`。
4. SYS 输入侧还要处理 link flit、`spec_lcrdv` 和 skid buffer，避免 linkactive/powerdown/backpressure 场景下丢 flit。

## 2. 它在整个 CHI bridge 中的位置

SYS 侧 RXSNP 输入端口在 [verilog/perseus_cb_sys_chi.sv:46](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:46) 到 [verilog/perseus_cb_sys_chi.sv:51](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:51)：

- `cb_rxsnplcrdv`
- `cb_rxsnpspeclcrdv`
- `sys_rxsnpflit`
- `sys_rxsnpflitpend`
- `sys_rxsnplinkflit`
- `sys_rxsnpflitv`

跨 SYS/CPU half 的 async FIFO 接口在 [verilog/perseus_cb_sys_chi.sv:99](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:99) 到 [verilog/perseus_cb_sys_chi.sv:100](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:100)，以及 CPU 侧 [verilog/perseus_cb_cpu_chi.sv:121](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:121) 到 [verilog/perseus_cb_cpu_chi.sv:123](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:123)：

- `sys_cpu_chi_rxsnp_wptr`
- `sys_cpu_chi_rxsnp_fifo_data`
- `cpu_sys_chi_rxsnp_rptr`

CPU 侧 RXSNP 输出端口在 [verilog/perseus_cb_cpu_chi.sv:85](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:85) 到 [verilog/perseus_cb_cpu_chi.sv:88](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:88)：

- `cpu_rxsnplcrdv`
- `cb_rxsnpflitpend`
- `cb_rxsnpflitv`
- `cb_rxsnpflit`

这条路径有两个 credit 边界：

```text
SYS endpoint -> bridge input:
  bridge returns cb_rxsnplcrdv / cb_rxsnpspeclcrdv

bridge output -> CPU endpoint:
  CPU returns cpu_rxsnplcrdv
```

不要把这两个 credit 混在一起。前者控制 SYS 是否能继续把 snoop flit 送进 bridge；后者控制 CPU side output adapter 是否能从 FIFO pop 并输出给 CPU。

## 3. 关键实例和参数

### 3.1 SYS half 的 RXSNP write side

SYS half async bridge 分支从 [verilog/perseus_cb_sys_chi.sv:241](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:241) 开始。

RXSNP write side 实例是 `u_rxsnp_tx`，见 [verilog/perseus_cb_sys_chi.sv:419](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:419) 到 [verilog/perseus_cb_sys_chi.sv:447](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:447)。

关键连接：

| 方向 | 信号 | 含义 |
| --- | --- | --- |
| 输入 | `sys_rxsnpflitpend` | SYS 侧 snoop pending |
| 输入 | `sys_rxsnpflitv` | SYS 侧 snoop flit valid |
| 输入 | `sys_rxsnpflit` | SYS 侧 snoop payload |
| 输入 | `sys_rxsnplinkflit` | SYS 侧 link flit 标记 |
| 输出 | `cb_rxsnplcrdv` | bridge 返回给 SYS endpoint 的 ordinary credit |
| 输出 | `cb_rxsnpspeclcrdv` | bridge 返回给 SYS endpoint 的 speculative credit |
| 输出 | `sys_cpu_chi_rxsnp_fifo_data` | 写入 async FIFO 的 RXSNP storage |
| 输出 | `sys_cpu_chi_rxsnp_wptr` | RXSNP FIFO write pointer |
| 输入 | `cpu_sys_chi_rxsnp_rptr` | CPU half 返回的 RXSNP read pointer |

SYS RXSNP 参数宏在 [verilog/perseus_cb_params.sv:573](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:573) 到 [verilog/perseus_cb_params.sv:582](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:582)：

- `PAYLD_T = chi_cb_rxsnp_flit_t`
- `INPUT_WIDTH = RXSNP_CPU_FLIT_WIDTH`
- `OUTPUT_WIDTH = RXSNP_CPU_FLIT_WIDTH`
- `DEPTH = RXSNP_FIFO_DEPTH`
- `SKID_DEPTH = RXSNP_SKID_DEPTH`
- `CPU_DOMAIN = 0`
- `SYS_CHI = 1`
- `DOUBLE_PUMPED = 0`

关键点：`SYS_CHI = 1`，所以 `perseus_cb_chi_channel_async_tx` 会选择 `perseus_cb_async_sys_chi_in`，而不是 CPU input adapter。

### 3.2 CPU half 的 RXSNP read side

CPU half async bridge 分支从 [verilog/perseus_cb_cpu_chi.sv:313](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:313) 开始。

RXSNP read side 实例是 `u_rxsnp_rx`，见 [verilog/perseus_cb_cpu_chi.sv:509](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:509) 到 [verilog/perseus_cb_cpu_chi.sv:532](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:532)。

关键连接：

| 方向 | 信号 | 含义 |
| --- | --- | --- |
| 输入 | `sys_cpu_chi_rxsnp_fifo_data` | SYS half 写好的 FIFO storage |
| 输入 | `sys_cpu_chi_rxsnp_wptr` | SYS half write pointer |
| 输出 | `cpu_sys_chi_rxsnp_rptr` | CPU half read pointer，返回 SYS half |
| 输入 | `cpu_rxsnplcrdv` | CPU endpoint 给 bridge 的 RXSNP credit |
| 输出 | `cb_rxsnpflitpend` | bridge 给 CPU endpoint 的 snoop pending |
| 输出 | `cb_rxsnpflitv_int` | output adapter 原始 flit valid |
| 输出 | `cb_rxsnpflit` | bridge 给 CPU endpoint 的 snoop payload |

CPU RXSNP RX 参数宏在 [verilog/perseus_cb_params.sv:456](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:456) 到 [verilog/perseus_cb_params.sv:467](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:467)：

- `OPCODE_T = chi_snp_opcode_t`
- `INPUT_WIDTH = RXSNP_CPU_FLIT_WIDTH`
- `OUTPUT_WIDTH = RXSNP_CPU_FLIT_WIDTH`
- `MAX_CREDITS = RXSNP_CPU_MAX_CREDITS`
- `CPU_DOMAIN = 1`
- `SYS_CHI = 0`
- `DOUBLE_PUMPED = 0`

最终 CPU wrapper 还会把 `cb_rxsnpflitv_int` 和 `cb_mbistreq` 相与，生成真正对外的 `cb_rxsnpflitv`，见 [verilog/perseus_cb_cpu_chi.sv:300](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:300)。

## 4. RXSNP payload typedef

`chi_rxsnp_flit_t` 定义在 [verilog/perseus_cb_chi_pkg.sv:425](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:425) 到 [verilog/perseus_cb_chi_pkg.sv:438](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:438)，包含：

- `mpam`
- `tracetag`
- `rettosrc`
- `cf_donotgotosd`
- `ns`
- `addr`
- `opcode`
- `cf_fwdtxnid`
- `fwdnid`
- `txnid`
- `srcid`
- `qos`

CB 侧 typedef 是 `chi_cb_rxsnp_flit_t`，见 [verilog/perseus_cb_chi_pkg.sv:500](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:500) 到 [verilog/perseus_cb_chi_pkg.sv:503](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:503)：

```systemverilog
typedef struct packed {
  logic [3:0]       pbha;
  chi_rxsnp_flit_t  std_flit;
} chi_cb_rxsnp_flit_t;
```

internal typedef 是 `chi_cb_int_rxsnp_flit_t`，见 [verilog/perseus_cb_chi_pkg.sv:529](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:529) 到 [verilog/perseus_cb_chi_pkg.sv:532](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:532)：

```systemverilog
typedef struct packed {
  logic [3:0]       pbha;
  chi_rxsnp_flit_t  int_flit;
} chi_cb_int_rxsnp_flit_t;
```

和 TXDAT 类似，`std_flit` 和 `int_flit` 字段名不同，但结构同宽。因此 `sys_cpu_chi_rxsnp_fifo_data` 用 `RXSNP_INT_FLIT_WIDTH` 命名，而 channel async wrapper 参数用 `RXSNP_CPU_FLIT_WIDTH`，实际结构是对应的。

## 5. 主数据/control flow

### 5.1 SYS CHI input 转 FIFO write 语义

`u_rxsnp_tx` 是 `perseus_cb_chi_channel_async_tx`。因为参数 `SYS_CHI = 1`，它在 [verilog/perseus_cb_chi_channel_async_tx.sv:81](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:81) 到 [verilog/perseus_cb_chi_channel_async_tx.sv:105](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:105) 选择 `perseus_cb_async_sys_chi_in`。

SYS input adapter 先区分 ordinary flit 和 link flit：

```systemverilog
linkflit_ctl  = (SYS_CHI == 1) ? linkflit : 1'b0
linkflit_qual = flitv & linkflit_ctl
flitv_qual    = flitv & ~linkflit_ctl
```

源码在 [verilog/perseus_cb_async_sys_chi_in.sv:76](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:76) 到 [verilog/perseus_cb_async_sys_chi_in.sv:81](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:81)。

普通 snoop flit 走 `flitv_qual`，link flit 不作为普通 FIFO payload 写入。

### 5.2 RXSNP 为什么会用 `perseus_cb_skid_fifo`

`perseus_cb_async_sys_chi_in` 实例化 `perseus_cb_skid_fifo`，见 [verilog/perseus_cb_async_sys_chi_in.sv:84](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:84) 到 [verilog/perseus_cb_async_sys_chi_in.sv:100](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:100)。

RXSNP input adapter 的 skid 控制：

```systemverilog
skid_fifo_push      = flitv_qual & (fifo_full | ~skid_fifo_empty)
skid_fifo_spec_push = flitpend_q & (fifo_full | ~skid_fifo_empty) & ~skid_fifo_full
skid_fifo_pop       = ~fifo_full & ~skid_fifo_empty
skid_fifo_bypass    = flitv_qual & ~fifo_full & skid_fifo_empty
```

源码在 [verilog/perseus_cb_async_sys_chi_in.sv:102](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:102) 到 [verilog/perseus_cb_async_sys_chi_in.sv:108](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:108)。

这表示：

- FIFO 有空间且 skid empty：当前 `sys_rxsnpflit` 可以直接 bypass 到 `async_tx`。
- FIFO full 或 skid 已经有旧 flit：新来的 snoop flit 进入 skid。
- FIFO 从 full 变为可写且 skid 非空：先 pop skid 里的旧 snoop。
- `flitpend_q` 可以触发 `spec_push`，提前把数据写进 skid storage，但有效队列推进仍由真实 `flitv_qual` 控制。

这就是 CHI 07 的 `spec_push/push/pop` 在真实 channel 中的用途。

### 5.3 SYS input adapter 输出到 async_tx

SYS input adapter 生成：

```systemverilog
valid      = flitv_qual | ~skid_fifo_empty
spec_valid = flitpend_q | ~skid_fifo_empty
payload    = skid_fifo_empty ? flit : skid_data_q
```

源码在 [verilog/perseus_cb_async_sys_chi_in.sv:156](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:156) 到 [verilog/perseus_cb_async_sys_chi_in.sv:163](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:163)。

因为 RXSNP 的 `DOUBLE_PUMPED = 0`，这里只用 lane0；`perseus_cb_chi_channel_async_tx` 会把 lane1 tie off，见 [verilog/perseus_cb_chi_channel_async_tx.sv:173](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:173) 到 [verilog/perseus_cb_chi_channel_async_tx.sv:180](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:180)。

### 5.4 async_tx 写 RXSNP FIFO

`u_rxsnp_tx` 把 `valid/spec_valid/payload` 接给 `perseus_cb_async_tx`，连接在 [verilog/perseus_cb_chi_channel_async_tx.sv:135](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:135) 到 [verilog/perseus_cb_chi_channel_async_tx.sv:155](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:155)。

`perseus_cb_async_tx` 写入 `fifo_q`，推进 `wptr_q/wptr_1hot_q`，并同步 CPU side 返回的 `rptr` 来判断 full。关键逻辑见：

- `spec_fifo_alloc`：[verilog/perseus_cb_async_tx.sv:72](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:72)
- `wptr_q` 更新：[verilog/perseus_cb_async_tx.sv:74](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:74) 到 [verilog/perseus_cb_async_tx.sv:80](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:80)
- FIFO storage 写入：[verilog/perseus_cb_async_tx.sv:131](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:131) 到 [verilog/perseus_cb_async_tx.sv:135](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:135)
- `fifo_full_int`：[verilog/perseus_cb_async_tx.sv:159](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:159) 到 [verilog/perseus_cb_async_tx.sv:162](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:162)

### 5.5 CPU async_rx 读 FIFO 并输出给 CPU

CPU half 的 `u_rxsnp_rx` 先用 `perseus_cb_async_rx` 读取 FIFO，连接在 [verilog/perseus_cb_chi_channel_async_rx.sv:67](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:67) 到 [verilog/perseus_cb_chi_channel_async_rx.sv:88](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:88)。

然后对 lane0 实例化 `perseus_cb_async_chi_out`，连接在 [verilog/perseus_cb_chi_channel_async_rx.sv:90](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:90) 到 [verilog/perseus_cb_chi_channel_async_rx.sv:109](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:109)。

对 CPU RXSNP 来说：

- `lcrdv` 输入是 `cpu_rxsnplcrdv`，见 [verilog/perseus_cb_cpu_chi.sv:520](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:520)。
- `linkactive_deactivate` 被固定为 0，见 [verilog/perseus_cb_cpu_chi.sv:527](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:527)。
- 输出 valid 先是 `cb_rxsnpflitv_int`，再被 `cb_mbistreq` gate 成 `cb_rxsnpflitv`，见 [verilog/perseus_cb_cpu_chi.sv:300](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:300)。

所以 CPU endpoint 不给 `cpu_rxsnplcrdv` 时，bridge 可以保持 `flitpend`，但不能真正 pop FIFO 并输出新的 valid flit。

## 6. 关键寄存器和状态

SYS input/skid side：

- `u_rxsnp_tx.flitpend_q`
- `u_rxsnp_tx.g_sys.g_sys_chi_in_block[0].u_chi_in.flitv_qual`
- `u_rxsnp_tx.g_sys.g_sys_chi_in_block[0].u_chi_in.linkflit_qual`
- `u_rxsnp_tx.g_sys.g_sys_chi_in_block[0].u_chi_in.skid_fifo_empty`
- `u_rxsnp_tx.g_sys.g_sys_chi_in_block[0].u_chi_in.skid_fifo_full`
- `u_rxsnp_tx.g_sys.g_sys_chi_in_block[0].u_chi_in.skid_fifo_push`
- `u_rxsnp_tx.g_sys.g_sys_chi_in_block[0].u_chi_in.skid_fifo_spec_push`
- `u_rxsnp_tx.g_sys.g_sys_chi_in_block[0].u_chi_in.skid_fifo_pop`
- `u_rxsnp_tx.g_sys.g_sys_chi_in_block[0].u_chi_in.skid_data_q`
- `u_rxsnp_tx.g_sys.g_sys_chi_in_block[0].u_chi_in.credit_count_q`

CDC FIFO write side：

- `u_rxsnp_tx.u_tx.fifo_q`
- `u_rxsnp_tx.u_tx.wptr_q`
- `u_rxsnp_tx.u_tx.wptr_1hot_q`
- `u_rxsnp_tx.u_tx.rptr_sync_q`
- `u_rxsnp_tx.u_tx.fifo_full_int`

CPU read/output side：

- `u_rxsnp_rx.u_rx.wptr_sync_q`
- `u_rxsnp_rx.u_rx.rptr_q`
- `u_rxsnp_rx.u_rx.rptr_1hot_q`
- `u_rxsnp_rx.u_rx.rptr_advance`
- `u_rxsnp_rx.u_rx.pend`
- `u_rxsnp_rx.g_chi_out_block[0].u_chi_out.ready`
- `u_rxsnp_rx.g_chi_out_block[0].u_chi_out.credit_count_q`
- `u_rxsnp_rx.g_chi_out_block[0].u_chi_out.flitv_q`

## 7. 为什么这样写

RXSNP 方向和 TXREQ/TXDAT 相反，但仍然复用同一套 async channel wrapper：

```text
SYS side:
  chi_channel_async_tx
  async_sys_chi_in
  async_tx

CPU side:
  chi_channel_async_rx
  async_rx
  async_chi_out
```

这样做的原因是：

- SYS input 需要处理 link flit 和 speculative credit，所以使用 `async_sys_chi_in`。
- SYS input 可能遇到 async FIFO full，需要本地 skid FIFO 吸收 flit。
- CPU side output 仍然是标准 CHI `flitpend/flitv/flit/lcrdv` 语义。
- CDC pointer 和 CHI credit 被分开实现，debug 时可以分别定位问题。

## 8. 好处和代价

好处：

- SYS snoop request 可以安全跨到 CPU clock domain。
- SYS input side 有 skid buffer，可以吸收 async FIFO backpressure。
- `cb_rxsnpspeclcrdv` 能支持 speculative credit 行为。
- CPU side 只在 `cpu_rxsnplcrdv` 允许时输出 snoop flit。

代价：

- 两端都有 credit，容易把 `cb_rxsnplcrdv` 和 `cpu_rxsnplcrdv` 混淆。
- `flitpend_q/spec_valid/skid_fifo_spec_push` 使 pending、spec capture、real valid 分成多个时刻。
- link flit 不进入普通 payload，debug 时要同时看 `linkflit_qual` 和 `flitv_qual`。
- RXSNP FIFO depth 使用独立参数 `RXSNP_FIFO_DEPTH`，不能简单按 TXREQ/TXDAT 的 depth 直觉推。

## 9. `ASYNC_BRIDGE == 0` 时的区别

本课主线是 `ASYNC_BRIDGE == 1`。

如果 `ASYNC_BRIDGE == 0`：

- SYS half 直接把 `sys_rxsnp*` 转接到 `sys_cpu_chi_rxsnp*`，并把 `cpu_sys_chi_rxsnplcrdv/speclcrdv` 返回给 SYS endpoint，见 [verilog/perseus_cb_sys_chi.sv:596](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:596) 到 [verilog/perseus_cb_sys_chi.sv:601](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:601)。
- SYS half 的 async FIFO `sys_cpu_chi_rxsnp_wptr/fifo_data` 被 tie off，见 [verilog/perseus_cb_sys_chi.sv:642](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:642) 到 [verilog/perseus_cb_sys_chi.sv:643](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:643)。
- CPU half 使用 `perseus_cb_sync_chi u_rxsnp`，见 [verilog/perseus_cb_cpu_chi.sv:737](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:737) 到 [verilog/perseus_cb_cpu_chi.sv:762](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:762)。

所以 sync bridge 模式下不经过 `perseus_cb_async_sys_chi_in`、`perseus_cb_skid_fifo`、`async_tx/rx` 这一套 CDC 路径。

## 10. 最终硬件行为

当 SYS 发出一个 RXSNP：

1. SYS endpoint 拉高 `sys_rxsnpflitpend`。
2. SYS input adapter 根据 `linkactive_run`、credit count、skid 和 FIFO full 返回 `cb_rxsnplcrdv/cb_rxsnpspeclcrdv`。
3. SYS endpoint 拉高 `sys_rxsnpflitv` 并给出 `sys_rxsnpflit`。
4. 如果是 ordinary flit，`flitv_qual=1`；如果是 link flit，`linkflit_qual=1`，不作为普通 payload 写 FIFO。
5. ordinary flit 通过 bypass 或 skid FIFO 进入 `perseus_cb_async_tx`。
6. `async_tx` 写入 `sys_cpu_chi_rxsnp_fifo_data`，推进 `sys_cpu_chi_rxsnp_wptr`。
7. CPU side 同步看到新的 `wptr`，`async_rx` 认为 RXSNP FIFO 有 entry。
8. CPU endpoint 给 `cpu_rxsnplcrdv` 后，CPU side output adapter pop FIFO。
9. bridge 输出 `cb_rxsnpflitpend/cb_rxsnpflitv/cb_rxsnpflit`。
10. CPU side 推进 `cpu_sys_chi_rxsnp_rptr`，SYS side 同步回读指针后释放 FIFO 空间。

## 11. 建议观察的 waveform/debug 信号

SYS endpoint/input：

- `sys_rxsnpflitpend`
- `sys_rxsnpflitv`
- `sys_rxsnpflit`
- `sys_rxsnplinkflit`
- `cb_rxsnplcrdv`
- `cb_rxsnpspeclcrdv`

SYS input adapter/skid：

- `u_rxsnp_tx.flitpend_q`
- `u_rxsnp_tx.valid`
- `u_rxsnp_tx.spec_valid`
- `u_rxsnp_tx.payload`
- `u_rxsnp_tx.fifo_full`
- `u_rxsnp_tx.g_sys.g_sys_chi_in_block[0].u_chi_in.flitv_qual`
- `u_rxsnp_tx.g_sys.g_sys_chi_in_block[0].u_chi_in.linkflit_qual`
- `u_rxsnp_tx.g_sys.g_sys_chi_in_block[0].u_chi_in.skid_fifo_push`
- `u_rxsnp_tx.g_sys.g_sys_chi_in_block[0].u_chi_in.skid_fifo_spec_push`
- `u_rxsnp_tx.g_sys.g_sys_chi_in_block[0].u_chi_in.skid_fifo_pop`
- `u_rxsnp_tx.g_sys.g_sys_chi_in_block[0].u_chi_in.skid_fifo_bypass`
- `u_rxsnp_tx.g_sys.g_sys_chi_in_block[0].u_chi_in.skid_fifo_empty`
- `u_rxsnp_tx.g_sys.g_sys_chi_in_block[0].u_chi_in.skid_fifo_full`

async FIFO：

- `sys_cpu_chi_rxsnp_fifo_data`
- `sys_cpu_chi_rxsnp_wptr`
- `cpu_sys_chi_rxsnp_rptr`
- `u_rxsnp_tx.u_tx.wptr_q`
- `u_rxsnp_tx.u_tx.rptr_sync_q`
- `u_rxsnp_rx.u_rx.wptr_sync_q`
- `u_rxsnp_rx.u_rx.rptr_q`
- `u_rxsnp_rx.u_rx.fifo_valid`
- `u_rxsnp_rx.u_rx.pend`

CPU output：

- `cpu_rxsnplcrdv`
- `u_rxsnp_rx.g_chi_out_block[0].u_chi_out.ready`
- `u_rxsnp_rx.g_chi_out_block[0].u_chi_out.credit_count_q`
- `u_rxsnp_rx.g_chi_out_block[0].u_chi_out.flitv_q`
- `cb_rxsnpflitpend`
- `cb_rxsnpflitv_int`
- `cb_rxsnpflitv`
- `cb_rxsnpflit`
- `cb_mbistreq`

低功耗相关：

- `rxsnp_in_qactive`
- `rxsnp_tx_qactive`
- `rxsnp_rx_qactive`
- `rxsnp_out_qactive`
- `rxsnp_input_empty`
- `rxsnp_fifo_empty`
- `rxsnp_rx_pend`
- `rxsnp_any_link_credits`

## 12. 自检问题

1. RXSNP 为什么是 `SYS -> CPU`，而不是 `CPU -> SYS`？
2. `cb_rxsnplcrdv` 和 `cpu_rxsnplcrdv` 分别是谁给谁的 credit？
3. RXSNP 为什么使用 `perseus_cb_async_sys_chi_in`？
4. `flitv_qual` 和 `linkflit_qual` 分别表示什么？
5. 什么情况下 RXSNP flit 会进入 `perseus_cb_skid_fifo`？
6. `skid_fifo_spec_push` 和 `skid_fifo_push` 在 RXSNP path 中分别代表什么？
7. 如果 `sys_cpu_chi_rxsnp_wptr` 变化了，但 CPU 侧没有 `cb_rxsnpflitv`，你会先查哪些信号？
8. 如果 SYS endpoint 一直拿不到 `cb_rxsnplcrdv`，你会先查 skid、FIFO full 还是 CPU side `rptr`？
9. `cb_mbistreq` 对 RXSNP output valid 有什么影响？
10. `ASYNC_BRIDGE == 0` 时，RXSNP 是否还经过 `perseus_cb_skid_fifo`？

下一课建议走 `RXRSP/RXDAT SYS -> CPU`。它们和 RXSNP 同方向，但 RXRSP/RXDAT 有 replicated channel、double-pumped 和 data response 的额外复杂度。
