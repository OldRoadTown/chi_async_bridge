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



module perseus_cb_qch_slave
#(
  parameter STOPPED_IN_RESET = 1
)
(
  input wire logic clk,
  input wire logic reset_n,

  input wire logic qreqn_i,
  output     logic qacceptn_o,
  output     logic qdeny_o,

  input wire logic current_activity_i,
  output     logic block_activity_o,

  input wire logic qch_slave_en_i
);


  logic            nxt_qacceptn;
  logic            nxt_qdeny;
  logic            qreq_edge;
  logic            qacceptn_q;
  logic            qdeny_q;


  assign qreq_edge = ~qreqn_i & qacceptn_q & ~qdeny_q;

  assign nxt_qacceptn = (~(~current_activity_i & qreq_edge) & qacceptn_q)  | qreqn_i;

  assign nxt_qdeny   = ((current_activity_i & qreq_edge) | qdeny_q) & ~qreqn_i;

  if (STOPPED_IN_RESET == 1) begin:g_stopped_in_reset
    always_ff @(posedge clk or negedge reset_n) begin
      if (~reset_n)
        qacceptn_q <= 1'b0;
      else if (qch_slave_en_i)
        qacceptn_q <= nxt_qacceptn;
    end
  end else begin:g_run_in_reset
    always_ff @(posedge clk or negedge reset_n) begin
      if (~reset_n)
        qacceptn_q <= 1'b1;
      else if (qch_slave_en_i)
        qacceptn_q <= nxt_qacceptn;
    end
  end 

  always_ff @(posedge clk or negedge reset_n) begin
    if (~reset_n)
      qdeny_q <= 1'b0;
    else if (qch_slave_en_i)
      qdeny_q <= nxt_qdeny;
  end

  assign qacceptn_o = qacceptn_q;
  assign qdeny_o    = qdeny_q;

  assign block_activity_o = ~qacceptn_q;


endmodule
