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

module perseus_cb_async_atb_in
#(
  parameter ATB_DATA_WIDTH       = 16,
  parameter ATB_BYTES_WIDTH      = 2,
  parameter ATB_ID_WIDTH         = 2,
  parameter ATB_FIFO_WIDTH       = 21,
  parameter SYNC_LEVELS          = 2,
  parameter CPU_DOMAIN           = 1
)
(

  input wire                              clk,
  input wire                              clk_fr,
  input wire                              reset_n,

  output wire [1:0]                       valid,
  output wire [ATB_FIFO_WIDTH-1:0]        payload,
  input wire  [1:0]                       fifo_full,
  input wire                              flushreq,
  output reg                             flushack,
  output reg                             flushen,
  input wire                              disable_flush,
  output wire                             in_qactive,
  output wire                             input_empty,
  output wire                             flush_mst_qactive,
  input wire                              wfxreq,

  output wire                             atready,
  input wire  [ATB_DATA_WIDTH-1:0]        atdata,
  input wire  [ATB_BYTES_WIDTH-1:0]       atbytes,
  input wire  [ATB_ID_WIDTH-1:0]          atid,
  input wire                              atvalid,
  output wire                             afvalid,
  input wire                              afready,

  input wire                              tx_qactive,
  input wire                              block_fifo_tx_qactive

);







  wire                                   block_flush;
  wire                                   fifo_empty;
  wire                                   fifo_ready;
  wire                                   flush_done;
  wire                                   flushack_ns;
  wire                                   flushen_ns;
  wire                                   flushreq_sync;
  reg                                    hold_pkt;
  wire                                   hold_pkt_ns;
  wire                                   insert_pkt;
  reg                                    afvalid_q;
  wire                                   afvalid_in;




  assign hold_pkt_ns   = (hold_pkt | flush_done) & fifo_full[0];


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      hold_pkt <= 1'b0;
    else
      hold_pkt <= hold_pkt_ns;


  assign insert_pkt = (flush_done | hold_pkt);


  assign fifo_ready = ~fifo_full[0] & ~insert_pkt;

  assign valid[1:0] = {1'b0, (insert_pkt | atvalid)};

  assign payload[ATB_FIFO_WIDTH-1:0]  = {insert_pkt,atid[ATB_ID_WIDTH-1:0],
                                                    atbytes[ATB_BYTES_WIDTH-1:0],
                                                    atdata[ATB_DATA_WIDTH-1:0]};


  assign atready = fifo_ready;

  assign in_qactive = atvalid;


  assign input_empty = ~atvalid;



  if (CPU_DOMAIN) begin : g_sync_cpu
    perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_flushreq_sync (
              .clk     (clk_fr),
              .reset_n (reset_n),
              .din_i   (flushreq),
              .dout_o  (flushreq_sync));
  end else begin : g_sys_sync
    perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_flushreq_sync (
              .clk     (clk_fr),
              .reset_n (reset_n),
              .din_i   (flushreq),
              .dout_o  (flushreq_sync));
  end


  assign block_flush = wfxreq & afready & ~afvalid_q;
  assign fifo_empty  = ~(tx_qactive & ~block_fifo_tx_qactive) & ~in_qactive;

  assign flushen_ns = ~(block_flush & fifo_empty);


  always_ff @(posedge clk_fr or negedge reset_n)
    if (~reset_n)
      flushen <= 1'b0;
    else
      flushen <= flushen_ns;


  assign afvalid_in = (flushreq_sync & ~flushack_ns & ~block_flush) | (afvalid_q & ~afready);
  assign afvalid = afvalid_q;
  assign flush_done     = afvalid & afready & ~block_flush;

  always_ff @(posedge clk_fr or negedge reset_n)
    if (~reset_n)
      afvalid_q <= 1'b0;
    else
      afvalid_q <= afvalid_in;

  assign flushack_ns = (flush_done | flushack) & flushreq_sync;


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      flushack <= 1'b0;
    else
      flushack <= flushack_ns;


  assign flush_mst_qactive = (flushreq_sync & ~block_flush) | flushack;


endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
