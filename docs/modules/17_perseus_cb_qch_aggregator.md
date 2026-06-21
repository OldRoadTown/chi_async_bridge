# 17 - perseus_cb_qch_aggregator

本篇学习 `verilog/perseus_cb_qch_aggregator.sv`。

结论：`perseus_cb_qch_aggregator` 是一个多路 Q-channel 聚合器。它本身不懂 CHI、AXI-stream、ATB、event、timestamp 的协议细节，只负责把一个 control Q-channel 请求扇出到多路 device Q-channel，并把多路 device 的 `qacceptn/qdeny/qactive` 汇总成一组 `ctl_qacceptn/ctl_qdeny/ctl_qactive`。在本项目里，它主要作为 `perseus_cb_cpu_cmpx` 的子模块使用，帮助 CPU complex 低功耗 FSM 按 group 停 clock 或 power。

它解决的问题是：CPU CMPX 不应该逐个手写每个资源的 Q-channel 时序，否则 WFX、OFF、EMU、debug recovery、NUM_CHI=1/2 都会变得很难维护。这个模块把“多个设备一起进入 Q_STOPPED，任意设备 deny 就整体 deny，任意设备 active 就整体 active”的规则集中实现。

## 1. 模块定位

源码位置：

- module 声明：[verilog/perseus_cb_qch_aggregator.sv:22](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:22)
- 参数定义：[verilog/perseus_cb_qch_aggregator.sv:23](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:23)
- 端口定义：[verilog/perseus_cb_qch_aggregator.sv:27](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:27)
- FSM 状态定义：[verilog/perseus_cb_qch_aggregator.sv:82](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:82)
- 主组合 FSM：[verilog/perseus_cb_qch_aggregator.sv:101](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:101)
- reset/debug recovery 分支：[verilog/perseus_cb_qch_aggregator.sv:162](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:162)

在当前 RTL 中，`perseus_cb_qch_aggregator` 只在 `perseus_cb_cpu_cmpx` 中实例化：

- `u_clk_qch_aggr`：bridge clock group，位置 [verilog/perseus_cb_cpu_cmpx.sv:1270](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1270) 和 [verilog/perseus_cb_cpu_cmpx.sv:1372](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1372)
- `u_warm_clk_qch_aggr`：CHI warm clock group，位置 [verilog/perseus_cb_cpu_cmpx.sv:1295](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1295) 和 [verilog/perseus_cb_cpu_cmpx.sv:1397](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1397)
- `u_pwr_grp1_qch_aggr`：AXI-stream power group，位置 [verilog/perseus_cb_cpu_cmpx.sv:1477](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1477)
- `u_pwr_grp2_qch_aggr`：timestamp/event power group，位置 [verilog/perseus_cb_cpu_cmpx.sv:1501](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1501)
- `u_pwr_grp3_qch_aggr`：ATB power group，位置 [verilog/perseus_cb_cpu_cmpx.sv:1320](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1320) 和 [verilog/perseus_cb_cpu_cmpx.sv:1422](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1422)
- `u_pwr_grp4_qch_aggr`：CHI power group，位置 [verilog/perseus_cb_cpu_cmpx.sv:1345](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1345) 和 [verilog/perseus_cb_cpu_cmpx.sv:1447](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1447)

层次关系是：

```text
perseus_cb_cpu_cmpx
  |
  +-- perseus_cb_qch_aggregator
        |
        +-- drives AXI-stream / ATB / event / timestamp / CHI Q-channel requests
```

注意：它不是 `perseus_cb_cpu_chi` 的子模块。CHI wrapper 只接收 `chi_*_qreqn` 并返回 `chi_*_qacceptn/qdeny/qactive`；真正决定何时拉低这些 `qreqn` 的，是 CPU CMPX 里的 aggregator。

## 2. 解决什么问题

Q-channel 是 active-low 请求协议。单个设备的基本状态可以理解为：

| 状态 | `qreqn` | `qacceptn` | `qdeny` | 含义 |
|---|---:|---:|---:|---|
| run | 1 | 1 | 0 | 设备处于运行态 |
| stopped | 0 | 0 | 0 | 设备接受低功耗请求，已停止 |
| denied | 0 | 1 | 1 | 设备拒绝本次低功耗请求 |

但是 CPU CMPX 不是只控制一个设备。例如进入 WFX clock-gate 时，需要同时考虑 AXI-stream、ATB、event、timestamp clock；进入 OFF/EMU 时，又要按 power group 停不同资源。CPU CMPX 需要看到的是 group 级结果：

- group 是否全部 stopped？
- group 是否有任意成员 deny？
- group 是否仍有任意成员 active？
- 如果 deny 发生，已经拉低的 device `qreqn` 怎么回退？
- debug recovery 时，哪些 device 要强制维持 stopped 或 run？

`perseus_cb_qch_aggregator` 把这些问题统一成一个小 FSM。CPU CMPX 只需要驱动一根 group-level `ctl_qreqn`，然后观察 group-level `ctl_qacceptn/ctl_qdeny/ctl_qactive`。

## 3. 参数

参数位置：[verilog/perseus_cb_qch_aggregator.sv:23](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:23)

| 参数 | 默认值 | 含义 |
|---|---:|---|
| `CB_NUM_QCH` | 5 | 被聚合的 device Q-channel 数量 |
| `STOPPED_IN_RESET` | 1 | reset 后 aggregator 是处于 stopped 还是 run |

`STOPPED_IN_RESET` 很关键：

- `STOPPED_IN_RESET=1`：reset 后 `aggr_fsm=Q_STOPPED`，`ctl_qacceptn=0`，`dev_qreqn=0`，见 [verilog/perseus_cb_qch_aggregator.sv:162](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:162)。
- `STOPPED_IN_RESET=0`：reset 后 `aggr_fsm=Q_RUN`，`ctl_qacceptn=1`，`dev_qreqn=1`，见 [verilog/perseus_cb_qch_aggregator.sv:201](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:201)。

在 CPU CMPX 中，clock 类 aggregator 通常 `STOPPED_IN_RESET=0`，powerdown 类 aggregator 通常 `STOPPED_IN_RESET=1`。例如：

- `u_clk_qch_aggr` 使用 `STOPPED_IN_RESET(0)`，见 [verilog/perseus_cb_cpu_cmpx.sv:1272](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1272)。
- `u_pwr_grp4_qch_aggr` 使用 `STOPPED_IN_RESET(1)`，见 [verilog/perseus_cb_cpu_cmpx.sv:1347](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1347)。

这反映了 reset 初始期的设计意图：clock group 默认可运行，而 powerdown group 默认可视作 stopped，等上层状态机打开后再进入 run。

## 4. 端口含义

端口位置：[verilog/perseus_cb_qch_aggregator.sv:27](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:27)

### 4.1 时钟和控制

| 信号 | 方向 | 含义 |
|---|---|---|
| `clk` | input | aggregator FSM 时钟 |
| `nreset` | input | active-low reset |
| `disable_lpiqpc` | input | LPI/QPC 相关控制输入；本模块状态逻辑中未直接使用 |
| `disable_lpiqpc_mod` | input | LPI/QPC 相关控制输入；本模块状态逻辑中未直接使用 |
| `dbgrecov_mode` | input | debug recovery 模式，影响强制 run/stopped 行为 |
| `dbgrecov_entry` | input | debug recovery entry 输入；本模块状态逻辑中未直接使用 |
| `dbgrecov_reset_dev` | input | debug recovery 时选择哪些 device request 被强制拉低 |

`disable_lpiqpc*` 和 `dbgrecov_entry` 在这个文件里没有参与 FSM 组合逻辑，但实例端仍保留连接。这类端口通常是为了接口一致性、断言或集成配置保留；我们读行为时主要看 `dbgrecov_mode` 和 `dbgrecov_reset_dev`。

### 4.2 device side

| 信号 | 方向 | 含义 |
|---|---|---|
| `dev_qacceptn[CB_NUM_QCH-1:0]` | input | 各 device 对低功耗请求的 accept 状态 |
| `dev_qdeny[CB_NUM_QCH-1:0]` | input | 各 device 是否 deny |
| `dev_qactive[CB_NUM_QCH-1:0]` | input | 各 device 是否仍 active |
| `dev_qreqn[CB_NUM_QCH-1:0]` | output reg | aggregator 发给各 device 的 Q-channel request |

`dev_qreqn` 是扇出方向。CPU CMPX 的 group request 不是直接接到每个设备，而是先进入 aggregator，再由 aggregator 决定每个 device 的 `qreqn`。

### 4.3 control side

| 信号 | 方向 | 含义 |
|---|---|---|
| `ctl_qreqn` | input | CPU CMPX 发来的 group-level Q-channel request |
| `ctl_qacceptn` | output reg | group-level accept |
| `ctl_qdeny` | output reg | group-level deny |
| `ctl_qactive` | output wire | group-level active |
| `aggr_active` | output wire | aggregator FSM 正在过渡，不在 stable run/stopped |

`ctl_qactive = |dev_qactive`，见 [verilog/perseus_cb_qch_aggregator.sv:98](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:98)。这表示只要任意 device 还有活动，整个 group 就必须被看作 active。

`aggr_active = (aggr_fsm != Q_STOPPED) & (aggr_fsm != Q_RUN)`，见 [verilog/perseus_cb_qch_aggregator.sv:241](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:241)。它表示 aggregator 正在 request、exit、backoff 或 deny 过程中。

## 5. 关键组合条件

组合条件定义在 [verilog/perseus_cb_qch_aggregator.sv:90](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:90) 到 [verilog/perseus_cb_qch_aggregator.sv:98](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:98)。

| 信号 | 逻辑 | 意义 |
|---|---|---|
| `dev_exit_accepted` | `&dev_qacceptn` | 所有 device 已回到 run |
| `dev_entry_accepted` | `(~|dev_qacceptn) & ~ctl_qactive` | 所有 device 都 accept stop，并且 group 不 active |
| `dev_entry_denied` | `(|dev_qdeny) | ctl_qactive` | 任意 device deny，或 group 仍 active |
| `ctl_continue` | `ctl_qreqn & &(dev_qreqn & dev_qacceptn & ~dev_qdeny)` | control side 已撤回 stop 请求，且所有 device 已恢复到 run/非 deny |
| `ctl_qactive` | `|dev_qactive` | 任意 device active 都上报 group active |

这里最重要的是 `dev_entry_accepted` 和 `dev_entry_denied`：

- accept 条件要求所有 `dev_qacceptn` 都为 0，并且 `ctl_qactive=0`。
- deny 条件只要有一个 `dev_qdeny=1`，或者任何 device 仍 active，就直接成立。

所以这个聚合器偏保守：只要 group 内任意资源还没准备好，整个 group 都不能被宣告 stopped。

## 6. FSM 状态

状态定义在 [verilog/perseus_cb_qch_aggregator.sv:82](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:82)。

| 状态 | 含义 |
|---|---|
| `Q_RUN` | group 正常运行 |
| `Q_REQUEST` | 正在向所有 device 发 stop request |
| `Q_STOPPED` | 所有 device 已 stop，control side accept stop |
| `Q_BACKOFF` | 本次 stop 被 deny，需要把 device request 撤回 |
| `Q_EXIT` | control side 要从 stopped 返回 run，等待所有 device exit |
| `Q_DENIED` | 在 run 阶段发现 active，直接给 control side deny |

主 FSM 在 [verilog/perseus_cb_qch_aggregator.sv:101](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:101)。

## 7. 主控制流

### 7.1 RUN 中收到 stop 请求

`Q_RUN` 逻辑见 [verilog/perseus_cb_qch_aggregator.sv:107](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:107)。

默认情况下，`Q_RUN` 会维持：

```text
ctl_qacceptn = 1
ctl_qdeny    = 0
dev_qreqn    = all 1
```

当 `ctl_qreqn` 被拉低时，`aggr_fsm_clken = ~ctl_qreqn` 使 FSM 更新。如果此时 `ctl_qactive=1`，说明 group 里还有活动，FSM 进入 `Q_DENIED`，并保持 `dev_qreqn=1`。如果 `ctl_qactive=0`，FSM 进入 `Q_REQUEST`，并把 `dev_qreqn=0` 发给所有 device。

简化波形：

```text
ctl_qreqn:     1 -> 0
ctl_qactive:   0
aggr_fsm:      Q_RUN -> Q_REQUEST
dev_qreqn:     all 1 -> all 0
```

### 7.2 REQUEST 等待所有 device stop

`Q_REQUEST` 逻辑见 [verilog/perseus_cb_qch_aggregator.sv:119](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:119)。

在这个状态里：

```text
dev_qreqn = all 0
```

如果 `dev_entry_accepted=1`，也就是所有 device 都把 `qacceptn` 拉低且 group 不 active，FSM 进入 `Q_STOPPED`，并把 `ctl_qacceptn=0` 返回给 CPU CMPX。

如果 `dev_entry_denied=1`，也就是任意 device deny 或者 group active 重新出现，FSM 进入 `Q_BACKOFF`，并把 `ctl_qdeny=1` 返回给 CPU CMPX。

### 7.3 STOPPED 保持低功耗态

`Q_STOPPED` 逻辑见 [verilog/perseus_cb_qch_aggregator.sv:135](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:135)。

在 stopped 期间：

```text
ctl_qacceptn = 0
ctl_qdeny    = 0
dev_qreqn    = all 0
```

当 CPU CMPX 把 `ctl_qreqn` 拉回 1，表示 group 要退出低功耗，FSM 进入 `Q_EXIT`，并把 `dev_qreqn` 拉回 1。

### 7.4 EXIT 等待所有 device 回 RUN

`Q_EXIT` 逻辑见 [verilog/perseus_cb_qch_aggregator.sv:142](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:142)。

退出时，aggregator 等 `dev_exit_accepted=&dev_qacceptn`。只有所有 device 都把 `qacceptn` 拉回 1，control side 才能看到 `ctl_qacceptn=1`，FSM 回到 `Q_RUN`。

这保证了 CPU CMPX 不会在某个资源还没真正恢复 run 时，就继续后续 power-up 或 coherency connect 动作。

### 7.5 DENY 和 BACKOFF

`Q_DENIED` 逻辑见 [verilog/perseus_cb_qch_aggregator.sv:114](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:114)。这是 `Q_RUN` 阶段因为 `ctl_qactive=1` 导致的快速 deny。它等待 `ctl_qreqn` 回到 1 后返回 `Q_RUN`。

`Q_BACKOFF` 逻辑见 [verilog/perseus_cb_qch_aggregator.sv:128](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:128)。这是已经进入 `Q_REQUEST` 后，某个 device deny 或 group active 重新出现的回退路径。它会逐步把相关 device 的 `dev_qreqn` 拉回 1，并等待 `ctl_continue`：

```text
ctl_qreqn = 1
all dev_qreqn = 1
all dev_qacceptn = 1
all dev_qdeny = 0
```

满足后，FSM 回到 `Q_RUN`。

## 8. reset 和 debug recovery

reset/debug 分支从 [verilog/perseus_cb_qch_aggregator.sv:162](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:162) 开始。

### 8.1 `STOPPED_IN_RESET=1`

对应分支是 `g_stopped_in_reset`：

- reset 后 `aggr_fsm=Q_STOPPED`，见 [verilog/perseus_cb_qch_aggregator.sv:172](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:172)。
- reset 后 `ctl_qacceptn=0`，见 [verilog/perseus_cb_qch_aggregator.sv:179](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:179)。
- reset 后 `dev_qreqn=0`，见 [verilog/perseus_cb_qch_aggregator.sv:193](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:193)。

当 `dbgrecov_mode=1` 时：

- `aggr_fsm_dbgr=Q_STOPPED`
- `ctl_qacceptn_dbgr=0`
- `ctl_qdeny_dbgr=0`
- `dev_qreqn_dbgr = dev_qreqn & ~dbgrecov_reset_dev`

对应代码见 [verilog/perseus_cb_qch_aggregator.sv:165](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:165) 到 [verilog/perseus_cb_qch_aggregator.sv:169](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:169)。

这表示 debug recovery 可以把选中的 device request 强制保持为 0，使对应资源留在 stopped/reset 相关状态。

### 8.2 `STOPPED_IN_RESET=0`

对应分支是 `g_run_in_reset`：

- reset 后 `aggr_fsm=Q_RUN`，见 [verilog/perseus_cb_qch_aggregator.sv:210](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:210)。
- reset 后 `ctl_qacceptn=1`，见 [verilog/perseus_cb_qch_aggregator.sv:217](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:217)。
- reset 后 `dev_qreqn=1`，见 [verilog/perseus_cb_qch_aggregator.sv:231](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:231)。

当 `dbgrecov_mode=1` 时：

- `aggr_fsm_dbgr=Q_RUN`
- `ctl_qacceptn_dbgr=1`
- `ctl_qdeny_dbgr=0`
- `dev_qreqn_dbgr=all 1`

对应代码见 [verilog/perseus_cb_qch_aggregator.sv:204](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:204) 到 [verilog/perseus_cb_qch_aggregator.sv:207](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_aggregator.sv:207)。

这表示 clock 类 group 在 debug recovery 下更偏向保持 run，避免 recovery 过程中 clock 被错误停掉。

## 9. 在 CPU CMPX 中的分组

CPU CMPX 先把内部 active-high request 转成 Q-channel 的 active-low request：

```text
clk_qreqn      = ~clk_qreq
warm_clk_qreqn = ~warm_clk_qreq
pwr_grp1_qreqn = ~pwr_grp1_qreq
pwr_grp2_qreqn = ~pwr_grp2_qreq
pwr_grp3_qreqn = ~pwr_grp3_qreq
pwr_grp4_qreqn = ~pwr_grp4_qreq
```

对应代码见 [verilog/perseus_cb_cpu_cmpx.sv:1261](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1261)。

### 9.1 clock group

`u_clk_qch_aggr` 聚合普通 bridge clock Q-channel：

```text
timestamp_clk
event_clk
atb_clk
axistream_clk
```

实例位置：

- `NUM_CHI==2` 路径：[verilog/perseus_cb_cpu_cmpx.sv:1270](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1270)
- `NUM_CHI==1` 路径：[verilog/perseus_cb_cpu_cmpx.sv:1372](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1372)

`dev_qactive` 中 timestamp clock 被固定为 0，见 [verilog/perseus_cb_cpu_cmpx.sv:1285](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1285)。这说明 timestamp clock 这一路参与 request/accept，但没有作为 active 源参与 group active 判断。

### 9.2 warm clock group

`u_warm_clk_qch_aggr` 聚合 CHI clock Q-channel：

- `NUM_CHI==2` 时聚合 `m0/m1` 两路 CHI clock，见 [verilog/perseus_cb_cpu_cmpx.sv:1295](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1295)。
- `NUM_CHI==1` 时只聚合 `m0`，见 [verilog/perseus_cb_cpu_cmpx.sv:1397](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1397)。

这一路和普通 clock group 分开，是因为 CHI clock 在 WFX warm / RUN_NOCHI / powerdown 场景中有独立的处理节奏。CPU CMPX 后面会把普通 clock group 和 warm clock group 的状态组合起来：

- `clk_qrun_combined`
- `clk_qstopped_combined`
- `clk_qdenied_combined`

组合逻辑见 [verilog/perseus_cb_cpu_cmpx.sv:1534](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1534)。

### 9.3 power group 1：AXI-stream

`u_pwr_grp1_qch_aggr` 聚合：

```text
axistream_cpu_powerdown
axistream_sys_powerdown
```

实例位置：[verilog/perseus_cb_cpu_cmpx.sv:1477](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1477)。

CPU CMPX 通过 `pwr_grp1_qrun/qstopped/qdenied` 解码它的状态，见 [verilog/perseus_cb_cpu_cmpx.sv:1540](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1540)。

### 9.4 power group 2：timestamp/event

`u_pwr_grp2_qch_aggr` 聚合：

```text
timestamp_powerdown
event_powerdown
```

实例位置：[verilog/perseus_cb_cpu_cmpx.sv:1501](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1501)。

CPU CMPX 通过 `pwr_grp2_qrun/qstopped/qdenied` 解码它的状态，见 [verilog/perseus_cb_cpu_cmpx.sv:1545](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1545)。

### 9.5 power group 3：ATB

`u_pwr_grp3_qch_aggr` 聚合：

```text
atb_cpu_powerdown
atb_sys_powerdown
```

实例位置：

- `NUM_CHI==2` 路径：[verilog/perseus_cb_cpu_cmpx.sv:1320](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1320)
- `NUM_CHI==1` 路径：[verilog/perseus_cb_cpu_cmpx.sv:1422](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1422)

CPU CMPX 对 group3 的 deny 判断多了一个 `atb_sys_powerdown_done` 条件，见 [verilog/perseus_cb_cpu_cmpx.sv:1552](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1552)。这说明 ATB SYS powerdown 的完成关系会影响 group3 deny 被上层看见的时机。

### 9.6 power group 4：CHI

`u_pwr_grp4_qch_aggr` 聚合 CHI CPU/SYS powerdown Q-channel：

- `NUM_CHI==2` 时聚合四路：`chi_cpu_m0`、`chi_sys_m0`、`chi_cpu_m1`、`chi_sys_m1`，见 [verilog/perseus_cb_cpu_cmpx.sv:1345](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1345)。
- `NUM_CHI==1` 时聚合两路：`chi_cpu_m0`、`chi_sys_m0`，见 [verilog/perseus_cb_cpu_cmpx.sv:1447](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1447)。

CPU CMPX 通过 `pwr_grp4_qrun/qstopped/qdenied` 解码它的状态，见 [verilog/perseus_cb_cpu_cmpx.sv:1555](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_cmpx.sv:1555)。

这就是前面学习 CHI low-power 时看到的关键点：`perseus_cb_cpu_chi` 自己不会决定 group4 什么时候 stop。CPU CMPX 通过 `u_pwr_grp4_qch_aggr` 拉低 `chi_cpu_powerdown_qreqn*` 和 `chi_sys_powerdown_qreqn*`，然后等待 CHI wrapper 返回 `qacceptn/qdeny/qactive`。

## 10. 和 `perseus_cb_qch_slave` 的边界

本项目还有一个相近模块：`perseus_cb_qch_slave`，module 声明在 [verilog/perseus_cb_qch_slave.sv:22](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_qch_slave.sv:22)。

两者区别：

| 模块 | 使用位置 | 作用 |
|---|---|---|
| `perseus_cb_qch_aggregator` | CPU CMPX | 一个 control Q-channel 控制多个 device Q-channel |
| `perseus_cb_qch_slave` | SYS CMPX | 单个 Q-channel slave，根据 `current_activity_i` accept 或 deny |

例如 SYS CMPX 的 complex clock Q-channel 用的是 `perseus_cb_qch_slave`，实例位置 [verilog/perseus_cb_sys_cmpx.sv:766](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:766)；core clock Q-channel 也用 `perseus_cb_qch_slave`，实例位置 [verilog/perseus_cb_sys_cmpx.sv:835](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cmpx.sv:835)。

所以不要把这两个模块混在一起：

- `qch_slave` 是“我这个模块能不能被停”的单设备响应器。
- `qch_aggregator` 是“我控制的一组设备能不能一起被停”的多设备聚合器。

## 11. 为什么这样设计

### 11.1 CPU CMPX FSM 不直接处理每路 Q-channel

如果 CPU CMPX 主 FSM 直接处理 AXI、ATB、event、timestamp、CHI 的每一路 Q-channel，它需要在每个低功耗状态里写大量重复条件：

```text
all_accept = dev0_accept & dev1_accept & ...
any_deny   = dev0_deny | dev1_deny | ...
any_active = dev0_active | dev1_active | ...
```

还要处理 deny 后如何撤回 `qreqn`、exit 时如何等待所有 device 回 run。`perseus_cb_qch_aggregator` 把这些协议级细节封装起来，CPU CMPX 主 FSM 只看 group 级状态。

### 11.2 用参数适配 NUM_CHI=1/2

CHI 数量可配置。`NUM_CHI==2` 时 group4 有四路 CHI powerdown；`NUM_CHI==1` 时只有两路。通过 `CB_NUM_QCH` 参数，同一个 aggregator 可以覆盖这两种配置，不需要复制两套 FSM。

### 11.3 deny 后有明确 backoff

`Q_BACKOFF` 的存在很重要。低功耗请求可能已经发给多个 device，其中一部分已经 accept，另一部分 deny。此时不能只把 group `ctl_qdeny` 拉高就结束，还必须把已经被 request 的 device 拉回 run，并等待它们都恢复。这就是 `Q_BACKOFF` 的硬件意义。

### 11.4 active 直接阻止 stop

`ctl_qactive = |dev_qactive`，且 `dev_entry_denied` 包含 `ctl_qactive`。这让 group stop 条件非常保守：只要任意 device 还有活动，就不能宣告整个 group stopped。这是低功耗设计里必要的安全约束。

## 12. 收益和取舍

收益：

- 多路 Q-channel 聚合逻辑集中，CPU CMPX 主 FSM 更清晰。
- 同一模块覆盖 clock group、warm clock group、power group1/2/3/4。
- 支持 `CB_NUM_QCH` 参数，适配 `NUM_CHI=1/2`。
- deny 和 backoff 行为统一，避免不同资源 group 行为不一致。
- debug recovery 下能强制 run 或 stopped，配合 CPU CMPX recovery 流程。

取舍：

- group 行为偏保守，任意 device active 或 deny 都会影响整个 group。
- `ctl_qactive` 是 OR 汇总，无法从 group-level 信号直接看出是哪一路 device active，需要 debug 时观察 `dev_qactive` 向量。
- `STOPPED_IN_RESET` 让同一个 FSM 有两种 reset 语义，读实例时必须结合参数看，不能只看 module 默认值。
- `disable_lpiqpc*`、`dbgrecov_entry` 在本文件行为逻辑中未直接使用，容易让读代码的人误以为它们参与了 FSM；实际行为要以当前 RTL 组合逻辑为准。

## 13. 最终硬件行为

综合后，这个模块生成一组小状态机和寄存器：

- 当 `ctl_qreqn=1` 时，group 维持 run，`dev_qreqn` 通常为 1。
- 当 `ctl_qreqn=0` 且 group 没有 activity 时，FSM 把所有 `dev_qreqn` 拉低，等待所有 device accept。
- 所有 device accept 且无 activity 后，`ctl_qacceptn` 拉低，告诉 CPU CMPX 这个 group 已 stopped。
- 任意 device deny 或 group active 出现时，`ctl_qdeny` 拉高，并进入 backoff 或 denied。
- 当 `ctl_qreqn` 拉回 1 时，FSM 等所有 device 退出 stopped，最后回到 run。
- reset 后初态由 `STOPPED_IN_RESET` 决定。
- debug recovery 模式下，clock 类 group 可被强制 run，powerdown 类 group 可被强制 stopped 或选择性拉低 device request。

从系统效果看，CPU CMPX 能用它把多个分散资源包装成一个“可停/不可停”的 group。后续 CPU CMPX 的 `WFX`、`EMU`、`OFF` 状态机只需要等待 `clk_qstopped_combined`、`pwr_qstopped_combined`、`pwr_grp4_qstopped` 这类 group-level 条件。

## 14. 建议波形/debug 信号

单看 aggregator：

```text
aggr_fsm
ctl_qreqn
ctl_qacceptn
ctl_qdeny
ctl_qactive
dev_qreqn
dev_qacceptn
dev_qdeny
dev_qactive
dev_entry_accepted
dev_entry_denied
dev_exit_accepted
ctl_continue
aggr_active
dbgrecov_mode
dbgrecov_reset_dev
```

看 CPU CMPX clock group：

```text
clk_qreq
clk_qreqn
clk_qacceptn
clk_qdeny
clk_qactive
clk_qrun
clk_qstopped
clk_qdenied
timestamp_clk_qreqn_o
event_clk_qreqn_o
atb_clk_qreqn_o
axistream_clk_qreqn_o
```

看 CHI warm clock group：

```text
warm_clk_qreq
warm_clk_qreqn
warm_clk_qacceptn
warm_clk_qdeny
warm_clk_qactive
chi_clk_qreqnm0_o
chi_clk_qacceptnm0_i
chi_clk_qdenym0_i
chi_clk_qactivem0_i
chi_clk_qreqnm1_o
chi_clk_qacceptnm1_i
chi_clk_qdenym1_i
chi_clk_qactivem1_i
```

看 CHI power group4：

```text
pwr_grp4_qreq
pwr_grp4_qreqn
pwr_grp4_qacceptn
pwr_grp4_qdeny
pwr_grp4_qactive
pwr_grp4_qrun
pwr_grp4_qstopped
pwr_grp4_qdenied
chi_cpu_powerdown_qreqnm0_o
chi_sys_powerdown_qreqnm0_o
chi_cpu_powerdown_qacceptnm0_i
chi_sys_powerdown_qacceptnm0_i
chi_cpu_powerdown_qdenym0_i
chi_sys_powerdown_qdenym0_i
chi_cpu_powerdown_qactivem0_i
chi_sys_powerdown_qactivem0_i
```

调试低功耗失败时，建议从 group-level 往 device-level 查：

1. 先看 `ctl_qdeny` 是不是被拉高。
2. 如果 deny，查 `dev_qdeny` 哪一位为 1。
3. 如果没有 device deny，查 `ctl_qactive` 和 `dev_qactive` 哪一位为 1。
4. 如果已经 request 很久但不 stopped，查 `dev_qacceptn` 哪一位没有拉低。
5. 如果 exit 卡住，查 `dev_exit_accepted` 为什么不是 1。

## 15. 自检问题

1. `perseus_cb_qch_aggregator` 是 `perseus_cb_cpu_chi` 的子模块吗？
2. `ctl_qactive` 是怎么生成的？为什么任意一路 device active 都会让 group active？
3. `dev_entry_accepted` 为什么不仅要求所有 `dev_qacceptn=0`，还要求 `ctl_qactive=0`？
4. `Q_DENIED` 和 `Q_BACKOFF` 的区别是什么？
5. 为什么 deny 后不能直接回 `Q_RUN`，而要经过 backoff？
6. `STOPPED_IN_RESET=1` 和 `STOPPED_IN_RESET=0` 的 reset 后 `ctl_qacceptn/dev_qreqn` 有什么区别？
7. CPU CMPX 中 `u_pwr_grp4_qch_aggr` 聚合的是哪些 CHI Q-channel？
8. `NUM_CHI==1` 时，为什么 `chi_*m1` 相关 request 被 tie off？
9. `perseus_cb_qch_aggregator` 和 `perseus_cb_qch_slave` 的使用场景有什么不同？
10. 如果 `pwr_grp4_qstopped` 一直不为 1，应该优先看哪些波形？

下一课建议看 `perseus_cb_qch_slave`。它比 aggregator 小，但它是 SYS CMPX 里 complex/core clock Q-channel 的响应器，能补齐“多设备聚合器”和“单设备 Q-channel slave”的区别。
