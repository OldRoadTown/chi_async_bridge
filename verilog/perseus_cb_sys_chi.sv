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

module perseus_cb_sys_chi
  import perseus_cb_pkg::*;
  import perseus_cb_chi_pkg::*;
  `PERSEUS_CB_SYS_CHI_PARAM_DECL
  (

  input  wire logic [1:0]                            sys_txreqlcrdv,
  output      logic [1:0]  [TXREQ_CB_FLIT_WIDTH-1:0] cb_txreqflit,
  output      logic [1:0]                            cb_txreqflitpend,
  output      logic [1:0]                            cb_txreqlinkflit,
  output      logic [1:0]                            cb_txreqflitv,

  input  wire logic                                  sys_txrsplcrdv,
  output      logic        [TXRSP_CB_FLIT_WIDTH-1:0] cb_txrspflit,
  output      logic                                  cb_txrspflitpend,
  output      logic                                  cb_txrsplinkflit,
  output      logic                                  cb_txrspflitv,

  input  wire logic [1:0]                            sys_txdatlcrdv,
  output      logic [1:0]  [TXDAT_CB_FLIT_WIDTH-1:0] cb_txdatflit,
  output      logic [1:0]                            cb_txdatflitpend,
  output      logic [1:0]                            cb_txdatlinkflit,
  output      logic [1:0]                            cb_txdatflitv,

  output      logic                                  cb_rxsnplcrdv,
  output      logic                                  cb_rxsnpspeclcrdv,
  input  wire logic        [RXSNP_CB_FLIT_WIDTH-1:0] sys_rxsnpflit,
  input  wire logic                                  sys_rxsnpflitpend,
  input  wire logic                                  sys_rxsnplinkflit,
  input  wire logic                                  sys_rxsnpflitv,

  output      logic  [1:0]                           cb_rxrsp0lcrdv,
  output      logic  [1:0]                           cb_rxrsp0speclcrdv,
  input  wire logic  [1:0] [RXRSP_CB_FLIT_WIDTH-1:0] sys_rxrsp0flit,
  input  wire logic  [1:0]                           sys_rxrsp0flitpend,
  input  wire logic  [1:0]                           sys_rxrsp0linkflit,
  input  wire logic  [1:0]                           sys_rxrsp0flitv,

  output      logic  [1:0]                           cb_rxrsp1lcrdv,
  output      logic  [1:0]                           cb_rxrsp1speclcrdv,
  input  wire logic  [1:0] [RXRSP_CB_FLIT_WIDTH-1:0] sys_rxrsp1flit,
  input  wire logic  [1:0]                           sys_rxrsp1flitpend,
  input  wire logic  [1:0]                           sys_rxrsp1linkflit,
  input  wire logic  [1:0]                           sys_rxrsp1flitv,

  output      logic  [1:0]                           cb_rxdatlcrdv,
  output      logic  [1:0]                           cb_rxdatspeclcrdv,
  input  wire logic  [1:0] [RXDAT_CB_FLIT_WIDTH-1:0] sys_rxdatflit,
  input  wire logic  [1:0]                           sys_rxdatflitpend,
  input  wire logic  [1:0]                           sys_rxdatlinkflit,
  input  wire logic  [1:0]                           sys_rxdatflitv,

  input  wire logic                                  block_interface_pwrdn,


  output      logic                                                                    cb_rxlinkactiveack,
  output      logic                                                                    chi_sclk_qacceptn,
  output      logic                                                                    chi_sclk_qactive,
  output      logic                                                                    chi_sclk_qdeny,
  output      logic                                                                    cb_txlinkactivereq,
  output      logic                                                                    cb_txsactive,
  output      logic                                                                    chi_cpu_wakeup,
  output      logic                                                                    sys_cpu_chi_clk_qactive,
  output      logic                                                                    sys_cpu_chi_fifo_ptr_reset_ack,
  output      logic                                                                    sys_cpu_chi_fifo_ptr_reset_req,
  output      logic                                                                    sys_cpu_chi_powerdown_qacceptn,
  output      logic                                                                    sys_cpu_chi_powerdown_qactive,
  output      logic                                                                    sys_cpu_chi_powerdown_qdeny,
  output      logic  [RXDAT_FIFO_DEPTH*RXDAT_INT_FLIT_WIDTH-1:0]                       sys_cpu_chi_rxdat_fifo_data,
  output      logic  [RXDAT_FIFO_DEPTH-1:0]                                            sys_cpu_chi_rxdat_wptr,

  output      logic  [RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0]                       sys_cpu_chi_rxrsp0_fifo_data,
  output      logic  [RXRSP_FIFO_DEPTH-1:0]                                            sys_cpu_chi_rxrsp0_wptr,

  output      logic  [RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0]                       sys_cpu_chi_rxrsp1_fifo_data,
  output      logic  [RXRSP_FIFO_DEPTH-1:0]                                            sys_cpu_chi_rxrsp1_wptr,

  output      logic  [RXSNP_FIFO_DEPTH*RXSNP_INT_FLIT_WIDTH-1:0]                       sys_cpu_chi_rxsnp_fifo_data,
  output      logic  [RXSNP_FIFO_DEPTH-1:0]                                            sys_cpu_chi_rxsnp_wptr,
  output      logic  [TXDAT_FIFO_DEPTH-1:0]                                            sys_cpu_chi_txdat_rptr,
  output      logic  [TXREQ_FIFO_DEPTH-1:0]                                            sys_cpu_chi_txreq_rptr,
  output      logic  [TXRSP_FIFO_DEPTH-1:0]                                            sys_cpu_chi_txrsp_rptr,
  output      logic                                                                    sys_cpu_chi_txreqlcrdv,
  output      logic                                                                    sys_cpu_chi_txrsplcrdv,
  output      logic                                                                    sys_cpu_chi_txdatlcrdv,
  output      logic                                                                    sys_cpu_chi_rxsnpflitpend,
  output      logic                                                                    sys_cpu_chi_rxsnplinkflit,
  output      logic                                                                    sys_cpu_chi_rxsnpflitv,
  output      logic  [RXSNP_CPU_FLIT_WIDTH-1:0]                                        sys_cpu_chi_rxsnpflit,

  output      logic                                                                    sys_cpu_chi_rxrsp0flitpend,
  output      logic                                                                    sys_cpu_chi_rxrsp0linkflit,
  output      logic                                                                    sys_cpu_chi_rxrsp0flitv,
  output      logic  [RXRSP_CPU_FLIT_WIDTH-1:0]                                        sys_cpu_chi_rxrsp0flit,

  output      logic                                                                    sys_cpu_chi_rxrsp1flitpend,
  output      logic                                                                    sys_cpu_chi_rxrsp1linkflit,
  output      logic                                                                    sys_cpu_chi_rxrsp1flitv,
  output      logic  [RXRSP_CPU_FLIT_WIDTH-1:0]                                        sys_cpu_chi_rxrsp1flit,

  output      logic                                                                    sys_cpu_chi_rxdatflitpend,
  output      logic                                                                    sys_cpu_chi_rxdatlinkflit,
  output      logic                                                                    sys_cpu_chi_rxdatflitv,
  output      logic  [RXDAT_CPU_FLIT_WIDTH-1:0]                                        sys_cpu_chi_rxdatflit,
  output      logic                                                                    sys_cpu_chi_rxlinkactivereq,
  output      logic                                                                    sys_cpu_chi_txlinkactiveack,
  output      logic                                                                    cb_syscoreq,
  output      logic                                                                    sys_cpu_syscoack,

  input  wire logic                                                                     sclk,
  input  wire logic                                                                     nsreset,
  input  wire logic                                                                     cpu_sys_chi_clk_qactive,
  input  wire logic                                                                     cpu_sys_chi_fifo_ptr_reset_ack,
  input  wire logic                                                                     cpu_sys_chi_fifo_ptr_reset_req,
  input  wire logic                                                                     cpu_sys_chi_powerdown_qreqn,
  input  wire logic   [RXDAT_FIFO_DEPTH-1:0]                                            cpu_sys_chi_rxdat_rptr,
  input  wire logic   [RXRSP_FIFO_DEPTH-1:0]                                            cpu_sys_chi_rxrsp0_rptr,
  input  wire logic   [RXRSP_FIFO_DEPTH-1:0]                                            cpu_sys_chi_rxrsp1_rptr,
  input  wire logic   [RXSNP_FIFO_DEPTH-1:0]                                            cpu_sys_chi_rxsnp_rptr,
  input  wire logic   [TXDAT_FIFO_DEPTH*TXDAT_INT_FLIT_WIDTH-1:0]                       cpu_sys_chi_txdat_fifo_data,
  input  wire logic   [TXDAT_FIFO_DEPTH-1:0]                                            cpu_sys_chi_txdat_wptr,
  input  wire logic   [TXREQ_FIFO_DEPTH*TXREQ_INT_FLIT_WIDTH-1:0]                       cpu_sys_chi_txreq_fifo_data,
  input  wire logic   [TXREQ_FIFO_DEPTH-1:0]                                            cpu_sys_chi_txreq_wptr,
  input  wire logic   [TXRSP_FIFO_DEPTH*TXRSP_INT_FLIT_WIDTH-1:0]                       cpu_sys_chi_txrsp_fifo_data,
  input  wire logic   [TXRSP_FIFO_DEPTH-1:0]                                            cpu_sys_chi_txrsp_wptr,
  input  wire logic                                                                     cpu_sys_chi_txsactive,
  input  wire logic                                                                     sys_rxlinkactivereq,
  input  wire logic                                                                     chi_sclk_qreqn,
  input  wire logic                                                                     sys_txlinkactiveack,
  input  wire logic                                                                     cpu_sys_chi_txreqflitpend,
  input  wire logic                                                                     cpu_sys_chi_txreqlinkflit,
  input  wire logic                                                                     cpu_sys_chi_txreqflitv,
  input  wire logic   [TXREQ_CPU_FLIT_WIDTH-1:0]                                        cpu_sys_chi_txreqflit,
  input  wire logic                                                                     cpu_sys_chi_txrspflitpend,
  input  wire logic                                                                     cpu_sys_chi_txrsplinkflit,
  input  wire logic                                                                     cpu_sys_chi_txrspflitv,
  input  wire logic   [TXRSP_CPU_FLIT_WIDTH-1:0]                                        cpu_sys_chi_txrspflit,
  input  wire logic                                                                     cpu_sys_chi_txdatflitpend,
  input  wire logic                                                                     cpu_sys_chi_txdatlinkflit,
  input  wire logic                                                                     cpu_sys_chi_txdatflitv,
  input  wire logic   [TXDAT_CPU_FLIT_WIDTH-1:0]                                        cpu_sys_chi_txdatflit,
  input  wire logic                                                                     cpu_sys_chi_rxsnplcrdv,
  input  wire logic                                                                     cpu_sys_chi_rxsnpspeclcrdv,
  input  wire logic                                                                     cpu_sys_chi_rxrsp0lcrdv,
  input  wire logic                                                                     cpu_sys_chi_rxrsp0speclcrdv,
  input  wire logic                                                                     cpu_sys_chi_rxrsp1lcrdv,
  input  wire logic                                                                     cpu_sys_chi_rxrsp1speclcrdv,
  input  wire logic                                                                     cpu_sys_chi_rxdatlcrdv,
  input  wire logic                                                                     cpu_sys_chi_rxdatspeclcrdv,
  input  wire logic                                                                     cpu_sys_chi_txlinkactivereq,
  input  wire logic                                                                     cpu_sys_chi_rxlinkactiveack,
  input  wire logic                                                                     sys_rxsactive,
  input  wire logic                                                                     cpm_syscoreq,
  input  wire logic                                                                     sys_syscoack,
  input  wire logic                                                                     sys_dftcgen
);

  logic          block_fifo_input_pwrdn;
  logic          block_fifo_output_pwrdn;
  logic          block_fifo_rx_qactive;
  logic          block_fifo_tx_qactive;
  logic          block_interface_cg;
  logic          clk;
  logic          clk_p;
  logic          cpu_sys_chi_rxdat_rptr_sync_zero;
  logic          cpu_sys_chi_rxrsp0_rptr_sync_zero;
  logic          cpu_sys_chi_rxrsp1_rptr_sync_zero;
  logic          cpu_sys_chi_rxsnp_rptr_sync_zero;
  logic          cpu_sys_chi_txdat_wptr_sync_zero;
  logic          cpu_sys_chi_txreq_wptr_sync_zero;
  logic          cpu_sys_chi_txrsp_wptr_sync_zero;
  logic          fifo_reset_rptr;
  logic          fifo_reset_wptr;
  logic          force_rcg_enable;
  logic          linkactive_deactivate;
  logic          linkactive_run;
  logic          linkactive_stop;
  logic          linkdeactivation_req;
  logic          powerdown_qacceptn;
  logic          powerdown_qdeny;
  logic          powerdown_qreqn;
  logic          reset_n;
  logic          rxdat_any_link_credits;
  logic          rxdat_fifo_empty;
  logic          rxdat_in_qactive;
  logic          rxdat_input_empty;
  logic          rxdat_tx_qactive;
  logic          rxrsp0_any_link_credits;
  logic          rxrsp0_fifo_empty;
  logic          rxrsp0_in_qactive;
  logic          rxrsp0_input_empty;
  logic          rxrsp0_tx_qactive;
  logic          rxrsp1_any_link_credits;
  logic          rxrsp1_fifo_empty;
  logic          rxrsp1_in_qactive;
  logic          rxrsp1_input_empty;
  logic          rxrsp1_tx_qactive;
  logic          rxsnp_any_link_credits;
  logic          rxsnp_fifo_empty;
  logic          rxsnp_in_qactive;
  logic          rxsnp_input_empty;
  logic          rxsnp_tx_qactive;
  logic          txdat_out_qactive;
  logic          txdat_rx_pend;
  logic          txdat_rx_qactive;
  logic          txreq_out_qactive;
  logic          txreq_rx_pend;
  logic          txreq_rx_qactive;
  logic          txreq1_out_qactive;
  logic          txreq1_rx_qactive;
  logic          txreq1_rx_pend;
  logic          txrsp_out_qactive;
  logic          txrsp_rx_pend;
  logic          txrsp_rx_qactive;


  assign clk    = sclk;
  assign reset_n = nsreset;

  generate if (ASYNC_BRIDGE == 1) begin: g_chi_async_bridge


    perseus_cb_async_sys_pwrctl #(
      .CHANNELS   ( 4 ),
      .SYS_CHI    ( 1 ),
      .SYNC_LEVELS( SYS_SYNC_LEVELS )
    ) u_sys_pwrctl (
      .block_interface_cg         ( block_interface_cg                                        ) ,
      .cb_txsactive               ( cb_txsactive                                              ) ,
      .clk_qacceptn               ( chi_sclk_qacceptn                                         ) ,
      .clk_qactive                ( chi_sclk_qactive                                          ) ,
      .clk_qdeny                  ( chi_sclk_qdeny                                            ) ,
      .cpu_wakeup                 ( chi_cpu_wakeup                                            ) ,
      .linkdeactivation_req       ( linkdeactivation_req                                      ) ,
      .powerdown_qreqn            ( powerdown_qreqn                                           ) ,
      .sys_cpu_clk_qactive        ( sys_cpu_chi_clk_qactive                                   ) ,
      .sys_cpu_powerdown_qacceptn ( sys_cpu_chi_powerdown_qacceptn                            ) ,
      .sys_cpu_powerdown_qactive  ( sys_cpu_chi_powerdown_qactive                             ) ,
      .sys_cpu_powerdown_qdeny    ( sys_cpu_chi_powerdown_qdeny                               ) ,
      .cb_syscoreq                ( cb_syscoreq                                               ) ,
      .sys_cpu_syscoack           ( sys_cpu_syscoack                                          ) ,
      .force_rcg_enable           ( force_rcg_enable                                          ) ,
      .clk_p                      ( clk_p                                                     ) ,

      .clk                        ( clk                                                       ) ,
      .dftcgen                    ( sys_dftcgen                                               ) ,
      .clk_qreqn                  ( chi_sclk_qreqn                                            ) ,
      .cpu_sys_clk_qactive        ( cpu_sys_chi_clk_qactive                                   ) ,
      .clust_clk_qactive          ( sys_rxsactive                                             ) ,
      .cpu_sys_powerdown_qreqn    ( cpu_sys_chi_powerdown_qreqn                               ) ,
      .cpu_sys_txsactive          ( cpu_sys_chi_txsactive                                     ) ,
      .in_qactive                 ( {rxdat_in_qactive, rxrsp0_in_qactive, rxrsp1_in_qactive, rxsnp_in_qactive}    ) ,
      .misc_qactive               ( 1'b0                                                      ) ,
      .out_qactive                ( {txdat_out_qactive, txrsp_out_qactive, txreq_out_qactive, txreq1_out_qactive} ) ,
      .block_fifo_tx_qactive      ( block_fifo_tx_qactive                                     ) ,
      .block_fifo_rx_qactive      ( block_fifo_rx_qactive                                     ) ,
      .linkactive_stop            ( linkactive_stop                                           ) ,
      .powerdown_qacceptn         ( powerdown_qacceptn                                        ) ,
      .powerdown_qdeny            ( powerdown_qdeny                                           ) ,
      .reset_n                    ( reset_n                                                    ) ,
      .rx_qactive                 ( {txdat_rx_qactive, txrsp_rx_qactive, txreq_rx_qactive, txreq1_rx_qactive}    ) ,
      .tx_qactive                 ( {rxdat_tx_qactive, rxrsp0_tx_qactive, rxrsp1_tx_qactive, rxsnp_tx_qactive}    ) ,
      .cpm_syscoreq               ( cpm_syscoreq                                              ) ,
      .sys_syscoack               ( sys_syscoack                                              )
    ); 

    perseus_cb_async_tx_pwrdn #(
      .CHANNELS    ( 4               ) ,
      .SYS_CHI     ( 1               ) ,
      .CPU_DOMAIN  ( 0               ) ,
      .SYNC_LEVELS ( SYS_SYNC_LEVELS )
    ) u_tx_pwrdn (
      .rxlinkactiveack        ( cb_rxlinkactiveack                                                                                     ) ,
      .txlinkactivereq        ( cb_txlinkactivereq                                                                                     ) ,
      .block_fifo_input_pwrdn ( block_fifo_input_pwrdn                                                                                 ) ,
      .block_fifo_tx_qactive  ( block_fifo_tx_qactive                                                                                  ) ,
      .fifo_ptr_reset_req     ( sys_cpu_chi_fifo_ptr_reset_req                                                                         ) ,
      .fifo_reset_wptr        ( fifo_reset_wptr                                                                                        ) ,
      .linkactive_deactivate  ( linkactive_deactivate                                                                                  ) ,
      .linkactive_run         ( linkactive_run                                                                                         ) ,
      .linkactive_stop        ( linkactive_stop                                                                                        ) ,
      .block_interface_pwrdn  ( block_interface_pwrdn                                                                                  ) ,
      .block_interface_cg     ( block_interface_cg                                                                                     ) ,
      .powerdown_qacceptn     ( powerdown_qacceptn                                                                                     ) ,
      .powerdown_qdeny        ( powerdown_qdeny                                                                                        ) ,

      .rxlinkactivereq        ( sys_rxlinkactivereq                                                                                    ) ,
      .txlinkactiveack        ( sys_txlinkactiveack                                                                                    ) ,
      .clk                    ( clk                                                                                                    ) ,
      .clk_g                  ( clk_p                                                                                                  ) ,
      .fifo_ptr_reset_ack     ( cpu_sys_chi_fifo_ptr_reset_ack                                                                         ) ,
      .input_empty            ( {rxdat_input_empty, rxrsp0_input_empty, rxrsp1_input_empty, rxsnp_input_empty}                                              ) ,
      .linkdeactivation_req   ( linkdeactivation_req                                                                                   ) ,
      .force_linkdeactivation ( 1'b0 ) ,
      .powerdown_qreqn        ( powerdown_qreqn                                                                                        ) ,
      .reset_n                ( reset_n                                                                                                 ) ,
      .rx_any_link_credits    ( {rxdat_any_link_credits, rxrsp0_any_link_credits, rxrsp1_any_link_credits, rxsnp_any_link_credits}                               ) ,
      .rx_pend                ( {txdat_rx_pend, txrsp_rx_pend, txreq_rx_pend, txreq1_rx_pend}                                                          ) ,
      .tx_fifo_empty          ( {rxdat_fifo_empty, rxrsp0_fifo_empty, rxrsp1_fifo_empty, rxsnp_fifo_empty}                                                 ) ,
      .tx_rptr_sync_zero      ( {cpu_sys_chi_rxdat_rptr_sync_zero, cpu_sys_chi_rxrsp0_rptr_sync_zero, cpu_sys_chi_rxrsp1_rptr_sync_zero, cpu_sys_chi_rxsnp_rptr_sync_zero} )
    ); 

    assign txreq1_out_qactive = '0;
    assign txreq1_rx_qactive = '0;
    assign txreq1_rx_pend = '0;

    perseus_cb_async_rx_pwrdn #(
      .CHANNELS    ( 3               ) ,
      .CPU_DOMAIN  ( 0               ) ,
      .SYNC_LEVELS ( SYS_SYNC_LEVELS )
    ) u_rx_pwrdn (
      .block_fifo_output_pwrdn ( block_fifo_output_pwrdn        ) ,
      .block_fifo_rx_qactive   ( block_fifo_rx_qactive          ) ,
      .fifo_ptr_reset_ack      ( sys_cpu_chi_fifo_ptr_reset_ack ) ,
      .fifo_reset_rptr         ( fifo_reset_rptr                ) ,

      .clk                ( clk                                                                                                    ) ,
      .fifo_ptr_reset_req ( cpu_sys_chi_fifo_ptr_reset_req                                                                         ) ,
      .reset_n            ( reset_n                                                                                                  ) ,
      .rx_wptr_sync_zero  ( {cpu_sys_chi_txdat_wptr_sync_zero, cpu_sys_chi_txrsp_wptr_sync_zero, cpu_sys_chi_txreq_wptr_sync_zero} )
    ); 

    perseus_cb_chi_channel_async_rx `PERSEUS_CB_SYS_CHI_CHANNEL_ASYNC_TXREQ_PARAM_INST u_txreq_rx (
      .flit                    ( cb_txreqflit[DOUBLE_PUMPED:0]                                          ) ,
      .flitpend                ( cb_txreqflitpend[DOUBLE_PUMPED:0]                                      ) ,
      .flitv                   ( cb_txreqflitv[DOUBLE_PUMPED:0]                                         ) ,
      .linkflit                ( cb_txreqlinkflit[DOUBLE_PUMPED:0]                                      ) ,
      .out_qactive             ( txreq_out_qactive                                                      ) ,
      .rptr                    ( sys_cpu_chi_txreq_rptr[TXREQ_FIFO_DEPTH-1:0]                           ) ,
      .rx_pend                 ( txreq_rx_pend                                                          ) ,
      .rx_qactive              ( txreq_rx_qactive                                                       ) ,
      .rx_wptr_sync_zero       ( cpu_sys_chi_txreq_wptr_sync_zero                                       ) ,

      .lcrdv                   ( sys_txreqlcrdv[DOUBLE_PUMPED:0]                                        ) ,
      .block_interface_cg      ( block_interface_cg                                                     ) ,
      .block_fifo_output_pwrdn ( block_fifo_output_pwrdn                                                ) ,
      .clk                     ( clk                                                                    ) ,
      .dftcgen                 ( sys_dftcgen                                                            ) ,
      .fifo_data               ( cpu_sys_chi_txreq_fifo_data[TXREQ_FIFO_DEPTH*TXREQ_INT_FLIT_WIDTH-1:0] ) ,
      .fifo_reset_rptr         ( fifo_reset_rptr                                                        ) ,
      .linkactive_deactivate   ( linkactive_deactivate                                                  ) ,
      .force_rcg_enable        ( force_rcg_enable                                                       ) ,
      .reset_n                 ( reset_n                                                                  ) ,
      .clk_chi_wptr            ( 1'b0                                                                   ) , 
      .wptr                    ( cpu_sys_chi_txreq_wptr[TXREQ_FIFO_DEPTH-1:0]                           )
    ); 

    perseus_cb_chi_channel_async_rx `PERSEUS_CB_SYS_CHI_CHANNEL_ASYNC_TXRSP_PARAM_INST u_txrsp_rx (
      .flit                    ( cb_txrspflit[TXRSP_INT_FLIT_WIDTH-1:0]                                 ) ,
      .flitpend                ( cb_txrspflitpend                                                       ) ,
      .flitv                   ( cb_txrspflitv                                                          ) ,
      .linkflit                ( cb_txrsplinkflit                                                       ) ,
      .out_qactive             ( txrsp_out_qactive                                                      ) ,
      .rptr                    ( sys_cpu_chi_txrsp_rptr[TXRSP_FIFO_DEPTH-1:0]                           ) ,
      .rx_pend                 ( txrsp_rx_pend                                                          ) ,
      .rx_qactive              ( txrsp_rx_qactive                                                       ) ,
      .rx_wptr_sync_zero       ( cpu_sys_chi_txrsp_wptr_sync_zero                                       ) ,

      .lcrdv                   ( sys_txrsplcrdv                                                         ) ,
      .block_interface_cg      ( block_interface_cg                                                     ) ,
      .block_fifo_output_pwrdn ( block_fifo_output_pwrdn                                                ) ,
      .clk                     ( clk                                                                    ) ,
      .dftcgen                 ( sys_dftcgen                                                            ) ,
      .fifo_data               ( cpu_sys_chi_txrsp_fifo_data[TXRSP_FIFO_DEPTH*TXRSP_INT_FLIT_WIDTH-1:0] ) ,
      .fifo_reset_rptr         ( fifo_reset_rptr                                                        ) ,
      .linkactive_deactivate   ( linkactive_deactivate                                                  ) ,
      .force_rcg_enable        ( force_rcg_enable                                                       ) ,
      .reset_n                 ( reset_n                                                                 ) ,
      .clk_chi_wptr            ( 1'b0                                                                   ) , 
      .wptr                    ( cpu_sys_chi_txrsp_wptr[TXRSP_FIFO_DEPTH-1:0]                           )
    ); 

    perseus_cb_chi_channel_async_rx `PERSEUS_CB_SYS_CHI_CHANNEL_ASYNC_TXDAT_PARAM_INST u_txdat_rx (
      .flit                    ( cb_txdatflit[DOUBLE_PUMPED:0]                                          ) ,
      .flitpend                ( cb_txdatflitpend[DOUBLE_PUMPED:0]                                      ) ,
      .flitv                   ( cb_txdatflitv[DOUBLE_PUMPED:0]                                         ) ,
      .linkflit                ( cb_txdatlinkflit[DOUBLE_PUMPED:0]                                      ) ,
      .out_qactive             ( txdat_out_qactive                                                      ) ,
      .rptr                    ( sys_cpu_chi_txdat_rptr[TXDAT_FIFO_DEPTH-1:0]                           ) ,
      .rx_pend                 ( txdat_rx_pend                                                          ) ,
      .rx_qactive              ( txdat_rx_qactive                                                       ) ,
      .rx_wptr_sync_zero       ( cpu_sys_chi_txdat_wptr_sync_zero                                       ) ,

      .lcrdv                   ( sys_txdatlcrdv[DOUBLE_PUMPED:0]                                        ) ,
      .block_interface_cg      ( block_interface_cg                                                     ) ,
      .block_fifo_output_pwrdn ( block_fifo_output_pwrdn                                                ) ,
      .clk                     ( clk                                                                    ) ,
      .dftcgen                 ( sys_dftcgen                                                            ) ,
      .fifo_data               ( cpu_sys_chi_txdat_fifo_data[TXDAT_FIFO_DEPTH*TXDAT_INT_FLIT_WIDTH-1:0] ) ,
      .fifo_reset_rptr         ( fifo_reset_rptr                                                        ) ,
      .linkactive_deactivate   ( linkactive_deactivate                                                  ) ,
      .force_rcg_enable        ( force_rcg_enable                                                       ) ,
      .reset_n                 ( reset_n                                                                 ) ,
      .clk_chi_wptr            ( 1'b0                                                                   ) , 
      .wptr                    ( cpu_sys_chi_txdat_wptr[TXDAT_FIFO_DEPTH-1:0]                           )
    ); 

    perseus_cb_chi_channel_async_tx `PERSEUS_CB_SYS_CHI_CHANNEL_ASYNC_RXSNP_PARAM_INST u_rxsnp_tx (
      .lcrdv                  ( cb_rxsnplcrdv                                                          ) ,
      .spec_lcrdv             ( cb_rxsnpspeclcrdv                                                      ) ,
      .any_link_credits       ( rxsnp_any_link_credits                                                 ) ,
      .fifo_data              ( sys_cpu_chi_rxsnp_fifo_data[RXSNP_FIFO_DEPTH*RXSNP_INT_FLIT_WIDTH-1:0] ) ,
      .in_qactive             ( rxsnp_in_qactive                                                       ) ,
      .input_empty            ( rxsnp_input_empty                                                      ) ,
      .tx_fifo_empty          ( rxsnp_fifo_empty                                                       ) ,
      .tx_qactive             ( rxsnp_tx_qactive                                                       ) ,
      .tx_rptr_sync_zero      ( cpu_sys_chi_rxsnp_rptr_sync_zero                                       ) ,
      .wptr                   ( sys_cpu_chi_rxsnp_wptr[RXSNP_FIFO_DEPTH-1:0]                           ) ,
      .tx_disc_drained        (                                                            ) ,

      .flit                   ( sys_rxsnpflit[RXSNP_INT_FLIT_WIDTH-1:0]                                ) ,
      .flitpend               ( sys_rxsnpflitpend                                                      ) ,
      .flitv                  ( sys_rxsnpflitv                                                         ) ,
      .linkflit               ( sys_rxsnplinkflit                                                      ) ,
      .block_fifo_input_pwrdn ( block_fifo_input_pwrdn                                                 ) ,
      .block_interface_cg     ( 1'b0                                                                   ) , 
      .clk                    ( clk                                                                    ) ,
      .dftcgen                ( sys_dftcgen                                                            ) ,
      .fifo_reset_wptr        ( fifo_reset_wptr                                                        ) ,
      .linkactive_run         ( linkactive_run                                                         ) ,
      .linkactive_stop        ( linkactive_stop                                                        ) ,
      .force_rcg_enable       ( force_rcg_enable                                                       ) ,
      .reset_n                ( reset_n                                                                 ) ,
      .tx_drain_request       ( 1'b0                                                                                                                                       ),
      .rptr                   ( cpu_sys_chi_rxsnp_rptr[RXSNP_FIFO_DEPTH-1:0]                           )
    ); 

    perseus_cb_chi_channel_async_tx `PERSEUS_CB_SYS_CHI_CHANNEL_ASYNC_RXRSP_PARAM_INST u_rxrsp0_tx (
      .lcrdv                  ( cb_rxrsp0lcrdv[DOUBLE_PUMPED:0]                                        ) ,
      .spec_lcrdv             ( cb_rxrsp0speclcrdv[DOUBLE_PUMPED:0]                                    ) ,
      .any_link_credits       ( rxrsp0_any_link_credits                                                 ) ,
      .fifo_data              ( sys_cpu_chi_rxrsp0_fifo_data[RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0] ) ,
      .in_qactive             ( rxrsp0_in_qactive                                                       ) ,
      .input_empty            ( rxrsp0_input_empty                                                      ) ,
      .tx_fifo_empty          ( rxrsp0_fifo_empty                                                       ) ,
      .tx_qactive             ( rxrsp0_tx_qactive                                                       ) ,
      .tx_rptr_sync_zero      ( cpu_sys_chi_rxrsp0_rptr_sync_zero                                       ) ,
      .wptr                   ( sys_cpu_chi_rxrsp0_wptr[RXRSP_FIFO_DEPTH-1:0]                           ) ,
      .tx_disc_drained        (                                                             ) ,

      .flit                   ( sys_rxrsp0flit[DOUBLE_PUMPED:0]                                        ) ,
      .flitpend               ( sys_rxrsp0flitpend[DOUBLE_PUMPED:0]                                    ) ,
      .flitv                  ( sys_rxrsp0flitv[DOUBLE_PUMPED:0]                                       ) ,
      .linkflit               ( sys_rxrsp0linkflit[DOUBLE_PUMPED:0]                                    ) ,
      .block_fifo_input_pwrdn ( block_fifo_input_pwrdn                                                 ) ,
      .block_interface_cg     ( 1'b0                                                                   ) , 
      .clk                    ( clk                                                                    ) ,
      .dftcgen                ( sys_dftcgen                                                            ) ,
      .fifo_reset_wptr        ( fifo_reset_wptr                                                        ) ,
      .linkactive_run         ( linkactive_run                                                         ) ,
      .linkactive_stop        ( linkactive_stop                                                        ) ,
      .force_rcg_enable       ( force_rcg_enable                                                       ) ,
      .reset_n                ( reset_n                                                                 ) ,
      .tx_drain_request       ( 1'b0                                                                                                                                       ),
      .rptr                   ( cpu_sys_chi_rxrsp0_rptr[RXRSP_FIFO_DEPTH-1:0]                           )
    ); 

  if (REPLICATED_RXRSP == 1) begin: g_cb_rxrsp1_tx
    perseus_cb_chi_channel_async_tx `PERSEUS_CB_SYS_CHI_CHANNEL_ASYNC_RXRSP_PARAM_INST u_rxrsp1_tx (
      .lcrdv                  ( cb_rxrsp1lcrdv[DOUBLE_PUMPED:0]                                        ) ,
      .spec_lcrdv             ( cb_rxrsp1speclcrdv[DOUBLE_PUMPED:0]                                    ) ,
      .any_link_credits       ( rxrsp1_any_link_credits                                                 ) ,
      .fifo_data              ( sys_cpu_chi_rxrsp1_fifo_data[RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0] ) ,
      .in_qactive             ( rxrsp1_in_qactive                                                       ) ,
      .input_empty            ( rxrsp1_input_empty                                                      ) ,
      .tx_fifo_empty          ( rxrsp1_fifo_empty                                                       ) ,
      .tx_qactive             ( rxrsp1_tx_qactive                                                       ) ,
      .tx_rptr_sync_zero      ( cpu_sys_chi_rxrsp1_rptr_sync_zero                                       ) ,
      .wptr                   ( sys_cpu_chi_rxrsp1_wptr[RXRSP_FIFO_DEPTH-1:0]                           ) ,
      .tx_disc_drained        (                                                             ) ,

      .flit                   ( sys_rxrsp1flit[DOUBLE_PUMPED:0]                                        ) ,
      .flitpend               ( sys_rxrsp1flitpend[DOUBLE_PUMPED:0]                                    ) ,
      .flitv                  ( sys_rxrsp1flitv[DOUBLE_PUMPED:0]                                       ) ,
      .linkflit               ( sys_rxrsp1linkflit[DOUBLE_PUMPED:0]                                    ) ,
      .block_fifo_input_pwrdn ( block_fifo_input_pwrdn                                                 ) ,
      .block_interface_cg     ( 1'b0                                                                   ) , 
      .clk                    ( clk                                                                    ) ,
      .dftcgen                ( sys_dftcgen                                                            ) ,
      .fifo_reset_wptr        ( fifo_reset_wptr                                                        ) ,
      .linkactive_run         ( linkactive_run                                                         ) ,
      .linkactive_stop        ( linkactive_stop                                                        ) ,
      .force_rcg_enable       ( force_rcg_enable                                                       ) ,
      .reset_n                ( reset_n                                                                 ) ,
      .tx_drain_request       ( 1'b0                                                                                                                                       ),
      .rptr                   ( cpu_sys_chi_rxrsp1_rptr[RXRSP_FIFO_DEPTH-1:0]                           )
    ); 
  end
  else begin: g_cb_no_rxrsp1_tx
    assign cb_rxrsp1lcrdv[DOUBLE_PUMPED:0]                                         = '0;
    assign cb_rxrsp1speclcrdv[DOUBLE_PUMPED:0]                                     = '0;
    assign rxrsp1_any_link_credits                                                 = '0;
    assign sys_cpu_chi_rxrsp1_fifo_data[RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0] = '0;
    assign rxrsp1_in_qactive                                                       = '0;
    assign rxrsp1_input_empty                                                      = '1;
    assign rxrsp1_fifo_empty                                                       = '1;
    assign rxrsp1_tx_qactive                                                       = '0;
    assign cpu_sys_chi_rxrsp1_rptr_sync_zero                                       = '1;
    assign sys_cpu_chi_rxrsp1_wptr[RXRSP_FIFO_DEPTH-1:0]                           = '0;
  end

    perseus_cb_chi_channel_async_tx `PERSEUS_CB_SYS_CHI_CHANNEL_ASYNC_RXDAT_PARAM_INST u_rxdat_tx (
      .lcrdv                  ( cb_rxdatlcrdv[DOUBLE_PUMPED:0]                                         ) ,
      .spec_lcrdv             ( cb_rxdatspeclcrdv[DOUBLE_PUMPED:0]                                     ) ,
      .any_link_credits       ( rxdat_any_link_credits                                                 ) ,
      .fifo_data              ( sys_cpu_chi_rxdat_fifo_data[RXDAT_FIFO_DEPTH*RXDAT_INT_FLIT_WIDTH-1:0] ) ,
      .in_qactive             ( rxdat_in_qactive                                                       ) ,
      .input_empty            ( rxdat_input_empty                                                      ) ,
      .tx_fifo_empty          ( rxdat_fifo_empty                                                       ) ,
      .tx_qactive             ( rxdat_tx_qactive                                                       ) ,
      .tx_rptr_sync_zero      ( cpu_sys_chi_rxdat_rptr_sync_zero                                       ) ,
      .wptr                   ( sys_cpu_chi_rxdat_wptr[RXDAT_FIFO_DEPTH-1:0]                           ) ,
      .tx_disc_drained        (                                                            ) ,

      .flit                   ( sys_rxdatflit[DOUBLE_PUMPED:0]                                         ) ,
      .flitpend               ( sys_rxdatflitpend[DOUBLE_PUMPED:0]                                     ) ,
      .flitv                  ( sys_rxdatflitv[DOUBLE_PUMPED:0]                                        ) ,
      .linkflit               ( sys_rxdatlinkflit[DOUBLE_PUMPED:0]                                     ) ,
      .block_fifo_input_pwrdn ( block_fifo_input_pwrdn                                                 ) ,
      .block_interface_cg     ( 1'b0                                                                   ) , 
      .clk                    ( clk                                                                    ) ,
      .dftcgen                ( sys_dftcgen                                                            ) ,
      .fifo_reset_wptr        ( fifo_reset_wptr                                                        ) ,
      .linkactive_run         ( linkactive_run                                                         ) ,
      .linkactive_stop        ( linkactive_stop                                                        ) ,
      .force_rcg_enable       ( force_rcg_enable                                                       ) ,
      .reset_n                ( reset_n                                                                 ) ,
      .tx_drain_request       ( 1'b0                                                                                                                                       ),
      .rptr                   ( cpu_sys_chi_rxdat_rptr[RXDAT_FIFO_DEPTH-1:0]                           )
    ); 

    assign sys_cpu_chi_rxsnpflitpend                       = 1'b0;
    assign sys_cpu_chi_rxsnpflitv                          = 1'b0;
    assign sys_cpu_chi_rxsnplinkflit                       = 1'b0;
    assign sys_cpu_chi_rxsnpflit[RXSNP_CPU_FLIT_WIDTH-1:0] = {RXSNP_CPU_FLIT_WIDTH{1'b0}};
    assign sys_cpu_chi_rxrsp0flitpend                       = 1'b0;
    assign sys_cpu_chi_rxrsp0flitv                          = 1'b0;
    assign sys_cpu_chi_rxrsp0linkflit                       = 1'b0;
    assign sys_cpu_chi_rxrsp0flit[RXRSP_CPU_FLIT_WIDTH-1:0] = {RXRSP_CPU_FLIT_WIDTH{1'b0}};
    assign sys_cpu_chi_rxrsp1flitpend                       = 1'b0;
    assign sys_cpu_chi_rxrsp1flitv                          = 1'b0;
    assign sys_cpu_chi_rxrsp1linkflit                       = 1'b0;
    assign sys_cpu_chi_rxrsp1flit[RXRSP_CPU_FLIT_WIDTH-1:0] = {RXRSP_CPU_FLIT_WIDTH{1'b0}};
    assign sys_cpu_chi_rxdatflitpend                       = 1'b0;
    assign sys_cpu_chi_rxdatflitv                          = 1'b0;
    assign sys_cpu_chi_rxdatlinkflit                       = 1'b0;
    assign sys_cpu_chi_rxdatflit[RXDAT_CPU_FLIT_WIDTH-1:0] = {RXDAT_CPU_FLIT_WIDTH{1'b0}};
    assign sys_cpu_chi_txreqlcrdv                          = 1'b0;
    assign sys_cpu_chi_txrsplcrdv                          = 1'b0;
    assign sys_cpu_chi_txdatlcrdv                          = 1'b0;
    assign sys_cpu_chi_rxlinkactivereq                     = 1'b0;
    assign sys_cpu_chi_txlinkactiveack                     = 1'b0;

  end else begin: g_chi_sync_bridge


    assign cb_txreqflitpend[0]           = cpu_sys_chi_txreqflitpend;
    assign cb_txreqlinkflit[0]           = cpu_sys_chi_txreqlinkflit;
    assign cb_txreqflitv[0]              = cpu_sys_chi_txreqflitv;
    assign cb_txreqflit[0]               = cpu_sys_chi_txreqflit;
    assign sys_cpu_chi_txreqlcrdv        = sys_txreqlcrdv[0];

    assign cb_txrspflitpend              = cpu_sys_chi_txrspflitpend;
    assign cb_txrsplinkflit              = cpu_sys_chi_txrsplinkflit;
    assign cb_txrspflitv                 = cpu_sys_chi_txrspflitv;
    assign cb_txrspflit                  = cpu_sys_chi_txrspflit;
    assign sys_cpu_chi_txrsplcrdv        = sys_txrsplcrdv;

    assign cb_txdatflitpend[0]           = cpu_sys_chi_txdatflitpend;
    assign cb_txdatlinkflit[0]           = cpu_sys_chi_txdatlinkflit;
    assign cb_txdatflitv[0]              = cpu_sys_chi_txdatflitv;
    assign cb_txdatflit[0]               = cpu_sys_chi_txdatflit;
    assign sys_cpu_chi_txdatlcrdv        = sys_txdatlcrdv[0];

    assign sys_cpu_chi_rxsnpflitpend     = sys_rxsnpflitpend;
    assign sys_cpu_chi_rxsnplinkflit     = sys_rxsnplinkflit;
    assign sys_cpu_chi_rxsnpflitv        = sys_rxsnpflitv;
    assign sys_cpu_chi_rxsnpflit         = sys_rxsnpflit;
    assign cb_rxsnplcrdv                 = cpu_sys_chi_rxsnplcrdv;
    assign cb_rxsnpspeclcrdv             = cpu_sys_chi_rxsnpspeclcrdv;

    assign sys_cpu_chi_rxrsp0flitpend     = sys_rxrsp0flitpend[0];
    assign sys_cpu_chi_rxrsp0linkflit     = sys_rxrsp0linkflit[0];
    assign sys_cpu_chi_rxrsp0flitv        = sys_rxrsp0flitv[0];
    assign sys_cpu_chi_rxrsp0flit         = sys_rxrsp0flit[0];
    assign cb_rxrsp0lcrdv[0]             = cpu_sys_chi_rxrsp0lcrdv;
    assign cb_rxrsp0speclcrdv[0]         = cpu_sys_chi_rxrsp0speclcrdv;

    assign sys_cpu_chi_rxrsp1flitpend     = sys_rxrsp1flitpend[0];
    assign sys_cpu_chi_rxrsp1linkflit     = sys_rxrsp1linkflit[0];
    assign sys_cpu_chi_rxrsp1flitv        = sys_rxrsp1flitv[0];
    assign sys_cpu_chi_rxrsp1flit         = sys_rxrsp1flit[0];
    assign cb_rxrsp1lcrdv[0]             = cpu_sys_chi_rxrsp1lcrdv;
    assign cb_rxrsp1speclcrdv[0]         = cpu_sys_chi_rxrsp1speclcrdv;

    assign sys_cpu_chi_rxdatflitpend     = sys_rxdatflitpend[0];
    assign sys_cpu_chi_rxdatlinkflit     = sys_rxdatlinkflit[0];
    assign sys_cpu_chi_rxdatflitv        = sys_rxdatflitv[0];
    assign sys_cpu_chi_rxdatflit         = sys_rxdatflit[0];
    assign cb_rxdatlcrdv[0]              = cpu_sys_chi_rxdatlcrdv;
    assign cb_rxdatspeclcrdv[0]          = cpu_sys_chi_rxdatspeclcrdv;

    assign sys_cpu_chi_rxlinkactivereq   = sys_rxlinkactivereq;
    assign cb_rxlinkactiveack            = cpu_sys_chi_rxlinkactiveack;
    assign cb_txlinkactivereq            = cpu_sys_chi_txlinkactivereq;
    assign sys_cpu_chi_txlinkactiveack   = sys_txlinkactiveack;

    assign cb_txsactive                  = cpu_sys_chi_txsactive;

    assign chi_cpu_wakeup                = sys_rxlinkactivereq;

    assign chi_sclk_qdeny                = 1'b0;
    assign chi_sclk_qacceptn             = 1'b1;

    assign chi_sclk_qactive = cpu_sys_chi_txsactive;

    assign cb_syscoreq = cpm_syscoreq;

    assign sys_cpu_syscoack = sys_syscoack;

    assign sys_cpu_chi_rxsnp_wptr[RXSNP_FIFO_DEPTH-1:0]                          = {RXSNP_FIFO_DEPTH{1'b0}};
    assign sys_cpu_chi_rxsnp_fifo_data[RXSNP_FIFO_DEPTH*RXSNP_INT_FLIT_WIDTH-1:0]= {RXSNP_FIFO_DEPTH*RXSNP_INT_FLIT_WIDTH{1'b0}};
    assign sys_cpu_chi_rxrsp0_wptr[RXRSP_FIFO_DEPTH-1:0]                          = {RXRSP_FIFO_DEPTH{1'b0}};
    assign sys_cpu_chi_rxrsp0_fifo_data[RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0]= {RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH{1'b0}};
    assign sys_cpu_chi_rxrsp1_wptr[RXRSP_FIFO_DEPTH-1:0]                          = {RXRSP_FIFO_DEPTH{1'b0}};
    assign sys_cpu_chi_rxrsp1_fifo_data[RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0]= {RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH{1'b0}};
    assign sys_cpu_chi_rxdat_wptr[RXDAT_FIFO_DEPTH-1:0]                          = {RXDAT_FIFO_DEPTH{1'b0}};
    assign sys_cpu_chi_rxdat_fifo_data[RXDAT_FIFO_DEPTH*RXDAT_INT_FLIT_WIDTH-1:0]= {RXDAT_FIFO_DEPTH*RXDAT_INT_FLIT_WIDTH{1'b0}};
    assign sys_cpu_chi_txreq_rptr[TXREQ_FIFO_DEPTH-1:0]                          = {TXREQ_FIFO_DEPTH{1'b0}};
    assign sys_cpu_chi_txrsp_rptr[TXRSP_FIFO_DEPTH-1:0]                          = {TXRSP_FIFO_DEPTH{1'b0}};
    assign sys_cpu_chi_txdat_rptr[TXDAT_FIFO_DEPTH-1:0]                          = {TXDAT_FIFO_DEPTH{1'b0}};
    assign sys_cpu_chi_powerdown_qacceptn                                        = 1'b0;
    assign sys_cpu_chi_powerdown_qdeny                                           = 1'b0;
    assign sys_cpu_chi_fifo_ptr_reset_req                                        = 1'b0;
    assign sys_cpu_chi_fifo_ptr_reset_ack                                        = 1'b0;
    assign sys_cpu_chi_powerdown_qactive                                         = 1'b0;
    assign sys_cpu_chi_clk_qactive                                               = 1'b0;

  end
  endgenerate

  generate
    if( (DOUBLE_PUMPED == 0) || (ASYNC_BRIDGE == 0) ) begin:g_ndp_tie_off

      assign cb_txreqflitpend[1]           = 1'b0;
      assign cb_txreqlinkflit[1]           = 1'b0;
      assign cb_txreqflitv[1]              = 1'b0;
      assign cb_txreqflit[1]               = {TXREQ_CB_FLIT_WIDTH{1'b0}};

      assign cb_txdatflitpend[1]           = 1'b0;
      assign cb_txdatlinkflit[1]           = 1'b0;
      assign cb_txdatflitv[1]              = 1'b0;
      assign cb_txdatflit[1]               = {TXDAT_CB_FLIT_WIDTH{1'b0}};

      assign cb_rxrsp0lcrdv[1]              = 1'b0;
      assign cb_rxrsp0speclcrdv[1]          = 1'b0;

      assign cb_rxrsp1lcrdv[1]             = 1'b0;
      assign cb_rxrsp1speclcrdv[1]         = 1'b0;

      assign cb_rxdatlcrdv[1]              = 1'b0;
      assign cb_rxdatspeclcrdv[1]          = 1'b0;
    end
  endgenerate

endmodule 

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
