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


module perseus_cb_async_ts_master
#(
  parameter SYNC_LEVELS   = 2,
  parameter WIDTH         = 1
) (
  input wire logic             clk,
  input wire logic             reset_n,

  output     logic [WIDTH-1:0] ts_out,
  output     logic             ts_ch,

  input wire logic             ts_req,
  input wire logic [WIDTH-1:0] ts_payload,
  output     logic             ts_ack,
  output     logic             ts_req_sync
);

  logic [(WIDTH-1):0] cdc_req_payload;
  logic               sample;

  perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_req_sync (
            .clk     (clk),
            .reset_n (reset_n),
            .din_i   (ts_req),
            .dout_o  (ts_req_sync));


  assign sample = (ts_req_sync^ts_ack);

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      ts_ack <= 1'b0;
    else if (sample)
      ts_ack <= ts_req_sync;

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      cdc_req_payload[(WIDTH-1):0] <= {(((WIDTH-1))-(0)+1){1'b0}};
    else if (sample)
      cdc_req_payload[(WIDTH-1):0] <= ts_payload[(WIDTH-1):0];

  assign ts_out[WIDTH-1:0] = cdc_req_payload[WIDTH-1:0];

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      ts_ch <= 1'b0;
    else
      ts_ch <= sample;

endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
