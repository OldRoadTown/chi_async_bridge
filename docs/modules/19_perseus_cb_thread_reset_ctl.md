# 19 - perseus_cb_thread_reset_ctl

本篇学习 `verilog/perseus_cb_thread_reset_ctl.sv`。

结论：`perseus_cb_thread_reset_ctl` 是 `perseus_cb_cpu_idle_ctl` 下的 per-thread reset/timer-reset 执行器。它只处理一个 thread：收到来自 power controller 的 `pwc_thread_reset_req` 或来自 warm reset/RMR 路径的 `rmr_thread_reset_req` 后，按固定顺序控制 `timer_reset_reqn`、`thread_nwarmrst`、`thread_reset_ack` 和 `thread_pwrdwn_status`。

它不是 CPU complex 低功耗仲裁器，也不决定 core 进入 WFI/WFE/OFF/EMU；这些由 `perseus_cb_cpu_idle_ctl` 决定。本模块只保证单个 thread 的 reset 序列足够有序：进入 reset 时先处理 timer reset，再拉低 thread warm reset；退出 reset 时先给外层 sample config 窗口，再释放 timer reset，最后释放 thread warm reset。

## 1. 模块定位

源码位置：

- module 声明：[verilog/perseus_cb_thread_reset_ctl.sv:23](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:23)
- 参数和端口：[verilog/perseus_cb_thread_reset_ctl.sv:24](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:24)
- FSM 状态定义：[verilog/perseus_cb_thread_reset_ctl.sv:45](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:45)
- 主组合 FSM：[verilog/perseus_cb_thread_reset_ctl.sv:73](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:73)
- 状态寄存器：[verilog/perseus_cb_thread_reset_ctl.sv:140](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:140)
- reset counter：[verilog/perseus_cb_thread_reset_ctl.sv:160](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:160)

它在 `perseus_cb_cpu_idle_ctl` 的双线程路径中实例化：

- thread0：`u_thread_reset_ctl_0`，位置 [verilog/perseus_cb_cpu_idle_ctl.sv:764](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:764)
- thread1：`u_thread_reset_ctl_1`，位置 [verilog/perseus_cb_cpu_idle_ctl.sv:782](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:782)

层次关系：

```text
perseus_cb_cpu_cmpx
  |
  +-- perseus_cb_cpu_idle_ctl
        |
        +-- u_thread_reset_ctl_0: perseus_cb_thread_reset_ctl
        +-- u_thread_reset_ctl_1: perseus_cb_thread_reset_ctl
```

注意：`NUM_THREADS==1` 时，`cpu_idle_ctl` 不实例化这个模块，而是走 stub 逻辑，见 [verilog/perseus_cb_cpu_idle_ctl.sv:804](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:804)。

## 2. 解决什么问题

双线程 core 中，某个 thread 可能需要单独进入 powerdown 或 warm reset。这个过程不能只拉低 `thread_nwarmrst`，因为还有 timer reset 需要配合，而且上层需要知道：

- reset 请求是否已经完成：`thread_reset_ack`
- timer reset 请求是否已发出：`timer_reset_reqn`
- thread warm reset 是否仍 asserted：`thread_nwarmrst`
- 这次 reset 是否属于 power-controller powerdown：`thread_pwrdwn_status`
- 退出 reset 前是否需要 sample config：`sample_config_req`

本模块把这些动作串成一个确定顺序：

```text
RUN
  -> assert timer reset request
  -> wait timer reset ack asserted
  -> assert thread warm reset
  -> wait reset counter
  -> hold reset complete/ack
  -> when request drops and sample-config bus is idle
  -> request sample config
  -> deassert timer reset request
  -> wait timer reset ack deasserted
  -> deassert thread warm reset
  -> back to RUN
```

所以它解决的是 per-thread reset sequencing，不是 idle state arbitration。

## 3. 参数

参数位置：[verilog/perseus_cb_thread_reset_ctl.sv:24](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:24)

| 参数 | 默认值 | 含义 |
|---|---:|---|
| `THREAD_RESET_CNTR_WIDTH` | 3 | thread warm reset assertion 后保持 reset 的计数器宽度 |

`cpu_idle_ctl` 实例化时使用 `.THREAD_RESET_CNTR_WIDTH(3)`，见 [verilog/perseus_cb_cpu_idle_ctl.sv:765](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:765) 和 [verilog/perseus_cb_cpu_idle_ctl.sv:783](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:783)。

计数器逻辑：

- `reset_counter_load = (thread_reset_fsm == TIMER_RST_ASSERT) & ~timer_reset_ackn`，见 [verilog/perseus_cb_thread_reset_ctl.sv:160](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:160)。
- load 时计数器写全 1，否则递减，见 [verilog/perseus_cb_thread_reset_ctl.sv:162](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:162)。
- `thread_reset_counter_done = ~(|reset_cntr)`，见 [verilog/perseus_cb_thread_reset_ctl.sv:173](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:173)。

这表示 timer reset ack 拉低后，thread warm reset 至少保持一个由参数决定的固定周期窗口。

## 4. 端口含义

端口位置：[verilog/perseus_cb_thread_reset_ctl.sv:27](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:27)

| 信号 | 方向 | 含义 |
|---|---|---|
| `clk` | input | thread reset FSM 时钟 |
| `reset_n` | input | active-low reset |
| `rmr_thread_reset_req` | input | warm reset/RMR 路径请求 thread reset |
| `pwc_thread_reset_req` | input | power controller 路径请求 thread powerdown/reset |
| `timer_reset_ackn` | input | SYS/timer 侧返回的 active-low timer reset ack |
| `sample_config_idle` | input | sample config 通道是否空闲 |
| `thread_reset_ack` | output reg | 本次 thread reset 请求已经完成 |
| `timer_reset_reqn` | output reg | active-low timer reset request |
| `thread_nwarmrst` | output reg | active-low thread warm reset |
| `thread_pwrdwn_status` | output reg | thread 是否处于 powerdown status |
| `thread_reset_done` | output wire | 退出 reset 完成的单点条件 |
| `sample_config_req` | output wire | 请求外层进行 sample config |

两个输入请求被 OR 成内部 `thread_reset_req`：

```text
thread_reset_req = rmr_thread_reset_req | pwc_thread_reset_req
```

对应代码见 [verilog/perseus_cb_thread_reset_ctl.sv:69](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:69)。

区别在于 `thread_pwrdwn_status` 只看 `pwc_thread_reset_req`。在 `TIMER_RST_ASSERT` 接收到 timer ack 后，下一状态会把 `thread_pwrdwn_status` 更新为 `pwc_thread_reset_req`，见 [verilog/perseus_cb_thread_reset_ctl.sv:89](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:89)。所以：

- `pwc_thread_reset_req=1`：这是 powerdown reset，`thread_pwrdwn_status` 会置 1。
- 只有 `rmr_thread_reset_req=1`：这是 warm reset/RMR reset，不表示 powerdown status。

## 5. FSM 状态

状态定义在 [verilog/perseus_cb_thread_reset_ctl.sv:45](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:45)。

| 状态 | 含义 |
|---|---|
| `THREAD_RST_DEASSERT` | thread reset 和 timer reset 都已释放，thread 处于 run/reset-deasserted 状态 |
| `TIMER_RST_ASSERT` | 拉低 `timer_reset_reqn`，等待 timer 侧 ack 拉低 |
| `THREAD_RST_ASSERT` | 拉低 `thread_nwarmrst`，保持 reset counter |
| `THREAD_RST_COMPLETE` | thread reset 已完成并保持 asserted，等待请求撤回和 sample config 空闲 |
| `THREAD_SAMPLE_CONFIG` | 向外层发 `sample_config_req` |
| `TIMER_RST_DEASSERT` | 释放 `timer_reset_reqn`，等待 timer 侧 ack 拉高，然后释放 thread reset |

这个 FSM 的名字容易混淆：`THREAD_RST_COMPLETE` 不是“thread 已经回 run”，而是“thread reset assertion 流程已经完成，`thread_reset_ack=1`，但 reset 仍保持 asserted”。真正回到 run 是从 `TIMER_RST_DEASSERT` 进入 `THREAD_RST_DEASSERT` 后，`thread_nwarmrst` 才拉回 1。

## 6. Reset 初始状态

状态寄存器 reset 逻辑见 [verilog/perseus_cb_thread_reset_ctl.sv:140](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:140)。

reset 后：

```text
thread_reset_fsm   = THREAD_RST_COMPLETE
timer_reset_reqn   = 0
thread_nwarmrst    = 0
thread_reset_ack   = 1
thread_pwrdwn_status = 1
```

含义是：模块复位后，默认 thread 仍处于 reset/powerdown 语义，timer reset request 仍 asserted，thread warm reset 仍 asserted，并且对上层报告 reset 已完成。

只有后续 `thread_reset_req` 撤回且 `sample_config_idle=1`，FSM 才会经过 `THREAD_SAMPLE_CONFIG`、`TIMER_RST_DEASSERT`，最终进入 `THREAD_RST_DEASSERT`，让 thread 真正 run。

## 7. 进入 reset / powerdown 流程

### 7.1 从 RUN 收到请求

稳定 run 状态是 `THREAD_RST_DEASSERT`。对应逻辑见 [verilog/perseus_cb_thread_reset_ctl.sv:76](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:76)。

当 `thread_reset_req=1` 时，FSM 进入 `TIMER_RST_ASSERT`，并产生：

```text
timer_reset_reqn = 0
thread_nwarmrst  = 1
thread_reset_ack = 0
```

这一步先请求 timer reset，但还没有拉低 thread warm reset。

### 7.2 等 timer reset ack asserted

`TIMER_RST_ASSERT` 逻辑见 [verilog/perseus_cb_thread_reset_ctl.sv:84](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:84)。

FSM 等待：

```text
timer_reset_ackn == 0
```

也就是 timer 侧确认 reset request。满足后进入 `THREAD_RST_ASSERT`，并产生：

```text
timer_reset_reqn      = 0
thread_nwarmrst       = 0
thread_reset_ack      = 0
thread_pwrdwn_status  = pwc_thread_reset_req
```

这一步才真正 assert thread warm reset。这样写的意义是：thread 被 reset 前，timer reset handshake 已经进入 asserted 状态。

### 7.3 保持 thread warm reset

`THREAD_RST_ASSERT` 逻辑见 [verilog/perseus_cb_thread_reset_ctl.sv:92](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:92)。

FSM 等待：

```text
thread_reset_counter_done == 1
```

counter 由 `reset_cntr` 产生，见 [verilog/perseus_cb_thread_reset_ctl.sv:167](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:167)。counter 到 0 后，FSM 进入 `THREAD_RST_COMPLETE`，并把 `thread_reset_ack` 置 1。

硬件意义：thread warm reset 拉低后必须保持足够周期，不能同 cycle 立刻宣告完成。

## 8. 保持 reset complete

`THREAD_RST_COMPLETE` 逻辑见 [verilog/perseus_cb_thread_reset_ctl.sv:100](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:100)。

这个状态保持：

```text
timer_reset_reqn = 0
thread_nwarmrst  = 0
thread_reset_ack = 1
```

FSM 只有在下面两个条件同时满足时才继续退出 reset：

```text
~thread_reset_req & sample_config_idle
```

这意味着上层必须先撤回 `pwc_thread_reset_req/rmr_thread_reset_req`，并且 sample config 通道空闲，thread 才能开始恢复。

为什么需要等待 sample config idle：

- 两个 thread 可能都要恢复。
- `sample_config_req` 是外层可见的配置采样窗口。
- 如果当前已有 thread 正在 sample config，不应该让另一个 thread 同时打断。

在 `cpu_idle_ctl` 中，`sample_config_idle = ~(|sample_config_req[1:0])`，见 [verilog/perseus_cb_cpu_idle_ctl.sv:800](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:800)。

## 9. 退出 reset / powerup 流程

### 9.1 发 sample config request

`sample_config_req = (thread_reset_fsm == THREAD_SAMPLE_CONFIG)`，见 [verilog/perseus_cb_thread_reset_ctl.sv:71](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:71)。

`THREAD_SAMPLE_CONFIG` 逻辑见 [verilog/perseus_cb_thread_reset_ctl.sv:108](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:108)。这个状态会进入 `TIMER_RST_DEASSERT`，并把：

```text
timer_reset_reqn = 1
thread_nwarmrst  = 0
thread_reset_ack = 1
```

注意，这一步先释放 timer reset request，但 thread warm reset 仍保持 asserted。

### 9.2 等 timer reset ack deasserted

`TIMER_RST_DEASSERT` 逻辑见 [verilog/perseus_cb_thread_reset_ctl.sv:117](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:117)。

FSM 等待：

```text
timer_reset_ackn == 1
```

满足后进入 `THREAD_RST_DEASSERT`，并把：

```text
timer_reset_reqn      = 1
thread_nwarmrst       = 1
thread_reset_ack      = 0
thread_pwrdwn_status  = 0
```

这才表示 thread reset 真正释放，powerdown status 清零，thread 回到 run。

`thread_reset_done = (thread_reset_fsm == TIMER_RST_DEASSERT) & timer_reset_ackn`，见 [verilog/perseus_cb_thread_reset_ctl.sv:155](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:155)。它是 `cpu_idle_ctl` 用来产生 `powerup_wfxwake` 的条件之一，见 [verilog/perseus_cb_cpu_idle_ctl.sv:746](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:746)。

## 10. 与 cpu_idle_ctl 的连接

### 10.1 PWC thread reset request

`pwc_thread_reset_req` 由 `cpu_idle_ctl` 根据目标 thread mask 和当前 thread mask 产生。

set 条件：

```text
idle_pch_req
& (idle_fsm == IDLE_FSM_PWRDN_THREAD or IDLE_FSM_THREAD_MGMT)
& ~idle_pstate[4:3]
& cur_pstate[4:3]
```

对应代码见 [verilog/perseus_cb_cpu_idle_ctl.sv:714](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:714)。

含义：目标 pstate 中某个 thread 要关闭，而当前 pstate 中该 thread 还开着，就 set 对应 `pwc_thread_reset_req`。

clear 条件：

```text
idle_pch_req
& (idle_fsm == IDLE_FSM_PWRUP_THREAD or IDLE_FSM_THREAD_MGMT)
& idle_pstate[4:3]
& ~cur_pstate[4:3]
```

对应代码见 [verilog/perseus_cb_cpu_idle_ctl.sv:717](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:717)。

含义：目标 pstate 中某个 thread 要打开，而当前 pstate 中该 thread 还关着，就 clear 对应 `pwc_thread_reset_req`，触发本模块退出 reset。

debug recovery 会强制 set `pwc_thread_reset_req`，见 [verilog/perseus_cb_cpu_idle_ctl.sv:721](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:721)。

### 10.2 RMR thread reset request

`rmr_thread_reset_req` 来自 CPU warm reset request：

```text
set_rmr_thread_reset_req =
  cpu_warmrstreq & cpu_wfireq_rs & ~cb_wfiack
```

对应代码见 [verilog/perseus_cb_cpu_idle_ctl.sv:736](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:736)。

它保持到 `thread_reset_ack`：

```text
nxt_rmr_thread_reset_req =
  (set_rmr_thread_reset_req | rmr_thread_reset_req) & ~thread_reset_ack
```

对应代码见 [verilog/perseus_cb_cpu_idle_ctl.sv:737](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:737)。

这说明 RMR/warm reset 请求是一次 reset sequence：请求触发后一直保持，直到 `thread_reset_ctl` 返回 ack。

### 10.3 Timer reset ack CDC

`sys_cpu_timer_reset_ackn` 来自 SYS side，需要同步到 CPU side：

- thread0 sync：`u_cdc_sys_cpu_timer_reset_ackn_sync_0`，见 [verilog/perseus_cb_cpu_idle_ctl.sv:748](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:748)
- thread1 sync：`u_cdc_sys_cpu_timer_reset_ackn_sync_1`，见 [verilog/perseus_cb_cpu_idle_ctl.sv:756](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:756)

同步后的 `sys_cpu_timer_reset_ackn_sync` 接到本模块 `timer_reset_ackn`，见 [verilog/perseus_cb_cpu_idle_ctl.sv:771](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:771) 和 [verilog/perseus_cb_cpu_idle_ctl.sv:789](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:789)。

所以本模块内部虽然没有 CDC 同步器，但它的 `timer_reset_ackn` 输入已经在父模块中同步过。

### 10.4 thread ready / done

`cpu_idle_ctl` 用 `thread_ready` 判断目标 thread mask 是否已经达到：

```text
thread_ready =
  ( idle_pstate[4:3] & ~pwc_thread_reset_req & ~thread_reset_ack)
| (~idle_pstate[4:3] &  pwc_thread_reset_req &  thread_reset_ack)
```

对应代码见 [verilog/perseus_cb_cpu_idle_ctl.sv:730](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:730)。

含义：

- 如果目标 thread 要 run，则要求 `pwc_thread_reset_req=0`，且 reset ack 已经清掉。
- 如果目标 thread 要 off/powerdown，则要求 `pwc_thread_reset_req=1`，且 reset ack 已经置位。

`thread_mgmt_done = &thread_ready`，见 [verilog/perseus_cb_cpu_idle_ctl.sv:733](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:733)。这就是 `cpu_idle_ctl` 主 FSM 能否继续进入 flush/powerdown 或 complete 的关键条件。

## 11. 为什么这样设计

### 11.1 Timer reset 先于 thread warm reset

进入 reset 时，本模块先拉低 `timer_reset_reqn`，等 `timer_reset_ackn` 拉低后才拉低 `thread_nwarmrst`。这样 timer/reset 侧先进入可 reset 状态，再让 thread 进入 warm reset，避免 thread reset 与 timer reset handshake 乱序。

退出 reset 时顺序相反：先释放 timer reset request，等 `timer_reset_ackn` 拉高，最后释放 thread warm reset。这样 thread 从 reset 出来时，timer reset handshake 已经回到 deasserted 状态。

### 11.2 `thread_reset_ack` 表示 reset assertion 完成，不表示 thread 已 run

`thread_reset_ack=1` 在 `THREAD_RST_COMPLETE` 中保持，表示 reset request 已经完成。但此时 `thread_nwarmrst=0`，thread 仍在 reset 中。

这点很重要。父模块 `cpu_idle_ctl` 用 `thread_reset_ack` 判断 powerdown/off 方向已经完成；而 powerup/run 方向要等 request clear、sample config、timer reset deassert，最后 `thread_reset_ack` 清掉。

### 11.3 `thread_pwrdwn_status` 区分 PWC 和 RMR

`thread_reset_req` 是 `rmr | pwc`，但 `thread_pwrdwn_status` 只在 PWC 请求时置位。这样系统可以区分：

- warm reset/RMR：thread 被 reset，但不代表 powerdown status。
- power controller request：thread 被 reset 并进入 powerdown status。

### 11.4 `sample_config_req` 给恢复路径一个配置采样窗口

从 reset complete 回 run 之前，FSM 先进入 `THREAD_SAMPLE_CONFIG`。父模块用 `sample_config_idle` 避免多个 thread 的 sample config 互相冲突。这保证 thread 释放 reset 前，有一个明确的配置采样阶段。

## 12. 收益和取舍

收益：

- thread reset、timer reset、sample config 顺序固定，行为容易验证。
- PWC 和 RMR 共用一套 reset sequence，减少重复逻辑。
- `thread_pwrdwn_status` 精确区分 powerdown reset 和 warm reset。
- `thread_reset_ack/thread_reset_done` 给父 FSM 提供明确的同步点。
- counter 保证 thread warm reset assertion 有最小保持时间。

取舍：

- FSM 名字和输出语义容易误读，尤其是 `THREAD_RST_COMPLETE` 不等于 thread 已 run。
- active-low 信号多，读波形时必须明确 `timer_reset_reqn/thread_nwarmrst/timer_reset_ackn` 的极性。
- `sample_config_idle` 来自父模块跨两个 thread 的汇总，本模块本身不知道另一个 thread 的状态。
- `THREAD_RESET_CNTR_WIDTH` 只给出保持时间窗口，具体时间是否满足物理 reset 要求依赖配置。

## 13. 最终硬件行为

综合后，本模块产生一个 3-bit FSM、一个 reset counter 和若干状态寄存器：

- reset 后 thread 默认处于 reset/powerdown complete 状态。
- 当 `pwc_thread_reset_req` 或 `rmr_thread_reset_req` 置位，FSM 先 assert timer reset request。
- timer ack asserted 后，FSM assert thread warm reset。
- reset counter 到 0 后，`thread_reset_ack` 置位。
- request 撤回且 sample config idle 后，FSM 发出 `sample_config_req`。
- 随后 FSM deassert timer reset request，等待 timer ack deasserted。
- 最后 deassert thread warm reset，清 `thread_reset_ack` 和 `thread_pwrdwn_status`，thread 回到 run。

在系统行为上，`cpu_idle_ctl` 可以用它对双线程 core 的每个 thread 做独立 powerdown、warm reset、powerup 管理。

## 14. 建议波形/debug 信号

单看 `perseus_cb_thread_reset_ctl`：

```text
thread_reset_fsm
rmr_thread_reset_req
pwc_thread_reset_req
thread_reset_req
timer_reset_reqn
timer_reset_ackn
thread_nwarmrst
thread_reset_ack
thread_pwrdwn_status
thread_reset_done
sample_config_req
sample_config_idle
reset_cntr
thread_reset_counter_done
```

看 `cpu_idle_ctl` 父模块连接：

```text
idle_fsm
idle_pch_req
idle_pstate[4:3]
cur_pstate[4:3]
set_pwc_thread_reset_req
clear_pwc_thread_reset_req
pwc_thread_reset_req
set_rmr_thread_reset_req
rmr_thread_reset_req
thread_ready
thread_mgmt_done
powerup_wfxwake
sys_cpu_timer_reset_ackn
sys_cpu_timer_reset_ackn_sync
cpu_sys_timer_reset_reqn
cb_thread_nwarmrst
cb_thread_pwrdwn_status
```

调试建议：

1. 如果 thread powerdown 卡住，先看 `thread_reset_ack` 是否已置位。
2. 如果 `thread_reset_ack` 不置位，看 `timer_reset_ackn` 是否已经拉低，以及 `reset_cntr` 是否到 0。
3. 如果 thread powerup 卡住，看 `pwc_thread_reset_req` 是否已清、`sample_config_idle` 是否为 1。
4. 如果 `thread_nwarmrst` 不释放，看 `timer_reset_ackn` 是否已经拉回 1。
5. 如果 `thread_pwrdwn_status` 异常，看触发 reset 的是 `pwc_thread_reset_req` 还是 `rmr_thread_reset_req`。

## 15. 自检问题

1. `perseus_cb_thread_reset_ctl` 是谁的子模块？它处理 core 还是 thread？
2. `rmr_thread_reset_req` 和 `pwc_thread_reset_req` 都会触发 reset，但二者对 `thread_pwrdwn_status` 有什么不同？
3. 为什么进入 reset 时要先拉低 `timer_reset_reqn`，再拉低 `thread_nwarmrst`？
4. `THREAD_RST_COMPLETE` 是否表示 thread 已经回到 run？为什么？
5. `thread_reset_ack=1` 时，`thread_nwarmrst` 通常是什么值？
6. 退出 reset 时为什么要先进入 `THREAD_SAMPLE_CONFIG`？
7. `thread_reset_done` 在什么条件下置位？父模块用它做什么？
8. `sample_config_idle` 为什么要由 `cpu_idle_ctl` 汇总两个 thread 的 `sample_config_req`？
9. 如果 `timer_reset_ackn` 一直不拉低，FSM 会停在哪个状态？
10. 如果 `timer_reset_ackn` 一直不拉高，thread 会卡在退出流程的哪个状态？

下一课建议看 `perseus_cb_async_tx.sv` / `perseus_cb_async_rx.sv` 的 FIFO 指针和 CDC 基础。前面已经学到 flush、drain、CHI wrapper、powerdown 都依赖 async FIFO 是否安全 empty/full，下一步回到底层 CDC 更合适。
