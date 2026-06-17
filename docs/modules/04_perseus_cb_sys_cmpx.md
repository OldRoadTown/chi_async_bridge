# 04 - perseus_cb_sys_cmpx

本篇学习 `verilog/perseus_cb_sys_cmpx.sv`。

结论：`perseus_cb_sys_cmpx` 是 SYS half 的 complex power manager 外层控制模块。它接收 system-facing core P-channel、complex/core clock Q-channel、CPU half idle/accept/deny、timer/event/CHI/AXI wakeup、VPU Q-channel、reset sync 等信息，然后协调每个 core 的 `perseus_cb_sys_cpm`，最终输出 system-facing `paccept/pdeny/pactive`、CPU half idle request、CRG clock enable、VPU reset、debug recovery/reset request 和 wakeup 相关控制。

它不是单个 core 的 CPM FSM。每核具体 CPM 状态机在 `perseus_cb_sys_cpm.sv`。本模块是 complex 级仲裁、聚合、VPU/clock/debug/wakeup 外层编排。

## 1. 模块定位

源码位置：

- module 声明：[verilog/perseus_cb_sys_cmpx.sv:20](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:20)
- 参数和端口：[verilog/perseus_cb_sys_cmpx.sv:23](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:23)
- 内部寄存器/信号声明：[verilog/perseus_cb_sys_cmpx.sv:142](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:142)
- 每核 `u_cpm` generate：[verilog/perseus_cb_sys_cmpx.sv:310](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:310)
- P-channel request latch/arbitration：[verilog/perseus_cb_sys_cmpx.sv:441](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:441)
- `cmpx_fsm`：[verilog/perseus_cb_sys_cmpx.sv:638](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:638)
- complex/core Q-channel：[verilog/perseus_cb_sys_cmpx.sv:752](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:752)
- VPU FSM：[verilog/perseus_cb_sys_cmpx.sv:904](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:904)
- debug recovery FSM：[verilog/perseus_cb_sys_cmpx.sv:956](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:956)
- wakeup aggregation：[verilog/perseus_cb_sys_cmpx.sv:1082](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:1082)

它在 `perseus_cb_sys.sv` 中实例化为 `u_cmpx`，位置：[verilog/perseus_cb_sys.sv:1044](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:1044)。

## 2. 解决什么问题

`perseus_cb_sys_cmpx` 解决四类系统级问题。

第一，P-channel 多 core 请求管理。

外部最多有 core0/core1 P-channel request。该模块把 request 锁存，必要时用 round-robin 仲裁，只把当前选中的 core request 转发给对应 `perseus_cb_sys_cpm`。

第二，complex 级电源状态聚合。

每个 core CPM 有自己的状态。该模块把每核状态聚合成 complex 粗状态，例如 ON、FUNCRET、FULLRET、EMUOFF、OFF、DBGRECOV。

第三，VPU/NEON retention 和 Q-channel 编排。

当 complex 要进入 function retention 或从 retention 回到 ON/debug recovery 时，VPU 必须先通过 Q-channel 安全 stop 或 run。该模块的 `cmpx_fsm` 和 `vpu_fsm` 协调这一点。

第四，system wakeup/reset/debug/clock 统一输出。

它把 CHI/AXI/event/timer wakeup、debug recovery、discache invalidate、clock qactive、CRG blank request、reset request 等控制收敛起来，输出给 CPU half、CRG 和 system-facing power controller。

## 3. 参数和端口

参数位置：[verilog/perseus_cb_sys_cmpx.sv:23](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:23)

| 参数 | 作用 |
|---|---|
| `CMPXABLE` | 是否启用 complex/shared clock 级别控制；为 0 时走单 core 简化路径 |
| `VPU_RESET_EN` | VPU stop/release 时是否需要管理 `nvpureset_int` |
| `NUM_CMPXCORES` | core 数，决定 P-channel/CPM generate 数量 |
| `NUM_THREADS` | 每 core thread 数，传给每核 CPM |
| `ADVSIMD_RET_EN` | Advanced SIMD retention 能力，传给每核 CPM |
| `SYNC_LEVELS` | CPU->SYS sideband 同步级数 |

关键端口族：

- external P-channel: `sys_core0preq_i`、`sys_core0pstate_i`、`cb_core0paccept_o`、`cb_core0pdeny_o`、`cb_core0pactive_o`
- external Q-channel: `sys_complexclkqreqn_i`、`sys_core*clkqreqn_i`、`cb_*qacceptn_o/qdeny_o/qactive_o`
- CPU half idle: `sys_cpu_idle_preq_o`、`sys_cpu_idle_pstate_o`、`cpu_sys_idle_paccept_i`、`cpu_sys_idle_pdeny_i`
- VPU: `cpu_sys_vpu_qaccept_i`、`cpu_sys_vpu_qdeny_i`、`vpu_qactive_i`、`sys_cpu_vpu_qreq_o`、`nvpureset_int_o`
- wakeup: `axistream_cpu_wakeup_i`、`chi_cpu_wakeup_i`、`event_cpu_wakeup_i`、`tm_legacy_irq_wakeup_i`
- CRG: `cpm_archcgen_o`、`cpm_archcmpxcgen_o`、`crg_blankreq`、`cmpx_blankack`
- reset/debug: `sys_cpu_idle_reset_req_o`、`cpu_sys_idle_reset_ack_i`、`sys_cpu_discacheinvld_o`

## 4. 状态类型

相关 enum 来自 `perseus_cb_pkg.sv`。

### 4.1 system complex one-hot pstate

位置：[verilog/perseus_cb_pkg.sv:123](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:123)

```text
CMPX_SYS_OFF      = bit0
CMPX_SYS_EMUOFF   = bit1
CMPX_SYS_FULLRET  = bit2
CMPX_SYS_FUNCRET  = bit3
CMPX_SYS_ON       = bit4
CMPX_SYS_DBGRECOV = bit5
```

这里用 one-hot 是为了方便跨 core OR 聚合。只要任意 core 在某种状态，对应 bit 就会被置位，然后通过优先级 case 得到 complex 状态。

### 4.2 外层 `cmpx_fsm`

位置：[verilog/perseus_cb_pkg.sv:143](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:143)

```text
CMPX_SYS_IDLE
CMPX_SYS_BLKVPU
CMPX_SYS_UNBLKVPU
CMPX_SYS_FORWARD
CMPX_SYS_QEXIT
```

含义：

- `IDLE`: 没有正在处理的 complex-level P-channel transaction。
- `BLKVPU`: 进入 retention 前，先请求 VPU Q-channel stop。
- `UNBLKVPU`: 从 retention/debug recovery 回 ON 前，释放 VPU Q-channel。
- `FORWARD`: 把选中的 external P-channel request 转发给 per-core CPM。
- `QEXIT`: per-core CPM accept 后，如果之前 block 了 VPU，需要等待 VPU 回到 run。

### 4.3 VPU FSM

位置：[verilog/perseus_cb_pkg.sv:177](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:177)

```text
VPU_IDLE
VPU_REQ
VPU_DENY
```

含义：

- `VPU_IDLE`: VPU Q-channel 处于 run，不要求 VPU stop。
- `VPU_REQ`: SYS half 正在向 CPU half 请求 VPU stop。
- `VPU_DENY`: CPU half deny 了 VPU stop，等待 Q-channel 回 run 后结束本次拒绝。

### 4.4 debug recovery FSM

位置：[verilog/perseus_cb_pkg.sv:26](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:26)

```text
IDLE
DBGRECOV_CORE
DBGRECOV_CMPX
```

含义：

- `IDLE`: 没有 debug recovery。
- `DBGRECOV_CORE`: 部分 core 请求或处于 debug recovery。
- `DBGRECOV_CMPX`: 所有 relevant core 都进入 debug recovery/off/emuoff mask 状态，complex 级 debug recovery 生效。

## 5. 每核 CPM 实例

位置：[verilog/perseus_cb_sys_cmpx.sv:310](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:310)

```systemverilog
for (genvar core=0; core < NUM_CMPXCORES; core++) begin : g_core_cpm
  perseus_cb_sys_cpm u_cpm (...);
end
```

每个 core 都有一个 `perseus_cb_sys_cpm`。它负责单 core 的详细 CPM 状态机，包括 ON/OFF/EMU/FUNCRET/FULLRET/WARMRST/DBGRECOV 之间的具体转换、timer reset、idle request、pactive、core IRQ forwarding 等。

本模块和每核 CPM 的分工：

| `perseus_cb_sys_cmpx` | `perseus_cb_sys_cpm` |
|---|---|
| 多 core request 仲裁 | 单 core CPM 状态转换 |
| complex 粗状态聚合 | 当前 core pstate |
| VPU Q-channel 全局编排 | 单 core idle/P-channel accept/deny |
| complex/core clock Q-channel | 单 core pactive/timer/reset |
| debug recovery 聚合 | 单 core debug/warm reset 细节 |
| wakeup 聚合 | 单 core idle state 输出 |

为什么分层：

- core 级 CPM 可以复制 N 份，逻辑相对局部。
- complex 级状态必须看到所有 core 和 shared resources，因此放在外层。

## 6. 关键寄存器和组合逻辑

### 6.1 `cpm_chi_powerdown`

位置：[verilog/perseus_cb_sys_cmpx.sv:388](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:388)

```systemverilog
assign cpm_chi_powerdown_ns = (next_cmpx_pstate == CMPX_SYS_OFF) |
                              (next_cmpx_pstate == CMPX_SYS_EMUOFF);

always_ff @(posedge clk or negedge poreset_n)
  if (~poreset_n)
    cpm_chi_powerdown <= 1'b1;
  else
    cpm_chi_powerdown <= cpm_chi_powerdown_ns;
```

设计含义：

- 当 complex 下一目标状态是 OFF 或 EMUOFF，CHI 需要进入 powerdown 相关处理。
- reset 后默认 `cpm_chi_powerdown=1`，表示上电初始按 CHI powerdown/inactive 对待，等状态机明确打开。

结果：

- `perseus_cb_sys.sv` 把该信号接到 `u_sys_gluelogic`，用于 block CHI interface powerdown 行为。

### 6.2 P-channel request latch

位置：[verilog/perseus_cb_sys_cmpx.sv:441](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:441)

```systemverilog
corepreq_q <= sys_corepreq;
corepstate_q[core] <= sys_corepstate[core] when rising preq
```

`corepstate_en = sys_corepreq & ~corepreq_q`，只在 preq 上升沿锁存 pstate。

为什么这么做：

- P-channel request 的 pstate 必须在一个 transaction 期间保持语义稳定。
- 外部输入如果后续变化，本模块仍按锁存的 `corepstate_q` 完成本次请求。

结果：

- `corepstate_q` 是后续合法性判断、next state 计算、转发给 per-core CPM 的唯一 pstate 源。

### 6.3 多 core round-robin 仲裁

位置：[verilog/perseus_cb_sys_cmpx.sv:459](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:459)

当 `NUM_CMPXCORES > 1`：

- `corepreq_masked` 表示允许进入仲裁的 request。
- `rr_counter_q` 在 request 释放时递增。
- `perseus_cb_rr_arb` 生成 one-hot `preq_1hot`。
- `preq_1hot_q` 在 `cmpx_pch_stable` 时更新，否则保持当前 transaction。

为什么要仲裁：

- external core0/core1 request 可能同时出现。
- `cmpx_fsm` 和 VPU/shared resource 只能一次处理一个 core P-channel transaction。
- round-robin 避免固定优先级导致长期偏置。

单 core 情况：

- `corepreq_mux[0] = corepreq_q[0]`
- `preq_1hot_q[0] = corepreq_q[0]`
- 仲裁相关信号 tie-off。

### 6.4 pstate 映射和 complex pstate 聚合

每核 request pstate 映射位置：[verilog/perseus_cb_sys_cmpx.sv:533](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:533)

`corepstate_q[core].pstate` 被映射成 one-hot `next_preq_pstate[core]`：

```text
CPM_P_OFF      -> CMPX_SYS_OFF
CPM_P_EMUOFF   -> CMPX_SYS_EMUOFF
CPM_P_FULLRET  -> CMPX_SYS_FULLRET
CPM_P_FUNCRET  -> CMPX_SYS_FUNCRET
CPM_P_WARMRST  -> CMPX_SYS_ON
CPM_P_ON       -> CMPX_SYS_ON
CPM_P_DBGRECOV -> CMPX_SYS_DBGRECOV
```

注意：`CPM_P_WARMRST` 在 complex 粗状态上按 `CMPX_SYS_ON` 处理，因为 warm reset 是 ON 类状态下的 reset sequence，不是 OFF/RET 类低功耗。

聚合位置：[verilog/perseus_cb_sys_cmpx.sv:570](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:570)

- 每个 one-hot bit 对所有 core OR。
- 得到 `auto_next_cmpx_pstate` 和 `auto_cur_cmpx_pstate`。
- 再用 priority `case inside` 转成单一 `next_cmpx_pstate` 或 `cur_cmpx_pstate`。

优先级顺序：

```text
DBGRECOV > ON > FUNCRET > FULLRET > EMUOFF > OFF
```

为什么 ON 优先于 retention/off：

- 只要有任意 core 仍 ON，complex/shared 资源不能按全局 OFF/RET 对待。
- `DBGRECOV` 优先级最高，因为 debug recovery 会覆盖普通 power state 行为。

### 6.5 function retention allowed

位置：[verilog/perseus_cb_sys_cmpx.sv:610](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:610)

`cmpx_funcret_allowed` 要求：

- 所有 core 的目标状态都允许 VPU/NEON retention 类处理：FUNCRET/FULLRET/EMUOFF/OFF。
- 至少有一个 core 的目标真正启用 FUNCRET/FULLRET。

这避免某个 core 仍要 ON 时 block VPU，也避免所有 core 都 OFF/EMUOFF 时无意义地进入 function retention 路径。

## 7. 外层 `cmpx_fsm`

状态转移位置：[verilog/perseus_cb_sys_cmpx.sv:638](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:638)

### 7.1 IDLE

```text
IDLE -> BLKVPU   if idle2blkvpu
IDLE -> UNBLKVPU if idle2unblkvpu
IDLE -> FORWARD  if idle2forward
```

触发条件：

- `cmpx_pch_req`: 当前有 P-channel request，且没有 pending accept/deny。
- `on2funcret`: VPU 处于 run，并且 complex 目标允许 function retention。
- `funcret2on`: VPU 处于 stopped，且 complex 目标回到 ON 或 DBGRECOV。

设计意义：

- 需要进入 retention 前，先 `BLKVPU`。
- 需要退出 retention 前，先 `UNBLKVPU`。
- 其他普通请求直接 `FORWARD` 给 per-core CPM。

### 7.2 BLKVPU

```text
BLKVPU -> FORWARD if vpu_qch_stopped and VPU reset condition satisfied
BLKVPU -> IDLE    if vpu_denial_complete
```

含义：

- 已经向 CPU half 请求 VPU stop。
- 如果 CPU half accept，则 VPU stopped，可以继续转发 P-channel。
- 如果 CPU half deny，则本次 request 会被外层 deny，回 IDLE。

### 7.3 UNBLKVPU

```text
UNBLKVPU -> FORWARD if vpu_qch_run
```

含义：

- 目标状态需要 VPU 回 run，例如 FUNCRET -> ON。
- 等 VPU Q-channel 回 run 后，再把 P-channel request 转发给 per-core CPM。

### 7.4 FORWARD

```text
FORWARD -> IDLE  if per-core CPM accepted, or not on2funcret
FORWARD -> QEXIT if per-core CPM accepted and this transaction was on2funcret
```

含义：

- 此状态真正把 `corepreq` 送给选中的 `u_cpm`：

```systemverilog
corepreq = {NUM_CMPXCORES{cmpx_fsm == CMPX_SYS_FORWARD}} & corepreq_mux;
```

- 如果每核 CPM deny，则外层也记录 deny。
- 如果每核 CPM accept 且涉及 VPU retention，进入 `QEXIT` 等 VPU 后续状态。

### 7.5 QEXIT

```text
QEXIT -> IDLE if vpu_qch_run
```

含义：

- 用于完成 VPU Q-channel exit/run。
- 避免外部 P-channel accept 已经完成但 VPU 还没回到可运行状态。

## 8. P-channel accept/deny

accept/deny 逻辑位置：

- accept 条件：[verilog/perseus_cb_sys_cmpx.sv:673](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:673)
- deny 条件：[verilog/perseus_cb_sys_cmpx.sv:680](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:680)
- accept/deny 寄存器：[verilog/perseus_cb_sys_cmpx.sv:729](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:729)

### 8.1 accept

```systemverilog
cmpx_accept_1 = (cmpx_fsm == CMPX_SYS_FORWARD) & |corepaccept;
set_cmpx_paccept = cmpx_pch_req & preq_1hot_q & cmpx_accept_1;
```

只有被仲裁选中的 core 会得到外部 `paccept`。

`next_cmpx_paccept = cmpx_preq & (old | set)`，所以：

- request 还在时 accept 保持。
- request 释放后 accept 清零。

### 8.2 deny

deny 来源：

| 条件 | 含义 |
|---|---|
| `cmpx_deny_1` | VPU deny，或 QEXIT 后 VPU 回 run 表示本次 VPU path 不成立 |
| `cmpx_deny_2` | per-core CPM 在 FORWARD 中 deny |
| `cmpx_deny_3` | 当前写死为 0，保留条件 |
| `cmpx_deny_4` | debug recovery complex 模式下，off/emuoff core 请求非法 |
| `cmpx_deny_5` | request 不在合法 CPM transition 列表 |

为什么外层也要检查合法性：

- per-core CPM 能判断单 core 转换。
- 外层需要判断 complex-level debug/VPU/shared 约束。
- 非法请求应尽早 deny，不应转发后让局部状态机进入奇怪路径。

## 9. VPU FSM 和 VPU reset

### 9.1 Q-channel 语义

位置：[verilog/perseus_cb_sys_cmpx.sv:879](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:879)

```text
vpu_qch_run     = ~qreq & ~qaccept & ~qdeny
vpu_qch_stopped =  qreq &  qaccept & ~qdeny
vpu_qch_denied  =  qreq & ~qaccept &  qdeny
```

这里内部 `sys_cpu_vpu_qreq` 是高有效请求；到顶层 `cb_vpuqreqn` 的低有效转换在 CPU slice/相关路径完成。

### 9.2 VPU FSM

位置：[verilog/perseus_cb_sys_cmpx.sv:904](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:904)

`VPU_IDLE`:

- 如果 `blk_vpu & cmpx_funcret_allowed & vpu_qch_run_q`，发起 `VPU_REQ`。
- 如果 `blk_vpu & ~cmpx_funcret_allowed`，进入 `VPU_DENY`。

`VPU_REQ`:

- 如果 CPU half deny，进入 `VPU_DENY`。
- 如果 `unblk_vpu` 且 VPU reset sync done，回 `VPU_IDLE`。
- 否则保持 request。

`VPU_DENY`:

- 等 Q-channel 回 run 后回 `VPU_IDLE`。

设计意义：

- VPU retention 不是由 CPM pstate 单独决定，必须等 CPU half 真实响应 VPU Q-channel。
- deny 不会立即消失，要等对端协议回 run，避免重复请求/状态抖动。

### 9.3 `nvpureset_int`

位置：[verilog/perseus_cb_sys_cmpx.sv:883](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:883)

当 `VPU_RESET_EN == 1`：

- `BLKVPU` 且 VPU stopped 时清 `nvpureset_int`。
- `UNBLKVPU` 或 `QEXIT` 时置 `nvpureset_int`。

如果 `VPU_RESET_EN == 0`：

- `nvpureset_int` 恒为 1。

硬件结果：

- 支持配置化 VPU reset 控制。
- 没有 VPU reset 功能时，不让 reset 路径阻塞状态机。

## 10. Clock Q-channel 和 architecture clock enable

### 10.1 complex clock Q-channel

位置：[verilog/perseus_cb_sys_cmpx.sv:752](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:752)

只有 `CMPXABLE == 1` 时启用 complex/shared clock Q-channel。

`complexclkqactive_in` 包含：

- `vpu_qch_clken`
- `hold_sharedclk`
- 任意 core `cpm_archcgen`
- `mbistreq_sync`
- 任意 external core preq

这些条件存在时，complex clock 不能安全停。

`perseus_cb_qch_slave` 根据 external `sys_complexclkqreqn_i`、当前 activity 输出：

- `cb_complexclkqacceptn_o`
- `cb_complexclkqdeny_o`
- `complexclkblock`

`complexclkblock` 再反过来屏蔽 `cpm_archcgen_in`，形成 clock stop 控制。

### 10.2 per-core clock Q-channel

位置：[verilog/perseus_cb_sys_cmpx.sv:823](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:823)

每个 core 一个 `perseus_cb_qch_slave`。

`coreclkqactive_in = cpm_archcgen[core] | mbistreq_sync`。

`coreclkqactive_twice = cpm_archcgen[core] | coreclkqactive_q[core]`。

为什么有 `twice`：

- qactive 保持一拍历史，避免 activity 刚产生或刚消失时 Q-channel 过早 accept 停钟。
- 对 clock gating/low-power 边界更保守。

### 10.3 `clamp_last_clk`

位置：[verilog/perseus_cb_sys_cmpx.sv:849](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:849)

`clamp_last_clken` 在以下情况打开：

- 任意 `cpm_archcgen_q`
- `cpm_archcmpxcgen_q`
- complex 当前不是 `FULLRET`

它驱动 `perseus_cell_clkgate` 生成 `clamp_last_clk`。后续多个 CDC sync，如 VPU accept/deny、complex IRQ、syscoreq，使用这个 gated clock。

设计意义：

- 在 FULLRET 等低功耗状态下尽量关掉不需要的同步逻辑。
- 但只要还有 clock enable 或不在 FULLRET，就保持同步逻辑可工作。

## 11. Debug Recovery

位置：[verilog/perseus_cb_sys_cmpx.sv:949](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:949)

`dbgrecov_req = cpm_pstate_dbgrecov`。

`dbgrecov_req_masked = dbgrecov | off | emuoff`。

多 core 状态机：

```text
IDLE -> DBGRECOV_CORE      if any core requests DBGRECOV
DBGRECOV_CORE -> DBGRECOV_CMPX if all cores are DBGRECOV/OFF/EMUOFF
DBGRECOV_CORE -> IDLE      if no core requests DBGRECOV
DBGRECOV_CMPX -> DBGRECOV_CORE if not all cores remain masked
```

单 core 简化：

```text
dbgrecov_req[0] ? DBGRECOV_CMPX : IDLE
```

为什么 `OFF/EMUOFF` 被 mask：

- 这些 core 不需要阻止 complex debug recovery。
- 只要 active/relevant core 都处于 debug recovery，complex 可以进入 DBGRECOV_CMPX。

`sys_cpu_discacheinvld`：

位置：[verilog/perseus_cb_sys_cmpx.sv:988](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:988)

- 每核 CPM 输出 `sys_cpu_discacheinvld[core]`。
- 外层 OR 成 `sys_cpu_discacheinvld_in`。
- 只在 `dbgrecov_clken` 时寄存到 `sys_cpu_discacheinvld_q`。

结果：

- debug recovery 相关的 cache invalidate 请求被稳定送到 CPU half。

## 12. Wakeup 聚合

位置：[verilog/perseus_cb_sys_cmpx.sv:1082](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:1082)

每 core 计算 `sys_wfx_wakeup[core]`。

来源：

- `axistream_cpu_wakeup_sync`
- `chi_cpu_wakeup_sync`
- `event_cpu_wakeup_i[core]`
- `tm_legacy_irq_wakeup_i[core]`

规则：

- WFI wakeup 由 AXI-stream 或 CHI wakeup 触发。
- WFE wakeup 由 event wakeup 触发。
- WFX warm 状态下，只允许 CHI wakeup 触发某些路径。
- timer legacy IRQ wakeup 可以唤醒 WFI/WFE。

为什么区分 WFI/WFE：

- WFI 主要由 interrupt/系统活动唤醒。
- WFE 主要由 event 唤醒。
- CHI/AXI wakeup 和 event wakeup语义不同，不能合并成单一 wakeup。

## 13. CRG blank handshake

位置：[verilog/perseus_cb_sys_cmpx.sv:1101](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:1101)

`crg_blankreq` 先同步成 `crg_blankreq_sync` 给每核 CPM。

每核 CPM 输出 `cpm_blankack[core]`。

外层：

```systemverilog
next_cmpx_blankack = &cpm_blankack;
cmpx_blankack <= next_cmpx_blankack;
```

设计意义：

- CRG blank 需要所有 core CPM 都 ack 才能整体 ack。
- 用 AND 聚合避免某个 core 还未 blank 就误认为 complex blank 完成。

## 14. CDC 同步点

本模块中显式 CDC 同步包括：

- `mbistreq_i` -> `mbistreq_sync`：[verilog/perseus_cb_sys_cmpx.sv:744](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:744)
- `cpu_sys_vpu_qaccept_i` -> `cpu_sys_vpu_qaccept_sync`：[verilog/perseus_cb_sys_cmpx.sv:859](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:859)
- `cpu_sys_vpu_qdeny_i` -> `cpu_sys_vpu_qdeny_sync`：[verilog/perseus_cb_sys_cmpx.sv:867](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:867)
- `cpu_sys_complexfaultirq_i` / `cpu_sys_complexerrirq_i` -> synced IRQs：[verilog/perseus_cb_sys_cmpx.sv:1000](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:1000)
- `cpu_sys_syscoreq_i` -> `cpu_sys_syscoreq_sync`：[verilog/perseus_cb_sys_cmpx.sv:1019](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:1019)
- `axistream_cpu_wakeup_i` -> `axistream_cpu_wakeup_sync`：[verilog/perseus_cb_sys_cmpx.sv:1030](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:1030)
- `chi_cpu_wakeup_i` -> `chi_cpu_wakeup_sync`：[verilog/perseus_cb_sys_cmpx.sv:1038](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:1038)
- `crg_blankreq` -> `crg_blankreq_sync`：[verilog/perseus_cb_sys_cmpx.sv:1101](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:1101)

为什么部分 CDC 用 `clamp_last_clk`：

- 在 deep low-power 状态节省时钟。
- 在仍需要处理 wake/IRQ/qchannel 时保持同步器工作。

## 15. 输出结果

本模块最终输出的硬件行为：

- 对外 P-channel: `cb_core*paccept_o`、`cb_core*pdeny_o`、`cb_core*pactive_o`
- 对 CPU half: `sys_cpu_idle_preq_o`、`sys_cpu_idle_pstate_o`、`sys_cpu_idle_reset_req_o`
- 对 VPU: `sys_cpu_vpu_qreq_o`、`nvpureset_int_o`
- 对 CRG: `cpm_archcgen_o`、`cpm_archcmpxcgen_o`、`cmpx_blankack`
- 对 CHI/sys glue: `cpm_chi_powerdown`
- 对 event/timer: `wfx_ret_allowed_o`、`cpm_block_event_o`
- 对 top/system: synced error/fault IRQs、complex/core clock Q-channel responses

## 16. 为什么这么设计

### 16.1 外层只处理 shared/complex 约束

每核 CPM 可以独立处理 core 状态，但 VPU、complex clock、shared clock、debug recovery、multi-core request arbitration 都是 complex 级资源。放在外层可以避免每个 core CPM 都复制一套 shared-resource 判断。

### 16.2 先 block/unblock VPU 再 forward P-channel

如果目标进入 FUNCRET/FULLRET 且 VPU 仍 run，直接让 core CPM accept 会导致 VPU 状态和 core power state 不一致。外层先通过 VPU Q-channel 达成一致，再 forward request。

### 16.3 accept/deny 保持到 preq 释放

P-channel 协议要求 accept/deny 在 request transaction 内稳定可见。`cmpx_paccept_q`、`cmpx_pdeny_q` 按 `cmpx_preq` 保持，preq 释放后清零，符合握手语义。

### 16.4 pstate 聚合采用优先级

multi-core 中各 core 可能处于不同状态。complex 粗状态必须保守：只要有 core ON，complex 不能整体认为 OFF；只要有 debug recovery，debug recovery 覆盖普通状态。

## 17. 重构不变量

1. `corepstate_q` 必须在 preq 上升沿锁存，不能直接使用实时 `sys_core*pstate_i`。
2. 多 core 时 `preq_1hot_q` 在 transaction 进行中必须保持，不能每拍换 owner。
3. `corepreq` 只能在 `CMPX_SYS_FORWARD` 时送给 per-core CPM。
4. `cmpx_paccept_q`/`cmpx_pdeny_q` 必须保持到 external preq 释放。
5. `DBGRECOV` 聚合优先级必须高于 ON/RET/OFF。
6. VPU stop/run 必须通过 `vpu_fsm` 和 CPU half qaccept/qdeny，不可由 pstate 直接推断。
7. `cpm_archcgen_in` 必须受 `coreclkblock`/`complexclkblock` 屏蔽。
8. core Q-channel `current_activity_i` 需要保留 `coreclkqactive_twice` 的一拍历史。
9. `cmpx_blankack` 必须是所有 per-core `cpm_blankack` 的 AND 聚合。
10. `sys_wfx_wakeup` 的 WFI/WFE wakeup 来源不能混淆。

## 18. 建议波形/debug 信号

P-channel transaction:

```text
sys_core0preq_i
sys_core0pstate_i
corepreq_q
preq_1hot_q
cmpx_fsm
corepreq
corepaccept
corepdeny
cmpx_paccept_q
cmpx_pdeny_q
cb_core0paccept_o
cb_core0pdeny_o
```

VPU path:

```text
cmpx_fsm
vpu_fsm
on2funcret
funcret2on
blk_vpu
unblk_vpu
sys_cpu_vpu_qreq
cpu_sys_vpu_qaccept_sync
cpu_sys_vpu_qdeny_sync
nvpureset_int
```

Complex/core clock Q-channel:

```text
cpm_archcgen
cpm_archcgen_q
cpm_archcmpxcgen_q
complexclkqactive_q
sys_complexclkqreqn_i
cb_complexclkqacceptn_o
cb_complexclkqdeny_o
coreclkqactive_q
coreclkblock
```

Debug recovery:

```text
cpm_pstate_dbgrecov
cpm_pstate_off
cpm_pstate_emuoff
dbgrecov_fsm
dbgrecov_req
dbgrecov_req_masked
sys_cpu_discacheinvld
sys_cpu_discacheinvld_q
```

Wakeup:

```text
axistream_cpu_wakeup_sync
chi_cpu_wakeup_sync
event_cpu_wakeup_i
tm_legacy_irq_wakeup_i
idle_cur_pstate
cur_cpu_cmpx_pstate
sys_wfx_wakeup
hold_sharedclk
```

CRG blank:

```text
crg_blankreq
crg_blankreq_sync
cpm_blankack
cmpx_blankack
```

## 19. 自检问题

1. `perseus_cb_sys_cmpx` 和 `perseus_cb_sys_cpm` 的边界是什么？
2. 为什么 external `pstate` 要在 preq 上升沿锁存？
3. 多 core 时为什么需要 `preq_1hot_q`，而不是直接把所有 request 同时送给每核 CPM？
4. 为什么 `CPM_P_WARMRST` 在 complex 粗状态中映射成 `CMPX_SYS_ON`？
5. `cmpx_fsm` 中什么情况下进入 `BLKVPU`？
6. VPU deny 后为什么要等 `vpu_qch_run` 才算 denial complete？
7. `cmpx_paccept_q` 为什么要保持到 preq 释放？
8. `cur_cmpx_pstate` 聚合为什么 DBGRECOV 优先级最高？
9. `coreclkqactive_twice` 为什么比只用当前 `cpm_archcgen` 更安全？
10. 下一模块如果拆 `perseus_cb_sys_cpm.sv`，你希望重点看 CPM 主 FSM，还是先看 idle request 和 pactive 生成？

## 20. 本模块学习边界

本篇已经完成：

- 外层 SYS complex power manager 定位。
- 每核 CPM 实例和外层分工。
- P-channel request latch、round-robin 仲裁、accept/deny 保持。
- complex pstate 聚合和优先级。
- `cmpx_fsm`、`vpu_fsm`、`dbgrecov_fsm` 的设计意图。
- complex/core Q-channel、wakeup、CRG blank、CDC 同步点。

还没有展开：

- `perseus_cb_sys_cpm.sv` 内部 `cpm_fsm_t` 的每个状态和 transition。
- per-core `cb_corepactive` 18 bit 的具体字段含义。
- per-core idle request `sys_cpu_idle_pstate` 如何由 CPM 转成 CPU half idle state。

这些应在下一篇 `perseus_cb_sys_cpm` 中细拆。
