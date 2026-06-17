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

module perseus_cb_sys_timers
  import perseus_cb_pkg::*;
#(
  parameter NUM_CMPXCORES = 1,
  parameter NUM_THREADS   = 1
)
(
  input wire logic                   periphclk,

  input wire logic                   nsysporeset,

  input wire logic                   sys_dftcgen,
  input wire logic                   force_rcg_enable,

  input wire logic [63:0]            sys_cntvalue_i,
  input wire logic                   sys_cntvalue_en_i,
  output     logic [10:0]            tm_cntvalue_o,

  input wire logic          [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cpm_tmresetreq,
  input wire xpt_sri_req_t  [NUM_CMPXCORES-1:0]                  tm_srireq_i,

  input wire logic          [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cpu_sys_eventstrmdisable_sync_i,
  input wire logic          [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] sys_cpu_irq_i,
  input wire logic          [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] sys_cpu_fiq_i,
  input wire logic          [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] sys_cpu_virq_i,
  input wire logic          [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] sys_cpu_vfiq_i,

  output     xpt_sri_resp_t [NUM_CMPXCORES-1:0]                  tm_sriresp_o,

  output     logic [63:0]                                        tm0_spcnt_o,
  output     logic                                               tm0_spcntpct_o,
  output     logic                                               tm0_spcnten_o,

  output     logic          [NUM_CMPXCORES-1:0][31:0]            tm0_pwr_ctlr_o,
  output     logic          [NUM_CMPXCORES-1:0][31:0]            tm1_pwr_ctlr_o,
  output     logic          [NUM_CMPXCORES-1:0]                  tm_legacy_irq_wakeup_o,
  output     logic          [NUM_CMPXCORES-1:0]                  tm_simd_ret_ctrl_change_o,
  output     logic          [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cb_ncntpsirq_o,
  output     logic          [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cb_ncntpnsirq_o,
  output     logic          [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cb_ncnthpirq_o,
  output     logic          [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cb_ncnthpsirq_o,
  output     logic          [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cb_ncntvirq_o,
  output     logic          [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cb_ncnthvirq_o,
  output     logic          [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cb_ncnthvsirq_o,
  output     logic          [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] tm_wfe_event_o
);

  logic                                      tm0_spcnten_ns;
  logic                                      cntvaluel_clken;
  logic                                      cntvalueh_clken;
  logic [63:0]                               cntvalue_rs;

  logic [NUM_CMPXCORES-1:0]                  tm0_sri_srreq;
  logic [NUM_CMPXCORES-1:0]                  tm1_sri_srreq;
  logic [NUM_CMPXCORES-1:0][SRIDATA_W-1:0]   tm0_srrdata;
  logic [NUM_CMPXCORES-1:0][SRIDATA_W-1:0]   tm1_srrdata;
  logic [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] legacy_irq_wakeup;
  logic [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] simd_ret_ctrl_change;
  logic                                      cntvalue_clken;

  for( genvar tm=0; tm < NUM_CMPXCORES; tm++ ) begin:g_tm_block

    assign tm0_sri_srreq[tm] =  tm_srireq_i[tm].srreq & ~tm_srireq_i[tm].srdest;

    assign tm_sriresp_o[tm].srrdata = tm_srireq_i[tm].srdest ? tm1_srrdata[tm][SRIDATA_W-1:0]: tm0_srrdata[tm][SRIDATA_W-1:0];

    assign tm_sriresp_o[tm].srack = 1'b1;

    perseus_cb_timer u_perseus_cb_timer0 (
      .periphclk          (periphclk        ),
      .ntmreset           (nsysporeset        ),
      .dftcgen            (sys_dftcgen      ),
      .tm_resetreq        (cpm_tmresetreq[tm][0]),
      .srreq              (tm0_sri_srreq [tm]    ),
      .sraddr             (tm_srireq_i   [tm].sraddr ),
      .srwdata            (tm_srireq_i   [tm].srwdata),
      .srwrite            (tm_srireq_i   [tm].srwrite),
      .cntvalueb_rs       (cntvalue_rs      ),
      .force_rcg_enable   (force_rcg_enable ),
      .eventstrmdisable   (cpu_sys_eventstrmdisable_sync_i[tm][0]),
      .irq                (sys_cpu_irq_i [tm][0]),
      .fiq                (sys_cpu_fiq_i [tm][0]),
      .virq               (sys_cpu_virq_i[tm][0]),
      .vfiq               (sys_cpu_vfiq_i[tm][0]),

      .srrdata                 (tm0_srrdata    [tm][SRIDATA_W-1:0] ),
      .tm_ncntpsirq            (cb_ncntpsirq_o [tm][0] ),
      .tm_ncntpnsirq           (cb_ncntpnsirq_o[tm][0] ),
      .tm_ncnthpirq            (cb_ncnthpirq_o [tm][0] ),
      .tm_ncnthpsirq           (cb_ncnthpsirq_o[tm][0] ),
      .tm_ncntvirq             (cb_ncntvirq_o  [tm][0] ),
      .tm_ncnthvirq            (cb_ncnthvirq_o [tm][0] ),
      .tm_ncnthvsirq           (cb_ncnthvsirq_o[tm][0] ),
      .tm_wfe_event            (tm_wfe_event_o [tm][0] ),
      .tm_pwr_ctlr             (tm0_pwr_ctlr_o [tm][31:0]),
      .tm_legacy_irq_wakeup    (legacy_irq_wakeup   [tm][0]),
      .tm_simd_ret_ctrl_change (simd_ret_ctrl_change[tm][0])
      );

    if (NUM_THREADS == 2) begin: g_cb_timer1
      assign tm1_sri_srreq[tm] =  tm_srireq_i[tm].srreq & tm_srireq_i[tm].srdest;

      perseus_cb_timer u_perseus_cb_timer1 (
        .periphclk          (periphclk        ),
        .ntmreset           (nsysporeset        ),
        .dftcgen            (sys_dftcgen      ),
        .tm_resetreq        (cpm_tmresetreq[tm][1]),
        .srreq              (tm1_sri_srreq [tm]    ),
        .sraddr             (tm_srireq_i   [tm].sraddr ),
        .srwdata            (tm_srireq_i   [tm].srwdata ),
        .srwrite            (tm_srireq_i   [tm].srwrite ),
        .cntvalueb_rs       (cntvalue_rs      ),
        .force_rcg_enable   (force_rcg_enable ),
        .eventstrmdisable   (cpu_sys_eventstrmdisable_sync_i[tm][1]),
        .irq                (sys_cpu_irq_i [tm][1]),
        .fiq                (sys_cpu_fiq_i [tm][1]),
        .virq               (sys_cpu_virq_i[tm][1]),
        .vfiq               (sys_cpu_vfiq_i[tm][1]),

        .srrdata                 (tm1_srrdata    [tm][SRIDATA_W-1:0] ),
        .tm_ncntpsirq            (cb_ncntpsirq_o [tm][1] ),
        .tm_ncntpnsirq           (cb_ncntpnsirq_o[tm][1] ),
        .tm_ncnthpirq            (cb_ncnthpirq_o [tm][1] ),
        .tm_ncnthpsirq           (cb_ncnthpsirq_o[tm][1] ),
        .tm_ncntvirq             (cb_ncntvirq_o  [tm][1] ),
        .tm_ncnthvirq            (cb_ncnthvirq_o [tm][1] ),
        .tm_ncnthvsirq           (cb_ncnthvsirq_o[tm][1] ),
        .tm_wfe_event            (tm_wfe_event_o [tm][1] ),
        .tm_pwr_ctlr             (tm1_pwr_ctlr_o [tm][31:0]),
        .tm_legacy_irq_wakeup    (legacy_irq_wakeup   [tm][1]),
        .tm_simd_ret_ctrl_change (simd_ret_ctrl_change[tm][1])
        );

    end else begin: g_cb_timer1_tieoff
      assign tm1_srrdata   [tm][SRIDATA_W-1:0] = {SRIDATA_W{1'b0}};
      assign tm1_pwr_ctlr_o[tm][31:0]          = {{31{1'b0}},1'b1};
      assign tm1_sri_srreq [tm]                = 1'b0;
    end

    assign tm_legacy_irq_wakeup_o   [tm] = |( legacy_irq_wakeup   [tm][NUM_THREADS-1:0] );
    assign tm_simd_ret_ctrl_change_o[tm] = |( simd_ret_ctrl_change[tm][NUM_THREADS-1:0] );

  end 

  assign cntvalue_clken = sys_cntvalue_en_i;

  always @(posedge periphclk or negedge nsysporeset)
    if (~nsysporeset)
      cntvalue_rs[63:0] <= {64{1'b0}};
    else if (cntvalue_clken)
      cntvalue_rs[63:0] <= sys_cntvalue_i[63:0];

  assign tm_cntvalue_o[10:0] = cntvalue_rs[10:0];

  assign tm0_spcnt_o[63:0] = cntvalue_rs[63:0];

  assign  tm0_spcnten_ns = sys_cntvalue_en_i;

  always @(posedge periphclk or negedge nsysporeset)
    if (~nsysporeset)
      tm0_spcnten_o <= 1'b0;
    else
      tm0_spcnten_o <= tm0_spcnten_ns;

  assign tm0_spcntpct_o = 1'b1;


endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
