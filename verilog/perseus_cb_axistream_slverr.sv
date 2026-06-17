//-----------------------------------------------------------------------------
// The confidential and proprietary information contained in this file may
// only be used by a person authorised under and to the extent permitted
// by a subsisting licensing agreement from Arm Limited or its affiliates.
//
//            (C) COPYRIGHT 2019-2022 Arm Limited or its affiliates.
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

module perseus_cb_axistream_slverr
  import perseus_cb_pkg::*;
#(
  parameter NUM_CMPXCORES = 1,
  parameter NUM_CMPXPES = 1,
  parameter HOLD_PASS   = 1, 
  parameter FILTER_STATIC_CFG = 0,
  parameter GEN_INTFIDLE = 0,
  parameter INFIDLE_LAT = 6
)
(
  input wire logic clk,
  input wire logic reset_n,

  input wire logic                             sc_tvalid_i,
  input wire logic                             sc_tready_i,
  input wire xpt_axi_payld_t                   sc_payld_i,

  output     logic                             sc_pkt_slverr,
  output     logic                             sc_pkt_drop,
  output     logic                             sc_pkt_pass,

  output     logic                             slverr_buf_val,
  input wire logic                             slverr_buf_tready,
  output     xpt_axi_payld_t                   slverr_payld,

  output     logic [NUM_CMPXCORES-1:0]         axist_dbgidle,
  output     logic [NUM_CMPXCORES-1:0]         axist_intfidle,

  input      logic [NUM_CMPXCORES-1:0]         sri_rdresp_kill,
  input      logic [NUM_CMPXCORES-1:0]         axist_off_noret,
  input      logic [NUM_CMPXCORES-1:0]         axist_semioff_noret
);

  localparam IDLECNT_BITS = $clog2(INFIDLE_LAT+1);

  logic                       sri_rdresp_kill_muxed;
  logic                       axist_off_noret_muxed;
  logic                       axist_semioff_noret_muxed;

  logic [NUM_CMPXCORES-1:0]   sc_core_mask;

  logic                       slverr_buf_val_nxt;
  xpt_axi_tid_t               slverr_buf_tid;
  logic                       slverr_buf_err;
  logic [TDATA_W-1:0]         slverr_buf_tdata;
  xpt_axi_tid_t               slverr_buf_tid_nxt;
  logic                       slverr_buf_err_nxt;
  logic [TDATA_W-1:0]         slverr_buf_tdata_nxt;
  logic                       slverr_buf_new;
  logic                       slverr_buf_drain;
  logic                       slverr_clken;

  logic                       slverr_inprog;
  logic                       slverr_inprog_nxt;
  logic                       drop_inprog;
  logic                       drop_inprog_nxt;
  logic                       pass_inprog;
  logic                       pass_inprog_nxt;
  logic                       sc_tdone;
  logic                       sc_taccept;
  logic                       sc_taccept_pass;
  logic                       sc_inprog_any;

  logic                       sc_pkt_srird;
  logic                       sc_pkt_sysreg;
  logic                       sc_pkt_gic;
  logic                       sc_pkt_dbgapb;
  logic                       sc_pkt_irq;
  logic                       sc_pkt_ub;
  logic                       sc_pkt_pmusnapshot;
  logic                       sc_pkt_static_cfg;
  logic                       sc_pkt_slverr_pre;

  for (genvar core = 0; core < NUM_CMPXCORES; core++) begin : gen_sc_core_mask
    assign sc_core_mask[core] = (sc_payld_i.tid.peid == XPT_PEID_W'(core));
  end

  assign sri_rdresp_kill_muxed     = |(sri_rdresp_kill     & sc_core_mask);
  assign axist_off_noret_muxed     = |(axist_off_noret     & sc_core_mask);
  assign axist_semioff_noret_muxed = |(axist_semioff_noret & sc_core_mask);

  assign sc_pkt_srird      = (sc_payld_i.tid.pkt_id == CB_SYSREG_R);

  assign sc_pkt_sysreg     = (sc_payld_i.tid.pkt_id == CB_SYSREG_R) |
                             (sc_payld_i.tid.pkt_id == CB_SYSREG_W) |
                             (sc_payld_i.tid.pkt_id == L3_SYSREG_R) |
                             (sc_payld_i.tid.pkt_id == L3_SYSREG_W);

  assign sc_pkt_dbgapb     = (sc_payld_i.tid.pkt_id == APB_DC_ROM_R     ) |
                             (sc_payld_i.tid.pkt_id == APB_DC_ROM_W     ) |
                             (sc_payld_i.tid.pkt_id == APB_DC_DBG_R     ) |
                             (sc_payld_i.tid.pkt_id == APB_DC_DBG_W     ) |
                             (sc_payld_i.tid.pkt_id == APB_DC_PMU_R     ) |
                             (sc_payld_i.tid.pkt_id == APB_DC_PMU_W     ) |
                             (sc_payld_i.tid.pkt_id == APB_DC_ETM_R     ) |
                             (sc_payld_i.tid.pkt_id == APB_DC_ETM_W     ) |
                             (sc_payld_i.tid.pkt_id == APB_DC_ELA_R     ) |
                             (sc_payld_i.tid.pkt_id == APB_DC_ELA_W     ) |
                             (sc_payld_i.tid.pkt_id == APB_DC_CLST_ROM_R) |
                             (sc_payld_i.tid.pkt_id == APB_DC_CLST_ROM_W) |
                             (sc_payld_i.tid.pkt_id == APB_DC_CLST_PMU_R) |
                             (sc_payld_i.tid.pkt_id == APB_DC_CLST_PMU_W) |
                             (sc_payld_i.tid.pkt_id == APB_DC_CLST_ELA_R) |
                             (sc_payld_i.tid.pkt_id == APB_DC_CLST_ELA_W) |
                             (sc_payld_i.tid.pkt_id == APB_CD_CLST_ELA_W) |
                             (sc_payld_i.tid.pkt_id == APB_DC_CTI_R     ) |
                             (sc_payld_i.tid.pkt_id == APB_DC_CTI_W     ) |
                             (sc_payld_i.tid.pkt_id == APB_DC_TRG_M     ) |
                             (sc_payld_i.tid.pkt_id == APB_DC_TRG_W     ) |
                             (sc_payld_i.tid.pkt_id == APB_ACCESS_10    ) |
                             (sc_payld_i.tid.pkt_id == APB_ACCESS_11    ) |
                             (sc_payld_i.tid.pkt_id == APB_ACCESS_12    ) |
                             (sc_payld_i.tid.pkt_id == APB_ACCESS_13    ) |
                             (sc_payld_i.tid.pkt_id == APB_ACCESS_14    ) |
                             (sc_payld_i.tid.pkt_id == APB_ACCESS_15    ) |
                             (sc_payld_i.tid.pkt_id == APB_ACCESS_23    ) |
                             (sc_payld_i.tid.pkt_id == APB_ACCESS_24    ) |
                             (sc_payld_i.tid.pkt_id == APB_ACCESS_25    ) |
                             (sc_payld_i.tid.pkt_id == APB_ACCESS_26    ) |
                             (sc_payld_i.tid.pkt_id == APB_ACCESS_27    );

  assign sc_pkt_irq        = (sc_payld_i.tid.pkt_id == IRQ);

  assign sc_pkt_ub         = (sc_payld_i.tid.pkt_id == UB_AMU_R     ) |
                             (sc_payld_i.tid.pkt_id == UB_CORE_RAS_R) |
                             (sc_payld_i.tid.pkt_id == UB_L2_RAS_R  ) |
                             (sc_payld_i.tid.pkt_id == UB_MPMM_R    ) |
                             (sc_payld_i.tid.pkt_id == UB_AMU_W     ) |
                             (sc_payld_i.tid.pkt_id == UB_CORE_RAS_W) |
                             (sc_payld_i.tid.pkt_id == UB_L2_RAS_W  ) |
                             (sc_payld_i.tid.pkt_id == UB_MPMM_W    ) |
                             (sc_payld_i.tid.pkt_id == UB_ACCESS_00 ) |
                             (sc_payld_i.tid.pkt_id == UB_ACCESS_01 ) |
                             (sc_payld_i.tid.pkt_id == UB_ACCESS_10 ) |
                             (sc_payld_i.tid.pkt_id == UB_ACCESS_11 ) |
                             (sc_payld_i.tid.pkt_id == UB_ACCESS_12 ) |
                             (sc_payld_i.tid.pkt_id == UB_ACCESS_13 ) |
                             (sc_payld_i.tid.pkt_id == UB_ACCESS_14 ) |
                             (sc_payld_i.tid.pkt_id == UB_ACCESS_15 );

  assign sc_pkt_static_cfg  = (sc_payld_i.tid.pkt_id == STATIC_CFG) & (FILTER_STATIC_CFG != '0);
  assign sc_pkt_pmusnapshot = (sc_payld_i.tid.pkt_id == PMUSNAPSHOT);
  assign sc_pkt_gic         = (sc_payld_i.tid.pkt_id == GIC);

  assign sc_pkt_slverr_pre = ~pass_inprog &
                             ((sc_pkt_dbgapb      & (axist_off_noret_muxed                            )) | 
                              (sc_pkt_ub          & (axist_off_noret_muxed | axist_semioff_noret_muxed)) | 
                              (sc_pkt_pmusnapshot & (axist_off_noret_muxed | axist_semioff_noret_muxed)) | 
                              slverr_inprog);

  assign sc_pkt_slverr     = sc_pkt_slverr_pre  & sc_payld_i.tlast;                                       

  assign sc_pkt_drop       = ~pass_inprog &
                             ((sc_pkt_srird       & (sri_rdresp_kill_muxed                            )) | 
                              (sc_pkt_sysreg      & (axist_off_noret_muxed | axist_semioff_noret_muxed)) | 
                              (sc_pkt_irq         & (axist_off_noret_muxed                            )) | 
                              (sc_pkt_gic         & (axist_off_noret_muxed | axist_semioff_noret_muxed)) | 
                              (sc_pkt_static_cfg  & (axist_off_noret_muxed | axist_semioff_noret_muxed)) | 
                              (sc_pkt_slverr_pre  & ~sc_payld_i.tlast                                  ) | 
                              drop_inprog);                                                                 

  assign sc_pkt_pass        = ~sc_pkt_drop & ~sc_pkt_slverr;

  assign sc_taccept      = sc_tvalid_i & sc_tready_i;
  assign sc_taccept_pass = (HOLD_PASS == '0) ? (sc_taccept & ~sc_payld_i.tlast) : sc_tvalid_i; 
  assign sc_tdone        = sc_taccept  & sc_payld_i.tlast; 
  assign sc_inprog_any   = slverr_inprog | drop_inprog | pass_inprog;

  assign slverr_inprog_nxt = sc_tdone      ? 1'b0 :
                             slverr_inprog ? 1'b1 : (sc_taccept      & ~sc_payld_i.tlast & sc_pkt_slverr_pre);                 

  assign drop_inprog_nxt   = sc_tdone      ? 1'b0 :
                             drop_inprog   ? 1'b1 : (sc_taccept      & ~sc_payld_i.tlast & sc_pkt_drop & ~sc_pkt_slverr_pre); 

  assign pass_inprog_nxt   = sc_tdone      ? 1'b0 :
                             pass_inprog   ? 1'b1 : (sc_taccept_pass &                    ~sc_pkt_drop & ~sc_pkt_slverr_pre); 

  always_ff @(posedge clk or negedge reset_n) begin
    if(~reset_n) begin
      slverr_inprog  <= 1'b0;
      drop_inprog    <= 1'b0;
      pass_inprog    <= 1'b0;
      slverr_buf_val <= 1'b0;
    end
    else if(slverr_clken) begin
      slverr_inprog  <= slverr_inprog_nxt;
      drop_inprog    <= drop_inprog_nxt;
      pass_inprog    <= pass_inprog_nxt;
      slverr_buf_val <= slverr_buf_val_nxt;
    end
  end

  assign slverr_buf_new   = ~slverr_buf_val & sc_tvalid_i & sc_pkt_slverr;                
  assign slverr_buf_drain = slverr_buf_val & slverr_buf_tready;                           
  assign slverr_clken     = sc_taccept | slverr_buf_val | ((HOLD_PASS != '0) & (pass_inprog_nxt != pass_inprog));

  assign slverr_buf_val_nxt   = slverr_buf_new | (slverr_buf_val & ~slverr_buf_drain);
  assign slverr_buf_tid_nxt   = sc_payld_i.tid;
  assign slverr_buf_err_nxt   = ~sc_pkt_ub; 
  assign slverr_buf_tdata_nxt = sc_pkt_pmusnapshot ? sc_payld_i.tdata : '0;

  always_ff @(posedge clk)
    if(slverr_buf_new) begin
      slverr_buf_tid   <= slverr_buf_tid_nxt;
      slverr_buf_err   <= slverr_buf_err_nxt;
      slverr_buf_tdata <= slverr_buf_tdata_nxt;
    end

  assign slverr_payld.tdata = slverr_buf_tdata;
  assign slverr_payld.tid   = slverr_buf_tid;
  assign slverr_payld.tlast = 1'b1;
  assign slverr_payld.tuser = TUSER_W ' (slverr_buf_err);

  if (GEN_INTFIDLE) begin : gb_intfidle
    logic [NUM_CMPXCORES-1:0] idle_cgen;
    logic                     idle_cgen_any;

    assign idle_cgen_any = |idle_cgen;

    for (genvar core = 0; core < NUM_CMPXCORES; core++) begin : gen_idle
      logic intfidle_cnt_start;
      logic dbgidle_cnt_start;
      logic [IDLECNT_BITS-1:0] intfidle_cnt;
      logic [IDLECNT_BITS-1:0] intfidle_cnt_nxt;
      logic [IDLECNT_BITS-1:0] dbgidle_cnt;
      logic [IDLECNT_BITS-1:0] dbgidle_cnt_nxt;

      assign intfidle_cnt_start = sc_tvalid_i & sc_core_mask[core] & ~sc_pkt_dbgapb & ~sc_pkt_irq & ~sc_pkt_pmusnapshot;
      assign dbgidle_cnt_start  = sc_tvalid_i & sc_core_mask[core] &  sc_pkt_dbgapb;

      assign axist_intfidle[core] = (intfidle_cnt == '0) & ~intfidle_cnt_start;
      assign axist_dbgidle[core]  = (dbgidle_cnt  == '0) & ~dbgidle_cnt_start;

      assign intfidle_cnt_nxt = intfidle_cnt_start ? IDLECNT_BITS ' (INFIDLE_LAT)      :
                                (|intfidle_cnt)    ? IDLECNT_BITS ' (intfidle_cnt - 1) :
                                                     '0;

      assign dbgidle_cnt_nxt  = dbgidle_cnt_start ? IDLECNT_BITS ' (INFIDLE_LAT)      :
                                (|dbgidle_cnt)    ? IDLECNT_BITS ' (dbgidle_cnt  - 1) :
                                                    '0;

      assign idle_cgen[core]  = sc_tvalid_i | (|intfidle_cnt) | (|dbgidle_cnt);

      always_ff @(posedge clk or negedge reset_n) begin
        if(~reset_n) begin
          intfidle_cnt <= '0;
          dbgidle_cnt  <= '0;
        end
        else if(idle_cgen_any) begin
          intfidle_cnt <= intfidle_cnt_nxt;
          dbgidle_cnt  <= dbgidle_cnt_nxt;
        end
      end 

    end 
  end 
  else begin : gb_nointfidle
    assign axist_intfidle = '0;
    assign axist_dbgidle  = '0;
  end

endmodule 

