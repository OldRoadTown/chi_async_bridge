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

module perseus_cb_axi_channel_async_tx `PERSEUS_CB_AXI_CHANNEL_ASYNC_TX_PARAM_DECL
(

  input wire              clk,
  input wire              reset_n,
  input wire              dftcgen,

  input wire              block_fifo_input_pwrdn,
  input wire              block_interface_cg,
  output wire             input_empty,
  output wire             tx_fifo_empty,
  output wire             tx_rptr_sync_zero,
  input wire              fifo_reset_wptr,

  input wire              avalid,
  input wire [WIDTH-1:0]  adata,
  output wire             aready,

  output wire [DEPTH-1:0]       wptr,
  output wire [DEPTH*WIDTH-1:0] fifo_data,
  input wire  [DEPTH-1:0]       rptr,

  output wire                   tx_qactive,
  output wire                   in_qactive,
  input wire                    force_rcg_enable
);







  wire                                   clk_g;
  wire [1:0]                             fifo_full;
  wire [(WIDTH-1):0]                     payload0;
  wire [(WIDTH-1):0]                     payload1;
  wire                                   rcg_en;
  wire [1:0]                             valid;



  perseus_cb_async_axi_in `PERSEUS_CB_ASYNC_AXI_IN_PARAM_INST u_axi_in (
    .aready                                                                     ( aready ),
    .in_qactive                                                                 ( in_qactive ),
    .input_empty                                                                ( input_empty ),
    .payload0                                                                   ( payload0[WIDTH-1:0] ),
    .payload1                                                                   ( payload1[WIDTH-1:0] ),
    .valid                                                                      ( valid[1:0] ),

    .adata                                                                      ( adata[WIDTH-1:0] ),
    .avalid                                                                     ( avalid ),
    .fifo_full                                                                  ( fifo_full[1:0] )
  ); 

  perseus_cb_async_tx  `PERSEUS_CB_ASYNC_TX_PARAM_INST u_tx (
    .fifo_data                                                                  ( fifo_data[WIDTH*DEPTH-1:0] ),
    .fifo_full                                                                  ( fifo_full[1:0] ),
    .tx_fifo_empty                                                              ( tx_fifo_empty ),
    .tx_qactive                                                                 ( tx_qactive ),
    .tx_rptr_sync_zero                                                          ( tx_rptr_sync_zero ),
    .wptr                                                                       ( wptr[DEPTH-1:0] ),
    .wptr_1hot_q                                                                (  ),

    .block_fifo_input_pwrdn                                                     ( block_fifo_input_pwrdn ),
    .block_interface_cg                                                         ( block_interface_cg ),
    .clk                                                                        ( clk_g ),
    .fifo_reset_wptr                                                            ( fifo_reset_wptr ),
    .payload0                                                                   ( payload0[WIDTH-1:0] ),
    .payload1                                                                   ( payload1[WIDTH-1:0] ),
    .reset_n                                                                    ( reset_n ),
    .rptr                                                                       ( rptr[DEPTH-1:0] ),
    .spec_valid                                                                 ( valid[1:0] ),
    .pend                                                                       ( 2'b00 ), 
    .valid                                                                      ( valid[1:0] )
  ); 


  assign rcg_en = (tx_qactive | in_qactive |  
                   fifo_reset_wptr         |  
                   force_rcg_enable);

  perseus_cell_clkgate u_rcg  (  .clk       (clk),
                                 .enable_i  (rcg_en),
                                 .dftcgen   (dftcgen),
                                 .clk_gated (clk_g));
endmodule 

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
