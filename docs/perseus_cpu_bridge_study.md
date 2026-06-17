# Perseus CPU Bridge RTL 学习手册

> 目标：把这个项目从“文件很多、信号很多”拆成可学习的结构。本文不复制 RTL 代码，而是按模块、数据流、状态机、关键寄存器解释为什么这样做、这样做的好处，以及电路最终产生什么行为。

## 0. 先建立项目心智模型

这个工程实现的是一个 CPU Bridge，核心任务是把 CPU/cluster 一侧和 system/peripheral 一侧连接起来，同时处理：

- CHI 一致性互连 flit 通道。
- AXI-stream 控制包通道，包括 IRQ、PMU snapshot、系统寄存器访问、错误响应。
- ATB trace 通道，包括 flush 和 sync request。
- event、timestamp、timer。
- 低功耗、时钟门控、复位、WFI/WFE、debug recovery。

可以把它理解成两半：

```text
CPU domain                                  SYS/peripheral domain
----------                                  ---------------------
perseus_cb_cpu                              perseus_cb_sys
  CPU CHI adapter       async FIFO/pointers   SYS CHI adapter
  CPU AXI-stream        async FIFO/pointers   SYS AXI-stream
  CPU ATB trace         async FIFO/pointers   SYS ATB trace
  CPU event/timestamp   req/ack CDC           SYS event/timestamp/timer
  CPU idle/cmpx         Q-channel/pstate      SYS CPM/cmpx/reset
```

顶层 `verilog/perseus_cb_top.sv` 只是把两半结构性连接起来。真正要读懂项目，需要按“通路”而不是按文件名顺序读。

## 1. 推荐阅读顺序

1. `verilog/perseus_cb_pkg.sv`
   先看所有 enum、struct、包类型。这里定义了电源状态、idle 状态、AXI packet 类型、timer register 地址。

2. `verilog/perseus_cb_chi_pkg.sv`
   看 CHI opcode 和 flit 类型。读 CHI 模块时先知道 TXREQ/TXRSP/TXDAT/RXSNP/RXRSP/RXDAT 各是什么。

3. `verilog/perseus_cb_params.sv`
   看 FIFO 深度和参数宏。尤其注意 `2+CPU_SYNC_LEVELS+SYS_SYNC_LEVELS` 这种深度计算，它直接解释了 CDC 延迟为什么需要额外 FIFO 空间。

4. `verilog/perseus_cb_top.sv`
   看 `u_cpu` 和 `u_sys` 的连线，建立 CPU->SYS、SYS->CPU 的 async FIFO 指针方向。

5. `verilog/perseus_cb_async_tx.sv` 和 `verilog/perseus_cb_async_rx.sv`
   这是所有异步 FIFO 的核心。读懂它，CHI/AXI/ATB 都会变简单。

6. CHI 通路：
   `perseus_cb_cpu_chi.sv`、`perseus_cb_sys_chi.sv`、`perseus_cb_chi_channel_async_tx.sv`、`perseus_cb_chi_channel_async_rx.sv`、`perseus_cb_async_cpu_chi_in.sv`、`perseus_cb_async_sys_chi_in.sv`、`perseus_cb_async_chi_out.sv`。

7. AXI-stream 通路：
   `perseus_cb_cpu_axistream.sv`、`perseus_cb_sys_axistream.sv`、`perseus_cb_axistream_cpu_ctl.sv`、`perseus_cb_axistream_sys_ctl.sv`。

8. ATB/event/timestamp/timer：
   `perseus_cb_cpu_atb.sv`、`perseus_cb_sys_atb.sv`、`perseus_cb_cpu_event.sv`、`perseus_cb_sys_event.sv`、`perseus_cb_cpu_timestamp.sv`、`perseus_cb_sys_timestamp.sv`、`perseus_cb_timer.sv`。

9. 低功耗和复位：
   `perseus_cb_cpu_idle_ctl.sv`、`perseus_cb_cpu_cmpx.sv`、`perseus_cb_sys_cmpx.sv`、`perseus_cb_sys_cpm.sv`、`perseus_cb_qch_slave.sv`、`perseus_cb_qch_aggregator.sv`、`perseus_cb_async_tx_pwrdn.sv`、`perseus_cb_async_rx_pwrdn.sv`。

## 2. 包文件：先读类型，再读逻辑

### 2.1 `perseus_cb_pkg.sv`

这个包定义非 CHI 的系统语义。

关键类型：

- `pwr_fsm_t`
  用在异步通道 powerdown。状态包括 `POR`、`RUN`、`DEACTIVATE`、`RESET_REQ`、`RESET_ACK`、`DONE`、`DENY`、`ACCEPT`。
  本质是在回答一个问题：停电前 FIFO 是否空、link 是否停、指针是否已经复位。

- `sclk_fsm_t`
  SYS CHI 侧时钟 Q-channel 的小状态机。状态包括 stopped/run/deactivate/deny。SYS CHI 不能简单停钟，必须先处理 CHI link deactivate。

- `cpm_pstate_t`、`cpm_fsm_t`
  SYS 侧 core power manager 的电源状态。`CPM_P_ON`、`CPM_P_FUNCRET`、`CPM_P_FULLRET`、`CPM_P_EMUOFF`、`CPM_P_OFF`、`CPM_P_WARMRST`、`CPM_P_DBGRECOV` 是外部可见电源状态；`cpm_fsm_t` 是内部过渡状态。

- `idle_pstate_t`、`idle_fsm_t`、`wfx_qstate_t`
  CPU idle 控制相关。`IDLE_C_RUN`、`IDLE_C_RUN_NOCHI`、`IDLE_C_WFI_*`、`IDLE_C_WFE_*`、`IDLE_C_EMU`、`IDLE_C_OFF` 描述 core 当前 idle 状态。`wfx_qstate_t` 处理 WFI/WFE Q-channel 和 clock stop/run。

- `xpt_pkt_type_id_t`
  AXI-stream 控制包的 packet id。比如 `CB_SYSREG_R/W` 是系统寄存器读写，`IRQ` 是中断状态包，`PMUSNAPSHOT` 是 PMU snapshot 包，`SB_CORE_FLUSH` 是 core flush 包。

- `xpt_axi_payld_t`
  AXI-stream payload，包含 `tid`、`tdata`、`tlast`、`tuser`。这里的 AXI-stream 不是大数据 DMA，而是 16-bit `tdata` 的控制包流。

为什么这么做：

- 大量状态用 enum 定义，降低 magic number 风险。
- AXI packet、timer register 地址、power state 全部集中在 package，模块只做行为逻辑。
- packed struct 保证跨 FIFO 时可以整体 `$bits()` 打包，既适合 RTL，也适合参数化宽度。

结果：

- 顶层和子模块可以统一用 `$bits(type)` 生成 FIFO 宽度。
- 不同通路虽然协议不同，但都能通过相同 async FIFO 框架传输 packed payload。

### 2.2 `perseus_cb_chi_pkg.sv`

这个包定义 CHI 语义。

关键内容：

- `chi_req_opcode_t`、`chi_snp_opcode_t`、`chi_dat_opcode_t`、`chi_rsp_opcode_t`
  分别描述 REQ、SNP、DAT、RSP flit 的 opcode。

- 全局宽度：
  `CHI_DATA_W=256`、`TXNID_W=12`、`TGTID_W=11`、`LPID_W=5`、`CHI_PA_W=52`。

- flit struct：
  TXREQ、TXRSP、TXDAT、RXSNP、RXRSP、RXDAT 都有 CPU/CB/internal 形式。internal 形式会额外带一些 link/credit/双泵相关内部字段。

为什么这么做：

- CHI flit 字段多，直接用大 vector 容易错位。
- 用 struct 后，模块实例化时能用 `$bits(chi_cb_int_txreq_flit_t)` 计算宽度，不需要手动同步位宽。

结果：

- CHI 通路可以写成同一套 channel async tx/rx 模板，只换 payload type 和 width。

## 3. 参数和 FIFO 深度为什么这样设

`perseus_cb_params.sv` 里默认深度很关键：

```text
TXREQ/TXRSP/TXDAT/RXRSP/RXDAT/ATB = 2 + CPU_SYNC_LEVELS + SYS_SYNC_LEVELS
RXSNP                              = 1 + CPU_SYNC_LEVELS
AXI-stream                         = 2 + CPU_SYNC_LEVELS
```

不要把这些数字当任意 buffer。它们的目的主要是吸收 CDC 同步延迟和反压传播延迟。

举例：写端写入 FIFO 后，读端要经过多级同步才看到 `wptr`。读端读完后，写端也要经过多级同步才看到 `rptr`。如果 FIFO 太浅，写端会因为“还没看到读端释放空间”而过早 backpressure，或者在关电时难以确认 FIFO 是否真正清空。

设计收益：

- 在 CDC 同步器延迟存在时仍能保持吞吐。
- powerdown drain 能可靠判断 FIFO 为空。
- 同一个 FIFO 核可复用于 CHI、AXI-stream、ATB。

## 4. 顶层连接：CPU 半边和 SYS 半边

`perseus_cb_top.sv` 主要做三件事：

1. 用 `$bits(...)` 推导 CHI flit 宽度。
2. 实例化 `perseus_cb_cpu` 和 `perseus_cb_sys`。
3. 在两者之间声明成组的 async FIFO data、write pointer、read pointer、flush、power/reset handshake 信号。

最重要的方向关系：

```text
CPU -> SYS:
  CHI TXREQ/TXRSP/TXDAT
  AXI CS direction
  ATB trace payload
  event/coreinstrret/timestamp ack 等控制信号

SYS -> CPU:
  CHI RXSNP/RXRSP/RXDAT
  AXI SC direction
  timestamp payload
  sys eventi
  reset/power/clock acknowledge
```

注意：CHI 名字里的 TX/RX 是从 CPU/CHI 端口视角命名的，不是从当前模块视角命名。读代码时始终问：“这个 flit 当前在哪个 domain 写 FIFO，哪个 domain 读 FIFO？”

## 5. 异步 FIFO 核心：寄存器级理解

### 5.1 写端 `perseus_cb_async_tx.sv`

关键寄存器：

| 寄存器 | 含义 | 为什么需要 |
|---|---|---|
| `wptr_q[DEPTH-1:0]` | 写指针 toggle vector | 跨域同步后和读指针异或得到每个 entry 是否有效 |
| `wptr_1hot_q[DEPTH-1:0]` | 当前写位置 one-hot | 方便选择写哪个 FIFO entry |
| `fifo_q[DEPTH]` | FIFO 存储体 | 保存 payload |
| `rptr_sync_q` | 同步到写域的读指针 | 写端用它判断 full/empty |
| `pri_port1_q` | double-pumped 时两个输入端口仲裁优先级 | 避免双端口同时写时长期偏向 port0 |

核心判断：

- `fifo_valid = wptr_q ^ rptr_sync_q`
  每一位代表对应 entry 是否“写过但未读”。写指针和读指针在同一 bit 的 toggle 不同，说明该 slot 里有未消费数据。

- full 判断要看当前 slot 和下一 slot。
  因为 double-pumped 模式一次可能写两个 entry，不能只检查当前写位置。

- `tx_qactive = ~tx_fifo_empty`
  只要 FIFO 里还有数据，就向 power/clock 逻辑声明有活动。

为什么不用普通二进制指针：

- 二进制指针多 bit 同时翻转，跨时钟同步时可能采到中间态。
- 这里用 per-entry toggle bit，加 one-hot 位置寄存器，虽然指针位宽更宽，但 CDC 判断简单且局部。

结果：

- 写端能在不知道读端精确周期的情况下安全判断空/满。
- powerdown 时能把指针清零，和读端复位握手配合。

### 5.2 读端 `perseus_cb_async_rx.sv`

关键寄存器：

| 寄存器 | 含义 | 为什么需要 |
|---|---|---|
| `rptr_q[DEPTH-1:0]` | 读指针 toggle vector | 读完 entry 后 toggle 对应 bit |
| `rptr_1hot_q[DEPTH-1:0]` | 当前读位置 one-hot | 选择读哪个 FIFO entry |
| `wptr_sync_q` | 同步到读域的写指针 | 判断 FIFO 是否有新数据 |

核心判断：

- `any_entry_valid = (wptr_sync_q != rptr_q)`
  任意 bit 不同就说明 FIFO 非空。

- `fifo_valid = wptr_sync_q ^ rptr_q`
  每个 slot 是否有效。

- `valid = rptr_advance`
  对下游输出 valid 的同时，读指针前进。

- `rx_pend = any_entry_valid & ~block_fifo_output_pwrdn`
  表示有待输出数据，且当前不是 powerdown block 阶段。

结果：

- 读端只在下游 ready 时推进。
- powerdown 阶段可以阻断输出，防止关电过程中继续放出不完整事务。

## 6. Powerdown drain 模板

### 6.1 `perseus_cb_async_tx_pwrdn.sv`

这个模块是很多通路的关电序列模板。

关键寄存器：

| 寄存器 | 含义 |
|---|---|
| `state_q` | powerdown FSM 当前状态 |
| `fifo_ptr_reset_req_q` | 本端发给对端的 FIFO 指针复位请求 |
| `qacceptn_q` | Q-channel accept 输出寄存器 |
| `qdeny_q` | Q-channel deny 输出寄存器 |
| `txlinkactivereq_q` | CHI link active 请求寄存器 |
| `txlinkactiveack_q` | 对端 link active ack 采样 |
| `rxlinkactivereq_q` | 对端 RX link active req 采样 |
| `rxlinkactiveack_q` | 本端 RX link active ack 寄存器 |

FSM 意义：

| 状态 | 行为 |
|---|---|
| `PWR_FSM_POR` | 复位后等待 powerdown Q-channel 处于运行态 |
| `PWR_FSM_RUN` | 正常运行；收到停电请求时检查 input 和 FIFO 是否空 |
| `PWR_FSM_DENY` | 如果不空，拒绝停电 |
| `PWR_FSM_DEACTIVATE` | CHI SYS 侧需要先让 linkactive 停止 |
| `PWR_FSM_RESET_REQ` | 发起 FIFO pointer reset |
| `PWR_FSM_RESET_ACK` | 等对端 ack，并确认对端同步过来的读指针归零 |
| `PWR_FSM_DONE` | reset 完成，准备接受停电 |
| `PWR_FSM_ACCEPT` | 拉低 `qacceptn`，表示可以停电 |

关键输出：

- `block_fifo_input_pwrdn = state_q != RUN`
  只要不在 RUN，就禁止新输入进入 FIFO。

- `fifo_reset_wptr = fifo_ptr_reset_req_q & fifo_ptr_reset_ack_sync_q`
  双方都同意 reset 时，写指针清零。

- `block_fifo_tx_qactive = fifo_ptr_reset_req_q | fifo_ptr_reset_ack_sync_q`
  reset 过程中不要把 FIFO 指针活动误认为业务活动。

为什么这么做：

- 低功耗不是简单停钟，必须先保证没有 flit 卡在 CDC FIFO 中。
- pointer reset 必须两端握手，否则一端清零、一端未清零会造成 FIFO 虚满或虚空。

结果：

- 每条异步通路都能用一致方式进入 powerdown。
- CHI link 额外支持 deactivate，保证协议侧也看到干净的 link 状态。

### 6.2 `perseus_cb_async_rx_pwrdn.sv`

关键寄存器：

| 寄存器 | 含义 |
|---|---|
| `fifo_ptr_reset_ack_q` | 读端看到 reset request 后返回 ack |

核心逻辑：

- 同步写端来的 `fifo_ptr_reset_req`。
- `fifo_reset_rptr` 直接来自同步后的 reset request。
- ack 会保持到所有同步过来的 `wptr` 都归零。
- `block_fifo_output_pwrdn` 在 reset request/ack 阶段置位，阻断读端继续输出。

结果：

- 读端指针复位和写端指针复位形成闭环。
- 写端只有看到 ack 且读指针归零，才认为 reset 完成。

## 7. CHI 通路

### 7.1 CHI 六类通道方向

异步模式下，方向如下：

| CHI 通道 | 写 FIFO 的 domain | 读 FIFO 的 domain | 作用 |
|---|---|---|---|
| TXREQ | CPU | SYS | CPU 发起 request |
| TXRSP | CPU | SYS | CPU 发出 response |
| TXDAT | CPU | SYS | CPU 发出 data |
| RXSNP | SYS | CPU | SYS 发 snoop 到 CPU |
| RXRSP | SYS | CPU | SYS 发 response 到 CPU |
| RXDAT | SYS | CPU | SYS 发 data 到 CPU |

`perseus_cb_cpu_chi.sv` 里 CPU->SYS 的 TXREQ/TXRSP/TXDAT 实例化为 `perseus_cb_chi_channel_async_tx`；SYS->CPU 的 RXSNP/RXRSP/RXDAT 实例化为 `perseus_cb_chi_channel_async_rx`。

`perseus_cb_sys_chi.sv` 正好相反：CPU->SYS 的 TXREQ/TXRSP/TXDAT 在 SYS 侧是 async rx；SYS->CPU 的 RXSNP/RXRSP/RXDAT 在 SYS 侧是 async tx。

### 7.2 CHI input adapter

CPU CHI 输入端 `perseus_cb_async_cpu_chi_in.sv` 的典型寄存器：

| 寄存器 | 含义 |
|---|---|
| `credit_count_q` | CPU-facing local credit 计数 |
| skid/hold 相关寄存器 | FIFO full 时暂存一个 flit |

它的行为：

- 如果有 local credit 且 FIFO 不满，接收 flit。
- 如果 FIFO 暂时满，用 skid 保存，避免丢 flit。
- `lcrdv` 返回给上游，表示本地可接收 credit。

SYS CHI 输入端 `perseus_cb_async_sys_chi_in.sv` 更复杂，因为 SYS 侧可能 double-pumped：

| 寄存器 | 含义 |
|---|---|
| `credit_count_q[1:0]` | 可用 credit 数 |
| `skid_count_q[1:0]` | skid FIFO 中已有多少 flit |
| `lcrdv_q` | registered local credit return |
| `skid_data_q` | 暂存无法立刻写 async FIFO 的 flit |

为什么这样做：

- CHI 使用 credit/flit valid 协议，不能只靠 ready/valid。
- FIFO full 和 link deactivate 期间不能丢协议 flit。
- double-pumped 模式一个周期可能处理两个 flit，需要更宽的 valid/credit 处理。

### 7.3 CHI channel async tx

`perseus_cb_chi_channel_async_tx.sv` 是 input adapter 加 async FIFO 加 drain 检测。

关键寄存器：

| 寄存器 | 含义 |
|---|---|
| `flitpend_q` | 记录输入侧是否还有 pending flit |
| `wptr_snapshot` | drain 开始时捕获写指针 |
| `wptr_drain` | drain 期间跟踪写指针变化 |
| `tx_disc_drained` | 表示 disconnect/drain 已完成 |

drain 思路：

1. 收到 `tx_drain_request`。
2. 捕获当前 `wptr`。
3. 等待 FIFO 变空，或写指针完成预期 drain。
4. 输出 `tx_disc_drained`。

结果：

- powerdown/link deactivate 前能确认本通道没有遗留 flit。
- CPU complex power FSM 可以把多个 CHI 通道 drain 结果组合起来做决策。

### 7.4 CHI channel async rx/out

`perseus_cb_chi_channel_async_rx.sv` 由 async FIFO 读端和 `perseus_cb_async_chi_out.sv` 组成。

`perseus_cb_async_chi_out.sv` 的关键寄存器：

| 寄存器 | 含义 |
|---|---|
| `flitv_q` | 输出 flit valid 寄存器 |
| `cdc_fifo_payload` | 从 async FIFO 读出的 payload 暂存 |
| `linkflit_q` | 输出 link flit 标记 |
| `lcrdv_q` | 返回给 FIFO/输入侧的 credit |
| `credit_count_q[3:0]` | 记录对端 link credit |

关键行为：

- `flitpend` 不只来自 FIFO pending，也可能来自 link deactivate。
- 如果 link 正在 deactivate，但还有 outstanding credit，需要发 link flit 处理协议收尾。
- `ready` 受 credit 控制，不是下游 ready 这么简单。

结果：

- FIFO 数据被转换回 CHI flitv/flitpend/linkflit/lcrdv 语义。
- link 关闭不会破坏 credit 计数。

### 7.5 `ASYNC_BRIDGE` 和 `DOUBLE_PUMPED`

`ASYNC_BRIDGE=1`：

- CPU/SYS 不同 clock/reset domain。
- 使用 async FIFO 和 CDC power handshake。

`ASYNC_BRIDGE=0`：

- 使用 `perseus_cb_sync_chi.sv` 直接同步连接。
- async FIFO 数据线会被 tie off。

`DOUBLE_PUMPED=1`：

- 某些 SYS-facing CHI 通道一周期可处理两个 flit。
- async tx/rx 的 valid/ready/payload 是 2-entry 形式。
- 需要仲裁寄存器和更严格 full 检查。

`REPLICATED_RXRSP=1`：

- RXRSP 有两个复制通道。
- 如果关闭，RXRSP1 相关信号 tie off。

## 8. AXI-stream 控制通路

### 8.1 数据方向

`perseus_cb_cpu_axistream.sv`：

- CPU->SYS 的 CS payload 通过 async tx 写入 FIFO。
- SYS->CPU 的 SC payload 通过 async rx 读出 FIFO。
- `perseus_cb_axistream_cpu_ctl.sv` 在 CPU 侧拦截和生成特定控制包。

`perseus_cb_sys_axistream.sv`：

- CPU->SYS 的 CS payload 通过 async rx 读出。
- SYS->CPU 的 SC payload 通过 async tx 写入。
- `perseus_cb_axistream_sys_ctl.sv` 在 SYS 侧处理 timer SRI、timer IRQ、system IRQ。

### 8.2 CPU AXI-stream 控制

`perseus_cb_axistream_cpu_ctl.sv` 的关键寄存器：

| 寄存器 | 含义 |
|---|---|
| `sc_pmureq_q` | 来自 SYS->CPU SC 包的 PMU snapshot request 状态 |
| `cpu_pmuack_q` | CPU PMU snapshot ack 采样 |
| `pmuack_arb_tvalid_q` | PMU ack 响应包待发送标记 |
| `sc_irq_q` | 从 SC IRQ 包写入的 CPU-facing IRQ 状态 |
| `sc_irqen_q` | IRQ enable/debug/MPMM/PDP 配置 |
| `cpu_irq_q` | CPU 原生 IRQ 输入的上一拍采样 |
| `irq_arb_tvalid_q` | CPU IRQ 变化需要发包 |
| `irq_arb_tdata_q` | 待发送 IRQ payload |
| `flush_buf_val`、`flush_buf` | core flush 响应缓冲 |
| `sri_rdresp_kill` | warm reset 时丢弃未完成系统寄存器读响应 |
| `idle_off_override_q` | warm reset 边沿期间对 AXI-stream off 状态做保护 |

重要行为：

- SYS 发来的 `IRQ` 包会更新 CPU-facing interrupt outputs，比如 `cb_nfiq_o`、`cb_nirq_o`。
- CPU 本地 IRQ 输入变化会被打包成 `IRQ` 包回 SYS。
- `PMUSNAPSHOT` 包被 CPU 侧消化，不一定继续向 CPU AXI-stream 下游转发。
- `SB_CORE_FLUSH` 可在 CPU 侧生成 flush response。
- `perseus_cb_axistream_slverr.sv` 会根据 low-power/reset 状态过滤或生成 slave error。

为什么这么做：

- AXI-stream 作为小包控制总线，能复用一个 CDC FIFO 传很多种控制信息。
- IRQ/PMU/flush 不需要为每类信号都建独立 CDC 通路。
- 控制包可以被本地消费、转换、响应，降低顶层信号数量。

结果：

- CPU 侧输出中断、debug enable、PMU request、MPMM/PDP 配置。
- CPU IRQ/PMU ack/core flush response 被重新仲裁进 CPU->SYS 包流。

### 8.3 SYS AXI-stream 控制

`perseus_cb_axistream_sys_ctl.sv` 的关键寄存器：

| 寄存器 | 含义 |
|---|---|
| `sri_req_q` | 正在组包的 system register interface 请求 |
| `sri_req_peid_q` | 当前 SRI 请求目标 PE/core |
| `sri_cs_1hot_transfer_q` | CS 方向 SRI 多拍传输位置 |
| `sri_sc_1hot_transfer_q` | SC 方向 SRI response 多拍传输位置 |
| `sri_resp_q` | timer/SRI response 缓存 |
| `sri_resp_wr_q` | 当前 response 是 read 还是 write response |
| `sri_resp_drop_inprog` | reset 期间正在丢弃 response |
| `sri_resp_pass_inprog` | 已决定放行的 response |
| `sc_irq_q` | SYS 侧接收的 IRQ 包状态 |
| `tm_irq_q` | timer IRQ 输入采样 |
| `irq_arb_tvalid_q` | timer IRQ 变化需要发包 |
| `irq_arb_tdata_q` | timer IRQ payload |
| `sc_skid_*` | SC 输入一拍 skid 缓冲 |

关键行为：

- CPU->SYS 的 `CB_SYSREG_R/W` 包会被拆成 timer/core SRI 请求。
- timer/SRI response 会被重新组成 SYS->CPU SC 包。
- timer IRQ 输入变化会被组成 `IRQ` 包发回 CPU。
- reset 状态下，某些 SRI response 会被 drop，避免 stale response 回到已 reset 的 core。

结果：

- AXI-stream 承载了 timer register access 和 IRQ 状态同步。
- SYS 侧 timer 不需要直接接 CPU 私有接口，而是挂在 bridge 的控制包协议上。

## 9. ATB trace 通路

### 9.1 CPU ATB 输入

`perseus_cb_cpu_atb.sv` 把 CPU ATB trace 写入 async FIFO。

关键模块：

- `perseus_cb_async_atb_in.sv`
- `perseus_cb_async_tx.sv`
- `perseus_cb_async_event_master.sv` 用于 `syncreq`
- `perseus_cb_async_tx_pwrdn.sv` 用于 powerdown

`perseus_cb_async_atb_in.sv` 的关键寄存器：

| 寄存器 | 含义 |
|---|---|
| `hold_pkt` | flush 完成但 FIFO full 时，保持要插入的 flush packet |
| `afvalid_q` | ATB flush valid 输出寄存器 |
| `flushack` | 对 SYS flush request 的确认 |
| `flushen` | 是否允许 flush 继续 |

ATB FIFO payload 最高位被用作“flush packet 标记”。普通 trace payload 是 `{0, atid, atbytes, atdata}`；flush 插入包是 `{1, ...}`。

为什么这么做：

- trace 数据和 flush 边界必须保持顺序。
- 把 flush marker 插入同一 FIFO，可保证 SYS 侧看到“之前的 trace 已经排空到这里”。

结果：

- `cb_atready` 表示 FIFO 可收 ATB trace。
- flush request 可以穿过 async boundary，并在 trace 顺序中定位。

### 9.2 SYS ATB 输出

`perseus_cb_sys_atb.sv` 从 async FIFO 读 trace 并输出到 SYS ATB。

`perseus_cb_async_atb_out.sv` 的关键寄存器：

| 寄存器 | 含义 |
|---|---|
| `cdc_fifo_payload` | 从 FIFO 读出的 ATB payload |
| `atb_rdata_vld` | payload 暂存 valid |
| `flushreq` | 发回 CPU 侧的 flush request |

关键行为：

- 如果 payload 最高位是 0，则输出 `atvalid/atdata/atbytes/atid`。
- 如果 payload 最高位是 1，则它是 flush marker，不作为 trace 输出。
- `afready = flush_vld | ~flushen_sync | block_interface_cg`，表示 flush 完成或 flush 被禁止时可以响应。

结果：

- SYS 侧得到有序 trace。
- ATB flush handshake 与 trace FIFO 顺序一致。

## 10. Event 和 timestamp

### 10.1 Event CDC

事件跨域不是用 FIFO，而是 request/ack 小状态机。

`perseus_cb_async_event_slave.sv` 负责把本地 event 变成异步 request。

关键寄存器：

| 寄存器 | 含义 |
|---|---|
| `event_slv_state` | `IDLE -> REQ -> ACK` |
| `event_async_req` | 发给对端的请求 |
| `pend_event` | 当前被 block/stall 时暂存 event |

`perseus_cb_async_event_master.sv` 负责在目标 domain 产生单拍 event pulse。

关键寄存器：

| 寄存器 | 含义 |
|---|---|
| `event_ack` | 对 request 的确认，同时用于边沿检测 |

行为：

- slave 看到 event，拉起 request。
- master 同步 request 后，在允许活动时产生单拍 `eventm`。
- master 返回 ack。
- slave 看到 ack 后撤 request，再等 ack 撤回回到 idle。

为什么这么做：

- event 是脉冲，不能直接打两级同步，否则窄脉冲可能丢。
- request/ack 能把脉冲变成 level handshake。

结果：

- CPU `cpu_evento` 可以变成 SYS `cb_evento`。
- SYS `sys_eventi` 和 timer WFE event 可以变成 CPU `cb_eventi`。
- core instruction retire 事件也用同一机制。

### 10.2 Timestamp CDC

timestamp 是宽数据，不能每一位直接同步后就认为一致。

`perseus_cb_async_ts_slave.sv` 在源 domain：

| 寄存器 | 含义 |
|---|---|
| `ts_slv_state` | `POR -> IDLE -> REQ -> PWRDN` |
| `ts_req` | 发给目标 domain 的请求 |
| `ts_payload` | 在请求期间保持稳定的宽数据 |

`perseus_cb_async_ts_master.sv` 在目标 domain：

| 寄存器 | 含义 |
|---|---|
| `ts_ack` | 已采样请求的确认 |
| `cdc_req_payload` | 采样后的 timestamp payload |
| `ts_ch` | 目标 domain 的单拍“timestamp changed” |

核心判断：

- master 用 `ts_req_sync ^ ts_ack` 检测新传输。
- 看到新传输后采样 payload，并把 ack 更新成 req 的值。

为什么这么做：

- 宽数据在握手期间保持稳定，目标 domain 只在 request 边沿采样一次。
- 吞吐量低，但 timestamp/event 不是高频数据流，可靠性优先。

结果：

- SYS 侧 counter 被送到 CPU 侧 `cb_tsvalueb`。
- 可选 `SPCNT` 也用同样机制送到 CPU。

## 11. Timer 和 SRI

`perseus_cb_sys_timers.sv` 为每个 core/thread 实例化 `perseus_cb_timer.sv`。

`perseus_cb_timer.sv` 是一个 timer register block。关键寄存器包括：

| 寄存器 | 作用 |
|---|---|
| `cp_cntfrq` | counter frequency |
| `cp_cntvoff` | virtual counter offset |
| `cp_cntp_cval`、`cp_cntp_cval_ns` | physical timer compare value |
| `cp_cntv_cval` | virtual timer compare value |
| `cp_cnthv_cval`、`cp_cnthvs_cval` | hypervisor virtual timer compare |
| `cp_cnthp_cval`、`cp_cnthps_cval` | hypervisor physical timer compare |
| `*_ctl_timer_en` | 对应 timer enable |
| `*_ctl_mask_intrpt` | 对应 interrupt mask |
| `msk_*_rs` | masked interrupt registered state |
| `timer_wfe_event` | timer 生成的 WFE wake event |
| `pwr_ctlr_*` | timer 参与 low-power 策略的控制寄存器 |

行为：

- AXI-stream SYS control 将 `CB_SYSREG_R/W` 拆成 SRI 请求。
- `perseus_cb_timer` 根据 `sraddr` 译码读写 timer register。
- compare value 与 `cntvalueb_rs` 比较，生成 timer interrupt。
- interrupt 是 active-low 输出，例如 `tm_ncntpsirq`。
- timer IRQ 再通过 AXI-stream SYS control 打包成 `IRQ` 包送回 CPU。

为什么这么做：

- timer register 访问复用 AXI-stream 控制通路。
- timer IRQ 也复用 AXI-stream 控制包同步回 CPU，避免为每个 IRQ 独立跨域。

结果：

- CPU 可以通过 bridge 访问 SYS domain timer register。
- timer 可唤醒 WFE，并参与低功耗策略。

## 12. Q-channel

### 12.1 `perseus_cb_qch_slave.sv`

关键寄存器：

| 寄存器 | 含义 |
|---|---|
| `qacceptn_q` | 当前是否接受运行状态，1 表示 running accepted |
| `qdeny_q` | 当前是否拒绝低功耗请求 |

关键逻辑：

- `qreq_edge = ~qreqn_i & qacceptn_q & ~qdeny_q`
  controller 拉低 `qreqn` 时，slave 检测到进入低功耗请求。

- 如果没有 `current_activity_i`，则拉低 `qacceptn`，接受进入低功耗。
- 如果有活动，则拉高 `qdeny`，拒绝本次请求。
- `block_activity_o = ~qacceptn_q`，进入 stopped 后阻止新活动。

为什么这么做：

- Q-channel 的语义就是“请求进入低功耗、设备接受或拒绝”。
- 当前有活动时拒绝，比强行停钟安全。

### 12.2 `perseus_cb_qch_aggregator.sv`

关键寄存器：

| 寄存器 | 含义 |
|---|---|
| `aggr_fsm` | 聚合器状态 |
| `ctl_qacceptn` | 返回给上级 controller 的 accept |
| `ctl_qdeny` | 返回给上级 controller 的 deny |
| `dev_qreqn` | 发给多个下游 device 的 qreqn |

FSM 意义：

| 状态 | 行为 |
|---|---|
| `Q_RUN` | 正常运行，等待上级低功耗请求 |
| `Q_REQUEST` | 向所有下游发低功耗请求 |
| `Q_STOPPED` | 所有下游接受，聚合器也接受上级 |
| `Q_BACKOFF` | 某个下游 deny，等待恢复 |
| `Q_EXIT` | 上级退出低功耗，等待下游全部回 RUN |
| `Q_DENIED` | 因本地 active 拒绝上级请求 |

为什么这么做：

- 一个上级 clock/power domain 往往覆盖多个下游通路。
- 只有所有下游都停了，才能向上级声明停了。

结果：

- CPU complex 和 SYS complex 可以把 CHI、AXI、ATB、timestamp、event 等多个 Q-channel 聚合成更粗粒度的电源组。

## 13. CPU complex 与 idle 控制

### 13.1 `perseus_cb_cpu_idle_ctl.sv`

这是 per-core idle FSM，处理 WFI/WFE、RUN_NOCHI、powerdown、thread reset、cache flush、snoop disconnect。

关键寄存器：

| 寄存器 | 含义 |
|---|---|
| `idle_fsm` | per-core idle 主状态机 |
| `cur_pstate` | 当前 CPU idle power state |
| `idle_paccept`、`idle_pdeny` | 对 SYS CPM idle request 的响应 |
| `idle_preq_dly` | request 延迟采样，用于握手稳定判断 |
| `cb_wfiack`、`cb_wfeack` | WFI/WFE acknowledge |
| `sticky_wfxwake` | WFX wakeup 粘滞标记 |
| `idle_wfireqn`、`idle_wfereq` | 输出给上层的 WFI/WFE request |
| `idle_pactive_run`、`idle_pactive_warmrst` | 当前 run/warm reset 活动指示 |
| `idle_dbgnopwrdwn` | debug no powerdown 控制 |
| `wfx_qstate` | WFI/WFE Q-channel 状态 |
| `cb_wfxqreqn_int` | 发给 CPU WFX clock/power 的 qreqn |
| `cpu_wfxqacceptn_q`、`cpu_wfxqdeny_q` | CPU WFX Q-channel response 采样 |
| `flushfsm_state` | flush power-state handshake |
| `cb_flcore_pstate`、`cpu_flcore_paccept_q` | flush core pstate 和 accept |

典型行为：

- RUN 中检测 WFI/WFE 请求。
- 若要进入 WFI/WFE clock-gated 或 retention，先让 bridge 相关通路进入合适状态。
- 若要断电，先做 cache flush 和 snoop disconnect，再 powerdown。
- 若 wake/reset/debug 发生，则退出 WFX 或进入 debug recovery。

为什么这么做：

- CPU 不能在 CHI/AXI/ATB 事务未收尾时直接进入深低功耗。
- WFI/WFE 是 core 层行为，但 bridge 必须保证外部互连状态一致。

结果：

- per-core idle state 被转成 complex 级别的电源请求。
- WFI/WFE 能和 CHI snoop disconnect、bridge powerdown、thread reset 协同。

### 13.2 `perseus_cb_cpu_cmpx.sv`

这是 CPU 侧 complex 聚合控制。

关键寄存器：

| 寄存器 | 含义 |
|---|---|
| `cmpx_fsm` | CPU complex 级低功耗 FSM |
| `idlepreq_q` | per-core idle request 采样 |
| `cdc_idlepstate_q` | 跨域/聚合后的 idle pstate |
| `rr_counter_q`、`preq_1hot_q` | 多 core request round-robin 仲裁 |
| `cmpx_paccept_q`、`cmpx_pdeny_q` | complex power request response |
| `run2off_q`、`run2emu_q`、`run2wfx_q` 等 | 记录从 RUN 进入不同目标状态的粘滞路径 |
| `clk_qreq`、`warm_clk_qreq` | 普通时钟组和 CHI warm clock 组 Q 请求 |
| `pwr_grp1_qreq` 到 `pwr_grp4_qreq` | 不同 power group 的 Q 请求 |
| `dbgrecov_fsm` | debug recovery 状态 |
| `flushfsm_state` | shared flush 控制 |

四个 power group：

| 组 | 覆盖模块 |
|---|---|
| group1 | AXI-stream CPU/SYS powerdown |
| group2 | timestamp/event powerdown |
| group3 | ATB CPU/SYS powerdown |
| group4 | CHI CPU/SYS powerdown |

普通 clock group：

- timestamp、event、ATB、AXI-stream。

warm clock group：

- CHI 相关 clock。

聚合规则：

- RUN 优先级最高。
- 然后 RUN_NOCHI、WFX/WFXRET、EMU、OFF 等。
- 只要任何 core 仍需要 RUN，complex 不能进入更深低功耗。

结果：

- per-core idle 状态被压缩成 complex 级一热状态。
- bridge 按组关闭，避免一次性关掉所有通路导致协议无法收尾。

## 14. SYS complex 和 CPM

### 14.1 `perseus_cb_sys_cmpx.sv`

SYS complex 侧负责聚合每个 core 的 `perseus_cb_sys_cpm`，并对外形成 complex pstate。

关键寄存器：

| 寄存器 | 含义 |
|---|---|
| `corepreq_q`、`corepstate_q` | per-core power request/pstate 采样 |
| `rr_counter_q`、`preq_1hot_q` | 多 core power request 仲裁 |
| `cmpx_fsm` | SYS complex FSM |
| `on2funcret_q` | 从 ON 到 functional retention 的路径记录 |
| `cmpx_paccept_q`、`cmpx_pdeny_q` | 对外 complex power response |
| `cpm_archcgen_q`、`cpm_archcmpxcgen_q` | architecture clock gate 控制 |
| `vpu_fsm`、`sys_cpu_vpu_qreq` | VPU/NEON retention Q-channel 控制 |
| `dbgrecov_fsm` | debug recovery |
| `sys_cpu_discacheinvld_q` | debug recovery/cache invalidate 相关粘滞输出 |
| `cmpx_blankack` | reset blanking acknowledge |

SYS complex state 聚合优先级：

```text
DBGRECOV > ON > FUNCRET > FULLRET > EMUOFF > OFF
```

为什么这个优先级：

- 任意 core 在 debug recovery，整个 complex 必须暴露 debug recovery。
- 任意 core ON，complex 不能声明 retention/off。
- 只有所有 core 都满足更低状态，complex 才能进入更低状态。

### 14.2 `perseus_cb_sys_cpm.sv`

这是 per-core SYS-side core power manager，文件很大，但可以按几组寄存器读。

关键寄存器：

| 寄存器/状态 | 含义 |
|---|---|
| `cpm_fsm` | core power manager 主 FSM |
| `cpm_paccept`、`cpm_pdeny` | 对 P-channel request 的 response |
| `cpm_tstate_q` | thread state 采样 |
| `idle_preq`、`idle_pstate` | 发给 CPU idle ctl 的目标 idle 状态 |
| `idle_paccept_dly`、`idle_pdeny_dly` | CPU idle response 延迟采样 |
| `idle_cur_pstate` | 当前 CPU idle 状态 |
| `warmrst_fsm` | warm reset sequence |
| `warm_reset_counter` | warm reset 保持计数 |
| `vpu_fsm` | NEON/VPU Q-channel 状态 |
| `cb_coreonreq` | 请求 core 上电 |
| `idle_reset_req` | 对 CPU idle 侧发 reset 请求 |
| `sys_cpu_discacheinvld` | cache invalidate/debug recovery 信号 |
| `static_config_fsm` | static configuration 入口/完成 |

核心行为：

- 收到 SYS P-channel request 后，先判断是否合法。
- 如果请求从 ON 到 retention/off，需要先让 CPU idle 侧进入相应状态。
- 如果需要 warm reset，触发 warm reset FSM 和 reset counter。
- 如果进入 functional retention，需要先 block NEON/VPU。
- 如果 debug recovery，强制进入 debug recovery 路径并发 idle reset。

为什么这么做：

- SYS 侧看到的是 core power request，但真正执行动作需要 CPU idle、reset、timer、VPU、AXI-stream 多模块协同。
- CPM 作为 per-core manager，把这些跨模块动作串成一个可验证的 FSM。

结果：

- `cb_corepaccept/cb_corepdeny` 对外响应 power request。
- `sys_cpu_idle_pstate` 驱动 CPU idle ctl。
- `cpm_tmresetreq` 驱动 timer reset。
- `cpm_block_event` 在 retention/off 期间阻挡事件误唤醒。

## 15. Reset 和 clock

### 15.1 `perseus_cb_reset_cntr.sv`

关键寄存器：

| 寄存器 | 含义 |
|---|---|
| `reset_cntr` | reset 延迟计数器 |
| `blankreq_q` | reset blanking request 延迟 |
| `nreset_sync` | 同步后的 reset release |
| `clk_off` | reset 期间 clock off 指示 |
| `reset_sync_done` | reset 同步完成 |

作用：

- reset 解除不是立刻放开，而是通过计数器保证 reset/blank/clock-off 时序。
- 为 CRG 生成“reset 已稳定”的握手。

### 15.2 `perseus_cb_crg.sv`

这个模块组合 warm reset、debug reset、blank request、reset counter。

关键寄存器：

| 寄存器 | 含义 |
|---|---|
| `archcgen_q` | architecture clock gate enable |
| reset sync done 相关寄存器 | 跟踪 warm/debug reset 完成 |

结果：

- 输出 core reset、clock off、reset sync done。
- CPU/SYS CRG 再分别把 reset 信号跨两侧同步。

### 15.3 `perseus_cb_thread_reset_ctl.sv`

关键 FSM：

```text
THREAD_RST_COMPLETE
THREAD_RST_DEASSERT
TIMER_RST_ASSERT
TIMER_RST_DEASSERT
THREAD_RST_ASSERT
THREAD_SAMPLE_CONFIG
```

关键寄存器：

| 寄存器 | 含义 |
|---|---|
| `thread_reset_fsm` | thread reset sequence |
| `reset_cntr` | thread/timer reset 之间的等待计数 |

结果：

- thread reset 和 timer reset 有固定顺序。
- reset 后可重新 sample thread 配置。

## 16. 为什么这个 bridge 这样设计

### 16.1 用 CPU/SYS 双半边

好处：

- 时钟域、电源域边界清楚。
- CPU 相关低功耗策略留在 CPU 半边，SYS/timer/peripheral 策略留在 SYS 半边。
- 顶层连线虽然多，但职责分离明确。

结果：

- 可以配置 async 或 sync bridge。
- 可以配置 CHI 数量、double pumped、RXRSP replication、core/thread 数。

### 16.2 用统一 async FIFO

好处：

- CHI、AXI-stream、ATB 都复用相同 CDC 骨架。
- pointer reset、qactive、powerdown block 逻辑统一。
- FIFO 深度可以按同步级数参数化。

结果：

- 更容易验证 CDC 和 powerdown。
- 新通道只需换 payload width 和 adapter。

### 16.3 用 Q-channel 管低功耗

好处：

- 低功耗请求可以被 accept 或 deny，不会强行停掉有活动的通路。
- 多设备通过 aggregator 聚合，满足所有下游都 idle 才上报 idle。

结果：

- clock/power gating 与协议活动一致。
- WFI/WFE、retention、off、debug recovery 能共享同一套握手机制。

### 16.4 用控制包承载 IRQ/SRI/PMU

好处：

- 避免为每类控制信号独立做 CDC。
- 控制包可仲裁、可过滤、可生成错误响应。
- timer register 访问和 IRQ 同走 AXI-stream，协议收敛。

结果：

- CPU/SYS 之间的控制面集中在 AXI-stream。
- reset/low-power 状态下可本地 drop 或 slverr，避免 stale response。

### 16.5 宽数据用握手，脉冲用 request/ack

好处：

- timestamp 宽 payload 不直接多 bit 同步，避免数据撕裂。
- event 脉冲不会因为太窄而丢失。

结果：

- 事件和 timestamp 可靠跨域，但吞吐较低。
- 适合低频控制/状态同步。

## 17. 关键寄存器速查表

| 模块 | 寄存器 | 你应该问的问题 |
|---|---|---|
| `async_tx` | `wptr_q` | 当前哪些 FIFO slot 被写端认为写过？ |
| `async_tx` | `wptr_1hot_q` | 下一次写哪个 slot？ |
| `async_tx` | `fifo_q` | payload 真正存在哪里？ |
| `async_tx` | `rptr_sync_q` | 写端看到的读端进度是多少？ |
| `async_rx` | `rptr_q` | 当前哪些 slot 被读端认为读过？ |
| `async_rx` | `rptr_1hot_q` | 下一次读哪个 slot？ |
| `async_rx` | `wptr_sync_q` | 读端看到的写端进度是多少？ |
| `async_tx_pwrdn` | `state_q` | 当前是在运行、drain、reset pointer 还是 accept powerdown？ |
| `async_tx_pwrdn` | `fifo_ptr_reset_req_q` | 本端是否正在要求对端一起清 FIFO 指针？ |
| `async_rx_pwrdn` | `fifo_ptr_reset_ack_q` | 读端是否已经进入 pointer reset 响应阶段？ |
| `chi_channel_async_tx` | `wptr_snapshot` | drain 开始时 FIFO 写指针在哪里？ |
| `chi_channel_async_tx` | `tx_disc_drained` | 本通道是否已 drain 完成？ |
| `async_chi_out` | `credit_count_q` | 对端 CHI credit 还有多少？ |
| `async_chi_out` | `flitv_q` | 是否正在输出一个 flit？ |
| `axistream_cpu_ctl` | `sc_irq_q` | SYS 发来的 IRQ 状态是什么？ |
| `axistream_cpu_ctl` | `cpu_irq_q` | CPU IRQ 输入相比上一拍是否变化？ |
| `axistream_sys_ctl` | `sri_req_q` | 当前 SRI 请求是否完整、目标是谁？ |
| `axistream_sys_ctl` | `sri_sc_1hot_transfer_q` | SRI response 当前发到第几拍？ |
| `async_atb_in` | `hold_pkt` | flush marker 是否因 FIFO full 被暂存？ |
| `async_atb_out` | `atb_rdata_vld` | 当前是否有 ATB payload 待输出？ |
| `event_slave` | `event_slv_state` | event request/ack 到哪一步？ |
| `event_slave` | `pend_event` | 被 block/stall 的 event 是否被记住？ |
| `ts_slave` | `ts_payload` | 宽 timestamp 是否已锁存并保持稳定？ |
| `ts_master` | `cdc_req_payload` | 目标 domain 采样到的 timestamp 是什么？ |
| `qch_slave` | `qacceptn_q` | 设备现在是 running accepted 还是 stopped accepted？ |
| `qch_slave` | `qdeny_q` | 当前低功耗请求是否被拒绝？ |
| `cpu_idle_ctl` | `idle_fsm` | core idle 主流程到了哪里？ |
| `cpu_idle_ctl` | `wfx_qstate` | WFI/WFE Q-channel 到了哪里？ |
| `cpu_cmpx` | `cmpx_fsm` | CPU complex 正在进入/退出哪种低功耗状态？ |
| `sys_cpm` | `cpm_fsm` | SYS per-core power manager 正在执行哪个电源过渡？ |
| `sys_cmpx` | `cmpx_fsm` | SYS complex 聚合状态是什么？ |
| `timer` | `*_cval` | timer compare value 是多少？ |
| `timer` | `*_ctl_timer_en` | 对应 timer 是否启用？ |
| `timer` | `*_ctl_mask_intrpt` | 对应 timer interrupt 是否被 mask？ |

## 18. 手工跟踪一个事务

### 18.1 CPU 发一个 CHI TXREQ 到 SYS

1. CPU 产生 `cpu_txreqflitv` 和 `cpu_txreqflit`。
2. `perseus_cb_async_cpu_chi_in` 检查 credit 和 FIFO full。
3. 如果可收，生成 async FIFO `valid/payload`。
4. `perseus_cb_async_tx` 写入 `fifo_q`，推进 `wptr_q/wptr_1hot_q`。
5. SYS 侧 `perseus_cb_async_rx` 同步到 `wptr` 后看到 entry valid。
6. SYS 侧 `perseus_cb_async_chi_out` 在 credit 允许时输出 `cb_txreqflitv/flit`。
7. SYS CHI 接口返回 `lcrdv`，credit 逐步回补。

最终结果：CPU domain 的 request flit 被安全送到 SYS CHI 接口，且两侧时钟无须同频同相。

### 18.2 SYS 访问 timer register

1. CPU 或上游通过 AXI-stream 发 `CB_SYSREG_R/W` 包。
2. SYS 侧 `axistream_sys_ctl` 识别 packet id。
3. 多拍 `tdata` 被组装进 `sri_req_q.sraddr/srwdata/srwrite`。
4. `axis_tm_srireq_o` 发给 `sys_timers`。
5. `perseus_cb_timer` 译码 `sraddr`，读/写对应 timer register。
6. response 进入 `sri_resp_q`。
7. SYS 侧把 response 重新组成 SC 包发回 CPU。

最终结果：timer register 被访问，读数据通过 AXI-stream 回到 CPU 侧。

### 18.3 bridge 进入某个通路 powerdown

1. 上级 Q-channel 拉低 `qreqn`。
2. power control 检查 `in_qactive/tx_qactive/rx_qactive/out_qactive`。
3. 如果仍有活动，`qdeny` 拉高。
4. 如果没有活动，`async_tx_pwrdn` 阻止新输入。
5. CHI 通路可能先 link deactivate。
6. 写端发 `fifo_ptr_reset_req`。
7. 读端 `async_rx_pwrdn` 同步 request，清读指针并返回 ack。
8. 写端看到 ack 和同步指针归零，清写指针。
9. FSM 到 `ACCEPT`，`qacceptn` 拉低。

最终结果：通路没有 pending 数据，FIFO pointer 两端一致，clock/power 可以安全关闭。

## 19. 常见误读

- 误读 1：看到 `TXREQ` 就以为总是“当前模块发送”。
  正确：TX/RX 是 CHI 端口视角。SYS 侧读 `TXREQ`，CPU 侧写 `TXREQ`。

- 误读 2：以为 `qactive=0` 就一定能停电。
  正确：还要看 Q-channel FSM、FIFO pointer reset、linkactive 是否 stop。

- 误读 3：把 AXI-stream 当高带宽数据通路。
  正确：这里主要是控制包流，承载 IRQ、PMU、SRI、flush、debug/APB 类访问。

- 误读 4：把 timestamp payload 每一位当同步器输出。
  正确：payload 是握手期间保持稳定，然后目标 domain 单次采样。

- 误读 5：忽略 low-power 下的 drop/slverr。
  正确：AXI-stream control 会根据 off/retention/reset 状态决定 pass、drop 或 slverr。

## 20. 学习检查题

1. 为什么 `fifo_valid = wptr ^ rptr` 可以表示每个 FIFO entry 是否有效？
2. `async_tx_pwrdn` 为什么要等 `fifo_ptr_reset_ack_sync_q` 和 `tx_rptr_sync_all_zero`？
3. CHI SYS 侧停 clock 前为什么需要 `linkdeactivation_req`？
4. `event_slave` 中 `pend_event` 解决了什么问题？
5. AXI-stream SYS control 为什么要有 `sri_resp_drop_inprog`？
6. ATB flush marker 为什么要进入同一个 trace FIFO？
7. CPU complex 为什么把 power group 分成 1/2/3/4，而不是一次性全关？
8. SYS complex 聚合为什么 `ON` 优先于 `FUNCRET/FULLRET/OFF`？

如果这些问题能回答清楚，这个项目的主要结构就已经掌握了。
