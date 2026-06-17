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

module perseus_cb_cpu_timestamp
#(
  parameter TIMESTAMP_W     = 64,
  parameter CPU_SYNC_LEVELS = 2 ,
  parameter SPCNT_EN        = 1 ,
  parameter SPCNT_WIDTH     = 64
) (
  input wire logic clk,
  input wire logic poreset_n,

  input wire logic timestamp_powerdown_qreqn,
  output     logic timestamp_powerdown_qacceptn,
  output     logic timestamp_powerdown_qdeny,
  output     logic timestamp_powerdown_qactive,

  input wire logic timestamp_clk_qreqn,
  output     logic timestamp_clk_qacceptn,
  output     logic timestamp_clk_qdeny,
  output     logic timestamp_clk_qactive,

  output     logic [TIMESTAMP_W-1:0] cb_tsvalueb,
  output     logic                   cb_tsvalueb_en,

  output     logic [SPCNT_WIDTH-1:0] cb_spcnt,
  output     logic                   cb_spcntpct,
  output     logic                   cb_spcnten,

  input wire logic                   sys_cpu_timestamp_req,
  output     logic                   cpu_sys_timestamp_ack,
  input wire logic [TIMESTAMP_W-1:0] sys_cpu_timestamp_payload,

  input wire logic                   sys_cpu_spcnt_req,
  input wire logic [SPCNT_WIDTH:0]   sys_cpu_spcnt_payload,
  output     logic                   cpu_sys_spcnt_ack,

  output     logic                   cpu_sys_timestamp_powerdown_qreqn,
  input wire logic                   sys_cpu_timestamp_powerdown_qacceptn
  );

  logic                   cb_spcnten_int;
  logic                   sys_cpu_powerdown_qacceptn_sync;
  logic                   sys_cpu_spcnt_req_sync;
  logic                   sys_cpu_timestamp_req_sync;
  logic                   timestamp_ch;
  logic                   timestamp_ch_qual;
  logic [TIMESTAMP_W-1:0] timestamp_out;

  perseus_cdc_syncn_cpu #(.LEVELS(CPU_SYNC_LEVELS)) u_cdc_sys_cpu_powerdown_qacceptn_sync (
    .clk     (clk),
    .reset_n (poreset_n),
    .din_i   (sys_cpu_timestamp_powerdown_qacceptn),
    .dout_o  (sys_cpu_powerdown_qacceptn_sync));

  always_ff @(posedge clk or negedge poreset_n)
    if (~poreset_n)
      timestamp_clk_qacceptn <= 1'b1; 
    else
      timestamp_clk_qacceptn <= timestamp_clk_qreqn;

  assign timestamp_clk_qdeny          = 1'b0;
  assign timestamp_clk_qactive        = 1'b0;

  always_ff @(posedge clk or negedge poreset_n)
    if (~poreset_n)
      cpu_sys_timestamp_powerdown_qreqn <= 1'b0;
    else
      cpu_sys_timestamp_powerdown_qreqn <= timestamp_powerdown_qreqn;

  assign timestamp_powerdown_qacceptn = sys_cpu_powerdown_qacceptn_sync;
  assign timestamp_powerdown_qdeny    = 1'b0;
  assign timestamp_powerdown_qactive  = 1'b0;

  perseus_cb_async_ts_master #(
    .SYNC_LEVELS (CPU_SYNC_LEVELS),
    .WIDTH       (TIMESTAMP_W)
  ) u_cs_timestamp_master (
    .clk         (clk),
    .reset_n     (poreset_n),
    .ts_out      (cb_tsvalueb[TIMESTAMP_W-1:0]),
    .ts_ch       (cb_tsvalueb_en            ),
    .ts_req      (sys_cpu_timestamp_req     ),
    .ts_req_sync (sys_cpu_timestamp_req_sync),
    .ts_ack      (cpu_sys_timestamp_ack     ),
    .ts_payload  (sys_cpu_timestamp_payload[TIMESTAMP_W-1:0])
    );

  generate if (SPCNT_EN == 1) begin: g_spcnt
    perseus_cb_async_ts_master #(
      .SYNC_LEVELS (CPU_SYNC_LEVELS),
      .WIDTH       (SPCNT_WIDTH+1)
    ) u_spcnt_master (
      .clk               (clk),
      .reset_n           (poreset_n),
      .ts_out            ({cb_spcntpct,cb_spcnt[SPCNT_WIDTH-1:0]}),
      .ts_ch             (cb_spcnten_int),
      .ts_req            (sys_cpu_spcnt_req     ),
      .ts_req_sync       (sys_cpu_spcnt_req_sync),
      .ts_ack            (cpu_sys_spcnt_ack     ),
      .ts_payload        (sys_cpu_spcnt_payload[SPCNT_WIDTH:0])
    );

    assign  cb_spcnten = cb_spcnten_int & timestamp_clk_qreqn & timestamp_powerdown_qreqn;

  end else begin: g_spcnt_tieoffs
    assign cpu_sys_spcnt_ack         = 1'b0;
    assign sys_cpu_spcnt_req_sync    = 1'b0;
    assign cb_spcnten_int            = 1'b0;
    assign cb_spcnt[SPCNT_WIDTH-1:0] = {SPCNT_WIDTH{1'b0}};
    assign cb_spcnten                = 1'b0;
    assign cb_spcntpct               = 1'b0;
  end
  endgenerate

endmodule

`define PERSEUS_CB_UNDEFINE
`include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
