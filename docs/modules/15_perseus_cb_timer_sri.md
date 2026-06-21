# 15 - perseus_cb_timer / SRI timer path

结论：timer/SRI path 是 SYS side 的“每 PE timer 寄存器银行 + timer 事件源 + 低功耗策略输入”。CPU 或系统侧通过 AXI-stream control packet 访问 timer system register；`perseus_cb_axistream_sys_ctl` 把 `CB_SYSREG_R/W` packet 转成 `axis_tm_srireq`，`perseus_cb_sys_timers` 按 core/thread 选择具体 `perseus_cb_timer`，timer 再返回 `tm_sriresp`。同一个 timer 还产生 active-low timer IRQ、WFE event、SPCNT payload、以及给 SYS CPM 使用的 retention/powerdown 控制位。

这一课重点看这些文件：

- [verilog/perseus_cb_sys.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:913)
- [verilog/perseus_cb_axistream_sys_ctl.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:219)
- [verilog/perseus_cb_sys_timers.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timers.sv:22)
- [verilog/perseus_cb_timer.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:22)
- [verilog/perseus_cb_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:246)
- [verilog/perseus_cb_sys_event.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_event.sv:99)
- [verilog/perseus_cb_sys_timestamp.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timestamp.sv:128)
- [verilog/perseus_cb_sys_cpm.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:364)

## 1. 模块定位

timer path 在 `perseus_cb_sys` 内部，实例连接顺序如下：

```text
AXI-stream SYS control:
  perseus_cb_axistream_sys_ctl
    axis_tm_srireq_o
        |
        v
SYS timer wrapper:
  perseus_cb_sys_timers
    tm_sriresp_o
        |
        v
AXI-stream SC response back to control path

Timer side outputs:
  timer IRQ bits      -> axistream_sys_ctl -> IRQ packet
  tm_wfe_event        -> sys_event -> CPU eventi
  tm0_spcnt           -> sys_timestamp -> CPU SPCNT CDC
  tm*_pwr_ctlr        -> sys_cmpx / sys_cpm low-power decision
  tm_legacy_irq_wakeup-> sys_cmpx / sys_cpm wakeup/retention decision
```

`perseus_cb_sys` 里 timer 相关连接集中在三处：

- AXI-stream SYS control 接收 timer IRQ，输出 `axis_tm_srireq`，见 [verilog/perseus_cb_sys.sv:913](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:913) 和 [verilog/perseus_cb_sys.sv:926](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:926)。
- `perseus_cb_sys_timers` 接收 `axis_tm_srireq` 并返回 `tm_axis_sriresp`，见 [verilog/perseus_cb_sys.sv:1150](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:1150)。
- timer 的低功耗输出送入 `perseus_cb_sys_cmpx`，见 [verilog/perseus_cb_sys.sv:1138](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys.sv:1138)。

## 2. 解决什么问题

这个 path 同时解决四件事：

- SRI register access：把 AXI-stream control packet 转成 timer 内部寄存器读写。
- timer interrupt：根据 `CNT*` compare/control register 产生 timer IRQ 状态，并把变化回报到 AXI-stream。
- WFE event：根据 CNTKCTL/CNTHCTL 的 event 配置，从 counter bit edge 生成 `tm_wfe_event`。
- low-power assist：timer 寄存器 `TIMER_PWRCTLR_EL1` 和 `TIMER_CBCTLR` 给 SYS CPM 提供 core powerdown、WFI/WFE retention、SIMD retention、legacy IRQ wakeup 等策略输入。

所以这里的 timer 不是单纯“计时器寄存器”。它是系统电源管理和事件唤醒的一部分。

## 3. 关键类型和地址

timer SRI address 在 `sri_addr_t` 枚举中定义，见 [verilog/perseus_cb_pkg.sv:246](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:246)。主要包括：

| 地址族 | 例子 | 含义 |
|---|---|---|
| generic counter | `TIMER_CNTFRQ_EL0`、`TIMER_CNTPCT_EL0`、`TIMER_CNTVCT_EL0` | counter 频率、physical/virtual count |
| physical timer | `TIMER_CNTP_TVAL_EL0`、`TIMER_CNTP_CTL_EL0`、`TIMER_CNTP_CVAL_EL0` | non-secure physical timer |
| virtual timer | `TIMER_CNTV_TVAL_EL0`、`TIMER_CNTV_CTL_EL0`、`TIMER_CNTV_CVAL_EL0` | virtual timer |
| hypervisor timer | `TIMER_CNTH*_TVAL/CTL/CVAL_EL2` | EL2/hyp timer variants |
| secure physical | `TIMER_CNTPS_*_EL1` | secure physical timer |
| bridge-specific | `TIMER_CBCTLR`、`TIMER_PWRCTLR_EL1` | WFX IRQ qualification and low-power policy |

SRI request/response 类型定义在 [verilog/perseus_cb_pkg.sv:408](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:408)：

| 类型 | 字段 | 含义 |
|---|---|---|
| `xpt_sri_req_t` | `srreq` | 有效请求 |
| `xpt_sri_req_t` | `sraddr` | timer system register 地址 |
| `xpt_sri_req_t` | `srdest` | thread/timer 选择，`0` 选 timer0，`1` 选 timer1 |
| `xpt_sri_req_t` | `srwdata` | 64-bit write data，按 16-bit AXI-stream beat 分段 |
| `xpt_sri_req_t` | `srwrite` | 读/写方向 |
| `xpt_sri_resp_t` | `srrdata` | 64-bit read data，按 16-bit beat 分段 |
| `xpt_sri_resp_t` | `srack` | 响应有效 |

timer IRQ bundle `tm_irq_t` 定义在 [verilog/perseus_cb_pkg.sv:389](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_pkg.sv:389)，字段都是 active-low：`ncntpnsirq`、`ncntpsirq`、`ncntvirq`、`ncnthvsirq`、`ncnthpsirq`、`ncnthvirq`、`ncnthpirq`。

## 4. AXI-stream 到 SRI 请求

`perseus_cb_axistream_sys_ctl` 识别 CS 方向 packet：

- `sri_rd`：`pkt_id == CB_SYSREG_R`
- `sri_wr`：`pkt_id == CB_SYSREG_W`
- `sri_en`：当前 CS beat 是 SRI read/write

对应逻辑见 [verilog/perseus_cb_axistream_sys_ctl.sv:219](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:219)。

请求组包过程：

| 逻辑 | 代码位置 | 作用 |
|---|---|---|
| `sri_req_q.srreq` | [verilog/perseus_cb_axistream_sys_ctl.sv:248](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:248) | 在 SRI packet 最后一拍置起请求 |
| `sri_req_q.sraddr` | [verilog/perseus_cb_axistream_sys_ctl.sv:259](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:259) | 从 address beat 捕获 timer register 地址 |
| `sri_req_q.srwrite` | [verilog/perseus_cb_axistream_sys_ctl.sv:264](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:264) | 记录读写方向 |
| `sri_req_peid_q` | [verilog/perseus_cb_axistream_sys_ctl.sv:264](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:264) | 从 `tid.peid` 记录目标 core |
| `sri_req_q.srwdata` | [verilog/perseus_cb_axistream_sys_ctl.sv:271](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:271) | 写请求时捕获 64-bit 数据的各个 16-bit beat |
| `axis_tm_srireq_o[i]` | [verilog/perseus_cb_axistream_sys_ctl.sv:279](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:279) | 只把请求送给 `peid` 命中的 core |

这里的重点是：AXI-stream 包里有 `peid`，所以 `axis_tm_srireq_o` 是按 core 分发的；同一个 core 内再由 `srdest` 选择 thread timer0/timer1。

## 5. SRI 响应回包

timer 返回 `tm_axis_sriresp_i[i]` 后，`perseus_cb_axistream_sys_ctl` 会按保存的 `sri_req_peid_q` 做 mux/OR，见 [verilog/perseus_cb_axistream_sys_ctl.sv:288](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:288)。

响应侧有两个行为：

- 对 write，返回一个 `CB_SYSREG_W` 类型的短响应，`tdata` 为 0。
- 对 read，返回 `CB_SYSREG_R` 类型响应，并把 `srrdata` 分成多个 16-bit beat 放到 SC 方向 packet。

关键连接见 [verilog/perseus_cb_axistream_sys_ctl.sv:294](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:294) 到 [verilog/perseus_cb_axistream_sys_ctl.sv:369](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:369)。

一个容易忽略的保护是 reset drop：如果目标 core 正在 logical reset，SRI response 可以被 drop，不继续向 SC 方向发，见 [verilog/perseus_cb_axistream_sys_ctl.sv:336](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:336)。

## 6. sys_timers wrapper

`perseus_cb_sys_timers` 是每 core/thread 的 timer wrapper。端口见 [verilog/perseus_cb_sys_timers.sv:29](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timers.sv:29)。

每个 core 内：

- `tm_srireq_i[tm].srdest == 0` 访问 timer0。
- `tm_srireq_i[tm].srdest == 1` 访问 timer1。
- `tm_sriresp_o[tm].srack` 固定为 `1'b1`，read data 从 timer0/timer1 按 `srdest` mux 出来。

对应逻辑在 [verilog/perseus_cb_sys_timers.sv:82](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timers.sv:82)。timer0 实例见 [verilog/perseus_cb_sys_timers.sv:90](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timers.sv:90)，timer1 在 `NUM_THREADS==2` 时实例化，见 [verilog/perseus_cb_sys_timers.sv:121](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timers.sv:121)。

如果只有单线程，`tm1_pwr_ctlr_o` 被 tie 成 `{31'b0, 1'b1}`，见 [verilog/perseus_cb_sys_timers.sv:155](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timers.sv:155)。这让后续 CPM 逻辑不用到处 special-case timer1。

## 7. timer register bank

`perseus_cb_timer` 是真正的寄存器和 compare 逻辑。它使用 `periphclk`，内部通过 `perseus_cell_clkgate` 产生 `clk_timer`，见 [verilog/perseus_cb_timer.sv:274](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:274)。

两个关键控制：

```text
srreq_int      = srreq & ~tm_resetreq
timer_clock_en = force_rcg_enable | srreq_int | simd_ret_ctrl_change | tm_resetreq
```

含义是：

- timer reset request 期间不接受正常 SRI 访问。
- 有 SRI 访问、reset 写默认值、SIMD retention 控制变化或 force clock 时，才打开 timer register clock。

read decode 从 [verilog/perseus_cb_timer.sv:285](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:285) 开始，write decode 从 [verilog/perseus_cb_timer.sv:316](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:316) 开始。`tm_resetreq` 会强制若干 control register 走 write path，用 `srwdata_rst0/srwdata_rst1` 写入 reset 需要的默认值，见 [verilog/perseus_cb_timer.sv:345](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:345)。

read data 最后统一 OR 到 `srrdata`，见 [verilog/perseus_cb_timer.sv:775](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:775)。因为每次只会有一个 read decode 有效，所以这种 OR mux 是常见 RTL 写法。

## 8. counter、TVAL 和 CVAL

timer 的时间基准来自 SYS timestamp 解压后的 `sys_cntvalue`。`perseus_cb_sys_timers` 在 `sys_cntvalue_en_i` 时锁存 counter 到 `cntvalue_rs`，低 11 bit 输出为 `tm_cntvalue_o` 给 CPM retention counter 使用，见 [verilog/perseus_cb_sys_timers.sv:166](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timers.sv:166) 和 [verilog/perseus_cb_sys_timers.sv:174](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timers.sv:174)。

在 `perseus_cb_timer` 内：

- `cp_cntpct = cntvalueb_rs`，见 [verilog/perseus_cb_timer.sv:590](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:590)。
- `cp_cntvct = cntvalueb_rs - cp_cntvoff`，见 [verilog/perseus_cb_timer.sv:594](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:594)。
- 写 `TVAL` 时，硬件把相对时间转换成绝对 compare value：`current counter + sign-extended TVAL`，见 [verilog/perseus_cb_timer.sv:598](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:598)。
- 读 `TVAL` 时，硬件返回 `CVAL - current counter`，例如 secure physical timer 见 [verilog/perseus_cb_timer.sv:389](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:389)，virtual timer 见 [verilog/perseus_cb_timer.sv:432](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:432)。

这就是为什么 RTL 同时保存 `CVAL`，但访问接口上还支持 `TVAL`。`CVAL` 适合硬件 compare，`TVAL` 适合软件写“从现在起多少 tick 后触发”。

## 9. timer IRQ 产生和上报

timer IRQ 的产生分三步：

1. compare 判断是否到期，例如 `cntpsirq_triggered = cp_cntpct >= cp_cntp_cval`，见 [verilog/perseus_cb_timer.sv:682](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:682)。
2. control register 的 enable 位决定是否真正产生 irq，例如 `cntp_ctl_timer_en`，见 [verilog/perseus_cb_timer.sv:699](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:699)。
3. mask 位决定是否输出到 masked irq，例如 `msk_cntpsirq = cntpsirq & ~cntp_ctl_mask_intrpt`，见 [verilog/perseus_cb_timer.sv:699](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:699)。

输出端口是 active-low，所以最后输出为反相后的 `tm_ncnt*irq`，见 [verilog/perseus_cb_timer.sv:861](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:861)。

这些 timer IRQ 进入 `perseus_cb_axistream_sys_ctl` 后，会被保存为 `tm_irq_q`。只要当前 timer IRQ bundle 和上一拍不同，就生成一个 AXI-stream `IRQ` packet，见 [verilog/perseus_cb_axistream_sys_ctl.sv:397](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:397) 到 [verilog/perseus_cb_axistream_sys_ctl.sv:431](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_axistream_sys_ctl.sv:431)。

注意：这里上报的是 timer IRQ 状态变化，而不是每周期都重复发送当前值。

## 10. WFE event

timer 还能从 counter bit 边沿生成 WFE event。

相关配置来自：

- `CNTKCTL_EL1`：`cntkctl_evnti`、`cntkctl_evntdir`、`cntkctl_evnten`，见 [verilog/perseus_cb_timer.sv:359](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:359)。
- `CNTHCTL_EL2`：`cnthctl_evnti`、`cnthctl_evntdir`、`cnthctl_evnten`，见 [verilog/perseus_cb_timer.sv:501](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:501)。

硬件采样 physical counter bit 和 virtual counter bit：

- `nxt_pcnt_sample_bit = cp_cntpct[cnthctl_evnti] & cnthctl_evnten`
- `nxt_vcnt_sample_bit = cp_cntvct[cntkctl_evnti] & cntkctl_evnten`

对应代码见 [verilog/perseus_cb_timer.sv:674](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:674)。边沿检测和 event 合成见 [verilog/perseus_cb_timer.sv:844](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:844)。

`eventstrmdisable` 会屏蔽 virtual event stream，见 [verilog/perseus_cb_timer.sv:847](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:847)。输出 `tm_wfe_event` 送到 `perseus_cb_sys_event`，并与外部 `sys_eventi` OR 后跨到 CPU side 的 `cb_eventi`，见 [verilog/perseus_cb_sys_event.sv:99](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_event.sv:99)。

## 11. low-power control

timer 有两个 bridge-specific 寄存器特别重要。

`TIMER_PWRCTLR_EL1` 控制 core/thread 和 SIMD retention/powerdown 策略，写入逻辑见 [verilog/perseus_cb_timer.sv:723](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:723)：

| 位域 | timer 内部信号 | 含义 |
|---|---|---|
| `[0]` | `pwr_ctlr_pwrdnen` | 允许 WFI/thread/core powerdown 相关策略 |
| `[6:4]` | `pwr_ctlr_wfi_ret_ctrl` | WFI retention delay/control |
| `[9:7]` | `pwr_ctlr_wfe_ret_ctrl` | WFE retention delay/control |
| `[12:10]` | `pwr_ctlr_simd_ret_ctrl` | SIMD/NEON retention delay/control |

打包后的 `tm_pwr_ctlr` 输出见 [verilog/perseus_cb_timer.sv:736](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:736)。SYS CPM 使用这些位决定 WFX retention 和 NEON retention，例如 `wfx_ret_allowed`、`wfx_ret_ctl`、`neon_ret_ctl` 相关逻辑见 [verilog/perseus_cb_sys_cpm.sv:364](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:364)。

`TIMER_CBCTLR` 控制 legacy IRQ/FIQ/VIRQ/VFIQ 是否能作为 WFX wakeup 条件。相关寄存器在 [verilog/perseus_cb_timer.sv:756](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:756)，最终组合成 `tm_legacy_irq_wakeup`，见 [verilog/perseus_cb_timer.sv:854](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:854)。

CPM 还使用 `tm_cntvalueb[10:0]` 作为 retention counter 的时间基准，实例见 [verilog/perseus_cb_sys_cpm.sv:444](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:444) 和 [verilog/perseus_cb_sys_cpm.sv:454](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_cpm.sv:454)。

## 12. SPCNT 路径

`perseus_cb_sys_timers` 还把 timer0 的 counter 输出给 SPCNT path：

- `tm0_spcnt_o = cntvalue_rs`
- `tm0_spcnten_o` 是 `sys_cntvalue_en_i` 打拍
- `tm0_spcntpct_o = 1'b1`

代码见 [verilog/perseus_cb_sys_timers.sv:176](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timers.sv:176)。

在 `perseus_cb_sys_timestamp` 中，如果 `SPCNT_EN==1`，`tm0_spcnt` 会通过 `async_ts_slave` 作为 `sys_cpu_spcnt_payload` 跨到 CPU side，见 [verilog/perseus_cb_sys_timestamp.sv:128](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timestamp.sv:128) 到 [verilog/perseus_cb_sys_timestamp.sv:144](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_timestamp.sv:144)。

所以 timer0 不只服务 timer compare，也承担 SPCNT payload 的源数据。

## 13. reset 行为

timer reset 有两层：

- `nsysporeset` 是 timer wrapper 和 timer register 的异步 POR reset。
- `cpm_tmresetreq` 是 CPM 发来的 timer reset request，会进入 `perseus_cb_timer` 的 `tm_resetreq`。

在 `perseus_cb_timer` 中，`tm_resetreq` 有两个作用：

- 阻止正常 SRI 访问：`srreq_int = srreq & ~tm_resetreq`。
- 触发 control register 写默认值：多个 `wr_*_ctl*` 和 `wr_pwr_ctlr_el1` 都 OR 上 `tm_resetreq`。

相关逻辑见 [verilog/perseus_cb_timer.sv:274](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:274) 到 [verilog/perseus_cb_timer.sv:346](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_timer.sv:346)。

这意味着 timer reset 不是简单把所有 flop 异步清零，而是让一部分 architected/control register 通过正常 write path 回到 reset 语义。

## 14. 为什么这样设计

这里分成 AXI-stream SYS control、sys_timers wrapper、per-thread timer 三层，有几个实际好处：

- AXI-stream 层只负责 packet/SRI 转换，不需要知道 timer 具体 register 语义。
- timer 层只看简单的 `srreq/sraddr/srwrite/srwdata`，不需要知道 AXI-stream beat、`tid`、`tlast`。
- sys_timers wrapper 统一处理 core/thread 参数化，`NUM_THREADS==1/2` 的差异不污染 timer register bank。
- timer IRQ 用“状态变化 packet”回报，减少 AXI-stream 流量。
- `TIMER_PWRCTLR_EL1` 把软件可编程低功耗策略和 SYS CPM 硬件 sequencing 接起来，让 firmware/software 能调 retention 延迟和 powerdown 允许条件。

代价是路径比较绕：一次 timer register read 会经过 AXI-stream packet 拆包、SRI request、timer read mux、SRI response、AXI-stream 回包。这个复杂度换来的是统一控制通道和多 core/thread 参数化。

## 15. 最终硬件行为

综合成硬件后，这部分会表现为：

- 收到 `CB_SYSREG_R/W` packet 时，按 `tid.peid` 和 `srdest` 访问对应 core/thread 的 timer register。
- read 返回 `srrdata`，再被切成 AXI-stream SC beat 回去。
- write 更新 timer frequency/control/compare/offset/power-control 等寄存器。
- counter 到达 compare value 且 timer enable、未 mask 时，对应 `tm_ncnt*irq` 拉低。
- timer IRQ bundle 变化时，SYS AXI-stream control path 生成一个 `IRQ` packet。
- CNTKCTL/CNTHCTL 配置的 counter bit 边沿产生 `tm_wfe_event`，通过 event CDC 唤醒 CPU。
- `TIMER_PWRCTLR_EL1` 配置影响 SYS CPM 对 WFI/WFE retention、SIMD retention、core powerdown 的判断。
- timer0 counter 还可作为 SPCNT payload 跨到 CPU side。

## 16. 建议波形/debug 信号

SRI access：

- `cs_tvalid_i`
- `cs_tready_o`
- `cs_payld_i.tid.pkt_id`
- `cs_payld_i.tid.peid`
- `cs_payld_i.tlast`
- `sri_en`
- `sri_req_q.srreq`
- `sri_req_q.sraddr`
- `sri_req_q.srwrite`
- `sri_req_q.srwdata`
- `axis_tm_srireq_o`
- `tm_axis_sriresp_i`
- `sri_resp_q.srack`
- `sri_arb_payld`

timer register/compare：

- `srreq`
- `srreq_int`
- `sraddr`
- `srwrite`
- `srrdata`
- `cntvalueb_rs`
- `cp_cntpct`
- `cp_cntvct`
- `cp_cntvoff`
- `cp_cntp_cval`
- `cp_cntv_cval`
- `cntp_ctl_timer_en`
- `cntp_ctl_mask_intrpt`
- `cntpnsirq_triggered`
- `msk_cntpnsirq`
- `tm_ncntpnsirq`

IRQ/event/power：

- `tm_irq_in`
- `tm_irq_q`
- `tm_irq_create`
- `irq_arb_tvalid`
- `irq_arb_payld`
- `cntkctl_evnti`
- `cntkctl_evntdir`
- `cntkctl_evnten`
- `cnthctl_evnti`
- `timer_wfe_event`
- `tm_wfe_event`
- `tm0_pwr_ctlr`
- `tm1_pwr_ctlr`
- `tm_legacy_irq_wakeup`
- `tm_simd_ret_ctrl_change`
- `wfx_ret_allowed`
- `neon_ret_allowed`
- `core_pwrdn_req_eff`

## 17. 自检问题

1. 一个 `CB_SYSREG_R` packet 如何根据 `tid.peid` 只访问目标 core 的 timer？
2. `srdest` 在 `sys_timers` 中选择的是 core 还是 thread？
3. 为什么 `srreq_int` 要屏蔽 `tm_resetreq`？
4. 写 `TVAL` 时，为什么硬件要转换成 `CVAL` 保存？
5. timer IRQ 为什么输出是 `tm_ncnt*irq`，而不是 `tm_cnt*irq`？
6. `perseus_cb_axistream_sys_ctl` 为什么只在 timer IRQ 状态变化时发 `IRQ` packet？
7. `CNTKCTL_EL1` 和 `CNTHCTL_EL2` 的 event bit 如何变成 `tm_wfe_event`？
8. `TIMER_PWRCTLR_EL1[6:4]`、`[9:7]`、`[12:10]` 分别影响 SYS CPM 的哪类 retention？
9. `tm_legacy_irq_wakeup` 和 timer compare IRQ 是同一类信号吗？
10. 为什么 timer0 还要输出 `tm0_spcnt` 给 timestamp/SPCNT path？

下一课建议看 reset/clock 相关模块，尤其是 `perseus_cb_sys_cmpx` 里的 timer reset、core reset、clock Q-channel 如何和前面学过的 idle/powerdown 串起来。
