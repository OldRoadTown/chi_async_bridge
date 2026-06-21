# 06 - perseus_cb_cpu_cmpx

本篇学习 `verilog/perseus_cb_cpu_cmpx.sv`。

结论：`perseus_cb_cpu_cmpx` 是 CPU half 的 complex 级低功耗编排器。它接收 SYS half CPM 发来的 internal idle P-channel 请求，把多个 core 的目标 idle state 聚合成 complex 级目标状态，再按顺序关闭或打开 CHI/AXI-stream/ATB/event/timestamp 的 clock 和 power Q-channel，并把真正 per-core 的 WFI/WFE/EMU/OFF/flush 细节交给 `perseus_cb_cpu_idle_ctl`。

它不是 CHI 数据通路，不直接读写 async FIFO payload；也不是每个 core 的完整 idle FSM。它的核心价值是判断“整个 CPU bridge complex 是否已经安全到可以把某类资源停掉”，并在失败时把已经停掉的资源按正确顺序打开，再对 SYS CPM 返回 `cpu_sys_idle_paccept` 或 `cpu_sys_idle_pdeny`。

## 1. 模块定位

源码位置：

- module 声明：[verilog/perseus_cb_cpu_cmpx.sv:21](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:21)
- `perseus_cb_cpu` 中实例化为 `u_cmpx`：[verilog/perseus_cb_cpu.sv:988](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:988)
- SYS idle P-channel 接入 `u_cmpx`：[verilog/perseus_cb_cpu.sv:1051](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:1051)
- CHI link deactivate 控制接入 CHI half：[verilog/perseus_cb_cpu.sv:589](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu.sv:589)
- `cmpx_cpu_fsm_t` 定义：[verilog/perseus_cb_pkg.sv:151](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:151)
- `idle_pstate_1hot_t` 定义：[verilog/perseus_cb_pkg.sv:133](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:133)

结构位置：

```text
SYS half CPM
  sys_cpu_idle_preq/sys_cpu_idle_pstate
        |
        v
perseus_cb_cpu_cmpx
  - sync/latch SYS idle request
  - arbitrate multi-core request
  - aggregate per-core idle state into complex state
  - sequence clock Q-channel and powerdown Q-channel
  - request shared/core flush and TX drain
  - drive per-core perseus_cb_cpu_idle_ctl
        |
        v
CPU core side / CHI / AXI-stream / ATB / event / timestamp
```

和上一篇 `perseus_cb_sys_cpm` 的关系：

- `sys_cpm` 决定某个 core 应该进入 `IDLE_C_RUN/WFI/WFE/EMU/OFF/RUN_NOCHI`。
- `cpu_cmpx` 判断 CPU half 和 bridge 资源是否支持这个切换。
- `cpu_idle_ctl` 执行单 core 的 WFI/WFE ack、thread warm reset、per-core flush、WFX Q-channel。

## 2. 解决什么问题

SYS CPM 发来的 idle request 只表达“目标 core state”。但 CPU half 不能立刻 accept，原因是：

- 多个 core 可能同时请求，CPU half 需要一次只处理一个 complex 级 transition。
- WFI/WFE request 只是 core 进入低功耗的必要条件，不代表桥上所有通路都 drain 了。
- CHI、AXI-stream、ATB、event、timestamp 有各自 clock Q-channel 和 powerdown Q-channel。
- CHI 还要处理 snoop/coherency connect/disconnect，不能在 snoop 仍连接时直接 powerdown。
- ATB/CHI/AXI-stream 可能还有待 drain 的事务。
- debug recovery 要强制介入，打断普通低功耗序列。
- multi-core complex 里，一个 core 的请求可能影响 shared resources。

`perseus_cb_cpu_cmpx` 做的事就是把这些条件变成一个集中、有序、可回退的控制序列。

最终硬件结果：

- 安全时，向 SYS half 返回 `cpu_sys_idle_paccept_o`。
- 不安全或下游拒绝时，返回 `cpu_sys_idle_pdeny_o`。
- 进入 WFX clock gate/retention 前，停掉相应 bridge clock 或 power groups。
- 进入 EMU/OFF 前，执行 flush、TX drain、snoop disconnect、CHI/ATB/event/timestamp powerdown。
- 从 OFF/EMU/WFX 返回 RUN 时，重新打开 Q-channel，并重新建立 SYS coherency handshake。

## 3. 参数

参数位置：[verilog/perseus_cb_cpu_cmpx.sv:23](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:23)

| 参数 | 作用 |
|---|---|
| `CMPXABLE` | 是否存在 shared complex 资源。为 1 时会使用 shared flush/core idle 条件；为 0 时按单 core/非 shared 路径简化 |
| `NUM_CMPXCORES` | complex 中 core 数，影响 request 仲裁、state 聚合、debug recovery 判断 |
| `NUM_THREADS` | 每 core thread 数，透传给 `perseus_cb_cpu_idle_ctl` |
| `NUM_CHI` | CHI instance 数，决定 CHI clock/power Q-channel aggregator 是 1 lane 还是 2 lane |
| `SYNC_LEVELS` | SYS->CPU sideband 同步级数，用于 `sys_cpu_idle_preq`、reset request、syscoack 等同步 |

本模块内部还定义：

- `CMPX_PSTATE_W = $bits(idle_pstate_1hot_t)`，complex 级聚合状态宽度。
- `CNTR_W = 3`、`CNTR_THRES = 2`，用于桥 clock qactive 的去抖/延迟判断。

## 4. 关键类型

### 4.1 `idle_pstate_1hot_t`

定义位置：[verilog/perseus_cb_pkg.sv:133](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:133)

```text
CMPX_CPU_OFF
CMPX_CPU_EMU
CMPX_CPU_WFXRET
CMPX_CPU_WFX
CMPX_CPU_WFX_WARM
CMPX_CPU_RUN_NOCHI
CMPX_CPU_RUN
```

这是 CPU complex 级状态，不是外部 `core_pstate_t`，也不是 per-core `idle_pstate_t`。它是把所有 core 当前或目标 idle state OR 起来后得到的 complex view。

优先级在源码中通过 `case inside` 表达：

```text
RUN > RUN_NOCHI > WFX_WARM > WFX > WFXRET > EMU > OFF
```

对应逻辑位置：[verilog/perseus_cb_cpu_cmpx.sv:582](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:582) 和 [verilog/perseus_cb_cpu_cmpx.sv:596](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:596)。

为什么这样聚合：

- 只要任何 core 仍 RUN，complex shared resources 就不能按所有 core idle 来处理。
- `RUN_NOCHI` 比 WFX/OFF 更高，因为 CPU 仍可运行，只是 CHI link 被 deactivated。
- WFX warm 是特殊中间能力，表示 WFX 状态里还要考虑 warm clock/CHI clock。

### 4.2 `cmpx_cpu_fsm_t`

定义位置：[verilog/perseus_cb_pkg.sv:151](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:151)

重要状态：

| 状态 | 含义 |
|---|---|
| `CMPX_CPU_IDLE` | 没有正在处理的 complex transition |
| `CMPX_CPU_FORWARD` | 把 SYS request 转发给 per-core `cpu_idle_ctl` |
| `CMPX_CPU_WFX_BRDG` | WFX clock-gate 路径中等待 bridge clock Q-channel stop/deny |
| `CMPX_CPU_WFXRET_BRDG` | WFX retention 路径中等待 bridge power groups stop/deny |
| `CMPX_CPU_WFX_OPEN` | WFX/WFXRET 返回 RUN 时重新打开 clock/power |
| `CMPX_CPU_CHI_OFF` | RUN -> RUN_NOCHI，等待 CHI link deactivate stop |
| `CMPX_CPU_CHI_OPEN` | RUN_NOCHI -> RUN，重新打开 CHI |
| `CMPX_CPU_PWRDN_GRP1_GRP2` | OFF 路径早期，先关 AXI + event/timestamp |
| `CMPX_CPU_PWRDN_GRP2` | EMU 路径早期，先关 event/timestamp |
| `CMPX_CPU_PWRDN_FLUSH` | 请求 shared/core flush，并等待 TX drain |
| `CMPX_CPU_PWRDN_SNPDISC` | 请求 snoop/coherency disconnect |
| `CMPX_CPU_PWRDN_GRP3_GRP4` | OFF 后期，关 ATB + CHI |
| `CMPX_CPU_PWRDN_GRP4` | EMU 后期，关 CHI |
| `CMPX_CPU_PWRUP_BRDG` | OFF/EMU -> RUN，打开 power groups |
| `CMPX_CPU_PWRUP_SNPCON` | 重新建立 coherency connect |
| `CMPX_CPU_QEXIT1/2/3/4` | deny/失败后的回退打开序列 |
| `CMPX_CPU_COMPLETE` | complex 侧动作完成，等待 per-core idle_ctl accept/deny |

主 FSM 位置：[verilog/perseus_cb_cpu_cmpx.sv:761](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:761)。

### 4.3 `flushfsm_state_t`

定义位置：[verilog/perseus_cb_pkg.sv:199](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:199)

```text
CPU_FL_STABLE
CPU_FL_PREQUEST
CPU_FL_PACCEPT
CPU_FL_PCOMPLETE
```

这个 FSM 只在 `CMPXABLE` 路径里真正使用，位置：[verilog/perseus_cb_cpu_cmpx.sv:1611](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1611)。它负责 shared flush core P-channel，并通过 `tx_drain_request` 等待 CHI TX drain。

### 4.4 `dbgrecov_fsm_t`

定义位置：[verilog/perseus_cb_pkg.sv:26](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:26)

本模块用它区分：

- `IDLE`：无 debug recovery。
- `DBGRECOV_CORE`：某些 core 收到 reset/debug recovery 请求，但 complex 级条件还没完全满足。
- `DBGRECOV_CMPX`：整个 complex 进入 debug recovery 模式。

相关逻辑位置：[verilog/perseus_cb_cpu_cmpx.sv:1219](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1219)。

## 5. 端口分组

### 5.1 时钟、复位、测试控制

端口位置：[verilog/perseus_cb_cpu_cmpx.sv:31](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:31)

- `clk`：CPU/complex 控制时钟。
- `reset_n`：功能 reset。
- `poreset_n`：power-on reset，很多低功耗状态寄存器用它复位。
- `dftcgen_i`、`force_rcg_enable_i`、`cb_mbistreq_i`：测试、RCG、MBIST override。
- `wfxqc_cpu_archcgen`：每 core WFX Q-channel/arch clock enable 相关状态，透传给 `cpu_idle_ctl`。

### 5.2 CPU WFI/WFE/wakeup/debug 输入

端口位置：[verilog/perseus_cb_cpu_cmpx.sv:40](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:40)

输入：

- `cpu_wfireq_i`：每 thread WFI request。
- `cpu_wfereq_i`：每 thread WFE request。
- `cpu_wfxwake_i`：WFI/WFE wakeup。
- `cpu_dbgnopwrdwn_i`：debug no powerdown。
- `cpu_warmrstreq_i`：CPU thread warm reset request。
- `cpu_intfidle_i`：CPU interface idle。
- `cpu_dbgidle_i`：CPU debug idle。

输出：

- `cb_wfiack_o`、`cb_wfeack_o`：返回 CPU thread 的 WFI/WFE ack。
- `cb_thread_pwrdwn_status_o`：thread powerdown status。
- `cb_thread_nwarmrst_o`：thread warm reset。

这些 per-core/per-thread 行为主要由 `perseus_cb_cpu_idle_ctl` 完成；`cpu_cmpx` 只聚合它们的结果并控制 shared resources。

### 5.3 SYS half internal idle P-channel

端口位置：[verilog/perseus_cb_cpu_cmpx.sv:170](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:170)

SYS -> CPU：

- `sys_cpu_idle_preq_i`
- `sys_cpu_idle_pstate_i`
- `sys_cpu_idle_reset_req_i`

CPU -> SYS：

- `cpu_sys_idle_paccept_o`
- `cpu_sys_idle_pdeny_o`
- `cpu_sys_idle_pactive_run_o`
- `cpu_sys_idle_pactive_warmrst_o`
- `cpu_sys_idle_dbgnopwrdwn_o`
- `cpu_sys_idle_wfireqn_o`
- `cpu_sys_idle_wfereq_o`
- `cpu_sys_wfx_qstate_run_o`
- `sys_cpu_idle_reset_req_sync`

这组信号是上一篇 `perseus_cb_sys_cpm` 与本模块的主接口。

### 5.4 bridge clock Q-channel

端口位置：[verilog/perseus_cb_cpu_cmpx.sv:135](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:135)

两类 clock Q-channel：

- CHI clock：`chi_clk_qreqnm0_o/m1_o`，由 `warm_clk_qreq` 聚合控制。
- 非 CHI clock：AXI-stream、ATB、event、timestamp 的 `*_clk_qreqn_o`，由 `clk_qreq` 聚合控制。

为什么把 CHI clock 分出来：

- WFX warm 和 RUN_NOCHI/CHI link deactivate 对 CHI 有特殊要求。
- CHI link active/deactivate 不只是普通 clock gate。

### 5.5 bridge powerdown Q-channel

端口位置：[verilog/perseus_cb_cpu_cmpx.sv:85](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:85)

本模块把 powerdown 拆成 4 组：

| 组 | 资源 | 聚合实例 |
|---|---|---|
| group1 | AXI-stream CPU/SYS powerdown | `u_pwr_grp1_qch_aggr` |
| group2 | timestamp/event powerdown | `u_pwr_grp2_qch_aggr` |
| group3 | ATB CPU/SYS powerdown | `u_pwr_grp3_qch_aggr` |
| group4 | CHI CPU/SYS powerdown | `u_pwr_grp4_qch_aggr` |

对应 aggregator 位置：

- group1：[verilog/perseus_cb_cpu_cmpx.sv:1480](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1480)
- group2：[verilog/perseus_cb_cpu_cmpx.sv:1504](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1504)
- group3：[verilog/perseus_cb_cpu_cmpx.sv:1323](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1323)
- group4：[verilog/perseus_cb_cpu_cmpx.sv:1348](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1348)

分组目的：

- WFX clock gate 不需要 powerdown，只需要 clock stop。
- WFX retention 要更深，需要所有 power groups 停止。
- EMU/OFF 的 drain 顺序不同，不能一次性把所有资源同时关掉。
- CHI 和 ATB 需要等 flush/snoop disconnect/drain 后再关。

### 5.6 coherency、flush、TX drain

端口位置：[verilog/perseus_cb_cpu_cmpx.sv:70](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:70)

- `cpu_sys_syscoreq_o` / `sys_cpu_syscoack_i`：CPU half 与 SYS half 的 coherency connect/disconnect handshake。
- `idle_syscoh_handshake_o`：告诉其它 CPU half 逻辑当前处于 coherency handshake 阶段，位置：[verilog/perseus_cb_cpu_cmpx.sv:1596](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1596)。
- `cb_flcore_preq` / `cpu_flcore_paccept`：per-core flush P-channel，实际接到每个 `cpu_idle_ctl`。
- `cb_sharedflcore_preq` / `cpu_sharedflcore_paccept`：shared flush P-channel，只在 `CMPXABLE` 路径使用。
- `tx_drain_request` / `tx_drain_ready`：要求 CHI TX channel drain。

进入 OFF/EMU 时，这些信号保证先把 core/shared flush 做完，再等待 TX drain 和 snoop disconnect，最后才关 CHI/ATB powerdown group。

## 6. 总体数据流

一次 SYS idle request 的大路径：

1. `sys_cpu_idle_preq_i` 从 SYS domain 进入 CPU domain，同步后形成 `idle_preq_sync`。
2. 上升沿用 `idlepstate_en` 锁存 `sys_cpu_idle_pstate_i` 到 `cdc_idlepstate_q`。
3. 多 core 时，用 round-robin arbiter 从 pending request 中选一个，记录到 `preq_1hot_q`。
4. 把选中 core 的 `idle_pstate_t` 转成 complex one-hot `idle_pstate_1hot_t`。
5. 把所有 core 当前状态和目标状态 OR 聚合成 `cur_cmpx_pstate` 和 `next_cmpx_pstate`。
6. 根据 `cur -> next` 产生 `run2off/run2emu/run2wfx/...` transition flags。
7. `cmpx_fsm` 决定是直接 forward 给 `cpu_idle_ctl`，还是先关 clock/power groups、flush、snoop disconnect、CHI deactivate。
8. `cpu_idle_ctl` 完成 per-core 动作后返回 `idlepaccept/idlepdeny`。
9. `cpu_cmpx` 在 complex 动作和 per-core 动作都完成后，对 SYS 返回 `cpu_sys_idle_paccept_o` 或 `cpu_sys_idle_pdeny_o`。

关键点：`cpu_cmpx` 不是简单转发 P-channel。它在 SYS CPM 和 per-core idle FSM 中间插入了 complex shared-resource sequencing。

## 7. SYS request 同步与仲裁

同步和锁存位置：[verilog/perseus_cb_cpu_cmpx.sv:467](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:467)

关键寄存器：

| 寄存器/信号 | 含义 |
|---|---|
| `idle_preq_sync` | 同步到 CPU domain 的 SYS idle request |
| `idlepreq_q` | 上一拍的 request，用来检测上升沿和保持 pending |
| `idlepstate_en` | request 上升沿锁存 pstate |
| `cdc_idlepstate_q` | CPU domain 中稳定保存的目标 `cpu_pstate_t` |
| `preq_1hot_q` | 多 core 仲裁后选中的 core |
| `rr_counter_q` | multi-core round-robin 计数 |

多 core 仲裁位置：[verilog/perseus_cb_cpu_cmpx.sv:497](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:497)

设计意图：

- SYS side 可能同时让多个 core 切 idle state。
- CPU complex shared resources 不能被多个 transition 同时修改。
- `preq_1hot_q` 在 `cmpx_pch_stable` 时更新，处理一个 request 期间保持稳定。

硬件结果：

- 一次只处理一个 core 的 internal idle request。
- 目标 pstate 在 request 上升沿锁住，不会被 SYS 侧后续变化扰动。
- accept/deny 只返回给当前被选中的 core。

## 8. per-core state 到 complex state 的聚合

转换位置：

- 目标状态转换：[verilog/perseus_cb_cpu_cmpx.sv:537](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:537)
- 当前状态转换：[verilog/perseus_cb_cpu_cmpx.sv:552](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:552)
- OR 聚合：[verilog/perseus_cb_cpu_cmpx.sv:570](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:570)

`idle_pstate_t` 到 `idle_pstate_1hot_t` 的映射：

| per-core `idle_pstate_t` | complex one-hot |
|---|---|
| `IDLE_C_OFF` | `CMPX_CPU_OFF` |
| `IDLE_C_EMU` | `CMPX_CPU_EMU` |
| `IDLE_C_WFI_RET` / `IDLE_C_WFE_RET` | `CMPX_CPU_WFXRET` |
| `IDLE_C_WFI_CG` / `IDLE_C_WFE_CG` | `CMPX_CPU_WFX` |
| `IDLE_C_RUN_NOCHI` | `CMPX_CPU_RUN_NOCHI` |
| `IDLE_C_RUN` | `CMPX_CPU_RUN` |

聚合策略：

```text
auto_next_cmpx_pstate = OR(next_idle_pstate[all cores])
auto_cur_cmpx_pstate  = OR(cur_idle_pstate[all cores])
```

然后用优先级 case 解码成单个 complex state。

为什么用 one-hot OR：

- 多 core 状态天然是集合关系。
- OR 后能直接看“是否有任何 core 处在 RUN/WFX/OFF”。
- 比用计数器或枚举比较更直观，且优先级显式。

代价：

- 聚合优先级必须非常清楚，否则会隐藏低优先级 core 的状态。
- 新增 idle state 时必须同时更新 package enum、映射和优先级 case。

## 9. readiness 条件

### 9.1 clock qactive 延迟判断

位置：[verilog/perseus_cb_cpu_cmpx.sv:611](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:611)

`clk_qactive_raw` 聚合：

```text
chi_clk_qactive m0/m1
event_clk_qactive
atb_clk_qactive
axistream_clk_qactive
```

`clk_qactive_cntr_q` 在 raw active 消失后继续计数，`brdg_nondbg_clk_qactive` 在计数阈值到达前仍认为 bridge clock active。

设计目的：

- 避免刚刚撤销 qactive 的瞬间马上判断 bridge clock 可关。
- 给 Q-channel active 消退留几个周期的稳定窗口。

### 9.2 WFX/EMU/OFF readiness

位置：

- `CMPXABLE` 分支：[verilog/perseus_cb_cpu_cmpx.sv:649](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:649)
- 非 `CMPXABLE` 分支：[verilog/perseus_cb_cpu_cmpx.sv:664](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:664)

主要条件：

| 信号 | 含义 |
|---|---|
| `brdg_wfx_cg_ready` | 可以进入 WFX clock gate |
| `brdg_wfx_ret_ready` | 可以进入 WFX retention |
| `brdg_emu_ready` | 可以进入 EMU 早期条件 |
| `brdg_off_ready` | 可以进入 OFF 早期条件 |
| `brdg_emu_ready_final` | CHI/event/timestamp drain 后，EMU 最终可完成 |
| `brdg_off_ready_final` | ATB/CHI/event/timestamp/AXI drain 后，OFF 最终可完成 |
| `chi_drained` | CHI 相关事务 drain 条件 |
| `atb_drained` | ATB/debug trace drain 条件 |

`CMPXABLE=1` 时额外要求 shared idle：

- `cpu_sharedintfidle_i`
- `cpu_shareddbgidle_i`

`CMPXABLE=0` 时使用每 core 聚合：

- `cpu_intfidle_all`
- `cpu_dbgidle_all`

### 9.3 error IRQ sticky

位置：[verilog/perseus_cb_cpu_cmpx.sv:635](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:635)

`err_irq_active` 来自：

- `cpu_ncomplexfaultirq_i`
- `cpu_ncomplexerrirq_i`
- `cpu_ncorefaultirq_i`
- `cpu_ncoreerrirq_i`

这些都是低有效 IRQ。模块把 active condition sticky 到 `sticky_err_irq_active`，直到 `cmpx_fsm == CMPX_CPU_IDLE` 清掉。

为什么 sticky：

- 如果 error IRQ 在低功耗 transition 中短暂出现，不能被后续组合条件“洗掉”。
- EMU/OFF 路径不能在错误/故障 IRQ 活跃时继续深入。

## 10. transition 译码

位置：[verilog/perseus_cb_cpu_cmpx.sv:710](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:710)

本模块先判断 complex state 的变化方向：

| transition flag | 含义 |
|---|---|
| `run2off` | RUN -> OFF |
| `run2emu` | RUN -> EMU |
| `run2wfx` | RUN -> WFX clock gate |
| `run2wfxret` | RUN -> WFX retention |
| `warm_wfx2wfx` | WFX warm -> WFX |
| `warm_wfx2wfxret` | WFX warm -> WFX retention |
| `emu2off` | EMU -> OFF |
| `wfx2run` | WFX/WFX warm -> RUN |
| `wfxret2run` | WFXRET/WFX warm -> RUN |
| `emu2run` | EMU -> RUN |
| `off2run` | OFF -> RUN |
| `run2nochi` | RUN -> RUN_NOCHI |
| `nochi2run` | RUN_NOCHI -> RUN |
| `run2warm_wfx` | RUN -> WFX warm |

然后结合 readiness 生成合法条件：

```text
preq_wfx_vld    = WFX request + all cores WFX + clock ready
preq_wfxret_vld = WFXRET request + all cores WFX + power ready
preq_emu_vld    = EMU request + all cores WFI + EMU ready
preq_off_vld    = OFF request + all cores WFI + OFF ready
```

相关位置：[verilog/perseus_cb_cpu_cmpx.sv:741](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:741)。

注意：

- WFX 路径要求 `wfxreq_vld = &idle_wfxreq`，WFI 或 WFE 都可。
- EMU/OFF 路径要求 `wfireq_vld = &idle_wfireq`，更严格地要求 WFI。
- 这体现了 WFE 可以 clock-gate/retention 等待事件，但真正 powerdown/off 要求 WFI。

## 11. 主 FSM 路径

主 FSM 位置：[verilog/perseus_cb_cpu_cmpx.sv:761](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:761)

### 11.1 RUN -> WFX clock gate

路径：

```text
CMPX_CPU_IDLE
  -> CMPX_CPU_FORWARD
  -> CMPX_CPU_WFX_BRDG
  -> CMPX_CPU_COMPLETE
  -> CMPX_CPU_IDLE
```

含义：

1. 先 forward 给 per-core `cpu_idle_ctl`，让 core 进入 WFI/WFE idle。
2. per-core accept 后，请求 bridge clock Q-channel stop。
3. clock Q-channel stopped 后进入 COMPLETE。
4. per-core idle_ctl 最终 accept 后，CPU half 对 SYS CPM accept。

如果 clock Q-channel deny 或 stopped 后发现 request 条件不再合法，进入 deny/回退路径。

### 11.2 RUN -> WFX retention

路径：

```text
CMPX_CPU_IDLE
  -> CMPX_CPU_FORWARD
  -> CMPX_CPU_WFXRET_BRDG
  -> CMPX_CPU_COMPLETE
  -> CMPX_CPU_IDLE
```

和 WFX clock gate 的区别：

- WFX CG 主要关 clock Q-channel。
- WFXRET 要请求所有 power groups stop：group1/2/3/4。

这就是为什么 `brdg_wfx_ret_ready` 必须检查 `pwr_grp1_qactive` 到 `pwr_grp4_qactive` 都为 0。

### 11.3 WFX/WFXRET -> RUN

路径：

```text
CMPX_CPU_IDLE
  -> CMPX_CPU_WFX_OPEN
  -> CMPX_CPU_COMPLETE
  -> CMPX_CPU_IDLE
```

`CMPX_CPU_WFX_OPEN` 等待：

```text
clk_qrun_combined & pwr_qrun_combined
```

也就是 clock 和 power groups 都回到 run。

### 11.4 RUN -> RUN_NOCHI / RUN_NOCHI -> RUN

RUN -> RUN_NOCHI：

```text
CMPX_CPU_IDLE
  -> CMPX_CPU_CHI_OFF
  -> CMPX_CPU_COMPLETE
```

`CMPX_CPU_CHI_OFF` 等待 `chi_linkactive_stop`。

RUN_NOCHI -> RUN：

```text
CMPX_CPU_IDLE
  -> CMPX_CPU_CHI_OPEN
  -> CMPX_CPU_COMPLETE
```

关键输出：

- `idle_linkdeactivation_req`，位置：[verilog/perseus_cb_cpu_cmpx.sv:1067](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1067)

这个信号在 RUN_NOCHI 或 CHI_OFF 相关阶段拉起，让 CHI half 走 link deactivate。

### 11.5 RUN -> EMU

典型路径：

```text
CMPX_CPU_IDLE
  -> CMPX_CPU_PWRDN_GRP2
  -> CMPX_CPU_FORWARD
  -> CMPX_CPU_PWRDN_FLUSH
  -> CMPX_CPU_PWRDN_SNPDISC
  -> CMPX_CPU_PWRDN_GRP4
  -> CMPX_CPU_COMPLETE
```

含义：

1. 先关 event/timestamp power group。
2. forward 给 per-core idle_ctl，让 core 进入 EMU。
3. flush/等待 TX drain。
4. snoop disconnect。
5. 关 CHI power group。
6. 完成后等 per-core accept。

EMU 不一定需要关 ATB 和 AXI 到 OFF 等级，所以路径比 OFF 浅。

### 11.6 RUN -> OFF

典型路径：

```text
CMPX_CPU_IDLE
  -> CMPX_CPU_PWRDN_GRP1_GRP2
  -> CMPX_CPU_FORWARD
  -> CMPX_CPU_PWRDN_FLUSH
  -> CMPX_CPU_PWRDN_SNPDISC
  -> CMPX_CPU_PWRDN_GRP3_GRP4
  -> CMPX_CPU_COMPLETE
```

含义：

1. 先关 AXI-stream 和 event/timestamp。
2. forward 给 per-core idle_ctl。
3. flush 并等待 TX drain。
4. snoop disconnect。
5. 最后关 ATB 和 CHI。

OFF 是最深状态，因此要求 `brdg_off_ready_final`，包括 ATB、CHI、event、timestamp、AXI 条件。

### 11.7 EMU -> OFF

路径：

```text
CMPX_CPU_IDLE
  -> CMPX_CPU_PWRDN_GRP1_GRP3
  -> CMPX_CPU_COMPLETE
```

这个路径假设 EMU 时部分资源已经停掉，进入 OFF 只需要补关剩余组。若 group deny，则进入 `CMPX_CPU_QEXIT2` 回退打开必要组。

### 11.8 OFF/EMU -> RUN

路径：

```text
CMPX_CPU_IDLE
  -> CMPX_CPU_PWRUP_BRDG
  -> CMPX_CPU_PWRUP_SNPCON
  -> CMPX_CPU_COMPLETE
```

含义：

1. 拉低 power group qreq，等待所有 power groups 回到 run。
2. 发起 `syscoreq`，等待 `sys_cpu_syscoack_sync`，重新建立 coherency connection。
3. 等 flush FSM 回到 stable。
4. per-core idle_ctl accept 后，对 SYS accept。

### 11.9 QEXIT 回退

QEXIT 状态用于失败/deny 后恢复资源：

| 状态 | 目的 |
|---|---|
| `CMPX_CPU_QEXIT1` | 一般 WFX/EMU/OFF deny 后，重新打开 clock/power groups |
| `CMPX_CPU_QEXIT2` | EMU->OFF deny 后，打开 group1/group3 |
| `CMPX_CPU_QEXIT3` | RUN->OFF/EMU/RUN_NOCHI deny 后，重新打开并走 snoop connect |
| `CMPX_CPU_QEXIT3_SNPCON` | QEXIT3 中等待 SYS coherency reconnect |
| `CMPX_CPU_QEXIT4` | WFX warm 相关 deny 后恢复 warm clock |

设计重点：如果某个 Q-channel deny，不能直接返回 deny。必须先把已经关闭的 clock/power resources 打开到一致状态，再向上层返回 deny。

## 12. accept/deny 生成

位置：

- accept set：[verilog/perseus_cb_cpu_cmpx.sv:1083](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1083)
- deny set：[verilog/perseus_cb_cpu_cmpx.sv:1088](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1088)
- 输出：[verilog/perseus_cb_cpu_cmpx.sv:1130](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1130)

accept 条件：

```text
cmpx_fsm == CMPX_CPU_COMPLETE
and any idlepaccept
and current request still active
```

deny 主要来源：

| deny 信号 | 来源 |
|---|---|
| `cmpx_deny_1` | per-core `idlepdeny`，且 FSM 已回到可返回状态 |
| `cmpx_deny_2` | `QEXIT1` 完成，说明之前 transition 失败并已恢复 |
| `cmpx_deny_3` | `QEXIT2` 完成 |
| `cmpx_deny_4` | `QEXIT3_SNPCON` 完成 |
| `cmpx_deny_5` | 在 IDLE 发现目标 transition 条件不满足，例如 WFX request 不齐或 bridge not ready |

`cmpx_paccept_q` 和 `cmpx_pdeny_q` 的保持方式：

```text
next_cmpx_paccept = cmpx_preq & (old_accept | set_accept)
next_cmpx_pdeny   = cmpx_preq & (old_deny   | set_deny)
```

因此 accept/deny 会在 `sys_cpu_idle_preq` 保持期间 sticky，直到 SYS side 撤销 request。这是 P-channel 协议需要的保持行为。

## 13. Q-channel 分组和语义

Q-channel 状态解码位置：[verilog/perseus_cb_cpu_cmpx.sv:1526](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1526)

低有效语义：

```text
qreqn=1, qacceptn=1, qdeny=0 -> run
qreqn=0, qacceptn=0, qdeny=0 -> stopped/accepted low-power
qreqn=0, qacceptn=1, qdeny=1 -> denied
```

本模块内部用正逻辑 request：

```text
clk_qreq      -> clk_qreqn      = ~clk_qreq
warm_clk_qreq -> warm_clk_qreqn = ~warm_clk_qreq
pwr_grp*_qreq -> pwr_grp*_qreqn = ~pwr_grp*_qreq
```

组合状态：

- `clk_qrun_combined = clk_qrun & warm_clk_qrun`
- `clk_qstopped_combined = clk_qstopped & warm_clk_qstopped`
- `pwr_qrun_combined = group1 & group2 & group3 & group4 run`
- `pwr_qstopped_combined = group1 & group2 & group3 & group4 stopped`
- `pwr_qdenied_combined` 要求某组 denied，且各组都 done。

为什么要等所有组 done：

- 如果 group1 已 deny，但 group4 还没响应，直接回退可能与尚未完成的 CHI powerdown 交叠。
- `done = stopped | denied` 让 FSM 在所有被请求组都明确响应后再决策。

特殊点：

- `pwr_grp3_qdenied` 还要求 `atb_sys_powerdown_done`，位置：[verilog/perseus_cb_cpu_cmpx.sv:1552](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1552)。ATB SYS powerdown 的 request/accept 关系要先稳定，否则 deny 判断可能太早。
- `NUM_CHI == 1` 时，m1 的 CHI qreq tie 到 0，位置：[verilog/perseus_cb_cpu_cmpx.sv:1472](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1472)。

## 14. debug recovery

reset request 同步位置：[verilog/perseus_cb_cpu_cmpx.sv:1210](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1210)

关键逻辑：

| 信号 | 含义 |
|---|---|
| `sys_cpu_idle_reset_req_sync` | SYS CPM 发来的 idle reset/debug recovery 请求 |
| `idle_reset_req_masked` | 真正参与 debug recovery 判断的 reset mask |
| `dbgrecov_fsm` | debug recovery FSM |
| `dbgrecov_entry` | 处于 core-level debug recovery entry |
| `dbgrecov_mode` | complex-level debug recovery mode |

多 core 时：

```text
IDLE
  -> DBGRECOV_CORE  if any reset req
DBGRECOV_CORE
  -> DBGRECOV_CMPX  if all cores masked/requested
DBGRECOV_CMPX
  -> DBGRECOV_CORE  if not all cores masked/requested
```

位置：[verilog/perseus_cb_cpu_cmpx.sv:1229](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1229)。

debug recovery 对普通低功耗的影响：

- `next_cmpx_fsm_dbgr = dbgrecov_mode ? CMPX_CPU_IDLE : next_cmpx_fsm`
- 普通 `clk_qreq`、group1 request 会被 `~dbgrecov_mode/~dbgrecov_entry` mask。
- group2/3/4 request 在 `dbgrecov_mode` 下被强制请求。
- Q-channel aggregator 接收 `dbgrecov_mode/dbgrecov_entry/dbgrecov_reset_dev`，使设备进入 debug recovery 所需状态。

为什么这么做：

- debug recovery 不是普通低功耗 request，不能等普通 FSM 自然走完。
- 但也不能无视 Q-channel 状态，必须让 event/timestamp/ATB/CHI 等资源进入可 reset/可恢复状态。

## 15. coherency handshake 和 flush FSM

coherency handshake 位置：

- `idle_syscoh_handshake_o`：[verilog/perseus_cb_cpu_cmpx.sv:1596](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1596)
- `next_syscoreq`：[verilog/perseus_cb_cpu_cmpx.sv:1599](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1599)

`syscoreq` 行为：

```text
set when PWRUP_SNPCON or QEXIT3_SNPCON
clear when PWRDN_SNPDISC
```

这表示：

- power up 或 deny 回退时，需要重新 connect snoop/coherency。
- powerdown snoop disconnect 阶段要撤销 coherency request。

`CMPXABLE` shared flush 位置：[verilog/perseus_cb_cpu_cmpx.sv:1611](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1611)

shared flush FSM：

```text
CPU_FL_STABLE
  -> CPU_FL_PREQUEST
  -> CPU_FL_PACCEPT
  -> CPU_FL_PCOMPLETE
  -> CPU_FL_STABLE
```

关键条件：

- `shared_prequest` 在 `CMPX_CPU_PWRDN_FLUSH` 请求 OFF/EMU flush，或在 powerup/reconnect 时请求 RUN。
- `sharedfl_accept_final` 要求 shared flush accept、必要的 `sys_cpu_syscoack_sync` 状态、`cpu_sharedintfidle_i` 或 error IRQ，以及 `tx_drain_ready`。
- `tx_drain_request = cpu_sharedflcore_paccept_q`，表示 shared flush accept 后推动 CHI TX drain。

`CMPXABLE=0` 时：

- shared flush FSM tie 到 stable。
- `tx_drain_request` 直接来自 per-core `tx_drain_request_core[0]`。

设计目的：

- complex shared 资源存在时，不能只看单 core flush。
- OFF/EMU 前必须把 shared/core side 的 outstanding TX 清干净。
- reconnect 时也要保证 flush FSM 回 stable，避免旧 request 状态影响新 RUN。

## 16. 与 `perseus_cb_cpu_idle_ctl` 的边界

实例化位置：[verilog/perseus_cb_cpu_cmpx.sv:1679](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1679)

`cpu_cmpx` 负责：

- 多 core request 仲裁。
- complex state 聚合。
- bridge clock/power Q-channel sequencing。
- shared flush、SYS coherency handshake。
- 向 `cpu_idle_ctl` 下发什么时候可以执行 per-core state transition。

`cpu_idle_ctl` 负责：

- 每个 core/thread 的 WFI/WFE request 判断。
- `cb_wfiack/cb_wfeack`。
- WFX Q-channel `cb_wfxqreqn/cpu_wfxqacceptn/cpu_wfxqdeny`。
- per-core flush `cb_flcore_preq/cb_flcore_pstate`。
- thread warm reset/timer reset。
- 维护 `idle_cur_pstate`，并返回 `idlepaccept/idlepdeny`。

关键接口：

| `cpu_cmpx` -> `cpu_idle_ctl` | 含义 |
|---|---|
| `sys_cpu_idle_preq` | 当前被 complex FSM 允许转发的 request |
| `sys_cpu_idle_pstate` | 锁存后的目标 idle state |
| `cmpx_idle_complete` | complex shared-resource sequence 已完成 |
| `cmpx_idle_deny` | complex sequence 失败，要求 per-core deny |
| `cmpx_idle_syscoack` | SYS coherency ack 同步结果 |

| `cpu_idle_ctl` -> `cpu_cmpx` | 含义 |
|---|---|
| `idle_cur_pstate` | per-core 当前 idle state |
| `idle_wfireq_o` | per-core 全部必要 thread 已 WFI |
| `idle_wfxreq_o` | per-core 全部必要 thread 已 WFI/WFE |
| `idle_cmpx_accept` | per-core 已接受并允许 complex 继续 |
| `cpu_sys_idle_paccept/pdeny` | per-core 最终 P-channel 响应 |

这个边界解释了为什么 `cpu_cmpx` 很复杂但仍不直接处理 WFI/WFE ack 的细节。

## 17. 为什么这样写

### 17.1 complex 级和 per-core 级分层

如果把所有逻辑都放进每个 core 的 idle FSM，会出现两个问题：

- 多 core 同时操作 shared CHI/ATB/AXI/event/timestamp 资源，仲裁困难。
- 每个 core FSM 都要知道所有 bridge resource Q-channel，重复且容易不一致。

现在的分层是：

```text
cpu_cmpx      -> shared/complex resource sequencing
cpu_idle_ctl  -> per-core/thread idle sequencing
```

这让 per-core state machine 只关注 core/thread 行为，complex state machine 只关注 shared resources。

### 17.2 Q-channel 分组

AXI、event/timestamp、ATB、CHI 不是同一类资源。

- AXI-stream 是控制包通路，OFF 前要早关，避免继续接收控制流。
- event/timestamp 小控制通路可在 EMU/OFF 前关。
- ATB trace 要等 debug trace drain。
- CHI 要等 flush/snoop disconnect/TX drain。

分组后 FSM 可以针对不同低功耗目标选择不同关断深度。

### 17.3 accept/deny 延迟返回

本模块不会在发现 request 合法后立刻 accept。它要等：

- per-core `idle_ctl` 进入目标 state。
- bridge Q-channel stop/run 完成。
- flush/TX drain/snoop connect/disconnect 完成。
- deny 回退时资源重新打开完成。

这保证 SYS CPM 看到的 accept/deny 表示真实硬件已到达一致状态，而不是“将要到达”。

## 18. 收益和取舍

收益：

- 低功耗进入/退出顺序清晰，避免 CHI/ATB/AXI/event/timestamp 在未 drain 时被关。
- 多 core request 通过 round-robin 串行化，shared resources 不会被并发改状态。
- Q-channel deny 有明确 QEXIT 恢复路径。
- debug recovery 可以强制介入普通低功耗 FSM。
- `CMPXABLE`、`NUM_CHI` 参数化下复用同一套逻辑。

取舍：

- FSM 状态多，理解门槛高。
- `cur_cmpx_pstate` 是聚合状态，不一定等于某个单 core 状态。
- Q-channel request 组之间有顺序依赖，调试时必须同时看 FSM 和 group qrun/qstopped/qdenied。
- debug recovery 对普通 request 有 mask/override，波形上会看到普通 FSM 突然回到 IDLE。

## 19. 最终硬件行为

在正常 RUN 下：

- `cmpx_fsm` 停在 `CMPX_CPU_IDLE`。
- power groups 和 clock groups 处于 run。
- `cpu_sys_idle_paccept_o/pdeny_o` 为 0。
- `cpu_sys_syscoreq_o` 表示当前 coherency connect 状态。

当 SYS 请求 WFX clock gate：

- 本模块确认所有目标 core 都有 WFI/WFE 条件。
- 转发 request 给 `cpu_idle_ctl`。
- 停 bridge clock Q-channel。
- per-core accept 后向 SYS accept。

当 SYS 请求 WFX retention：

- 本模块确认 WFX 条件和所有 power groups 不 active。
- 停 power groups。
- per-core accept 后向 SYS accept。

当 SYS 请求 EMU/OFF：

- 本模块确认所有目标 core WFI、bridge readiness、没有 error IRQ。
- 按组关 AXI/event/timestamp，forward per-core request。
- 做 flush、TX drain、snoop disconnect。
- 关 CHI/ATB 等深层资源。
- 完成后向 SYS accept。

当请求失败：

- 本模块执行对应 QEXIT，把已关资源打开。
- 资源恢复一致后向 SYS deny。

当 debug recovery 进入：

- 普通 FSM 被压回 IDLE 或被 mask。
- 指定 power groups 根据 debug recovery policy 请求停止。
- 每 core `cpu_idle_ctl` 接收 reset request 并返回 reset ack。

## 20. 建议波形观察点

SYS idle P-channel：

```text
sys_cpu_idle_preq_i
sys_cpu_idle_pstate_i.cstate
idle_preq_sync
idlepreq_q
cdc_idlepstate_q
preq_1hot_q
cpu_sys_idle_paccept_o
cpu_sys_idle_pdeny_o
```

complex state 聚合：

```text
idle_cur_pstate
cur_idle_pstate
next_preq_pstate
cur_cmpx_pstate
next_cmpx_pstate
run2off
run2emu
run2wfx
run2wfxret
run2nochi
nochi2run
```

主 FSM：

```text
cmpx_fsm
next_cmpx_fsm
run2off_q
run2emu_q
run2wfx_q
run2wfxret_q
emu2off_q
run2nochi_q
run2warm_wfx_q
```

readiness：

```text
clk_qactive_raw
clk_qactive_cntr_q
brdg_nondbg_clk_qactive
brdg_wfx_cg_ready
brdg_wfx_ret_ready
brdg_emu_ready
brdg_off_ready
brdg_emu_ready_final
brdg_off_ready_final
err_irq_active
sticky_err_irq_active
```

clock Q-channel：

```text
clk_qreq
clk_qacceptn
clk_qdeny
clk_qrun
clk_qstopped
clk_qdenied
warm_clk_qreq
warm_clk_qacceptn
warm_clk_qdeny
warm_clk_qrun
warm_clk_qstopped
warm_clk_qdenied
```

powerdown groups：

```text
pwr_grp1_qreq
pwr_grp1_qacceptn
pwr_grp1_qdeny
pwr_grp1_qactive
pwr_grp2_qreq
pwr_grp2_qacceptn
pwr_grp2_qdeny
pwr_grp2_qactive
pwr_grp3_qreq
pwr_grp3_qacceptn
pwr_grp3_qdeny
pwr_grp3_qactive
pwr_grp4_qreq
pwr_grp4_qacceptn
pwr_grp4_qdeny
pwr_grp4_qactive
pwr_qrun_combined
pwr_qstopped_combined
pwr_qdenied_combined
```

flush/coherency：

```text
flushfsm_state
cb_sharedflcore_preq
cb_sharedflcore_pstate
cpu_sharedflcore_paccept
tx_drain_request
tx_drain_ready
syscoreq
sys_cpu_syscoack_sync
idle_syscoh_handshake_o
idle_linkdeactivation_req
chi_linkactive_stop
```

debug recovery：

```text
sys_cpu_idle_reset_req_i
sys_cpu_idle_reset_req_sync
idle_reset_req_masked
dbgrecov_fsm
dbgrecov_entry
dbgrecov_mode
clk_qreq_dbgr
pwr_grp2_qreq_dbgr
pwr_grp3_qreq_dbgr
pwr_grp4_qreq_dbgr
```

per-core idle_ctl 边界：

```text
idlepreq
idlepstate
idlepaccept
idlepdeny
idle_fwdaccept
idle_complete
idle_deny
idle_wfxreq
idle_wfireq
cpu_wfireq_rs
cpu_wfereq_rs
sticky_wfxwake
```

## 21. 自检问题

1. `perseus_cb_cpu_cmpx` 和 `perseus_cb_cpu_idle_ctl` 的边界是什么？
2. 为什么 `sys_cpu_idle_pstate_i` 要在 request 上升沿锁存到 `cdc_idlepstate_q`？
3. 多 core 时为什么要用 `preq_1hot_q` 串行化 request？
4. `cur_cmpx_pstate` 为什么用 per-core one-hot OR 后再按优先级解码？
5. 为什么 complex 聚合优先级里 RUN 高于 RUN_NOCHI、WFX、EMU、OFF？
6. WFX clock gate 和 WFX retention 在本模块里关哪些资源不同？
7. 为什么 EMU/OFF 路径要求 `wfireq_vld`，而 WFX 路径用 `wfxreq_vld`？
8. RUN -> OFF 为什么要经过 flush、TX drain、snoop disconnect 后才关 CHI/ATB？
9. `idle_linkdeactivation_req` 在 RUN_NOCHI 路径中解决什么问题？
10. Q-channel deny 后为什么不能立即向 SYS 返回 deny？
11. `pwr_grp3_qdenied` 为什么还要看 `atb_sys_powerdown_done`？
12. `dbgrecov_mode` 为什么会强制普通 `cmpx_fsm` 回到 `CMPX_CPU_IDLE`？
13. `CMPXABLE=1` 和 `CMPXABLE=0` 对 readiness 和 flush FSM 有什么差异？
14. `tx_drain_request` 在 shared complex 和 non-shared complex 下分别来自哪里？
15. 如果 `clk_qactive_raw` 刚刚拉低，为什么 `brdg_nondbg_clk_qactive` 还可能保持为 1？

## 22. 本模块学习边界

本篇已经完成：

- `perseus_cb_cpu_cmpx` 的模块定位。
- SYS internal idle P-channel 的同步、锁存和多 core 仲裁。
- per-core idle state 到 complex state 的 one-hot 聚合。
- `cmpx_fsm` 的主要路径：WFX、WFXRET、RUN_NOCHI、EMU、OFF、powerup、QEXIT。
- clock Q-channel、warm CHI clock Q-channel、4 个 powerdown group 的作用。
- debug recovery、shared flush、TX drain、SYS coherency handshake 的边界。
- 与 `perseus_cb_cpu_idle_ctl` 的职责划分。

还没有展开：

- `perseus_cb_cpu_idle_ctl.sv` 内部的 per-core `idle_fsm_t` 和 `wfx_qstate_t`。
- WFI/WFE ack、thread warm reset、timer reset 的细节。
- per-core flush `cb_flcore_preq/cb_flcore_pstate` 的具体 FSM。
- CHI async channel drain `tx_drain_ready` 如何从 `perseus_cb_chi_channel_async_tx` 产生。

下一篇建议拆 `perseus_cb_cpu_idle_ctl.sv`，因为它是 `cpu_cmpx` 下游真正执行 per-core idle state transition 的模块。
