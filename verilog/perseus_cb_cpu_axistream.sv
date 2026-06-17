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

module perseus_cb_cpu_axistream
  import perseus_cb_pkg::*;
  #(
    parameter PERSEUS_AXI_SC_FIFO_WIDTH = (XPT_PEID_W+PKTID_W+TDATA_W+TLAST_W+TUSER_W),
    parameter PERSEUS_AXI_CS_FIFO_WIDTH = (XPT_PEID_W+PKTID_W+TDATA_W+TLAST_W+TUSER_W),
    parameter PERSEUS_AXI_SC_FIFO_DEPTH = 4,
    parameter PERSEUS_AXI_CS_FIFO_DEPTH = 4,
    parameter CMPXABLE                  = 0,
    parameter NUM_CMPXCORES             = 1,
    parameter NUM_CMPXPES               = 1,
    parameter SYNC_LEVELS               = 2
  ) (

  input  wire logic    clk,
  input  wire logic    reset_n,

  input  wire logic    dftcgen,
  input  wire logic    force_rcg_enable,

  output      xpt_axi_payld_t                       cb_sc_payld_o,
  output      logic                                 cb_sctvalid_o,
  input  wire logic                                 cpu_sctready_i,

  input  wire xpt_axi_payld_t                       cpu_cs_payld_i,
  input  wire logic                                 cpu_cstvalid_i,
  output      logic                                 cb_cstready_o,

  output      logic [PERSEUS_AXI_CS_FIFO_DEPTH-1:0]                           cpu_sys_cs_wptr_o,
  output      logic [PERSEUS_AXI_CS_FIFO_DEPTH*PERSEUS_AXI_CS_FIFO_WIDTH-1:0] cpu_sys_cs_fifo_data_o,
  input  wire logic [PERSEUS_AXI_CS_FIFO_DEPTH-1:0]                           sys_cpu_cs_rptr_i,

  input  wire logic [PERSEUS_AXI_SC_FIFO_DEPTH-1:0]                           sys_cpu_sc_wptr_i,
  input  wire logic [PERSEUS_AXI_SC_FIFO_DEPTH*PERSEUS_AXI_SC_FIFO_WIDTH-1:0] sys_cpu_sc_fifo_data_i,
  output      logic [PERSEUS_AXI_SC_FIFO_DEPTH-1:0]                           cpu_sys_sc_rptr_o,

  input  wire logic                               cpu_powerdown_qreqn_i,
  output      logic                               cpu_powerdown_qacceptn_o,
  output      logic                               cpu_powerdown_qdeny_o,
  output      logic                               cpu_powerdown_qactive_o,

  input  wire logic                               sys_powerdown_qreqn_i,
  output      logic                               sys_powerdown_qacceptn_o,
  output      logic                               sys_powerdown_qdeny_o,
  output      logic                               sys_powerdown_qactive_o,

  input  wire logic                               clk_qreqn_i,
  output      logic                               clk_qacceptn_o,
  output      logic                               clk_qdeny_o,
  output      logic                               clk_qactive_o,

  output      logic                               cpu_sys_powerdown_qreqn_o,
  input  wire logic                               sys_cpu_powerdown_qacceptn_i,
  input  wire logic                               sys_cpu_powerdown_qdeny_i,

  input  wire logic                               sys_cpu_fifo_ptr_reset_req_i,
  output      logic                               cpu_sys_fifo_ptr_reset_ack_o,

  output      logic                               cpu_sys_fifo_ptr_reset_req_o,
  input  wire logic                               sys_cpu_fifo_ptr_reset_ack_i,

  output      logic                               cpu_sys_clk_qactive_o,
  input  wire logic                               sys_cpu_powerdown_qactive_i,
  input  wire logic                               sys_cpu_clk_qactive_i,

  input  wire logic [NUM_CMPXCORES-1:0]            cpu_pmusnapshotack_i,
  output      logic [NUM_CMPXCORES-1:0]            cb_pmusnapshotreq_o,

  output      logic [NUM_CMPXCORES-1:0]           cb_eladisable_o,
  output      logic [NUM_CMPXCORES-1:0]           cb_dbgen_o,
  output      logic [NUM_CMPXCORES-1:0]           cb_spiden_o,
  output      logic [NUM_CMPXPES-1:0]             cb_nfiq_o,
  output      logic [NUM_CMPXPES-1:0]             cb_nirq_o,
  output      logic [NUM_CMPXPES-1:0]             cb_nvfiq_o,
  output      logic [NUM_CMPXPES-1:0]             cb_nvirq_o,

  input  wire logic [NUM_CMPXPES-1:0]             cpu_ntrbirq_i,
  input  wire logic [NUM_CMPXPES-1:0]             cpu_npmbirq_i,
  input  wire logic [NUM_CMPXPES-1:0]             cpu_ncommirq_i,
  input  wire logic [NUM_CMPXPES-1:0]             cpu_npmuirq_i,
  input  wire logic [NUM_CMPXPES-1:0]             cpu_nvcpumntirq_i,

  output      logic [NUM_CMPXCORES-1:0]      cb_dispblk_o,
  output      logic [NUM_CMPXCORES-1:0][3:0] cb_pdpstate_o,
  output      logic [NUM_CMPXCORES-1:0][1:0] cb_mpmmstate_o,
  output      logic [NUM_CMPXCORES-1:0]      cb_mpmmen_o,

  input  wire logic                               idle_sysclk_req_i,

  output      logic [NUM_CMPXCORES-1:0]           axist_dbgidle,
  output      logic [NUM_CMPXCORES-1:0]           axist_intfidle,

  input  wire logic [NUM_CMPXCORES-1:0]           idle_in_wfx_ret,
  input  wire logic [NUM_CMPXCORES-1:0]           idle_axist_off_noret,
  input  wire logic [NUM_CMPXCORES-1:0]           idle_axist_semioff_noret,
  input  wire logic [NUM_CMPXCORES-1:0]           idle_axist_dbgrecov,
  input  wire logic [NUM_CMPXCORES-1:0]           warmreset_core_logical
);

  logic                                  block_fifo_input_pwrdn;
  logic                                  block_fifo_output_pwrdn;
  logic                                  block_fifo_rx_qactive;
  logic                                  block_fifo_tx_qactive;
  logic                                  block_interface_cg;
  logic                                  fifo_reset_rptr;
  logic                                  fifo_reset_wptr;
  logic                                  in_qactive;
  logic                                  input_empty;
  logic                                  out_qactive;
  logic                                  powerdown_qacceptn;
  logic                                  powerdown_qdeny;
  logic                                  powerdown_qreqn;
  logic                                  rx_pend_unused;
  logic                                  rx_qactive;
  logic                                  rx_wptr_sync_zero;
  logic                                  tx_fifo_empty;
  logic                                  tx_qactive;
  logic                                  tx_rptr_sync_zero;
  logic                                  unused_clk_chi_wptr;
  logic                                  unused_cpu_sys_txsactive;
  logic                                  unused_linkactive_deactivate;
  logic                                  unused_linkactive_run;
  logic                                  unused_linkactive_stop;
  logic                                  unused_rxlinkactiveack;
  logic                                  unused_txlinkactivereq;
  logic                                  cs_ready;
  logic                                  cs_valid;
  xpt_axi_payld_t                        cs_payload;
  xpt_axi_payld_t                        sc_payload;
  logic                                  sc_valid;
  logic                                  sc_ready;


   perseus_cb_async_cpu_pwrctl #(
    .CHANNELS(1),
    .SYNC_LEVELS(SYNC_LEVELS)
   ) u_cpu_pwrctl (
     .clk                         ( clk ),
     .reset_n                     ( reset_n ),
     .dftcgen                     ( 1'b0 ), 
     .force_rcg_enable            ( 1'b0 ), 
     .clk_chi_wptr                ( unused_clk_chi_wptr ),
     .clk_qreqn                   ( clk_qreqn_i   ),
     .clk_qacceptn                ( clk_qacceptn_o),
     .clk_qdeny                   ( clk_qdeny_o   ),
     .clk_qactive                 ( clk_qactive_o ),
     .cpu_powerdown_qreqn         ( cpu_powerdown_qreqn_i ),
     .cpu_powerdown_qacceptn      ( cpu_powerdown_qacceptn_o ),
     .cpu_powerdown_qdeny         ( cpu_powerdown_qdeny_o ),
     .cpu_powerdown_qactive       ( cpu_powerdown_qactive_o ),
     .sys_powerdown_qreqn         ( sys_powerdown_qreqn_i ),
     .sys_powerdown_qacceptn      ( sys_powerdown_qacceptn_o ),
     .sys_powerdown_qdeny         ( sys_powerdown_qdeny_o ),
     .sys_powerdown_qactive       ( sys_powerdown_qactive_o ),
     .cpu_sys_powerdown_qreqn     ( cpu_sys_powerdown_qreqn_o ),
     .sys_cpu_powerdown_qacceptn  ( sys_cpu_powerdown_qacceptn_i ),
     .sys_cpu_powerdown_qdeny     ( sys_cpu_powerdown_qdeny_i ),
     .powerdown_qreqn             ( powerdown_qreqn ),
     .powerdown_qacceptn          ( powerdown_qacceptn ),
     .powerdown_qdeny             ( powerdown_qdeny ),
     .cpu_sys_clk_qactive         ( cpu_sys_clk_qactive_o),
     .sys_cpu_powerdown_qactive   ( sys_cpu_powerdown_qactive_i),
     .sys_cpu_clk_qactive         ( sys_cpu_clk_qactive_i),
     .block_interface_cg          ( block_interface_cg ),
     .in_qactive                  ( in_qactive  ),
     .tx_qactive                  ( tx_qactive  ),
     .rx_qactive                  ( rx_qactive  ),
     .out_qactive                 ( out_qactive ),
     .misc_qactive                ( 1'b0 ),
     .block_fifo_rx_qactive       ( block_fifo_rx_qactive ),
     .block_fifo_tx_qactive       ( block_fifo_tx_qactive ),
     .cpu_txsactive               ( 1'b0 ),
     .cpu_sys_txsactive           ( unused_cpu_sys_txsactive ),
     .idle_syscoh_handshake       ( 1'b0 ),
     .idle_sysclk_req             ( idle_sysclk_req_i ),
     .cpu_etmenabled              ( 1'b0 )
    );

  perseus_cb_async_tx_pwrdn #(
      .CHANNELS(1),
      .SYS_CHI(0),
      .SYNC_LEVELS(SYNC_LEVELS),
      .CPU_DOMAIN (1)
  ) u_tx_pwrdn (
     .clk                    ( clk ),
     .clk_g                  ( clk ),
     .reset_n                ( reset_n ),
     .powerdown_qreqn        ( powerdown_qreqn ),
     .powerdown_qacceptn     ( powerdown_qacceptn ),
     .powerdown_qdeny        ( powerdown_qdeny ),
     .input_empty            ( input_empty ),
     .tx_fifo_empty          ( tx_fifo_empty ),
     .rx_any_link_credits    ( 1'b0 ),
     .tx_rptr_sync_zero      ( tx_rptr_sync_zero ),
     .rx_pend                ( 1'b0 ),
     .block_fifo_input_pwrdn ( block_fifo_input_pwrdn ),
     .block_fifo_tx_qactive  ( block_fifo_tx_qactive),
     .fifo_reset_wptr        ( fifo_reset_wptr ),
     .fifo_ptr_reset_req     ( cpu_sys_fifo_ptr_reset_req_o ),
     .fifo_ptr_reset_ack     ( sys_cpu_fifo_ptr_reset_ack_i ),
     .txlinkactivereq        ( unused_txlinkactivereq ),
     .txlinkactiveack        ( 1'b0 ),
     .rxlinkactivereq        ( 1'b0 ),
     .rxlinkactiveack        ( unused_rxlinkactiveack ),
     .linkdeactivation_req   ( 1'b0 ),
     .force_linkdeactivation ( 1'b0 ),
     .linkactive_run         ( unused_linkactive_run ),
     .linkactive_stop        ( unused_linkactive_stop ),
     .linkactive_deactivate  ( unused_linkactive_deactivate ),
     .block_interface_cg     ( 1'b0 ),
     .block_interface_pwrdn  ( 1'b0 )
    );

  perseus_cb_async_rx_pwrdn #(
    .CHANNELS(1),
    .SYNC_LEVELS(SYNC_LEVELS),
    .CPU_DOMAIN (1)
  ) u_rx_pwrdn (
     .clk                     ( clk ),
     .reset_n                 ( reset_n ),
     .rx_wptr_sync_zero       ( rx_wptr_sync_zero ),
     .block_fifo_output_pwrdn ( block_fifo_output_pwrdn ),
     .block_fifo_rx_qactive   ( block_fifo_rx_qactive ),
     .fifo_reset_rptr         ( fifo_reset_rptr ),
     .fifo_ptr_reset_req      ( sys_cpu_fifo_ptr_reset_req_i ),
     .fifo_ptr_reset_ack      ( cpu_sys_fifo_ptr_reset_ack_o )
    );


  perseus_cb_axi_channel_async_tx #(
    .WIDTH       (PERSEUS_AXI_CS_FIFO_WIDTH),
    .DEPTH       (PERSEUS_AXI_CS_FIFO_DEPTH),
    .SYNC_LEVELS (SYNC_LEVELS),
    .CPU_DOMAIN  (1)
  ) u_cs_tx (
    .clk                    ( clk ),
    .reset_n                ( reset_n ),
    .dftcgen                ( dftcgen ),
    .avalid                 ( cs_valid ),
    .adata                  ( cs_payload ),
    .aready                 ( cs_ready ),
    .block_fifo_input_pwrdn ( block_fifo_input_pwrdn ),
    .block_interface_cg     ( 1'b0 ),   
    .input_empty            ( input_empty ),
    .tx_fifo_empty          ( tx_fifo_empty ),
    .tx_rptr_sync_zero      ( tx_rptr_sync_zero ),
    .fifo_reset_wptr        ( fifo_reset_wptr ),
    .tx_qactive             ( tx_qactive ),
    .in_qactive             ( in_qactive ),
    .force_rcg_enable       ( force_rcg_enable ),
    .wptr                   ( cpu_sys_cs_wptr_o[PERSEUS_AXI_CS_FIFO_DEPTH-1:0] ),
    .fifo_data              ( cpu_sys_cs_fifo_data_o[PERSEUS_AXI_CS_FIFO_DEPTH*PERSEUS_AXI_CS_FIFO_WIDTH-1:0] ),
    .rptr                   ( sys_cpu_cs_rptr_i[PERSEUS_AXI_CS_FIFO_DEPTH-1:0] )
  );

  perseus_cb_axi_channel_async_rx #(
    .WIDTH       (PERSEUS_AXI_SC_FIFO_WIDTH),
    .DEPTH       (PERSEUS_AXI_SC_FIFO_DEPTH),
    .SYNC_LEVELS (SYNC_LEVELS),
    .CPU_DOMAIN  (1)
  ) u_sc_rx (
    .clk                     ( clk ),
    .reset_n                 ( reset_n ),
    .dftcgen                 ( dftcgen ),
    .avalid                  ( sc_valid ),
    .adata                   ( sc_payload ),
    .aready                  ( sc_ready ),
    .block_interface_cg      ( block_interface_cg),
    .block_fifo_output_pwrdn ( block_fifo_output_pwrdn),
    .fifo_reset_rptr         ( fifo_reset_rptr),
    .rx_wptr_sync_zero       ( rx_wptr_sync_zero),
    .rx_qactive              ( rx_qactive ),
    .out_qactive             ( out_qactive ),
    .force_rcg_enable        ( force_rcg_enable ),
    .wptr                    ( sys_cpu_sc_wptr_i[PERSEUS_AXI_SC_FIFO_DEPTH-1:0] ),
    .fifo_data               ( sys_cpu_sc_fifo_data_i[PERSEUS_AXI_SC_FIFO_DEPTH*PERSEUS_AXI_SC_FIFO_WIDTH-1:0] ),
    .rptr                    ( cpu_sys_sc_rptr_o[PERSEUS_AXI_SC_FIFO_DEPTH-1:0] ),
    .rx_pend                 ( rx_pend_unused )
  );

  perseus_cb_axistream_cpu_ctl #(
    .CMPXABLE               ( CMPXABLE      ),
    .NUM_CMPXCORES          ( NUM_CMPXCORES ),
    .NUM_CMPXPES            ( NUM_CMPXPES   ),
    .SYNC_LEVELS            ( SYNC_LEVELS   )
  ) u_cpu_ctl (
    .clk                    ( clk         ),
    .reset_n                ( reset_n     ),

    .cpu_pmusnapshotack_i   ( cpu_pmusnapshotack_i ),
    .cb_pmusnapshotreq_o    ( cb_pmusnapshotreq_o  ),

    .cpu_ntrbirq_i          ( cpu_ntrbirq_i    [NUM_CMPXPES-1:0] ),
    .cpu_npmbirq_i          ( cpu_npmbirq_i    [NUM_CMPXPES-1:0] ),
    .cpu_ncommirq_i         ( cpu_ncommirq_i   [NUM_CMPXPES-1:0] ),
    .cpu_npmuirq_i          ( cpu_npmuirq_i    [NUM_CMPXPES-1:0] ),
    .cpu_nvcpumntirq_i      ( cpu_nvcpumntirq_i[NUM_CMPXPES-1:0] ),

    .cb_dispblk_o           ( cb_dispblk_o   [NUM_CMPXCORES-1:0] ),
    .cb_pdpstate_o          ( cb_pdpstate_o  [NUM_CMPXCORES-1:0] ),
    .cb_mpmmstate_o         ( cb_mpmmstate_o [NUM_CMPXCORES-1:0] ),
    .cb_mpmmen_o            ( cb_mpmmen_o    [NUM_CMPXCORES-1:0] ),
    .cb_eladisable_o        ( cb_eladisable_o[NUM_CMPXCORES-1:0] ),
    .cb_dbgen_o             ( cb_dbgen_o     [NUM_CMPXCORES-1:0] ),
    .cb_spiden_o            ( cb_spiden_o    [NUM_CMPXCORES-1:0] ),
    .cb_nfiq_o              ( cb_nfiq_o      [NUM_CMPXPES-1:0]   ),
    .cb_nirq_o              ( cb_nirq_o      [NUM_CMPXPES-1:0]   ),
    .cb_nvfiq_o             ( cb_nvfiq_o     [NUM_CMPXPES-1:0]   ),
    .cb_nvirq_o             ( cb_nvirq_o     [NUM_CMPXPES-1:0]   ),

    .cs_payld_i             ( cpu_cs_payld_i                     ),
    .cs_tvalid_i            ( cpu_cstvalid_i                     ),
    .cs_tready_o            ( cb_cstready_o                      ),

    .cs_tready_i            ( cs_ready                           ),
    .cs_tvalid_o            ( cs_valid                           ),
    .cs_payld_o             ( cs_payload                         ),

    .sc_payld_i             ( sc_payload                         ),
    .sc_tvalid_i            ( sc_valid                           ),
    .sc_tready_o            ( sc_ready                           ),

    .sc_tready_i            ( cpu_sctready_i                     ),
    .sc_tvalid_o            ( cb_sctvalid_o                      ),
    .sc_payld_o             ( cb_sc_payld_o                      ),

    .axist_dbgidle          ( axist_dbgidle                      ),
    .axist_intfidle         ( axist_intfidle                     ),

    .idle_in_wfx_ret        ( idle_in_wfx_ret                    ),
    .idle_axist_off_noret   ( idle_axist_off_noret               ),
    .idle_axist_semioff_noret( idle_axist_semioff_noret          ),
    .idle_axist_dbgrecov     ( idle_axist_dbgrecov               ),
    .warmreset_core_logical ( warmreset_core_logical             )
  );


endmodule

`define PERSEUS_AXI_UNDEFINE
`undef  PERSEUS_AXI_UNDEFINE
