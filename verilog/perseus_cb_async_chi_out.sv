//-----------------------------------------------------------------------------
// The confidential and proprietary information contained in this file may
// only be used by a person authorised under and to the extent permitted
// by a subsisting licensing agreement from Arm Limited or its affiliates.
//
//            (C) COPYRIGHT 2018-2022 Arm Limited or its affiliates.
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

module perseus_cb_async_chi_out
  import perseus_cb_pkg::*;
  import perseus_cb_chi_pkg::*;
  `PERSEUS_CB_ASYNC_CHI_OUT_PARAM_DECL
  (
    input  wire logic clk,
    input  wire logic clk_fr,
    input  wire logic reset_n,

    input  wire logic linkactive_deactivate,
    output      logic out_qactive,

    input  wire logic                    pend,
    input  wire logic                    valid,
    input  wire logic [INPUT_WIDTH-1:0]  payload,
    output      logic                    ready,
    output      logic                    spec_ready,

    input  wire logic                    lcrdv,
    output      logic                    flitpend,
    output      logic                    flitv,
    output      logic [OUTPUT_WIDTH-1:0] flit,
    output      logic                    linkflit
);
  localparam OPCODE_W = $bits(OPCODE_T);

  logic [(INPUT_WIDTH-1):0]  cdc_fifo_payload;
  logic                      credit_count_en;
  logic [3:0]                credit_count_in;
  logic [3:0]                credit_count_q;
  logic                      flit_en;
  logic                      flitv_en;
  logic                      flitv_in;
  logic                      flitv_q;
  logic                      flitv_mask;
  logic                      lcrdv_q;
  logic                      linkflit_in;
  logic                      linkflit_q;
  logic                      max_credits_received;

  assign flitpend = pend | linkactive_deactivate;
  assign linkflit_in = linkactive_deactivate & (credit_count_in[3:0] != 4'b0000);
  assign flitv_in = valid | linkflit_in;

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      flitv_q <= 1'b0;
    else if (flitv_en)
      flitv_q <= flitv_in;

  assign flitv_en = flitv_in | flitv_q;


  always_ff @(posedge clk)
    if (flit_en)
      cdc_fifo_payload[(INPUT_WIDTH-1):0] <= payload[(INPUT_WIDTH-1):0];

  assign flit_en = valid;

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      linkflit_q <= 1'b0;
    else if (flitv_en)
      linkflit_q <= linkflit_in;

  if( DOUBLE_PUMPED_TX == 1 ) begin:g_dp
    assign flitv_mask = cdc_fifo_payload[INPUT_WIDTH-1];
  end else begin:g_ndp
    assign flitv_mask = 1'b1; 
  end

  assign flitv                  = flitv_q & flitv_mask;
  assign flit[OUTPUT_WIDTH-1:0] = cdc_fifo_payload[OUTPUT_WIDTH-1:0];
  assign linkflit               = linkflit_q;

  always_ff @(posedge clk_fr or negedge reset_n)
    if (~reset_n)
      lcrdv_q <= 1'b0;
    else
      lcrdv_q <= lcrdv;

  always_ff @(posedge clk_fr or negedge reset_n)
    if (~reset_n)
      credit_count_q[3:0] <= 4'b0000;
    else if (credit_count_en)
      credit_count_q[3:0] <= credit_count_in[3:0];

  assign credit_count_en = | {lcrdv_q, flitv_q};

  assign credit_count_in[3:0] = credit_count_q[3:0] + {3'b000, lcrdv_q} - {3'b000, flitv_q & flitv_mask};

  assign spec_ready = |(credit_count_in[3:0] + {3'b000, lcrdv_q});

  assign ready = (| {credit_count_in[3:0], lcrdv}) & ~linkactive_deactivate;

  assign out_qactive = flitv_q & ~linkflit_q;

  assign max_credits_received = (credit_count_q[3:0] == MAX_CREDITS[3:0]);

endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
