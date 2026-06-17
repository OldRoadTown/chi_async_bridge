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

module perseus_cb_sys_timestamp
#(
  parameter TSTMP_CMPR_W    = 4,
  parameter TSTMP_FULL_W    = 64,
  parameter SYS_SYNC_LEVELS = 2,
  parameter SPCNT_EN        = 1,
  parameter SPCNT_WIDTH     = 64
) (
  input wire logic periphclk,
  input wire logic nsysporeset,

  input wire logic [TSTMP_CMPR_W-1:0] sys_cntvalue_i,
  input wire logic                    sys_cntvalue_en_i,

  output     logic [TSTMP_FULL_W-1:0] sys_cntvalue_o,
  output     logic                    sys_cntvalue_en_o,

  input wire logic [TSTMP_FULL_W-1:0] tm0_spcnt,
  input wire logic                    tm0_spcntpct,
  input wire logic                    tm0_spcnten,

  output     logic                    sys_cpu_timestamp_req,
  output     logic [TSTMP_FULL_W-1:0] sys_cpu_timestamp_payload,
  input wire logic                    cpu_sys_timestamp_ack,

  output     logic                    sys_cpu_spcnt_req,
  output     logic [SPCNT_WIDTH:0]    sys_cpu_spcnt_payload,
  input wire logic                    cpu_sys_spcnt_ack,

  input wire logic                    cpu_sys_timestamp_powerdown_qreqn,
  output     logic                    sys_cpu_timestamp_powerdown_qacceptn
  );

  logic clk;
  logic cpu_sys_powerdown_qreqn_sync;
  logic fsm_in_por;
  logic init_transfer;
  logic mpmm_ch;
  logic mpmm_pend;
  logic mpmm_transfer_en;
  logic nxt_init_transfer;
  logic nxt_mpmm_pend;
  logic nxt_timestamp_powerdown_qacceptn;
  logic reset_n;
  logic spcnt_ch;
  logic spcnt_slave_idle;
  logic spcnt_slave_por;
  logic sys_tsvalueb_ch;
  logic timestamp_slave_por;

  logic [TSTMP_FULL_W-1:0] sys_cntvalue;
  logic                    sys_cntvalue_en;

  assign reset_n = nsysporeset;
  assign clk     = periphclk;

  perseus_cdc_syncn_sys #(.LEVELS(SYS_SYNC_LEVELS)) u_cdc_cpu_sys_powerdown_qreqn_sync (
    .clk     (clk),
    .reset_n (reset_n),
    .din_i   (cpu_sys_timestamp_powerdown_qreqn),
    .dout_o  (cpu_sys_powerdown_qreqn_sync));


  perseus_cb_counter_decompress #(
    .INP_W  (TSTMP_CMPR_W ),
    .OUT_W  (TSTMP_FULL_W)
  ) u_cntval_decompress (
    .clk    (periphclk),
    .reset_n(reset_n),

    .counter_i      (sys_cntvalue_i[TSTMP_CMPR_W-1:0]),
    .counter_en_i   (sys_cntvalue_en_i),

    .counter_o      (sys_cntvalue[TSTMP_FULL_W-1:0]),
    .counter_valid_o(sys_cntvalue_en)
  );

  assign sys_cntvalue_o[TSTMP_FULL_W-1:0] = sys_cntvalue[TSTMP_FULL_W-1:0];
  assign sys_cntvalue_en_o                = sys_cntvalue_en;

  assign sys_tsvalueb_ch  = sys_cntvalue_en | init_transfer ;

  assign nxt_init_transfer = timestamp_slave_por & cpu_sys_powerdown_qreqn_sync;

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      init_transfer <= 1'b0;
    else
      init_transfer <= nxt_init_transfer;

  perseus_cb_async_ts_slave #(
    .SYNC_LEVELS  (SYS_SYNC_LEVELS),
    .WIDTH        (TSTMP_FULL_W)
  ) u_cs_timestamp_slave (
    .clk                (clk),
    .reset_n            (reset_n),
    .ts_in              (sys_cntvalue[TSTMP_FULL_W-1:0]),
    .ts_ch              (sys_tsvalueb_ch),
    .ts_req             (sys_cpu_timestamp_req),
    .ts_payload         (sys_cpu_timestamp_payload[TSTMP_FULL_W-1:0]),
    .ts_ack             (cpu_sys_timestamp_ack),
    .ts_pwrdn_qreqn_sync(cpu_sys_powerdown_qreqn_sync),
    .ts_slave_por       (timestamp_slave_por),
    .ts_slave_idle      ()
    );

  assign mpmm_transfer_en = 1'b0;
  assign spcnt_ch = ((SPCNT_EN == 1) & tm0_spcnten)   | mpmm_transfer_en;

  generate if (SPCNT_EN == 1) begin: g_spcnt
    perseus_cb_async_ts_slave #(
      .SYNC_LEVELS  (SYS_SYNC_LEVELS),
      .WIDTH        (SPCNT_WIDTH+1)
    )  u_spcnt_slave (
      .clk           (clk),
      .reset_n       (reset_n),
      .ts_in         ({tm0_spcntpct,tm0_spcnt[SPCNT_WIDTH-1:0]}),
      .ts_ch         (spcnt_ch),
      .ts_req        (sys_cpu_spcnt_req),
      .ts_ack        (cpu_sys_spcnt_ack),
      .ts_payload    (sys_cpu_spcnt_payload[SPCNT_WIDTH:0]),
      .ts_pwrdn_qreqn_sync(cpu_sys_powerdown_qreqn_sync),
      .ts_slave_por  (spcnt_slave_por),
      .ts_slave_idle (spcnt_slave_idle)
      );
  end else begin: g_spcnt_tieoffs
    assign sys_cpu_spcnt_req = 1'b0;
    assign spcnt_slave_por   = 1'b1;
    assign spcnt_slave_idle  = 1'b0;
    assign sys_cpu_spcnt_payload[SPCNT_WIDTH:0] = {(SPCNT_WIDTH+1){1'b0}};
  end
  endgenerate

  assign fsm_in_por = timestamp_slave_por & spcnt_slave_por;

  assign nxt_timestamp_powerdown_qacceptn = cpu_sys_powerdown_qreqn_sync |
                                            (sys_cpu_timestamp_powerdown_qacceptn & ~fsm_in_por);

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      sys_cpu_timestamp_powerdown_qacceptn <= 1'b0;
    else
      sys_cpu_timestamp_powerdown_qacceptn <= nxt_timestamp_powerdown_qacceptn;

endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
