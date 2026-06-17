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

module perseus_cb_async_atb_out
#(
  parameter ATB_DATA_WIDTH       = 16,
  parameter ATB_BYTES_WIDTH      = 2,
  parameter ATB_ID_WIDTH         = 2,
  parameter ATB_FIFO_WIDTH       = 21,
  parameter SYNC_LEVELS          = 2
)
(
  input wire                               clk,
  input wire                               clk_fr,
  input wire                               reset_n,

  input wire                               valid,
  input wire   [ATB_FIFO_WIDTH-1:0]        payload,
  output wire                              ready,
  output reg                              flushreq,
  input wire                               flushack,
  input wire                               flushen,

  input wire                               atready,
  output wire  [ATB_DATA_WIDTH-1:0]        atdata,
  output wire  [ATB_BYTES_WIDTH-1:0]       atbytes,
  output wire  [ATB_ID_WIDTH-1:0]          atid,
  output wire                              atvalid,

  input wire                               afvalid,
  output wire                              afready,

  output wire                              out_qactive,
  output wire                              flush_slv_qactive,
  output wire                              flush_hs_idle,
  input wire                               block_interface_cg

);







  wire [(ATB_FIFO_WIDTH-1):0]            atb_rdata;
  reg                                    atb_rdata_vld;
  wire                                   atb_rdata_vld_en;
  wire                                   atb_rdata_vld_in;
  reg  [(ATB_FIFO_WIDTH-1):0]            cdc_fifo_payload;
  wire                                   flush_vld;
  wire                                   flushack_sync;
  wire                                   flushen_sync;
  wire                                   flushreq_ns;
  wire                                   trace_vld;


  always_ff @(posedge clk)
    if (valid)
      cdc_fifo_payload[(ATB_FIFO_WIDTH-2):0] <= payload[(ATB_FIFO_WIDTH-2):0];


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      cdc_fifo_payload[(ATB_FIFO_WIDTH-1)] <= 1'b0;
    else if (valid)
      cdc_fifo_payload[(ATB_FIFO_WIDTH-1)] <= payload[(ATB_FIFO_WIDTH-1)];


  assign atb_rdata[ATB_FIFO_WIDTH-1:0] = cdc_fifo_payload[ATB_FIFO_WIDTH-1:0];


  assign atb_rdata_vld_en = valid | atb_rdata_vld;
  assign atb_rdata_vld_in = valid | (trace_vld & ~atready);

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      atb_rdata_vld <= 1'b0;
    else if (atb_rdata_vld_en)
      atb_rdata_vld <= atb_rdata_vld_in;




  assign flush_vld = atb_rdata_vld & atb_rdata[ATB_FIFO_WIDTH-1];
  assign trace_vld = atb_rdata_vld & ~atb_rdata[ATB_FIFO_WIDTH-1];


  assign {atid[ATB_ID_WIDTH-1:0],
          atbytes[ATB_BYTES_WIDTH-1:0],
          atdata[ATB_DATA_WIDTH-1:0]} = atb_rdata[ATB_FIFO_WIDTH-2:0];

  assign atvalid = trace_vld;

  assign ready = ~trace_vld | atready;

  assign out_qactive = atb_rdata_vld;

  assign flush_slv_qactive =  afvalid | flushreq;



   perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_flushack_sync (
            .clk     (clk_fr),
            .reset_n (reset_n),
            .din_i   (flushack),
            .dout_o  (flushack_sync));

   perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_flushen_sync (
            .clk     (clk_fr),
            .reset_n (reset_n),
            .din_i   (flushen),
            .dout_o  (flushen_sync));

  assign flushreq_ns = ((afvalid & ~flushack_sync)  | flushreq) & ~afready;


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      flushreq <= 1'b0;
    else
      flushreq <= flushreq_ns;



  assign afready = flush_vld | ~flushen_sync | block_interface_cg;


  assign flush_hs_idle = ~flushreq & ~flushack_sync & ~flushen_sync ;

endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
