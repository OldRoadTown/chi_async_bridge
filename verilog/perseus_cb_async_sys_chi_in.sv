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

module perseus_cb_async_sys_chi_in
  import perseus_cb_pkg::*;
  import perseus_cb_chi_pkg::*;
  `PERSEUS_CB_ASYNC_SYS_CHI_IN_PARAM_DECL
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

  logic [1:0]                             credit_count_ns;
  logic [1:0]                             credit_count_q;
  logic                                   flitv_qual;
  logic                                   lcrdv_ns;
  logic                                   lcrdv_q;
  logic                                   linkflit_ctl;
  logic                                   linkflit_qual;
  logic                                   skid_count_fifo_bypass;
  logic                                   skid_count_fifo_pop;
  logic [1:0]                             skid_count_ns;
  logic [1:0]                             skid_count_q;
  logic [(INPUT_WIDTH-1):0]               skid_data_q;
  logic                                   skid_fifo_bypass;
  logic                                   skid_fifo_empty;
  logic                                   skid_fifo_full;
  logic                                   skid_fifo_pop;
  logic                                   skid_fifo_push;
  logic                                   skid_fifo_spec_push;
  logic                                   skidv_out_q;
  logic                                   speclcrdv_ns;

  PAYLD_T   tmp_flit;

  assign tmp_flit     = PAYLD_T'(flit);
  assign linkflit_ctl = (SYS_CHI == 1) ? linkflit : 1'b0;

  assign linkflit_qual = flitv & linkflit_ctl;

  assign flitv_qual = flitv & ~linkflit_ctl;


  perseus_cb_skid_fifo #(
    .FIFO_WIDTH (INPUT_WIDTH),
    .FIFO_DEPTH (SKID_DEPTH)
  ) u_skid_fifo (
    .clk          ( clk                          ) ,
    .reset_n      ( reset_n                      ) ,
    .data_in      ( flit[INPUT_WIDTH-1:0]        ) ,
    .data_out     ( skid_data_q[INPUT_WIDTH-1:0] ) ,

    .valid_out    ( skidv_out_q                  ) ,  
    .push         ( skid_fifo_push               ) ,
    .pop          ( skid_fifo_pop                ) ,
    .spec_push    ( skid_fifo_spec_push          ) ,

    .fifo_empty   ( skid_fifo_empty              ) ,
    .fifo_full    ( skid_fifo_full               )
  );

  assign skid_fifo_push =  flitv_qual  & (fifo_full | ~skid_fifo_empty);

  assign skid_fifo_spec_push = flitpend_q & (fifo_full | ~skid_fifo_empty) & ~skid_fifo_full;

  assign skid_fifo_pop  =  ~fifo_full & ~skid_fifo_empty;

  assign skid_fifo_bypass = flitv_qual & ~fifo_full & skid_fifo_empty;

  assign skid_count_fifo_bypass = (skid_fifo_push & skid_fifo_pop) | skid_fifo_bypass | linkflit_qual;

  assign skid_count_fifo_pop = ~skid_fifo_push & skid_fifo_pop;

  assign skid_count_ns[1:0] = skid_count_q[1:0] + {1'b0,skid_count_fifo_bypass} +
                              {1'b0,skid_count_fifo_pop} - {1'b0,lcrdv_ns};

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      skid_count_q[1:0] <= SKID_DEPTH[1:0];
    else
      skid_count_q[1:0] <= skid_count_ns[1:0];

  assign credit_count_ns[1:0] = credit_count_q[1:0] + {1'b0,lcrdv_ns} - {1'b0,(flitv & ~speclcrdv_ns)};

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      credit_count_q[1:0] <= 2'b00;
    else
      credit_count_q[1:0] <= credit_count_ns[1:0];

  assign any_link_credits = (|credit_count_q[1:0]);


  generate if ((SYS_CHI == 1) & (SKID_DEPTH == 1)) begin: g_lcrdv_spec
      assign lcrdv_ns = linkactive_run & (credit_count_q[1:0] == 2'b00) & (~skidv_out_q | ~fifo_full);

      assign speclcrdv_ns = linkactive_run & (credit_count_q[1:0] != 2'b00) & ~skidv_out_q & ~fifo_full;
  end 
  else begin: g_lcrdv_normal

    assign lcrdv_ns = linkactive_run & ((skid_count_q[1:0] != 2'b00) | skid_count_fifo_bypass | skid_count_fifo_pop);
    assign speclcrdv_ns = 1'b0;

  end 
  endgenerate

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      lcrdv_q <= 1'b0;
    else
      lcrdv_q <= lcrdv_ns;

  assign lcrdv        = (SKID_DEPTH > 1) ? lcrdv_q : lcrdv_ns;
  assign spec_lcrdv   = (SKID_DEPTH > 1) ? 1'b0    : speclcrdv_ns;

  assign valid = flitv_qual | ~skid_fifo_empty;

  assign spec_valid = flitpend_q | ~skid_fifo_empty;

  if( DOUBLE_PUMPED== 1) begin:g_dp_skid
    assign payload[OUTPUT_WIDTH-1:0] = skid_fifo_empty ? {valid, flit[INPUT_WIDTH-1:0]} : {valid, skid_data_q[INPUT_WIDTH-1:0]};
  end else begin:g_ndp_skid
    assign payload[OUTPUT_WIDTH-1:0] = skid_fifo_empty ? flit[INPUT_WIDTH-1:0] : skid_data_q[INPUT_WIDTH-1:0];
  end

  assign input_empty = ~valid;

  assign in_qactive = ~skid_fifo_empty ;

  assign max_credits_supplied = (credit_count_q[1:0] == SKID_DEPTH[1:0]) & ~lcrdv_q;


endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
