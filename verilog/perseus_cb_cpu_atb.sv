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





module perseus_cb_cpu_atb `PERSEUS_CB_CPU_ATB_PARAM_DECL
(


  input wire                    clk,
  input wire                    poreset_n,

  input wire                    dftcgen,
  input wire                    force_rcg_enable,

  output wire                                    cb_atready,
  input wire  [PERSEUS_CB_ATB_DATA_WIDTH-1:0]    cpu_atdata,
  input wire  [PERSEUS_CB_ATB_BYTES_WIDTH-1:0]   cpu_atbytes,
  input wire  [PERSEUS_CB_ATB_ID_WIDTH-1:0]      cpu_atid,
  input wire                                     cpu_atvalid,
  output wire                                    cb_afvalid,
  input wire                                     cpu_afready,
  output wire                                    cb_syncreq,

  input wire                                     idle_atb_wfxreq,

  input wire                                     idle_sysclk_req,

  output wire [PERSEUS_CB_ATB_FIFO_DEPTH-1:0]                           cpu_sys_atb_wptr,
  output wire [PERSEUS_CB_ATB_FIFO_WIDTH*PERSEUS_CB_ATB_FIFO_DEPTH-1:0] cpu_sys_atb_fifo_data,
  input wire  [PERSEUS_CB_ATB_FIFO_DEPTH-1:0]                           sys_cpu_atb_rptr,
  input wire                                                            sys_cpu_atb_flushreq,
  output wire                                                           cpu_sys_atb_flushack,
  output wire                                                           cpu_sys_atb_flushen,

  input wire                                                            sys_cpu_atb_syncreq_req,
  output wire                                                           cpu_sys_atb_syncreq_ack,

  input wire                                atb_cpu_powerdown_qreqn,
  output wire                               atb_cpu_powerdown_qacceptn,
  output wire                               atb_cpu_powerdown_qdeny,
  output wire                               atb_cpu_powerdown_qactive,

  input wire                                atb_sys_powerdown_qreqn,
  output wire                               atb_sys_powerdown_qacceptn,
  output wire                               atb_sys_powerdown_qdeny,
  output wire                               atb_sys_powerdown_qactive,

  input wire                                atb_clk_qreqn,
  output wire                               atb_clk_qacceptn,
  output wire                               atb_clk_qdeny,
  output wire                               atb_clk_qactive,

  output wire                               cpu_sys_atb_powerdown_qreqn,
  input wire                                sys_cpu_atb_powerdown_qacceptn,
  input wire                                sys_cpu_atb_powerdown_qdeny,


  output wire                               cpu_sys_atb_fifo_ptr_reset_req,
  input wire                                sys_cpu_atb_fifo_ptr_reset_ack,

  output wire                               cpu_sys_atb_clk_qactive,
  input wire                                sys_cpu_atb_powerdown_qactive,

  input wire                                cpu_etmenabled


);







  wire                                   block_fifo_input_pwrdn;
  wire                                   block_fifo_tx_qactive;
  wire                                   block_interface_cg;
  wire                                   clk_g;
  wire [1:0]                             fifo_full;
  wire                                   fifo_reset_wptr;
  wire                                   flush_mst_qactive;
  wire                                   in_qactive;
  wire                                   input_empty;
  wire                                   misc_qactive;
  wire [(PERSEUS_CB_ATB_FIFO_WIDTH-1):0] payload;
  wire                                   powerdown_qacceptn;
  wire                                   powerdown_qdeny;
  wire                                   powerdown_qreqn;
  wire                                   rcg_en;
  wire                                   syncreq_mst_qactive;
  wire                                   tx_fifo_empty;
  wire                                   tx_qactive;
  wire                                   tx_rptr_sync_zero;
  wire                                   unused_clk_chi_wptr;
  wire                                   unused_cpu_sys_txsactive;
  wire                                   unused_linkactive_deactivate;
  wire                                   unused_linkactive_run;
  wire                                   unused_linkactive_stop;
  wire                                   unused_rxlinkactiveack;
  wire                                   unused_txlinkactivereq;
  wire [1:0]                             valid;





  perseus_cb_async_event_master #(
  .SYNC_LEVELS (CPU_SYNC_LEVELS),
  .CPU_DOMAIN (1)
) u_perseus_cb_async_syncreq_master
(
     .clk                 (clk_g),
     .clk_fr              (clk),
     .reset_n             (poreset_n),
     .eventm              (cb_syncreq),
     .event_async_req     (sys_cpu_atb_syncreq_req),
     .event_async_ack     (cpu_sys_atb_syncreq_ack),
     .event_mst_qactive   (syncreq_mst_qactive),
     .block_activity      (block_interface_cg)
);





  perseus_cb_async_cpu_pwrctl #(.CHANNELS(1),
                                .SYNC_LEVELS(CPU_SYNC_LEVELS)) u_cpu_pwrctl
    (
     .clk                         ( clk ),
     .reset_n                     ( poreset_n ),
     .dftcgen                     ( 1'b0 ), 
     .force_rcg_enable            ( 1'b0 ), 
     .clk_chi_wptr                ( unused_clk_chi_wptr ),
     .clk_qreqn                   ( atb_clk_qreqn   ),
     .clk_qacceptn                ( atb_clk_qacceptn),
     .clk_qdeny                   ( atb_clk_qdeny   ),
     .clk_qactive                 ( atb_clk_qactive ),
     .cpu_powerdown_qreqn         ( atb_cpu_powerdown_qreqn ),
     .cpu_powerdown_qacceptn      ( atb_cpu_powerdown_qacceptn ),
     .cpu_powerdown_qdeny         ( atb_cpu_powerdown_qdeny ),
     .cpu_powerdown_qactive       ( atb_cpu_powerdown_qactive ),
     .sys_powerdown_qreqn         ( atb_sys_powerdown_qreqn ),
     .sys_powerdown_qacceptn      ( atb_sys_powerdown_qacceptn ),
     .sys_powerdown_qdeny         ( atb_sys_powerdown_qdeny ),
     .sys_powerdown_qactive       ( atb_sys_powerdown_qactive ),
     .cpu_sys_powerdown_qreqn     ( cpu_sys_atb_powerdown_qreqn ),
     .sys_cpu_powerdown_qacceptn  ( sys_cpu_atb_powerdown_qacceptn ),
     .sys_cpu_powerdown_qdeny     ( sys_cpu_atb_powerdown_qdeny ),
     .powerdown_qreqn             ( powerdown_qreqn ),
     .powerdown_qacceptn          ( powerdown_qacceptn ),
     .powerdown_qdeny             ( powerdown_qdeny ),
     .cpu_sys_clk_qactive         ( cpu_sys_atb_clk_qactive),
     .sys_cpu_powerdown_qactive   ( sys_cpu_atb_powerdown_qactive),
     .sys_cpu_clk_qactive         ( 1'b0), 
     .block_interface_cg          ( block_interface_cg ),
     .in_qactive                  ( in_qactive ),
     .tx_qactive                  ( tx_qactive ),
     .rx_qactive                  ( 1'b0),  
     .out_qactive                 ( 1'b0),  
     .block_fifo_rx_qactive       ( 1'b0),  
     .block_fifo_tx_qactive       ( block_fifo_tx_qactive ),
     .misc_qactive                ( misc_qactive ),
     .cpu_txsactive               ( 1'b0 ),
     .cpu_sys_txsactive           ( unused_cpu_sys_txsactive ),
     .idle_syscoh_handshake       ( 1'b0 ),
     .idle_sysclk_req             ( idle_sysclk_req ),
     .cpu_etmenabled              ( cpu_etmenabled )
    );

  assign misc_qactive = flush_mst_qactive | syncreq_mst_qactive;


  perseus_cb_async_tx_pwrdn #(.CHANNELS(1),
                              .SYS_CHI(0),
                              .SYNC_LEVELS(CPU_SYNC_LEVELS),
                              .CPU_DOMAIN (1)) u_atb_tx_pwrdn
    (
     .clk                    ( clk ),
     .clk_g                  ( clk ),
     .reset_n                ( poreset_n ),
     .powerdown_qreqn        ( powerdown_qreqn ),
     .powerdown_qacceptn     ( powerdown_qacceptn ),
     .powerdown_qdeny        ( powerdown_qdeny ),
     .input_empty            ( input_empty ),
     .tx_fifo_empty          ( tx_fifo_empty ),
     .tx_rptr_sync_zero      ( tx_rptr_sync_zero ),
     .rx_any_link_credits    ( 1'b0 ),
     .rx_pend                ( 1'b0 ),
     .block_fifo_input_pwrdn ( block_fifo_input_pwrdn ),
     .block_fifo_tx_qactive  ( block_fifo_tx_qactive),
     .fifo_reset_wptr        ( fifo_reset_wptr ),
     .fifo_ptr_reset_req     ( cpu_sys_atb_fifo_ptr_reset_req ),
     .fifo_ptr_reset_ack     ( sys_cpu_atb_fifo_ptr_reset_ack ),
     .txlinkactivereq        ( unused_txlinkactivereq ),
     .txlinkactiveack        ( 1'b0 ),
     .rxlinkactivereq        ( 1'b0 ),
     .rxlinkactiveack        ( unused_rxlinkactiveack ),
     .linkdeactivation_req   ( 1'b0 ),
     .force_linkdeactivation ( 1'b0 ) ,
     .linkactive_run         ( unused_linkactive_run ),
     .linkactive_stop        ( unused_linkactive_stop ),
     .linkactive_deactivate  ( unused_linkactive_deactivate ),
     .block_interface_cg     ( 1'b0 ),
     .block_interface_pwrdn  ( 1'b0 )
    );






  perseus_cb_async_atb_in #( .ATB_DATA_WIDTH  (PERSEUS_CB_ATB_DATA_WIDTH ),
                             .ATB_BYTES_WIDTH (PERSEUS_CB_ATB_BYTES_WIDTH),
                             .ATB_ID_WIDTH    (PERSEUS_CB_ATB_ID_WIDTH   ),
                             .ATB_FIFO_WIDTH  (PERSEUS_CB_ATB_FIFO_WIDTH ),
                             .SYNC_LEVELS     (CPU_SYNC_LEVELS))  u_atb_in (
    .clk        (clk_g ),
    .clk_fr     (clk ),
    .reset_n    (poreset_n),
    .valid      (valid[1:0]),
    .payload    (payload[PERSEUS_CB_ATB_FIFO_WIDTH-1:0]),
    .fifo_full  (fifo_full[1:0]),
    .flushreq   (sys_cpu_atb_flushreq),
    .flushack   (cpu_sys_atb_flushack),
    .flushen    (cpu_sys_atb_flushen),
    .disable_flush (block_fifo_input_pwrdn),
    .in_qactive    (in_qactive),
    .input_empty   (input_empty ),
    .flush_mst_qactive (flush_mst_qactive),
    .atready    (cb_atready),
    .atdata     (cpu_atdata[PERSEUS_CB_ATB_DATA_WIDTH-1:0]),
    .atbytes    (cpu_atbytes[PERSEUS_CB_ATB_BYTES_WIDTH-1:0]),
    .atid       (cpu_atid[PERSEUS_CB_ATB_ID_WIDTH-1:0]),
    .atvalid    (cpu_atvalid),
    .afvalid    (cb_afvalid),
    .afready    (cpu_afready),
    .tx_qactive (tx_qactive),
    .block_fifo_tx_qactive (block_fifo_tx_qactive),
    .wfxreq     (idle_atb_wfxreq)
  );


  perseus_cb_async_tx #(.WIDTH       (PERSEUS_CB_ATB_FIFO_WIDTH),
                        .DEPTH       (PERSEUS_CB_ATB_FIFO_DEPTH),
                        .SYNC_LEVELS (CPU_SYNC_LEVELS),
                        .CPU_DOMAIN (1)) u_tx (
    .clk             ( clk_g ),
    .reset_n         ( poreset_n ),
    .block_fifo_input_pwrdn ( block_fifo_input_pwrdn ),
    .block_interface_cg    ( 1'b0 ), 
    .tx_fifo_empty      ( tx_fifo_empty ),
    .tx_rptr_sync_zero  ( tx_rptr_sync_zero ),
    .fifo_reset_wptr ( fifo_reset_wptr ),
    .tx_qactive      ( tx_qactive ),
    .valid           ( valid[1:0] ),
    .pend            ( 2'b00 ), 
    .spec_valid      ( valid[1:0] ),
    .payload0        ( payload[PERSEUS_CB_ATB_FIFO_WIDTH-1:0] ),
    .payload1        ( payload[PERSEUS_CB_ATB_FIFO_WIDTH-1:0] ),
    .fifo_full       ( fifo_full[1:0] ),
    .wptr            ( cpu_sys_atb_wptr[PERSEUS_CB_ATB_FIFO_DEPTH-1:0] ),
    .wptr_1hot_q     (  ),
    .fifo_data       ( cpu_sys_atb_fifo_data[PERSEUS_CB_ATB_FIFO_WIDTH*PERSEUS_CB_ATB_FIFO_DEPTH-1:0] ),
    .rptr            ( sys_cpu_atb_rptr[PERSEUS_CB_ATB_FIFO_DEPTH-1:0] )
  );




  assign rcg_en = (tx_qactive | in_qactive |   
                   misc_qactive            |   
                   fifo_reset_wptr         |   
                   force_rcg_enable);

  perseus_cell_clkgate u_rcg    (     .clk       (clk),
                                      .enable_i  (rcg_en),
                                      .dftcgen   (dftcgen),
                                      .clk_gated (clk_g));


endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
