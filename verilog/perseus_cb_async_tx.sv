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

module perseus_cb_async_tx
  import perseus_cb_pkg::*;
  `PERSEUS_CB_ASYNC_TX_PARAM_DECL
  (
    input  wire logic clk,
    input  wire logic reset_n,

    input  wire logic block_fifo_input_pwrdn,
    input  wire logic block_interface_cg,
    output      logic tx_fifo_empty,
    output      logic tx_rptr_sync_zero,
    input  wire logic fifo_reset_wptr,
    output      logic tx_qactive,

    input  wire logic [1:0]             valid,
    input  wire logic [1:0]             spec_valid,
    input  wire logic [1:0]             pend,
    input  wire logic [WIDTH-1:0]       payload0,
    input  wire logic [WIDTH-1:0]       payload1,
    output      logic [1:0]             fifo_full,

    output      logic [DEPTH-1:0]       wptr,
    output      logic [WIDTH*DEPTH-1:0] fifo_data,
    input  wire logic [DEPTH-1:0]       rptr,
    output      logic [DEPTH-1:0]       wptr_1hot_q
);

  logic [1:0]                fifo_alloc;
  logic [(WIDTH-1):0]        fifo_q[DEPTH-1:0];
  logic [(DEPTH-1):0]        fifo_valid;
  logic [DEPTH-1:0]          fifo_we;
  logic [DEPTH-1:0]          fifo_we0;
  logic [DEPTH-1:0]          fifo_we1;
  logic [DEPTH-1:0]          fifo_sel;
  logic [1:0]                spec_fifo_alloc;
  logic [(DEPTH-1):0]        rptr_sync_q;
  logic [(DEPTH-1):0]        wptr_1hot_in;
  logic                      wptr_en;
  logic [(DEPTH-1):0]        wptr_in;
  logic [(DEPTH-1):0]        wptr_q;
  logic [DEPTH*WIDTH-1:0]    fifo_in;
  logic                      pri_port1_q;
  logic                      pri_port1_in;
  logic [1:0]                fifo_full_int;
  logic [1:0]                valid_int;
  logic [1:0]                spec_valid_int;
  logic [1:0]                psel;
  logic [1:0]                ready;
  logic [WIDTH-1:0]          payload0_int;
  logic [WIDTH-1:0]          payload1_int;
  assign spec_fifo_alloc[1:0] = spec_valid_int[1:0] & ~fifo_full_int[1:0];

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      wptr_q[(DEPTH-1):0] <= {DEPTH{1'b0}};
    else if (wptr_en)
      wptr_q[(DEPTH-1):0] <= wptr_in[(DEPTH-1):0];

  assign wptr_en = | {fifo_alloc[1:0], fifo_reset_wptr};

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      wptr_1hot_q[(DEPTH-1):1] <= {(DEPTH-1){1'b0}};
    else if (wptr_en)
      wptr_1hot_q[(DEPTH-1):1] <= wptr_1hot_in[(DEPTH-1):1];

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      wptr_1hot_q[0] <= 1'b1;
    else if (wptr_en)
      wptr_1hot_q[0] <= wptr_1hot_in[0];

  generate
    if( DOUBLE_PUMPED == 0 ) begin:g_ndp
      assign wptr_in[DEPTH-1:0]      = fifo_reset_wptr ? {DEPTH{1'b0}} :                                    
                                                         {wptr_q[DEPTH-2:0], ~wptr_q[DEPTH-1]};             

      assign wptr_1hot_in[DEPTH-1:0] = fifo_reset_wptr ? {{(DEPTH-1){1'b0}}, 1'b1} :                         
                                                         {wptr_1hot_q[DEPTH-2:0], wptr_1hot_q[DEPTH-1]};     

      assign fifo_we[DEPTH-1:0]  = ( {DEPTH{spec_fifo_alloc[0]}} & wptr_1hot_q[DEPTH-1:0] );

      assign fifo_sel[DEPTH-1:0] = {DEPTH{1'b0}};

      assign fifo_we0[DEPTH-1:0] = {DEPTH{1'b0}};
      assign fifo_we1[DEPTH-1:0] = {DEPTH{1'b0}};

    end
    else begin:g_dp
      assign wptr_in[DEPTH-1:0]      = fifo_reset_wptr     ? {DEPTH{1'b0}} :                                    
                                       (& spec_fifo_alloc[1:0]) ? {wptr_q[DEPTH-3:0], ~wptr_q[DEPTH-1:DEPTH-2]} :    
                                                                  {wptr_q[DEPTH-2:0], ~wptr_q[DEPTH-1]};             

      assign wptr_1hot_in[DEPTH-1:0] = fifo_reset_wptr     ? {{(DEPTH-1){1'b0}}, 1'b1} :                                
                                       (& spec_fifo_alloc[1:0]) ? {wptr_1hot_q[DEPTH-3:0], wptr_1hot_q[DEPTH-1:DEPTH-2]} :  
                                                                  {wptr_1hot_q[DEPTH-2:0], wptr_1hot_q[DEPTH-1]};           

      assign fifo_we0[DEPTH-1:0] = ( {DEPTH{spec_fifo_alloc[0]}} & wptr_1hot_q[DEPTH-1:0] );
      assign fifo_we1[DEPTH-1:0] = ( {DEPTH{spec_fifo_alloc[1]}} & {wptr_1hot_q[DEPTH-2:0], wptr_1hot_q[DEPTH-1]} );

      assign fifo_we[DEPTH-1:0]  = fifo_we0[DEPTH-1:0] | fifo_we1[DEPTH-1:0];

      assign fifo_sel[DEPTH-1:0] = fifo_we1[DEPTH-1:0];

    end
  endgenerate

  genvar i;
  generate
    for (i=0; i < DEPTH; i=i+1) begin: g_fifo
      always_ff @(posedge clk)
        if (fifo_we[i])
          fifo_q[i][(WIDTH-1):0] <= fifo_sel[i] ? payload1_int[WIDTH-1:0] : payload0_int[(WIDTH-1):0];
    end
  endgenerate

  generate if (CPU_DOMAIN == 1) begin: g_sync_cpu
    for (i=0 ; i < DEPTH ; i=i+1) begin: g_i
      perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_fifo_rptr_sync (
        .clk     (clk),
        .reset_n (reset_n),
        .din_i   (rptr[i]),
        .dout_o  (rptr_sync_q[i])
        );
    end
  end else begin: g_sync_sys
    for (i=0 ; i < DEPTH ; i=i+1) begin: g_i
      perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_fifo_rptr_sync (
        .clk     (clk),
        .reset_n (reset_n),
        .din_i   (rptr[i]),
        .dout_o  (rptr_sync_q[i])
        );
    end
  end
  endgenerate

  assign fifo_valid[DEPTH-1:0] = wptr_q[DEPTH-1:0] ^ rptr_sync_q[DEPTH-1:0];

  assign fifo_full_int[0] = | {block_fifo_input_pwrdn, block_interface_cg,(fifo_valid[DEPTH-1:0] & wptr_1hot_q[DEPTH-1:0])};
  assign fifo_full_int[1] = | {fifo_full_int[0], (fifo_valid[DEPTH-1:0] & {wptr_1hot_q[DEPTH-2:0], wptr_1hot_q[DEPTH-1]})};

  assign wptr[DEPTH-1:0] = wptr_q[DEPTH-1:0];

  generate
    for (i=0; i < DEPTH; i=i+1) begin: g_fifo_data
      assign fifo_data[(i+1)*WIDTH-1:i*WIDTH] = fifo_q[i][WIDTH-1:0];
    end
  endgenerate

  assign tx_fifo_empty = ~(| fifo_valid[DEPTH-1:0]);

  assign tx_rptr_sync_zero = (rptr_sync_q[DEPTH-1:0] == {DEPTH{1'b0}});

  assign tx_qactive = ~tx_fifo_empty;

  if( DOUBLE_PUMPED == 0 ) begin:g_ndp_pri
    assign fifo_full[1:0]          = fifo_full_int[1:0];
    assign valid_int[1:0]          = valid[1:0];
    assign spec_valid_int[1:0]     = spec_valid[1:0];
    assign payload0_int[WIDTH-1:0] = payload0[WIDTH-1:0];
    assign payload1_int[WIDTH-1:0] = payload1[WIDTH-1:0];

    assign pri_port1_in = 1'b0;
    assign pri_port1_q  = 1'b0;
    assign psel[1:0]    = 2'b00;
    assign ready[1:0]   = 2'b00;

    assign fifo_alloc[1:0] = valid_int[1:0] & ~fifo_full_int[1:0];

  end else begin:g_dp_pri

    always_comb begin
      case( pend[1:0] )
        2'b00  : pri_port1_in = pri_port1_q;
        2'b01  : pri_port1_in = 1'b0;
        2'b10  : pri_port1_in = 1'b1;
        2'b11  : pri_port1_in = ~pri_port1_q;
        default: pri_port1_in = 1'bx;
      endcase
    end

    always_ff @(posedge clk or negedge reset_n) begin
      if (~reset_n)
        pri_port1_q <= 1'b0;
      else
        pri_port1_q <= pri_port1_in;
    end

    assign ready[0] = ~fifo_full_int[1] | (~spec_valid[1] & ~fifo_full_int[0]) | (~pri_port1_q & ~fifo_full_int[0]);
    assign ready[1] = ~fifo_full_int[1] | (~spec_valid[0] & ~fifo_full_int[0]) | ( pri_port1_q & ~fifo_full_int[0]);

    assign psel[0] = (pri_port1_q & spec_valid[1]) | (~pri_port1_q & spec_valid[1] & ~spec_valid[0]);
    assign psel[1] = ~psel[0];

    assign payload0_int[WIDTH-1:0] =  psel[0] ? payload1[WIDTH-1:0] : payload0[WIDTH-1:0];
    assign payload1_int[WIDTH-1:0] =  psel[1] ? payload1[WIDTH-1:0] : payload0[WIDTH-1:0];

    assign valid_int[0] = psel[0] ? (valid[1] & ready[1]) : (valid[0] & ready[0]);
    assign valid_int[1] = psel[1] ? (valid[1] & ready[1]) : (valid[0] & ready[0]);
    assign spec_valid_int[0] = psel[0] ? spec_valid[1] : spec_valid[0];
    assign spec_valid_int[1] = psel[1] ? spec_valid[1] : spec_valid[0];

    assign fifo_full[0] = ~ready[0];
    assign fifo_full[1] = ~ready[1];

    assign fifo_alloc[1:0] = valid_int[1:0];
  end


endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
