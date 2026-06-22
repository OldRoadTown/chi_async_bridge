# CHI 05 - perseus_cb_async_tx_pwrdn / perseus_cb_async_rx_pwrdn foundation

本篇重点学习 `verilog/perseus_cb_async_tx_pwrdn.sv` 和 `verilog/perseus_cb_async_rx_pwrdn.sv`。

结论：这两个模块不是 FIFO 数据通路本身，而是异步 FIFO 的低功耗和指针复位控制器。`async_tx_pwrdn` 位于发起 powerdown 的一侧，负责判断 FIFO 是否已经 drain、决定 Q-channel accept/deny、发起跨域指针 reset，并在 CHI 场景下处理 linkactive deactivate；`async_rx_pwrdn` 位于对侧，负责同步 reset request、复位读指针，并用 ack 告诉发起侧“我这边已经进入 reset/阻塞状态，且写指针同步状态安全”。

## 1. 模块定位

源码位置：

- `perseus_cb_async_tx_pwrdn` module 声明：[verilog/perseus_cb_async_tx_pwrdn.sv:22](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:22)
- `perseus_cb_async_rx_pwrdn` module 声明：[verilog/perseus_cb_async_rx_pwrdn.sv:22](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx_pwrdn.sv:22)
- power FSM enum `pwr_fsm_t` 定义：[verilog/perseus_cb_pkg.sv:55](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:55)

典型实例：

- AXI-stream CPU wrapper 实例化 TX/RX powerdown 控制：[verilog/perseus_cb_cpu_axistream.sv:197](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_axistream.sv:197)
- ATB CPU wrapper 实例化 TX powerdown 控制：[verilog/perseus_cb_cpu_atb.sv:195](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_atb.sv:195)
- CPU CHI async bridge 中 `SYS_CHI=0` 的实例：[verilog/perseus_cb_cpu_chi.sv:361](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:361)
- SYS CHI async bridge 中 `SYS_CHI=1` 的实例：[verilog/perseus_cb_sys_chi.sv:288](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:288)
- CPU CHI sync-CHI 分支中 `SYNC_CHI=1` 的实例：[verilog/perseus_cb_cpu_chi.sv:867](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:867)

与上一篇 FIFO 数据通路的关系：

```text
TX clock domain                                   RX clock domain
---------------                                   ---------------
async_tx_pwrdn                                    async_rx_pwrdn
  Q-channel FSM                                      sync reset req
  drain check                                        reset rptr
  reset wptr <------ reset ack sync ---------------- hold ack
  block input -----> async_tx                        block output -----> async_rx
  CHI linkactive control, when SYS_CHI=1
```

## 2. 它解决什么问题

异步 FIFO 在正常工作时，写端和读端各自维护一组 toggle pointer：

- 写端 `wptr` 在 `async_tx` 内更新。
- 读端 `rptr` 在 `async_rx` 内更新。
- 两边通过同步后的 pointer 判断 full/empty。

powerdown 前不能简单把两个 clock domain 同时关掉，因为可能出现：

- 写端还有上游输入没写进 FIFO：`input_empty == 0`。
- FIFO storage 里还有未读 entry：`tx_fifo_empty == 0`。
- 读端还没看到最新写指针归零：`rx_wptr_sync_zero == 0`。
- 写端还没看到最新读指针归零：`tx_rptr_sync_zero == 0`。
- CHI linkactive 还在 run/deactivate 中，不能直接断链。

所以这两个 powerdown 控制器要保证一个顺序：

```text
先阻止新流量
再确认已有流量 drain
再让两侧指针都复位到 0
最后才允许 Q-channel powerdown accept
```

最终硬件行为是：如果 FIFO 不空，powerdown 请求会被 deny；如果 FIFO 已空，控制器会阻塞 FIFO input/output，跨域复位读写指针，等两侧都确认归零后拉低 `powerdown_qacceptn` 接受 powerdown。

## 3. 端口含义

`perseus_cb_async_tx_pwrdn` 的关键端口在 [verilog/perseus_cb_async_tx_pwrdn.sv:30](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:30) 到 [verilog/perseus_cb_async_tx_pwrdn.sv:60](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:60)。

| 端口 | 含义 |
|---|---|
| `powerdown_qreqn` | Q-channel request，低有效；为 0 表示请求进入 powerdown |
| `powerdown_qacceptn` | Q-channel accept，低有效；为 0 表示接受 powerdown |
| `powerdown_qdeny` | Q-channel deny，高有效；为 1 表示本次 powerdown 被拒绝 |
| `input_empty` | 各 channel 输入侧 skid/协议层是否为空 |
| `tx_fifo_empty` | 写端视角 FIFO storage 是否为空 |
| `rx_pend` | 对向 RX/CHI 输入是否还有 pending，用于 SYS CHI linkactive activate 判断 |
| `tx_rptr_sync_zero` | 写端同步到的读指针是否全 0 |
| `rx_any_link_credits` | CHI RX 方向是否还有 link credit 相关活动 |
| `block_fifo_input_pwrdn` | powerdown 期间阻止 `async_tx` 接收新写入 |
| `block_fifo_tx_qactive` | 指针 reset handshake 活跃时拉高 qactive |
| `fifo_ptr_reset_req` | 发给 RX 侧的跨域指针 reset request |
| `fifo_ptr_reset_ack` | RX 侧返回的 reset ack |
| `fifo_reset_wptr` | 写端复位 `wptr` 的 pulse/level 条件 |
| `txlinkactivereq/rxlinkactiveack` | SYS CHI linkactive 输出控制 |
| `rxlinkactivereq/txlinkactiveack` | SYS CHI linkactive 输入采样 |
| `linkactive_run/stop/deactivate` | 给 CHI channel wrapper 使用的链路状态 |

`perseus_cb_async_rx_pwrdn` 的关键端口在 [verilog/perseus_cb_async_rx_pwrdn.sv:27](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx_pwrdn.sv:27) 到 [verilog/perseus_cb_async_rx_pwrdn.sv:33](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx_pwrdn.sv:33)。

| 端口 | 含义 |
|---|---|
| `fifo_ptr_reset_req` | 从 TX powerdown FSM 跨域来的 reset request |
| `fifo_ptr_reset_ack` | RX 侧返回给 TX 侧的 reset ack |
| `fifo_reset_rptr` | 复位 `async_rx` 读指针 |
| `rx_wptr_sync_zero` | RX 侧同步到的写指针是否全 0 |
| `block_fifo_output_pwrdn` | reset/powerdown 期间阻止 `async_rx` 输出 |
| `block_fifo_rx_qactive` | reset handshake 活跃时拉高 qactive |

## 4. TX 侧 power FSM

FSM 状态来自 `pwr_fsm_t`：

| 状态 | 含义 |
|---|---|
| `PWR_FSM_POR` | reset 后等待 `powerdown_qreqn` 为高，之后进入正常运行 |
| `PWR_FSM_RUN` | 正常运行，收到 powerdown 请求时检查是否可停 |
| `PWR_FSM_DEACTIVATE` | CHI 专用，等待 linkactive 进入 stop |
| `PWR_FSM_RESET_REQ` | 向对侧发指针 reset request |
| `PWR_FSM_RESET_ACK` | 拉低 request 后等待对侧 ack 也退掉 |
| `PWR_FSM_DONE` | reset handshake 完成，准备 accept |
| `PWR_FSM_ACCEPT` | `powerdown_qacceptn=0`，等待 qreqn 回高后回 RUN |
| `PWR_FSM_DENY` | `powerdown_qdeny=1` 后等待 qreqn 回高再回 RUN |

状态转移代码在 [verilog/perseus_cb_async_tx_pwrdn.sv:201](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:201) 到 [verilog/perseus_cb_async_tx_pwrdn.sv:267](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:267)。

核心转移关系：

```text
POR
  -> RUN                         when powerdown_qreqn == 1

RUN
  -> DENY                        when powerdown_qreqn == 0 and tx_empty == 0
  -> RESET_REQ                   when powerdown_qreqn == 0 and tx_empty == 1 and SYS_CHI == 0
  -> DEACTIVATE                  when powerdown_qreqn == 0 and tx_empty == 1 and SYS_CHI == 1

DEACTIVATE
  -> RESET_REQ                   when linkactive_stop == 1

RESET_REQ
  -> RESET_ACK                   when fifo_ptr_reset_ack_sync_q == 1
                                 and tx_rptr_sync_all_zero == 1

RESET_ACK
  -> DONE                        when fifo_reset_done == 1

DONE
  -> ACCEPT                      unconditional

ACCEPT
  -> RUN                         when powerdown_qreqn == 1

DENY
  -> RUN                         when powerdown_qreqn == 1
```

`tx_empty` 的定义很严格，在 [verilog/perseus_cb_async_tx_pwrdn.sv:323](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:323)：

```text
tx_empty = &{tx_fifo_empty, input_empty}
```

也就是说，只有协议输入层和 FIFO 本体都空，才允许继续 powerdown。只看 FIFO empty 不够，因为上游 wrapper 可能还有 skid/credit 层暂存的数据。

## 5. Q-channel 行为

Q-channel 这里使用的是典型 active-low request/accept：

- `powerdown_qreqn=0`：外部请求关电/降功耗。
- `powerdown_qacceptn=0`：本模块接受 powerdown。
- `powerdown_qdeny=1`：本模块拒绝这次 powerdown。

FSM 在 `RUN` 收到 `powerdown_qreqn=0` 时，如果 `tx_empty=0`，会走 `PWR_FSM_DENY`，并在 `RUN` 组合逻辑里把 `qdeny_ns = ~tx_empty`。对应代码在 [verilog/perseus_cb_async_tx_pwrdn.sv:211](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:211) 到 [verilog/perseus_cb_async_tx_pwrdn.sv:218](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:218)。

如果 `tx_empty=1`，FSM 不会立即 accept，而是先完成指针 reset handshake。只有进入 `PWR_FSM_DONE` 时，`qacceptn_ns` 才被置 0，随后进入 `PWR_FSM_ACCEPT`。对应代码在 [verilog/perseus_cb_async_tx_pwrdn.sv:245](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:245) 到 [verilog/perseus_cb_async_tx_pwrdn.sv:259](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:259)。

这个设计的含义是：Q-channel accept 表示“不但没数据，而且两端 FIFO pointer 已经清到一致的安全状态”。

## 6. 跨域指针 reset handshake

这是本篇最重要的机制。

TX 侧发起：

- `fifo_ptr_reset_req = fifo_ptr_reset_req_q`，见 [verilog/perseus_cb_async_tx_pwrdn.sv:329](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:329)。
- `fifo_ptr_reset_ack` 先通过 `perseus_cdc_syncn_cpu/sys` 同步回 `clk_g`，见 [verilog/perseus_cb_async_tx_pwrdn.sv:332](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:332)。
- 当 `fifo_ptr_reset_req_q & fifo_ptr_reset_ack_sync_q` 同时为 1，TX 侧产生 `fifo_reset_wptr`，见 [verilog/perseus_cb_async_tx_pwrdn.sv:357](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:357)。
- 当 request 和同步后的 ack 都为 0，`fifo_reset_done=1`，见 [verilog/perseus_cb_async_tx_pwrdn.sv:354](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:354)。

RX 侧响应：

- `fifo_ptr_reset_req` 先同步到 RX clock domain，见 [verilog/perseus_cb_async_rx_pwrdn.sv:50](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx_pwrdn.sv:50)。
- `fifo_reset_rptr = fifo_ptr_reset_req_sync_q`，见 [verilog/perseus_cb_async_rx_pwrdn.sv:88](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx_pwrdn.sv:88)。
- `fifo_ptr_reset_ack` 由 `fifo_ptr_reset_ack_q` 输出，见 [verilog/perseus_cb_async_rx_pwrdn.sv:85](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx_pwrdn.sv:85)。
- ack 的保持条件在 [verilog/perseus_cb_async_rx_pwrdn.sv:79](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx_pwrdn.sv:79)。

可以把 handshake 理解成：

```text
TX clk_g domain                              RX clk domain
-------------                                -------------
RESET_REQ:
  fifo_ptr_reset_req = 1  ----sync---->      fifo_ptr_reset_req_sync_q = 1
                                             fifo_reset_rptr = 1
                                             fifo_ptr_reset_ack = 1

TX sees ack sync:
  fifo_reset_wptr = 1
  wait tx_rptr_sync_all_zero = 1
  fifo_ptr_reset_req = 0  ----sync---->      fifo_ptr_reset_req_sync_q = 0

RX keeps ack while unsafe:
                                             hold ack until rx_wptr_sync_zero all 1
                                             then fifo_ptr_reset_ack = 0

TX sees ack sync low:
  fifo_reset_done = 1
  DONE -> ACCEPT
```

RX 侧 ack 不是 request 一低就立刻低。它的公式是：

```text
fifo_ptr_reset_ack_in =
    fifo_ptr_reset_req_sync_q
  | (fifo_ptr_reset_ack_q & (fifo_ptr_reset_req_sync_q | ~all_wptr_sync_zero))
```

含义：

- request 同步过来为 1 时，ack 必须为 1。
- request 已经回 0 以后，如果 RX 侧还没看到同步后的写指针全 0，ack 继续保持。
- 只有 request 为 0 且 `all_wptr_sync_zero=1`，ack 才能释放。

这避免了一个危险窗口：TX 侧已经把写指针清零，但 RX 侧同步链路里还残留旧 `wptr`，如果此时直接进入低功耗，下一次恢复后 RX 可能误判 FIFO valid。

## 7. block 和 qactive

TX 侧：

- `block_fifo_input_pwrdn = (state_q != PWR_FSM_RUN)`，见 [verilog/perseus_cb_async_tx_pwrdn.sv:320](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:320)。
- `block_fifo_tx_qactive = fifo_ptr_reset_req_q | fifo_ptr_reset_ack_sync_q`，见 [verilog/perseus_cb_async_tx_pwrdn.sv:360](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:360)。

RX 侧：

- `block_fifo_output_pwrdn = fifo_ptr_reset_req_sync_q | fifo_ptr_reset_ack_q`，见 [verilog/perseus_cb_async_rx_pwrdn.sv:90](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx_pwrdn.sv:90)。
- `block_fifo_rx_qactive = fifo_ptr_reset_req_sync_q | fifo_ptr_reset_ack_q`，见 [verilog/perseus_cb_async_rx_pwrdn.sv:92](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx_pwrdn.sv:92)。

这里有两个设计点：

1. TX 侧只要不在 `RUN`，就阻止新输入进入 FIFO，防止 powerdown 流程中又写入新数据。
2. reset handshake 活跃时拉高 qactive，告诉上层 power controller 这里仍有低功耗事务未完成。

## 8. CHI linkactive 处理

非 CHI 通路，比如 AXI-stream 和 ATB，实例化时 `SYS_CHI=0`，linkactive 相关端口基本接常量或 unused。CPU AXI-stream 的实例就是这种用法：[verilog/perseus_cb_cpu_axistream.sv:197](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_axistream.sv:197)。

SYS CHI async bridge 使用 `SYS_CHI=1`，实例位置在 [verilog/perseus_cb_sys_chi.sv:288](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:288)。这时 `async_tx_pwrdn` 还要管理 CHI linkactive：

- `tx_link_activate` 由 `rx_pend` 触发，见 [verilog/perseus_cb_async_tx_pwrdn.sv:106](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:106)。
- `tx_link_deactivate` 在 `PWR_FSM_DEACTIVATE`、`linkdeactivation_req` 或 `force_linkdeactivation` 时为 1，见 [verilog/perseus_cb_async_tx_pwrdn.sv:315](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:315)。
- `linkactive_stop = txla_stop & rxla_stop`，见 [verilog/perseus_cb_async_tx_pwrdn.sv:193](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:193)。
- `linkactive_run = rxla_run`，见 [verilog/perseus_cb_async_tx_pwrdn.sv:191](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:191)。
- `linkactive_deactivate = txla_deactivate`，见 [verilog/perseus_cb_async_tx_pwrdn.sv:195](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:195)。

`linkactive_run` 和 `linkactive_stop` 会传给 CHI channel TX wrapper。`perseus_cb_chi_channel_async_tx` 在 `SYS_CHI=1` 时选择 `perseus_cb_async_sys_chi_in`，并把 `linkactive_run/stop` 接进去，见 [verilog/perseus_cb_chi_channel_async_tx.sv:81](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:81) 到 [verilog/perseus_cb_chi_channel_async_tx.sv:101](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:101)。

一个容易忽略的点是 `rxlinkactiveack_in`：

```text
rxlinkactiveack_in =
    (rxla_activate & ~txla_deactivate)
  | rxla_run
  | (rxla_deactivate & (txla_activate | |rx_any_link_credits))
```

代码位置：[verilog/perseus_cb_async_tx_pwrdn.sv:169](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:169)。

这表示 RX linkactive ack 在 deactivate 过程中不会粗暴撤掉。如果还有 `rx_any_link_credits`，ack 继续保持，给 CHI credit/link 层一个干净收尾窗口。

## 9. 为什么这样写

这个设计的核心原因是：异步 FIFO 的“空”不是单一时钟域里的瞬时事实，而是两个域分别观察同步 pointer 后得到的状态。

如果只在 TX 侧看到 `tx_fifo_empty=1` 就 accept powerdown，会有几个风险：

- RX 侧可能还没看到写指针归零。
- TX 侧可能还没看到读指针归零。
- reset request/ack 本身跨域，有同步延迟。
- CHI linkactive 可能还没停，credit 或 flitpend 相关状态还在收尾。

所以本设计把 powerdown 拆成三个层次：

1. 协议层 drain：`input_empty` 和 `tx_fifo_empty` 都要空。
2. 链路层停靠：`SYS_CHI=1` 时等待 `linkactive_stop`。
3. FIFO CDC 层复位：用 `fifo_ptr_reset_req/ack` 保证 `wptr/rptr` 在两侧都安全归零。

收益：

- powerdown 入口不会吞数据。
- powerdown 恢复后 FIFO pointer 从已知 0 状态开始。
- 同一套 powerdown 控制可以复用到 AXI-stream、ATB、CHI 多类通路。
- CHI 的 linkactive 和 credit 语义被整合进同一个低功耗顺序。

代价：

- powerdown accept 延迟更长，必须等待跨域同步和 pointer zero。
- 控制信号较多，调试时必须同时看 Q-channel、pointer reset、linkactive 三组信号。
- `async_tx_pwrdn` 同时承担 Q-channel FSM 和 CHI linkactive 控制，阅读时要主动分层。

## 10. 最终硬件行为

非 CHI FIFO，例如 AXI-stream/ATB：

```text
powerdown_qreqn low
  if input/FIFO not empty:
    qdeny high, wait qreqn high, return RUN
  else:
    block FIFO input
    assert fifo_ptr_reset_req
    RX resets rptr and returns ack
    TX resets wptr when ack is seen
    wait both sides observe zero/safe
    qacceptn low
```

SYS CHI async bridge：

```text
powerdown_qreqn low
  if input/FIFO not empty:
    deny
  else:
    enter DEACTIVATE
    drive/observe CHI linkactive until tx/rx both stop
    then run the same pointer reset handshake
    finally accept powerdown
```

恢复时，外部把 `powerdown_qreqn` 拉回 1，FSM 从 `ACCEPT` 或 `DENY` 回到 `RUN`，`block_fifo_input_pwrdn` 解除，FIFO 可以重新接收数据。

## 11. 建议波形观察信号

通用 powerdown/FIFO reset：

- `powerdown_qreqn`
- `powerdown_qacceptn`
- `powerdown_qdeny`
- `state_q`
- `tx_empty`
- `input_empty`
- `tx_fifo_empty`
- `block_fifo_input_pwrdn`
- `block_fifo_output_pwrdn`
- `fifo_ptr_reset_req`
- `fifo_ptr_reset_ack`
- `fifo_ptr_reset_ack_sync_q`
- `fifo_reset_wptr`
- `fifo_reset_rptr`
- `tx_rptr_sync_zero`
- `rx_wptr_sync_zero`
- `block_fifo_tx_qactive`
- `block_fifo_rx_qactive`

CHI linkactive 额外看：

- `txlinkactivereq`
- `txlinkactiveack`
- `rxlinkactivereq`
- `rxlinkactiveack`
- `txla_stop/txla_run/txla_deactivate`
- `rxla_stop/rxla_run/rxla_deactivate`
- `linkactive_run`
- `linkactive_stop`
- `linkactive_deactivate`
- `linkdeactivation_req`
- `force_linkdeactivation`
- `rx_pend`
- `rx_any_link_credits`

一个正常 accept 的期望波形：

```text
powerdown_qreqn:        1 -> 0
tx_empty:               1
state_q:                RUN -> RESET_REQ or DEACTIVATE -> RESET_REQ
block_fifo_input_pwrdn: 0 -> 1
fifo_ptr_reset_req:     0 -> 1 -> 0
fifo_ptr_reset_ack:     0 -> 1 -> 0
fifo_reset_rptr:        pulse/level with synced req
fifo_reset_wptr:        high while req and ack overlap
powerdown_qacceptn:     1 -> 0
powerdown_qdeny:        0
```

一个 deny 的期望波形：

```text
powerdown_qreqn:        1 -> 0
tx_empty:               0
state_q:                RUN -> DENY
powerdown_qdeny:        0 -> 1
powerdown_qacceptn:     1
fifo_ptr_reset_req:     0
```

## 12. 自检问题

1. 为什么 `tx_empty` 同时要求 `input_empty` 和 `tx_fifo_empty` 都为 1？
2. 为什么 `fifo_reset_wptr` 要等 `fifo_ptr_reset_req_q` 和同步后的 `fifo_ptr_reset_ack_sync_q` 同时为 1？
3. 为什么 RX 侧 ack 在 request 变 0 后，还要等 `rx_wptr_sync_zero` 全 1 才能释放？
4. `block_fifo_input_pwrdn` 为什么只要 FSM 不在 `RUN` 就拉高？
5. `SYS_CHI=1` 时为什么不能从 `RUN` 直接到 `RESET_REQ`，而要先经过 `DEACTIVATE`？
6. `rx_any_link_credits` 在 `rxlinkactiveack_in` 中解决什么收尾问题？
7. 如果波形里 `powerdown_qdeny=1`，你应该优先检查哪些 empty/qactive 信号？
8. 如果 `fifo_ptr_reset_req` 已经拉低，但 `fifo_ptr_reset_ack` 长时间不低，最可能卡在哪个 zero 条件？

## 13. 下一步建议

这篇解释的是异步 FIFO 的低功耗壳。下一步建议进入 CHI channel wrapper：

- `verilog/perseus_cb_chi_channel_async_tx.sv`
- `verilog/perseus_cb_chi_channel_async_rx.sv`
- `verilog/perseus_cb_async_sys_chi_in.sv`
- `verilog/perseus_cb_async_cpu_chi_in.sv`

重点看 `linkactive_run/stop`、CHI credit、`flitpend/flitv/linkflit` 如何和上一篇的 `async_tx/rx` FIFO kernel 连接起来。
