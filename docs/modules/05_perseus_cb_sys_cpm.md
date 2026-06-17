# 05 - perseus_cb_sys_cpm

本篇学习 `verilog/perseus_cb_sys_cpm.sv`。

结论：`perseus_cb_sys_cpm` 是每个 core 自己的 SYS half core power manager。上一模块 `perseus_cb_sys_cmpx` 负责 complex 级仲裁和聚合，本模块负责“某一个 core 的真实低功耗状态机”：接收 system P-channel 请求，观察 CPU half idle/WFI/WFE/IRQ/NEON/timer/reset 信号，决定能不能从 ON 进入 FUNCRET/FULLRET/EMU/OFF/DBGRECOV/WARMRST，并向 CPU half 发起 idle P-channel 请求，最后返回 `cb_corepaccept/cb_corepdeny/cb_corepactive`。

它不是 CPU core 本体，也不是 async bridge 数据通路。它是低功耗控制器，核心价值是把外部 power controller 的粗粒度 core P-state 请求，转化为内部 CPU half 能理解的 idle state、reset、clock enable、retention entry 条件和 pactive 能力提示。

## 1. 模块定位

源码位置：

- module 声明：[verilog/perseus_cb_sys_cpm.sv:21](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:21)
- 参数和端口：[verilog/perseus_cb_sys_cpm.sv:23](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:23)
- retention enable/ready 逻辑：[verilog/perseus_cb_sys_cpm.sv:364](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:364)
- `cb_corepactive` 生成：[verilog/perseus_cb_sys_cpm.sv:516](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:516)
- P-channel 请求译码和合法性条件：[verilog/perseus_cb_sys_cpm.sv:548](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:548)
- 主 `cpm_fsm`：[verilog/perseus_cb_sys_cpm.sv:603](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:603)
- `paccept/pdeny/preq` 寄存器：[verilog/perseus_cb_sys_cpm.sv:913](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:913)
- static config FSM：[verilog/perseus_cb_sys_cpm.sv:948](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:948)
- warm reset FSM：[verilog/perseus_cb_sys_cpm.sv:1005](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1005)
- auto idle pstate 选择：[verilog/perseus_cb_sys_cpm.sv:1072](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1072)
- internal idle P-channel：[verilog/perseus_cb_sys_cpm.sv:1165](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1165)
- NEON/VPU Q 简化 FSM：[verilog/perseus_cb_sys_cpm.sv:1238](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1238)
- CDC 同步和最终输出：[verilog/perseus_cb_sys_cpm.sv:1293](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1293)

它由 `perseus_cb_sys_cmpx` 在 generate 中按 core 实例化，位置：[verilog/perseus_cb_sys_cmpx.sv:310](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:310)。

## 2. 解决什么问题

外部 power controller 只会通过 P-channel 请求某个 core 到某个 `core_pstate_t`。但真实硬件不能直接把 core 断电或进 retention，需要满足很多条件：

- CPU half 当前是不是 RUN/WFI/WFE/EMU/OFF。
- 是否有 WFX wakeup。
- 是否有 snoop stall，不能在敏感窗口进入低功耗。
- thread 是否允许 powerdown。
- NEON/Advanced SIMD 是否允许 retention。
- retention 条件是否持续足够长。
- internal idle P-channel 是否 accept 或 deny。
- VPU/NEON Q-channel 是否已经 stop。
- CRG reset、VPU reset 同步是否完成。
- debug recovery 或 warm reset 是否正在强制介入。

`perseus_cb_sys_cpm` 的职责就是把这些条件组合成一个可握手、可回退、可观测的状态机。

最终结果：

- 如果请求合法且内部动作完成，对外置 `cb_corepaccept`。
- 如果请求不合法或 internal idle 拒绝，对外置 `cb_corepdeny`。
- 如果当前能力或唤醒原因变化，对外更新 `cb_corepactive[17:0]`。
- 如果 CPU half 需要换 idle state，对内置 `sys_cpu_idle_preq` 和 `sys_cpu_idle_pstate`。
- 如果要 debug recovery/warm reset，对内置 `sys_cpu_idle_reset_req`、`ncorereset_int`、`sys_cpu_discacheinvld`。

## 3. 参数

参数位置：[verilog/perseus_cb_sys_cpm.sv:23](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:23)

| 参数 | 作用 |
|---|---|
| `CMPXABLE` | complex 能力参数。本模块中没有直接参与主要组合逻辑，更多是保持与上层参数化接口一致 |
| `ADVSIMD_RET_EN` | 是否允许 Advanced SIMD/NEON function retention |
| `SYNC_LEVELS` | CPU half 到 SYS half sideband 同步级数 |
| `NUM_THREADS` | core thread 数。1 线程和 2 线程在 WFX、thread active、timer reset 上走不同 generate |

## 4. 关键类型

### 4.1 `core_pstate_t`

定义位置：[verilog/perseus_cb_pkg.sv:430](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:430)

```text
core_pstate_t {
  pthread[1:0]
  pstate: cpm_pstate_t
}
```

外部请求不只是要求 core 到 ON/OFF，也可能指定 thread mask。`pthread` 对多线程 core 很重要，因为 CPM 要判断目标 thread state 是否和当前 `cur_idle_tstate` 匹配。

### 4.2 `cpm_pstate_t`

定义位置：[verilog/perseus_cb_pkg.sv:45](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:45)

```text
CPM_P_OFF
CPM_P_EMUOFF
CPM_P_FULLRET
CPM_P_FUNCRET
CPM_P_ON
CPM_P_WARMRST
CPM_P_DBGRECOV
```

这些是对外可见的粗状态。主 FSM 编码的高 4 bit 就是当前粗状态。

### 4.3 `cpm_fsm_t`

定义位置：[verilog/perseus_cb_pkg.sv:62](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:62)

`cpm_fsm_t` 是本模块最核心的状态类型。它把粗状态和过渡状态放在同一个 8 bit enum 中。例如：

- `CPM_ON`
- `CPM_ON2FUNCRET`
- `CPM_FUNCRET`
- `CPM_FUNCRET2ON`
- `CPM_ON2OFF`
- `CPM_ON2OFFINTRLCK`
- `CPM_OFF`
- `CPM_OFF2ONINTRLCK`
- `CPM_OFF2ON`
- `CPM_DBGRECOV`
- `CPM_WARMRST`

源码用 `assign cur_cpm_pstate[3:0] = cpm_fsm[7:4]` 提取高 4 bit，位置：[verilog/perseus_cb_sys_cpm.sv:927](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:927)。

这样设计的好处是：

- transition state 仍然能天然归属到一个粗 P-state。
- 上层 `perseus_cb_sys_cmpx` 聚合 complex P-state 时不用理解所有中间状态。
- P-channel accept 可以等内部动作完成后再返回，但 `cpm_cur_pstate` 仍可持续表达当前电源域大类。

### 4.4 `cpu_pstate_t` / `idle_pstate_t`

定义位置：[verilog/perseus_cb_pkg.sv:425](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:425)

```text
cpu_pstate_t {
  cthread[1:0]
  cstate: idle_pstate_t
}
```

`idle_pstate_t` 包括：

- `IDLE_C_OFF`
- `IDLE_C_EMU`
- `IDLE_C_WFI_CG`
- `IDLE_C_WFI_RET`
- `IDLE_C_WFE_CG`
- `IDLE_C_WFE_RET`
- `IDLE_C_RUN`
- `IDLE_C_RUN_NOCHI`

这是 CPM 发给 CPU half idle controller 的内部状态，不等同于外部 core P-state。外部 P-state 是“系统希望 core 处于什么电源等级”，内部 idle pstate 是“CPU half 现在应该运行、WFI clock-gate、WFI retention、WFE retention、EMU、OFF，还是 RUN_NOCHI”。

## 5. 端口分组

### 5.1 时钟和复位

端口位置：[verilog/perseus_cb_sys_cpm.sv:31](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:31)

- `periphclk`: SYS half 控制主时钟。
- `nsysporeset`: SYS power-on reset，低有效。
- `nsysreset`: SYS reset，低有效。
- `sysreset_core_logical`: core logical reset 指示，用于 timer reset request。
- `sysporeset_core_logical`: core POR logical reset，用于 static config FSM。
- `sys_dftcgen`: DFT clock gate enable。
- `force_rcg_enable`: 强制相关 gated clock 打开。

### 5.2 外部 core P-channel

端口位置：[verilog/perseus_cb_sys_cpm.sv:39](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:39)

- `sys_corepreq`: 外部请求有效。
- `sys_corepstate`: 外部目标 P-state 和 thread mask。
- `cb_corepaccept`: 请求成功。
- `cb_corepdeny`: 请求拒绝。
- `cb_corepactive[17:0]`: 当前 core 可唤醒/可支持能力提示。
- `cpm_cur_pstate`: 当前 CPM 粗状态，给上层 complex 聚合用。

### 5.3 CPU half idle P-channel

端口位置：[verilog/perseus_cb_sys_cpm.sv:49](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:49)

- `sys_cpu_idle_preq`: CPM 向 CPU half idle controller 发请求。
- `sys_cpu_idle_pstate`: 目标 internal idle state。
- `cpu_sys_idle_paccept`: CPU half 接受 internal idle state 切换。
- `cpu_sys_idle_pdeny`: CPU half 拒绝 internal idle state 切换。

这是本模块内部动作的关键 handshake。很多外部 P-channel 请求并不能直接 accept，必须先让 CPU half idle state 切换完成。

### 5.4 WFI/WFE/WFX 和 wakeup

端口位置：[verilog/perseus_cb_sys_cpm.sv:54](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:54)

- `cpu_sys_idle_pactive_run`: CPU half 表示需要 RUN。
- `cpu_sys_idle_wfireqn`: 每线程 WFI request，低有效，所以模块内部取反为 `idle_wfireq`。
- `cpu_sys_idle_wfereq`: 每线程 WFE request，高有效。
- `cpu_sys_wfx_qstate_run`: WFX Q-state 是否处于 run。
- `sys_wfx_wakeup`: SYS side wakeup，阻止继续进入 WFX retention。

### 5.5 retention control

端口位置：[verilog/perseus_cb_sys_cpm.sv:64](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:64)

- `tm0_pwr_ctlr`、`tm1_pwr_ctlr`: timer/power control register mirror，提供 core powerdown enable、WFI/WFE retention control、NEON retention control。
- `tm_simd_ret_ctrl_change`: SIMD retention control 正在变化，不能进入 NEON retention。
- `tm_cntvalueb`: retention counter 的时间基准。
- `cpm_funcret_allowed`: 输出给上层，表示 function retention 能力允许。
- `wfx_ret_allowed`: WFX retention 是否由寄存器配置允许。

### 5.6 reset/debug/CRG/timer/IRQ

端口位置：[verilog/perseus_cb_sys_cpm.sv:72](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:72)

- `crg_reset_sync_done`: CRG reset sequence 完成。
- `vpureset_sync_done`: VPU reset sequence 完成。
- `crg_blankreq_sync`: CRG 请求 core 进入 non-RUN 以便 blank/clock 操作。
- `cpm_blankack`: CPM 对 blank request 的 ack。
- `sys_cpu_discacheinvld`: debug recovery 时触发 discache invalidate。
- `cpm_archcgen`: 给 CPU/architecture 相关逻辑的 clock enable。
- `ncorereset_int`: 内部 core reset，低有效。
- `cpm_tmresetreq`: timer reset request。
- `cb_nfaultirq`、`cb_nerrirq`: fault/err irq 的低有效输出。

## 6. 总体数据流

一次典型外部 P-channel 请求路径如下：

1. 上层 `perseus_cb_sys_cmpx` 选择某个 core，把 `sys_corepreq/sys_corepstate` 送入本模块。
2. 本模块在 gated `cpm_clk` 下锁存 `cpm_preq <= sys_corepreq`。
3. 当 `cpm_pch_req` 成立时，说明外部 P-channel 正在请求、当前没有 accept/deny、internal idle P-channel 稳定、没有 warm reset in progress。
4. 根据 `sys_corepstate.pstate` 生成 `preq_on/preq_nret/preq_cret/preq_emu/preq_off/preq_dbgr/preq_warmrst`。
5. 根据当前 `cpm_fsm`、`idle_cur_pstate`、`nxt_cpm_pactive`、thread mask、retention ready 等条件，生成 `on2nret_vld/on2cret_vld/...`。
6. 主 FSM 进入对应 transition state。
7. transition state 可能发起 internal idle P-channel、NEON/VPU Q request、coreonreq、idle reset request 或 warm reset sequence。
8. 内部动作完成后置 `set_cpm_paccept`，或内部动作失败后置 `set_cpm_pdeny`。
9. `cb_corepaccept/cb_corepdeny` 对外响应。

关键点：外部 P-channel 和内部 idle P-channel 是两层协议。外部请求能否 accept，取决于内部 idle side 是否能进入目标状态。

## 7. retention enable 和 ready

### 7.1 两线程路径

两线程 generate 位置：[verilog/perseus_cb_sys_cpm.sv:364](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:364)

`neon_ret_allowed`：

```text
ADVSIMD_RET_EN != 0
and ((tm0_pwr_ctlr[12:10] != 0) or thread0 not active)
and ((tm1_pwr_ctlr[12:10] != 0) or thread1 not active)
```

意思是：只有启用 Advanced SIMD retention，并且每个当前需要考虑的 thread 都配置了 NEON retention 控制，才允许 function retention。若某个 thread 当前不活跃，则它不阻塞允许条件。

`wfx_ret_allowed`：

```text
(thread0 WFI/WFE 对应 ret enable 或 thread0 not active)
and
(thread1 WFI/WFE 对应 ret enable 或 thread1 not active)
```

两线程场景必须保证所有需要保留的活跃 thread 都有合法 retention 配置。这样避免一个 thread 可以 retention，另一个 thread 不能 retention，却把整个 core 推入不一致状态。

### 7.2 单线程路径

单线程 generate 位置：[verilog/perseus_cb_sys_cpm.sv:395](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:395)

单线程只看 `tm0_pwr_ctlr`：

- `tm0_pwr_ctlr[12:10]`: NEON retention control。
- `tm0_pwr_ctlr[9:7]`: WFE retention control。
- `tm0_pwr_ctlr[6:4]`: WFI retention control。
- `tm0_pwr_ctlr[0]`: core powerdown enable。

### 7.3 retention counter

WFX 和 NEON retention 不会在条件刚满足的第一拍就立即 ready，而是通过 `perseus_cb_cpm_ret_cntr` 等待一段由 `ret_ctl` 编码的时间。

实例位置：

- WFX counter：[verilog/perseus_cb_sys_cpm.sv:444](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:444)
- NEON counter：[verilog/perseus_cb_sys_cpm.sv:454](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:454)
- counter 模块：[verilog/perseus_cb_cpm_ret_cntr.sv:25](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpm_ret_cntr.sv:25)

`perseus_cb_cpm_ret_cntr` 的行为：

- `conditions_met` 第一次成立时，锁存 `cntvalueb + delay` 作为 target。
- 只要条件持续成立，等待 `cntvalueb` 到达 target。
- 到达后 `ret_cntr_rdy=1`。
- 如果条件中途消失，FSM 回到 IDLE。
- `force_rdy` 可以强制 ready，NEON counter 用 `wfx_ret_rdy` 作为 force。

为什么这么做：

- 避免 CPU 短暂 WFI/WFE 抖动就立刻进入 retention。
- retention entry 有代价，必须等空闲持续一定时间才划算。
- 通过 timer 控制寄存器调节不同场景的 entry latency。

### 7.4 ready 条件

位置：[verilog/perseus_cb_sys_cpm.sv:422](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:422)

`wfx_ret_conditions_met` 要求：

- retention 配置允许。
- 当前 idle state 是 WFI 或 WFE。
- 没有 wakeup。
- CPU half 没有要求 run。
- 没有 core powerdown request。
- internal idle P-channel 稳定。
- 没有 snoop stall。

`wfx_ret_rdy` 在 counter ready 后还会再次检查 wakeup/run/snoop stall，避免 ready 后条件已经失效。

`neon_ret_conditions_met` 要求：

- NEON retention 配置允许。
- SIMD retention control 没在变化。
- `neon_qactive` 为 0，表示 NEON 没有 active。
- 没有 core powerdown request。
- 没有 warm reset in progress。

`neon_ret_rdy` 允许两种路径：

- NEON counter ready 且 NEON inactive。
- WFX retention 已 ready，直接允许 NEON retention ready。

这说明 WFX retention 是更强的空闲证据，可以推动 NEON retention 也 ready。

## 8. `cb_corepactive` 生成

相关位置：[verilog/perseus_cb_sys_cpm.sv:516](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:516)

内部先生成 4 bit `cpm_pactive` 和 2 bit `cpm_tactive`，最后拼成 18 bit `cb_corepactive`：

```text
cb_corepactive[17] = cpm_tactive[1]
cb_corepactive[16] = cpm_tactive[0]
cb_corepactive[8]  = cpm_pactive[3]
cb_corepactive[7]  = cpm_pactive[2]
cb_corepactive[5]  = cpm_pactive[1]
cb_corepactive[1]  = cpm_pactive[0]
others             = 0
```

拼接位置：[verilog/perseus_cb_sys_cpm.sv:1451](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1451)

`internal_pactive_sel = {warmrst_force_cpm_on, core_pwrdn_req_eff, neon_in_ret, wfx_ret_rdy, neon_ret_rdy}`。

优先级含义：

- warm reset 强制 CPM 认为 ON 相关能力 active，防止外部继续把 core 推深睡。
- core powerdown request 有效时，pactive 主要反映 IRQ/debug no powerdown。
- NEON 已在 retention 时，根据 WFX/NEON retention ready 决定更深状态是否可用。
- 正常情况下，把 ON、NEON retention allowed、WFX retention enabled、debug no powerdown 等能力反映到 pactive。

为什么寄存：

- `cpm_pactive` 是对外 P-channel sideband，直接组合输出会把 CPU idle/WFX/IRQ 等异步同步后的毛刺和复杂组合路径暴露出去。
- 只有当 next 值变化时才更新，减少无意义翻转。

## 9. 外部 P-channel 请求译码

请求成立条件位置：[verilog/perseus_cb_sys_cpm.sv:548](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:548)

```text
cpm_pch_req =
  cpm_preq
  and not cpm_pdeny
  and not cpm_paccept
  and idle_pch_stable
  and not warm_reset_in_progress
```

这条线非常关键。它说明本模块不会在以下情况下启动新动作：

- 已经对当前外部请求 accept。
- 已经对当前外部请求 deny。
- 内部 idle P-channel 仍忙。
- warm reset sequence 还没结束。

`preq_*` 是对 `sys_corepstate.pstate` 的 one-hot 译码：

- `preq_on`
- `preq_nret`: target `CPM_P_FUNCRET`
- `preq_cret`: target `CPM_P_FULLRET`
- `preq_emu`
- `preq_off`
- `preq_dbgr`
- `preq_warmrst`

注意命名：`nret` 在这里对应 `FUNCRET`，`cret` 对应 `FULLRET`。文档中后续用源码命名和语义名一起写，避免混淆。

## 10. 进入各状态的合法性

合法性条件位置：[verilog/perseus_cb_sys_cpm.sv:562](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:562)

### 10.1 thread 条件

`treq_same = cpm_tstate_q == cur_idle_tstate`。

意思是外部请求的 thread mask 必须和当前 idle thread state 匹配。许多 retention 状态不能顺便改变 thread mask。

`treq_zero = cpm_tstate_q == 0`。

debug recovery 要求 thread request 为 0，这说明 debug recovery 是 core/complex 级状态，不保留普通 active thread request。

`threads_not_required = cpm_tstate_q == 0 && nxt_cpm_tactive == 0`。

进入 EMU/OFF 这类更深状态时，不仅请求不能要求 thread active，当前计算出的 next thread active 也必须为 0。

### 10.2 ON 到其他状态

位置：[verilog/perseus_cb_sys_cpm.sv:567](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:567)

- `on2nret_vld`: 请求 FUNCRET，pactive 表明可进 function retention，当前 RUN/WFE/WFI，thread 不变。
- `on2cret_vld`: 请求 FULLRET，pactive 表明可进 full retention，当前 WFI/WFE，thread 不变。
- `on2emu_vld`: 请求 EMUOFF，pactive 足够低，当前 WFI 或 RUN，thread 不需要。
- `on2off_vld`: 请求 OFF，所有 pactive 都为 0，当前 WFI 或 RUN，thread 不需要。
- `on2dbgr_vld`: 请求 DBGRECOV，thread request 为 0。
- `on2warmrst_vld`: 请求 WARMRST。
- `on2on_vld`: 请求 ON 但 thread mask 要变化。

为什么 ON2OFF/ON2EMU 允许 `c_run`：

源码允许 `c_wfi|c_run`。这通常表示 OFF/EMU entry 可以由 internal idle P-channel 先把 CPU half 拉到 OFF/EMU，而不要求当前已经在 WFI。但是否成功还取决于 `idle_pch_success`，如果 CPU half 拒绝，会返回 ON 并 deny。

### 10.3 retention 之间转换

位置：[verilog/perseus_cb_sys_cpm.sv:584](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:584)

- FUNCRET -> FULLRET：`nret2cret_vld`
- FUNCRET -> ON：`nret2on_vld`
- FULLRET -> ON：`cret2on_vld`
- FULLRET -> FUNCRET：`cret2nret_vld`

FULLRET 回 ON 或 FUNCRET 要求 `c_wfx`，即当前 core idle 仍处于 WFI/WFE 类状态。这是合理的，因为 retention 状态本身就是围绕 WFX 空闲建立的。如果 CPU half 已经不是 WFX，则不能按这条 retention path 走。

### 10.4 EMU/OFF/DBGRECOV 转换

位置：[verilog/perseus_cb_sys_cpm.sv:592](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:592)

- EMU -> ON 要求当前 internal idle 是 EMU。
- EMU -> OFF 要求请求 OFF、pactive 全 0、当前 EMU、thread 不需要。
- OFF -> ON 要求当前 internal idle 是 OFF。
- OFF -> DBGRECOV 要求当前 OFF 且 thread request 为 0。
- DBGRECOV -> ON 要求当前 internal idle 是 EMU 或 OFF。

## 11. 主 `cpm_fsm`

主 FSM 位置：[verilog/perseus_cb_sys_cpm.sv:603](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:603)

### 11.1 复位和时钟

FSM 使用 gated clock `cpm_clk`：

- clock gate 位置：[verilog/perseus_cb_sys_cpm.sv:899](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:899)
- FSM 寄存位置：[verilog/perseus_cb_sys_cpm.sv:907](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:907)

`cpm_clken = sys_corepreq | cpm_paccept | cpm_pdeny | init1_cycle | init2_cycle | force_rcg_enable`。

复位后 `cpm_fsm <= CPM_OFF`。这表示在 SYS POR 后，CPM 默认认为 core 是 OFF，必须经过 OFF2ON 路径回到 ON。

为什么用 gated clock：

- CPM 大部分时间没有外部 P-channel 请求。
- `pactive` 和 CPU idle sideband 仍在 `periphclk` 域处理。
- 主 P-channel FSM 只在请求、响应、初始化或强制打开时翻转，节省动态功耗。

### 11.2 ON 状态

`CPM_ON` 根据合法性条件选择下一步：

```text
DBGRECOV > ON2ON > WARMRST > FUNCRET > FULLRET > EMU > OFF
```

源码优先级位置：[verilog/perseus_cb_sys_cpm.sv:607](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:607)

这个优先级说明：

- debug recovery 优先级最高，因为它通常是异常恢复路径。
- ON2ON 用于 thread mask 变化，也要先于低功耗 entry。
- warm reset 是显式请求，优先于普通 retention/off。
- 若所有更浅路径都不匹配，最后才可能尝试 OFF。

### 11.3 ON -> FUNCRET

路径：

```text
CPM_ON -> CPM_ON2FUNCRET -> CPM_FUNCRET
```

`CPM_ON2FUNCRET` 等待 `neon_qch_stopped`，位置：[verilog/perseus_cb_sys_cpm.sv:743](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:743)。

`neon_qch_stopped` 由内部 `vpu_fsm == VPU_REQ` 表示。也就是说，进入 function retention 前先 block NEON/VPU。

结果：

- `cpm_fsm` 进入 `CPM_FUNCRET`。
- `cur_cpm_pstate` 高 4 bit 变为 `CPM_P_FUNCRET`。
- 上层 complex 聚合看到该 core 已处于 function retention 类状态。

### 11.4 FUNCRET -> ON

路径：

```text
CPM_FUNCRET -> CPM_FUNCRET2ON -> CPM_ON
```

`CPM_FUNCRET2ON` 等待 `neon_qch_run`，位置：[verilog/perseus_cb_sys_cpm.sv:760](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:760)。

也就是从 function retention 回 ON 前，必须先 unblock NEON/VPU。

### 11.5 ON/FUNCRET/FULLRET 之间

`CPM_ON2FULLRET`、`CPM_FUNCRET2FULLRET`、`CPM_FULLRET2FUNCRET`、`CPM_FULLRET2ON` 都是单拍或近似单拍转换，因为它们不需要 internal idle P-channel accept 或 coreonreq interlock。它们依赖前面的合法性条件已经确认 retention 条件满足。

这种写法的好处：

- 把复杂判断放在 entry valid 条件。
- FSM transition 本身保持简单。
- accept 逻辑可以清晰地把这些 transition 归到 `cpm_accept_4`。

### 11.6 ON -> EMU / ON -> OFF

路径：

```text
CPM_ON -> CPM_ON2EMU -> CPM_EMU
CPM_ON -> CPM_ON2OFF -> CPM_ON2OFFINTRLCK -> CPM_OFF
```

`CPM_ON2EMU` 和 `CPM_ON2OFF` 都要等待 internal idle P-channel：

- success：CPU half 进入 EMU/OFF，FSM 前进。
- failure：FSM 回 ON，外部 P-channel deny。

`CPM_ON2OFFINTRLCK` 等待 `~sys_coreonack_sync` 才进入 OFF，位置：[verilog/perseus_cb_sys_cpm.sv:702](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:702)。

这里的 `coreonack` 实际由本模块内部 `cb_coreonreq` 回环同步而来：

- `assign sys_coreonack = cb_coreonreq`
- sync 位置：[verilog/perseus_cb_sys_cpm.sv:355](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:355)

为什么要有 interlock：

- 进入 OFF 前要确保 core-on request 已经撤销并被同步观察到。
- 避免 FSM 状态已经 OFF，但 core-on sideband 还保持 ON 请求。

### 11.7 OFF/EMU/DBGRECOV -> ON

路径：

```text
CPM_OFF -> CPM_OFF2ONINTRLCK -> CPM_OFF2ON -> CPM_ON
CPM_EMU -> CPM_EMU2ONINTRLCK -> CPM_EMU2ON -> CPM_ON
CPM_DBGRECOV -> CPM_DBGRECOV2ONINTRLCK -> CPM_DBGRECOV2ON -> CPM_ON
```

`*2ONINTRLCK` 等待：

```text
sys_coreonack_sync
and not idle_reset_active
and crg_reset_sync_done_sync
and vpureset_sync_done
```

位置例如：[verilog/perseus_cb_sys_cpm.sv:718](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:718)

含义：

- core-on request 已经生效。
- idle reset handshake 不再 active。
- CRG reset sequence 完成。
- VPU reset sequence 完成。

随后 `*2ON` 再等待 internal idle P-channel 成功进入 RUN，并且 thread request 匹配。

这是非常典型的分阶段上电设计：

1. 先请求电源/时钟/reset 基础条件。
2. 等同步完成。
3. 再让 CPU half idle controller 进入 RUN。
4. 最后对外 accept。

### 11.8 DBGRECOV 和 WARMRST

进入 debug recovery：

- ON/FUNCRET/FULLRET 到 DBGRECOV transition 需要设置 `idle_reset_req`。
- FSM 要等 `idle_reset_asserted` 后才进入 `CPM_DBGRECOV`。

进入 warm reset：

- `CPM_ON2WARMRST` 等待 `idle_reset_asserted` 后进入 `CPM_WARMRST`。
- `CPM_WARMRST` 可以再根据外部请求回 ON 或进入 DBGRECOV。

区别：

- DBGRECOV 是 debug recovery 状态，进入后会置 `sys_cpu_discacheinvld`。
- WARMRST 是 warm reset 请求状态，还配合单独的 `warmrst_fsm` 控制 `ncorereset_int`。

## 12. accept / deny 逻辑

accept/deny 位置：[verilog/perseus_cb_sys_cpm.sv:844](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:844)

### 12.1 accept 分类

`cpm_accept_1`：需要 internal idle P-channel success 的路径。

包括 ON->EMU、EMU->ON、OFF->ON、ON->WARMRST、WARMRST->ON、ON->ON、DBGRECOV->ON。

`cpm_accept_2`：进入 OFF interlock 完成。

`CPM_ON2OFFINTRLCK` 或 `CPM_EMU2OFFINTRLCK` 等到 `~sys_coreonack_sync`。

`cpm_accept_3`：NEON/VPU Q 状态完成。

包括 ON->FUNCRET 等到 stopped、FUNCRET->ON 等到 run。

`cpm_accept_4`：不需要额外 handshake 或只等 reset asserted 的状态转换。

包括 FULLRET/FUNCRET 之间、OFF/EMU 到 DBGRECOV、以及某些到 DBGRECOV 的 transition。

`cpm_accept_5`：请求的目标状态已经等于当前状态，并且 thread mask 相同。

这是 idempotent accept。好处是外部重复请求当前状态时不会被 deny，也不会触发无意义 transition。

### 12.2 deny 分类

`cpm_deny_1`：internal idle P-channel failure。

例如 ON->OFF、ON->EMU、EMU->OFF、ON->ON 时，CPU half idle controller 拒绝目标 internal state。

`cpm_deny_3`：当前 stable 状态下，请求和当前状态不匹配，且 FSM 又没有合法 transition。

这相当于非法请求兜底。

### 12.3 响应寄存器

寄存位置：[verilog/perseus_cb_sys_cpm.sv:913](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:913)

```text
cpm_paccept <= cpm_preq & (cpm_paccept | set_cpm_paccept)
cpm_pdeny   <= cpm_preq & (cpm_pdeny   | set_cpm_pdeny)
cpm_preq    <= sys_corepreq
```

这说明 accept/deny 会在 `cpm_preq` 保持期间锁住，直到外部撤销 `sys_corepreq` 后被清掉。符合 P-channel 常见握手语义。

## 13. internal idle P-channel

相关位置：[verilog/perseus_cb_sys_cpm.sv:1072](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1072)

### 13.1 自动 idle state 选择

单线程场景：

```text
warmrst_force_idle_emu -> IDLE_C_EMU
nochi_request          -> IDLE_C_RUN_NOCHI
run/wakeup             -> IDLE_C_RUN
WFE                    -> IDLE_C_WFE_CG or IDLE_C_WFE_RET
WFI                    -> IDLE_C_WFI_CG or IDLE_C_WFI_RET
otherwise              -> IDLE_C_RUN
```

两线程场景会同时观察 thread0/thread1 的 WFI/WFE。若任一需要 RUN，则 RUN；若 thread 组合显示 WFE/WFI 并且 retention allowed，则选择对应 RET，否则选择 CG/RUN。

为什么要有 auto idle pstate：

- CPU half 的 WFI/WFE 是动态状态，不可能由外部 power controller 每次精确指定。
- CPM 自动把 WFI/WFE 转成 clock gate 或 retention 请求。
- wakeup 或 pactive_run 一来，自动回 RUN。

### 13.2 `nxt_idle_pstate`

位置：[verilog/perseus_cb_sys_cpm.sv:1112](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1112)

FSM 不同状态下，目标 internal idle pstate 不同：

- ON/FUNCRET 稳态：没有外部 P-channel 时跟随 `auto_idle_pstate`。
- ON2EMU：如果当前 WFI，先回 RUN；否则请求 EMU。
- ON2OFF：如果当前 WFI，先回 RUN；否则请求 OFF。
- EMU/OFF/WARMRST/DBGRECOV 回 ON：请求 `{cpm_tstate_q, IDLE_C_RUN}`。
- ON2WARMRST/ON2ON：若当前 WFX，先回 RUN，否则用请求 thread mask 进入 RUN。
- 很多 interlock/retention/off/debug 状态保持当前 idle state。

为什么 ON2OFF 时如果 `c_wfi` 要先回 RUN：

源码这样写说明 CPU half 不能直接从 WFI idle state 切到 OFF/EMU，必须先经 RUN 或让 idle controller 完成一条更安全的路径。这样能避免 WFI clock gated/retention 下直接切更深状态导致控制信号不可见或顺序不完整。

### 13.3 idle P-channel handshake

位置：[verilog/perseus_cb_sys_cpm.sv:1165](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1165)

`idle_pch_stable`：

```text
not idle_preq
and not cpu_sys_idle_paccept_sync
and not cpu_sys_idle_pdeny_sync
```

`set_nxt_idle_preq`：

```text
idle_pch_stable_dly
and nxt_idle_pstate_masked != idle_cur_pstate
and not cpm_blankack
```

这里有一个 `idle_pch_stable_dly`，要求 stable 且上一次 accept/deny delay 已清空。这样做可以在 CPU half 返回 accept/deny 后留一个清理周期，避免同一拍又发起新请求。

`idle_pstate` 是“正在请求的目标值”，在 `nxt_idle_preq & ~idle_preq` 时锁存。

`idle_cur_pstate` 是“已经被 CPU half accept 的当前值”，在 `idle_preq & cpu_sys_idle_paccept_sync` 时更新。

这种双寄存器设计的好处：

- `idle_pstate` 可以在请求期间保持稳定，满足 P-channel 目标状态稳定要求。
- `idle_cur_pstate` 只在 accept 后更新，代表真实已经生效的 CPU half idle state。
- FSM 判断 `c_run/c_wfi/c_wfe/c_emu/c_off` 时用真实状态，不会被尚未 accept 的目标状态误导。

## 14. NEON/VPU Q 简化 FSM

位置：[verilog/perseus_cb_sys_cpm.sv:1238](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1238)

本模块内部只有两态：

- `VPU_IDLE`: NEON/VPU 未被 block。
- `VPU_REQ`: 已经请求 block，视为 stopped。

`blk_neon = cpm_fsm_on2funcret`。

`unblk_neon = cpm_fsm_funcret2on | cpm_fsm_funcret2dbgrecov`。

注意：这里的 `vpu_fsm` 不直接连外部 VPU Q-channel 端口。真正和 VPU Q-channel 交互的是上层 `perseus_cb_sys_cmpx`。本模块的 `vpu_fsm` 是每 core CPM 内部对 NEON retention entry/exit 的抽象标记，用来决定 `neon_qch_stopped/neon_qch_run`，从而让主 FSM 等待正确的 retention 时序点。

为什么不直接组合使用 `cpm_fsm_on2funcret`：

- 需要一个寄存状态表示“已经处于 blocked/stopped”。
- FUNCRET 稳态期间要持续记住 NEON 已被 block。
- FUNCRET->ON 时要显式 unblock 后才能 accept。

## 15. warm reset FSM

位置：[verilog/perseus_cb_sys_cpm.sv:1005](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1005)

warm reset 触发：

```text
warm_reset_req =
  idle_pactive_warmrst_sync
  and c_emu
  and cpm_fsm_on
  and idle_pch_stable
```

也就是 CPU half 表示 warm reset active，并且当前 internal idle state 是 EMU，CPM 仍处于 ON 粗状态，且 idle P-channel 空闲。

FSM：

- `WARMRST_IDLE`: 等待 `warm_reset_req`，触发时拉起 `corereset_int`。
- `WARMRST_ASSERT`: 等 counter 完成、CRG reset sync 未 done、warm reset active 已撤。
- `WARMRST_DEASSERT`: 等 `crg_reset_sync_done_sync`。
- `WARMRST_SEQ_DONE`: 等 internal idle 回 RUN，然后回 IDLE。

`ncorereset_int = ~corereset_int`，所以 `corereset_int=1` 表示内部 reset assert，输出低有效 reset 被拉低。

`warm_reset_counter` 宽度来自 `WARM_RESET_CNTR_WIDTH=5`，位置：[verilog/perseus_cb_pkg.sv:366](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:366)。触发时加载全 1，然后倒数到 0，给 reset assert 保持一个最小宽度。

为什么 warm reset 独立成 FSM：

- 主 `cpm_fsm` 处理外部 P-channel 状态，不适合塞入精确 reset pulse 宽度。
- reset assert/deassert 要和 CRG sync done 配合。
- debug recovery 的 idle reset 可以打断 warm reset，源码用 `idle_reset_req` 强制 warm reset FSM 回 IDLE 并重装 counter。

## 16. static config FSM

位置：[verilog/perseus_cb_sys_cpm.sv:948](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:948)

状态：

- `STATIC_CONFIG_PRE_ENTRY`
- `STATIC_CONFIG_ENTRY`
- `STATIC_CONFIG_DONE`

行为：

- core logical POR 释放后进入 ENTRY。
- 等 `cpm_fsm_on` 后进入 DONE。
- 如果 `crg_reset_sync_done_sync` 撤销，则回 PRE_ENTRY。

`static_config_entry` 会拉高 `cpm_archcgen`，位置：[verilog/perseus_cb_sys_cpm.sv:1281](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1281)。

推断其目的：在 core 上电并进入 ON 前后，保证 architecture/static config 相关逻辑有时钟窗口完成配置。这里是从信号名和时序关系推断，源码没有额外注释。

## 17. debug recovery 相关输出

`sys_cpu_discacheinvld` 位置：[verilog/perseus_cb_sys_cpm.sv:933](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:933)

复位后为 0。之后：

```text
nxt_sys_cpu_discacheinvld = sys_cpu_discacheinvld | cpm_fsm_dbgr
```

进入 `CPM_DBGRECOV` 后该信号被置 1，并保持为 1。

为什么保持：

- debug recovery 一旦发生，后续需要 CPU half 或系统侧看到 persistent invalidate request。
- 如果只是打一拍，跨域或被 gated clock 遮住的风险更高。

`idle_reset_req` 位置：[verilog/perseus_cb_sys_cpm.sv:1438](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1438)

置位条件：

- `cpm_fsm_on2dbgrecov`
- `cpm_fsm_funcret2dbgrecov`
- `cpm_fsm_fullret2dbgrecov`
- `cpm_fsm_on2warmrst`

清除条件：

- `cpm_fsm_dbgr2onintrlck`
- `cpm_fsm_warmrst2onintrlck`

含义：进入 debug recovery 或 warm reset 前，先请求 CPU idle reset；当开始恢复到 ON 的 interlock 阶段，再撤销 reset request。

## 18. `cpm_archcgen` 和 `clamp_last_clk`

`cpm_archcgen` 位置：[verilog/perseus_cb_sys_cpm.sv:1279](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1279)

它在以下情况打开：

- 当前 RUN。
- 当前 RUN_NOCHI。
- 当前 EMU。
- idle P-channel 正在活动。
- static config entry。
- WFX qstate run。
- idle reset active。

这是一个架构相关控制时钟 enable。它不是简单“core ON 时打开”，而是“只要 CPU half/idle/reset/static config 需要控制逻辑可见，就打开”。

`clamp_last_clk` 位置：[verilog/perseus_cb_sys_cpm.sv:1293](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1293)

enable 条件：

```text
cpm_archcgen or cmpx_fwd_cur_pstate != CMPX_SYS_FULLRET
```

这个 clock 用于同步 CPU half sideband，包括 WFI/WFE、fault/err、idle accept/deny、reset ack、pactive run 等。

为什么叫 clamp last：

从结构看，它的目的不是让同步器永远跑，而是在 complex 进入 FULLRET 时尽量关掉这些同步器时钟；但只要不在 complex FULLRET，或者架构控制需要时钟，就继续采样 sideband。这样能降低 retention 深度下的动态功耗。

## 19. CDC 同步

CDC 同步位置：[verilog/perseus_cb_sys_cpm.sv:1302](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1302)

通过 `perseus_cdc_syncn_sys` 同步的 CPU half sideband 包括：

- `cpu_sys_idle_wfireqn`
- `cpu_sys_idle_wfereq`
- `cpu_sys_faultirq`
- `cpu_sys_errirq`
- `cpu_sys_idle_reset_ack`
- `cpu_sys_idle_dbgnopwrdwn`
- `crg_reset_sync_done`
- `cpu_sys_idle_pdeny`
- `cpu_sys_idle_paccept`
- `cpu_sys_idle_pactive_run`
- `cpu_sys_wfx_qstate_run`
- `cpu_sys_timer_reset_reqn`

设计收益：

- CPM 所有决策都在 SYS/periphclk 域完成。
- CPU half 输入先同步，避免组合逻辑直接跨域。
- 大部分同步器挂在 `clamp_last_clk`，在 FULLRET 类低功耗状态减少不必要采样。

注意：`cpu_sys_complexerrirq_sync` 和 `cpu_sys_complexfaultirq_sync` 输入名已经带 `_sync`，本模块直接用，没有再同步。

## 20. timer reset

位置：[verilog/perseus_cb_sys_cpm.sv:1407](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1407)

两线程时：

- 每个 `cpu_sys_timer_reset_reqn[i]` 同步到 SYS。
- `sys_cpu_timer_reset_ackn` 在 `cpm_archcgen` 打开时跟随 request。
- `cpm_tmresetreq = falling request edge detected or sysreset_core_logical`。

具体表达式：

```text
cpm_tmresetreq =
  (~cpu_sys_timer_reset_reqn_sync & sys_cpu_timer_reset_ackn)
  or sysreset_core_logical
```

因为 request 是低有效，所以当同步后的 request 从 1 变 0，而 ack 还保持 1 时，产生 reset request。

单线程路径中 timer reset request 直接等于 `sysreset_core_logical`，并把 ack/request sync tie off。这说明单线程配置下没有按 thread 独立 timer reset handshake。

## 21. CRG blank ack 和 RUN_NOCHI

`nochi_request` 和 `cpm_blankack` 位置：[verilog/perseus_cb_sys_cpm.sv:1465](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1465)

`nochi_request = crg_blankreq_sync & (c_run | c_run_nochi)`。

单线程 auto idle pstate 中，`nochi_request` 会让目标状态变成 `IDLE_C_RUN_NOCHI`。

`cpm_blankack`：

```text
crg_blankreq_sync
and idle_pch_stable
and idle_cur_pstate != IDLE_C_RUN
```

含义：CRG 请求 blank 后，CPM 会推动 CPU idle state 离开普通 RUN；当 internal idle P-channel 稳定且当前状态不是 RUN，就 ack。

为什么 `set_nxt_idle_preq` 要 `~cpm_blankack`：

当 blank ack 已成立时，不再发新的 idle request，避免 blank 期间继续扰动 idle P-channel。

## 22. IRQ 和 instruction run

IRQ 同步后输出：

- `cb_nfaultirq = ~cpu_sys_faultirq_sync`
- `cb_nerrirq = ~cpu_sys_errirq_sync`

位置：[verilog/perseus_cb_sys_cpm.sv:1398](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1398)

`cb_coreinstrrun = ~(idle_wfireq | idle_wfereq)`，位置：[verilog/perseus_cb_sys_cpm.sv:1447](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:1447)。

含义：只要 thread 没有处于 WFI/WFE request，就认为 instruction run。它是 per-thread 粗粒度运行指示，不是精确 retired instruction 计数。

## 23. reset 后初始行为

重要寄存器复位值：

| 寄存器 | 复位值 | 结果 |
|---|---:|---|
| `cpm_fsm` | `CPM_OFF` | 默认 core off |
| `cpm_paccept/cpm_pdeny/cpm_preq` | 0 | 无外部 P-channel 响应 |
| `cpm_pactive` | 0 | 初始无 active 能力提示 |
| `cpm_tactive` | 0 | 初始无 thread active |
| `idle_pstate` | `{2'b00, IDLE_C_OFF}` | 初始请求状态为 OFF |
| `idle_cur_pstate` | `{2'b00, IDLE_C_OFF}` | 初始真实 internal idle 状态为 OFF |
| `vpu_fsm` | `VPU_IDLE` | NEON/VPU 未 block |
| `warmrst_fsm` | `WARMRST_IDLE` | 无 warm reset sequence |
| `corereset_int` | 1 | `ncorereset_int` 初始为 0，core reset asserted |
| `warm_reset_counter` | all 1 | warm reset 计数器预装 |
| `static_config_fsm` | `STATIC_CONFIG_PRE_ENTRY` | 等 core POR logical release |

这个初始状态是保守的：系统复位后 core 被视为 OFF 且 reset asserted，必须经过明确的 ON 请求和 reset/CRG/VPU sync 完成后才能 RUN。

## 24. 为什么这样设计

### 24.1 外部 P-channel 和内部 idle P-channel 分层

外部 power controller 不应该知道 CPU half 的 WFI/WFE/EMU/OFF 内部状态机细节。CPM 把外部粗请求转成内部 idle 请求。这样上层复杂度低，CPU half 也可以独立维护自己的 idle entry/exit 协议。

### 24.2 FSM 中间状态显式化

像 `CPM_ON2OFFINTRLCK`、`CPM_OFF2ONINTRLCK`、`CPM_FUNCRET2ON` 这类中间状态看似繁琐，但它们把硬件必须等待的事件显式写出来：

- internal idle accept/deny。
- coreonack 同步。
- CRG/VPU reset sync done。
- NEON/VPU block/unblock。
- idle reset ack。

好处是波形可调试，协议不会被一条大组合表达式隐藏。

### 24.3 pactive 先表达能力，再允许 transition

进入低功耗前，先由 `nxt_cpm_pactive` 表达当前是否有能力进入某类状态。合法性条件再引用 `nxt_cpm_pactive` 判断能否接受请求。这样 pactive 和 accept 行为一致，避免对外说能进但内部拒绝。

### 24.4 retention counter 防止浅空闲抖动

WFI/WFE 可能非常短。如果每次短 WFI 都进入 retention，反而增加退出开销。retention counter 要求条件持续满足，能过滤短脉冲。

### 24.5 clock gating 分层

本模块有多层 clock gate：

- `cpm_clk`: 主 P-channel FSM。
- `wfx_ret_clk`: WFX retention counter。
- `neon_ret_clk`: NEON retention counter。
- `clamp_last_clk`: CPU half sideband 同步器。

这样每类逻辑只在需要时翻转。低功耗控制器自身也要低功耗，否则会抵消 retention/off 的收益。

## 25. 最终硬件行为总结

当外部请求 ON：

- 如果当前 OFF/EMU/DBGRECOV/WARMRST，CPM 先请求 core-on/等待 reset sync/VPU sync，再让 CPU half idle 进入 RUN，成功后 accept。
- 如果已经 ON 且 thread mask 相同，直接 accept。

当外部请求 FUNCRET：

- CPM 检查 NEON retention allowed、WFX/idle 条件、thread 不变等。
- 进入 `CPM_ON2FUNCRET`，block NEON/VPU。
- stopped 后进入 FUNCRET 并 accept。

当外部请求 FULLRET：

- CPM 检查 WFX/NEON retention 条件和 pactive。
- 合法后进入 FULLRET 并 accept。

当外部请求 EMU/OFF：

- CPM 检查 thread 不再需要、pactive 足够低、当前状态允许。
- 向 CPU half idle 发 EMU/OFF 请求。
- CPU half accept 后进入对应状态；如果 deny，对外 deny。
- OFF 还要等待 coreonreq 撤销同步。

当外部请求 DBGRECOV/WARMRST：

- CPM 请求 idle reset。
- reset ack 后进入 debug recovery 或 warm reset 状态。
- debug recovery 会保持 `sys_cpu_discacheinvld`。

## 26. 建议波形观察点

主 P-channel：

- `sys_corepreq`
- `sys_corepstate.pstate`
- `sys_corepstate.pthread`
- `cpm_preq`
- `cb_corepaccept`
- `cb_corepdeny`
- `cpm_fsm`
- `cur_cpm_pstate`

内部 idle P-channel：

- `sys_cpu_idle_preq`
- `sys_cpu_idle_pstate`
- `cpu_sys_idle_paccept_sync`
- `cpu_sys_idle_pdeny_sync`
- `idle_pstate`
- `idle_cur_pstate`
- `idle_pch_stable`
- `idle_pch_success`
- `idle_pch_failure`

retention：

- `tm0_pwr_ctlr`
- `tm1_pwr_ctlr`
- `wfx_ret_allowed`
- `wfx_ret_conditions_met`
- `wfx_ret_cntr_rdy`
- `wfx_ret_rdy`
- `neon_ret_allowed`
- `neon_ret_conditions_met`
- `neon_ret_cntr_rdy`
- `neon_ret_rdy`
- `vpu_fsm`
- `neon_qch_stopped`

reset/debug：

- `idle_reset_req`
- `cpu_sys_idle_reset_ack_sync`
- `idle_reset_asserted`
- `warmrst_fsm`
- `warm_reset_counter`
- `ncorereset_int`
- `sys_cpu_discacheinvld`
- `crg_reset_sync_done_sync`
- `vpureset_sync_done`

pactive/blank/clock：

- `cb_corepactive`
- `cpm_pactive`
- `cpm_tactive`
- `cpm_archcgen`
- `clamp_last_clken`
- `crg_blankreq_sync`
- `cpm_blankack`
- `nochi_request`

## 27. 自检问题

1. 为什么 `cpm_fsm` 复位到 `CPM_OFF`，而不是 `CPM_ON`？
2. `cpm_pch_req` 为什么要求 `idle_pch_stable`？
3. `idle_pstate` 和 `idle_cur_pstate` 的区别是什么？
4. 为什么 `cpm_fsm[7:4]` 可以直接作为 `cpm_cur_pstate`？
5. `on2off_vld` 为什么要求 `threads_not_required`？
6. `wfx_ret_rdy` 为什么在 counter ready 后还要检查 wakeup/run/snoop stall？
7. 为什么 ON->FUNCRET 要等 `neon_qch_stopped`？
8. 为什么 OFF->ON 要先经过 `OFF2ONINTRLCK`？
9. `cpm_accept_5` 解决了什么重复请求问题？
10. `cpm_blankack` 为什么要求当前 idle state 不是 `IDLE_C_RUN`？

## 28. 重构级理解抓手

如果要重构这个模块，不能先从 FSM 改起，应该先保留以下不变量：

- 外部 P-channel 响应必须在 `sys_corepreq` 保持期间锁住，直到 preq 撤销。
- `sys_cpu_idle_pstate` 只能在发起新的 idle request 时锁存，request 期间保持稳定。
- `idle_cur_pstate` 只能在 CPU half accept 后更新。
- OFF/EMU/DBGRECOV/WARMRST 回 ON 必须等待 coreonack、CRG reset sync、VPU reset sync 和 idle reset inactive。
- FUNCRET entry/exit 必须通过 NEON/VPU block/unblock 状态。
- retention ready 必须受配置、当前 idle state、wakeup、snoop stall 和 counter 共同限制。
- `cb_corepactive` 必须和 transition accept 条件一致。
- debug recovery 进入后 `sys_cpu_discacheinvld` 是 sticky 的。

这些不变量比具体 enum 名称更重要。只要破坏其中一条，模块可能在低功耗进出、debug recovery、warm reset 或 P-channel 协议上出现难以复现的问题。
