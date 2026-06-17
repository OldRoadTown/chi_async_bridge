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

module perseus_cb_axi_channel_async_rx `PERSEUS_CB_AXI_CHANNEL_ASYNC_RX_PARAM_DECL
(

  input wire                    clk,
  input wire                    reset_n,
  input wire                    dftcgen,

  input wire                    block_interface_cg,
  input wire                    block_fifo_output_pwrdn,
  input wire                    fifo_reset_rptr,
  output wire                   rx_wptr_sync_zero,
  output wire                   rx_pend,

  input wire  [DEPTH-1:0]       wptr,
  input wire  [DEPTH*WIDTH-1:0] fifo_data,
  output wire [DEPTH-1:0]       rptr,

  input wire                    aready,
  output wire                   avalid,
  output wire [WIDTH-1:0]       adata,

  output wire                   rx_qactive,
  output wire                   out_qactive,
  input wire                    force_rcg_enable

);







  wire                                   clk_fr;
  wire                                   clk_rx;
  wire [(WIDTH-1):0]                     payload0;
  wire [(WIDTH-1):0]                     payload1;
  wire                                   ready;
  wire                                   rx_rcg_en;
  wire                                   unused_pend;
  wire [1:0]                             valid;

  perseus_cb_async_rx `PERSEUS_CB_ASYNC_RX_PARAM_INST u_rx (
    .payload0                                                                   ( payload0[WIDTH-1:0] ),
    .payload1                                                                   ( payload1[WIDTH-1:0] ),
    .pend                                                                       ( unused_pend ),
    .rptr                                                                       ( rptr[DEPTH-1:0] ),
    .rx_pend                                                                    ( rx_pend ),
    .rx_qactive                                                                 ( rx_qactive ),
    .rx_wptr_sync_zero                                                          ( rx_wptr_sync_zero ),
    .valid                                                                      ( valid[1:0] ),

    .block_fifo_output_pwrdn                                                    ( block_fifo_output_pwrdn ),
    .block_interface_cg                                                         ( block_interface_cg ),
    .clk_rx                                                                     ( clk_rx ),
    .clk_wptr                                                                   ( clk_fr ),
    .clk_fr                                                                     ( clk_fr ),
    .fifo_data                                                                  ( fifo_data[WIDTH*DEPTH-1:0] ),
    .fifo_reset_rptr                                                            ( fifo_reset_rptr ),
    .ready                                                                      ( {1'b0,ready} ),
    .spec_ready                                                                 ( 2'b00 ), 
    .reset_n                                                                    ( reset_n ),
    .wptr                                                                       ( wptr[DEPTH-1:0] )
  ); 

  perseus_cb_async_axi_out `PERSEUS_CB_ASYNC_AXI_OUT_PARAM_INST u_axi_out (
    .adata                                                                      ( adata[WIDTH-1:0] ),
    .avalid                                                                     ( avalid ),
    .out_qactive                                                                ( out_qactive ),
    .ready                                                                      ( ready ),

    .aready                                                                     ( aready ),
    .clk                                                                        ( clk_rx ),
    .payload0                                                                   ( payload0[WIDTH-1:0] ),
    .payload1                                                                   ( payload1[WIDTH-1:0] ),
    .reset_n                                                                    ( reset_n ),
    .valid                                                                      ( valid[1:0] )
  ); 


  assign rx_rcg_en = (rx_qactive | out_qactive |   
                   fifo_reset_rptr          |   
                   force_rcg_enable);

  perseus_cell_clkgate u_rx_rcg               (
                                                 .clk       (clk),
                                                 .enable_i  (rx_rcg_en),
                                                 .dftcgen   (dftcgen),
                                                 .clk_gated (clk_rx));

  assign clk_fr  = clk;




endmodule 

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
