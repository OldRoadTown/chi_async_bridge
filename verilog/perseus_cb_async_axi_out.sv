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

module perseus_cb_async_axi_out `PERSEUS_CB_ASYNC_AXI_OUT_PARAM_DECL
(
  input wire              clk,
  input wire              reset_n,

  input wire  [1:0]       valid,
  input wire  [WIDTH-1:0] payload0,
  input wire  [WIDTH-1:0] payload1,

  output wire             ready,

  input wire              aready,
  output wire             avalid,
  output wire [WIDTH-1:0] adata,

  output wire             out_qactive
);


  reg  [(WIDTH-1):0]                     cdc_fifo_payload;
  wire                                   valid_en;
  wire                                   valid_in;
  reg                                    valid_q;



  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      valid_q <= 1'b0;
    else if (valid_en)
      valid_q <= valid_in;


  assign valid_en = valid[0] | valid_q;

  assign valid_in = valid[0] | (valid_q & ~aready);

  assign avalid = valid_q;


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      cdc_fifo_payload[(WIDTH-1):0] <= {(((WIDTH-1))-(0)+1){1'b0}};
    else if (valid[0])
      cdc_fifo_payload[(WIDTH-1):0] <= payload0[(WIDTH-1):0];



  assign adata[WIDTH-1:0] = cdc_fifo_payload[WIDTH-1:0];


  assign ready = ~valid_q | aready;

  assign out_qactive = valid_q;

endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
