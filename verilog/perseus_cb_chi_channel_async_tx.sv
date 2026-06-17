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

module perseus_cb_chi_channel_async_tx
  import perseus_cb_pkg::*;
  import perseus_cb_chi_pkg::*;
  `PERSEUS_CB_CHI_CHANNEL_ASYNC_TX_PARAM_DECL
  (
    input  wire logic clk,
    input  wire logic reset_n,
    input  wire logic dftcgen,

    input  wire logic tx_drain_request,
    output      logic tx_disc_drained,

    input  wire logic linkactive_run,
    input  wire logic linkactive_stop,
    output      logic any_link_credits,
    input  wire logic block_fifo_input_pwrdn,
    input  wire logic block_interface_cg,
    output      logic input_empty,
    output      logic tx_fifo_empty,
    output      logic tx_rptr_sync_zero,
    input  wire logic fifo_reset_wptr,

    input  wire logic   [DOUBLE_PUMPED:0]      flitpend,
    input  wire logic   [DOUBLE_PUMPED:0]      flitv,
    input       PAYLD_T [DOUBLE_PUMPED:0]      flit,
    input  wire logic   [DOUBLE_PUMPED:0]      linkflit,
    output      logic   [DOUBLE_PUMPED:0]      lcrdv,
    output      logic   [DOUBLE_PUMPED:0]      spec_lcrdv,

    output      logic [DEPTH-1:0]              wptr,
    output      logic [DEPTH*OUTPUT_WIDTH-1:0] fifo_data,
    input  wire logic [DEPTH-1:0]              rptr,

    output      logic tx_qactive,
    output      logic in_qactive,
    input  wire logic force_rcg_enable
);

  logic                                   clk_g;
  logic                                   rcg_en;
  logic                                   rcg_flitpend;
  logic [1:0]                             fifo_full;
  logic [1:0] [(OUTPUT_WIDTH-1):0]        payload;
  logic [1:0]                             spec_valid;
  logic [1:0]                             pend;
  logic [1:0]                             valid;
  logic [DOUBLE_PUMPED:0]                 flitpend_q;
  logic [DOUBLE_PUMPED:0]                 max_credits_supplied_int;
  logic [DOUBLE_PUMPED:0]                 any_link_credits_int;
  logic [DOUBLE_PUMPED:0]                 in_qactive_int;
  logic [DOUBLE_PUMPED:0]                 input_empty_int;
  logic                                   max_credits_supplied;
  logic [DEPTH-1:0]                       wptr_1hot_q;
  logic [DEPTH-1:0]                       wptr_snapshot;
  logic [DEPTH-1:0]                       wptr_snapshot_nxt;
  logic                                   wptr_drain;
  logic                                   wptr_drain_nxt;
  logic                                   tx_disc_drained_nxt;

  generate if (SYS_CHI == 1) begin: g_sys

    for( genvar chnl=0; chnl<(DOUBLE_PUMPED+1); chnl++ ) begin:g_sys_chi_in_block
      perseus_cb_async_sys_chi_in `PERSEUS_CB_ASYNC_SYS_CHI_IN_PARAM_INST u_chi_in (
        .any_link_credits     ( any_link_credits_int[chnl]     ) ,
        .in_qactive           ( in_qactive_int[chnl]           ) ,
        .max_credits_supplied ( max_credits_supplied_int[chnl] ) ,
        .input_empty          ( input_empty_int[chnl]          ) ,
        .lcrdv                ( lcrdv[chnl]                    ) ,
        .payload              ( payload[chnl]                  ) ,
        .spec_lcrdv           ( spec_lcrdv[chnl]               ) ,
        .valid                ( valid[chnl]                    ) ,
        .spec_valid           ( spec_valid[chnl]               ) ,

        .clk                  ( clk_g                          ) ,
        .fifo_full            ( fifo_full[chnl]                ) ,
        .flit                 ( flit[chnl]                     ) ,
        .flitpend_q           ( flitpend_q[chnl]               ) ,
        .flitv                ( flitv[chnl]                    ) ,
        .linkactive_run       ( linkactive_run                 ) ,
        .linkactive_stop      ( linkactive_stop                ) ,
        .linkflit             ( linkflit[chnl]                 ) ,
        .reset_n              ( reset_n                        )
      ); 
    end 

  end else begin: g_cpu

    for( genvar chnl=0; chnl<(DOUBLE_PUMPED+1); chnl++ ) begin:g_sys_chi_in_block
      perseus_cb_async_cpu_chi_in `PERSEUS_CB_ASYNC_CPU_CHI_IN_PARAM_INST u_chi_in (
        .any_link_credits     ( any_link_credits_int[chnl]     ) ,
        .in_qactive           ( in_qactive_int[chnl]           ) ,
        .max_credits_supplied ( max_credits_supplied_int[chnl] ) ,
        .input_empty          ( input_empty_int[chnl]          ) ,
        .lcrdv                ( lcrdv[chnl]                    ) ,
        .payload              ( payload[chnl]                  ) ,
        .spec_lcrdv           ( spec_lcrdv[chnl]               ) ,
        .valid                ( valid[chnl]                    ) ,
        .spec_valid           ( spec_valid[chnl]               ) ,

        .clk                  ( clk_g                          ) ,
        .fifo_full            ( fifo_full[chnl]                ) ,
        .flit                 ( flit[chnl]                     ) ,
        .flitpend_q           ( flitpend_q[chnl]               ) ,
        .flitv                ( flitv[chnl]                    ) ,
        .linkactive_run       ( linkactive_run                 ) ,
        .linkactive_stop      ( linkactive_stop                ) ,
        .linkflit             ( linkflit[chnl]                 ) ,
        .reset_n              ( reset_n                        )
      ); 
    end 
  end
  endgenerate

  perseus_cb_async_tx `PERSEUS_CB_ASYNC_TX_CHI_PARAM_INST u_tx (
    .fifo_data              ( fifo_data[OUTPUT_WIDTH*DEPTH-1:0] ) ,
    .fifo_full              ( fifo_full[1:0]                    ) ,
    .tx_fifo_empty          ( tx_fifo_empty                     ) ,
    .tx_qactive             ( tx_qactive                        ) ,
    .tx_rptr_sync_zero      ( tx_rptr_sync_zero                 ) ,
    .wptr                   ( wptr[DEPTH-1:0]                   ) ,
    .wptr_1hot_q            ( wptr_1hot_q[DEPTH-1:0]            ) ,

    .block_fifo_input_pwrdn ( block_fifo_input_pwrdn            ) ,
    .block_interface_cg     ( block_interface_cg                ) ,
    .clk                    ( clk_g                             ) ,
    .fifo_reset_wptr        ( fifo_reset_wptr                   ) ,
    .payload0               ( payload[0]                        ) ,
    .payload1               ( payload[1]                        ) ,
    .reset_n                ( reset_n                           ) ,
    .rptr                   ( rptr[DEPTH-1:0]                   ) ,
    .spec_valid             ( spec_valid[1:0]                   ) ,
    .pend                   ( pend[1:0]                         ) ,
    .valid                  ( valid[1:0]                        )
  ); 

  always_ff @(posedge clk_g or negedge reset_n)
    if(~reset_n) begin
      tx_disc_drained <= 1'b0;
      wptr_snapshot   <= '0;
      wptr_drain      <= '0;
    end else begin
      tx_disc_drained <= tx_disc_drained_nxt;
      wptr_snapshot   <= wptr_snapshot_nxt;
      wptr_drain      <= wptr_drain_nxt;
    end

  assign tx_disc_drained_nxt = (tx_disc_drained | tx_fifo_empty | ((wptr_snapshot == wptr_1hot_q) & wptr_drain)) & tx_drain_request;
  assign wptr_snapshot_nxt   = tx_drain_request ? wptr_snapshot : wptr_1hot_q;
  assign wptr_drain_nxt      = (wptr_drain | (wptr_snapshot != wptr_1hot_q)) & tx_drain_request;


  generate
    if( DOUBLE_PUMPED==0 ) begin:g_ndp_tieoff
      assign valid[1]           = 1'b0;
      assign spec_valid[1]      = 1'b0;
      assign payload[1]         = {INPUT_WIDTH{1'b0}};
      assign pend[1]            = 1'b0;
    end
  endgenerate

  assign pend[DOUBLE_PUMPED:0] = flitpend;

  assign in_qactive           = |in_qactive_int[DOUBLE_PUMPED:0];
  assign any_link_credits     = |any_link_credits_int[DOUBLE_PUMPED:0];
  assign input_empty          = &input_empty_int[DOUBLE_PUMPED:0];
  assign max_credits_supplied = &max_credits_supplied_int[DOUBLE_PUMPED:0];


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      flitpend_q[DOUBLE_PUMPED:0] <= {(DOUBLE_PUMPED+1){1'b0}};
    else
      flitpend_q[DOUBLE_PUMPED:0] <= flitpend[DOUBLE_PUMPED:0];

  assign rcg_flitpend = |flitpend_q[DOUBLE_PUMPED:0];

  assign rcg_en = (tx_qactive | in_qactive                     |   
                   rcg_flitpend                                |   
                   ~(max_credits_supplied | linkactive_stop)   |   
                   fifo_reset_wptr                             |   
                   tx_drain_request | tx_disc_drained          |   
                   force_rcg_enable);

  perseus_cell_clkgate u_rcg (.clk       (clk),
                              .enable_i  (rcg_en),
                              .dftcgen   (dftcgen),
                              .clk_gated (clk_g));
endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
