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

module perseus_cb_async_cpu_chi_in
  `PERSEUS_CB_ASYNC_CPU_CHI_IN_PARAM_DECL
  (
    input  wire logic clk,
    input  wire logic reset_n,

    input  wire logic linkactive_run,
    input  wire logic linkactive_stop,
    output      logic any_link_credits,
    output      logic in_qactive,
    output      logic max_credits_supplied,

    output      logic input_empty,

    input  wire logic                    flitpend_q,
    input  wire logic                    flitv,
    input  wire logic [INPUT_WIDTH-1:0]  flit,
    input  wire logic                    linkflit,

    output      logic                    lcrdv,
    output      logic                    spec_lcrdv,

    input  wire logic                    fifo_full,

    output      logic                    valid,
    output      logic                    spec_valid,
    output      logic [OUTPUT_WIDTH-1:0] payload
);
  logic [1:0]               credit_count_ns;
  logic [1:0]               credit_count_ns_v0;
  logic [1:0]               credit_count_ns_v1;
  logic                     credit_count_q;
  logic                     lcrdv_v0;
  logic                     lcrdv_v1;
  logic [(INPUT_WIDTH-1):0] skid_data_q;
  logic                     skid_valid_en;
  logic                     skid_valid_ns;
  logic                     skid_valid_q;
  logic                     spec_skid_write;

  assign spec_skid_write = flitpend_q & fifo_full & ~skid_valid_q;

  always_ff @(posedge clk)
    if (spec_skid_write)
      skid_data_q[(INPUT_WIDTH-1):0] <= flit[(INPUT_WIDTH-1):0];

  assign skid_valid_ns = (flitv | skid_valid_q) & fifo_full;
  assign skid_valid_en = (flitv | skid_valid_q);

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      skid_valid_q <= 1'b0;
    else if (skid_valid_en)
      skid_valid_q <= skid_valid_ns;

  assign credit_count_ns_v0[1:0] = {1'b0,credit_count_q} + {1'b0,lcrdv_v0};
  assign credit_count_ns_v1[1:0] = {1'b0,credit_count_q} + {1'b0,lcrdv_v1} - 2'b01;
  assign credit_count_ns[1:0]    = flitv ? credit_count_ns_v1[1:0] : credit_count_ns_v0[1:0];

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      credit_count_q <= 1'b0;
    else
      credit_count_q <= credit_count_ns[0];

  assign any_link_credits = credit_count_q;

  assign lcrdv_v0   = linkactive_run & (~credit_count_q & (~skid_valid_q | ~fifo_full));
  assign lcrdv_v1   = linkactive_run &  ~fifo_full;
  assign lcrdv      = flitv ? lcrdv_v1 : lcrdv_v0;
  assign spec_lcrdv = 1'b0;

  assign valid = flitv | skid_valid_q;

  assign spec_valid = flitpend_q | skid_valid_q;
  assign in_qactive = spec_valid;

  assign payload[OUTPUT_WIDTH-1:0] = skid_valid_q ?  skid_data_q[OUTPUT_WIDTH-1:0] : flit[OUTPUT_WIDTH-1:0];

  assign input_empty = ~in_qactive;

  assign max_credits_supplied = credit_count_q;


endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
