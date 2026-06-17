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

module perseus_cb_async_rx
  import perseus_cb_pkg::*;
  `PERSEUS_CB_ASYNC_RX_PARAM_DECL
  (
    input  wire logic clk_rx,
    input  wire logic clk_wptr,
    input  wire logic clk_fr,
    input  wire logic reset_n,

    input  wire logic block_fifo_output_pwrdn,
    input  wire logic block_interface_cg,
    input  wire logic fifo_reset_rptr,
    output      logic rx_wptr_sync_zero,
    output      logic rx_qactive,

    output      logic                   rx_pend,
    output      logic                   pend,
    output      logic [1:0]             valid,
    output      logic [WIDTH-1:0]       payload0,
    output      logic [WIDTH-1:0]       payload1,
    input  wire logic [1:0]             ready,
    input  wire logic [1:0]             spec_ready,

    input  wire logic [DEPTH-1:0]       wptr,
    output      logic [DEPTH-1:0]       rptr,
    input  wire logic [WIDTH*DEPTH-1:0] fifo_data
);

  logic                                 any_entry_valid;
  logic [(DEPTH-1):0]                   fifo_valid;
  logic                                 fifo_valid_at_rptr_1hot;
  logic                                 fifo_valid_at_rptr_1hot_plus1;
  logic                                 rptr_1hot_even;
  logic [(DEPTH-1):0]                   rptr_1hot_in;
  logic [(DEPTH-1):0]                   rptr_1hot_plus1;
  logic [(DEPTH-1):0]                   rptr_1hot_q;
  logic [(DEPTH-1):0]                   rptr_mux_ctrl0;
  logic [(DEPTH-1):0]                   rptr_mux_ctrl1;
  logic [1:0]                           rptr_advance;
  logic                                 rptr_en;
  logic [(DEPTH-1):0]                   rptr_in;
  logic                                 rptr_mux_en;
  logic [(DEPTH-1):0]                   rptr_q;
  logic [DEPTH-1:0]                     wptr_sync_q;

  genvar i;
  genvar j;

  generate if (CPU_DOMAIN == 1) begin: g_sync_cpu
    for (i=0 ; i < DEPTH ; i=i+1) begin: g_i
      perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_fifo_wptr_sync (
        .clk     (clk_wptr),
        .reset_n (reset_n),
        .din_i   (wptr[i]),
        .dout_o  (wptr_sync_q[i])
        );
    end
  end else begin: g_sync_sys
    for (i=0 ; i < DEPTH ; i=i+1) begin: g_i
      perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_fifo_wptr_sync (
        .clk     (clk_wptr),
        .reset_n (reset_n),
        .din_i   (wptr[i]),
        .dout_o  (wptr_sync_q[i])
        );
    end
  end
  endgenerate

  always_ff @(posedge clk_rx or negedge reset_n)
    if (~reset_n)
      rptr_q[(DEPTH-1):0] <= {DEPTH{1'b0}};
    else if (rptr_en)
      rptr_q[(DEPTH-1):0] <= rptr_in[(DEPTH-1):0];

  assign rptr_en = |{ rptr_advance[1:0], fifo_reset_rptr };

  always_ff @(posedge clk_rx or negedge reset_n)
    if (~reset_n)
      rptr_1hot_q[(DEPTH-1):1] <= {(DEPTH-1){1'b0}};
    else if (rptr_en)
      rptr_1hot_q[(DEPTH-1):1] <= rptr_1hot_in[(DEPTH-1):1];

  always_ff @(posedge clk_rx or negedge reset_n)
    if (~reset_n)
      rptr_1hot_q[0] <= 1'b1;
    else if (rptr_en)
      rptr_1hot_q[0] <= rptr_1hot_in[0];

  generate
    if (DOUBLE_PUMPED == 0) begin: g_npd
      assign rptr_in[DEPTH-1:0]      = fifo_reset_rptr ? {DEPTH{1'b0}} :                                  
                                                         {rptr_q[DEPTH-2:0], ~rptr_q[DEPTH-1]};           

      assign rptr_1hot_in[DEPTH-1:0] = fifo_reset_rptr ? {{DEPTH-1{1'b0}}, 1'b1} :                                  
                                                         {rptr_1hot_q[DEPTH-2:0], rptr_1hot_q[DEPTH-1]};            

      assign rptr_advance[0] = fifo_valid_at_rptr_1hot & ready[0] & ~block_interface_cg & ~block_fifo_output_pwrdn;
      assign rptr_advance[1] = 1'b0;

      assign rptr_mux_ctrl0[DEPTH-1:0] = rptr_1hot_q[DEPTH-1:0];
      assign rptr_mux_ctrl1[DEPTH-1:0] = {DEPTH{1'b0}};   

      perseus_cb_async_rx_mux #(
        .DEPTH (DEPTH),
        .WIDTH (WIDTH) )
      u_perseus_cb_async_rx_mux(
        .data_i (fifo_data[WIDTH*DEPTH-1:0]),
        .ctrl_i (rptr_mux_ctrl0[DEPTH-1:0]),
        .data_o (payload0[WIDTH-1:0]) );

      assign payload1[WIDTH-1:0] = {WIDTH{1'b0}};

    end else begin: g_dp
      assign rptr_in[DEPTH-1:0]      = fifo_reset_rptr ? {DEPTH{1'b0}} :                                  
                                       (& valid[1:0])  ? {rptr_q[DEPTH-3:0], ~rptr_q[DEPTH-1:DEPTH-2]} :  
                                                         {rptr_q[DEPTH-2:0], ~rptr_q[DEPTH-1]};           

      assign rptr_1hot_in[DEPTH-1:0] = fifo_reset_rptr ? {{DEPTH-1{1'b0}}, 1'b1} :                                  
                                       (& valid[1:0])  ? {rptr_1hot_q[DEPTH-3:0], rptr_1hot_q[DEPTH-1:DEPTH-2]} :   
                                                         {rptr_1hot_q[DEPTH-2:0], rptr_1hot_q[DEPTH-1]};            
      assign rptr_advance[0] = fifo_valid_at_rptr_1hot & ready[0] & ~block_interface_cg & ~block_fifo_output_pwrdn;
      assign rptr_advance[1] = rptr_advance[0] ? ( fifo_valid_at_rptr_1hot_plus1 & ready[1] & spec_ready[0]) :
                                                 ( fifo_valid_at_rptr_1hot & ready[1] & ~block_interface_cg & ~block_fifo_output_pwrdn &
                                                   ~spec_ready[0] );

      assign rptr_mux_ctrl0[DEPTH-1:0] = rptr_1hot_q[DEPTH-1:0];
      assign rptr_mux_ctrl1[DEPTH-1:0] = spec_ready[0] ? rptr_1hot_plus1[DEPTH-1:0] : rptr_1hot_q[DEPTH-1:0];

      perseus_cb_async_rx_mux #(
        .DEPTH (DEPTH),
        .WIDTH (WIDTH) )
      u_perseus_cb_async_rx_mux_0(
        .data_i (fifo_data[WIDTH*DEPTH-1:0]),
        .ctrl_i (rptr_mux_ctrl0[DEPTH-1:0]),
        .data_o (payload0[WIDTH-1:0]) );

      perseus_cb_async_rx_mux #(
        .DEPTH (DEPTH),
        .WIDTH (WIDTH) )
      u_perseus_cb_async_rx_mux_1(
        .data_i (fifo_data[WIDTH*DEPTH-1:0]),
        .ctrl_i (rptr_mux_ctrl1[DEPTH-1:0]),
        .data_o (payload1[WIDTH-1:0]) );

    end
  endgenerate

  assign rptr_1hot_plus1[DEPTH-1:0] = {rptr_1hot_q[DEPTH-2:0], rptr_1hot_q[DEPTH-1]};

  assign any_entry_valid = (wptr_sync_q[DEPTH-1:0] != rptr_q[DEPTH-1:0]);

  assign fifo_valid[DEPTH-1:0] = wptr_sync_q[DEPTH-1:0] ^ rptr_q[DEPTH-1:0];

  assign fifo_valid_at_rptr_1hot       = | (fifo_valid[DEPTH-1:0] & rptr_1hot_q[DEPTH-1:0]);
  assign fifo_valid_at_rptr_1hot_plus1 = | (fifo_valid[DEPTH-1:0] & rptr_1hot_plus1[DEPTH-1:0]);

  assign valid[1:0] = rptr_advance[1:0];

  assign rptr[DEPTH-1:0] = rptr_q[DEPTH-1:0];

  assign pend = any_entry_valid & ~block_fifo_output_pwrdn;

  assign rx_pend = any_entry_valid & ~block_fifo_output_pwrdn;

  assign rx_wptr_sync_zero = (wptr_sync_q[DEPTH-1:0] == {DEPTH{1'b0}});

  assign rx_qactive = any_entry_valid;


endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
