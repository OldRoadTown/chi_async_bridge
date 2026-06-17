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

module perseus_cb_axistream_arb
  import perseus_cb_pkg::*;
#(
  parameter      PKT_INTERLEAVE = 0,
  parameter      NUM_ARB = 2
)
(
  input wire logic clk,
  input wire logic reset_n,

  input wire logic            [NUM_ARB-1:0] valid_i,
  input wire xpt_axi_payld_t  [NUM_ARB-1:0] payload_i,
  output     logic            [NUM_ARB-1:0] ready_o,

  input wire logic                          ready_i,
  output     logic                          valid_o,
  output     xpt_axi_payld_t                payload_o
);

  localparam INCR = 1;
  localparam MAX = NUM_ARB - 1;
  localparam COUNT_W = ((NUM_ARB>1) ? $clog2(NUM_ARB) : 1);

  logic [NUM_ARB-1:0]    arb_1hot_in;
  logic [NUM_ARB-1:0]    arb_1hot_req_in;
  logic [NUM_ARB-1:0]    arb_1hot_q;
  logic                  arb_en;
  logic                  tlast_seen_q;
  logic                  tlast_seen_in;
  logic                  rr_counter_en;
  logic [COUNT_W-1:0]    rr_counter_q;
  logic [COUNT_W-1:0]    next_rr_counter;
  logic                  valid_arb;
  xpt_axi_payld_t        payload_arb;


  assign rr_counter_en = valid_arb & ready_i & payload_arb.tlast;
  assign next_rr_counter = ((rr_counter_q >= MAX[COUNT_W-1:0]) ? {COUNT_W{1'b0}} :
                                                                 (rr_counter_q + INCR[COUNT_W-1:0]));

  always_ff @(posedge clk or negedge reset_n)
  if (~reset_n) begin
    rr_counter_q <= {COUNT_W{1'b0}};
  end else if (rr_counter_en) begin
    rr_counter_q <= next_rr_counter;
  end

  perseus_cb_rr_arb #( .WIDTH(NUM_ARB) ) u_arb (
    .clk          ( clk                          ),
    .reset_n      ( reset_n                      ),
    .rr_counter_i ( rr_counter_q[COUNT_W-1:0]    ),
    .requests_i   ( valid_i[NUM_ARB-1:0]         ),
    .arb_o        ( arb_1hot_req_in[NUM_ARB-1:0] )
  );

  if( PKT_INTERLEAVE == 0 ) begin:g_no_intlve


    assign arb_en = |valid_i[NUM_ARB-1:0];

    assign arb_1hot_in[NUM_ARB-1:0] = (rr_counter_en | (tlast_seen_q & ~valid_arb)) ? arb_1hot_req_in[NUM_ARB-1:0]
                                                                                    : arb_1hot_q     [NUM_ARB-1:0];
    always_ff @(posedge clk or negedge reset_n)
    if (~reset_n) begin
      arb_1hot_q[NUM_ARB-1:0] <= {{NUM_ARB-1{1'b0}}, 1'b1};
    end else if(arb_en) begin
      arb_1hot_q[NUM_ARB-1:0] <= arb_1hot_in[NUM_ARB-1:0];
    end

    assign tlast_seen_in = rr_counter_en;

    always_ff @(posedge clk or negedge reset_n)
    if (~reset_n) begin
      tlast_seen_q <= 1'b1;
    end else if(arb_en) begin
      tlast_seen_q <= tlast_seen_in;
    end

    assign valid_arb = |(valid_i[NUM_ARB-1:0] & arb_1hot_q[NUM_ARB-1:0]);

  end else begin:g_pkt_no_intlve
    assign arb_1hot_q [NUM_ARB-1:0] = arb_1hot_req_in[NUM_ARB-1:0];
    assign arb_1hot_in[NUM_ARB-1:0] = {NUM_ARB{1'b0}};
    assign arb_en                   = 1'b0;
    assign tlast_seen_in            = 1'b0;
    assign tlast_seen_q             = 1'b0;

    assign valid_arb = |valid_i[NUM_ARB-1:0];

  end

  always_comb begin:g_muxor_payld
    payload_arb = {$bits(xpt_axi_payld_t){1'b0}};
    for( integer i=0; i<NUM_ARB; i++ ) begin
       payload_arb = payload_arb | ({$bits(xpt_axi_payld_t){arb_1hot_q[i]}} & payload_i[i]);
    end
  end


  for( genvar i=0; i<NUM_ARB; i++ ) begin:g_mux_rdy
    assign ready_o[i] = arb_1hot_q[i] ? ready_i : 1'b0;
  end

  assign valid_o   = valid_arb;
  assign payload_o = payload_arb;

endmodule
