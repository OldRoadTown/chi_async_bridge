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

module perseus_cb_sync_chi_pwrctl #(
   parameter CHANNELS = 1 )
(

  input wire                    clk,
  input wire                    reset_n,

  input wire                    clk_qreqn,
  output wire                   clk_qacceptn,
  output wire                   clk_qdeny,
  output wire                   clk_qactive,

  input wire                    cpu_powerdown_qreqn,
  output wire                   cpu_powerdown_qacceptn,
  output wire                   cpu_powerdown_qdeny,
  output reg                    cpu_powerdown_qactive,

  input wire                    sys_powerdown_qreqn,
  output reg                    sys_powerdown_qacceptn,
  output wire                   sys_powerdown_qdeny,
  output wire                   sys_powerdown_qactive,

  output wire                   powerdown_qreqn,
  input wire                    powerdown_qacceptn,
  input wire                    powerdown_qdeny,



  input wire    [CHANNELS-1:0] tx_qactive,
  input wire    [CHANNELS-1:0] rx_qactive,

  input wire                   cpu_txsactive,
  output reg                   cb_txsactive,

  input wire                   idle_syscoh_handshake



);







  reg                                    clk_qch_req;
  wire                                   nxt_cb_txsactive;
  wire                                   nxt_clk_qch_req;
  wire                                   nxt_cpu_powerdown_qactive;




   assign nxt_clk_qch_req = (~clk_qreqn | clk_qch_req) & cpu_powerdown_qreqn;


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      clk_qch_req <= 1'b0;
    else
      clk_qch_req <= nxt_clk_qch_req;


   assign powerdown_qreqn = cpu_powerdown_qreqn & clk_qreqn;

   assign cpu_powerdown_qacceptn = powerdown_qacceptn | clk_qch_req;
   assign cpu_powerdown_qdeny    = powerdown_qdeny & ~clk_qch_req;

   assign clk_qacceptn           =  powerdown_qacceptn | ~clk_qch_req;
   assign clk_qdeny              =  powerdown_qdeny & clk_qch_req;


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      sys_powerdown_qacceptn <= 1'b0;
    else
      sys_powerdown_qacceptn <= sys_powerdown_qreqn;



  assign nxt_cpu_powerdown_qactive = (|tx_qactive) |
                                     (|rx_qactive) ;


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      cpu_powerdown_qactive <= 1'b0;
    else
      cpu_powerdown_qactive <= nxt_cpu_powerdown_qactive;


  assign clk_qactive =  cpu_powerdown_qactive;
  assign sys_powerdown_qactive = 1'b0;  
  assign sys_powerdown_qdeny   = 1'b0;  



  assign nxt_cb_txsactive = (|tx_qactive)  |
                             idle_syscoh_handshake |
                             cpu_txsactive;


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      cb_txsactive <= 1'b0;
    else
      cb_txsactive <= nxt_cb_txsactive;

endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
