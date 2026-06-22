# 18 - perseus_cb_qch_slave

本篇学习 `verilog/perseus_cb_qch_slave.sv`。

结论：`perseus_cb_qch_slave` 是一个单路 Q-channel slave 响应器。它接收外部 power/clock controller 发来的 `qreqn_i`，根据本模块当前是否还有 activity，决定返回 `qacceptn_o` 还是 `qdeny_o`；一旦接受 stop，它会输出 `block_activity_o=1`，让上层模块禁止继续产生新的 clock enable 或活动。

它和上一课的 `perseus_cb_qch_aggregator` 正好相反：

- `perseus_cb_qch_aggregator`：一个 control Q-channel 控制多个 device Q-channel，主要用在 CPU CMPX。
- `perseus_cb_qch_slave`：一个 device 自己响应一个外部 Q-channel 请求，主要用在 SYS CMPX 的 complex/core clock Q-channel。

## 1. 模块定位

源码位置：

- module 声明：[verilog/perseus_cb_qch_slave.sv:22](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_slave.sv:22)
- 参数定义：[verilog/perseus_cb_qch_slave.sv:23](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_slave.sv:23)
- 端口定义：[verilog/perseus_cb_qch_slave.sv:26](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_slave.sv:26)
- 核心组合逻辑：[verilog/perseus_cb_qch_slave.sv:48](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_slave.sv:48)
- reset 分支：[verilog/perseus_cb_qch_slave.sv:54](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_slave.sv:54)
- 输出赋值：[verilog/perseus_cb_qch_slave.sv:77](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_slave.sv:77)

在当前 RTL 中，它只在 `perseus_cb_sys_cmpx` 里实例化：

- `u_cmpx_qch`：complex clock Q-channel slave，位置 [verilog/perseus_cb_sys_cmpx.sv:766](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:766)
- `u_core_qch`：每个 core clock Q-channel slave，位置 [verilog/perseus_cb_sys_cmpx.sv:835](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:835)

层次关系：

```text
perseus_cb_sys_cmpx
  |
  +-- u_cmpx_qch: perseus_cb_qch_slave
  |     responds to sys_complexclkqreqn_i
  |
  +-- u_core_qch[core]: perseus_cb_qch_slave
        responds to sys_core*clkqreqn_i
```

注意：`qch_slave` 不是 CHI/AXI/ATB 的 powerdown controller。它只处理 SYS CMPX 对外暴露的 clock Q-channel。

## 2. 解决什么问题

SYS side 外部可能要求停 complex clock 或 core clock：

- complex clock request：`sys_complexclkqreqn_i`
- core0 clock request：`sys_core0clkqreqn_i`
- core1 clock request：`sys_core1clkqreqn_i`

这些端口在 `perseus_cb_sys_cmpx` 的 module port 中定义，见 [verilog/perseus_cb_sys_cmpx.sv:53](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:53) 到 [verilog/perseus_cb_sys_cmpx.sv:66](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:66)。

但是 SYS CMPX 不能无条件接受 clock stop。因为它可能还在处理：

- per-core P-channel request
- CPM 输出的 architecture clock enable
- VPU Q-channel stop/run
- wakeup 保持 shared clock
- MBIST request

所以需要一个小模块把这条规则硬化下来：

```text
外部请求停 clock
      |
      v
如果 current_activity_i=0 -> accept stop, block future activity
如果 current_activity_i=1 -> deny stop, 保持 run
```

`perseus_cb_qch_slave` 就是这个规则的实现。

## 3. 参数

参数位置：[verilog/perseus_cb_qch_slave.sv:23](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_slave.sv:23)

| 参数 | 默认值 | 含义 |
|---|---:|---|
| `STOPPED_IN_RESET` | 1 | reset 后 `qacceptn_q` 是 stopped 还是 run |

在当前实例中，SYS CMPX 的 complex/core clock Q-channel 都使用 `STOPPED_IN_RESET(1)`：

- complex clock：[verilog/perseus_cb_sys_cmpx.sv:766](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:766)
- core clock：[verilog/perseus_cb_sys_cmpx.sv:835](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:835)

这表示 reset 后默认认为 clock Q-channel 处于 accepted stop 状态：

```text
qacceptn_q = 0
qdeny_q    = 0
block_activity_o = 1
```

随后当外部 `qreqn_i` 拉回 1，模块会退出 stopped，`qacceptn_o` 回到 1。

## 4. 端口含义

端口位置：[verilog/perseus_cb_qch_slave.sv:26](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_slave.sv:26)

| 信号 | 方向 | 含义 |
|---|---|---|
| `clk` | input | Q-channel slave 寄存器时钟 |
| `reset_n` | input | active-low reset |
| `qreqn_i` | input | 外部 controller 发来的 active-low Q-channel request |
| `qacceptn_o` | output | 本模块是否 accept stop，active-low accept |
| `qdeny_o` | output | 本模块是否 deny stop |
| `current_activity_i` | input | 当前是否还有 activity，1 表示不能停 |
| `block_activity_o` | output | 已接受 stop 后阻止上层继续产生活动 |
| `qch_slave_en_i` | input | 寄存器更新使能 |

当前 SYS CMPX 实例里 `qch_slave_en_i` 都接常 1：

- complex clock instance：[verilog/perseus_cb_sys_cmpx.sv:776](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:776)
- core clock instance：[verilog/perseus_cb_sys_cmpx.sv:845](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:845)

所以在当前集成里，这个模块每个 cycle 都会根据 `qreqn_i/current_activity_i` 更新。

## 5. 核心逻辑

这个模块没有显式 enum FSM，只有两个状态寄存器：

- `qacceptn_q`
- `qdeny_q`

核心组合逻辑在 [verilog/perseus_cb_qch_slave.sv:48](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_slave.sv:48) 到 [verilog/perseus_cb_qch_slave.sv:52](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_slave.sv:52)。

### 5.1 `qreq_edge`

```text
qreq_edge = ~qreqn_i & qacceptn_q & ~qdeny_q
```

含义：外部把 `qreqn_i` 拉低，请求进入 low-power；同时本模块当前还在 run 状态，也没有处于 deny 状态。

它不是普通边沿检测寄存器，而是一个组合条件。它只在“当前可处理新的 stop 请求”时成立。

### 5.2 `nxt_qacceptn`

```text
nxt_qacceptn = (~(~current_activity_i & qreq_edge) & qacceptn_q) | qreqn_i
```

分情况看：

- 如果 `qreqn_i=1`，外部不要求停，`nxt_qacceptn=1`，模块回到 run。
- 如果 `qreqn_i=0` 且 `current_activity_i=0`，新 stop request 可以被接受，`nxt_qacceptn=0`。
- 如果 `qreqn_i=0` 且 `current_activity_i=1`，不能停，`qacceptn_q` 保持为 1。
- 如果已经 stopped，`qacceptn_q=0` 且 `qreqn_i=0`，继续保持 stopped。

### 5.3 `nxt_qdeny`

```text
nxt_qdeny = ((current_activity_i & qreq_edge) | qdeny_q) & ~qreqn_i
```

分情况看：

- 如果新 stop request 到来时 `current_activity_i=1`，`qdeny` 拉高。
- 只要外部继续保持 `qreqn_i=0`，deny 会保持。
- 当外部把 `qreqn_i` 拉回 1，deny 清除。

所以 deny 的含义是：这次 stop request 因为 activity 未清空而被拒绝；controller 必须先撤回 request，再重新尝试。

### 5.4 `block_activity_o`

```text
block_activity_o = ~qacceptn_q
```

对应代码见 [verilog/perseus_cb_qch_slave.sv:80](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_slave.sv:80)。

这表示只有已经 accept stop，也就是 `qacceptn_q=0` 时，才阻止上层继续产生新 activity。deny 状态下 `qacceptn_q=1`，所以 `block_activity_o=0`，模块仍处于 run/未停止语义。

## 6. 行为时序

### 6.1 无 activity 时接受 stop

```text
qreqn_i:            1 -> 0
current_activity_i: 0
qacceptn_o:         1 -> 0
qdeny_o:            0
block_activity_o:   0 -> 1
```

硬件意义：外部请求停 clock，本模块发现没有活动，就接受 stop，并开始 block 后续 activity。

### 6.2 有 activity 时 deny stop

```text
qreqn_i:            1 -> 0
current_activity_i: 1
qacceptn_o:         1
qdeny_o:            0 -> 1
block_activity_o:   0
```

硬件意义：还有活动，不能停 clock。外部 controller 看到 `qdeny_o=1` 后，应该把 `qreqn_i` 拉回 1。

### 6.3 deny 后回到 run

```text
qreqn_i:    0 -> 1
qacceptn_o: 1
qdeny_o:    1 -> 0
```

硬件意义：controller 撤回 stop request，slave 清除 deny。

### 6.4 stopped 后退出 low-power

```text
qreqn_i:          0 -> 1
qacceptn_o:       0 -> 1
qdeny_o:          0
block_activity_o: 1 -> 0
```

硬件意义：外部允许 clock 重新运行，本模块释放 block，上层可以重新产生 activity。

## 7. SYS CMPX complex clock 实例

`u_cmpx_qch` 在 [verilog/perseus_cb_sys_cmpx.sv:766](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:766) 实例化。

连接关系：

| `qch_slave` 端口 | SYS CMPX 信号 | 含义 |
|---|---|---|
| `qreqn_i` | `sys_complexclkqreqn_i` | 外部 complex clock stop/run 请求 |
| `qacceptn_o` | `cb_complexclkqacceptn_o` | bridge 对 complex clock stop 的 accept |
| `qdeny_o` | `cb_complexclkqdeny_o` | bridge 对 complex clock stop 的 deny |
| `current_activity_i` | `complexclkqactive_q` | complex 是否还有活动 |
| `block_activity_o` | `complexclkblock` | 已 stop 后 block complex/core clock enable |

`complexclkqactive_in` 的来源见 [verilog/perseus_cb_sys_cmpx.sv:757](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:757)：

```text
complexclkqactive_in =
  vpu_qch_clken
| hold_sharedclk
| any cpm_archcgen
| mbistreq_sync
| any sys_corepreq
```

它被打一拍成为 `complexclkqactive_q`，见 [verilog/perseus_cb_sys_cmpx.sv:759](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:759)。然后：

- 输出到外部 `cb_complexclkqactive_o`，见 [verilog/perseus_cb_sys_cmpx.sv:779](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:779)。
- 输入 `u_cmpx_qch.current_activity_i`，见 [verilog/perseus_cb_sys_cmpx.sv:774](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:774)。

当 `u_cmpx_qch` 接受 stop 后，`complexclkblock=1`。这个 block 会禁止 shared complex clock enable：

- `cpm_archcmpxcgen_in = ... & ~complexclkblock`，见 [verilog/perseus_cb_sys_cmpx.sv:753](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:753)
- `cpm_archcgen_in = ... & ~coreclkblock & ~complexclkblock`，见 [verilog/perseus_cb_sys_cmpx.sv:755](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:755)

所以 complex clock Q-channel 的实际硬件效果是：一旦接受 stop，不仅 complex shared clock enable 被 block，每个 core 的 architecture clock enable 也会被 complex-level block 一起压住。

## 8. SYS CMPX core clock 实例

每个 core 都有一个 `u_core_qch`，实例位置 [verilog/perseus_cb_sys_cmpx.sv:823](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:823) 到 [verilog/perseus_cb_sys_cmpx.sv:846](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:846)。

连接关系：

| `qch_slave` 端口 | SYS CMPX 信号 | 含义 |
|---|---|---|
| `qreqn_i` | `sys_coreclkqreqn[core]` | 外部 core clock stop/run 请求 |
| `qacceptn_o` | `cb_coreclkqacceptn[core]` | bridge 对 core clock stop 的 accept |
| `qdeny_o` | `cb_coreclkqdeny[core]` | bridge 对 core clock stop 的 deny |
| `current_activity_i` | `coreclkqactive_twice[core]` | core 是否还有 activity |
| `block_activity_o` | `coreclkblock[core]` | 已 stop 后 block core clock enable |

`coreclkqactive_in[core] = cpm_archcgen[core] | mbistreq_sync`，见 [verilog/perseus_cb_sys_cmpx.sv:825](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:825)。它打一拍成为 `coreclkqactive_q[core]`，并输出为 external Q-channel active：

- core0：`cb_core0clkqactive_o = coreclkqactive_q[0]`，见 [verilog/perseus_cb_sys_cmpx.sv:413](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:413)
- core1：`cb_core1clkqactive_o = coreclkqactive_q[1]`，见 [verilog/perseus_cb_sys_cmpx.sv:434](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:434)

但是 `u_core_qch.current_activity_i` 用的是 `coreclkqactive_twice[core]`，见 [verilog/perseus_cb_sys_cmpx.sv:843](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:843)。它的逻辑是：

```text
coreclkqactive_twice[core] = cpm_archcgen[core] | coreclkqactive_q[core]
```

对应代码见 [verilog/perseus_cb_sys_cmpx.sv:826](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:826)。

这个写法有一个实际目的：不仅当前 cycle 的 `cpm_archcgen` 会阻止 clock stop，上一拍已经上报过的 `coreclkqactive_q` 也会阻止马上 accept stop。这样避免 activity 刚消失时过早接受 Q-channel stop，给 qactive 上报留出一个保守窗口。

## 9. 单 core 配置下的 tie-off

`NUM_CMPXCORES==1` 时，core1 相关端口被 tie off，见 [verilog/perseus_cb_sys_cmpx.sv:415](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:415)。

core1 clock Q-channel 输出为：

```text
cb_core1clkqacceptn_o = 1
cb_core1clkqdeny_o    = 0
cb_core1clkqactive_o  = 0
```

对应代码见 [verilog/perseus_cb_sys_cmpx.sv:420](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:420) 到 [verilog/perseus_cb_sys_cmpx.sv:422](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:422)。

这表示不存在的 core1 不参与低功耗控制：不 active、不 deny，并保持 run-like accept 状态。

`CMPXABLE==0` 时，complex clock Q-channel 不使用 `qch_slave`，而是直接 tie 成：

```text
cb_complexclkqacceptn_o = 0
cb_complexclkqdeny_o    = 0
cb_complexclkqactive_o  = 0
complexclkblock         = 0
```

对应代码见 [verilog/perseus_cb_sys_cmpx.sv:798](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:798) 到 [verilog/perseus_cb_sys_cmpx.sv:808](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:808)。这说明 non-complex 配置下不管理 shared complex clock，只保留 per-core clock Q-channel。

## 10. 为什么这样设计

### 10.1 把 Q-channel 响应做成可复用小模块

`qch_slave` 的逻辑很小，但它处理的是低功耗接口最容易出错的边界：

- stop request 何时 accept
- 有 activity 时何时 deny
- deny 如何保持到 request 撤回
- accepted stop 后如何 block 新 activity
- reset 后默认是 stopped 还是 run

把这段逻辑集中成模块，可以让 SYS CMPX 主代码只负责产生 `current_activity_i` 和使用 `block_activity_o`。

### 10.2 `block_activity_o` 防止停住后又产生新 enable

如果只返回 `qacceptn_o=0`，但上层还继续生成 `cpm_archcgen_in`，硬件会出现“已经告诉外部 clock 可停，但内部又要求开 clock”的矛盾。

所以 `block_activity_o = ~qacceptn_q` 被送回 SYS CMPX：

- complex stop 后，`complexclkblock` 压住 complex 和 core clock enable。
- core stop 后，`coreclkblock[core]` 压住对应 core clock enable。

这是 `qch_slave` 最重要的硬件输出之一。

### 10.3 deny 必须等 request 撤回

`nxt_qdeny` 中有 `qdeny_q & ~qreqn_i`，所以 deny 会保持到 `qreqn_i` 回到 1。这个行为让外部 controller 明确看到本次 stop transaction 已失败，需要退出后再重试，而不是同一个 request 电平下反复抖动 accept/deny。

### 10.4 core activity 使用两拍视角

SYS CMPX 对 core clock 的 `current_activity_i` 使用 `coreclkqactive_twice`，不是只用当前 `cpm_archcgen`。这样 clock stop 判断更保守，避免刚刚对外报过 qactive 的下一拍就立即 accept stop。

## 11. 收益和取舍

收益：

- 逻辑小，响应规则清楚，容易验证。
- stop accept、deny、block 行为集中，避免 SYS CMPX 到处手写 Q-channel 细节。
- `STOPPED_IN_RESET` 支持不同 reset 初态。
- `qch_slave_en_i` 支持必要时冻结 Q-channel 状态。
- `block_activity_o` 直接形成 stop 后的 activity 屏蔽。

取舍：

- 它只根据 `current_activity_i` 做 accept/deny，不知道 activity 背后的原因。
- 没有输出 `qactive`，qactive 由上层 SYS CMPX 自己生成并输出。
- 没有多 device 聚合能力，多路聚合要用上一课的 `perseus_cb_qch_aggregator`。
- `qreq_edge` 是组合条件，不是历史边沿寄存器；理解时要按当前 `qacceptn_q/qdeny_q/qreqn_i` 状态分析。

## 12. 最终硬件行为

综合后，这个模块就是两个寄存器加少量组合逻辑：

- `qacceptn_q` 表示当前是否处于 run/acceptn=1，或者 stopped/acceptn=0。
- `qdeny_q` 表示当前 stop request 是否被 deny。
- 外部 `qreqn_i=1` 时，模块回到 run，`qacceptn_o=1`，`qdeny_o=0`。
- 外部 `qreqn_i=0` 且 `current_activity_i=0` 时，模块接受 stop，`qacceptn_o=0`，`qdeny_o=0`。
- 外部 `qreqn_i=0` 且 `current_activity_i=1` 时，模块拒绝 stop，`qacceptn_o=1`，`qdeny_o=1`。
- 接受 stop 后，`block_activity_o=1`，上层必须停止产生新的活动。
- deny 后，直到外部撤回 `qreqn_i`，`qdeny_o` 都保持为 1。

在系统层面，SYS clock controller 通过这个模块知道 Perseus CPU Bridge 当前是否可以关闭 complex/core clock；SYS CMPX 通过 `complexclkblock/coreclkblock` 保证一旦已经 accept clock stop，就不会继续请求相关 clock。

## 13. 建议波形/debug 信号

单看 `perseus_cb_qch_slave`：

```text
qreqn_i
qacceptn_o
qdeny_o
current_activity_i
block_activity_o
qch_slave_en_i
qreq_edge
nxt_qacceptn
nxt_qdeny
qacceptn_q
qdeny_q
```

看 SYS CMPX complex clock：

```text
sys_complexclkqreqn_i
cb_complexclkqacceptn_o
cb_complexclkqdeny_o
cb_complexclkqactive_o
complexclkqactive_in
complexclkqactive_q
complexclkblock
cpm_archcmpxcgen_in
cpm_archcmpxcgen_o
hold_sharedclk
vpu_qch_clken
sys_corepreq
```

看 SYS CMPX core clock：

```text
sys_core0clkqreqn_i
cb_core0clkqacceptn_o
cb_core0clkqdeny_o
cb_core0clkqactive_o
coreclkqactive_in[0]
coreclkqactive_q[0]
coreclkqactive_twice[0]
coreclkblock[0]
cpm_archcgen[0]
cpm_archcgen_in[0]
cpm_archcgen_o[0]
mbistreq_sync
```

调试建议：

1. 如果 clock stop 被 deny，先看 `current_activity_i` 为什么为 1。
2. complex clock 路径看 `vpu_qch_clken/hold_sharedclk/cpm_archcgen/sys_corepreq/mbistreq_sync`。
3. core clock 路径看 `cpm_archcgen` 和 `coreclkqactive_q`。
4. 如果已经 accept stop 但 clock enable 仍出现，检查 `block_activity_o` 是否传回并参与了 clock enable mask。
5. 如果 deny 不消失，检查外部 controller 是否把 `qreqn_i` 拉回 1。

## 14. 自检问题

1. `perseus_cb_qch_slave` 和 `perseus_cb_qch_aggregator` 的使用场景有什么区别？
2. `qreq_edge` 为什么还要检查 `qacceptn_q` 和 `~qdeny_q`？
3. `current_activity_i=1` 时收到 `qreqn_i=0`，`qacceptn_o/qdeny_o` 会怎样？
4. `block_activity_o` 为什么等于 `~qacceptn_q`？
5. deny 后为什么要等 `qreqn_i` 回到 1 才清除？
6. SYS CMPX complex clock 的 `current_activity_i` 来自哪些信号？
7. SYS CMPX core clock 为什么用 `coreclkqactive_twice`，而不是只用 `coreclkqactive_in`？
8. `STOPPED_IN_RESET=1` 时 reset 后 `qacceptn_o` 是 0 还是 1？
9. `CMPXABLE==0` 时 complex clock Q-channel 为什么不实例化 `qch_slave`？
10. 如果 `cb_core0clkqdeny_o` 一直为 1，你会优先看哪些波形？

下一课建议回到 `perseus_cb_cpu_idle_ctl`，从 per-core idle 执行器角度看 SYS CPM 的目标状态请求如何真正变成 WFI/WFE/flush/thread powerdown 行为。
