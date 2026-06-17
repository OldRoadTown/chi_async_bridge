//-----------------------------------------------------------------------------
// The confidential and proprietary information contained in this file may
// only be used by a person authorised under and to the extent permitted
// by a subsisting licensing agreement from Arm Limited or its affiliates.
//
//            (C) COPYRIGHT 2018-2022 Arm Limited or its affiliates.
//                ALL RIGHTS RESERVED
//
// This entire notice must be reproduced on all copies of this file
// and copies of this file may only be made by a person if such person is
// permitted to do so under the terms of a subsisting license agreement
// from Arm Limited or its affiliates.
//
//            Release Information : PERSEUS-MP128-r0p3-00rel0
//
//-----------------------------------------------------------------------------
// SystemVerilog-2012 (IEEE Std 1800-2012)
//-----------------------------------------------------------------------------

`include "perseus_cb_params.sv"

module perseus_cb_cpu_chi
  import perseus_cb_pkg::*;
  import perseus_cb_chi_pkg::*;
  `PERSEUS_CB_CPU_CHI_PARAM_DECL
  (
  input  wire logic clk,
  input  wire logic reset_n,

  input  wire logic dftcgen,
  input  wire logic force_rcg_enable,
  input  wire logic cb_mbistreq,

  input  wire logic   chi_cpu_powerdown_qreqn,
  output      logic   chi_cpu_powerdown_qacceptn,
  output      logic   chi_cpu_powerdown_qdeny,
  output      logic   chi_cpu_powerdown_qactive,

  input  wire logic   chi_sys_powerdown_qreqn,
  output      logic   chi_sys_powerdown_qacceptn,
  output      logic   chi_sys_powerdown_qdeny,
  output      logic   chi_sys_powerdown_qactive,

  input  wire logic   chi_clk_qreqn,
  output      logic   chi_clk_qacceptn,
  output      logic   chi_clk_qdeny,
  output      logic   chi_clk_qactive,

  output      logic   chi_linkactive_stop,
  input  wire logic   idle_linkdeactivation_req,

  output      logic   cpu_sys_chi_powerdown_qreqn,
  input  wire logic   sys_cpu_chi_powerdown_qacceptn,
  input  wire logic   sys_cpu_chi_powerdown_qdeny,

  input  wire logic   sys_cpu_chi_fifo_ptr_reset_req,
  output      logic   cpu_sys_chi_fifo_ptr_reset_ack,

  output      logic   cpu_sys_chi_fifo_ptr_reset_req,
  input  wire logic   sys_cpu_chi_fifo_ptr_reset_ack,

  output      logic   cpu_sys_chi_clk_qactive,
  input  wire logic   sys_cpu_chi_powerdown_qactive,

  output      logic   cpu_sys_chi_txsactive,

  input  wire logic   idle_sysclk_req,


  input  wire logic                               cpu_txreqflitpend,
  input  wire logic                               cpu_txreqflitv,
  input  wire logic [TXREQ_CPU_FLIT_WIDTH-1:0]    cpu_txreqflit,
  output      logic                               cb_txreqlcrdv,

  input  wire logic                               cpu_txrspflitpend,
  input  wire logic                               cpu_txrspflitv,
  input  wire logic [TXRSP_CPU_FLIT_WIDTH-1:0]    cpu_txrspflit,
  output      logic                               cb_txrsplcrdv,

  input  wire logic                               cpu_txdatflitpend,
  input  wire logic                               cpu_txdatflitv,
  input  wire logic [TXDAT_CPU_FLIT_WIDTH-1:0]    cpu_txdatflit,
  output      logic                               cb_txdatlcrdv,

  input  wire logic                               cpu_rxsnplcrdv,
  output      logic                               cb_rxsnpflitpend,
  output      logic                               cb_rxsnpflitv,
  output      logic [RXSNP_CPU_FLIT_WIDTH-1:0]    cb_rxsnpflit,

  input  wire logic                               cpu_rxrsp0lcrdv,
  output      logic                               cb_rxrsp0flitpend,
  output      logic                               cb_rxrsp0flitv,
  output      logic [RXRSP_CPU_FLIT_WIDTH-1:0]    cb_rxrsp0flit,

  input  wire logic                               cpu_rxrsp1lcrdv,
  output      logic                               cb_rxrsp1flitpend,
  output      logic                               cb_rxrsp1flitv,
  output      logic [RXRSP_CPU_FLIT_WIDTH-1:0]    cb_rxrsp1flit,

  input  wire logic                               cpu_rxdatlcrdv,
  output      logic                               cb_rxdatflitpend,
  output      logic                               cb_rxdatflitv,
  output      logic [RXDAT_CPU_FLIT_WIDTH-1:0]    cb_rxdatflit,

  input  wire logic                               cpu_txsactive,

  input  wire logic                               idle_syscoh_handshake,

  output      logic [TXREQ_FIFO_DEPTH-1:0]                         cpu_sys_chi_txreq_wptr,
  output      logic [TXREQ_FIFO_DEPTH*TXREQ_INT_FLIT_WIDTH-1:0]    cpu_sys_chi_txreq_fifo_data,
  input  wire logic [TXREQ_FIFO_DEPTH-1:0]                         sys_cpu_chi_txreq_rptr,

  output      logic [TXRSP_FIFO_DEPTH-1:0]                         cpu_sys_chi_txrsp_wptr,
  output      logic [TXRSP_FIFO_DEPTH*TXRSP_INT_FLIT_WIDTH-1:0]    cpu_sys_chi_txrsp_fifo_data,
  input  wire logic [TXRSP_FIFO_DEPTH-1:0]                         sys_cpu_chi_txrsp_rptr,

  output      logic [TXDAT_FIFO_DEPTH-1:0]                         cpu_sys_chi_txdat_wptr,
  output      logic [TXDAT_FIFO_DEPTH*TXDAT_INT_FLIT_WIDTH-1:0]    cpu_sys_chi_txdat_fifo_data,
  input  wire logic [TXDAT_FIFO_DEPTH-1:0]                         sys_cpu_chi_txdat_rptr,

  input  wire logic [RXSNP_FIFO_DEPTH-1:0]                         sys_cpu_chi_rxsnp_wptr,
  input  wire logic [RXSNP_FIFO_DEPTH*RXSNP_INT_FLIT_WIDTH-1:0]    sys_cpu_chi_rxsnp_fifo_data,
  output      logic [RXSNP_FIFO_DEPTH-1:0]                         cpu_sys_chi_rxsnp_rptr,

  input  wire logic [RXRSP_FIFO_DEPTH-1:0]                         sys_cpu_chi_rxrsp0_wptr,
  input  wire logic [RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0]    sys_cpu_chi_rxrsp0_fifo_data,
  output      logic [RXRSP_FIFO_DEPTH-1:0]                         cpu_sys_chi_rxrsp0_rptr,

  input  wire logic [RXRSP_FIFO_DEPTH-1:0]                         sys_cpu_chi_rxrsp1_wptr,
  input  wire logic [RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0]    sys_cpu_chi_rxrsp1_fifo_data,
  output      logic [RXRSP_FIFO_DEPTH-1:0]                         cpu_sys_chi_rxrsp1_rptr,

  input  wire logic [RXDAT_FIFO_DEPTH-1:0]                         sys_cpu_chi_rxdat_wptr,
  input  wire logic [RXDAT_FIFO_DEPTH*RXDAT_INT_FLIT_WIDTH-1:0]    sys_cpu_chi_rxdat_fifo_data,
  output      logic [RXDAT_FIFO_DEPTH-1:0]                         cpu_sys_chi_rxdat_rptr,


  input  wire logic                               tx_drain_request,
  output      logic                               tx_drain_ready,

  output      logic                               cpu_sys_chi_txreqflitpend,
  output      logic                               cpu_sys_chi_txreqlinkflit,
  output      logic                               cpu_sys_chi_txreqflitv,
  output      logic [TXREQ_CPU_FLIT_WIDTH-1:0]    cpu_sys_chi_txreqflit,
  input  wire logic                                sys_cpu_chi_txreqlcrdv,

  output      logic                               cpu_sys_chi_txrspflitpend,
  output      logic                               cpu_sys_chi_txrsplinkflit,
  output      logic                               cpu_sys_chi_txrspflitv,
  output      logic [TXRSP_CPU_FLIT_WIDTH-1:0]    cpu_sys_chi_txrspflit,
  input  wire logic                               sys_cpu_chi_txrsplcrdv,

  output      logic                               cpu_sys_chi_txdatflitpend,
  output      logic                               cpu_sys_chi_txdatlinkflit,
  output      logic                               cpu_sys_chi_txdatflitv,
  output      logic [TXDAT_CPU_FLIT_WIDTH-1:0]    cpu_sys_chi_txdatflit,
  input  wire logic                               sys_cpu_chi_txdatlcrdv,

  input  wire logic                               sys_cpu_chi_rxsnpflitpend,
  input  wire logic                               sys_cpu_chi_rxsnplinkflit,
  input  wire logic                               sys_cpu_chi_rxsnpflitv,
  input  wire logic [RXSNP_CPU_FLIT_WIDTH-1:0]    sys_cpu_chi_rxsnpflit,
  output      logic                               cpu_sys_chi_rxsnplcrdv,
  output      logic                               cpu_sys_chi_rxsnpspeclcrdv,

  input  wire logic                               sys_cpu_chi_rxrsp0flitpend,
  input  wire logic                               sys_cpu_chi_rxrsp0linkflit,
  input  wire logic                               sys_cpu_chi_rxrsp0flitv,
  input  wire logic [RXRSP_CPU_FLIT_WIDTH-1:0]    sys_cpu_chi_rxrsp0flit,
  output      logic                               cpu_sys_chi_rxrsp0lcrdv,
  output      logic                               cpu_sys_chi_rxrsp0speclcrdv,

  input  wire logic                               sys_cpu_chi_rxrsp1flitpend,
  input  wire logic                               sys_cpu_chi_rxrsp1linkflit,
  input  wire logic                               sys_cpu_chi_rxrsp1flitv,
  input  wire logic [RXRSP_CPU_FLIT_WIDTH-1:0]    sys_cpu_chi_rxrsp1flit,
  output      logic                               cpu_sys_chi_rxrsp1lcrdv,
  output      logic                               cpu_sys_chi_rxrsp1speclcrdv,

  input  wire logic                               sys_cpu_chi_rxdatflitpend,
  input  wire logic                               sys_cpu_chi_rxdatlinkflit,
  input  wire logic                               sys_cpu_chi_rxdatflitv,
  input  wire logic [RXDAT_CPU_FLIT_WIDTH-1:0]    sys_cpu_chi_rxdatflit,
  output      logic                               cpu_sys_chi_rxdatlcrdv,
  output      logic                               cpu_sys_chi_rxdatspeclcrdv,

  output      logic                               cpu_sys_chi_txlinkactivereq,
  output      logic                               cpu_sys_chi_rxlinkactiveack,
  input  wire logic                               sys_cpu_chi_rxlinkactivereq,
  input  wire logic                               sys_cpu_chi_txlinkactiveack
);

  logic   block_fifo_input_pwrdn;
  logic   block_fifo_output_pwrdn;
  logic   block_fifo_rx_qactive;
  logic   block_fifo_tx_qactive;
  logic   block_interface_cg;
  logic   cb_rxdatflitv_int;
  logic   cb_rxrsp0flitv_int;
  logic   cb_rxrsp1flitv_int;
  logic   cb_rxsnpflitv_int;
  logic   cb_txdatlcrdv_int;
  logic   cb_txdatspeclcrdv_int;
  logic   cb_txdatspeclcrdv_unused;
  logic   cb_txreqlcrdv_int;
  logic   cb_txreqspeclcrdv_int;
  logic   cb_txreqspeclcrdv_unused;
  logic   cb_txrsplcrdv_int;
  logic   cb_txrspspeclcrdv_int;
  logic   cb_txrspspeclcrdv_unused;
  logic   clk_chi_wptr;
  logic   dummy_rxdat_linkflit;
  logic   dummy_rxrsp0_linkflit;
  logic   dummy_rxrsp1_linkflit;
  logic   dummy_rxsnp_linkflit;
  logic   fifo_ptr_reset_req_loopback;
  logic   fifo_reset_rptr;
  logic   fifo_reset_wptr;
  logic   lcrdv_enable;
  logic   linkactive_deactivate;
  logic   linkactive_run;
  logic   linkactive_stop;
  logic   powerdown_qacceptn;
  logic   powerdown_qdeny;
  logic   powerdown_qreqn;
  logic   rxdat_any_link_credits;
  logic   rxdat_empty;
  logic   rxdat_out_qactive;
  logic   rxdat_qactive;
  logic   rxdat_rx_pend;
  logic   rxdat_rx_qactive;
  logic   rxrsp0_any_link_credits;
  logic   rxrsp0_empty;
  logic   rxrsp0_out_qactive;
  logic   rxrsp0_qactive;
  logic   rxrsp0_rx_pend;
  logic   rxrsp0_rx_qactive;
  logic   rxrsp1_any_link_credits;
  logic   rxrsp1_empty;
  logic   rxrsp1_out_qactive;
  logic   rxrsp1_qactive;
  logic   rxrsp1_rx_pend;
  logic   rxrsp1_rx_qactive;
  logic   rxsnp_any_link_credits;
  logic   rxsnp_empty;
  logic   rxsnp_out_qactive;
  logic   rxsnp_qactive;
  logic   rxsnp_rx_pend;
  logic   rxsnp_rx_qactive;
  logic   sys_cpu_chi_rxdat_wptr_sync_zero;
  logic   sys_cpu_chi_rxrsp0_wptr_sync_zero;
  logic   sys_cpu_chi_rxrsp1_wptr_sync_zero;
  logic   sys_cpu_chi_rxsnp_wptr_sync_zero;
  logic   sys_cpu_chi_txdat_rptr_sync_zero;
  logic   sys_cpu_chi_txreq_rptr_sync_zero;
  logic   sys_cpu_chi_txrsp_rptr_sync_zero;
  logic   txdat_any_link_credits_unused;
  logic   txdat_empty;
  logic   txdat_fifo_empty;
  logic   txdat_in_qactive;
  logic   txdat_input_empty;
  logic   txdat_qactive;
  logic   txdat_tx_qactive;
  logic   txreq_any_link_credits_unused;
  logic   txreq_empty;
  logic   txreq_fifo_empty;
  logic   txreq_in_qactive;
  logic   txreq_input_empty;
  logic   txreq_qactive;
  logic   txreq_tx_qactive;

  logic   txreq1_input_empty;
  logic   txreq1_fifo_empty;
  logic   sys_cpu_chi_txreq1_rptr_sync_zero;
  logic   txreq1_empty;
  logic   txreq1_qactive;
  logic   txreq1_in_qactive;
  logic   txreq1_tx_qactive;

  logic   txrsp_any_link_credits_unused;
  logic   txrsp_empty;
  logic   txrsp_fifo_empty;
  logic   txrsp_in_qactive;
  logic   txrsp_input_empty;
  logic   txrsp_qactive;
  logic   txrsp_tx_qactive;
  logic   unused_linkactive_deactivate;
  logic   unused_linkactive_run;
  logic   unused_linkactive_stop;
  logic   unused_rxlinkactiveack;
  logic   unused_txlinkactivereq;

  logic [2:0] tx_disc_drained;

  assign tx_drain_ready = &tx_disc_drained;


  assign  lcrdv_enable = ~force_rcg_enable;

  assign cb_rxsnpflitv = cb_rxsnpflitv_int & ~cb_mbistreq;
  assign cb_rxrsp0flitv = cb_rxrsp0flitv_int & ~cb_mbistreq;
  assign cb_rxrsp1flitv = cb_rxrsp1flitv_int & ~cb_mbistreq;
  assign cb_rxdatflitv = cb_rxdatflitv_int & ~cb_mbistreq;

  assign txreq1_input_empty = '1;
  assign txreq1_fifo_empty  = '1;
  assign sys_cpu_chi_txreq1_rptr_sync_zero = '1;
  assign txreq1_empty = '1;
  assign txreq1_qactive = '0;
  assign txreq1_in_qactive = '0;
  assign txreq1_tx_qactive = '0;

  generate if (ASYNC_BRIDGE == 1) begin: g_chi_async_bridge

    perseus_cb_async_cpu_pwrctl #(
      .CHANNELS    ( 4 ),
      .SYNC_LEVELS( CPU_SYNC_LEVELS )
    ) u_cpu_pwrctl (
      .block_interface_cg         ( block_interface_cg                                        ) ,
      .clk_qacceptn               ( chi_clk_qacceptn                                          ) ,
      .clk_qactive                ( chi_clk_qactive                                           ) ,
      .clk_qdeny                  ( chi_clk_qdeny                                             ) ,
      .cpu_powerdown_qacceptn     ( chi_cpu_powerdown_qacceptn                                ) ,
      .cpu_powerdown_qactive      ( chi_cpu_powerdown_qactive                                 ) ,
      .cpu_powerdown_qdeny        ( chi_cpu_powerdown_qdeny                                   ) ,
      .cpu_sys_clk_qactive        ( cpu_sys_chi_clk_qactive                                   ) ,
      .cpu_sys_powerdown_qreqn    ( cpu_sys_chi_powerdown_qreqn                               ) ,
      .cpu_sys_txsactive          ( cpu_sys_chi_txsactive                                     ) ,
      .powerdown_qreqn            ( powerdown_qreqn                                           ) ,
      .sys_powerdown_qacceptn     ( chi_sys_powerdown_qacceptn                                ) ,
      .sys_powerdown_qactive      ( chi_sys_powerdown_qactive                                 ) ,
      .sys_powerdown_qdeny        ( chi_sys_powerdown_qdeny                                   ) ,
      .clk_chi_wptr               ( clk_chi_wptr                                              ) ,

      .clk                        ( clk                                                       ) ,
      .dftcgen                    ( dftcgen                                                   ) ,
      .force_rcg_enable           ( force_rcg_enable                                          ) ,
      .clk_qreqn                  ( chi_clk_qreqn                                             ) ,
      .cpu_powerdown_qreqn        ( chi_cpu_powerdown_qreqn                                   ) ,
      .cpu_txsactive              ( cpu_txsactive                                             ) ,
      .in_qactive                 ( {txdat_in_qactive, txrsp_in_qactive, txreq_in_qactive, txreq1_in_qactive}    ) ,
      .misc_qactive               ( 1'b0                                                      ) ,
      .out_qactive                ( {rxdat_out_qactive, rxrsp0_out_qactive, rxrsp1_out_qactive, rxsnp_out_qactive} ) ,
      .powerdown_qacceptn         ( powerdown_qacceptn                                        ) ,
      .powerdown_qdeny            ( powerdown_qdeny                                           ) ,
      .reset_n                    ( reset_n                                                   ) ,
      .rx_qactive                 ( {rxdat_rx_qactive, rxrsp0_rx_qactive, rxrsp1_rx_qactive, rxsnp_rx_qactive}    ) ,
      .block_fifo_rx_qactive      ( block_fifo_rx_qactive                                     ) ,
      .block_fifo_tx_qactive      ( block_fifo_tx_qactive                                     ) ,
      .sys_cpu_clk_qactive        ( 1'b0                                                      ) ,
      .sys_cpu_powerdown_qacceptn ( sys_cpu_chi_powerdown_qacceptn                            ) ,
      .sys_cpu_powerdown_qactive  ( sys_cpu_chi_powerdown_qactive                             ) ,
      .sys_cpu_powerdown_qdeny    ( sys_cpu_chi_powerdown_qdeny                               ) ,
      .sys_powerdown_qreqn        ( chi_sys_powerdown_qreqn                                   ) ,
      .tx_qactive                 ( {txdat_tx_qactive, txrsp_tx_qactive, txreq_tx_qactive, txreq1_tx_qactive}    ) ,
      .idle_syscoh_handshake      ( idle_syscoh_handshake                                     ) ,
      .idle_sysclk_req            ( idle_sysclk_req                                           ) ,
      .cpu_etmenabled             ( 1'b0                                                      )
    ); 

    perseus_cb_async_tx_pwrdn #(
      .CHANNELS    ( 4 ),
      .SYS_CHI     ( 0 ),
      .SYNC_LEVELS ( CPU_SYNC_LEVELS ),
      .CPU_DOMAIN  ( 1 )
    ) u_tx_pwrdn (
      .rxlinkactiveack        ( unused_rxlinkactiveack         ) ,
      .txlinkactivereq        ( unused_txlinkactivereq         ) ,
      .block_fifo_input_pwrdn ( block_fifo_input_pwrdn         ) ,
      .block_fifo_tx_qactive  ( block_fifo_tx_qactive          ) ,
      .fifo_ptr_reset_req     ( cpu_sys_chi_fifo_ptr_reset_req ) ,
      .fifo_reset_wptr        ( fifo_reset_wptr                ) ,
      .linkactive_deactivate  ( unused_linkactive_deactivate   ) ,
      .linkactive_run         ( unused_linkactive_run          ) ,
      .linkactive_stop        ( unused_linkactive_stop         ) ,
      .block_interface_cg     ( 1'b0                           ) ,
      .block_interface_pwrdn  ( 1'b0                           ) ,
      .powerdown_qacceptn     ( powerdown_qacceptn             ) ,
      .powerdown_qdeny        ( powerdown_qdeny                ) ,

      .rxlinkactivereq        (1'b0                                     ),
      .txlinkactiveack        (1'b0                                     ),
      .linkdeactivation_req   (1'b0                                     ),
      .force_linkdeactivation (1'b0                                     ),
      .clk                    (clk                                      ),
      .clk_g                  (clk                                      ),
      .fifo_ptr_reset_ack     (sys_cpu_chi_fifo_ptr_reset_ack           ),
      .input_empty            ({txdat_input_empty, txrsp_input_empty,
                                  txreq_input_empty, txreq1_input_empty}),
      .powerdown_qreqn        (powerdown_qreqn                          ),
      .reset_n                (reset_n                                  ),
      .rx_any_link_credits    (4'b000                                   ),
      .rx_pend                ({rxdat_rx_pend, rxrsp0_rx_pend,
                                  rxrsp1_rx_pend, rxsnp_rx_pend}        ),
      .tx_fifo_empty          ({txdat_fifo_empty, txrsp_fifo_empty,
                                  txreq_fifo_empty, txreq1_fifo_empty}  ),
      .tx_rptr_sync_zero      ({sys_cpu_chi_txdat_rptr_sync_zero,
                                  sys_cpu_chi_txrsp_rptr_sync_zero,
                                  sys_cpu_chi_txreq_rptr_sync_zero,
                                  sys_cpu_chi_txreq1_rptr_sync_zero}    )
    ); 

    perseus_cb_async_rx_pwrdn #(
      .CHANNELS   ( 4 ),
      .SYNC_LEVELS( CPU_SYNC_LEVELS ),
      .CPU_DOMAIN ( 1 )
    ) u_rx_pwrdn (
      .block_fifo_output_pwrdn ( block_fifo_output_pwrdn        ) ,
      .block_fifo_rx_qactive   ( block_fifo_rx_qactive          ) ,
      .fifo_ptr_reset_ack      ( cpu_sys_chi_fifo_ptr_reset_ack ) ,
      .fifo_reset_rptr         ( fifo_reset_rptr                ) ,

      .clk                ( clk                            ) ,
      .fifo_ptr_reset_req ( sys_cpu_chi_fifo_ptr_reset_req ) ,
      .reset_n            ( reset_n                        ) ,
      .rx_wptr_sync_zero  ( {sys_cpu_chi_rxdat_wptr_sync_zero, sys_cpu_chi_rxrsp0_wptr_sync_zero, sys_cpu_chi_rxrsp1_wptr_sync_zero, sys_cpu_chi_rxsnp_wptr_sync_zero} )
    ); 

    perseus_cb_chi_channel_async_tx `PERSEUS_CB_CPU_CHI_CHANNEL_ASYNC_TXREQ_PARAM_INST u_txreq_tx (
      .lcrdv                  ( cb_txreqlcrdv                                                          ) ,
      .spec_lcrdv             ( cb_txreqspeclcrdv_unused                                               ) ,
      .any_link_credits       ( txreq_any_link_credits_unused                                          ) ,
      .fifo_data              ( cpu_sys_chi_txreq_fifo_data[TXREQ_FIFO_DEPTH*TXREQ_INT_FLIT_WIDTH-1:0] ) ,
      .in_qactive             ( txreq_in_qactive                                                       ) ,
      .input_empty            ( txreq_input_empty                                                      ) ,
      .tx_fifo_empty          ( txreq_fifo_empty                                                       ) ,
      .tx_qactive             ( txreq_tx_qactive                                                       ) ,
      .tx_rptr_sync_zero      ( sys_cpu_chi_txreq_rptr_sync_zero                                       ) ,
      .wptr                   ( cpu_sys_chi_txreq_wptr[TXREQ_FIFO_DEPTH-1:0]                           ) ,
      .tx_disc_drained        ( tx_disc_drained[0]                                                     ) ,

      .flit                   ( cpu_txreqflit[TXREQ_CPU_FLIT_WIDTH-1:0]                                ) ,
      .flitpend               ( cpu_txreqflitpend                                                      ) ,
      .flitv                  ( cpu_txreqflitv                                                         ) ,
      .linkflit               ( 1'b0                                                                   ) ,
      .block_fifo_input_pwrdn ( block_fifo_input_pwrdn                                                 ) ,
      .block_interface_cg     ( 1'b0                                                                   ) ,
      .clk                    ( clk                                                                    ) ,
      .dftcgen                ( dftcgen                                                                ) ,
      .fifo_reset_wptr        ( fifo_reset_wptr                                                        ) ,
      .linkactive_run         ( lcrdv_enable                                                           ) ,
      .linkactive_stop        ( 1'b0                                                                   ) ,
      .force_rcg_enable       ( force_rcg_enable                                                       ) ,
      .reset_n                ( reset_n                                                                ) ,
      .rptr                   ( sys_cpu_chi_txreq_rptr[TXREQ_FIFO_DEPTH-1:0]                           ) ,
      .tx_drain_request       ( tx_drain_request                                                       )
    ); 

    perseus_cb_chi_channel_async_tx `PERSEUS_CB_CPU_CHI_CHANNEL_ASYNC_TXRSP_PARAM_INST u_txrsp_tx (
      .lcrdv                  ( cb_txrsplcrdv                                                          ) ,
      .spec_lcrdv             ( cb_txrspspeclcrdv_unused                                               ) ,
      .any_link_credits       ( txrsp_any_link_credits_unused                                          ) ,
      .fifo_data              ( cpu_sys_chi_txrsp_fifo_data[TXRSP_FIFO_DEPTH*TXRSP_INT_FLIT_WIDTH-1:0] ) ,
      .in_qactive             ( txrsp_in_qactive                                                       ) ,
      .input_empty            ( txrsp_input_empty                                                      ) ,
      .tx_fifo_empty          ( txrsp_fifo_empty                                                       ) ,
      .tx_qactive             ( txrsp_tx_qactive                                                       ) ,
      .tx_rptr_sync_zero      ( sys_cpu_chi_txrsp_rptr_sync_zero                                       ) ,
      .wptr                   ( cpu_sys_chi_txrsp_wptr[TXRSP_FIFO_DEPTH-1:0]                           ) ,
      .tx_disc_drained        ( tx_disc_drained[1]                                                     ) ,

      .flit                   ( cpu_txrspflit[TXRSP_CPU_FLIT_WIDTH-1:0]                                ) ,
      .flitpend               ( cpu_txrspflitpend                                                      ) ,
      .flitv                  ( cpu_txrspflitv                                                         ) ,
      .linkflit               ( 1'b0                                                                   ) ,
      .block_fifo_input_pwrdn ( block_fifo_input_pwrdn                                                 ) ,
      .block_interface_cg     ( 1'b0                                                                   ) ,
      .clk                    ( clk                                                                    ) ,
      .dftcgen                ( dftcgen                                                                ) ,
      .fifo_reset_wptr        ( fifo_reset_wptr                                                        ) ,
      .linkactive_run         ( lcrdv_enable                                                           ) ,
      .linkactive_stop        ( 1'b0                                                                   ) ,
      .force_rcg_enable       ( force_rcg_enable                                                       ) ,
      .reset_n                ( reset_n                                                                ) ,
      .rptr                   ( sys_cpu_chi_txrsp_rptr[TXRSP_FIFO_DEPTH-1:0]                           ) ,
      .tx_drain_request       ( tx_drain_request                                                       )
    ); 

    perseus_cb_chi_channel_async_tx `PERSEUS_CB_CPU_CHI_CHANNEL_ASYNC_TXDAT_PARAM_INST u_txdat_tx (
      .lcrdv                  ( cb_txdatlcrdv                                                          ) ,
      .spec_lcrdv             ( cb_txdatspeclcrdv_unused                                               ) ,
      .any_link_credits       ( txdat_any_link_credits_unused                                          ) ,
      .fifo_data              ( cpu_sys_chi_txdat_fifo_data[TXDAT_FIFO_DEPTH*TXDAT_INT_FLIT_WIDTH-1:0] ) ,
      .in_qactive             ( txdat_in_qactive                                                       ) ,
      .input_empty            ( txdat_input_empty                                                      ) ,
      .tx_fifo_empty          ( txdat_fifo_empty                                                       ) ,
      .tx_qactive             ( txdat_tx_qactive                                                       ) ,
      .tx_rptr_sync_zero      ( sys_cpu_chi_txdat_rptr_sync_zero                                       ) ,
      .wptr                   ( cpu_sys_chi_txdat_wptr[TXDAT_FIFO_DEPTH-1:0]                           ) ,
      .tx_disc_drained        ( tx_disc_drained[2]                                                     ) ,

      .flit                   ( cpu_txdatflit[TXDAT_CPU_FLIT_WIDTH-1:0]                                ) ,
      .flitpend               ( cpu_txdatflitpend                                                      ) ,
      .flitv                  ( cpu_txdatflitv                                                         ) ,
      .linkflit               ( 1'b0                                                                   ) ,
      .block_fifo_input_pwrdn ( block_fifo_input_pwrdn                                                 ) ,
      .block_interface_cg     ( 1'b0                                                                   ) ,
      .clk                    ( clk                                                                    ) ,
      .dftcgen                ( dftcgen                                                                ) ,
      .fifo_reset_wptr        ( fifo_reset_wptr                                                        ) ,
      .linkactive_run         ( lcrdv_enable                                                           ) ,
      .linkactive_stop        ( 1'b0                                                                   ) ,
      .force_rcg_enable       ( force_rcg_enable                                                       ) ,
      .reset_n                ( reset_n                                                                ) ,
      .rptr                   ( sys_cpu_chi_txdat_rptr[TXDAT_FIFO_DEPTH-1:0]                           ) ,
      .tx_drain_request       ( tx_drain_request                                                       )
    ); 

    perseus_cb_chi_channel_async_rx `PERSEUS_CB_CPU_CHI_CHANNEL_ASYNC_RXSNP_PARAM_INST u_rxsnp_rx (
      .flit                    ( cb_rxsnpflit[RXSNP_CPU_FLIT_WIDTH-1:0]                                 ) ,
      .flitpend                ( cb_rxsnpflitpend                                                       ) ,
      .flitv                   ( cb_rxsnpflitv_int                                                      ) ,
      .linkflit                ( dummy_rxsnp_linkflit                                                   ) ,
      .out_qactive             ( rxsnp_out_qactive                                                      ) ,
      .rptr                    ( cpu_sys_chi_rxsnp_rptr[RXSNP_FIFO_DEPTH-1:0]                           ) ,
      .rx_pend                 ( rxsnp_rx_pend                                                          ) ,
      .rx_qactive              ( rxsnp_rx_qactive                                                       ) ,
      .rx_wptr_sync_zero       ( sys_cpu_chi_rxsnp_wptr_sync_zero                                       ) ,

      .lcrdv                   ( cpu_rxsnplcrdv                                                         ) ,
      .block_interface_cg      ( block_interface_cg                                                     ) ,
      .block_fifo_output_pwrdn ( block_fifo_output_pwrdn                                                ) ,
      .clk                     ( clk                                                                    ) ,
      .dftcgen                 ( dftcgen                                                                ) ,
      .fifo_data               ( sys_cpu_chi_rxsnp_fifo_data[RXSNP_FIFO_DEPTH*RXSNP_INT_FLIT_WIDTH-1:0] ) ,
      .fifo_reset_rptr         ( fifo_reset_rptr                                                        ) ,
      .linkactive_deactivate   ( 1'b0                                                                   ) ,
      .force_rcg_enable        ( force_rcg_enable                                                       ) ,
      .reset_n                 ( reset_n                                                                ) ,
      .clk_chi_wptr            ( 1'b0                                                                   ) , 
      .wptr                    ( sys_cpu_chi_rxsnp_wptr[RXSNP_FIFO_DEPTH-1:0]                           )
    ); 

    perseus_cb_chi_channel_async_rx `PERSEUS_CB_CPU_CHI_CHANNEL_ASYNC_RXRSP_PARAM_INST u_rxrsp0_rx (
      .flit                    ( cb_rxrsp0flit[RXRSP_CPU_FLIT_WIDTH-1:0]                                 ) ,
      .flitpend                ( cb_rxrsp0flitpend                                                       ) ,
      .flitv                   ( cb_rxrsp0flitv_int                                                      ) ,
      .linkflit                ( dummy_rxrsp0_linkflit                                                   ) ,
      .out_qactive             ( rxrsp0_out_qactive                                                      ) ,
      .rptr                    ( cpu_sys_chi_rxrsp0_rptr[RXRSP_FIFO_DEPTH-1:0]                           ) ,
      .rx_pend                 ( rxrsp0_rx_pend                                                          ) ,
      .rx_qactive              ( rxrsp0_rx_qactive                                                       ) ,
      .rx_wptr_sync_zero       ( sys_cpu_chi_rxrsp0_wptr_sync_zero                                       ) ,

      .lcrdv                   ( cpu_rxrsp0lcrdv                                                         ) ,
      .block_interface_cg      ( block_interface_cg                                                     ) ,
      .block_fifo_output_pwrdn ( block_fifo_output_pwrdn                                                ) ,
      .clk                     ( clk                                                                    ) ,
      .dftcgen                 ( dftcgen                                                                ) ,
      .fifo_data               ( sys_cpu_chi_rxrsp0_fifo_data[RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0] ) ,
      .fifo_reset_rptr         ( fifo_reset_rptr                                                        ) ,
      .linkactive_deactivate   ( 1'b0                                                                   ) ,
      .force_rcg_enable        ( force_rcg_enable                                                       ) ,
      .reset_n                 ( reset_n                                                                ) ,
      .clk_chi_wptr            ( clk_chi_wptr                                                           ) ,
      .wptr                    ( sys_cpu_chi_rxrsp0_wptr[RXRSP_FIFO_DEPTH-1:0]                           )
    ); 

  if (REPLICATED_RXRSP == 1) begin: g_cb_rxrsp1_rx
    perseus_cb_chi_channel_async_rx `PERSEUS_CB_CPU_CHI_CHANNEL_ASYNC_RXRSP_PARAM_INST u_rxrsp1_rx (
      .flit                    ( cb_rxrsp1flit[RXRSP_CPU_FLIT_WIDTH-1:0]                                 ) ,
      .flitpend                ( cb_rxrsp1flitpend                                                       ) ,
      .flitv                   ( cb_rxrsp1flitv_int                                                      ) ,
      .linkflit                ( dummy_rxrsp1_linkflit                                                   ) ,
      .out_qactive             ( rxrsp1_out_qactive                                                      ) ,
      .rptr                    ( cpu_sys_chi_rxrsp1_rptr[RXRSP_FIFO_DEPTH-1:0]                           ) ,
      .rx_pend                 ( rxrsp1_rx_pend                                                          ) ,
      .rx_qactive              ( rxrsp1_rx_qactive                                                       ) ,
      .rx_wptr_sync_zero       ( sys_cpu_chi_rxrsp1_wptr_sync_zero                                       ) ,

      .lcrdv                   ( cpu_rxrsp1lcrdv                                                         ) ,
      .block_interface_cg      ( block_interface_cg                                                     ) ,
      .block_fifo_output_pwrdn ( block_fifo_output_pwrdn                                                ) ,
      .clk                     ( clk                                                                    ) ,
      .dftcgen                 ( dftcgen                                                                ) ,
      .fifo_data               ( sys_cpu_chi_rxrsp1_fifo_data[RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0] ) ,
      .fifo_reset_rptr         ( fifo_reset_rptr                                                        ) ,
      .linkactive_deactivate   ( 1'b0                                                                   ) ,
      .force_rcg_enable        ( force_rcg_enable                                                       ) ,
      .reset_n                 ( reset_n                                                                ) ,
      .clk_chi_wptr            ( clk_chi_wptr                                                           ) ,
      .wptr                    ( sys_cpu_chi_rxrsp1_wptr[RXRSP_FIFO_DEPTH-1:0]                           )
    ); 
  end
  else begin: g_cb_no_rxrsp1_rx
    assign cb_rxrsp1flit[RXRSP_CPU_FLIT_WIDTH-1:0] = '0;
    assign cb_rxrsp1flitpend = '0;
    assign cb_rxrsp1flitv_int = '0;
    assign dummy_rxrsp1_linkflit = '0;
    assign rxrsp1_out_qactive = '0;
    assign cpu_sys_chi_rxrsp1_rptr[RXRSP_FIFO_DEPTH-1:0] = '0;
    assign rxrsp1_rx_pend = '0;
    assign rxrsp1_rx_qactive = '0;
    assign sys_cpu_chi_rxrsp1_wptr_sync_zero = '1;
  end

    perseus_cb_chi_channel_async_rx `PERSEUS_CB_CPU_CHI_CHANNEL_ASYNC_RXDAT_PARAM_INST u_rxdat_rx (
      .flit                    ( cb_rxdatflit[RXDAT_CPU_FLIT_WIDTH-1:0]                                 ) ,
      .flitpend                ( cb_rxdatflitpend                                                       ) ,
      .flitv                   ( cb_rxdatflitv_int                                                      ) ,
      .linkflit                ( dummy_rxdat_linkflit                                                   ) ,
      .out_qactive             ( rxdat_out_qactive                                                      ) ,
      .rptr                    ( cpu_sys_chi_rxdat_rptr[RXDAT_FIFO_DEPTH-1:0]                           ) ,
      .rx_pend                 ( rxdat_rx_pend                                                          ) ,
      .rx_qactive              ( rxdat_rx_qactive                                                       ) ,
      .rx_wptr_sync_zero       ( sys_cpu_chi_rxdat_wptr_sync_zero                                       ) ,

      .lcrdv                   ( cpu_rxdatlcrdv                                                         ) ,
      .block_interface_cg      ( block_interface_cg                                                     ) ,
      .block_fifo_output_pwrdn ( block_fifo_output_pwrdn                                                ) ,
      .clk                     ( clk                                                                    ) ,
      .dftcgen                 ( dftcgen                                                                ) ,
      .fifo_data               ( sys_cpu_chi_rxdat_fifo_data[RXDAT_FIFO_DEPTH*RXDAT_INT_FLIT_WIDTH-1:0] ) ,
      .fifo_reset_rptr         ( fifo_reset_rptr                                                        ) ,
      .linkactive_deactivate   ( 1'b0                                                                   ) ,
      .force_rcg_enable        ( force_rcg_enable                                                       ) ,
      .reset_n                 ( reset_n                                                                ) ,
      .clk_chi_wptr            ( clk_chi_wptr                                                           ) ,
      .wptr                    ( sys_cpu_chi_rxdat_wptr[RXDAT_FIFO_DEPTH-1:0]                           )
    ); 

    assign cpu_sys_chi_txreqflitpend                       = 1'b0;
    assign cpu_sys_chi_txreqflitv                          = 1'b0;
    assign cpu_sys_chi_txreqlinkflit                       = 1'b0;
    assign cpu_sys_chi_txreqflit[TXREQ_CPU_FLIT_WIDTH-1:0] = {TXREQ_CPU_FLIT_WIDTH{1'b0}};
    assign cpu_sys_chi_txrspflitpend                       = 1'b0;
    assign cpu_sys_chi_txrspflitv                          = 1'b0;
    assign cpu_sys_chi_txrsplinkflit                       = 1'b0;
    assign cpu_sys_chi_txrspflit[TXRSP_CPU_FLIT_WIDTH-1:0] = {TXRSP_CPU_FLIT_WIDTH{1'b0}};
    assign cpu_sys_chi_txdatflitpend                       = 1'b0;
    assign cpu_sys_chi_txdatflitv                          = 1'b0;
    assign cpu_sys_chi_txdatlinkflit                       = 1'b0;
    assign cpu_sys_chi_txdatflit[TXDAT_CPU_FLIT_WIDTH-1:0] = {TXDAT_CPU_FLIT_WIDTH{1'b0}};
    assign cpu_sys_chi_rxsnplcrdv                          = 1'b0;
    assign cpu_sys_chi_rxsnpspeclcrdv                      = 1'b0;
    assign cpu_sys_chi_rxrsp0lcrdv                          = 1'b0;
    assign cpu_sys_chi_rxrsp0speclcrdv                      = 1'b0;
    assign cpu_sys_chi_rxrsp1lcrdv                          = 1'b0;
    assign cpu_sys_chi_rxrsp1speclcrdv                      = 1'b0;
    assign cpu_sys_chi_rxdatlcrdv                          = 1'b0;
    assign cpu_sys_chi_rxdatspeclcrdv                      = 1'b0;
    assign cpu_sys_chi_txlinkactivereq                     = 1'b0;
    assign cpu_sys_chi_rxlinkactiveack                     = 1'b0;
    assign chi_linkactive_stop                             = 1'b0; 


 end else begin: g_chi_sync_bridge

  perseus_cb_sync_chi `PERSEUS_CB_CPU_SYNC_CHI_TXREQ_PARAM_INST u_txreq (
    .clk                      ( clk ),
    .inreset_n                ( reset_n ),
    .outreset_n               ( reset_n ),
    .dftcgen                  ( dftcgen ),
    .force_rcg_enable         ( force_rcg_enable ),

    .linkactive_run           ( lcrdv_enable ),
    .any_link_credits         (  ),
    .linkactive_deactivate    ( linkactive_deactivate),
    .empty                    ( txreq_empty ),
    .qactive                  ( txreq_qactive ),

    .lcrdvout                 ( cb_txreqlcrdv_int ),
    .speclcrdvout             ( cb_txreqspeclcrdv_int),
    .flitpendin               ( cpu_txreqflitpend ),
    .flitvin                  ( cpu_txreqflitv ),
    .flitin                   ( cpu_txreqflit ),
    .linkflitin               ( 1'b0 ),

    .lcrdvin                 ( sys_cpu_chi_txreqlcrdv ),
    .flitpendout             ( cpu_sys_chi_txreqflitpend ),
    .flitvout                ( cpu_sys_chi_txreqflitv ),
    .flitout                 ( cpu_sys_chi_txreqflit ),
    .linkflitout             ( cpu_sys_chi_txreqlinkflit ),

    .tx_drain_request        ( tx_drain_request ),
    .tx_disc_drained         ( tx_disc_drained[0] )
   );

   perseus_cb_sync_chi `PERSEUS_CB_CPU_SYNC_CHI_TXRSP_PARAM_INST u_txrsp(
     .clk                      ( clk ),
     .inreset_n                ( reset_n ),
     .outreset_n               ( reset_n ),
     .dftcgen                  ( dftcgen ),
     .force_rcg_enable         ( force_rcg_enable ),

     .linkactive_run           ( lcrdv_enable ),
     .any_link_credits         (  ),
     .linkactive_deactivate    ( linkactive_deactivate) ,
     .empty                    ( txrsp_empty ),
     .qactive                  ( txrsp_qactive ),

     .lcrdvout                 ( cb_txrsplcrdv_int ),
     .speclcrdvout             ( cb_txrspspeclcrdv_int ),
     .flitpendin               ( cpu_txrspflitpend ),
     .flitvin                  ( cpu_txrspflitv ),
     .flitin                   ( cpu_txrspflit ),
     .linkflitin               ( 1'b0 ),

     .lcrdvin                 ( sys_cpu_chi_txrsplcrdv ),
     .flitpendout             ( cpu_sys_chi_txrspflitpend ),
     .flitvout                ( cpu_sys_chi_txrspflitv ),
     .flitout                 ( cpu_sys_chi_txrspflit ),
     .linkflitout             ( cpu_sys_chi_txrsplinkflit ),
     .tx_drain_request        ( tx_drain_request ),
     .tx_disc_drained         ( tx_disc_drained[1] )
   );

   perseus_cb_sync_chi `PERSEUS_CB_CPU_SYNC_CHI_TXDAT_PARAM_INST u_txdat (
     .clk                   ( clk ),
     .inreset_n             ( reset_n ),
     .outreset_n            ( reset_n ),
     .dftcgen               ( dftcgen ),
     .force_rcg_enable      ( force_rcg_enable ),

     .linkactive_run        ( lcrdv_enable ),
     .any_link_credits      (  ),
     .linkactive_deactivate ( linkactive_deactivate) ,
     .empty                 ( txdat_empty ),
     .qactive               ( txdat_qactive ),

     .lcrdvout              ( cb_txdatlcrdv_int ),
     .speclcrdvout          ( cb_txdatspeclcrdv_int ),
     .flitpendin            ( cpu_txdatflitpend ),
     .flitvin               ( cpu_txdatflitv ),
     .flitin                ( cpu_txdatflit ),
     .linkflitin            ( 1'b0 ),

     .lcrdvin               ( sys_cpu_chi_txdatlcrdv ),
     .flitpendout           ( cpu_sys_chi_txdatflitpend ),
     .flitvout              ( cpu_sys_chi_txdatflitv ),
     .flitout               ( cpu_sys_chi_txdatflit ),
     .linkflitout           ( cpu_sys_chi_txdatlinkflit ),
     .tx_drain_request      ( tx_drain_request ),
     .tx_disc_drained       ( tx_disc_drained[2] )
   );

   perseus_cb_sync_chi `PERSEUS_CB_CPU_SYNC_CHI_RXSNP_PARAM_INST u_rxsnp (
     .clk                   ( clk ),
     .inreset_n             ( reset_n ),
     .outreset_n            ( reset_n ),
     .dftcgen               ( dftcgen ),
     .force_rcg_enable      ( force_rcg_enable ),

     .linkactive_run        ( linkactive_run ),
     .any_link_credits      ( rxsnp_any_link_credits ),
     .linkactive_deactivate ( 1'b0 ) ,
     .empty                 ( rxsnp_empty ),
     .qactive               ( rxsnp_qactive ),

     .lcrdvout              ( cpu_sys_chi_rxsnplcrdv ),
     .speclcrdvout          ( cpu_sys_chi_rxsnpspeclcrdv ),
     .flitpendin            ( sys_cpu_chi_rxsnpflitpend ),
     .flitvin               ( sys_cpu_chi_rxsnpflitv ),
     .flitin                ( sys_cpu_chi_rxsnpflit ),
     .linkflitin            ( sys_cpu_chi_rxsnplinkflit ),

     .lcrdvin               ( cpu_rxsnplcrdv ),
     .flitpendout           ( cb_rxsnpflitpend ),
     .flitvout              ( cb_rxsnpflitv_int ),
     .flitout               ( cb_rxsnpflit ),
     .linkflitout           (  ),
     .tx_drain_request      ( 1'b0 ),
     .tx_disc_drained       (  )
   );

   perseus_cb_sync_chi `PERSEUS_CB_CPU_SYNC_CHI_RXRSP_PARAM_INST u_rxrsp0 (
     .clk                   ( clk ),
     .inreset_n             ( reset_n ),
     .outreset_n            ( reset_n ),
     .dftcgen               ( dftcgen ),
     .force_rcg_enable      ( force_rcg_enable ),

     .linkactive_run        ( linkactive_run ),
     .any_link_credits      ( rxrsp0_any_link_credits ),
     .linkactive_deactivate ( 1'b0 ) ,
     .empty                 ( rxrsp0_empty ),
     .qactive               ( rxrsp0_qactive ),

     .lcrdvout              ( cpu_sys_chi_rxrsp0lcrdv ),
     .speclcrdvout          ( cpu_sys_chi_rxrsp0speclcrdv ),
     .flitpendin            ( sys_cpu_chi_rxrsp0flitpend ),
     .flitvin               ( sys_cpu_chi_rxrsp0flitv ),
     .flitin                ( sys_cpu_chi_rxrsp0flit ),
     .linkflitin            ( sys_cpu_chi_rxrsp0linkflit ),

     .lcrdvin               ( cpu_rxrsp0lcrdv ),
     .flitpendout           ( cb_rxrsp0flitpend ),
     .flitvout              ( cb_rxrsp0flitv_int ),
     .flitout               ( cb_rxrsp0flit ),
     .linkflitout           (  ),
     .tx_drain_request      ( 1'b0 ),
     .tx_disc_drained       (  )
   );

  if (REPLICATED_RXRSP == 1) begin: g_cb_rxrsp1_tx
   perseus_cb_sync_chi `PERSEUS_CB_CPU_SYNC_CHI_RXRSP_PARAM_INST u_rxrsp1 (
     .clk                   ( clk ),
     .inreset_n             ( reset_n ),
     .outreset_n            ( reset_n ),
     .dftcgen               ( dftcgen ),
     .force_rcg_enable      ( force_rcg_enable ),

     .linkactive_run        ( linkactive_run ),
     .any_link_credits      ( rxrsp1_any_link_credits ),
     .linkactive_deactivate ( 1'b0 ) ,
     .empty                 ( rxrsp1_empty ),
     .qactive               ( rxrsp1_qactive ),

     .lcrdvout              ( cpu_sys_chi_rxrsp1lcrdv ),
     .speclcrdvout          ( cpu_sys_chi_rxrsp1speclcrdv ),
     .flitpendin            ( sys_cpu_chi_rxrsp1flitpend ),
     .flitvin               ( sys_cpu_chi_rxrsp1flitv ),
     .flitin                ( sys_cpu_chi_rxrsp1flit ),
     .linkflitin            ( sys_cpu_chi_rxrsp1linkflit ),

     .lcrdvin               ( cpu_rxrsp1lcrdv ),
     .flitpendout           ( cb_rxrsp1flitpend ),
     .flitvout              ( cb_rxrsp1flitv_int ),
     .flitout               ( cb_rxrsp1flit ),
     .linkflitout           (  ),
     .tx_drain_request      ( 1'b0 ),
     .tx_disc_drained       (  )
   );
  end
  else begin: g_cb_no_rxrsp1_tx
    assign rxrsp1_any_link_credits = '0;
    assign cb_rxrsp1flitv_int = '0;
    assign cb_rxrsp1flit = '0;
    assign cb_rxrsp1flitpend = '0;
    assign rxrsp1_empty   = '1;
    assign rxrsp1_qactive = '0;
    assign cpu_sys_chi_rxrsp1lcrdv = '0;
    assign cpu_sys_chi_rxrsp1speclcrdv = '0;
  end

   perseus_cb_sync_chi `PERSEUS_CB_CPU_SYNC_CHI_RXDAT_PARAM_INST u_rxdat (
     .clk                   ( clk ),
     .inreset_n             ( reset_n ),
     .outreset_n            ( reset_n ),
     .dftcgen               ( dftcgen ),
     .force_rcg_enable      ( force_rcg_enable ),

     .linkactive_run        ( linkactive_run ),
     .any_link_credits      ( rxdat_any_link_credits ),
     .linkactive_deactivate ( 1'b0 ) ,
     .empty                 ( rxdat_empty ),
     .qactive               ( rxdat_qactive ),

     .lcrdvout              ( cpu_sys_chi_rxdatlcrdv ),
     .speclcrdvout          ( cpu_sys_chi_rxdatspeclcrdv ),
     .flitpendin            ( sys_cpu_chi_rxdatflitpend ),
     .flitvin               ( sys_cpu_chi_rxdatflitv ),
     .flitin                ( sys_cpu_chi_rxdatflit ),
     .linkflitin            ( sys_cpu_chi_rxdatlinkflit ),

     .lcrdvin               ( cpu_rxdatlcrdv ),
     .flitpendout           ( cb_rxdatflitpend ),
     .flitvout              ( cb_rxdatflitv_int ),
     .flitout               ( cb_rxdatflit ),
     .linkflitout           (  ),
     .tx_drain_request      ( 1'b0 ),
     .tx_disc_drained       (  )
   );

    assign chi_linkactive_stop = linkactive_stop;

   perseus_cb_async_tx_pwrdn #(
     .CHANNELS    ( 4 ),
     .SYS_CHI     ( 1 ),
     .SYNC_CHI    ( 1 ),
     .CPU_DOMAIN  ( 1 ),
     .SYNC_LEVELS ( CPU_SYNC_LEVELS )
   ) u_tx_pwrdn (
     .rxlinkactiveack        ( cpu_sys_chi_rxlinkactiveack ) ,
     .txlinkactivereq        ( cpu_sys_chi_txlinkactivereq ) ,
     .block_fifo_input_pwrdn (                 ) ,
     .block_fifo_tx_qactive  (                 ) ,
     .fifo_ptr_reset_req     ( fifo_ptr_reset_req_loopback ) ,
     .fifo_reset_wptr        (                 ) ,
     .linkactive_deactivate  ( linkactive_deactivate       ) ,
     .linkactive_run         ( linkactive_run              ) ,
     .linkactive_stop        ( linkactive_stop             ) ,
     .powerdown_qacceptn     ( powerdown_qacceptn          ) ,
     .powerdown_qdeny        ( powerdown_qdeny             ) ,

     .rxlinkactivereq        (sys_cpu_chi_rxlinkactivereq      ),
     .txlinkactiveack        (sys_cpu_chi_txlinkactiveack      ),
     .linkdeactivation_req   (1'b0) ,
     .force_linkdeactivation (idle_linkdeactivation_req        ),
     .block_interface_cg     (1'b0                             ),
     .block_interface_pwrdn  (1'b0                             ),
     .clk                    (clk                              ),
     .clk_g                  (clk                              ),
     .fifo_ptr_reset_ack     (fifo_ptr_reset_req_loopback      ),
     .powerdown_qreqn        (powerdown_qreqn                  ),
     .reset_n                (reset_n                          ),
     .rx_any_link_credits    ({rxdat_any_link_credits,
                                 rxrsp0_any_link_credits,
                                 rxrsp1_any_link_credits,
                                 rxsnp_any_link_credits}       ),
     .rx_pend                ({txdat_qactive, txrsp_qactive,
                                 txreq_qactive, txreq1_qactive}),
     .input_empty            ({txdat_empty, txrsp_empty,
                                 txreq_empty, txreq1_empty}    ),
     .tx_fifo_empty          ({rxdat_empty, rxrsp0_empty,
                                 rxrsp1_empty, rxsnp_empty}    ),
     .tx_rptr_sync_zero      ('1                               )
   ); 

   perseus_cb_sync_chi_pwrctl  #(
     .CHANNELS ( 4 )
   ) u_chi_pwrctl (
     .cb_txsactive           ( cpu_sys_chi_txsactive                         ) ,
     .clk_qacceptn           ( chi_clk_qacceptn                              ) ,
     .clk_qactive            ( chi_clk_qactive                               ) ,
     .clk_qdeny              ( chi_clk_qdeny                                 ) ,
     .cpu_powerdown_qacceptn ( chi_cpu_powerdown_qacceptn                    ) ,
     .cpu_powerdown_qactive  ( chi_cpu_powerdown_qactive                     ) ,
     .cpu_powerdown_qdeny    ( chi_cpu_powerdown_qdeny                       ) ,
     .powerdown_qreqn        ( powerdown_qreqn                               ) ,
     .sys_powerdown_qacceptn ( chi_sys_powerdown_qacceptn                    ) ,
     .sys_powerdown_qactive  ( chi_sys_powerdown_qactive                     ) ,
     .sys_powerdown_qdeny    ( chi_sys_powerdown_qdeny                       ) ,

     .clk                    ( clk                                           ) ,
     .clk_qreqn              ( chi_clk_qreqn                                 ) ,
     .cpu_powerdown_qreqn    ( chi_cpu_powerdown_qreqn                       ) ,
     .sys_powerdown_qreqn    ( chi_sys_powerdown_qreqn                       ) ,
     .cpu_txsactive          ( cpu_txsactive                                 ) ,
     .powerdown_qacceptn     ( powerdown_qacceptn                            ) ,
     .powerdown_qdeny        ( powerdown_qdeny                               ) ,
     .reset_n                ( reset_n                                       ) ,
     .rx_qactive             ( {rxdat_qactive, rxrsp0_qactive, rxrsp1_qactive, rxsnp_qactive} ) ,
     .tx_qactive             ( {txdat_qactive, txrsp_qactive, txreq_qactive, txreq1_qactive} ) ,
     .idle_syscoh_handshake  ( idle_syscoh_handshake                         )
   ); 

   assign cb_txreqlcrdv = cb_txreqlcrdv_int | (cb_txreqspeclcrdv_int & cpu_txreqflitv);
   assign cb_txrsplcrdv = cb_txrsplcrdv_int | (cb_txrspspeclcrdv_int & cpu_txrspflitv);
   assign cb_txdatlcrdv = cb_txdatlcrdv_int | (cb_txdatspeclcrdv_int & cpu_txdatflitv);

   assign cpu_sys_chi_txreq_wptr[TXREQ_FIFO_DEPTH-1:0]                          = {TXREQ_FIFO_DEPTH{1'b0}};
   assign cpu_sys_chi_txreq_fifo_data[TXREQ_FIFO_DEPTH*TXREQ_CPU_FLIT_WIDTH-1:0]= {TXREQ_FIFO_DEPTH*TXREQ_INT_FLIT_WIDTH{1'b0}};
   assign cpu_sys_chi_txrsp_wptr[TXRSP_FIFO_DEPTH-1:0]                          = {TXRSP_FIFO_DEPTH{1'b0}};
   assign cpu_sys_chi_txrsp_fifo_data[TXRSP_FIFO_DEPTH*TXRSP_CPU_FLIT_WIDTH-1:0]= {TXRSP_FIFO_DEPTH*TXRSP_INT_FLIT_WIDTH{1'b0}};
   assign cpu_sys_chi_txdat_wptr[TXDAT_FIFO_DEPTH-1:0]                          = {TXDAT_FIFO_DEPTH{1'b0}};
   assign cpu_sys_chi_txdat_fifo_data[TXDAT_FIFO_DEPTH*TXDAT_CPU_FLIT_WIDTH-1:0]= {TXDAT_FIFO_DEPTH*TXDAT_INT_FLIT_WIDTH{1'b0}};
   assign cpu_sys_chi_rxsnp_rptr[RXSNP_FIFO_DEPTH-1:0]                          = {RXSNP_FIFO_DEPTH{1'b0}};
   assign cpu_sys_chi_rxrsp0_rptr[RXRSP_FIFO_DEPTH-1:0]                          = {RXRSP_FIFO_DEPTH{1'b0}};
   assign cpu_sys_chi_rxrsp1_rptr[RXRSP_FIFO_DEPTH-1:0]                          = {RXRSP_FIFO_DEPTH{1'b0}};
   assign cpu_sys_chi_rxdat_rptr[RXDAT_FIFO_DEPTH-1:0]                          = {RXDAT_FIFO_DEPTH{1'b0}};
   assign cpu_sys_chi_powerdown_qreqn                                           = 1'b0;
   assign cpu_sys_chi_fifo_ptr_reset_ack                                        = 1'b0;
   assign cpu_sys_chi_fifo_ptr_reset_req                                        = 1'b0;
   assign cpu_sys_chi_clk_qactive                                               = 1'b0;

  end
  endgenerate

endmodule 

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
