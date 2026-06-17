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

module perseus_cb_async_sys_pwrctl
import perseus_cb_pkg::*;
`PERSEUS_CB_ASYNC_SYS_PWRCTL_PARAM_DECL
(


  input wire                    clk,
  output wire                   clk_p,
  input wire                    reset_n,
  input wire                    dftcgen,

  input wire                    cpu_sys_powerdown_qreqn,
  output wire                   sys_cpu_powerdown_qacceptn,
  output wire                   sys_cpu_powerdown_qdeny,

  output reg                   powerdown_qreqn,
  input wire                    powerdown_qacceptn,
  input wire                    powerdown_qdeny,

  input wire                    clk_qreqn,
  output reg                   clk_qacceptn,
  output reg                   clk_qdeny,
  output wire                   clk_qactive,

  input wire                    cpu_sys_clk_qactive,
  output wire                   sys_cpu_powerdown_qactive,
  output wire                   sys_cpu_clk_qactive,
  output reg                   cpu_wakeup,

  output wire                   block_interface_cg,


  output wire                  linkdeactivation_req,
  input wire                   linkactive_stop,

  input wire    [CHANNELS-1:0] in_qactive,
  input wire    [CHANNELS-1:0] tx_qactive,
  input wire    [CHANNELS-1:0] rx_qactive,
  input wire    [CHANNELS-1:0] out_qactive,
  input wire                   misc_qactive,

  input wire                  clust_clk_qactive,

  input wire                  block_fifo_tx_qactive,
  input wire                  block_fifo_rx_qactive,


  output reg                  cb_txsactive,
  input wire                   cpu_sys_txsactive,

  input wire                   cpm_syscoreq,
  output reg                   cb_syscoreq,

  input wire                   sys_syscoack,
  output reg                  sys_cpu_syscoack,

  output reg                  force_rcg_enable

);







  logic                                   block_activity;
  logic                                   clk_qactive_1;
  logic                                   clk_qactive_2;
  logic                                   clk_qactive_3;
  logic                                   clk_qch_in_progress;
  logic                                   clk_qreqn_sync;
  sclk_fsm_t                              clk_state;
  logic                                   cpu_sys_powerdown_qreqn_sync;
  logic                                   cpu_sys_txsactive_sync;
  logic                                   in_qactive_all;
  logic                                   next_cb_txsactive;
  logic                                   next_clk_qacceptn;
  logic                                   next_clk_qactive;
  logic                                   next_clk_qdeny;
  sclk_fsm_t                              next_clk_state;
  logic                                   next_cpu_wakeup;
  logic                                   next_powerdown_qactive;
  logic                                   out_qactive_all;
  logic                                   powerdown_qactive;
  logic                                   powerdown_qreqn_en;
  logic                                   pwrdn_qch_in_progress;
  logic                                   rcg_en;
  logic                                   rx_qactive_all;
  logic                                   state_en;
  logic                                   tx_qactive_all;



  perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_powerdown_qreqn_sync (
            .clk     (clk),
            .reset_n (reset_n),
            .din_i   (cpu_sys_powerdown_qreqn),
            .dout_o  (cpu_sys_powerdown_qreqn_sync));




  perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_clk_qreqn_sync (
            .clk     (clk),
            .reset_n (reset_n),
            .din_i   (clk_qreqn),
            .dout_o  (clk_qreqn_sync));

  assign  clk_qch_in_progress =  (clk_qreqn_sync^clk_qacceptn) | clk_qdeny;   


  generate if (SYS_CHI == 1) begin: g_chi

       always_comb begin
          case(clk_state[1:0])
          SCLK_RUN: begin
                next_clk_state[1:0]  = next_clk_qactive ? SCLK_DENY : (linkactive_stop ? SCLK_STOPPED : SCLK_DEAC);
                next_clk_qacceptn    = next_clk_qactive | ~linkactive_stop;
                next_clk_qdeny       = next_clk_qactive;
                state_en            = ~clk_qreqn_sync;
           end

          SCLK_DENY : begin
               next_clk_state[1:0] = SCLK_RUN;
               next_clk_qacceptn   = 1'b1;
               next_clk_qdeny      = 1'b0;
               state_en           = clk_qreqn_sync;
          end

          SCLK_DEAC : begin
              next_clk_state[1:0]  = next_clk_qactive ? SCLK_DENY :  (linkactive_stop ? SCLK_STOPPED : SCLK_DEAC);
              next_clk_qacceptn    = next_clk_qactive | ~linkactive_stop;
              next_clk_qdeny       = next_clk_qactive;
              state_en            = 1'b1;    
           end

          SCLK_STOPPED : begin
             next_clk_state[1:0]  = SCLK_RUN;
             next_clk_qacceptn    = 1'b1;
             next_clk_qdeny       = 1'b0;
             state_en            = clk_qreqn_sync;
          end

          default : begin
             next_clk_state[1:0]  = 2'bxx;
             next_clk_qacceptn    = 1'bx;
             next_clk_qdeny       = 1'bx;
             state_en            = 1'bx;
          end
          endcase
       end



  always_ff @(posedge clk_p or negedge reset_n)
    if (~reset_n)
      clk_state[1:0] <= 2'b00;
    else if (state_en)
      clk_state[1:0] <= next_clk_state[1:0];


  always_ff @(posedge clk_p or negedge reset_n)
    if (~reset_n)
      clk_qacceptn <= 1'b0;
    else if (state_en)
      clk_qacceptn <= next_clk_qacceptn;


  always_ff @(posedge clk_p or negedge reset_n)
    if (~reset_n)
      clk_qdeny <= 1'b0;
    else if (state_en)
      clk_qdeny <= next_clk_qdeny;


     assign block_activity = (clk_state[1:0] ==  SCLK_STOPPED);

     assign linkdeactivation_req = (clk_state[1:0] == SCLK_DEAC);


  end else begin: g_non_chi

   perseus_cb_qch_slave #( .STOPPED_IN_RESET (1) ) u_perseus_cb_qch_slave_cg (
                  .clk                       (clk_p),
                  .reset_n                   (reset_n),

                  .qreqn_i                   (clk_qreqn_sync),
                  .qacceptn_o                (clk_qacceptn),
                  .qdeny_o                   (clk_qdeny),

                  .current_activity_i        (next_clk_qactive),
                  .block_activity_o          (block_activity),
                  .qch_slave_en_i            (1'b1)
                 );

   assign linkdeactivation_req = 1'b0;

   always_comb begin
      clk_state[1:0]     = 2'b00;
      next_clk_state[1:0] = 2'b00;
      next_clk_qacceptn   = 1'b0;
      next_clk_qdeny      = 1'b0;
      state_en           = 1'b0;
   end



  end
  endgenerate


  assign block_interface_cg = block_activity;




  assign tx_qactive_all = (|tx_qactive) & ~block_fifo_tx_qactive;
  assign rx_qactive_all = (|rx_qactive) & ~block_fifo_rx_qactive;
  assign in_qactive_all = |in_qactive;
  assign out_qactive_all= |out_qactive;



  assign next_powerdown_qactive     = tx_qactive_all |
                                     rx_qactive_all |
                                     in_qactive_all |
                                     out_qactive_all ;


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      powerdown_qactive <= 1'b0;
    else
      powerdown_qactive <= next_powerdown_qactive;



  assign  pwrdn_qch_in_progress =  (cpu_sys_powerdown_qreqn_sync^powerdown_qacceptn) | powerdown_qdeny;   

  assign next_clk_qactive =   next_powerdown_qactive |
                             misc_qactive |
                             pwrdn_qch_in_progress ;


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      clk_qactive_1 <= 1'b0;
    else
      clk_qactive_1 <= next_clk_qactive;


  perseus_cdc_or2 u_cdc_clk_qactive_2
   (
       .din0_i (clust_clk_qactive),
       .din1_i (cpu_sys_clk_qactive),
       .dout_o (clk_qactive_2)
   );

  perseus_cdc_or2 u_cdc_clk_qactive
   (
       .din0_i (clk_qactive_2),
       .din1_i (clk_qactive_1),
       .dout_o (clk_qactive)
   );



  assign next_cpu_wakeup = tx_qactive_all |
                          in_qactive_all ;


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      cpu_wakeup <= 1'b0;
    else
      cpu_wakeup <= next_cpu_wakeup;


  assign sys_cpu_clk_qactive = 1'b0;



  assign powerdown_qreqn_en = ~block_interface_cg;


  always_ff @(posedge clk_p or negedge reset_n)
    if (~reset_n)
      powerdown_qreqn <= 1'b0;
    else if (powerdown_qreqn_en)
      powerdown_qreqn <= cpu_sys_powerdown_qreqn_sync;


  assign sys_cpu_powerdown_qacceptn = powerdown_qacceptn;
  assign sys_cpu_powerdown_qdeny    = powerdown_qdeny;
  assign sys_cpu_powerdown_qactive  = powerdown_qactive;



   generate if (SYS_CHI == 1) begin: g_chi_misc



   perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_txsactive_sync
          (
            .clk     (clk),
            .reset_n (reset_n),
            .din_i   (cpu_sys_txsactive),
            .dout_o  (cpu_sys_txsactive_sync)
          );

  assign next_cb_txsactive      = rx_qactive_all   |
                                 out_qactive_all  |
                                 cpu_sys_txsactive_sync;


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      cb_txsactive <= 1'b0;
    else
      cb_txsactive <= next_cb_txsactive;

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      cb_syscoreq <= 1'b0;
    else if(next_cb_txsactive)
      cb_syscoreq <= cpm_syscoreq;


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      sys_cpu_syscoack <= 1'b0;
    else
      sys_cpu_syscoack <= sys_syscoack;



 end else begin: g_chi_misc_tieoff

   assign cb_txsactive           = 1'b0;
   assign sys_cpu_syscoack       = 1'b0;
   assign cpu_sys_txsactive_sync = 1'b0;
   assign next_cb_txsactive       = 1'b0;
   assign cb_syscoreq            = cpm_syscoreq;

 end
 endgenerate


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      force_rcg_enable <= {1{1'b1}};
    else
      force_rcg_enable <= 1'b0;





  assign rcg_en =  clk_qch_in_progress | pwrdn_qch_in_progress | force_rcg_enable;

  perseus_cell_clkgate u_rcg    (     .clk       (clk),
                                      .enable_i  (rcg_en),
                                      .dftcgen   (dftcgen),
                                      .clk_gated (clk_p));

endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
