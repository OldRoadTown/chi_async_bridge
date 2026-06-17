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

module perseus_cb_chi_channel_async_rx
  import perseus_cb_pkg::*;
  import perseus_cb_chi_pkg::*;
  `PERSEUS_CB_CHI_CHANNEL_ASYNC_RX_PARAM_DECL
  (
    input  wire logic clk,
    input  wire logic clk_chi_wptr,
    input  wire logic reset_n,
    input  wire logic dftcgen,

    input  wire logic block_interface_cg,
    input  wire logic block_fifo_output_pwrdn,
    input  wire logic fifo_reset_rptr,
    output      logic rx_wptr_sync_zero,

    input  wire logic linkactive_deactivate,

    output      logic rx_pend,

    input  wire logic [DEPTH-1:0]             wptr,
    input  wire logic [DEPTH*INPUT_WIDTH-1:0] fifo_data,
    output      logic [DEPTH-1:0]             rptr,

    input  wire logic   [DOUBLE_PUMPED:0]     lcrdv,
    output      logic   [DOUBLE_PUMPED:0]     flitpend,
    output      logic   [DOUBLE_PUMPED:0]     flitv,
    output      logic   [DOUBLE_PUMPED:0]     linkflit,
    output      PAYLD_T [DOUBLE_PUMPED:0]     flit,

    output      logic rx_qactive,
    output      logic out_qactive,
    input  wire logic force_rcg_enable
);

  logic                                   clk_fr;
  logic                                   clk_rx;
  logic                                   clk_wptr;
  logic                                   pend;
  logic                                   rx_rcg_en;
  logic [1:0]                             valid;
  logic [1:0]                             ready;
  logic [1:0]                             spec_ready; 
  logic [1:0] [(INPUT_WIDTH-1):0]         payload;
  logic [DOUBLE_PUMPED:0]                 out_qactive_int;

  perseus_cb_async_rx `PERSEUS_CB_ASYNC_RX_CHI_PARAM_INST u_rx (
    .payload0                ( payload[0]                       ) ,
    .payload1                ( payload[1]                       ) ,
    .pend                    ( pend                             ) ,
    .rptr                    ( rptr[DEPTH-1:0]                  ) ,
    .rx_pend                 ( rx_pend                          ) ,
    .rx_qactive              ( rx_qactive                       ) ,
    .rx_wptr_sync_zero       ( rx_wptr_sync_zero                ) ,
    .valid                   ( valid[1:0]                       ) ,

    .block_fifo_output_pwrdn ( block_fifo_output_pwrdn          ) ,
    .block_interface_cg      ( block_interface_cg               ) ,
    .clk_rx                  ( clk_rx                           ) ,
    .clk_wptr                ( clk_wptr                         ) ,
    .clk_fr                  ( clk_fr                           ) ,
    .fifo_data               ( fifo_data[INPUT_WIDTH*DEPTH-1:0] ) ,
    .fifo_reset_rptr         ( fifo_reset_rptr                  ) ,
    .ready                   ( ready[1:0]                       ) ,
    .spec_ready              ( spec_ready[1:0]                  ) ,
    .reset_n                 ( reset_n                          ) ,
    .wptr                    ( wptr[DEPTH-1:0]                  )
  ); 

  for( genvar chnl=0; chnl<(DOUBLE_PUMPED+1); chnl++ ) begin:g_chi_out_block
    perseus_cb_async_chi_out `PERSEUS_CB_ASYNC_CHI_OUT_PARAM_INST u_chi_out (
      .flit                  ( flit[chnl]                ) ,
      .flitpend              ( flitpend[chnl]            ) ,
      .flitv                 ( flitv[chnl]               ) ,
      .linkflit              ( linkflit[chnl]            ) ,
      .out_qactive           ( out_qactive_int[chnl]     ) ,
      .ready                 ( ready[chnl]               ) ,
      .spec_ready            ( spec_ready[chnl]          ) ,

      .clk                   ( clk_rx                    ) ,
      .clk_fr                ( clk_fr                    ) ,
      .reset_n               ( reset_n                   ) ,
      .linkactive_deactivate ( linkactive_deactivate     ) ,
      .pend                  ( pend                      ) ,
      .lcrdv                 ( lcrdv[chnl]               ) ,
      .payload               ( payload[chnl]             ) ,
      .valid                 ( valid[chnl]               )
    ); 
  end

  generate
    if( DOUBLE_PUMPED==0 ) begin:g_ndp_tieoff
      assign ready[1]           = 1'b0;
      assign spec_ready[1]      = 1'b0;
    end
  endgenerate

  assign out_qactive = |out_qactive_int[DOUBLE_PUMPED:0];

  assign rx_rcg_en = (rx_qactive | out_qactive |   
                      linkactive_deactivate    |   
                      fifo_reset_rptr          |   
                      force_rcg_enable);

  perseus_cell_clkgate u_rx_rcg   (
                                  .clk       (clk),
                                  .enable_i  (rx_rcg_en),
                                  .dftcgen   (dftcgen),
                                  .clk_gated (clk_rx));


  assign clk_wptr = (WPTR_RCG == 1) ? clk_chi_wptr : clk;

  assign clk_fr  = clk;
endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE

