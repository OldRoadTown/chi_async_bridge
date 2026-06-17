//-----------------------------------------------------------------------------
// The confidential and proprietary information contained in this file may
// only be used by a person authorised under and to the extent permitted
// by a subsisting licensing agreement from Arm Limited or its affiliates.
//
//            (C) COPYRIGHT 2019-2022 Arm Limited or its affiliates.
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

module perseus_cb_async_event_master
#(
  parameter SYNC_LEVELS   = 2,
  parameter CPU_DOMAIN    = 1
)
(

  input wire               clk,
  input wire               clk_fr,
  input wire               reset_n,

  output wire              eventm,


  input wire               event_async_req,
  output wire              event_async_ack,

  output wire              event_mst_qactive,

  input wire               block_activity
  );







  reg                                    event_ack;
  wire                                   event_async_req_sync;
  wire                                   next_event_ack;








    generate if (CPU_DOMAIN == 1) begin: g_sync_cpu
        perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_event_async_req_sync
          (
            .clk     (clk_fr),
            .reset_n (reset_n),
            .din_i   (event_async_req),
            .dout_o  (event_async_req_sync)
          );

    end else begin: g_sync_sys
        perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_event_async_req_sync
          (
            .clk     (clk_fr),
            .reset_n (reset_n),
            .din_i   (event_async_req),
            .dout_o  (event_async_req_sync)
          );
    end
    endgenerate



  assign next_event_ack = event_async_req_sync & (~block_activity | event_ack);

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      event_ack <= 1'b0;
    else
      event_ack <= next_event_ack;


  assign eventm = next_event_ack & ~event_ack;

  assign event_async_ack = event_ack;



  assign event_mst_qactive = event_async_req_sync|event_ack;



endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
