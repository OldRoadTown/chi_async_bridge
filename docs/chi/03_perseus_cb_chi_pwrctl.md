# CHI 03 - perseus_cb_async_cpu_pwrctl / async_sys_pwrctl / sync_chi_pwrctl

本篇重点学习 CHI/async bridge 的上层 power controller：

- `verilog/perseus_cb_async_cpu_pwrctl.sv`
- `verilog/perseus_cb_async_sys_pwrctl.sv`
- `verilog/perseus_cb_sync_chi_pwrctl.sv`

结论：这几个模块不是 FIFO 数据通路，也不是前面第 09 篇的 FIFO pointer reset FSM。它们是更上层的 power/clock 汇总器：把 CHI channel wrapper 产生的 `in_qactive/tx_qactive/rx_qactive/out_qactive`、FIFO reset 活动、CPU/SYS 两侧 Q-channel、clock Q-channel、`txsactive`、SYS coherency handshake 和 CHI linkactive 状态汇总起来，决定本侧是否还 active、是否可以接受 clock stop/powerdown，以及是否需要向对侧转发 powerdown 请求。

## 1. 模块定位

源码位置：

- `perseus_cb_async_cpu_pwrctl` module 声明：[verilog/perseus_cb_async_cpu_pwrctl.sv:23](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:23)
- `perseus_cb_async_sys_pwrctl` module 声明：[verilog/perseus_cb_async_sys_pwrctl.sv:24](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:24)
- `perseus_cb_sync_chi_pwrctl` module 声明：[verilog/perseus_cb_sync_chi_pwrctl.sv:22](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sync_chi_pwrctl.sv:22)
- SYS clock FSM enum `sclk_fsm_t` 定义：[verilog/perseus_cb_pkg.sv:66](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:66)
- async pwrctl 参数宏：[verilog/perseus_cb_params.sv:265](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:265) 和 [verilog/perseus_cb_params.sv:269](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:269)

典型实例：

- CPU CHI async bridge 实例化 `async_cpu_pwrctl`：[verilog/perseus_cb_cpu_chi.sv:315](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:315)
- SYS CHI async bridge 实例化 `async_sys_pwrctl`：[verilog/perseus_cb_sys_chi.sv:244](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:244)
- CPU CHI sync branch 实例化 `sync_chi_pwrctl`：[verilog/perseus_cb_cpu_chi.sv:910](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:910)
- AXI-stream/ATB 也复用 async pwrctl，例如 CPU ATB：[verilog/perseus_cb_cpu_atb.sv:148](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_atb.sv:148)，SYS ATB：[verilog/perseus_cb_sys_atb.sv:191](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_atb.sv:191)

和前几篇的层次关系：

```text
CHI channel wrappers
  in_qactive / tx_qactive / rx_qactive / out_qactive
  input_empty / tx_fifo_empty / rx_pend
        |
        v
async_cpu_pwrctl / async_sys_pwrctl
  clock Q-channel
  CPU/SYS power Q-channel
  txsactive / wakeup / sysco
  linkdeactivation_req for SYS CHI
        |
        v
async_tx_pwrdn / async_rx_pwrdn
  FIFO drain
  pointer reset handshake
  final powerdown_qacceptn/qdeny
```

注意：`async_*_pwrctl` 和 `async_tx/rx_pwrdn` 是并列协作关系。pwrctl 决定“什么时候向 FIFO powerdown FSM 发请求、什么时候还 active、什么时候 clock 可以停”；`async_tx_pwrdn/rx_pwrdn` 决定“FIFO 是否 drain、指针是否安全复位、能否真正 accept powerdown”。

## 2. 它解决什么问题

第 10 篇的 CHI channel wrapper 能告诉上层：

- 输入适配器是否有东西：`in_qactive`
- TX FIFO 是否还有东西：`tx_qactive`
- RX FIFO 是否还有 pending：`rx_qactive`
- 输出适配器是否还在发 flit：`out_qactive`
- FIFO pointer reset 是否正在进行：`block_fifo_tx_qactive/block_fifo_rx_qactive`
- linkactive 是否已经 stop：`linkactive_stop`

但这些信号还不能直接接到 SoC 的 Q-channel。原因是 Q-channel 有多组：

- CPU 侧 powerdown Q-channel：`cpu_powerdown_qreqn/qacceptn/qdeny/qactive`
- SYS 侧 powerdown Q-channel：`sys_powerdown_qreqn/qacceptn/qdeny/qactive`
- 本地 clock Q-channel：`clk_qreqn/qacceptn/qdeny/qactive`
- CPU->SYS 之间转发的 powerdown 请求：`cpu_sys_powerdown_qreqn`
- SYS->CPU 之间返回的 accept/deny/active：`sys_cpu_powerdown_qacceptn/qdeny/qactive`
- FIFO powerdown FSM 的内部 Q-channel：`powerdown_qreqn/qacceptn/qdeny`

这些 controller 的职责就是把这些 Q-channel 串起来，保证：

1. 有任何通道活动时，powerdown/clock stop 不会被错误 accept。
2. CPU 侧请求 SYS 侧 powerdown 时，SYS 侧能先处理 linkactive 和 FIFO powerdown。
3. SYS clock stop 时，如果 CHI linkactive 还没 stop，要先发 `linkdeactivation_req`。
4. reset/powerdown handshake 本身进行中时，相关 clock 不能被关掉。
5. `txsactive`、`cpu_wakeup`、`sysco` 这类系统级活动信号跟 CHI FIFO 活动保持一致。

## 3. 总体结构

异步 CHI bridge 下有两个 pwrctl：

```text
CPU clock domain                                  SYS clock domain
----------------                                  ----------------
async_cpu_pwrctl                                  async_sys_pwrctl
  CPU power Q-channel                               SYS/CHI clock Q-channel
  CPU clock Q-channel                               SYS-side link deactivate FSM
  local qactive aggregation                         SYS-side qactive aggregation
  cpu_sys_powerdown_qreqn ----------------------->  powerdown_qreqn to tx_pwrdn
  sys_powerdown_qacceptn <------------------------  sys_cpu_powerdown_qacceptn
  sys_powerdown_qdeny    <------------------------  sys_cpu_powerdown_qdeny
  sys_powerdown_qactive  <------------------------  sys_cpu_powerdown_qactive
  cpu_sys_txsactive     ------------------------->  cb_txsactive/sysco logic
```

同步 CHI branch 没有 CPU/SYS 异步拆分，所以使用简化的 `sync_chi_pwrctl`：

```text
same clock domain
---------------
sync_chi_pwrctl
  merge cpu powerdown and clk qreqn
  forward internal powerdown_qreqn
  split accept/deny back to cpu or clock Q-channel
  aggregate tx/rx qactive
```

## 4. CPU 侧 async pwrctl

`perseus_cb_async_cpu_pwrctl` 的接口在 [verilog/perseus_cb_async_cpu_pwrctl.sv:26](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:26) 到 [verilog/perseus_cb_async_cpu_pwrctl.sv:81](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:81)。

它有三组关键职责。

第一，转接 powerdown Q-channel：

```text
cpu_sys_powerdown_qreqn = sys_powerdown_qreqn
powerdown_qreqn         = cpu_powerdown_qreqn
cpu_powerdown_qacceptn  = powerdown_qacceptn
cpu_powerdown_qdeny     = powerdown_qdeny
```

代码位置：[verilog/perseus_cb_async_cpu_pwrctl.sv:122](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:122) 到 [verilog/perseus_cb_async_cpu_pwrctl.sv:126](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:126)。

含义：

- CPU 自己的 powerdown 请求直接送给本地 FIFO powerdown FSM，即 `async_tx_pwrdn` 的 `powerdown_qreqn`。
- SYS powerdown 请求通过 `cpu_sys_powerdown_qreqn` 转发到 SYS 侧。
- SYS 侧返回的 `sys_cpu_powerdown_qacceptn/qdeny/qactive` 先同步回 CPU 域，再作为 `sys_powerdown_qacceptn/qdeny/qactive` 输出，见 [verilog/perseus_cb_async_cpu_pwrctl.sv:103](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:103) 到 [verilog/perseus_cb_async_cpu_pwrctl.sv:119](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:119)。

第二，处理 CPU 侧 clock Q-channel：

`async_cpu_pwrctl` 用通用 `perseus_cb_qch_slave` 管 `clk_qreqn/qacceptn/qdeny`，实例在 [verilog/perseus_cb_async_cpu_pwrctl.sv:130](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:130)。它把 `nxt_clk_qactive` 作为当前 activity，把 `block_interface_cg` 输出给下游 channel wrapper，让 clock stop 过程中阻止接口继续活动。

第三，汇总 qactive 和 txsactive：

```text
tx_qactive_all  = |tx_qactive & ~block_fifo_tx_qactive
rx_qactive_all  = |rx_qactive & ~block_fifo_rx_qactive
in_qactive_all  = |in_qactive | cpu_txsactive
out_qactive_all = |out_qactive
```

代码位置：[verilog/perseus_cb_async_cpu_pwrctl.sv:150](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:150) 到 [verilog/perseus_cb_async_cpu_pwrctl.sv:153](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:153)。

这里 `block_fifo_tx_qactive/block_fifo_rx_qactive` 是第 09 篇 powerdown pointer reset handshake 的活动标志。pwrctl 在计算普通 FIFO activity 时把它们屏蔽掉，是为了避免“正在 reset 指针”被重复当成普通 FIFO 数据活动；reset 活动会通过 powerdown Q-channel handshake 自己保持 clock。

CPU->SYS 活动：

```text
nxt_cpu_sys_txsactive =
    in_qactive_all
  | tx_qactive_all
  | idle_syscoh_handshake
```

代码位置：[verilog/perseus_cb_async_cpu_pwrctl.sv:156](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:156) 到 [verilog/perseus_cb_async_cpu_pwrctl.sv:165](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:165)。

含义：CPU 侧如果正在向 SYS 方向发 CHI flit，或者 idle/syscoh 还有握手，就要告诉 SYS 侧 CPU->SYS 方向仍 active。

CPU->SYS clock active：

```text
nxt_cpu_sys_clk_qactive =
    nxt_cpu_sys_txsactive
  | idle_sysclk_req
  | cpu_etmenabled
```

代码位置：[verilog/perseus_cb_async_cpu_pwrctl.sv:171](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:171)。

本地 power/clock active：

```text
nxt_cpu_powerdown_qactive =
    tx_qactive_all
  | rx_qactive_all
  | in_qactive_all
  | out_qactive_all

nxt_clk_qactive =
    nxt_cpu_powerdown_qactive
  | misc_qactive
```

代码位置：[verilog/perseus_cb_async_cpu_pwrctl.sv:184](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:184) 到 [verilog/perseus_cb_async_cpu_pwrctl.sv:207](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:207)。

最后，`clk_chi_wptr` 的 gated clock 由：

```text
pwrdn_qactive =
    cpu power Q-channel in progress
  | sys power Q-channel in progress

wptr_rcg_en =
    cpu_sys_txsactive
  | pwrdn_qactive
  | force_rcg_enable
```

代码位置：[verilog/perseus_cb_async_cpu_pwrctl.sv:212](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:212) 到 [verilog/perseus_cb_async_cpu_pwrctl.sv:221](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:221)。

这个 clock 会被部分 RX wrapper 用作 `clk_chi_wptr`，避免写指针同步/相关逻辑在 powerdown handshake 期间被关掉。

## 5. SYS 侧 async pwrctl

`perseus_cb_async_sys_pwrctl` 的接口在 [verilog/perseus_cb_async_sys_pwrctl.sv:30](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:30) 到 [verilog/perseus_cb_async_sys_pwrctl.sv:80](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:80)。

SYS 侧比 CPU 侧复杂，因为它要处理 SYS clock Q-channel，并且在 `SYS_CHI=1` 时要先让 CHI linkactive 停下来。

输入同步：

- `cpu_sys_powerdown_qreqn` 同步到 SYS 域成为 `cpu_sys_powerdown_qreqn_sync`，见 [verilog/perseus_cb_async_sys_pwrctl.sv:118](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:118)。
- `clk_qreqn` 同步到 SYS 域成为 `clk_qreqn_sync`，见 [verilog/perseus_cb_async_sys_pwrctl.sv:127](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:127)。

SYS 侧 powerdown 请求转给 FIFO powerdown FSM：

```text
powerdown_qreqn_en = ~block_interface_cg

if powerdown_qreqn_en:
  powerdown_qreqn <= cpu_sys_powerdown_qreqn_sync
```

代码位置：[verilog/perseus_cb_async_sys_pwrctl.sv:307](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:307) 到 [verilog/perseus_cb_async_sys_pwrctl.sv:314](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:314)。

这个 gating 很重要：当 SYS clock Q-channel 已经进入 block interface 状态时，不再更新 `powerdown_qreqn`，避免 clock stop 和 powerdown 请求互相踩状态。

返回给 CPU 侧：

```text
sys_cpu_powerdown_qacceptn = powerdown_qacceptn
sys_cpu_powerdown_qdeny    = powerdown_qdeny
sys_cpu_powerdown_qactive  = powerdown_qactive
```

代码位置：[verilog/perseus_cb_async_sys_pwrctl.sv:317](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:317) 到 [verilog/perseus_cb_async_sys_pwrctl.sv:319](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:319)。

## 6. SYS clock FSM 和 link deactivate

`sclk_fsm_t` 有四个状态：

| 状态 | 含义 |
|---|---|
| `SCLK_STOPPED` | clock Q-channel 已 accept stop，interface 被 block |
| `SCLK_RUN` | 正常运行 |
| `SCLK_DEAC` | CHI linkactive deactivate 中，等待 `linkactive_stop` |
| `SCLK_DENY` | 当前有 activity，拒绝这次 clock stop |

定义位置：[verilog/perseus_cb_pkg.sv:66](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:66)。

SYS CHI 专用 FSM 在 [verilog/perseus_cb_async_sys_pwrctl.sv:136](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:136) 到 [verilog/perseus_cb_async_sys_pwrctl.sv:202](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:202)。

核心转移：

```text
SCLK_RUN:
  on clk_qreqn_sync low:
    if next_clk_qactive:
      -> SCLK_DENY, clk_qdeny = 1
    else if linkactive_stop:
      -> SCLK_STOPPED, clk_qacceptn = 0
    else:
      -> SCLK_DEAC, clk_qacceptn remains 1 until link stops

SCLK_DEAC:
  if next_clk_qactive:
    -> SCLK_DENY
  else if linkactive_stop:
    -> SCLK_STOPPED
  else:
    stay SCLK_DEAC

SCLK_STOPPED:
  when clk_qreqn_sync returns high:
    -> SCLK_RUN

SCLK_DENY:
  when clk_qreqn_sync returns high:
    -> SCLK_RUN
```

两个关键输出：

```text
block_interface_cg   = (clk_state == SCLK_STOPPED)
linkdeactivation_req = (clk_state == SCLK_DEAC)
```

代码位置：[verilog/perseus_cb_async_sys_pwrctl.sv:200](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:200) 到 [verilog/perseus_cb_async_sys_pwrctl.sv:236](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:236)。

这和第 09 篇的 `async_tx_pwrdn` 连起来：

- `linkdeactivation_req` 进入 `async_tx_pwrdn`。
- `async_tx_pwrdn` 拉低/调整 `txlinkactivereq/rxlinkactiveack`，并输出 `linkactive_stop`。
- SYS clock FSM 等 `linkactive_stop=1` 后才 accept clock stop。

非 CHI 复用场景，例如 SYS ATB，`SYS_CHI=0`，SYS pwrctl 不用这个专用 FSM，而是实例化通用 `perseus_cb_qch_slave`，见 [verilog/perseus_cb_async_sys_pwrctl.sv:205](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:205) 到 [verilog/perseus_cb_async_sys_pwrctl.sv:220](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:220)。

## 7. SYS 侧 qactive 汇总

SYS 侧和 CPU 侧一样先聚合 channel activity：

```text
tx_qactive_all  = |tx_qactive & ~block_fifo_tx_qactive
rx_qactive_all  = |rx_qactive & ~block_fifo_rx_qactive
in_qactive_all  = |in_qactive
out_qactive_all = |out_qactive

next_powerdown_qactive =
    tx_qactive_all
  | rx_qactive_all
  | in_qactive_all
  | out_qactive_all
```

代码位置：[verilog/perseus_cb_async_sys_pwrctl.sv:241](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:241) 到 [verilog/perseus_cb_async_sys_pwrctl.sv:258](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:258)。

clock qactive 还要加上 powerdown handshake 和外部 clock-active 来源：

```text
pwrdn_qch_in_progress =
    cpu_sys_powerdown_qreqn_sync ^ powerdown_qacceptn
  | powerdown_qdeny

next_clk_qactive =
    next_powerdown_qactive
  | misc_qactive
  | pwrdn_qch_in_progress

clk_qactive =
    clust_clk_qactive
  | cpu_sys_clk_qactive
  | registered next_clk_qactive
```

代码位置：[verilog/perseus_cb_async_sys_pwrctl.sv:262](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:262) 到 [verilog/perseus_cb_async_sys_pwrctl.sv:288](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:288)。

SYS 侧还产生 CPU wakeup：

```text
next_cpu_wakeup = tx_qactive_all | in_qactive_all
```

代码位置：[verilog/perseus_cb_async_sys_pwrctl.sv:292](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:292) 到 [verilog/perseus_cb_async_sys_pwrctl.sv:300](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:300)。

含义：SYS 侧如果有要送向 CPU 的 CHI traffic，就要唤醒 CPU 侧，而不是只在本地 SYS 域处理。

## 8. SYS `txsactive` 和 sysco

`SYS_CHI=1` 时，SYS pwrctl 还处理 `cb_txsactive` 和 sysco 相关信号：

```text
next_cb_txsactive =
    rx_qactive_all
  | out_qactive_all
  | cpu_sys_txsactive_sync
```

代码位置：[verilog/perseus_cb_async_sys_pwrctl.sv:327](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:327) 到 [verilog/perseus_cb_async_sys_pwrctl.sv:344](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:344)。

这里的方向要看 SYS 视角：

- `rx_qactive_all/out_qactive_all` 表示 SYS 正在从 CPU->SYS FIFO 读出或向 CB 输出。
- `cpu_sys_txsactive_sync` 表示 CPU 侧还有 CPU->SYS 方向 activity。
- 任一为 1，CB 侧都应该看到 `cb_txsactive`。

`cb_syscoreq` 和 `sys_cpu_syscoack`：

- 当 `next_cb_txsactive` 为 1 时，`cb_syscoreq` 锁存 `cpm_syscoreq`，见 [verilog/perseus_cb_async_sys_pwrctl.sv:346](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:346)。
- `sys_cpu_syscoack` 跟随 `sys_syscoack`，见 [verilog/perseus_cb_async_sys_pwrctl.sv:353](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:353)。

这部分把 CHI bridge 的低功耗活动和系统 coherency handshake 接起来。它不是 FIFO 功能本身，但影响 CPU complex idle/powerdown 是否能继续。

## 9. `force_rcg_enable`

SYS 侧 pwrctl 在 reset 后把 `force_rcg_enable` 拉高一个阶段：

```text
if reset:
  force_rcg_enable <= 1
else:
  force_rcg_enable <= 0
```

代码位置：[verilog/perseus_cb_async_sys_pwrctl.sv:373](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:373) 到 [verilog/perseus_cb_async_sys_pwrctl.sv:377](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:377)。

本地 gated clock `clk_p` 的 enable 是：

```text
rcg_en =
    clk_qch_in_progress
  | pwrdn_qch_in_progress
  | force_rcg_enable
```

代码位置：[verilog/perseus_cb_async_sys_pwrctl.sv:383](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:383) 到 [verilog/perseus_cb_async_sys_pwrctl.sv:388](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:388)。

这保证 Q-channel handshake 或 powerdown handshake 进行时，SYS pwrctl 自己的状态机 clock 不会被关掉。

## 10. sync CHI pwrctl

当 `ASYNC_BRIDGE==0` 时，CPU CHI 文件中使用 `perseus_cb_sync_chi_pwrctl`，实例位置：[verilog/perseus_cb_cpu_chi.sv:910](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:910)。

它的逻辑更直接：

```text
nxt_clk_qch_req = (~clk_qreqn | clk_qch_req) & cpu_powerdown_qreqn
powerdown_qreqn = cpu_powerdown_qreqn & clk_qreqn
```

代码位置：[verilog/perseus_cb_sync_chi_pwrctl.sv:76](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sync_chi_pwrctl.sv:76) 到 [verilog/perseus_cb_sync_chi_pwrctl.sv:86](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sync_chi_pwrctl.sv:86)。

含义：

- 如果 clock Q-channel 正在请求 stop，`clk_qch_req` 记录这是 clock stop 流程。
- 内部 `powerdown_qreqn` 只有在 CPU powerdown request 和 clock request 都允许时才发给下层。

accept/deny 拆分：

```text
cpu_powerdown_qacceptn = powerdown_qacceptn | clk_qch_req
cpu_powerdown_qdeny    = powerdown_qdeny & ~clk_qch_req

clk_qacceptn = powerdown_qacceptn | ~clk_qch_req
clk_qdeny    = powerdown_qdeny & clk_qch_req
```

代码位置：[verilog/perseus_cb_sync_chi_pwrctl.sv:88](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sync_chi_pwrctl.sv:88) 到 [verilog/perseus_cb_sync_chi_pwrctl.sv:92](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sync_chi_pwrctl.sv:92)。

这段逻辑的核心是：同一个下层 `powerdown_qacceptn/qdeny`，根据当前请求来源分配给 CPU powerdown Q-channel 或 clock Q-channel。

qactive 和 txsactive：

```text
nxt_cpu_powerdown_qactive = |tx_qactive | |rx_qactive
clk_qactive = cpu_powerdown_qactive

nxt_cb_txsactive =
    |tx_qactive
  | idle_syscoh_handshake
  | cpu_txsactive
```

代码位置：[verilog/perseus_cb_sync_chi_pwrctl.sv:103](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sync_chi_pwrctl.sv:103) 到 [verilog/perseus_cb_sync_chi_pwrctl.sv:129](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sync_chi_pwrctl.sv:129)。

同步分支没有异步 CPU/SYS 两侧拆分，也没有 SYS `SCLK_DEAC` linkactive FSM，所以它更像一个 Q-channel mux/demux 加 qactive 汇总器。

## 11. 为什么这样写

这个设计把低功耗控制拆成三层：

1. CHI channel wrapper 产生局部活动事实：`in_qactive/tx_qactive/rx_qactive/out_qactive`。
2. pwrctl 汇总活动事实，处理 SoC 级 Q-channel、clock gating、txsactive/wakeup/sysco。
3. `async_tx_pwrdn/rx_pwrdn` 执行真正 FIFO drain 和 pointer reset handshake。

这样拆分的收益：

- FIFO kernel 不需要知道 SoC Q-channel。
- CHI channel wrapper 不需要知道 CPU/SYS power protocol。
- CPU/SYS 两侧可以独立处理本地 clock gating，同时用同步器跨域转发 powerdown。
- CHI 的 linkactive stop 被放在 SYS clock stop FSM 里，避免 clock 被关掉时 link 还没停。
- 同一套 async pwrctl 可复用到 AXI-stream/ATB，只在 `SYS_CHI=1` 时启用 CHI 专用退链逻辑。

代价：

- 同名 Q-channel 很多，必须区分 CPU local、SYS local、cross-domain 和 FIFO-internal 四层。
- `qactive` 信号有普通 traffic 活动和 reset/power handshake 活动之分。
- SYS 侧 `block_interface_cg` 会冻结 `powerdown_qreqn` 更新，调试时要同时看 clock Q-channel 和 powerdown Q-channel。
- sync branch 和 async branch 的逻辑不同，不能用同一套波形预期硬套。

## 12. 最终硬件行为

CPU async pwrctl 最终行为：

```text
CPU local CHI activity -> cpu_powerdown_qactive / clk_qactive
CPU->SYS outgoing activity -> cpu_sys_txsactive
CPU->SYS clock need -> cpu_sys_clk_qactive
SYS powerdown request -> cpu_sys_powerdown_qreqn across to SYS
SYS powerdown response <- sync back from SYS
CPU powerdown request -> local FIFO powerdown FSM
```

SYS async pwrctl 最终行为：

```text
CPU forwarded powerdown request -> SYS local FIFO powerdown FSM
SYS channel activity -> sys_cpu_powerdown_qactive / clk_qactive
SYS clock stop request:
  if activity: deny
  else if CHI link already stop: accept
  else assert linkdeactivation_req and wait linkactive_stop
SYS->CPU traffic -> cpu_wakeup
SYS/CPU txsactive/sysco -> cb_txsactive/cb_syscoreq/sys_cpu_syscoack
```

sync CHI pwrctl 最终行为：

```text
same-clock CPU and clock Q-channel requests
  merge into one internal powerdown_qreqn
  route accept/deny back to the requester
  qactive from tx/rx channel activity
  cb_txsactive from tx activity, idle syscoh, cpu_txsactive
```

## 13. 建议波形观察信号

CPU async pwrctl：

- `cpu_powerdown_qreqn`
- `cpu_powerdown_qacceptn`
- `cpu_powerdown_qdeny`
- `cpu_powerdown_qactive`
- `sys_powerdown_qreqn`
- `sys_powerdown_qacceptn`
- `sys_powerdown_qdeny`
- `sys_powerdown_qactive`
- `cpu_sys_powerdown_qreqn`
- `sys_cpu_powerdown_qacceptn`
- `sys_cpu_powerdown_qdeny`
- `sys_cpu_powerdown_qactive`
- `powerdown_qreqn`
- `powerdown_qacceptn`
- `powerdown_qdeny`
- `clk_qreqn`
- `clk_qacceptn`
- `clk_qdeny`
- `clk_qactive`
- `block_interface_cg`
- `in_qactive/tx_qactive/rx_qactive/out_qactive`
- `block_fifo_tx_qactive`
- `block_fifo_rx_qactive`
- `cpu_sys_txsactive`
- `cpu_sys_clk_qactive`
- `clk_chi_wptr`

SYS async pwrctl：

- `cpu_sys_powerdown_qreqn`
- `cpu_sys_powerdown_qreqn_sync`
- `powerdown_qreqn`
- `powerdown_qacceptn`
- `powerdown_qdeny`
- `sys_cpu_powerdown_qacceptn`
- `sys_cpu_powerdown_qdeny`
- `sys_cpu_powerdown_qactive`
- `clk_qreqn`
- `clk_qreqn_sync`
- `clk_state`
- `clk_qacceptn`
- `clk_qdeny`
- `clk_qactive`
- `block_interface_cg`
- `linkdeactivation_req`
- `linkactive_stop`
- `in_qactive/tx_qactive/rx_qactive/out_qactive`
- `pwrdn_qch_in_progress`
- `clk_qch_in_progress`
- `cpu_wakeup`
- `cb_txsactive`
- `cpu_sys_txsactive_sync`
- `cb_syscoreq`
- `sys_cpu_syscoack`
- `force_rcg_enable`
- `clk_p`

sync CHI pwrctl：

- `clk_qch_req`
- `cpu_powerdown_qreqn`
- `clk_qreqn`
- `powerdown_qreqn`
- `powerdown_qacceptn`
- `powerdown_qdeny`
- `cpu_powerdown_qacceptn`
- `cpu_powerdown_qdeny`
- `clk_qacceptn`
- `clk_qdeny`
- `tx_qactive`
- `rx_qactive`
- `cb_txsactive`

一个 SYS CHI clock stop 正常 accept 的期望：

```text
clk_qreqn_sync:       1 -> 0
next_clk_qactive:     0
linkactive_stop:      0 initially
clk_state:            SCLK_RUN -> SCLK_DEAC
linkdeactivation_req: 1
linkactive_stop:      1 after async_tx_pwrdn/linkactive handshakes
clk_state:            SCLK_DEAC -> SCLK_STOPPED
clk_qacceptn:         1 -> 0
block_interface_cg:   1 in STOPPED
```

一个 SYS CHI clock stop deny 的期望：

```text
clk_qreqn_sync:    1 -> 0
next_clk_qactive:  1
clk_state:         SCLK_RUN -> SCLK_DENY
clk_qdeny:         1
clk_qacceptn:      1
return to RUN when clk_qreqn_sync returns 1
```

一个 CPU->SYS powerdown 转发的期望：

```text
CPU domain:
  sys_powerdown_qreqn low
  cpu_sys_powerdown_qreqn low

SYS domain after sync:
  cpu_sys_powerdown_qreqn_sync low
  if block_interface_cg == 0:
    powerdown_qreqn low
  async_tx_pwrdn/rx_pwrdn perform drain/reset
  powerdown_qacceptn low or powerdown_qdeny high
  sys_cpu_powerdown_qacceptn/qdeny return to CPU
```

## 14. 自检问题

1. `async_cpu_pwrctl` 里的 `powerdown_qreqn` 和 `cpu_sys_powerdown_qreqn` 分别发给谁？
2. 为什么 `tx_qactive_all/rx_qactive_all` 要屏蔽 `block_fifo_tx_qactive/block_fifo_rx_qactive`？
3. `cpu_sys_txsactive` 为什么包含 `idle_syscoh_handshake`？
4. SYS 侧为什么在 `block_interface_cg=1` 时不更新 `powerdown_qreqn`？
5. `SCLK_DEAC` 和第 09 篇 `async_tx_pwrdn` 的 `linkdeactivation_req/linkactive_stop` 怎样配合？
6. `next_clk_qactive` 为什么要包含 `pwrdn_qch_in_progress`？
7. `cpu_wakeup` 为什么只由 SYS 侧 `tx_qactive_all/in_qactive_all` 产生，而不是所有 qactive 都产生？
8. sync branch 的 `clk_qch_req` 解决了什么 accept/deny 路由问题？
9. 如果 SYS clock stop 被 deny，应优先检查哪些 `*_qactive_all` 和 `misc_qactive` 信号？
10. 如果 CPU 发起 SYS powerdown 后没有返回 accept/deny，应优先检查 `cpu_sys_powerdown_qreqn_sync`、`block_interface_cg` 还是 `powerdown_qacceptn/qdeny`？

## 15. 下一步建议

到这里，CHI async CDC 的数据、powerdown 和 pwrctl 三层已经连起来了。下一步建议进入更高层的 AXI-stream 控制路径或 ATB trace 路径：

- `verilog/perseus_cb_cpu_axistream.sv`
- `verilog/perseus_cb_axi_channel_async_tx.sv`
- `verilog/perseus_cb_axi_channel_async_rx.sv`

也可以继续往 power 方向看 `perseus_cb_cpu_cmpx.sv` 与 `perseus_cb_cpu_idle_ctl.sv` 如何消费 `tx_drain_ready`、`chi_linkactive_stop`、`idle_linkdeactivation_req`。
