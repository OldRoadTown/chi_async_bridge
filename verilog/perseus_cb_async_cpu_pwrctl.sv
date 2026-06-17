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

module perseus_cb_async_cpu_pwrctl `PERSEUS_CB_ASYNC_CPU_PWRCTL_PARAM_DECL
(

  input wire                    clk,
  input wire                    reset_n,
  input wire                    dftcgen,

  input wire                    force_rcg_enable,
  output wire                   clk_chi_wptr,

  input wire                    clk_qreqn,
  output wire                   clk_qacceptn,
  output wire                   clk_qdeny,
  output reg                   clk_qactive,

  input wire                    cpu_powerdown_qreqn,
  output wire                   cpu_powerdown_qacceptn,
  output wire                   cpu_powerdown_qdeny,
  output reg                   cpu_powerdown_qactive,

  input wire                    sys_powerdown_qreqn,
  output wire                   sys_powerdown_qacceptn,
  output wire                   sys_powerdown_qdeny,
  output wire                   sys_powerdown_qactive,

  output wire                   cpu_sys_powerdown_qreqn,
  input wire                    sys_cpu_powerdown_qacceptn,
  input wire                    sys_cpu_powerdown_qdeny,
  input wire                    sys_cpu_powerdown_qactive,

  output wire                   powerdown_qreqn,
  input wire                    powerdown_qacceptn,
  input wire                    powerdown_qdeny,


  output reg                   cpu_sys_clk_qactive,
  input wire                    sys_cpu_clk_qactive,

  output wire                   block_interface_cg,


  input wire    [CHANNELS-1:0] in_qactive,
  input wire    [CHANNELS-1:0] tx_qactive,
  input wire    [CHANNELS-1:0] rx_qactive,
  input wire    [CHANNELS-1:0] out_qactive,

  input wire                   misc_qactive,

  input wire                  block_fifo_tx_qactive,
  input wire                  block_fifo_rx_qactive,

  input wire                  idle_sysclk_req,

  input wire                  cpu_txsactive,
  output reg                 cpu_sys_txsactive,

  input wire                  idle_syscoh_handshake,

  input wire                  cpu_etmenabled

);







  logic                                   in_qactive_all;
  logic                                   nxt_clk_qactive;
  logic                                   nxt_cpu_powerdown_qactive;
  logic                                   nxt_cpu_sys_clk_qactive;
  logic                                   nxt_cpu_sys_txsactive;
  logic                                   out_qactive_all;
  logic                                   pwrdn_qactive;
  logic                                   rx_qactive_all;
  logic                                   tx_qactive_all;
  logic                                   wptr_rcg_en;


   perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_sys_cpu_powerdown_qacceptn_sync (
            .clk     (clk),
            .reset_n (reset_n),
            .din_i   (sys_cpu_powerdown_qacceptn),
            .dout_o  (sys_powerdown_qacceptn));

  perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_sys_cpu_powerdown_qdeny_sync (
            .clk     (clk),
            .reset_n (reset_n),
            .din_i   (sys_cpu_powerdown_qdeny),
            .dout_o  (sys_powerdown_qdeny));

  perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_sys_cpu_powerdown_qactive_sync (
            .clk     (clk),
            .reset_n (reset_n),
            .din_i   (sys_cpu_powerdown_qactive),
            .dout_o  (sys_powerdown_qactive));


  assign cpu_sys_powerdown_qreqn = sys_powerdown_qreqn;

  assign powerdown_qreqn         = cpu_powerdown_qreqn;
  assign cpu_powerdown_qacceptn  = powerdown_qacceptn;
  assign cpu_powerdown_qdeny     = powerdown_qdeny;



   perseus_cb_qch_slave #(
        .STOPPED_IN_RESET (0)
  )u_perseus_cb_qch_slave_cg
  (
                  .clk                       (clk),
                  .reset_n                   (reset_n),

                  .qreqn_i                   (clk_qreqn),
                  .qacceptn_o                (clk_qacceptn),
                  .qdeny_o                   (clk_qdeny),

                  .current_activity_i        (nxt_clk_qactive),
                  .block_activity_o          (block_interface_cg),

                  .qch_slave_en_i            (1'b1)
                 );




  assign tx_qactive_all = (|tx_qactive) & ~block_fifo_tx_qactive;
  assign rx_qactive_all = (|rx_qactive) & ~block_fifo_rx_qactive;
  assign in_qactive_all = (|in_qactive) | cpu_txsactive;    
  assign out_qactive_all= |out_qactive;


  assign nxt_cpu_sys_txsactive =  in_qactive_all |
                                  tx_qactive_all |
                                  idle_syscoh_handshake;


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      cpu_sys_txsactive <= 1'b0;
    else
      cpu_sys_txsactive <= nxt_cpu_sys_txsactive;





  assign nxt_cpu_sys_clk_qactive   =  nxt_cpu_sys_txsactive | idle_sysclk_req | cpu_etmenabled;


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      cpu_sys_clk_qactive <= 1'b0;
    else
      cpu_sys_clk_qactive <= nxt_cpu_sys_clk_qactive;





  assign nxt_cpu_powerdown_qactive = tx_qactive_all |
                                     rx_qactive_all |
                                     in_qactive_all |
                                     out_qactive_all ;


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      cpu_powerdown_qactive <= 1'b0;
    else
      cpu_powerdown_qactive <= nxt_cpu_powerdown_qactive;




  assign nxt_clk_qactive =   nxt_cpu_powerdown_qactive |
                             misc_qactive;                     


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      clk_qactive <= 1'b0;
    else
      clk_qactive <= nxt_clk_qactive;




   assign pwrdn_qactive  = (cpu_powerdown_qreqn^cpu_powerdown_qacceptn) | cpu_powerdown_qdeny |
                           (sys_powerdown_qreqn^sys_powerdown_qacceptn) | sys_powerdown_qdeny;

   assign wptr_rcg_en = (cpu_sys_txsactive | pwrdn_qactive | force_rcg_enable);

   perseus_cell_clkgate u_wptr_rcg   (
                                  .clk       (clk),
                                  .enable_i  (wptr_rcg_en),
                                  .dftcgen   (dftcgen),
                                  .clk_gated (clk_chi_wptr));


endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
