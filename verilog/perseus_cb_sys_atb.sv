//-----------------------------------------------------------------------------
// The confidential and proprietary information contained in this file may
// only be used by a person authorised under and to the extent permitted
// by a subsisting licensing agreement from Arm Limited or its affiliates.
//
//            (C) COPYRIGHT 2015-2022 Arm Limited or its affiliates.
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

module perseus_cb_sys_atb `PERSEUS_CB_SYS_ATB_PARAM_DECL
(

  input wire                               atclk,
  input wire                               natreset,

  input wire                               sys_dftcgen,

  input wire                               sys_atclkqreqn,
  output wire                              cb_atclkqacceptn,
  output wire                              cb_atclkqdeny,
  output wire                              cb_atclkqactive,



  input wire                                    sys_atready,
  output wire  [PERSEUS_CB_ATB_DATA_WIDTH-1:0]  cb_atdata,
  output wire  [PERSEUS_CB_ATB_BYTES_WIDTH-1:0] cb_atbytes,
  output wire  [PERSEUS_CB_ATB_ID_WIDTH-1:0]    cb_atid,
  output wire                                   cb_atvalid,
  output wire                                   cb_atwakeup,
  input wire                                    sys_afvalid,
  output wire                                   cb_afready,
  input wire                                    sys_syncreq,


  input wire [PERSEUS_CB_ATB_FIFO_DEPTH-1:0]                           cpu_sys_atb_wptr,
  input wire [PERSEUS_CB_ATB_FIFO_WIDTH*PERSEUS_CB_ATB_FIFO_DEPTH-1:0] cpu_sys_atb_fifo_data,
  output wire[PERSEUS_CB_ATB_FIFO_DEPTH-1:0]                           sys_cpu_atb_rptr,
  output wire                                                          sys_cpu_atb_flushreq,
  input wire                                                           cpu_sys_atb_flushack,
  input wire                                                           cpu_sys_atb_flushen,

  output wire                                                          sys_cpu_atb_syncreq_req,
  input wire                                                           cpu_sys_atb_syncreq_ack,
  input wire                               cpu_sys_atb_powerdown_qreqn,
  output wire                              sys_cpu_atb_powerdown_qacceptn,
  output wire                              sys_cpu_atb_powerdown_qdeny,

  input wire                               cpu_sys_atb_fifo_ptr_reset_req,
  output wire                              sys_cpu_atb_fifo_ptr_reset_ack,

  input wire                               cpu_sys_atb_clk_qactive,
  output wire                              sys_cpu_atb_powerdown_qactive

);







  wire                                   atclk_g;
  wire                                   atclk_p;
  wire                                   block_fifo_output_pwrdn;
  wire                                   block_fifo_rx_qactive;
  wire                                   block_interface_cg;
  wire                                   disable_syncreq;
  wire                                   fifo_reset_rptr;
  wire                                   flush_hs_idle;
  wire                                   flush_slv_qactive;
  wire                                   flush_syncreq_idle;
  wire                                   force_rcg_enable;
  wire                                   misc_qactive;
  wire                                   out_qactive;
  wire [(PERSEUS_CB_ATB_FIFO_WIDTH-1):0] payload0;
  wire                                   pend;
  reg                                    powerdown_qacceptn;
  wire                                   powerdown_qacceptn_ns;
  wire                                   powerdown_qdeny;
  wire                                   powerdown_qreqn;
  wire                                   rcg_en;
  wire                                   ready;
  wire                                   rx_qactive;
  wire                                   rx_wptr_sync_zero;
  wire                                   syncreq_slv_fsm_idle;
  wire                                   syncreq_slv_qactive;
  wire                                   unused_cb_syscoreq;
  wire                                   unused_cb_txsactive;
  wire                                   unused_cpu_wakeup;
  wire                                   unused_linkdeactivation_req;
  wire                                   unused_rx_pend;
  wire                                   unused_sys_cpu_clk_qactive;
  wire                                   unused_sys_cpu_syscoack;
  wire [1:0]                             valid;



  assign cb_atwakeup = cb_atvalid;



  perseus_cb_async_rx #(.WIDTH       (PERSEUS_CB_ATB_FIFO_WIDTH),
                        .DEPTH       (PERSEUS_CB_ATB_FIFO_DEPTH),
                        .SYNC_LEVELS (SYS_SYNC_LEVELS),
                        .CPU_DOMAIN  (0)) u_rx (
    .clk_rx             ( atclk_g ),
    .clk_wptr           ( atclk ),
    .clk_fr             ( atclk ),
    .reset_n            ( natreset ),
    .block_interface_cg     ( block_interface_cg ),
    .block_fifo_output_pwrdn  ( block_fifo_output_pwrdn ),
    .rx_wptr_sync_zero  ( rx_wptr_sync_zero ),
    .fifo_reset_rptr    ( fifo_reset_rptr),
    .rx_qactive         ( rx_qactive ),
    .rx_pend            ( unused_rx_pend ),
    .pend               ( pend ),
    .valid              ( valid[1:0] ),
    .payload0           ( payload0[PERSEUS_CB_ATB_FIFO_WIDTH-1:0] ),
    .payload1           (  ),
    .ready              ( {1'b0, ready} ),
    .spec_ready         ( 2'b00 ), 
    .wptr               ( cpu_sys_atb_wptr[PERSEUS_CB_ATB_FIFO_DEPTH-1:0] ),
    .rptr               ( sys_cpu_atb_rptr[PERSEUS_CB_ATB_FIFO_DEPTH-1:0] ),
    .fifo_data          ( cpu_sys_atb_fifo_data[PERSEUS_CB_ATB_FIFO_WIDTH*PERSEUS_CB_ATB_FIFO_DEPTH-1:0] )
  );



  perseus_cb_async_atb_out #( .ATB_DATA_WIDTH  (PERSEUS_CB_ATB_DATA_WIDTH ),
                              .ATB_BYTES_WIDTH (PERSEUS_CB_ATB_BYTES_WIDTH),
                              .ATB_ID_WIDTH    (PERSEUS_CB_ATB_ID_WIDTH   ),
                              .ATB_FIFO_WIDTH  (PERSEUS_CB_ATB_FIFO_WIDTH ),
                              .SYNC_LEVELS     (SYS_SYNC_LEVELS))
  u_atb_out (
    .clk                ( atclk_g ),
    .clk_fr             ( atclk ),
    .reset_n            ( natreset ),
    .valid              ( valid[0] ),
    .payload            ( payload0[PERSEUS_CB_ATB_FIFO_WIDTH-1:0] ),
    .ready              ( ready ),
    .flushreq           ( sys_cpu_atb_flushreq ),
    .flushack           ( cpu_sys_atb_flushack ),
    .flushen            ( cpu_sys_atb_flushen ),
    .block_interface_cg ( block_interface_cg ),
    .out_qactive        ( out_qactive),
    .flush_slv_qactive  ( flush_slv_qactive),
    .flush_hs_idle      ( flush_hs_idle ),
    .atready            ( sys_atready),
    .atdata             ( cb_atdata[PERSEUS_CB_ATB_DATA_WIDTH-1:0]),
    .atbytes            ( cb_atbytes[PERSEUS_CB_ATB_BYTES_WIDTH-1:0]),
    .atid               ( cb_atid[PERSEUS_CB_ATB_ID_WIDTH-1:0]),
    .atvalid            ( cb_atvalid),
    .afvalid            ( sys_afvalid),
    .afready            ( cb_afready)
  );




  perseus_cb_async_event_slave #(
    .SYNC_LEVELS (SYS_SYNC_LEVELS),
    .CPU_DOMAIN (0)
  ) u_perseus_cb_async_atb_syncreq_slave
  (
     .clk                 (atclk_g),
     .reset_n             (natreset),
     .events              (sys_syncreq),
     .event_async_req     (sys_cpu_atb_syncreq_req),
     .event_async_ack     (cpu_sys_atb_syncreq_ack),
     .event_slv_qactive   (syncreq_slv_qactive),
     .event_slv_fsm_idle  (syncreq_slv_fsm_idle),
     .block_activity      (disable_syncreq),
     .stall               (1'b0)
  );



  perseus_cb_async_sys_pwrctl #(
                             .CHANNELS(1),
                             .SYS_CHI (0),
                             .SYNC_LEVELS(SYS_SYNC_LEVELS)) u_sys_pwrctl
    (
     .clk                  ( atclk ),
     .clk_p                ( atclk_p ),
     .reset_n              ( natreset ),
     .dftcgen              ( sys_dftcgen ),
     .cpu_sys_powerdown_qreqn      ( cpu_sys_atb_powerdown_qreqn ),
     .sys_cpu_powerdown_qacceptn   ( sys_cpu_atb_powerdown_qacceptn ),
     .sys_cpu_powerdown_qdeny      ( sys_cpu_atb_powerdown_qdeny ),
     .cpu_sys_clk_qactive          ( cpu_sys_atb_clk_qactive ),
     .sys_cpu_powerdown_qactive    ( sys_cpu_atb_powerdown_qactive ),
     .sys_cpu_clk_qactive          ( unused_sys_cpu_clk_qactive ),
     .cpu_wakeup                   ( unused_cpu_wakeup ),
     .clust_clk_qactive            ( 1'b0 ), 
     .powerdown_qreqn      ( powerdown_qreqn ),
     .powerdown_qacceptn   ( powerdown_qacceptn ),
     .powerdown_qdeny      ( powerdown_qdeny ),
     .clk_qreqn            ( sys_atclkqreqn ),
     .clk_qacceptn         ( cb_atclkqacceptn ),
     .clk_qdeny            ( cb_atclkqdeny ),
     .clk_qactive          ( cb_atclkqactive ),
     .block_interface_cg   ( block_interface_cg ),
     .linkdeactivation_req ( unused_linkdeactivation_req ),
     .linkactive_stop      ( 1'b0),       
     .in_qactive           ( 1'b0),       
     .tx_qactive           ( 1'b0),       
     .rx_qactive           ( rx_qactive),
     .out_qactive          ( out_qactive ),
     .misc_qactive         ( misc_qactive ),
     .block_fifo_rx_qactive (block_fifo_rx_qactive),
     .block_fifo_tx_qactive (1'b0), 
     .cb_txsactive         ( unused_cb_txsactive ),
     .cpu_sys_txsactive    ( 1'b0 ),
     .cpm_syscoreq         ( 1'b0 ),
     .cb_syscoreq          ( unused_cb_syscoreq ),
     .sys_syscoack         ( 1'b0 ),
     .sys_cpu_syscoack     ( unused_sys_cpu_syscoack  ),
     .force_rcg_enable     ( force_rcg_enable )

   );

  assign misc_qactive = flush_slv_qactive | syncreq_slv_qactive;

  perseus_cb_async_rx_pwrdn #(.CHANNELS(1),
                              .SYNC_LEVELS(SYS_SYNC_LEVELS),
                              .CPU_DOMAIN (0)) u_atb_rx_pwrdn
    (
     .clk                         ( atclk ),
     .reset_n                     ( natreset ),
     .rx_wptr_sync_zero           ( rx_wptr_sync_zero ),
     .block_fifo_output_pwrdn     ( block_fifo_output_pwrdn ),
     .block_fifo_rx_qactive       ( block_fifo_rx_qactive),
     .fifo_reset_rptr             ( fifo_reset_rptr ),
     .fifo_ptr_reset_req          ( cpu_sys_atb_fifo_ptr_reset_req ),
     .fifo_ptr_reset_ack          ( sys_cpu_atb_fifo_ptr_reset_ack )
    );


  assign disable_syncreq = ~powerdown_qreqn | block_interface_cg;


  assign flush_syncreq_idle = syncreq_slv_fsm_idle & flush_hs_idle;

  assign powerdown_qacceptn_ns = (~flush_syncreq_idle &  powerdown_qacceptn) | powerdown_qreqn;


  always_ff @(posedge atclk_p or negedge natreset)
    if (~natreset)
      powerdown_qacceptn <= 1'b0;
    else
      powerdown_qacceptn <= powerdown_qacceptn_ns;


  assign powerdown_qdeny = 1'b0;



  assign rcg_en = (rx_qactive | out_qactive |   
                   misc_qactive | 
                   sys_syncreq  | 
                   fifo_reset_rptr          |   
                   force_rcg_enable);

  perseus_cell_clkgate u_rcg               (     .clk       (atclk),
                                                 .enable_i  (rcg_en),
                                                 .dftcgen   (sys_dftcgen),
                                                 .clk_gated (atclk_g));
endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
