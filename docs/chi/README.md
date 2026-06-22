# CHI 专题学习入口

这个目录把 Perseus CPU Bridge 中和 CHI 异步桥最相关的学习内容集中到一起。原来的 `docs/modules/` 顺序仍然保留；这里是 CHI 专题视角，方便后续重点学习 CHI data path、CDC、credit、linkactive 和 low-power。

## 推荐阅读顺序

1. [CHI 01 - perseus_cb_cpu_chi / perseus_cb_sys_chi](./01_perseus_cb_cpu_chi_and_sys_chi.md)

   先建立完整 CHI bridge 的全局图：CPU half、SYS half、TXREQ/TXRSP/TXDAT、RXSNP/RXRSP/RXDAT、linkactive、Q-channel、FIFO pointer reset 和 drain。

2. [CHI 02 - perseus_cb_chi_channel_async_tx / rx](./02_perseus_cb_chi_channel_async.md)

   再看单条 CHI channel 如何把 `flitpend/flitv/flit/lcrdv/spec_lcrdv/linkflit` 转换成 async FIFO 的 write/read 语义。

3. [CHI 06 - async CHI input/output adapters](./06_perseus_cb_async_chi_adapters.md)

   深入看 `async_cpu_chi_in`、`async_sys_chi_in`、`async_chi_out` 三个 adapter，理解 credit、skid、linkflit 和 double-pumped lane-valid 的具体实现。

4. [CHI 07 - perseus_cb_skid_fifo](./07_perseus_cb_skid_fifo.md)

   深入 SYS CHI 输入侧本地 skid buffer，重点理解 `spec_push/push/pop/fifo_empty/fifo_full` 如何服务 `flitpend/flitv` 和 async FIFO backpressure。

5. [CHI 04 - perseus_cb_async_tx / async_rx foundation](./04_perseus_cb_async_tx_rx_foundation.md)

   回到底层 CDC FIFO：写指针、读指针、payload 存储、full/empty、spec credit 和 pointer sync。

6. [CHI 08 - perseus_cb_chi TXREQ path](./08_perseus_cb_chi_txreq_path.md)

   沿 `TXREQ CPU -> SYS` 真实路径走读，把 CPU input adapter、async FIFO、SYS output adapter、`lcrdv` credit 和 `wptr/rptr` 串起来。

7. [CHI 09 - perseus_cb_chi TXDAT path](./09_perseus_cb_chi_txdat_path.md)

   沿 `TXDAT CPU -> SYS` 真实路径走读，重点看宽 data payload、SYS 侧 double-pumped 输出、两个 output lane 的 credit 和 read pointer 推进。

8. [CHI 10 - perseus_cb_chi RXSNP path](./10_perseus_cb_chi_rxsnp_path.md)

   沿 `RXSNP SYS -> CPU` 真实路径走读，把 SYS input adapter、`perseus_cb_skid_fifo`、async FIFO 和 CPU output adapter 串起来。

9. [CHI 05 - perseus_cb_async_tx_pwrdn / async_rx_pwrdn foundation](./05_perseus_cb_async_pwrdn_foundation.md)

   看 CHI powerdown 前为什么必须 drain FIFO，以及 pointer reset request/ack 如何保证两边指针安全。

10. [CHI 03 - async_cpu_pwrctl / async_sys_pwrctl / sync_chi_pwrctl](./03_perseus_cb_chi_pwrctl.md)

   最后看上层 power controller：如何聚合 channel qactive、clock Q-channel、CPU/SYS powerdown Q-channel、linkactive deactivate、`txsactive` 和 SYS coherency handshake。

## CHI 核心 RTL 文件

核心 wrapper：

- [verilog/perseus_cb_cpu_chi.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_cpu_chi.sv:22)
- [verilog/perseus_cb_sys_chi.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sys_chi.sv:22)

单 channel async wrapper：

- [verilog/perseus_cb_chi_channel_async_tx.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_tx.sv:22)
- [verilog/perseus_cb_chi_channel_async_rx.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_channel_async_rx.sv:22)
- [verilog/perseus_cb_async_cpu_chi_in.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_chi_in.sv:22)
- [verilog/perseus_cb_async_sys_chi_in.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_chi_in.sv:22)
- [verilog/perseus_cb_async_chi_out.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_chi_out.sv:22)
- [verilog/perseus_cb_skid_fifo.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_skid_fifo.sv:23)

CDC / low-power foundation：

- [verilog/perseus_cb_async_tx.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx.sv:22)
- [verilog/perseus_cb_async_rx.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx.sv:22)
- [verilog/perseus_cb_async_tx_pwrdn.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_tx_pwrdn.sv:22)
- [verilog/perseus_cb_async_rx_pwrdn.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_rx_pwrdn.sv:22)

Power controller：

- [verilog/perseus_cb_async_cpu_pwrctl.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_cpu_pwrctl.sv:23)
- [verilog/perseus_cb_async_sys_pwrctl.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_async_sys_pwrctl.sv:24)
- [verilog/perseus_cb_sync_chi_pwrctl.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_sync_chi_pwrctl.sv:22)

CHI package / parameters：

- [verilog/perseus_cb_chi_pkg.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_chi_pkg.sv:26)
- [verilog/perseus_cb_params.sv](/Users/zhengsw/workspace/perseus_cpu_bridge/verilog/perseus_cb_params.sv:190)

## 学习主线

CHI 部分建议按四条线理解。

第一条是数据方向：

```text
CPU -> SYS:
  TXREQ / TXRSP / TXDAT
  CPU wrapper async_tx write side
  SYS wrapper async_rx read side

SYS -> CPU:
  RXSNP / RXRSP / RXDAT
  SYS wrapper async_tx write side
  CPU wrapper async_rx read side
```

第二条是 credit：

```text
flitpend/flitv/flit
    |
    v
async FIFO valid/payload
    |
    v
lcrdv/spec_lcrdv returned to upstream CHI endpoint
```

第三条是 CDC：

```text
write domain:
  fifo_data + wptr

read domain:
  synchronized wptr
  fifo_data mux
  rptr returned to write domain
```

第四条是低功耗：

```text
channel qactive
  -> pwrctl aggregation
  -> async_tx/rx_pwrdn drain and pointer reset
  -> CHI powerdown qacceptn/qdeny/qactive
  -> CPU CMPX group4 / SYS sclk Q-channel decision
```

## 边界提醒

这些文件属于 CHI 专题的直接核心：

- `perseus_cb_cpu_chi.sv`
- `perseus_cb_sys_chi.sv`
- `perseus_cb_chi_channel_async_tx.sv`
- `perseus_cb_chi_channel_async_rx.sv`
- `perseus_cb_async_cpu_pwrctl.sv`
- `perseus_cb_async_sys_pwrctl.sv`

这些文件不是 CHI 专属，但 CHI 必须依赖它们：

- `perseus_cb_async_tx.sv`
- `perseus_cb_async_rx.sv`
- `perseus_cb_async_tx_pwrdn.sv`
- `perseus_cb_async_rx_pwrdn.sv`
- `perseus_cb_qch_aggregator.sv`
- `perseus_cb_cpu_cmpx.sv`

所以后续重点学习 CHI 时，主线应该以 `cpu_chi/sys_chi` 为中心，必要时下钻到 async FIFO、powerdown、Q-channel 和 CPU CMPX group4。
