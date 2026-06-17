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

module perseus_cb_async_axi_in `PERSEUS_CB_ASYNC_AXI_IN_PARAM_DECL
(
  input wire  [1:0]       fifo_full,

  output wire             in_qactive,

  output wire             input_empty,

  input wire              avalid,
  input wire [WIDTH-1:0]  adata,

  output wire [1:0]       valid,
  output wire [WIDTH-1:0] payload0,
  output wire [WIDTH-1:0] payload1,

  output wire             aready
);

  assign aready               = ~fifo_full[0];

  assign valid[1:0]          = {1'b0, avalid};
  assign payload0[WIDTH-1:0] = adata[WIDTH-1:0];
  assign payload1[WIDTH-1:0] = payload0[WIDTH-1:0];

  assign in_qactive = avalid;

  assign input_empty = ~avalid;

endmodule


`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
