# 07 - perseus_cb_cpu_idle_ctl

本篇学习 `verilog/perseus_cb_cpu_idle_ctl.sv`。

结论：`perseus_cb_cpu_idle_ctl` 是单个 core 的 CPU half idle 执行器。上一篇 `perseus_cb_cpu_cmpx` 负责 complex 级资源编排，本模块负责把已经转发到某个 core 的 `sys_cpu_idle_preq/sys_cpu_idle_pstate` 真正落实成 per-core idle FSM、WFI/WFE ack、WFX Q-channel、core flush、thread reset、timer reset request、当前 idle state 反馈。

它不是全局低功耗仲裁器，也不直接控制 CHI/AXI/ATB/event/timestamp 的 powerdown group。它做的是“这个 core 自己能不能进入目标 idle state，以及进入/退出过程中 core-facing 信号该怎么握手”。

## 1. 模块定位

源码位置：

- module 声明：[verilog/perseus_cb_cpu_idle_ctl.sv:20](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:20)
- 在 `perseus_cb_cpu_cmpx` 中按 core 实例化：[verilog/perseus_cb_cpu_cmpx.sv:1679](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1679)
- `idle_fsm_t` 定义：[verilog/perseus_cb_pkg.sv:220](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:220)
- `wfx_qstate_t` 定义：[verilog/perseus_cb_pkg.sv:206](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:206)
- `flushfsm_state_t` 定义：[verilog/perseus_cb_pkg.sv:199](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:199)

结构位置：

```text
perseus_cb_cpu_cmpx
  - chooses one core request
  - sequences complex bridge resources
        |
        v
perseus_cb_cpu_idle_ctl
  - per-core idle_fsm
  - WFI/WFE request and ack
  - WFX Q-channel
  - per-core flush and TX drain request
  - thread reset/timer reset
        |
        v
CPU core/thread-facing low-power pins
```

关键边界：

- `cpu_cmpx` 决定什么时候允许本 core 继续推进，例如 `cmpx_idle_complete/cmpx_idle_deny`。
- `cpu_idle_ctl` 决定本 core 当前是否满足 WFI/WFE、thread、flush、WFX Q-channel 条件，并返回 `cpu_sys_idle_paccept/cpu_sys_idle_pdeny`。

## 2. 解决什么问题

SYS CPM 的请求最终会到达某个 core，目标可能是：

- `IDLE_C_RUN`
- `IDLE_C_RUN_NOCHI`
- `IDLE_C_WFI_CG`
- `IDLE_C_WFI_RET`
- `IDLE_C_WFE_CG`
- `IDLE_C_WFE_RET`
- `IDLE_C_EMU`
- `IDLE_C_OFF`

但 core 不能只因为收到 request 就切状态。本模块要检查和执行：

- thread 是否真的发出 WFI/WFE。
- WFI/WFE 是否已经被 wakeup 打断。
- WFI/WFE ack 是否要返回给 CPU。
- WFX Q-channel 是否已经 stop 或回 run。
- EMU/OFF 前 thread 是否完成 reset/power control。
- core flush 是否被 CPU 接受。
- CHI TX drain 是否完成。
- snoop/coherency disconnect 是否完成。
- debug recovery reset request 是否强制覆盖普通状态。

最终硬件行为：

- 合法且完成时置 `cpu_sys_idle_paccept`。
- 不合法或被 complex deny 时置 `cpu_sys_idle_pdeny`。
- 更新 `idle_cur_pstate`，让 `cpu_cmpx` 知道本 core 当前真实状态。
- 对 CPU 输出 `cb_wfiack/cb_wfeack/cb_wfxqreqn/cb_flcore_preq/cb_thread_nwarmrst` 等低功耗握手信号。

## 3. 参数

参数位置：[verilog/perseus_cb_cpu_idle_ctl.sv:22](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:22)

| 参数 | 作用 |
|---|---|
| `CMPXABLE` | 是否启用 CPU WFX Q-channel 真实逻辑。为 0 时 WFX Q-channel 大量 tie-off |
| `SYNC_LEVELS` | thread timer reset ack 同步级数 |
| `NUM_THREADS` | 每 core thread 数。1 线程和 2 线程路径差异很大 |

注意：本模块没有 `NUM_CMPXCORES`，因为它只处理一个 core。

## 4. 关键类型

### 4.1 `idle_pstate_t`

定义位置：[verilog/perseus_cb_pkg.sv:183](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:183)

这是 SYS CPM 请求到 CPU half 的目标 core idle state：

| 状态 | 本模块理解 |
|---|---|
| `IDLE_C_RUN` | core 正常运行 |
| `IDLE_C_RUN_NOCHI` | core 运行但 CHI link deactivated |
| `IDLE_C_WFI_CG` | WFI clock gate |
| `IDLE_C_WFI_RET` | WFI retention |
| `IDLE_C_WFE_CG` | WFE clock gate |
| `IDLE_C_WFE_RET` | WFE retention |
| `IDLE_C_EMU` | emulation/semi-off 类状态 |
| `IDLE_C_OFF` | core off |

### 4.2 `idle_fsm_t`

定义位置：[verilog/perseus_cb_pkg.sv:220](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:220)

重要状态：

| 状态 | 含义 |
|---|---|
| `IDLE_FSM_OFF` | core 当前 off |
| `IDLE_FSM_RUN` | core 当前 run |
| `IDLE_FSM_RUN_NOCHI_BRDG` | 正在请求 complex 进入 RUN_NOCHI |
| `IDLE_FSM_RUN_NOCHI` | core run，但 CHI 不活跃 |
| `IDLE_FSM_WFI_CG_BRDG` / `IDLE_FSM_WFE_CG_BRDG` | WFI/WFE clock-gate 进入过程，等待 complex 和 WFX Q-channel |
| `IDLE_FSM_WFI_RET_BRDG` / `IDLE_FSM_WFE_RET_BRDG` | WFI/WFE retention 进入过程 |
| `IDLE_FSM_WFI_CG` / `IDLE_FSM_WFE_CG` | 已处于 WFI/WFE clock gate |
| `IDLE_FSM_WFI_RET` / `IDLE_FSM_WFE_RET` | 已处于 WFI/WFE retention |
| `IDLE_FSM_PWRDN_THREAD` | EMU/OFF 前进行 thread powerdown/reset 管理 |
| `IDLE_FSM_CACHE_FLUSH` | 请求 core flush，并等待 TX drain |
| `IDLE_FSM_SNP_DISC` | 等待 snoop/coherency disconnect |
| `IDLE_FSM_PWRDN` | 等待 complex powerdown 完成，进入 EMU/OFF |
| `IDLE_FSM_PWRDN_EMU` | EMU -> OFF 的 powerdown 过程 |
| `IDLE_FSM_EMU` | core 处于 EMU |
| `IDLE_FSM_PWRUP_THREAD` | OFF/EMU -> RUN 时恢复 thread |
| `IDLE_FSM_THREAD_MGMT` | RUN 状态下的 thread mask 管理 |

主 FSM 位置：[verilog/perseus_cb_cpu_idle_ctl.sv:442](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:442)。

### 4.3 `wfx_qstate_t`

定义位置：[verilog/perseus_cb_pkg.sv:206](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:206)

这是 CPU WFX Q-channel 小 FSM：

```text
CPU_WFX_QSTOPPED
CPU_WFX_QRUN
CPU_WFX_QREQUEST
CPU_WFX_QEXIT
CPU_WFX_QRUN_NOACK
CPU_WFX_CLKSTOP
CPU_WFX_CLKRUN
CPU_WFX_LOGRESET
CPU_WFX_QCONTINUE
CPU_WFX_EMU_ENTRY
CPU_WFX_EMU_RESET
```

FSM 位置：[verilog/perseus_cb_cpu_idle_ctl.sv:980](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:980)。

### 4.4 `flushfsm_state_t`

定义位置：[verilog/perseus_cb_pkg.sv:199](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:199)

本模块的 per-core flush FSM：

```text
CPU_FL_STABLE
CPU_FL_PREQUEST
CPU_FL_PACCEPT
CPU_FL_PCOMPLETE
```

逻辑位置：[verilog/perseus_cb_cpu_idle_ctl.sv:649](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:649)。

## 5. 端口分组

### 5.1 CPU thread WFI/WFE/wakeup

端口位置：[verilog/perseus_cb_cpu_idle_ctl.sv:40](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:40)

输入：

- `cpu_wfireq`
- `cpu_wfereq`
- `cpu_wfxwake`
- `cpu_dbgnopwrdwn`
- `cpu_warmrstreq`
- `cpu_intfidle`
- `cpu_dbgidle`

输出：

- `cb_wfiack`
- `cb_wfeack`
- `cpu_wfireq_rs`
- `cpu_wfereq_rs`
- `sticky_wfxwake`
- `idle_wfireq_o`
- `idle_wfxreq_o`

`idle_wfireq_o` 和 `idle_wfxreq_o` 输出给 `cpu_cmpx`，用于 complex 级判断：

- `idle_wfireq_o = &cpu_wfireq_rs`
- `idle_wfxreq_o = &(cpu_wfireq_rs | cpu_wfereq_rs)`

位置：[verilog/perseus_cb_cpu_idle_ctl.sv:908](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:908)。

### 5.2 per-core flush

端口位置：[verilog/perseus_cb_cpu_idle_ctl.sv:60](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:60)

- `cb_flcore_preq`
- `cb_flcore_pstate`
- `cpu_flcore_paccept`

进入 OFF/EMU 前，本模块请求 `IDLE_FL_OFF`；从 OFF/EMU 回 RUN 时请求 `IDLE_FL_RUN`。

### 5.3 WFX Q-channel

端口位置：[verilog/perseus_cb_cpu_idle_ctl.sv:64](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:64)

- `cb_wfxqreqn`
- `cpu_wfxqacceptn`
- `cpu_wfxqdeny`
- `cpu_sys_wfx_qstate_run`
- `cpu_sys_wfx_qstate_run_ns`
- `wfx_qstate_run_ns`
- `wfe_event_block`

这是 CPU-facing Q-channel，不是 bridge CHI/AXI/ATB 的 Q-channel。bridge 侧 Q-channel 由 `cpu_cmpx` 控制。

### 5.4 thread reset/timer reset

端口位置：[verilog/perseus_cb_cpu_idle_ctl.sv:68](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:68)

- `cpu_sys_timer_reset_reqn`
- `sys_cpu_timer_reset_ackn`
- `cb_thread_nwarmrst`
- `cb_thread_pwrdwn_status`

双线程路径会实例化两个 `perseus_cb_thread_reset_ctl`，位置：[verilog/perseus_cb_cpu_idle_ctl.sv:764](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:764)。

### 5.5 SYS/complex idle P-channel

端口位置：[verilog/perseus_cb_cpu_idle_ctl.sv:74](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:74)

输入：

- `sys_cpu_idle_preq`
- `sys_cpu_idle_pstate`
- `cmpx_idle_complete`
- `cmpx_idle_deny`
- `cmpx_idle_syscoack`

输出：

- `cpu_sys_idle_paccept`
- `cpu_sys_idle_pdeny`
- `idle_cur_pstate`
- `idle_cmpx_accept`

`idle_cmpx_accept` 表示本模块已经推进到需要/允许 `cpu_cmpx` 继续 complex 级动作的阶段，位置：[verilog/perseus_cb_cpu_idle_ctl.sv:697](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:697)。

## 6. 总体数据流

一次 core idle transition 大致如下：

1. `cpu_cmpx` 把某个 core 的 `sys_cpu_idle_preq/sys_cpu_idle_pstate` 转发给本模块。
2. 本模块用 `idle_preq_dly`、`idle_paccept`、`idle_pdeny` 形成内部 `idle_pch_req`。
3. 采样 CPU WFI/WFE request，生成 `wfi_req_vld/wfe_req_vld`。
4. 根据当前 `cur_pstate` 和目标 `idle_pstate`，`pch_state` decode 出 `imm_accept/imm_deny/transition_allowed`。
5. `preq_*_vld` 选择目标 transition。
6. `idle_fsm` 执行 per-core state transition。
7. 对 WFX 路径，等待 WFX Q-channel stopped。
8. 对 EMU/OFF 路径，执行 thread management、flush、TX drain、snoop disconnect、complex powerdown。
9. 完成后 sticky `cpu_sys_idle_paccept`，失败则 sticky `cpu_sys_idle_pdeny`。
10. 成功时更新 `cur_pstate`，输出给 `cpu_cmpx`。

核心判断：

```text
idle_pch_req = idle_preq_dly & ~idle_pdeny & ~idle_paccept
```

位置：[verilog/perseus_cb_cpu_idle_ctl.sv:255](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:255)。

## 7. WFI/WFE request 和 wakeup

WFI/WFE 先打一拍：

```text
cpu_wfireq_rs <= cpu_wfireq
cpu_wfereq_rs <= cpu_wfereq
```

位置：[verilog/perseus_cb_cpu_idle_ctl.sv:257](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:257)。

有效 request：

```text
wfi_req_vld = cpu_wfireq_rs & ~cb_wfiack & ~wfxwake_int & ~block_wfireq_for_rmrreset
wfe_req_vld = cpu_wfereq_rs & ~cb_wfeack & ~wfxwake_int
```

位置：[verilog/perseus_cb_cpu_idle_ctl.sv:266](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:266)。

含义：

- 已经 ack 的 WFI/WFE 不再算新的 request。
- 如果 wakeup 已经到达，不能继续把 WFI/WFE 当低功耗进入条件。
- RMR/warm reset 管理时，部分 WFI request 会被 block。

`sticky_wfxwake` 的目的：

- 如果 wakeup 在 bridge/idle 过渡过程中出现，不能因为下一拍 `cpu_wfxwake` 消失就丢掉。
- 只有 CPU 释放 WFI/WFE request 或 core warm reset logical 才清掉。

相关位置：[verilog/perseus_cb_cpu_idle_ctl.sv:839](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:839)。

## 8. 单线程和双线程差异

双线程 generate 位置：[verilog/perseus_cb_cpu_idle_ctl.sv:278](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:278)

双线程下：

- WFE transition 允许两个 thread 都 WFE，或一个 WFI 一个 WFE。
- WFI transition 要两个 thread 都 WFI。
- EMU/OFF 要两个 thread 都 WFI。
- `idle_pstate[4:3]` 表示目标 thread mask，`cur_pstate[4:3]` 表示当前 thread mask。
- `treq_legal` 判断 RUN 内部 thread mask 变化是否合法。

单线程下：

- `treq_same = 1`，没有 thread mask 管理复杂性。
- `run2emu_vld` 用 `cpu_wfireq_rs[0]` 而不是 `wfi_req_vld[0]`，因为进入 EMU 的处理和 ack/wakeup关系略不同。
- thread reset 逻辑被 stub，`thread_mgmt_done=1`。

设计意图：

- 双线程 core 可以只 powerdown 某些 thread，因此需要 thread mask 和 per-thread reset FSM。
- 单线程 core 没有 thread mask 切换，很多 thread management 可简化。

## 9. P-channel request decode

decode 位置：[verilog/perseus_cb_cpu_idle_ctl.sv:331](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:331)

`pch_state` 由三部分组成：

```text
{idle_pch_req, cur_pstate.cstate, idle_pstate.cstate}
```

它输出：

| 输出 | 含义 |
|---|---|
| `imm_accept` | 当前已经处于目标状态，可以立即 accept |
| `imm_deny` | 这个 transition 非法，应该 deny |
| `transition_allowed` | 允许进入 `idle_fsm` 做实际 transition |

几个关键规则：

- RUN -> WFI/WFE CG/RET 只有在对应 WFI/WFE request 有效、bridge ready 时允许。
- RUN -> EMU/OFF 需要 WFI 和 bridge ready。
- EMU -> OFF 需要 WFI 和更深的 final ready。
- OFF/EMU/WFX -> RUN 是允许的。
- 当前状态等于目标状态时 immediate accept。
- 大量跨 WFX/EMU/OFF 的直接转换被 immediate deny，必须先回 RUN 或走规定路径。

目标 valid 信号位置：[verilog/perseus_cb_cpu_idle_ctl.sv:424](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:424)

```text
preq_run_vld
preq_nochi_vld
preq_off_vld
preq_emu_vld
preq_wfi_cg_vld
preq_wfe_cg_vld
preq_wfi_ret_vld
preq_wfe_ret_vld
```

## 10. `idle_fsm` 主路径

主 FSM 位置：[verilog/perseus_cb_cpu_idle_ctl.sv:442](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:442)

### 10.1 RUN -> WFI/WFE clock gate

路径：

```text
IDLE_FSM_RUN
  -> IDLE_FSM_WFI_CG_BRDG 或 IDLE_FSM_WFE_CG_BRDG
  -> IDLE_FSM_WFI_CG 或 IDLE_FSM_WFE_CG
```

进入条件：

- `preq_wfi_cg_vld` 或 `preq_wfe_cg_vld`
- `cmpx_idle_complete`
- `~cmpx_idle_deny`
- `wfx_qstate_stopped_ns`

如果 complex deny、request 条件失效，或 WFX Q-channel exit，则回 `IDLE_FSM_RUN`。

### 10.2 RUN -> WFI/WFE retention

路径：

```text
IDLE_FSM_RUN
  -> IDLE_FSM_WFI_RET_BRDG 或 IDLE_FSM_WFE_RET_BRDG
  -> IDLE_FSM_WFI_RET 或 IDLE_FSM_WFE_RET
```

和 clock gate 类似，但目标是 retention state。真正的 bridge power group 停止由 `cpu_cmpx` 完成，本模块只要求 per-core WFX 和 state 条件成立。

### 10.3 WFI/WFE -> RUN

路径：

```text
IDLE_FSM_WFI_CG / RET
IDLE_FSM_WFE_CG / RET
  -> IDLE_FSM_RUN
```

条件：

- `preq_run_vld`

这通常由 SYS CPM 在 wakeup 或 power-up 时请求。

### 10.4 RUN -> RUN_NOCHI

路径：

```text
IDLE_FSM_RUN
  -> IDLE_FSM_RUN_NOCHI_BRDG
  -> IDLE_FSM_RUN_NOCHI
```

本模块等 `cmpx_idle_complete`。实际 CHI link deactivate 由 `cpu_cmpx` 通过 `idle_linkdeactivation_req` 控制。

### 10.5 RUN -> EMU/OFF

路径：

```text
IDLE_FSM_RUN
  -> IDLE_FSM_PWRDN_THREAD
  -> IDLE_FSM_CACHE_FLUSH
  -> IDLE_FSM_SNP_DISC
  -> IDLE_FSM_PWRDN
  -> IDLE_FSM_EMU 或 IDLE_FSM_OFF
```

各阶段含义：

| 状态 | 等待什么 |
|---|---|
| `IDLE_FSM_PWRDN_THREAD` | `thread_mgmt_done` |
| `IDLE_FSM_CACHE_FLUSH` | `cpu_flcore_paccept_q & tx_drain_ready` |
| `IDLE_FSM_SNP_DISC` | `~cmpx_idle_syscoack_int & chi_drained`，或 error IRQ 打断 |
| `IDLE_FSM_PWRDN` | `cmpx_idle_complete` 且 `preq_emu_vld_final/preq_off_vld_final` |

这里的顺序很重要：

1. thread 先进入可 powerdown 状态。
2. core flush 请求发出。
3. CHI TX drain 完成。
4. snoop/coherency disconnect 完成。
5. complex 资源 powerdown 完成。
6. core state 才更新成 EMU/OFF。

### 10.6 EMU -> OFF

路径：

```text
IDLE_FSM_EMU
  -> IDLE_FSM_PWRDN_EMU
  -> IDLE_FSM_OFF
```

只在 `preq_off_vld & preq_off_vld_final` 时进入。失败或 complex deny 时留在 EMU。

### 10.7 OFF/EMU -> RUN

路径：

```text
IDLE_FSM_OFF 或 IDLE_FSM_EMU
  -> IDLE_FSM_PWRUP_THREAD
  -> IDLE_FSM_RUN
```

完成条件：

```text
next_flushfsm_state == CPU_FL_STABLE
and thread_mgmt_done
and all wfxwake_int
```

这里要求 wakeup 已经在 WFX/idle 语义上可见，避免 thread 刚恢复但 wakeup 状态还没传播到内部状态机。

## 11. accept/deny 生成

位置：

- accept 条件：[verilog/perseus_cb_cpu_idle_ctl.sv:563](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:563)
- set accept：[verilog/perseus_cb_cpu_idle_ctl.sv:582](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:582)
- set deny：[verilog/perseus_cb_cpu_idle_ctl.sv:604](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:604)

accept 有两类：

| 类别 | 含义 |
|---|---|
| `idle_accept_1` | FSM 做完了实际 transition |
| `idle_accept_2` | 当前状态已经满足目标，immediate accept |

最终 set：

```text
set_idle_paccept =
  idle_pch_req
  & cmpx_idle_complete
  & ~cmpx_idle_deny
  & (idle_accept_1 | idle_accept_2)
```

deny 有两类：

| 类别 | 含义 |
|---|---|
| `idle_deny_1` | 当前 stable 状态 decode 出 immediate deny |
| `idle_deny_2` | transition 中 complex deny、目标条件失效、final ready 不满足 |

accept/deny sticky：

```text
nxt_idle_paccept = idle_preq_dly & (idle_paccept | set_idle_paccept)
nxt_idle_pdeny   = idle_preq_dly & (idle_pdeny   | set_idle_pdeny)
```

所以只要 SYS/complex 还保持 request，响应就保持。这是 P-channel 行为。

debug recovery 会清掉普通 accept/deny：

```text
idle_paccept_dbgr = nxt_idle_paccept & ~sys_cpu_idle_reset_req_sync
idle_pdeny_dbgr   = nxt_idle_pdeny   & ~sys_cpu_idle_reset_req_sync
```

位置：[verilog/perseus_cb_cpu_idle_ctl.sv:607](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:607)。

## 12. 当前状态更新

当前状态寄存器：

- `cur_pstate`
- 输出为 `idle_cur_pstate`

更新位置：[verilog/perseus_cb_cpu_idle_ctl.sv:683](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:683)

更新条件：

```text
idle_pch_success =
  (idle_preq_dly & ~idle_paccept & ~idle_pdeny & nxt_idle_paccept)
  | sys_cpu_idle_reset_req_sync
```

成功 accept 时，`cur_pstate <= idle_pstate`。debug recovery 时强制：

```text
cur_pstate_dbgr = {2'b00, IDLE_C_EMU}
```

含义：

- 普通 transition 只有 accept 时才更新当前状态。
- reset/debug recovery 把当前状态视为 EMU，便于 SYS CPM 和 CPU CMPX 后续按 semi-off/debug recovery 处理。

## 13. per-core flush 和 TX drain

相关位置：

- `flcore_preq_new`：[verilog/perseus_cb_cpu_idle_ctl.sv:642](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:642)
- flush FSM：[verilog/perseus_cb_cpu_idle_ctl.sv:649](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:649)
- `tx_drain_request`：[verilog/perseus_cb_cpu_idle_ctl.sv:647](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:647)

逻辑：

```text
if current flcore pstate is RUN:
  request OFF when idle_fsm == CACHE_FLUSH
else:
  request RUN when idle_fsm == PWRUP_THREAD or RUN
```

flush FSM：

```text
CPU_FL_STABLE
  -> CPU_FL_PREQUEST
  -> CPU_FL_PACCEPT
  -> CPU_FL_PCOMPLETE
  -> CPU_FL_STABLE
```

`flcore_paccept_final` 不只是 `cpu_flcore_paccept_q`，OFF 方向还要求：

- `~cmpx_idle_syscoack_int`
- `cpu_intfidle | err_irq_active`
- `tx_drain_ready`

`tx_drain_request = cpu_flcore_paccept_q`，意思是 core flush 接受后才要求 CHI TX drain。

为什么这样：

- flush request 和 TX drain 必须有顺序。
- flush accept 表示 CPU 已接受 core flush pstate 请求，但 bridge 仍要确认 TX channel drain。
- 如果 error IRQ 出现，某些等待可以提前转入 powerdown/恢复路径，避免卡死。

## 14. thread reset / timer reset

双线程逻辑位置：[verilog/perseus_cb_cpu_idle_ctl.sv:701](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:701)

双线程下有两类 thread reset request：

| 信号 | 含义 |
|---|---|
| `pwc_thread_reset_req` | power controller 触发的 thread powerdown/up 管理 |
| `rmr_thread_reset_req` | CPU `cpu_warmrstreq` 触发的 warm reset request |

`pwc_thread_reset_req`：

- 在 `IDLE_FSM_PWRDN_THREAD` 或 `IDLE_FSM_THREAD_MGMT` 中，根据目标 thread mask 和当前 thread mask set/clear。
- debug recovery 时强制置位。

`rmr_thread_reset_req`：

- 来自 `cpu_warmrstreq & cpu_wfireq_rs & ~cb_wfiack`。
- 保持到 `thread_reset_ack`。

本模块实例化两个 `perseus_cb_thread_reset_ctl`：

- thread0：[verilog/perseus_cb_cpu_idle_ctl.sv:764](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:764)
- thread1：[verilog/perseus_cb_cpu_idle_ctl.sv:782](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:782)

`perseus_cb_thread_reset_ctl` 本身位置：[verilog/perseus_cb_thread_reset_ctl.sv:23](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:23)

它的 FSM 顺序：

```text
THREAD_RST_DEASSERT
  -> TIMER_RST_ASSERT
  -> THREAD_RST_ASSERT
  -> THREAD_RST_COMPLETE
  -> THREAD_SAMPLE_CONFIG
  -> TIMER_RST_DEASSERT
  -> THREAD_RST_DEASSERT
```

状态定义位置：[verilog/perseus_cb_thread_reset_ctl.sv:45](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_thread_reset_ctl.sv:45)。

关键输出：

- `thread_nwarmrst`
- `thread_pwrdwn_status`
- `timer_reset_reqn`
- `thread_reset_ack`
- `thread_reset_done`
- `sample_config_req`

本篇只把它作为 `cpu_idle_ctl` 的子功能边界。后续如果要细读 thread reset，可以单独拆 `perseus_cb_thread_reset_ctl.sv`。

## 15. WFI/WFE ack

ack 逻辑位置：[verilog/perseus_cb_cpu_idle_ctl.sv:826](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:826)

`cb_wfiack` set 条件：

```text
cpu_wfireq_rs
& ~cb_wfiack
& idle_fsm == RUN
& cb_wfxqreqn_nxt
& wfxwake_int
& ~cpu_warmrstreq
& thread_ready
```

`cb_wfeack` 类似，但不要求 `~cpu_warmrstreq`。

ack 保持条件：

```text
cb_wfiack holds while cpu_wfireq_rs remains high
cb_wfeack holds while cpu_wfereq_rs remains high
```

含义：

- ack 不是在进入 WFI/WFE 低功耗时立刻给，而是在 wakeup 条件可见、FSM 回到 RUN 时确认。
- 这样 CPU thread 能看到一次完整的 WFI/WFE 请求/唤醒握手。

## 16. pactive 和 SYS 可见 sideband

相关位置：

- `nxt_idle_pactive_run`：[verilog/perseus_cb_cpu_idle_ctl.sv:870](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:870)
- 输出连接：[verilog/perseus_cb_cpu_idle_ctl.sv:1126](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:1126)

重要输出：

| 输出 | 含义 |
|---|---|
| `cpu_sys_idle_pactive_run` | core 仍需要/可能需要 RUN |
| `cpu_sys_idle_pactive_warmrst` | 单线程 warm reset active 提示 |
| `cpu_sys_idle_wfireqn` | 低有效 WFI request mirror |
| `cpu_sys_idle_wfereq` | WFE request mirror |
| `cpu_sys_idle_dbgnopwrdwn` | debug no powerdown 汇总 |
| `cpu_sys_idle_reset_ack` | 对 SYS idle reset request 的 ack |
| `idle_in_wfx_ret` | 当前处于 WFI/WFE retention |
| `idle_axist_off_noret` | AXI-stream 侧可见的 OFF/non-retention 状态 |
| `idle_axist_semioff_noret` | AXI-stream 侧可见的 EMU/semi-off 状态 |
| `idle_axist_dbgrecov` | debug recovery 相关 AXI-stream sideband |

这些信号供 SYS CPM、AXI-stream control、CPU CMPX 判断低功耗能力和 wakeup 状态。

## 17. 本地 clock gate

本模块有一个本地 gated clock `clk_p`，位置：[verilog/perseus_cb_cpu_idle_ctl.sv:916](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:916)

enable 条件：

```text
pwrctl_rcg_en =
  all WFI/WFE req or ack active
  or sys_cpu_idle_reset_req_sync
  or force_rcg_enable
```

`clk_p` 用于更新：

- `idle_pactive_run`
- `idle_pactive_warmrst`
- `idle_dbgnopwrdwn`

为什么这样做：

- 这些输出与低功耗控制相关，但不需要在完全 idle 时持续翻转。
- 有 WFI/WFE/reset/force 时打开 clock，平时降低动态功耗。

## 18. WFX Q-channel FSM

仅 `CMPXABLE == 1` 时启用，位置：[verilog/perseus_cb_cpu_idle_ctl.sv:926](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:926)

关键状态路径：

正常 run：

```text
CPU_WFX_QRUN
```

进入 WFX：

```text
CPU_WFX_QRUN
  -> CPU_WFX_QREQUEST
  -> CPU_WFX_QSTOPPED
```

从 stopped 回 run：

```text
CPU_WFX_QSTOPPED
  -> CPU_WFX_CLKSTOP
  -> CPU_WFX_CLKRUN
  -> CPU_WFX_QEXIT
  -> CPU_WFX_QRUN_NOACK
  -> CPU_WFX_QRUN
```

deny/continue：

```text
CPU_WFX_QREQUEST
  -> CPU_WFX_QCONTINUE
  -> CPU_WFX_QRUN_NOACK
```

reset/EMU 特殊路径：

```text
CPU_WFX_LOGRESET
CPU_WFX_EMU_ENTRY
CPU_WFX_EMU_RESET
```

关键信号：

| 信号 | 含义 |
|---|---|
| `cb_wfxqreqn_int` | 输出给 CPU 的 Q-channel request，低有效 |
| `cpu_wfxqacceptn_q` | 采样后的 acceptn |
| `cpu_wfxqdeny_q` | 采样后的 deny |
| `wfx_qstate_stopped_ns` | 下一状态是否 stopped/clock-stopped |
| `wfx_qstate_run_ns` | 下一状态是否 run |
| `wfx_qstate_exit` | 正在退出 WFX |
| `wfe_event_block` | Q-channel 非 run 时阻断 WFE event |

`wfe_event_block` 位置：[verilog/perseus_cb_cpu_idle_ctl.sv:935](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:935)

为什么需要 WFE event block：

- WFE 等待事件时，如果 CPU WFX Q-channel 正处于 stopped/request/exit，中间事件可能打断低功耗协议。
- block 信号让 event path 知道当前不能直接把 WFE event 当普通唤醒传播。

`CMPXABLE == 0` 时，WFX Q-channel 相关信号被 tie-off，位置：[verilog/perseus_cb_cpu_idle_ctl.sv:1091](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:1091)。

## 19. debug recovery / reset 覆盖

本模块对 `sys_cpu_idle_reset_req` 的处理很直接：

```text
sys_cpu_idle_reset_req_sync = sys_cpu_idle_reset_req
```

位置：[verilog/perseus_cb_cpu_idle_ctl.sv:250](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:250)。

当 reset request 有效：

- `idle_paccept` 和 `idle_pdeny` 被清掉。
- `idle_fsm` 强制为 `IDLE_FSM_EMU`。
- `cur_pstate` 强制更新为 `IDLE_C_EMU`。
- flush FSM 回到 `CPU_FL_STABLE`。
- `idle_reset_ack` 返回给 SYS。
- WFX Q-channel 进入 EMU reset 相关路径。

关键位置：

- debug 覆盖 idle FSM：[verilog/perseus_cb_cpu_idle_ctl.sv:607](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:607)
- flush FSM reset 覆盖：[verilog/perseus_cb_cpu_idle_ctl.sv:671](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:671)
- WFX EMU reset：[verilog/perseus_cb_cpu_idle_ctl.sv:956](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_idle_ctl.sv:956)

为什么强制到 EMU：

- debug recovery/warm reset 属于非普通 RUN/WFX/OFF 请求。
- EMU/semi-off 是更适合承接 reset recovery 的中间语义。
- 这样 SYS CPM 和 CPU CMPX 能用已有 EMU/DBGRECOV 路径继续处理，而不需要新增一套 per-core reset state。

## 20. 为什么这样写

### 20.1 P-channel decode 和 FSM 分离

`casez(pch_state)` 先判断 transition 是否合法，再由 `idle_fsm` 做动作。

好处：

- 合法性集中，能清楚看到哪些状态转换 immediate deny。
- FSM 只处理真正允许的过渡路径。
- immediate accept 和 transition accept 分开，避免重复进入复杂路径。

### 20.2 WFX Q-channel 独立 FSM

WFX Q-channel 有自己的 request/accept/deny/continue/logreset/emu reset 语义。如果塞进 `idle_fsm`，主 FSM 会变得非常难读。

独立后：

- `idle_fsm` 只关心 `wfx_qstate_stopped_ns` 和 `wfx_qstate_exit`。
- Q-channel 细节在 `wfx_qstate` 内处理。

### 20.3 flush 和 TX drain 独立 FSM

OFF/EMU 前，CPU flush 和 CHI TX drain 必须有顺序：

```text
core accepts flush request -> TX drain request -> tx_drain_ready
```

用独立 `flushfsm_state` 可以让 `idle_fsm` 只等待“flush FSM 是否完成”，而不用嵌入所有 handshake 细节。

### 20.4 双线程单独 generate

双线程需要处理：

- 目标 thread mask。
- 当前 thread mask。
- 每 thread powerdown/warm reset。
- timer reset ack。
- sample config 协调。

单线程没有这些组合复杂性，所以直接 stub 更清晰。

## 21. 收益和取舍

收益：

- per-core idle 行为和 complex resource sequencing 解耦。
- WFI/WFE、RUN_NOCHI、EMU/OFF、debug recovery 都有明确状态路径。
- WFX Q-channel 和 core flush 分离，降低主 FSM 复杂度。
- 双线程 thread reset 能按 thread mask 精细管理。
- P-channel accept/deny 保持符合协议。

取舍：

- FSM 多：`idle_fsm`、`wfx_qstate`、`flushfsm_state`、thread reset FSM 同时影响结果。
- 波形调试必须同时看 `cmpx_idle_complete/deny`，否则会误判 idle FSM 卡住。
- `CMPXABLE` 为 0 时 WFX Q-channel tie-off，和 `CMPXABLE` 为 1 的波形差异很大。
- debug reset 会强制覆盖普通路径，容易让普通 transition 看起来“跳状态”。

## 22. 最终硬件行为

RUN 状态：

- 等待 SYS/complex request。
- 采样 WFI/WFE。
- 维护 `cb_wfiack/cb_wfeack` 和 wakeup sticky。
- 输出 `cpu_sys_idle_pactive_run` 表示是否还需要 RUN。

进入 WFI/WFE CG/RET：

- 确认 WFI/WFE request 有效。
- 请求/等待 WFX Q-channel stop。
- 等 `cpu_cmpx` 完成 bridge 侧 clock/power 操作。
- 成功后进入对应 WFI/WFE idle state 并返回 accept。

进入 RUN_NOCHI：

- 等 `cpu_cmpx` 完成 CHI link deactivate。
- 成功后进入 `IDLE_FSM_RUN_NOCHI`。

进入 EMU/OFF：

- 先做 thread management。
- 再请求 core flush。
- flush accept 后请求 TX drain。
- 等 snoop/coherency disconnect。
- 等 complex powerdown 完成。
- 成功后进入 EMU/OFF 并返回 accept。

退出 OFF/EMU：

- 恢复 thread。
- 请求 flush pstate 回 RUN。
- 等 flush FSM stable 和 wakeup 条件。
- 返回 RUN 并 accept。

debug recovery：

- 强制 idle FSM 和当前 state 进入 EMU 语义。
- 清普通 P-channel accept/deny。
- 返回 reset ack。
- WFX Q-channel 进入 reset/EMU 路径。

## 23. 建议波形观察点

SYS/complex P-channel：

```text
sys_cpu_idle_preq
sys_cpu_idle_pstate.cstate
sys_cpu_idle_pstate.cthread
idle_preq_dly
idle_pch_req
cpu_sys_idle_paccept
cpu_sys_idle_pdeny
cmpx_idle_complete
cmpx_idle_deny
idle_cmpx_accept
```

idle FSM：

```text
idle_fsm
nxt_idle_fsm
cur_pstate
idle_pstate
pch_state
transition_allowed
imm_accept
imm_deny
preq_run_vld
preq_nochi_vld
preq_wfi_cg_vld
preq_wfe_cg_vld
preq_wfi_ret_vld
preq_wfe_ret_vld
preq_emu_vld
preq_off_vld
preq_emu_vld_final
preq_off_vld_final
```

WFI/WFE/wakeup：

```text
cpu_wfireq
cpu_wfereq
cpu_wfireq_rs
cpu_wfereq_rs
wfi_req_vld
wfe_req_vld
cpu_wfxwake
sticky_wfxwake
wfxwake_int
cb_wfiack
cb_wfeack
idle_wfireq_o
idle_wfxreq_o
```

WFX Q-channel：

```text
wfx_qstate
wfx_qstate_nxt
cb_wfxqreqn
cpu_wfxqacceptn
cpu_wfxqacceptn_q
cpu_wfxqdeny
cpu_wfxqdeny_q
wfx_qstate_stopped_ns
wfx_qstate_run_ns
wfx_qstate_exit
wfe_event_block
```

flush/TX drain/coherency：

```text
flushfsm_state
next_flushfsm_state
cb_flcore_preq
cb_flcore_pstate
cpu_flcore_paccept
cpu_flcore_paccept_q
tx_drain_request
tx_drain_ready
cmpx_idle_syscoack_int
chi_drained
```

thread reset：

```text
pwc_thread_reset_req
rmr_thread_reset_req
thread_ready
thread_mgmt_done
thread_reset_ack
thread_reset_done
cpu_sys_timer_reset_reqn
sys_cpu_timer_reset_ackn_sync
cb_thread_nwarmrst
cb_thread_pwrdwn_status
```

debug/reset:

```text
sys_cpu_idle_reset_req
sys_cpu_idle_reset_req_sync
idle_reset_ack
idle_paccept_dbgr
idle_pdeny_dbgr
idle_fsm_dbgr
cur_pstate_dbgr
wfx_emureset
wfx_logreset
```

## 24. 自检问题

1. `perseus_cb_cpu_idle_ctl` 和 `perseus_cb_cpu_cmpx` 的职责边界是什么？
2. 为什么 `idle_pch_req` 要排除已经置位的 `idle_paccept/idle_pdeny`？
3. `wfi_req_vld` 为什么要屏蔽 `wfxwake_int`？
4. 双线程下为什么 RUN -> WFE 允许 WFI/WFE 混合，而 RUN -> WFI 要两个 thread 都 WFI？
5. 为什么 EMU/OFF 要求 WFI，而不是 WFE？
6. `casez(pch_state)` 为什么把 immediate accept、immediate deny 和 transition allowed 分开？
7. WFI/WFE bridge state 为什么还要看 `wfx_qstate_stopped_ns`？
8. RUN -> OFF 为什么要经过 `PWRDN_THREAD -> CACHE_FLUSH -> SNP_DISC -> PWRDN`？
9. `tx_drain_request` 为什么来自 `cpu_flcore_paccept_q`？
10. `idle_cmpx_accept` 表示什么？它为什么不是最终 `cpu_sys_idle_paccept`？
11. 双线程 `pwc_thread_reset_req` 和 `rmr_thread_reset_req` 的区别是什么？
12. `cb_wfiack` 为什么要等 `wfxwake_int` 和 `thread_ready`？
13. `wfe_event_block` 为什么和 WFX Q-channel run/stopped 状态有关？
14. debug recovery 为什么把 `idle_fsm` 和 `cur_pstate` 强制到 EMU 语义？
15. `CMPXABLE=0` 时 WFX Q-channel tie-off 对调试波形有什么影响？

## 25. 本模块学习边界

本篇已经完成：

- `perseus_cb_cpu_idle_ctl` 的 per-core 定位。
- WFI/WFE request、ack、sticky wakeup。
- P-channel request decode。
- `idle_fsm` 的 RUN/WFX/RUN_NOCHI/EMU/OFF/powerup 主要路径。
- per-core flush 和 TX drain handshake。
- 双线程 thread reset/timer reset 的边界。
- WFX Q-channel FSM 的关键行为。
- debug recovery 对 idle FSM、flush FSM、WFX Q-channel 的覆盖。

还没有展开：

- `perseus_cb_thread_reset_ctl.sv` 的完整计数器和 timer reset 时序。
- `tx_drain_ready` 在 CHI async channel 中如何产生。
- WFE event path 如何使用 `wfe_event_block`。
- AXI-stream 侧如何使用 `idle_axist_off_noret/idle_axist_semioff_noret/idle_axist_dbgrecov`。

下一篇建议回到学习路线的 CDC 基础，拆 `perseus_cb_async_tx.sv` 和 `perseus_cb_async_rx.sv`，因为 CPU low-power 的 flush/drain 最终依赖 async FIFO 是否安全清空。
