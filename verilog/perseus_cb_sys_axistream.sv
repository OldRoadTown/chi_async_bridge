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

module perseus_cb_sys_axistream
  import perseus_cb_pkg::*;
  #(
  parameter PERSEUS_AXI_SC_FIFO_WIDTH = (XPT_PEID_W+PKTID_W+TDATA_W+TLAST_W+TUSER_W),
  parameter PERSEUS_AXI_CS_FIFO_WIDTH = (XPT_PEID_W+PKTID_W+TDATA_W+TLAST_W+TUSER_W),
  parameter PERSEUS_AXI_SC_FIFO_DEPTH = 4,
  parameter PERSEUS_AXI_CS_FIFO_DEPTH = 4,
  parameter NUM_CMPXCORES             = 1,
  parameter NUM_CMPXPES               = 1,
  parameter SYNC_LEVELS               = 2
  ) (

  input  wire logic                               clk,
  input  wire logic                               reset_n,

  input  wire logic                               sys_dftcgen,

  input  wire logic                              sys_clkqreqn_i,
  output      logic                              cb_clkqacceptn_o,
  output      logic                              cb_clkqdeny_o,
  output      logic                              cb_clkqactive_o,

  input  wire xpt_axi_payld_t                    sys_sc_payld_i,
  input  wire logic                              sys_sctvalid_i,
  output      logic                              cb_sctready_o,

  output      xpt_axi_payld_t                    cb_cs_payld_o,
  output      logic                              cb_cstvalid_o,
  input  wire logic                              sys_cstready_i,

  input  wire logic                              sys_sctwakeup_i,
  output      logic                              cb_cstwakeup_o,

  input  wire logic [PERSEUS_AXI_CS_FIFO_DEPTH-1:0]                           cpu_sys_cs_wptr_i,
  input  wire logic [PERSEUS_AXI_CS_FIFO_DEPTH*PERSEUS_AXI_CS_FIFO_WIDTH-1:0] cpu_sys_cs_fifo_data_i,
  output      logic [PERSEUS_AXI_CS_FIFO_DEPTH-1:0]                           sys_cpu_cs_rptr_o,

  output      logic [PERSEUS_AXI_SC_FIFO_DEPTH-1:0]                           sys_cpu_sc_wptr_o,
  output      logic [PERSEUS_AXI_SC_FIFO_DEPTH*PERSEUS_AXI_SC_FIFO_WIDTH-1:0] sys_cpu_sc_fifo_data_o,
  input  wire logic [PERSEUS_AXI_SC_FIFO_DEPTH-1:0]                           cpu_sys_sc_rptr_i,

  input  wire logic                                 cpu_sys_powerdown_qreqn_i,
  output      logic                                 sys_cpu_powerdown_qacceptn_o,
  output      logic                                 sys_cpu_powerdown_qdeny_o,

  output      logic                                 sys_cpu_fifo_ptr_reset_req_o,
  input  wire logic                                 cpu_sys_fifo_ptr_reset_ack_i,

  input  wire logic                                 cpu_sys_fifo_ptr_reset_req_i,
  output      logic                                 sys_cpu_fifo_ptr_reset_ack_o,

  input  wire logic                                 cpu_sys_clk_qactive_i,
  output      logic                                 sys_cpu_powerdown_qactive_o,
  output      logic                                 sys_cpu_clk_qactive_o,

  output      logic                                 cpu_wakeup_o,

  input  wire logic [NUM_CMPXPES-1:0]               tm_ncnthpirq_i,
  input  wire logic [NUM_CMPXPES-1:0]               tm_ncnthvirq_i,
  input  wire logic [NUM_CMPXPES-1:0]               tm_ncnthpsirq_i,
  input  wire logic [NUM_CMPXPES-1:0]               tm_ncnthvsirq_i,
  input  wire logic [NUM_CMPXPES-1:0]               tm_ncntpnsirq_i,
  input  wire logic [NUM_CMPXPES-1:0]               tm_ncntpsirq_i,
  input  wire logic [NUM_CMPXPES-1:0]               tm_ncntvirq_i,

  output      logic [NUM_CMPXPES-1:0]               axis_fiq_o ,
  output      logic [NUM_CMPXPES-1:0]               axis_irq_o ,
  output      logic [NUM_CMPXPES-1:0]               axis_vfiq_o,
  output      logic [NUM_CMPXPES-1:0]               axis_virq_o,

  input  wire xpt_sri_resp_t [NUM_CMPXPES-1:0]      tm_axis_sriresp_i,
  output      xpt_sri_req_t  [NUM_CMPXPES-1:0]      axis_tm_srireq_o,

  input  wire logic [NUM_CMPXCORES-1:0]             cpm_axist_off_noret,
  input  wire logic [NUM_CMPXCORES-1:0]             cpm_axist_semioff_noret,

  input  wire logic [NUM_CMPXCORES-1:0]             sysreset_core_logical
);

  logic           block_fifo_input_pwrdn;
  logic           block_fifo_output_pwrdn;
  logic           block_fifo_rx_qactive;
  logic           block_fifo_tx_qactive;
  logic           block_interface_cg;
  logic           clk_p;
  logic           fifo_reset_rptr;
  logic           fifo_reset_wptr;
  logic           force_rcg_enable;
  logic           in_qactive;
  logic           input_empty;
  logic           out_qactive;
  logic           powerdown_qacceptn;
  logic           powerdown_qdeny;
  logic           powerdown_qreqn;
  logic           rx_pend_unused;
  logic           rx_qactive;
  logic           rx_wptr_sync_zero;
  logic           tx_fifo_empty;
  logic           tx_qactive;
  logic           tx_rptr_sync_zero;
  logic           unused_cb_syscoreq;
  logic           unused_cb_txsactive;
  logic           unused_linkactive_deactivate;
  logic           unused_linkactive_run;
  logic           unused_linkactive_stop;
  logic           unused_linkdeactivation_req;
  logic           unused_rxlinkactiveack;
  logic           unused_sys_cpu_syscoack;
  logic           unused_txlinkactivereq;
  logic           cs_valid;
  xpt_axi_payld_t cs_payload;
  logic           cs_ready;
  logic           sc_valid;
  xpt_axi_payld_t sc_payload;
  logic           sc_ready;

  assign cb_cstwakeup_o = cb_cstvalid_o;


  perseus_cb_async_sys_pwrctl #(
    .CHANNELS(1),
    .SYS_CHI (0),
    .SYNC_LEVELS(SYNC_LEVELS)
  ) u_sys_pwrctl (
    .clk                        ( clk ),
    .clk_p                      ( clk_p ),
    .dftcgen                    ( sys_dftcgen ),
    .reset_n                    ( reset_n ),
    .cpu_sys_powerdown_qreqn    ( cpu_sys_powerdown_qreqn_i ),
    .sys_cpu_powerdown_qacceptn ( sys_cpu_powerdown_qacceptn_o ),
    .sys_cpu_powerdown_qdeny    ( sys_cpu_powerdown_qdeny_o ),
    .cpu_sys_clk_qactive        ( cpu_sys_clk_qactive_i ),
    .sys_cpu_powerdown_qactive  ( sys_cpu_powerdown_qactive_o ),
    .sys_cpu_clk_qactive        ( sys_cpu_clk_qactive_o ),
    .clust_clk_qactive          ( sys_sctwakeup_i ),
    .cpu_wakeup                 ( cpu_wakeup_o),
    .linkactive_stop            ( 1'b0 ),
    .linkdeactivation_req       ( unused_linkdeactivation_req ),
    .powerdown_qreqn            ( powerdown_qreqn ),
    .powerdown_qacceptn         ( powerdown_qacceptn ),
    .powerdown_qdeny            ( powerdown_qdeny ),
    .clk_qreqn                  ( sys_clkqreqn_i ),
    .clk_qacceptn               ( cb_clkqacceptn_o ),
    .clk_qdeny                  ( cb_clkqdeny_o ),
    .clk_qactive                ( cb_clkqactive_o ),
    .block_interface_cg         ( block_interface_cg),
    .in_qactive                 ( in_qactive),
    .tx_qactive                 ( tx_qactive),
    .rx_qactive                 ( rx_qactive),
    .out_qactive                ( out_qactive),
    .misc_qactive               ( 1'b0 ),
    .block_fifo_rx_qactive      ( block_fifo_rx_qactive),
    .block_fifo_tx_qactive      ( block_fifo_tx_qactive),
    .cb_txsactive               ( unused_cb_txsactive),
    .cpu_sys_txsactive          ( 1'b0 ),
    .cpm_syscoreq               ( 1'b0 ),
    .cb_syscoreq                ( unused_cb_syscoreq ),
    .sys_syscoack               ( 1'b0 ),
    .sys_cpu_syscoack           ( unused_sys_cpu_syscoack ),
    .force_rcg_enable           ( force_rcg_enable )
  );

  perseus_cb_async_tx_pwrdn #(
    .CHANNELS(1),
    .SYS_CHI(0),
    .SYNC_LEVELS(SYNC_LEVELS),
    .CPU_DOMAIN (0)
  ) u_tx_pwrdn (
    .clk                   ( clk ),
    .clk_g                 ( clk_p ),
    .reset_n               ( reset_n ),
    .powerdown_qreqn       ( powerdown_qreqn),
    .powerdown_qacceptn    ( powerdown_qacceptn ),
    .powerdown_qdeny       ( powerdown_qdeny ),
    .input_empty           ( input_empty ),
    .tx_fifo_empty         ( tx_fifo_empty ),
    .tx_rptr_sync_zero     ( tx_rptr_sync_zero ),
    .rx_any_link_credits   ( 1'b0 ),
    .rx_pend               ( 1'b0 ),
    .block_fifo_input_pwrdn( block_fifo_input_pwrdn ),
    .block_fifo_tx_qactive (block_fifo_tx_qactive),
    .fifo_reset_wptr       ( fifo_reset_wptr ),
    .fifo_ptr_reset_req    ( sys_cpu_fifo_ptr_reset_req_o ),
    .fifo_ptr_reset_ack    ( cpu_sys_fifo_ptr_reset_ack_i ),
    .txlinkactivereq       ( unused_txlinkactivereq ),
    .txlinkactiveack       ( 1'b0 ),
    .rxlinkactivereq       ( 1'b0 ),
    .rxlinkactiveack       ( unused_rxlinkactiveack ),
    .linkdeactivation_req  ( 1'b0 ),
    .force_linkdeactivation( 1'b0 ),
    .linkactive_run        ( unused_linkactive_run ),
    .linkactive_stop       ( unused_linkactive_stop ),
    .linkactive_deactivate ( unused_linkactive_deactivate ),
    .block_interface_cg    ( 1'b0 ),
    .block_interface_pwrdn ( 1'b0 )
  );

  perseus_cb_async_rx_pwrdn #(
    .CHANNELS(1),
    .SYNC_LEVELS(SYNC_LEVELS),
    .CPU_DOMAIN (0)
  ) u_rx_pwrdn (
    .clk                     ( clk ),
    .reset_n                 ( reset_n ),
    .rx_wptr_sync_zero       ( rx_wptr_sync_zero ),
    .block_fifo_output_pwrdn ( block_fifo_output_pwrdn ),
    .block_fifo_rx_qactive   ( block_fifo_rx_qactive),
    .fifo_reset_rptr         ( fifo_reset_rptr ),
    .fifo_ptr_reset_req      ( cpu_sys_fifo_ptr_reset_req_i ),
    .fifo_ptr_reset_ack      ( sys_cpu_fifo_ptr_reset_ack_o )
  );


  perseus_cb_axi_channel_async_rx #(
    .WIDTH      (PERSEUS_AXI_CS_FIFO_WIDTH),
    .DEPTH      (PERSEUS_AXI_CS_FIFO_DEPTH),
    .SYNC_LEVELS(SYNC_LEVELS),
    .CPU_DOMAIN (0)
  ) u_cs_rx (
    .clk                     ( clk ),
    .reset_n                 ( reset_n ),
    .dftcgen                 ( sys_dftcgen ),
    .avalid                  ( cs_valid ),
    .adata                   ( cs_payload ),
    .aready                  ( cs_ready ),
    .block_interface_cg      ( block_interface_cg),
    .block_fifo_output_pwrdn ( block_fifo_output_pwrdn),
    .fifo_reset_rptr         ( fifo_reset_rptr),
    .rx_wptr_sync_zero       ( rx_wptr_sync_zero),
    .rx_qactive              ( rx_qactive ),
    .out_qactive             ( out_qactive ),
    .force_rcg_enable        ( force_rcg_enable ),
    .wptr                    ( cpu_sys_cs_wptr_i[PERSEUS_AXI_CS_FIFO_DEPTH-1:0] ),
    .fifo_data               ( cpu_sys_cs_fifo_data_i[PERSEUS_AXI_CS_FIFO_DEPTH*PERSEUS_AXI_CS_FIFO_WIDTH-1:0] ),
    .rptr                    ( sys_cpu_cs_rptr_o[PERSEUS_AXI_CS_FIFO_DEPTH-1:0] ),
    .rx_pend                 ( rx_pend_unused )
  );

  perseus_cb_axi_channel_async_tx #(
    .WIDTH      (PERSEUS_AXI_SC_FIFO_WIDTH),
    .DEPTH      (PERSEUS_AXI_SC_FIFO_DEPTH),
    .SYNC_LEVELS(SYNC_LEVELS),
    .CPU_DOMAIN (0)
  ) u_sc_tx (
    .clk                    ( clk ),
    .reset_n                ( reset_n ),
    .dftcgen                ( sys_dftcgen ),
    .avalid                 ( sc_valid ),
    .adata                  ( sc_payload ),
    .aready                 ( sc_ready ),
    .block_fifo_input_pwrdn ( block_fifo_input_pwrdn ),
    .block_interface_cg     ( block_interface_cg ),
    .input_empty            ( input_empty ),
    .tx_fifo_empty          ( tx_fifo_empty ),
    .tx_rptr_sync_zero      ( tx_rptr_sync_zero ),
    .fifo_reset_wptr        ( fifo_reset_wptr ),
    .tx_qactive             ( tx_qactive ),
    .in_qactive             ( in_qactive ),
    .force_rcg_enable       ( force_rcg_enable ),
    .wptr                   ( sys_cpu_sc_wptr_o[PERSEUS_AXI_SC_FIFO_DEPTH-1:0] ),
    .fifo_data              ( sys_cpu_sc_fifo_data_o[PERSEUS_AXI_SC_FIFO_DEPTH*PERSEUS_AXI_SC_FIFO_WIDTH-1:0] ),
    .rptr                   ( cpu_sys_sc_rptr_i[PERSEUS_AXI_SC_FIFO_DEPTH-1:0] )
  );

  perseus_cb_axistream_sys_ctl #(
    .NUM_CMPXCORES          ( NUM_CMPXCORES ),
    .NUM_CMPXPES            ( NUM_CMPXPES   ),
    .SYNC_LEVELS            ( SYNC_LEVELS   )
  ) u_sys_ctl (
    .clk                    ( clk         ),
    .reset_n                ( reset_n     ),

    .tm_ncnthpirq_i         ( tm_ncnthpirq_i[NUM_CMPXPES-1:0]       ),
    .tm_ncnthvirq_i         ( tm_ncnthvirq_i[NUM_CMPXPES-1:0]       ),
    .tm_ncnthpsirq_i        ( tm_ncnthpsirq_i[NUM_CMPXPES-1:0]      ),
    .tm_ncnthvsirq_i        ( tm_ncnthvsirq_i[NUM_CMPXPES-1:0]      ),
    .tm_ncntpnsirq_i        ( tm_ncntpnsirq_i[NUM_CMPXPES-1:0]      ),
    .tm_ncntpsirq_i         ( tm_ncntpsirq_i[NUM_CMPXPES-1:0]       ),
    .tm_ncntvirq_i          ( tm_ncntvirq_i[NUM_CMPXPES-1:0]        ),

    .axis_fiq_o             ( axis_fiq_o [NUM_CMPXPES-1:0] ),
    .axis_irq_o             ( axis_irq_o [NUM_CMPXPES-1:0] ),
    .axis_vfiq_o            ( axis_vfiq_o[NUM_CMPXPES-1:0] ),
    .axis_virq_o            ( axis_virq_o[NUM_CMPXPES-1:0] ),

    .axis_tm_srireq_o       ( axis_tm_srireq_o[NUM_CMPXCORES-1:0]   ),
    .tm_axis_sriresp_i      ( tm_axis_sriresp_i[NUM_CMPXCORES-1:0]  ),

    .cs_payld_i             ( cs_payload                            ),
    .cs_tvalid_i            ( cs_valid                              ),
    .cs_tready_o            ( cs_ready                              ),

    .cs_tready_i            ( sys_cstready_i                        ),
    .cs_tvalid_o            ( cb_cstvalid_o                         ),
    .cs_payld_o             ( cb_cs_payld_o                         ),

    .sc_payld_i             ( sys_sc_payld_i                        ),
    .sc_tvalid_i            ( sys_sctvalid_i                        ),
    .sc_tready_o            ( cb_sctready_o                         ),

    .sc_tready_i            ( sc_ready                              ),
    .sc_tvalid_o            ( sc_valid                              ),
    .sc_payld_o             ( sc_payload                            ),

    .cpm_axist_off_noret    ( cpm_axist_off_noret[NUM_CMPXCORES-1:0]),
    .cpm_axist_semioff_noret( cpm_axist_semioff_noret[NUM_CMPXCORES-1:0]),
    .sysreset_core_logical  ( sysreset_core_logical[NUM_CMPXCORES-1:0] )
  );

endmodule

`define PERSEUS_AXI_UNDEFINE
`undef  PERSEUS_AXI_UNDEFINE
