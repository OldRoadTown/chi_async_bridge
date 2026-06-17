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


module perseus_cb_cpu_cmpx
  import perseus_cb_pkg::*;
#(
  parameter CMPXABLE       = 0,
  parameter NUM_CMPXCORES  = 1,
  parameter NUM_THREADS    = 1,
  parameter NUM_CHI        = 1,
  parameter SYNC_LEVELS    = 2
)
(
  input wire logic clk,       
  input wire logic reset_n,   
  input wire logic poreset_n, 

  input wire logic dftcgen_i,
  input wire logic force_rcg_enable_i,
  input wire logic cb_mbistreq_i,
  input wire logic [NUM_CMPXCORES-1:0] wfxqc_cpu_archcgen,

  input wire logic [NUM_CMPXCORES-1:0]                  warmreset_core_logical,
  output     logic [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cb_thread_nwarmrst_o,

  input wire logic [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cpu_wfireq_i,
  input wire logic [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cpu_wfereq_i,
  input wire logic [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cpu_wfxwake_i,
  input wire logic [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cpu_dbgnopwrdwn_i,
  input wire logic [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cpu_warmrstreq_i,
  input wire logic [NUM_CMPXCORES-1:0]                  cpu_intfidle_i,
  input wire logic [NUM_CMPXCORES-1:0]                  cpu_dbgidle_i,

  output     logic [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cb_wfiack_o,
  output     logic [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cb_wfeack_o,

  output     logic [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cb_thread_pwrdwn_status_o,

  input wire logic     [NUM_CMPXCORES-1:0]              cpu_ncorefaultirq_i,
  input wire logic     [NUM_CMPXCORES-1:0]              cpu_ncoreerrirq_i,
  input wire logic                                      cpu_ncomplexfaultirq_i,
  input wire logic                                      cpu_ncomplexerrirq_i,

  output     logic [NUM_CMPXCORES-1:0]                  cb_wfxqreqn_o,
  input wire logic [NUM_CMPXCORES-1:0]                  cpu_wfxqacceptn_i,
  input wire logic [NUM_CMPXCORES-1:0]                  cpu_wfxqdeny_i,

  input wire logic                                      cpu_sharedintfidle_i,
  input wire logic                                      cpu_shareddbgidle_i,

  output      logic [NUM_CMPXCORES-1:0]                 cb_flcore_preq,
  output      logic [NUM_CMPXCORES-1:0]                 cb_flcore_pstate,
  input  wire logic [NUM_CMPXCORES-1:0]                 cpu_flcore_paccept,

  output      logic                                     cb_sharedflcore_preq,
  output      logic                                     cb_sharedflcore_pstate,
  input  wire logic                                     cpu_sharedflcore_paccept,

  input  wire logic                                     tx_drain_ready,
  output      logic                                     tx_drain_request,

  input wire logic [NUM_CMPXCORES-1:0]                  sys_cpu_idle_reset_req_i,
  output     logic [NUM_CMPXCORES-1:0]                  cpu_sys_idle_reset_ack_o,

  output     logic [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cpu_sys_timer_reset_reqn_o,
  input wire logic [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] sys_cpu_timer_reset_ackn_i,

  output     logic                                      chi_cpu_powerdown_qreqnm0_o,
  input wire logic                                      chi_cpu_powerdown_qacceptnm0_i,
  input wire logic                                      chi_cpu_powerdown_qdenym0_i,
  input wire logic                                      chi_cpu_powerdown_qactivem0_i,

  output     logic                                      chi_cpu_powerdown_qreqnm1_o,
  input wire logic                                      chi_cpu_powerdown_qacceptnm1_i,
  input wire logic                                      chi_cpu_powerdown_qdenym1_i,
  input wire logic                                      chi_cpu_powerdown_qactivem1_i,

  output     logic                                      axistream_cpu_powerdown_qreqn_o,
  input wire logic                                      axistream_cpu_powerdown_qacceptn_i,
  input wire logic                                      axistream_cpu_powerdown_qdeny_i,
  input wire logic                                      axistream_cpu_powerdown_qactive_i,

  output     logic                                      atb_cpu_powerdown_qreqn_o,
  input wire logic                                      atb_cpu_powerdown_qacceptn_i,
  input wire logic                                      atb_cpu_powerdown_qdeny_i,
  input wire logic                                      atb_cpu_powerdown_qactive_i,

  output     logic                                      chi_sys_powerdown_qreqnm0_o,
  input wire logic                                      chi_sys_powerdown_qacceptnm0_i,
  input wire logic                                      chi_sys_powerdown_qdenym0_i,
  input wire logic                                      chi_sys_powerdown_qactivem0_i,

  output     logic                                      chi_sys_powerdown_qreqnm1_o,
  input wire logic                                      chi_sys_powerdown_qacceptnm1_i,
  input wire logic                                      chi_sys_powerdown_qdenym1_i,
  input wire logic                                      chi_sys_powerdown_qactivem1_i,

  output     logic                                      axistream_sys_powerdown_qreqn_o,
  input wire logic                                      axistream_sys_powerdown_qacceptn_i,
  input wire logic                                      axistream_sys_powerdown_qdeny_i,
  input wire logic                                      axistream_sys_powerdown_qactive_i,

  output     logic                                      atb_sys_powerdown_qreqn_o,
  input wire logic                                      atb_sys_powerdown_qacceptn_i,
  input wire logic                                      atb_sys_powerdown_qdeny_i,
  input wire logic                                      atb_sys_powerdown_qactive_i,

  output     logic                                      event_powerdown_qreqn_o,
  input wire logic                                      event_powerdown_qacceptn_i,
  input wire logic                                      event_powerdown_qdeny_i,
  input wire logic                                      event_powerdown_qactive_i,

  output     logic                                      timestamp_powerdown_qreqn_o,
  input wire logic                                      timestamp_powerdown_qacceptn_i,
  input wire logic                                      timestamp_powerdown_qdeny_i,
  input wire logic                                      timestamp_powerdown_qactive_i,

  output     logic                                      chi_clk_qreqnm0_o,
  input wire logic                                      chi_clk_qacceptnm0_i,
  input wire logic                                      chi_clk_qdenym0_i,
  input wire logic                                      chi_clk_qactivem0_i,

  output     logic                                      chi_clk_qreqnm1_o,
  input wire logic                                      chi_clk_qacceptnm1_i,
  input wire logic                                      chi_clk_qdenym1_i,
  input wire logic                                      chi_clk_qactivem1_i,

  input wire logic                                      chi_linkactive_stop,
  output     logic                                      idle_linkdeactivation_req,

  output     logic                                      axistream_clk_qreqn_o,
  input wire logic                                      axistream_clk_qacceptn_i,
  input wire logic                                      axistream_clk_qdeny_i,
  input wire logic                                      axistream_clk_qactive_i,

  output     logic                                      atb_clk_qreqn_o,
  input wire logic                                      atb_clk_qacceptn_i,
  input wire logic                                      atb_clk_qdeny_i,
  input wire logic                                      atb_clk_qactive_i,

  output     logic                                      event_clk_qreqn_o,
  input wire logic                                      event_clk_qacceptn_i,
  input wire logic                                      event_clk_qdeny_i,
  input wire logic                                      event_clk_qactive_i,

  output     logic                                      timestamp_clk_qreqn_o,
  input wire logic                                      timestamp_clk_qacceptn_i,
  input wire logic                                      timestamp_clk_qdeny_i,
  input wire logic                                      timestamp_clk_qactive_i,



  output     logic         [NUM_CMPXCORES-1:0]                    cpu_sys_idle_pdeny_o,
  output     logic         [NUM_CMPXCORES-1:0]                    cpu_sys_idle_paccept_o,
  output     logic         [NUM_CMPXCORES-1:0]                    cpu_sys_idle_pactive_run_o,
  output     logic         [NUM_CMPXCORES-1:0]                    cpu_sys_idle_pactive_warmrst_o,
  output     logic         [NUM_CMPXCORES-1:0]                    cpu_sys_idle_dbgnopwrdwn_o,
  output     logic         [NUM_CMPXCORES-1:0][NUM_THREADS-1:0]   cpu_sys_idle_wfireqn_o,
  output     logic         [NUM_CMPXCORES-1:0][NUM_THREADS-1:0]   cpu_sys_idle_wfereq_o,
  output     logic         [NUM_CMPXCORES-1:0]                    cpu_sys_wfx_qstate_run_o,
  output     logic         [NUM_CMPXCORES-1:0]                    cpu_sys_wfx_qstate_run_ns_o,
  output     logic         [NUM_CMPXCORES-1:0]                    wfx_qstate_run_ns_o,
  output     logic         [NUM_CMPXCORES-1:0]                    wfe_event_block,
  input wire logic         [NUM_CMPXCORES-1:0]                    sys_cpu_idle_preq_i,
  input wire cpu_pstate_t  [NUM_CMPXCORES-1:0]                    sys_cpu_idle_pstate_i,

  output     logic                     cpu_sys_syscoreq_o,
  input wire logic                     sys_cpu_syscoack_i,

  output     logic                     idle_sysclk_req_o,

  output     logic                     idle_syscoh_handshake_o,

  output     logic                     idle_atb_wfxreq_o,

  input wire logic         [NUM_CMPXCORES-1:0]                    event_mst_qactive,

  output     logic         [NUM_CMPXCORES-1:0]                    sys_cpu_idle_reset_req_sync,

  input wire logic         [NUM_CMPXCORES-1:0]                    axist_dbgidle,
  input wire logic         [NUM_CMPXCORES-1:0]                    axist_intfidle,
  output     logic         [NUM_CMPXCORES-1:0]                    idle_in_wfx_ret,
  output     logic         [NUM_CMPXCORES-1:0]                    idle_axist_off_noret,
  output     logic         [NUM_CMPXCORES-1:0]                    idle_axist_dbgrecov,
  output     logic         [NUM_CMPXCORES-1:0]                    idle_axist_semioff_noret
);

  localparam INCR = 1;
  localparam MAX = NUM_CMPXCORES - 1;
  localparam LOG_CMPXCORES = ((NUM_CMPXCORES>1) ? $clog2(NUM_CMPXCORES) : 1);
  localparam CMPX_PSTATE_W = $bits(idle_pstate_1hot_t);
  localparam CNTR_W   = 3;
  localparam CNTR_THRES = 2;

  logic              [NUM_CMPXCORES-1:0]                     idle_preq_sync;
  logic              [NUM_CMPXCORES-1:0]                     idlepreq_q;
  logic              [NUM_CMPXCORES-1:0]                     idlepreq_mux;
  logic              [NUM_CMPXCORES-1:0]                     idlepreq;
  logic              [NUM_CMPXCORES-1:0]                     idlepdeny;
  logic              [NUM_CMPXCORES-1:0]                     idlepaccept;
  logic              [NUM_CMPXCORES-1:0]                     idlepstate_en;
  cpu_pstate_t       [NUM_CMPXCORES-1:0]                     cdc_idlepstate_q;
  cpu_pstate_t       [NUM_CMPXCORES-1:0]                     idlepstate;

  logic              [NUM_CMPXCORES-1:0]                     tx_drain_request_core;
  logic              [NUM_CMPXCORES-1:0]                     tx_drain_ready_core;

  logic                                                      cmpx_preq;
  logic                                                      cmpx_pch_req;
  logic                                                      cmpx_pch_stable;
  logic                                                      cmpx_pch_active;
  logic                                                      cmpx_pch_resp;
  logic                                                      cmpx_pch_idlepaccept;
  logic                                                      cmpx_pch_idlepdeny;
  logic                                                      cmpx_pch_fwdpaccept;
  logic                                                      cmpx_pch_fwdpaccept_intfidle;
  logic              [NUM_CMPXCORES-1:0] [NUM_THREADS-1:0]   cmpx_pch_fwdpaccept_intfidle_cthd;
  logic                                                      set_idle_forcepdeny;
  logic                                                      clear_idle_forcepdeny;
  logic                                                      next_idle_forcepdeny;
  logic                                                      idle_forcepdeny_q;
  logic              [NUM_CMPXCORES-1:0]                     idle_fwdaccept;
  logic                                                      idle_deny;
  logic                                                      idle_complete;
  cmpx_cpu_fsm_t                                             cmpx_fsm;
  cmpx_cpu_fsm_t                                             next_cmpx_fsm;
  cmpx_cpu_fsm_t                                             next_cmpx_fsm_dbgr;
  logic                                                      idle2complete;
  logic                                                      idle2wfx_brdg;
  logic                                                      idle2wfxret_brdg;
  logic                                                      idle2wfx_open;
  logic                                                      idle2chi_off;
  logic                                                      idle2chi_open;
  logic                                                      idle2warm_wfx;
  logic                                                      idle2pwrdn_grp2;
  logic                                                      idle2pwrdn_grp4;
  logic                                                      idle2pwrdn_grp1_grp2;
  logic                                                      idle2pwrdn_grp3_grp4;
  logic                                                      idle2pwrdn_grp1_grp3;
  logic                                                      idle2pwrdn_grp3;
  logic                                                      idle2pwrup_brdg;
  logic              [NUM_CMPXCORES-1:0]                     cmpx_paccept_q;
  logic              [NUM_CMPXCORES-1:0]                     cmpx_pdeny_q;
  logic              [NUM_CMPXCORES-1:0]                     set_cmpx_paccept;
  logic              [NUM_CMPXCORES-1:0]                     set_cmpx_pdeny;
  logic              [NUM_CMPXCORES-1:0]                     next_cmpx_paccept;
  logic              [NUM_CMPXCORES-1:0]                     next_cmpx_pdeny;
  logic                                                      cmpx_accept_1;
  logic                                                      cmpx_accept_2;
  logic                                                      cmpx_accept_3;
  logic                                                      cmpx_deny_1;
  logic                                                      cmpx_deny_2;
  logic                                                      cmpx_deny_3;
  logic                                                      cmpx_deny_4;
  logic                                                      cmpx_deny_5;
  logic                                                      run2off;
  logic                                                      run2emu;
  logic                                                      run2wfx;
  logic                                                      run2wfxret;
  logic                                                      emu2off;
  logic                                                      emu2run;
  logic                                                      off2run;
  logic                                                      wfx2run;
  logic                                                      run2nochi;
  logic                                                      run2warm_wfx;
  logic                                                      nochi2run;
  logic                                                      wfxret2run;
  logic                                                      next_run2off;
  logic                                                      next_run2emu;
  logic                                                      next_run2wfx;
  logic                                                      next_run2wfxret;
  logic                                                      next_warm_wfx2wfx;
  logic                                                      next_warm_wfx2wfxret;
  logic                                                      next_emu2off;
  logic                                                      next_run2nochi;
  logic                                                      next_run2warm_wfx;
  logic                                                      run2off_q;
  logic                                                      run2emu_q;
  logic                                                      run2nochi_q;
  logic                                                      run2warm_wfx_q;
  logic                                                      run2wfx_q;
  logic                                                      run2wfxret_q;
  logic                                                      warm_wfx2wfx_q;
  logic                                                      warm_wfx2wfxret_q;
  logic                                                      warm_wfx2wfx;
  logic                                                      warm_wfx2wfxret;
  logic                                                      emu2off_q;
  logic                                                      preq_wfx_vld;
  logic                                                      preq_wfxret_vld;
  logic                                                      preq_off_vld;
  logic                                                      preq_emu_vld;
  cpu_pstate_t       [NUM_CMPXCORES-1:0]                     idle_cur_pstate;
  idle_pstate_1hot_t [NUM_CMPXCORES-1:0]                     next_preq_pstate;
  idle_pstate_1hot_t [NUM_CMPXCORES-1:0]                     next_idle_pstate;
  idle_pstate_1hot_t [NUM_CMPXCORES-1:0]                     cur_idle_pstate;
  idle_pstate_1hot_t                                         next_cmpx_pstate;
  idle_pstate_1hot_t                                         cur_cmpx_pstate;
  logic              [CMPX_PSTATE_W-1:0]                     auto_next_cmpx_pstate;
  logic              [CMPX_PSTATE_W-1:0]                     auto_cur_cmpx_pstate;
  logic                                                      cmpx_run;
  logic                                                      rr_counter_en;
  logic              [LOG_CMPXCORES-1:0]                     next_rr_counter;
  logic              [LOG_CMPXCORES-1:0]                     rr_counter_q;
  logic              [NUM_CMPXCORES-1:0]                     preq_1hot;
  logic              [NUM_CMPXCORES-1:0]                     preq_1hot_q;
  logic              [NUM_CMPXCORES-1:0]                     preq_1hot_in;
  logic              [NUM_CMPXCORES-1:0]                     idle_wfxreq;
  logic              [NUM_CMPXCORES-1:0]                     idle_wfireq;
  logic                                                      sys_cpu_syscoack_sync;
  logic                                                      syscoreq;
  logic                                                      next_syscoreq;
  logic                                                      pwr_grp1_aggr_active;
  logic                                                      pwr_grp2_aggr_active;
  logic                                                      pwr_grp3_aggr_active;
  logic                                                      pwr_grp4_aggr_active;
  logic                                                      next_clk_qreq;
  logic                                                      next_pwr_grp1_qreq;
  logic                                                      next_pwr_grp2_qreq;
  logic                                                      next_pwr_grp3_qreq;
  logic                                                      next_pwr_grp4_qreq;
  logic                                                      clk_qreq;
  logic                                                      pwr_grp1_qreq;
  logic                                                      pwr_grp2_qreq;
  logic                                                      pwr_grp3_qreq;
  logic                                                      pwr_grp4_qreq;
  logic                                                      clk_qrun;
  logic                                                      clk_qacceptn;
  logic                                                      clk_qreqn;
  logic                                                      clk_qdeny;
  logic                                                      clk_qstopped;
  logic                                                      clk_qdenied;
  logic                                                      next_warm_clk_qreq;
  logic                                                      warm_clk_qrun;
  logic                                                      warm_clk_qacceptn;
  logic                                                      warm_clk_qreqn;
  logic                                                      warm_clk_qdeny;
  logic                                                      next_warmclk_qreq;
  logic                                                      warm_clk_qreq;
  logic                                                      warm_clk_qactive;
  logic                                                      warm_clk_qstopped;
  logic                                                      warm_clk_qdenied;
  logic                                                      warm_clk_qreq_dbgr;
  logic                                                      pwr_grp1_qrun;
  logic                                                      pwr_grp1_qstopped;
  logic                                                      pwr_grp1_qdenied;
  logic                                                      pwr_grp1_done;
  logic                                                      pwr_grp2_qrun;
  logic                                                      pwr_grp2_qstopped;
  logic                                                      pwr_grp2_qdenied;
  logic                                                      pwr_grp2_done;
  logic                                                      pwr_grp3_qrun;
  logic                                                      pwr_grp3_qstopped;
  logic                                                      pwr_grp3_qdenied;
  logic                                                      pwr_grp3_done;
  logic                                                      pwr_grp4_qrun;
  logic                                                      pwr_grp4_qstopped;
  logic                                                      pwr_grp4_qdenied;
  logic                                                      pwr_grp4_done;
  logic                                                      pwr_qrun_combined;
  logic                                                      pwr_qstopped_combined;
  logic                                                      pwr_qdenied_combined;
  logic                                                      clk_qrun_combined;
  logic                                                      clk_qstopped_combined;
  logic                                                      clk_qdenied_combined;
  logic                                                      pwr_qrun_grp12;
  logic                                                      pwr_qstopped_grp12;
  logic                                                      pwr_qdenied_grp12;
  logic                                                      pwr_qrun_grp13;
  logic                                                      pwr_qstopped_grp13;
  logic                                                      pwr_qdenied_grp13;
  logic                                                      pwr_qrun_grp34;
  logic                                                      pwr_qstopped_grp34;
  logic                                                      pwr_qdenied_grp34;
  logic                                                      pwr_grp1_qacceptn;
  logic                                                      pwr_grp1_qdeny;
  logic                                                      pwr_grp1_qactive;
  logic                                                      pwr_grp1_qreqn;
  logic                                                      pwr_grp2_qacceptn;
  logic                                                      pwr_grp2_qdeny;
  logic                                                      pwr_grp2_qactive;
  logic                                                      pwr_grp2_qreqn;
  logic                                                      pwr_grp3_qacceptn;
  logic                                                      pwr_grp3_qdeny;
  logic                                                      pwr_grp3_qactive;
  logic                                                      pwr_grp3_qreqn;
  logic                                                      pwr_grp4_qacceptn;
  logic                                                      pwr_grp4_qdeny;
  logic                                                      pwr_grp4_qactive;
  logic                                                      pwr_grp4_qreqn;
  logic                                                      clk_qreq_dbgr;
  logic                                                      pwr_grp1_qreq_dbgr;
  logic                                                      pwr_grp2_qreq_dbgr;
  logic                                                      pwr_grp3_qreq_dbgr;
  logic                                                      pwr_grp4_qreq_dbgr;
  logic                                                      clk_qactive;
  logic                                                      clk_qactive_raw;
  logic                                                      clk_qactive_cntr_en;
  logic [CNTR_W-1:0]                                         clk_qactive_cntr_q;
  logic [CNTR_W-1:0]                                         next_clk_qactive_cntr;
  logic                                                      brdg_nondbg_clk_qactive;
  logic                                                      brdg_wfx_cg_ready;
  logic                                                      brdg_wfx_ret_ready;
  logic                                                      brdg_emu_ready;
  logic                                                      brdg_off_ready;
  logic                                                      brdg_off_ready_final;
  logic                                                      brdg_emu_ready_final;
  logic                                                      wfxreq_vld;
  logic                                                      wfireq_vld;
  logic                                                      preq_emu_vld_final;
  logic                                                      preq_off_vld_final;

  logic              [NUM_CMPXCORES-1:0]                     idle_reset_req_masked;
  logic              [NUM_CMPXCORES-1:0]                     idle_pstate_run;
  logic              [NUM_CMPXCORES-1:0]                     idle_pstate_off;
  logic              [NUM_CMPXCORES-1:0]                     idle_pstate_emu;
  logic                                                      dbgrecov_mode;
  logic                                                      dbgrecov_entry;
  logic                                                      dbgrecov_clken;
  dbgrecov_fsm_t                                             dbgrecov_fsm;
  dbgrecov_fsm_t                                             next_dbgrecov_fsm;
  logic                                                      atb_drained;
  logic                                                      chi_drained;
  logic                                                      atb_sys_powerdown_done;
  logic                                                      disable_assertion;
  logic                                                      disable_assertion_mod;
  flushfsm_state_t                                           flushfsm_state;
  flushfsm_state_t                                           next_flushfsm_state;
  logic                                                      cpu_sharedflcore_paccept_int;
  flush_pstate_t                                             next_cb_sharedflcore_pstate;
  flush_pstate_t                                             cb_sharedflcore_pstate_q;
  logic            [NUM_CMPXCORES-1:0] [NUM_THREADS-1:0]     cpu_wfireq_rs;
  logic            [NUM_CMPXCORES-1:0] [NUM_THREADS-1:0]     cpu_wfereq_rs;
  logic            [NUM_CMPXCORES-1:0] [NUM_THREADS-1:0]     sticky_wfxwake;
  logic            [NUM_CMPXCORES-1:0] [NUM_THREADS-1:0]     wfxwake_pendreq;
  logic            [NUM_CMPXCORES-1:0]                       cpu_intfidle_all;
  logic            [NUM_CMPXCORES-1:0]                       cpu_dbgidle_all;
  logic                                                      err_irq_active;
  logic            [NUM_CMPXCORES-1:0]                       err_irq_active_core;
  logic            [NUM_CMPXCORES-1:0]                       next_sticky_err_irq_active;
  logic            [NUM_CMPXCORES-1:0]                       sticky_err_irq_active;
  logic            [NUM_CMPXCORES-1:0]                       set_err_irq_active;
  logic                                                      clr_err_irq_active;

  assign cpu_intfidle_all = cpu_intfidle_i & axist_intfidle;
  assign cpu_dbgidle_all  = cpu_dbgidle_i  & axist_dbgidle;




  always_ff @( posedge clk or negedge poreset_n ) begin
    if( ~poreset_n )
      idlepreq_q[NUM_CMPXCORES-1:0] <= {NUM_CMPXCORES{1'b0}};
    else
      idlepreq_q[NUM_CMPXCORES-1:0] <= idle_preq_sync[NUM_CMPXCORES-1:0];
  end

  assign idlepstate_en[NUM_CMPXCORES-1:0] = idle_preq_sync[NUM_CMPXCORES-1:0] & ~idlepreq_q[NUM_CMPXCORES-1:0];

  for( genvar core=0; core<NUM_CMPXCORES; core++ ) begin:g_idle_sync
    perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_idle_preq_sync
    (
      .clk     (clk),
      .reset_n (poreset_n),
      .din_i   (sys_cpu_idle_preq_i[core]),
      .dout_o  (idle_preq_sync[core])
    );
    always_ff @(posedge clk or negedge poreset_n ) begin
      if( ~poreset_n )
        cdc_idlepstate_q[core] <= {$bits(cpu_pstate_t){1'b0}};
      else if(idlepstate_en[core])
        cdc_idlepstate_q[core] <= sys_cpu_idle_pstate_i[core];
    end
  end 

  if( NUM_CMPXCORES > 1 ) begin:g_arb_preq
    assign rr_counter_en   = |( ~idle_preq_sync[NUM_CMPXCORES-1:0] & idlepreq_q[NUM_CMPXCORES-1:0] );
    assign next_rr_counter =  ( (rr_counter_q >= MAX[LOG_CMPXCORES-1:0] ) ? {LOG_CMPXCORES{1'b0}}
                                                                          : ( rr_counter_q + INCR[LOG_CMPXCORES-1:0]) );

    always_ff @(posedge clk or negedge poreset_n) begin
      if (~poreset_n)
        rr_counter_q[LOG_CMPXCORES-1:0] <= {LOG_CMPXCORES{1'b0}};
      else if (rr_counter_en)
        rr_counter_q[LOG_CMPXCORES-1:0] <= next_rr_counter[LOG_CMPXCORES-1:0];
    end

    perseus_cb_rr_arb #( .WIDTH(NUM_CMPXCORES) ) u_arb (
      .clk          ( clk                              ),
      .reset_n      ( poreset_n                        ),
      .rr_counter_i ( rr_counter_q [LOG_CMPXCORES-1:0] ),
      .requests_i   ( idlepreq_q   [NUM_CMPXCORES-1:0] ),
      .arb_o        ( preq_1hot    [NUM_CMPXCORES-1:0] )
    );

    assign preq_1hot_in[NUM_CMPXCORES-1:0] = cmpx_pch_stable ? preq_1hot  [NUM_CMPXCORES-1:0]
                                                             : preq_1hot_q[NUM_CMPXCORES-1:0];
    always_ff @(posedge clk or negedge poreset_n) begin
      if (~poreset_n)
        preq_1hot_q[NUM_CMPXCORES-1:0] <= {NUM_CMPXCORES{1'b0}};
      else
        preq_1hot_q[NUM_CMPXCORES-1:0] <= preq_1hot_in[NUM_CMPXCORES-1:0];
    end

    for( genvar core=0; core<NUM_CMPXCORES; core++ ) begin:g_mux_preq
      assign idlepreq_mux[core] =  preq_1hot_q[core] ? idlepreq_q[core] : 1'b0;
    end
  end else begin:g_noarb_preq
    assign idlepreq_mux[0] = idlepreq_q[0];
    assign preq_1hot_q [0] = idlepreq_q[0];

    assign rr_counter_en   = 1'b0;
    assign next_rr_counter = {LOG_CMPXCORES{1'b0}};
    assign rr_counter_q    = {LOG_CMPXCORES{1'b0}};
    assign preq_1hot       = {NUM_CMPXCORES{1'b0}};
    assign preq_1hot_in    = {NUM_CMPXCORES{1'b0}};
  end


  for( genvar core=0; core<NUM_CMPXCORES; core++ ) begin:g_nxt_idle_pstate
    always_comb begin
      case( cdc_idlepstate_q[core].cstate )
        IDLE_C_OFF       : next_preq_pstate[core] = CMPX_CPU_OFF;
        IDLE_C_EMU       : next_preq_pstate[core] = CMPX_CPU_EMU;
        IDLE_C_WFE_RET   : next_preq_pstate[core] = CMPX_CPU_WFXRET;
        IDLE_C_WFI_RET   : next_preq_pstate[core] = CMPX_CPU_WFXRET;
        IDLE_C_WFE_CG    : next_preq_pstate[core] = CMPX_CPU_WFX;
        IDLE_C_WFI_CG    : next_preq_pstate[core] = CMPX_CPU_WFX;
        IDLE_C_RUN_NOCHI : next_preq_pstate[core] = CMPX_CPU_RUN_NOCHI;
        IDLE_C_RUN       : next_preq_pstate[core] = CMPX_CPU_RUN;
        default          : next_preq_pstate[core] = idle_pstate_1hot_t'('x);
      endcase
    end
    assign next_idle_pstate[core] = preq_1hot_q[core] ? next_preq_pstate[core] : cur_idle_pstate[core];

    always_comb begin
      case( idle_cur_pstate[core].cstate )
        IDLE_C_OFF       : cur_idle_pstate[core] = CMPX_CPU_OFF;
        IDLE_C_EMU       : cur_idle_pstate[core] = CMPX_CPU_EMU;
        IDLE_C_WFE_RET   : cur_idle_pstate[core] = CMPX_CPU_WFXRET;
        IDLE_C_WFI_RET   : cur_idle_pstate[core] = CMPX_CPU_WFXRET;
        IDLE_C_WFE_CG    : cur_idle_pstate[core] = CMPX_CPU_WFX;
        IDLE_C_WFI_CG    : cur_idle_pstate[core] = CMPX_CPU_WFX;
        IDLE_C_RUN_NOCHI : cur_idle_pstate[core] = CMPX_CPU_RUN_NOCHI;
        IDLE_C_RUN       : cur_idle_pstate[core] = CMPX_CPU_RUN;
        default          : cur_idle_pstate[core] = idle_pstate_1hot_t'('x);
      endcase
    end
    assign idle_pstate_run [core] = (cur_idle_pstate[core] == CMPX_CPU_RUN);
    assign idle_pstate_off [core] = (cur_idle_pstate[core] == CMPX_CPU_OFF);
    assign idle_pstate_emu [core] = (cur_idle_pstate[core] == CMPX_CPU_EMU);
  end

  always_comb begin
    auto_next_cmpx_pstate[CMPX_PSTATE_W-1:0] = {CMPX_PSTATE_W{1'b0}};
    for( integer i=0; i<NUM_CMPXCORES; i++ )
      auto_next_cmpx_pstate[CMPX_PSTATE_W-1:0] = auto_next_cmpx_pstate[CMPX_PSTATE_W-1:0] | next_idle_pstate[i][CMPX_PSTATE_W-1:0];
  end

  always_comb begin
    auto_cur_cmpx_pstate[CMPX_PSTATE_W-1:0] = {CMPX_PSTATE_W{1'b0}};
    for( integer i=0; i<NUM_CMPXCORES; i++ )
      auto_cur_cmpx_pstate[CMPX_PSTATE_W-1:0] = auto_cur_cmpx_pstate[CMPX_PSTATE_W-1:0] | cur_idle_pstate[i][CMPX_PSTATE_W-1:0];
  end

  always_comb begin
    case( auto_next_cmpx_pstate[CMPX_PSTATE_W-1:0] ) inside
      7'b1??????: next_cmpx_pstate = CMPX_CPU_RUN;
      7'b01?????: next_cmpx_pstate = CMPX_CPU_RUN_NOCHI;
      7'b0001?1?: next_cmpx_pstate = CMPX_CPU_WFX_WARM; 
      7'b000?11?: next_cmpx_pstate = CMPX_CPU_WFX_WARM; 
      7'b0001?0?: next_cmpx_pstate = CMPX_CPU_WFX;
      7'b000010?: next_cmpx_pstate = CMPX_CPU_WFXRET;
      7'b000001?: next_cmpx_pstate = CMPX_CPU_EMU;
      7'b0000001: next_cmpx_pstate = CMPX_CPU_OFF;
      default   : next_cmpx_pstate = idle_pstate_1hot_t'('x);
    endcase
  end

  always_comb begin
    case( auto_cur_cmpx_pstate[CMPX_PSTATE_W-1:0] ) inside
      7'b1??????: cur_cmpx_pstate = CMPX_CPU_RUN;
      7'b01?????: cur_cmpx_pstate = CMPX_CPU_RUN_NOCHI;
      7'b0001?1?: cur_cmpx_pstate = CMPX_CPU_WFX_WARM; 
      7'b000?11?: cur_cmpx_pstate = CMPX_CPU_WFX_WARM; 
      7'b0001?0?: cur_cmpx_pstate = CMPX_CPU_WFX;
      7'b000010?: cur_cmpx_pstate = CMPX_CPU_WFXRET;
      7'b000001?: cur_cmpx_pstate = CMPX_CPU_EMU;
      7'b0000001: cur_cmpx_pstate = CMPX_CPU_OFF;
      default   : cur_cmpx_pstate = idle_pstate_1hot_t'('x);
    endcase
  end


  assign clk_qactive_raw =  chi_clk_qactivem0_i |  chi_clk_qactivem1_i | event_clk_qactive_i | atb_clk_qactive_i |
                            axistream_clk_qactive_i;

  always_ff @(posedge clk or negedge poreset_n)
  if (~poreset_n)
     clk_qactive_cntr_q[CNTR_W-1:0] <= {CNTR_W{1'b1}};
  else if(clk_qactive_cntr_en)
     clk_qactive_cntr_q[CNTR_W-1:0] <= next_clk_qactive_cntr[CNTR_W-1:0];

  assign next_clk_qactive_cntr[CNTR_W-1:0] = (clk_qactive_cntr_q[CNTR_W-1:0] + {{CNTR_W-1{1'b0}},1'b1}) & {CNTR_W{~clk_qactive_raw}};

  assign clk_qactive_cntr_en = clk_qactive_raw ? (|clk_qactive_cntr_q[CNTR_W-1:0]) : ~clk_qactive_cntr_q[CNTR_THRES];

  assign brdg_nondbg_clk_qactive = ~clk_qactive_cntr_q[CNTR_THRES] | clk_qactive_raw;

  assign clr_err_irq_active = (cmpx_fsm == CMPX_CPU_IDLE);

  for (genvar core = 0; core < NUM_CMPXCORES; core++) begin : gen_errirq_core
    assign set_err_irq_active[core]  = ~(cpu_ncomplexfaultirq_i    &
                                         cpu_ncomplexerrirq_i      &
                                         cpu_ncorefaultirq_i[core] &
                                         cpu_ncoreerrirq_i[core]);
  end

  always_ff @(posedge clk or negedge poreset_n) begin
    if (~poreset_n) begin
      sticky_err_irq_active[NUM_CMPXCORES-1:0] <= '0;
    end else begin
      sticky_err_irq_active[NUM_CMPXCORES-1:0] <= next_sticky_err_irq_active[NUM_CMPXCORES-1:0];
    end
  end

  assign next_sticky_err_irq_active[NUM_CMPXCORES-1:0] = (set_err_irq_active[NUM_CMPXCORES-1:0] | (sticky_err_irq_active[NUM_CMPXCORES-1:0] & ~{NUM_CMPXCORES{clr_err_irq_active}}));
  assign err_irq_active_core[NUM_CMPXCORES-1:0]        = sticky_err_irq_active[NUM_CMPXCORES-1:0] | set_err_irq_active[NUM_CMPXCORES-1:0];

  assign err_irq_active = (|err_irq_active_core[NUM_CMPXCORES-1:0]);

  if( CMPXABLE == 1 ) begin:cmpx_shared_ready
    assign brdg_wfx_cg_ready = ~brdg_nondbg_clk_qactive & cpu_sharedintfidle_i & cpu_shareddbgidle_i;
    assign brdg_wfx_ret_ready = ~pwr_grp1_qactive & ~pwr_grp2_qactive &  ~pwr_grp3_qactive &  ~pwr_grp4_qactive &
                                ~brdg_nondbg_clk_qactive & cpu_sharedintfidle_i & cpu_shareddbgidle_i;

    assign brdg_emu_ready     = ~err_irq_active;

    assign brdg_off_ready     =  ~axistream_cpu_powerdown_qactive_i & ~axistream_sys_powerdown_qactive_i & cpu_shareddbgidle_i;

    assign chi_drained = cpu_sharedintfidle_i & ~pwr_grp4_qactive;
    assign atb_drained = cpu_shareddbgidle_i  & ~pwr_grp3_qactive;

    assign brdg_emu_ready_final  = chi_drained & ~event_powerdown_qactive_i & ~timestamp_powerdown_qactive_i & ~err_irq_active;
    assign brdg_off_ready_final  = atb_drained & brdg_emu_ready_final & ~axistream_cpu_powerdown_qactive_i & cpu_shareddbgidle_i;

  end else begin:cmpx_noshared_ready
    assign brdg_wfx_cg_ready = ~brdg_nondbg_clk_qactive;
    assign brdg_wfx_ret_ready = ~pwr_grp1_qactive & ~pwr_grp2_qactive & ~pwr_grp3_qactive & ~pwr_grp4_qactive &
                                ~brdg_nondbg_clk_qactive;

    assign brdg_emu_ready     = ~err_irq_active;

    assign brdg_off_ready     =  brdg_emu_ready &
                                ~axistream_cpu_powerdown_qactive_i & ~axistream_sys_powerdown_qactive_i;

    assign chi_drained = cpu_intfidle_all & ~pwr_grp4_qactive;
    assign atb_drained = cpu_dbgidle_all  & ~pwr_grp3_qactive;

    assign brdg_emu_ready_final  = chi_drained & ~event_powerdown_qactive_i & ~timestamp_powerdown_qactive_i & ~err_irq_active;
    assign brdg_off_ready_final  = atb_drained & brdg_emu_ready_final & ~axistream_cpu_powerdown_qactive_i;

  end 

  assign wfxreq_vld = &idle_wfxreq[NUM_CMPXCORES-1:0];
  assign wfireq_vld = &idle_wfireq[NUM_CMPXCORES-1:0];

  assign idle_atb_wfxreq_o = &idle_wfxreq[NUM_CMPXCORES-1:0];

  assign preq_emu_vld_final = cmpx_pch_req & run2emu_q & brdg_emu_ready_final;
  assign preq_off_vld_final = cmpx_pch_req & (run2off_q | emu2off_q) & brdg_off_ready_final;


  assign cmpx_pch_active      = |{idle_preq_sync[NUM_CMPXCORES-1:0],cmpx_paccept_q[NUM_CMPXCORES-1:0],
                                  cmpx_pdeny_q[NUM_CMPXCORES-1:0],dbgrecov_mode,dbgrecov_entry} & ~cb_mbistreq_i;

  assign cmpx_preq            = |idlepreq_mux[NUM_CMPXCORES-1:0];
  assign cmpx_pch_req         =  cmpx_preq & ~(|cmpx_pdeny_q[NUM_CMPXCORES-1:0]) & ~(|cmpx_paccept_q[NUM_CMPXCORES-1:0]);
  assign cmpx_pch_stable      = ~cmpx_preq & ~(|cmpx_pdeny_q[NUM_CMPXCORES-1:0]) & ~(|cmpx_paccept_q[NUM_CMPXCORES-1:0]);
  assign cmpx_pch_idlepaccept = |idlepaccept[NUM_CMPXCORES-1:0];
  assign cmpx_pch_idlepdeny   = |idlepdeny[NUM_CMPXCORES-1:0];
  assign cmpx_pch_fwdpaccept  = |idle_fwdaccept[NUM_CMPXCORES-1:0];

  for (genvar core = 0; core < NUM_CMPXCORES; core++) begin : gen_fwdaccpt_core
    for (genvar thd = 0; thd < NUM_THREADS; thd++) begin : gen_fwdaccpt_thd
      assign wfxwake_pendreq[core][thd]                   = (cpu_wfireq_rs[core][thd] | cpu_wfereq_rs[core][thd]) & sticky_wfxwake[core][thd];
      assign cmpx_pch_fwdpaccept_intfidle_cthd[core][thd] = idle_fwdaccept[core] & ( cpu_intfidle_all[core] | wfxwake_pendreq[core][thd] |
                                                                                    (next_preq_pstate[core] == CMPX_CPU_WFX)           |
                                                                                    (next_preq_pstate[core] == CMPX_CPU_WFXRET)        );
    end
  end
  assign cmpx_pch_fwdpaccept_intfidle = |cmpx_pch_fwdpaccept_intfidle_cthd;

  assign run2off       = (cur_cmpx_pstate == CMPX_CPU_RUN)         &
                         (next_cmpx_pstate == CMPX_CPU_OFF);
  assign run2emu       = (cur_cmpx_pstate == CMPX_CPU_RUN)         &
                         (next_cmpx_pstate == CMPX_CPU_EMU);
  assign run2wfx       = (cur_cmpx_pstate == CMPX_CPU_RUN) &
                         (next_cmpx_pstate == CMPX_CPU_WFX);
  assign run2wfxret    = (cur_cmpx_pstate == CMPX_CPU_RUN) &
                         (next_cmpx_pstate == CMPX_CPU_WFXRET);
  assign warm_wfx2wfx  = (cur_cmpx_pstate == CMPX_CPU_WFX_WARM) &
                         (next_cmpx_pstate == CMPX_CPU_WFX);
  assign warm_wfx2wfxret=(cur_cmpx_pstate == CMPX_CPU_WFX_WARM) &
                         (next_cmpx_pstate == CMPX_CPU_WFXRET);
  assign emu2off       = (cur_cmpx_pstate  == CMPX_CPU_EMU)        &
                         (next_cmpx_pstate == CMPX_CPU_OFF);
  assign wfx2run       = (cur_cmpx_pstate == CMPX_CPU_WFX |
                           cur_cmpx_pstate == CMPX_CPU_WFX_WARM)  &
                         (next_cmpx_pstate == CMPX_CPU_RUN);
  assign wfxret2run    = (cur_cmpx_pstate == CMPX_CPU_WFXRET |
                           cur_cmpx_pstate == CMPX_CPU_WFX_WARM)   &
                         (next_cmpx_pstate == CMPX_CPU_RUN);
  assign emu2run       = (cur_cmpx_pstate == CMPX_CPU_EMU)         &
                         (next_cmpx_pstate == CMPX_CPU_RUN);
  assign off2run       = (cur_cmpx_pstate == CMPX_CPU_OFF)         &
                           (next_cmpx_pstate == CMPX_CPU_RUN);
  assign run2nochi     = (cur_cmpx_pstate == CMPX_CPU_RUN)         &
                           (next_cmpx_pstate == CMPX_CPU_RUN_NOCHI);
  assign nochi2run     = (cur_cmpx_pstate == CMPX_CPU_RUN_NOCHI)   &
                           (next_cmpx_pstate == CMPX_CPU_RUN);
  assign run2warm_wfx  = (cur_cmpx_pstate == CMPX_CPU_RUN)         &
                         (next_cmpx_pstate == CMPX_CPU_WFX_WARM);

  assign preq_wfx_vld    = cmpx_pch_req &  (run2wfx_q|warm_wfx2wfx_q)     & wfxreq_vld & brdg_wfx_cg_ready;
  assign preq_wfxret_vld = cmpx_pch_req &  (run2wfxret_q|warm_wfx2wfxret_q)& wfxreq_vld & brdg_wfx_ret_ready;
  assign preq_emu_vld    = cmpx_pch_req &  run2emu_q                      & wfireq_vld & brdg_emu_ready;
  assign preq_off_vld    = cmpx_pch_req & (run2off_q|run2emu_q|emu2off_q) & wfireq_vld & brdg_off_ready;

  assign idle2wfx_brdg        = cmpx_pch_req & (run2wfx | warm_wfx2wfx)    & wfxreq_vld & brdg_wfx_cg_ready;
  assign idle2wfxret_brdg     = cmpx_pch_req & (run2wfxret | warm_wfx2wfxret) & wfxreq_vld & brdg_wfx_ret_ready;
  assign idle2pwrdn_grp2      = cmpx_pch_req & run2emu    & wfireq_vld & brdg_emu_ready;
  assign idle2pwrdn_grp4      = cmpx_pch_req & run2emu    & wfireq_vld & brdg_emu_ready;
  assign idle2pwrdn_grp1_grp3 = cmpx_pch_req & emu2off    & wfireq_vld & brdg_off_ready_final;
  assign idle2pwrdn_grp1_grp2 = cmpx_pch_req & run2off    & wfireq_vld & brdg_off_ready;
  assign idle2pwrdn_grp3_grp4 = cmpx_pch_req & run2off    & wfireq_vld & brdg_off_ready;
  assign idle2pwrup_brdg      = cmpx_pch_req & (emu2run | off2run);
  assign idle2wfx_open        = cmpx_pch_req & (wfx2run | wfxret2run);
  assign idle2chi_off         = cmpx_pch_req & run2nochi;
  assign idle2warm_wfx        = cmpx_pch_req & run2warm_wfx;
  assign idle2chi_open        = cmpx_pch_req & nochi2run;

  assign idle2complete         = cmpx_pch_req & ~idle2wfx_brdg   & ~idle2wfxret_brdg     & ~idle2wfx_open   & ~idle2pwrdn_grp1_grp2 &
                                                ~idle2pwrdn_grp2 & ~idle2pwrdn_grp1_grp3 & ~idle2pwrup_brdg & ~cmpx_deny_5;
  always_comb begin
    case( cmpx_fsm )
      CMPX_CPU_IDLE: begin
        next_cmpx_fsm   = idle2wfx_brdg        ? CMPX_CPU_FORWARD         :
                          idle2wfxret_brdg     ? CMPX_CPU_FORWARD         :
                          idle2wfx_open        ? CMPX_CPU_WFX_OPEN        :
                          idle2chi_off         ? CMPX_CPU_CHI_OFF         :
                          idle2warm_wfx        ? CMPX_CPU_FORWARD         :
                          idle2chi_open        ? CMPX_CPU_CHI_OPEN        :
                          idle2pwrdn_grp1_grp2 ? CMPX_CPU_PWRDN_GRP1_GRP2 :
                          idle2pwrdn_grp2      ? CMPX_CPU_PWRDN_GRP2      :
                          idle2pwrdn_grp1_grp3 ? CMPX_CPU_PWRDN_GRP1_GRP3 :
                          idle2pwrup_brdg      ? CMPX_CPU_PWRUP_BRDG      :
                          idle2complete        ? CMPX_CPU_COMPLETE        :
                                                 CMPX_CPU_IDLE            ;

        next_clk_qreq        = ( clk_qreq & ~idle2wfx_open & ~idle2pwrup_brdg );

        next_warm_clk_qreq    = ( warm_clk_qreq & ~idle2chi_open & ~idle2wfx_open & ~idle2pwrup_brdg );

        next_pwr_grp1_qreq   = ( idle2pwrdn_grp1_grp2 | idle2pwrdn_grp1_grp3 ) |
                               ( pwr_grp1_qreq & ~idle2wfx_open & ~idle2pwrup_brdg & ~idle2pwrdn_grp2 &
                                                 ~idle2wfx_brdg );

        next_pwr_grp2_qreq   = ( idle2pwrdn_grp1_grp2 | idle2pwrdn_grp2 | idle2pwrdn_grp1_grp3 ) |
                               ( pwr_grp2_qreq & ~idle2wfx_open & ~idle2pwrup_brdg & ~idle2wfx_brdg );

        next_pwr_grp3_qreq   = ( idle2pwrdn_grp1_grp3 ) |
                               ( pwr_grp3_qreq & ~idle2wfx_open & ~idle2pwrup_brdg & ~idle2pwrdn_grp1_grp2 &
                                                 ~idle2pwrdn_grp2 & ~idle2wfx_brdg );
        next_pwr_grp4_qreq   = ( idle2pwrdn_grp1_grp3 ) |
                               ( pwr_grp4_qreq & ~idle2wfx_open & ~idle2pwrup_brdg & ~idle2pwrdn_grp1_grp2 &
                                                 ~idle2pwrdn_grp2 & ~idle2wfx_brdg );
      end
      CMPX_CPU_PWRUP_BRDG: begin
        next_cmpx_fsm   = pwr_qrun_combined ? CMPX_CPU_PWRUP_SNPCON :
                                              CMPX_CPU_PWRUP_BRDG   ;

        next_clk_qreq        = 1'b0;
        next_warm_clk_qreq     = 1'b0;
        next_pwr_grp1_qreq   = 1'b0;
        next_pwr_grp2_qreq   = 1'b0;
        next_pwr_grp3_qreq   = 1'b0;
        next_pwr_grp4_qreq   = 1'b0;
      end
      CMPX_CPU_PWRUP_SNPCON: begin
        next_cmpx_fsm   = (sys_cpu_syscoack_sync & (next_flushfsm_state == CPU_FL_STABLE)) ? CMPX_CPU_COMPLETE :
                                                                                             CMPX_CPU_PWRUP_SNPCON;

        next_clk_qreq        = 1'b0;
        next_warm_clk_qreq     = 1'b0;
        next_pwr_grp1_qreq   = 1'b0;
        next_pwr_grp2_qreq   = 1'b0;
        next_pwr_grp3_qreq   = 1'b0;
        next_pwr_grp4_qreq   = 1'b0;
      end
      CMPX_CPU_PWRDN_GRP1_GRP2: begin
        next_cmpx_fsm   = pwr_qdenied_grp12  | (pwr_qstopped_grp12 & ~preq_off_vld) ? CMPX_CPU_QEXIT1         :
                          pwr_qstopped_grp12 & preq_off_vld                         ? CMPX_CPU_FORWARD        :
                                                                                      CMPX_CPU_PWRDN_GRP1_GRP2;

        next_clk_qreq        = 1'b0;
        next_warm_clk_qreq     = 1'b0;
        next_pwr_grp1_qreq   = pwr_grp1_qreq & ~(pwr_qdenied_grp12 | (pwr_qstopped_grp12 & ~preq_off_vld));
        next_pwr_grp2_qreq   = pwr_grp2_qreq & ~(pwr_qdenied_grp12 | (pwr_qstopped_grp12 & ~preq_off_vld));
        next_pwr_grp3_qreq   = 1'b0;
        next_pwr_grp4_qreq   = 1'b0;
      end
      CMPX_CPU_PWRDN_GRP2: begin
        next_cmpx_fsm   = pwr_grp2_qdenied  | (pwr_grp2_qstopped & ~preq_emu_vld) ? CMPX_CPU_QEXIT1    :
                          pwr_grp2_qstopped & preq_emu_vld                        ? CMPX_CPU_FORWARD   :
                                                                                    CMPX_CPU_PWRDN_GRP2;

        next_clk_qreq        = 1'b0;
        next_warm_clk_qreq     = 1'b0;
        next_pwr_grp1_qreq   = 1'b0;
        next_pwr_grp2_qreq   = pwr_grp2_qreq & ~(pwr_grp2_qdenied | (pwr_grp2_qstopped & ~preq_emu_vld));
        next_pwr_grp3_qreq   = 1'b0;
        next_pwr_grp4_qreq   = 1'b0;
      end
      CMPX_CPU_PWRDN_FLUSH: begin
        next_cmpx_fsm   = cpu_sharedflcore_paccept_int & tx_drain_ready ? CMPX_CPU_PWRDN_SNPDISC :
                                                                          CMPX_CPU_PWRDN_FLUSH   ;
        next_clk_qreq        = 1'b0;
        next_warm_clk_qreq     = 1'b0;
        next_pwr_grp1_qreq   = pwr_grp1_qreq;
        next_pwr_grp2_qreq   = pwr_grp2_qreq;
        next_pwr_grp3_qreq   = 1'b0;
        next_pwr_grp4_qreq   = 1'b0;
      end
      CMPX_CPU_PWRDN_SNPDISC: begin
        next_cmpx_fsm   = (~sys_cpu_syscoack_sync & chi_drained & atb_drained & run2off_q) ? CMPX_CPU_PWRDN_GRP3_GRP4:
                          (~sys_cpu_syscoack_sync & chi_drained               & run2emu_q) ? CMPX_CPU_PWRDN_GRP4:
                          (~sys_cpu_syscoack_sync & err_irq_active                       ) ? CMPX_CPU_COMPLETE:
                                                                                             CMPX_CPU_PWRDN_SNPDISC;
        next_clk_qreq        = 1'b0;
        next_warm_clk_qreq     = 1'b0;
        next_pwr_grp1_qreq   = pwr_grp1_qreq;
        next_pwr_grp2_qreq   = pwr_grp2_qreq;
        next_pwr_grp3_qreq   = (next_cmpx_fsm == CMPX_CPU_PWRDN_GRP3_GRP4);
        next_pwr_grp4_qreq   = ((next_cmpx_fsm == CMPX_CPU_PWRDN_GRP3_GRP4) | (next_cmpx_fsm == CMPX_CPU_PWRDN_GRP4));
      end
      CMPX_CPU_PWRDN_GRP3_GRP4: begin
        next_cmpx_fsm   = (pwr_qstopped_grp34 | pwr_qdenied_grp34) ? CMPX_CPU_COMPLETE  :
                                                                   CMPX_CPU_PWRDN_GRP3_GRP4;


        next_pwr_grp1_qreq   = pwr_grp1_qreq & ~(pwr_qdenied_grp34 | (pwr_qstopped_grp34 & ~(preq_emu_vld_final|preq_off_vld_final)));
        next_pwr_grp2_qreq   = pwr_grp2_qreq & ~(pwr_qdenied_grp34 | (pwr_qstopped_grp34 & ~(preq_emu_vld_final|preq_off_vld_final)));
        next_pwr_grp3_qreq   = pwr_grp3_qreq & ~(pwr_qdenied_grp34 | (pwr_qstopped_grp34 & ~(preq_emu_vld_final|preq_off_vld_final)));
        next_pwr_grp4_qreq   = pwr_grp4_qreq & ~(pwr_qdenied_grp34 | (pwr_qstopped_grp34 & ~(preq_emu_vld_final|preq_off_vld_final)));
        next_clk_qreq        = 1'b0;
        next_warm_clk_qreq     = 1'b0;
      end
      CMPX_CPU_PWRDN_GRP4: begin
        next_cmpx_fsm   = (pwr_grp4_qstopped | pwr_grp4_qdenied) ? CMPX_CPU_COMPLETE  :
                                                                   CMPX_CPU_PWRDN_GRP4;


        next_pwr_grp1_qreq   = 1'b0;
        next_pwr_grp2_qreq   = pwr_grp2_qreq & ~(pwr_grp4_qdenied | (pwr_grp4_qstopped & ~(preq_emu_vld_final|preq_off_vld_final)));
        next_pwr_grp3_qreq   = 1'b0;
        next_pwr_grp4_qreq   = pwr_grp4_qreq & ~(pwr_grp4_qdenied | (pwr_grp4_qstopped & ~(preq_emu_vld_final|preq_off_vld_final)));
        next_clk_qreq        = 1'b0;
        next_warm_clk_qreq     = 1'b0;
      end
      CMPX_CPU_PWRDN_GRP1_GRP3: begin
        next_cmpx_fsm   = pwr_qdenied_grp13  | (pwr_qstopped_grp13 & ~preq_off_vld_final) ? CMPX_CPU_QEXIT2     :
                          pwr_qstopped_grp13 & preq_off_vld_final                         ? CMPX_CPU_COMPLETE :
                                                                                            CMPX_CPU_PWRDN_GRP1_GRP3;
        next_clk_qreq        = 1'b0;
        next_warm_clk_qreq     = 1'b0;
        next_pwr_grp1_qreq   = pwr_grp1_qreq & ~(pwr_qdenied_grp13 | (pwr_qstopped_grp13 & ~preq_off_vld_final));
        next_pwr_grp2_qreq   = 1'b1;
        next_pwr_grp3_qreq   = 1'b0;
        next_pwr_grp3_qreq   = pwr_grp3_qreq & ~(pwr_qdenied_grp13 | (pwr_qstopped_grp13 & ~preq_off_vld_final));
        next_pwr_grp4_qreq   = 1'b1;
      end
      CMPX_CPU_CHI_OPEN: begin
        next_cmpx_fsm   = CMPX_CPU_COMPLETE;

        next_clk_qreq        = 1'b0;
        next_warm_clk_qreq     = 1'b0;
        next_pwr_grp1_qreq   = 1'b0;
        next_pwr_grp2_qreq   = 1'b0;
        next_pwr_grp3_qreq   = 1'b0;
        next_pwr_grp4_qreq   = 1'b0;
      end
      CMPX_CPU_CHI_OFF: begin
        next_cmpx_fsm   = (chi_linkactive_stop) ? CMPX_CPU_COMPLETE :
                                                  CMPX_CPU_CHI_OFF;
        next_clk_qreq        = 1'b0;
        next_warm_clk_qreq   = 1'b0;
        next_pwr_grp1_qreq   = 1'b0;
        next_pwr_grp2_qreq   = 1'b0;
        next_pwr_grp3_qreq   = 1'b0;
        next_pwr_grp4_qreq   = 1'b0;
      end
      CMPX_CPU_WFX_WARM_ENTRY: begin
        next_cmpx_fsm   = (warm_clk_qstopped | warm_clk_qdenied) ? CMPX_CPU_COMPLETE :
                                                                   CMPX_CPU_WFX_WARM_ENTRY;
        next_clk_qreq        = 1'b0;
        next_warm_clk_qreq   = ~warm_clk_qdenied;
        next_pwr_grp1_qreq   = 1'b0;
        next_pwr_grp2_qreq   = 1'b0;
        next_pwr_grp3_qreq   = 1'b0;
        next_pwr_grp4_qreq   = 1'b0;
      end
      CMPX_CPU_WFX_OPEN: begin
        next_cmpx_fsm   = (clk_qrun_combined & pwr_qrun_combined) ? CMPX_CPU_COMPLETE :
                                                           CMPX_CPU_WFX_OPEN;
        next_clk_qreq        = 1'b0;
        next_warm_clk_qreq   = 1'b0;
        next_pwr_grp1_qreq   = 1'b0;
        next_pwr_grp2_qreq   = 1'b0;
        next_pwr_grp3_qreq   = 1'b0;
        next_pwr_grp4_qreq   = 1'b0;
      end
      CMPX_CPU_WFX_BRDG: begin
        next_cmpx_fsm   = (clk_qdenied_combined | clk_qstopped_combined) ? CMPX_CPU_COMPLETE :
                                                         CMPX_CPU_WFX_BRDG;

        next_clk_qreq        = clk_qreq & ~(clk_qdenied_combined | (clk_qstopped_combined & ~preq_wfx_vld));
        next_warm_clk_qreq   = warm_clk_qreq & ~(clk_qdenied_combined | (clk_qstopped_combined & ~preq_wfx_vld));
        next_pwr_grp1_qreq   = 1'b0;
        next_pwr_grp2_qreq   = 1'b0;
        next_pwr_grp3_qreq   = 1'b0;
        next_pwr_grp4_qreq   = 1'b0;
      end
      CMPX_CPU_WFXRET_BRDG: begin
        next_cmpx_fsm   = (pwr_qdenied_combined  | pwr_qstopped_combined) ? CMPX_CPU_COMPLETE :
                                                                            CMPX_CPU_WFXRET_BRDG;


        next_clk_qreq        = 1'b0;
        next_warm_clk_qreq   = 1'b0;
        next_pwr_grp1_qreq   = pwr_grp1_qreq & ~(pwr_qdenied_combined | (pwr_qstopped_combined & ~preq_wfxret_vld));
        next_pwr_grp2_qreq   = pwr_grp2_qreq & ~(pwr_qdenied_combined | (pwr_qstopped_combined & ~preq_wfxret_vld));
        next_pwr_grp3_qreq   = pwr_grp3_qreq & ~(pwr_qdenied_combined | (pwr_qstopped_combined & ~preq_wfxret_vld));
        next_pwr_grp4_qreq   = pwr_grp4_qreq & ~(pwr_qdenied_combined | (pwr_qstopped_combined & ~preq_wfxret_vld));
      end
      CMPX_CPU_QEXIT1: begin
        next_cmpx_fsm   = (clk_qrun_combined & pwr_qrun_combined) ? CMPX_CPU_IDLE  :
                                                                    CMPX_CPU_QEXIT1;

        next_clk_qreq        = 1'b0;
        next_warm_clk_qreq   = 1'b0;
        next_pwr_grp1_qreq   = 1'b0;
        next_pwr_grp2_qreq   = 1'b0;
        next_pwr_grp3_qreq   = 1'b0;
        next_pwr_grp4_qreq   = 1'b0;
      end
      CMPX_CPU_QEXIT4: begin
        next_cmpx_fsm   = (clk_qrun & pwr_qrun_combined) ? CMPX_CPU_IDLE  :
                                                           CMPX_CPU_QEXIT4;

        next_clk_qreq        = 1'b0;
        next_warm_clk_qreq   = 1'b1;
        next_pwr_grp1_qreq   = 1'b0;
        next_pwr_grp2_qreq   = 1'b0;
        next_pwr_grp3_qreq   = 1'b0;
        next_pwr_grp4_qreq   = 1'b0;
      end
      CMPX_CPU_QEXIT2: begin
        next_cmpx_fsm   = pwr_grp1_qrun & pwr_grp3_qrun ? CMPX_CPU_IDLE  :
                                                          CMPX_CPU_QEXIT2;
        next_clk_qreq        = 1'b0;
        next_warm_clk_qreq   = 1'b0;
        next_pwr_grp1_qreq   = 1'b0;
        next_pwr_grp2_qreq   = 1'b1;
        next_pwr_grp3_qreq   = 1'b0;
        next_pwr_grp4_qreq   = 1'b1;
      end
      CMPX_CPU_QEXIT3: begin
        next_cmpx_fsm   = (clk_qrun_combined & pwr_qrun_combined) ? CMPX_CPU_QEXIT3_SNPCON  :
                                                           CMPX_CPU_QEXIT3;

        next_clk_qreq        = 1'b0;
        next_warm_clk_qreq   = 1'b0;
        next_pwr_grp1_qreq   = 1'b0;
        next_pwr_grp2_qreq   = 1'b0;
        next_pwr_grp3_qreq   = 1'b0;
        next_pwr_grp4_qreq   = 1'b0;
      end
      CMPX_CPU_QEXIT3_SNPCON: begin
        next_cmpx_fsm   = (sys_cpu_syscoack_sync & (next_flushfsm_state == CPU_FL_STABLE)) ? CMPX_CPU_IDLE         :
                                                                                             CMPX_CPU_QEXIT3_SNPCON;

        next_clk_qreq        = 1'b0;
        next_warm_clk_qreq   = 1'b0;
        next_pwr_grp1_qreq   = 1'b0;
        next_pwr_grp2_qreq   = 1'b0;
        next_pwr_grp3_qreq   = 1'b0;
        next_pwr_grp4_qreq   = 1'b0;
      end
      CMPX_CPU_FORWARD: begin
        next_cmpx_fsm   =
          cmpx_pch_idlepdeny  & (run2emu_q |
                                 run2off_q)                ? CMPX_CPU_QEXIT1   :
          cmpx_pch_idlepdeny  & (run2wfx_q         |
                                 run2wfxret_q      |
                                 warm_wfx2wfx_q    |
                                 warm_wfx2wfxret_q |
                                 run2warm_wfx_q)           ? CMPX_CPU_IDLE     :
          cmpx_pch_fwdpaccept & (run2emu_q |
                                 run2off_q)                ? CMPX_CPU_PWRDN_FLUSH :
          cmpx_pch_fwdpaccept_intfidle & run2wfx_q         ? CMPX_CPU_WFX_BRDG    :
          cmpx_pch_fwdpaccept_intfidle & run2wfxret_q      ? CMPX_CPU_WFXRET_BRDG :
          cmpx_pch_fwdpaccept_intfidle & run2warm_wfx_q    ? CMPX_CPU_WFX_WARM_ENTRY :
          cmpx_pch_fwdpaccept_intfidle & warm_wfx2wfx_q    ? CMPX_CPU_WFX_BRDG    :
          cmpx_pch_fwdpaccept_intfidle & warm_wfx2wfxret_q ? CMPX_CPU_WFXRET_BRDG :
                                                             CMPX_CPU_FORWARD;
        next_clk_qreq        = (cmpx_pch_fwdpaccept & run2wfx_q);
        next_warm_clk_qreq   = (cmpx_pch_fwdpaccept & (run2wfx_q | warm_wfx2wfx_q)) | warm_clk_qreq;
        next_pwr_grp1_qreq   = (cmpx_pch_fwdpaccept_intfidle &(run2wfxret_q|warm_wfx2wfxret_q)) | pwr_grp1_qreq;
        next_pwr_grp2_qreq   = (cmpx_pch_fwdpaccept_intfidle &(run2wfxret_q|warm_wfx2wfxret_q)) | pwr_grp2_qreq;
        next_pwr_grp3_qreq   = (cmpx_pch_fwdpaccept_intfidle &(run2wfxret_q|warm_wfx2wfxret_q));
        next_pwr_grp4_qreq   = (cmpx_pch_fwdpaccept_intfidle &(run2wfxret_q|warm_wfx2wfxret_q));
      end
      CMPX_CPU_COMPLETE: begin
        next_cmpx_fsm   = cmpx_pch_idlepdeny & (run2wfx_q|run2wfxret_q)          ? CMPX_CPU_QEXIT1 :
                          cmpx_pch_idlepdeny & (warm_wfx2wfx_q|warm_wfx2wfxret_q)? CMPX_CPU_QEXIT4 :
                          cmpx_pch_idlepdeny &  emu2off_q                        ? CMPX_CPU_QEXIT2 :
                          cmpx_pch_idlepdeny & (run2emu_q|run2off_q|run2nochi_q|run2warm_wfx_q) ? CMPX_CPU_QEXIT3 : 
                          cmpx_pch_idlepdeny|cmpx_pch_idlepaccept                ? CMPX_CPU_IDLE   :
                                                                                   CMPX_CPU_COMPLETE;
        next_clk_qreq        = clk_qreq      & ~(cmpx_pch_idlepdeny & (run2emu_q|run2off_q|run2wfx_q|run2wfxret_q|run2nochi_q|warm_wfx2wfx_q|warm_wfx2wfxret_q));
        next_warm_clk_qreq   = warm_clk_qreq & ~(cmpx_pch_idlepdeny & (run2emu_q|run2off_q|run2wfx_q|run2wfxret_q|run2nochi_q));
        next_pwr_grp1_qreq   = pwr_grp1_qreq & ~(cmpx_pch_idlepdeny & (run2emu_q|run2off_q|run2wfx_q|run2wfxret_q|run2nochi_q|warm_wfx2wfx_q|warm_wfx2wfxret_q));
        next_pwr_grp2_qreq   = pwr_grp2_qreq & ~(cmpx_pch_idlepdeny & (run2emu_q|run2off_q|run2wfx_q|run2wfxret_q|run2nochi_q|warm_wfx2wfx_q|warm_wfx2wfxret_q));
        next_pwr_grp3_qreq   = pwr_grp3_qreq & ~(cmpx_pch_idlepdeny & (run2emu_q|run2off_q|run2wfx_q|run2wfxret_q|run2nochi_q|warm_wfx2wfx_q|warm_wfx2wfxret_q));
        next_pwr_grp4_qreq   = pwr_grp4_qreq & ~(cmpx_pch_idlepdeny & (run2emu_q|run2off_q|run2wfx_q|run2wfxret_q|run2nochi_q|warm_wfx2wfx_q|warm_wfx2wfxret_q));
      end
      default: begin
        next_cmpx_fsm        = cmpx_cpu_fsm_t'('x);
        next_clk_qreq        = 1'bx;
        next_warm_clk_qreq   = 1'bx;
        next_pwr_grp1_qreq   = 1'bx;
        next_pwr_grp2_qreq   = 1'bx;
        next_pwr_grp3_qreq   = 1'bx;
        next_pwr_grp4_qreq   = 1'bx;
      end

    endcase
  end

  assign idle_linkdeactivation_req = ((cmpx_fsm == CMPX_CPU_CHI_OFF) |
                                      (run2nochi_q) |
                                      (cur_cmpx_pstate == CMPX_CPU_RUN_NOCHI)) &
                                        ~((cmpx_fsm == CMPX_CPU_CHI_OPEN) |
                                          (cmpx_fsm == CMPX_CPU_QEXIT3));

  assign idlepreq  [NUM_CMPXCORES-1:0] = ( {NUM_CMPXCORES{(cmpx_fsm == CMPX_CPU_FORWARD)}}     | {NUM_CMPXCORES{(cmpx_fsm == CMPX_CPU_COMPLETE)}}      |
                                           {NUM_CMPXCORES{(cmpx_fsm == CMPX_CPU_PWRDN_FLUSH)}} | {NUM_CMPXCORES{(cmpx_fsm == CMPX_CPU_PWRDN_SNPDISC)}} |
                                           {NUM_CMPXCORES{(cmpx_fsm == CMPX_CPU_PWRDN_GRP4)}} |
                                           {NUM_CMPXCORES{(cmpx_fsm == CMPX_CPU_PWRDN_GRP3_GRP4)}}  | {NUM_CMPXCORES{(cmpx_fsm == CMPX_CPU_WFX_BRDG)}}      |
                                           {NUM_CMPXCORES{(cmpx_fsm == CMPX_CPU_WFXRET_BRDG)}} ) & idlepreq_mux[NUM_CMPXCORES-1:0];
  assign idlepstate[NUM_CMPXCORES-1:0] = cdc_idlepstate_q[NUM_CMPXCORES-1:0];


  assign cmpx_accept_1 = (cmpx_fsm == CMPX_CPU_COMPLETE) & (|idlepaccept[NUM_CMPXCORES-1:0]);

  assign set_cmpx_paccept [NUM_CMPXCORES-1:0] = {NUM_CMPXCORES{cmpx_pch_req}} & preq_1hot_q[NUM_CMPXCORES-1:0] &
                                                {NUM_CMPXCORES{cmpx_accept_1}};
  assign next_cmpx_paccept[NUM_CMPXCORES-1:0] = {NUM_CMPXCORES{cmpx_preq}} &
                                                (cmpx_paccept_q[NUM_CMPXCORES-1:0] | set_cmpx_paccept[NUM_CMPXCORES-1:0]);

  assign cmpx_deny_1 = (|idlepdeny[NUM_CMPXCORES-1:0]) & (next_cmpx_fsm_dbgr == CMPX_CPU_IDLE) &
                       ((cmpx_fsm == CMPX_CPU_FORWARD) | (cmpx_fsm == CMPX_CPU_COMPLETE));

  assign cmpx_deny_2 = (cmpx_fsm == CMPX_CPU_QEXIT1) & clk_qrun_combined & pwr_qrun_combined;

  assign cmpx_deny_3 = (cmpx_fsm == CMPX_CPU_QEXIT2) & pwr_grp1_qrun & pwr_grp3_qrun;

  assign cmpx_deny_4 = (cmpx_fsm == CMPX_CPU_QEXIT3_SNPCON) & sys_cpu_syscoack_sync & (next_flushfsm_state == CPU_FL_STABLE);

  assign cmpx_deny_5 = (cmpx_fsm == CMPX_CPU_IDLE) & ((run2wfx    & (~wfxreq_vld | ~brdg_wfx_cg_ready )) |
                                                      (run2wfxret & (~wfxreq_vld | ~brdg_wfx_ret_ready)) |
                                                      (run2off    & (~wfireq_vld | ~brdg_off_ready    )) |
                                                      (run2emu    & (~wfireq_vld | ~brdg_emu_ready    )) |
                                                      (emu2off    & (~wfireq_vld | ~brdg_off_ready_final )));

  assign set_cmpx_pdeny [NUM_CMPXCORES-1:0]   = {NUM_CMPXCORES{cmpx_pch_req}} & preq_1hot_q[NUM_CMPXCORES-1:0] &
                                                ( {NUM_CMPXCORES{cmpx_deny_1}} | {NUM_CMPXCORES{cmpx_deny_2}} |
                                                  {NUM_CMPXCORES{cmpx_deny_3}} | {NUM_CMPXCORES{cmpx_deny_4}} |
                                                  {NUM_CMPXCORES{cmpx_deny_5}} );
  assign next_cmpx_pdeny[NUM_CMPXCORES-1:0]   = {NUM_CMPXCORES{cmpx_preq}} &
                                                (cmpx_pdeny_q[NUM_CMPXCORES-1:0] | set_cmpx_pdeny[NUM_CMPXCORES-1:0]);

  assign set_idle_forcepdeny =
    ((cmpx_fsm == CMPX_CPU_PWRDN_GRP4) &
     (pwr_grp4_qdenied | (pwr_grp4_qstopped & ~(preq_emu_vld_final)))) |
    ((cmpx_fsm == CMPX_CPU_WFX_WARM_ENTRY) &
     (warm_clk_qdenied)) |
    ((cmpx_fsm == CMPX_CPU_PWRDN_GRP3_GRP4) &
     (pwr_qdenied_grp34 | (pwr_qstopped_grp34 & ~(preq_off_vld_final)))) |
    ((cmpx_fsm == CMPX_CPU_WFXRET_BRDG) &
     (pwr_qdenied_combined | (pwr_qstopped_combined & ~preq_wfxret_vld))) |
    ((cmpx_fsm == CMPX_CPU_WFX_BRDG) &
     (clk_qdenied_combined | (clk_qstopped_combined & ~preq_wfx_vld)));

  assign clear_idle_forcepdeny  = (cmpx_fsm == CMPX_CPU_QEXIT1) | (cmpx_fsm == CMPX_CPU_QEXIT3);
  assign next_idle_forcepdeny   = (idle_forcepdeny_q | set_idle_forcepdeny) & ~clear_idle_forcepdeny;

  assign atb_sys_powerdown_done = ~(atb_sys_powerdown_qreqn_o ^ atb_sys_powerdown_qacceptn_i);

  assign idle_complete          = (cmpx_fsm == CMPX_CPU_COMPLETE);
  assign idle_deny              = idle_forcepdeny_q;

  assign cpu_sys_idle_paccept_o[NUM_CMPXCORES-1:0] = cmpx_paccept_q[NUM_CMPXCORES-1:0];
  assign cpu_sys_idle_pdeny_o  [NUM_CMPXCORES-1:0] = cmpx_pdeny_q  [NUM_CMPXCORES-1:0];

  assign next_run2off         = (cmpx_fsm == CMPX_CPU_IDLE) ? run2off         : run2off_q;
  assign next_run2emu         = (cmpx_fsm == CMPX_CPU_IDLE) ? run2emu         : run2emu_q;
  assign next_run2wfx         = (cmpx_fsm == CMPX_CPU_IDLE) ? run2wfx         : run2wfx_q;
  assign next_run2wfxret      = (cmpx_fsm == CMPX_CPU_IDLE) ? run2wfxret      : run2wfxret_q;
  assign next_warm_wfx2wfx    = (cmpx_fsm == CMPX_CPU_IDLE) ? warm_wfx2wfx    : warm_wfx2wfx_q;
  assign next_warm_wfx2wfxret = (cmpx_fsm == CMPX_CPU_IDLE) ? warm_wfx2wfxret : warm_wfx2wfxret_q;
  assign next_emu2off         = (cmpx_fsm == CMPX_CPU_IDLE) ? emu2off         : emu2off_q;
  assign next_run2nochi       = (cmpx_fsm == CMPX_CPU_IDLE) ? run2nochi       : run2nochi_q;
  assign next_run2warm_wfx    = (cmpx_fsm == CMPX_CPU_IDLE) ? run2warm_wfx    : run2warm_wfx_q;
  assign next_cmpx_fsm_dbgr   = dbgrecov_mode               ? CMPX_CPU_IDLE   : next_cmpx_fsm;

  always_ff @(posedge clk or negedge poreset_n) begin
    if (~poreset_n) begin
      cmpx_fsm         <= CMPX_CPU_IDLE;
      run2off_q        <= 1'b0;
      run2emu_q        <= 1'b0;
      run2wfx_q        <= 1'b0;
      run2wfxret_q     <= 1'b0;
      warm_wfx2wfx_q   <= 1'b0;
      warm_wfx2wfxret_q<= 1'b0;
      emu2off_q        <= 1'b0;
      run2nochi_q      <= 1'b0;
      run2warm_wfx_q   <= 1'b0;
    end
    else if (cmpx_pch_active) begin
      cmpx_fsm         <= next_cmpx_fsm_dbgr;
      run2off_q        <= next_run2off;
      run2emu_q        <= next_run2emu;
      run2wfx_q        <= next_run2wfx;
      run2wfxret_q     <= next_run2wfxret;
      warm_wfx2wfx_q   <= next_warm_wfx2wfx;
      warm_wfx2wfxret_q<= next_warm_wfx2wfxret;
      emu2off_q        <= next_emu2off;
      run2nochi_q      <= next_run2nochi;
      run2warm_wfx_q   <= next_run2warm_wfx;
    end
  end


  always_ff @(posedge clk or negedge poreset_n) begin
    if (~poreset_n) begin
      cmpx_paccept_q[NUM_CMPXCORES-1:0]   <= {NUM_CMPXCORES{1'b0}};
      cmpx_pdeny_q  [NUM_CMPXCORES-1:0]   <= {NUM_CMPXCORES{1'b0}};
    end else if(cmpx_pch_active) begin
      cmpx_paccept_q[NUM_CMPXCORES-1:0]   <= next_cmpx_paccept[NUM_CMPXCORES-1:0];
      cmpx_pdeny_q  [NUM_CMPXCORES-1:0]   <= next_cmpx_pdeny  [NUM_CMPXCORES-1:0];
    end
  end

  assign clk_qreq_dbgr          = next_clk_qreq      & ~dbgrecov_mode & ~dbgrecov_entry;
  assign warm_clk_qreq_dbgr     = next_warm_clk_qreq & ~dbgrecov_mode;
  assign pwr_grp1_qreq_dbgr     = next_pwr_grp1_qreq & ~dbgrecov_mode & ~dbgrecov_entry;
  assign pwr_grp2_qreq_dbgr     = next_pwr_grp2_qreq |  dbgrecov_mode;
  assign pwr_grp3_qreq_dbgr     = next_pwr_grp3_qreq |  dbgrecov_mode;
  assign pwr_grp4_qreq_dbgr     = next_pwr_grp4_qreq |  dbgrecov_mode;

  always_ff @(posedge clk or negedge poreset_n) begin
    if (~poreset_n) begin
      clk_qreq          <= 1'b0;
      warm_clk_qreq     <= 1'b0;
      pwr_grp1_qreq     <= 1'b1;
      pwr_grp2_qreq     <= 1'b1;
      pwr_grp3_qreq     <= 1'b1;
      pwr_grp4_qreq     <= 1'b1;
      idle_forcepdeny_q <= 1'b0;
    end else if(cmpx_pch_active) begin
      clk_qreq          <= clk_qreq_dbgr;
      warm_clk_qreq     <= warm_clk_qreq_dbgr;
      pwr_grp1_qreq     <= pwr_grp1_qreq_dbgr;
      pwr_grp2_qreq     <= pwr_grp2_qreq_dbgr;
      pwr_grp3_qreq     <= pwr_grp3_qreq_dbgr;
      pwr_grp4_qreq     <= pwr_grp4_qreq_dbgr;
      idle_forcepdeny_q <= next_idle_forcepdeny;
    end
  end

  for( genvar core=0; core<NUM_CMPXCORES; core++ ) begin:g_cmpx_synch
    perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_sys_cpu_idle_reset_req_sync
    (
      .clk     (clk),
      .reset_n (poreset_n),
      .din_i   (sys_cpu_idle_reset_req_i[core]),
      .dout_o  (sys_cpu_idle_reset_req_sync[core])
    );
  end

  assign dbgrecov_mode  = (dbgrecov_fsm == DBGRECOV_CMPX); 
  assign dbgrecov_entry = (dbgrecov_fsm == DBGRECOV_CORE); 

  assign dbgrecov_clken = |{sys_cpu_idle_reset_req_sync[NUM_CMPXCORES-1:0], (dbgrecov_fsm != IDLE)};

  assign idle_reset_req_masked    [NUM_CMPXCORES-1:0] = sys_cpu_idle_reset_req_sync[NUM_CMPXCORES-1:0]                        |
                                                        (idle_pstate_off[NUM_CMPXCORES-1:0] & ~idlepreq_q[NUM_CMPXCORES-1:0]) |
                                                        (idle_pstate_emu[NUM_CMPXCORES-1:0] & ~idlepreq_q[NUM_CMPXCORES-1:0]);

  if( NUM_CMPXCORES > 1 ) begin:g_dbgrecov_multi
    always_comb begin
      case( dbgrecov_fsm )
        IDLE: begin
          next_dbgrecov_fsm =  (|sys_cpu_idle_reset_req_sync[NUM_CMPXCORES-1:0])   ? DBGRECOV_CORE
                                                                                   : IDLE;
        end
        DBGRECOV_CORE: begin
          next_dbgrecov_fsm =  (&idle_reset_req_masked[NUM_CMPXCORES-1:0])         ? DBGRECOV_CMPX:
                               (~(|sys_cpu_idle_reset_req_sync[NUM_CMPXCORES-1:0]) ? IDLE
                                                                                   : DBGRECOV_CORE);
        end
        DBGRECOV_CMPX: begin
          next_dbgrecov_fsm = ~(&idle_reset_req_masked[NUM_CMPXCORES-1:0])         ? DBGRECOV_CORE
                                                                                   : DBGRECOV_CMPX;
        end
        default: begin
          next_dbgrecov_fsm = dbgrecov_fsm_t'('x);
        end
      endcase
    end 
  end else begin:g_dbgrecov_single
    assign next_dbgrecov_fsm      = sys_cpu_idle_reset_req_sync[0] ? DBGRECOV_CMPX : IDLE;
  end 

  always_ff @(posedge clk or negedge poreset_n) begin
    if (~poreset_n)
      dbgrecov_fsm  <= IDLE;
    else if(dbgrecov_clken)
      dbgrecov_fsm  <= next_dbgrecov_fsm;
  end


  assign clk_qreqn      = ~clk_qreq;
  assign warm_clk_qreqn = ~warm_clk_qreq;
  assign pwr_grp1_qreqn = ~pwr_grp1_qreq;
  assign pwr_grp2_qreqn = ~pwr_grp2_qreq;
  assign pwr_grp3_qreqn = ~pwr_grp3_qreq;
  assign pwr_grp4_qreqn = ~pwr_grp4_qreq;

  if( NUM_CHI == 2 ) begin:g_chi2

    perseus_cb_qch_aggregator #(
      .CB_NUM_QCH       (4),
      .STOPPED_IN_RESET (0)
    ) u_clk_qch_aggr (
      .clk               (clk                 ),
      .nreset            (poreset_n           ),

      .disable_lpiqpc    (disable_assertion       ),
      .disable_lpiqpc_mod(disable_assertion_mod   ),
      .dbgrecov_mode     (dbgrecov_mode           ),
      .dbgrecov_entry    (dbgrecov_entry          ),
      .dbgrecov_reset_dev(4'b0000                 ),

      .dev_qacceptn      ({timestamp_clk_qacceptn_i, event_clk_qacceptn_i, atb_clk_qacceptn_i, axistream_clk_qacceptn_i}),
      .dev_qdeny         ({1'b0                    , event_clk_qdeny_i,    atb_clk_qdeny_i,    axistream_clk_qdeny_i   }),
      .dev_qactive       ({1'b0                    , event_clk_qactive_i,  atb_clk_qactive_i,  axistream_clk_qactive_i }),
      .dev_qreqn         ({timestamp_clk_qreqn_o   , event_clk_qreqn_o,    atb_clk_qreqn_o,    axistream_clk_qreqn_o   }),

      .ctl_qreqn         (clk_qreqn               ),
      .ctl_qacceptn      (clk_qacceptn            ),
      .ctl_qdeny         (clk_qdeny               ),
      .ctl_qactive       (clk_qactive             ),
      .aggr_active       (            )
    );

    perseus_cb_qch_aggregator #(
      .CB_NUM_QCH       (2),
      .STOPPED_IN_RESET (0)
    ) u_warm_clk_qch_aggr (
      .clk               (clk                 ),
      .nreset            (poreset_n           ),

      .disable_lpiqpc    (disable_assertion       ),
      .disable_lpiqpc_mod(disable_assertion_mod   ),
      .dbgrecov_mode     (dbgrecov_mode           ),
      .dbgrecov_entry    (dbgrecov_entry          ),
      .dbgrecov_reset_dev(2'b00                   ),

      .dev_qacceptn      ({chi_clk_qacceptnm0_i, chi_clk_qacceptnm1_i}),
      .dev_qdeny         ({chi_clk_qdenym0_i   , chi_clk_qdenym1_i   }),
      .dev_qactive       ({chi_clk_qactivem0_i , chi_clk_qactivem1_i }),
      .dev_qreqn         ({chi_clk_qreqnm0_o   , chi_clk_qreqnm1_o   }),

      .ctl_qreqn         (warm_clk_qreqn               ),
      .ctl_qacceptn      (warm_clk_qacceptn            ),
      .ctl_qdeny         (warm_clk_qdeny               ),
      .ctl_qactive       (warm_clk_qactive             ),
      .aggr_active       (            )
    );

    perseus_cb_qch_aggregator #(
          .CB_NUM_QCH       (2),
          .STOPPED_IN_RESET (1)
    ) u_pwr_grp3_qch_aggr (
        .clk    ( clk    ) ,
        .nreset ( poreset_n ) ,

        .disable_lpiqpc    (disable_assertion      ),
        .disable_lpiqpc_mod(disable_assertion_mod  ),
        .dbgrecov_mode     (dbgrecov_mode          ),
        .dbgrecov_entry    (1'b0                   ),
        .dbgrecov_reset_dev(2'b00                  ),

        .dev_qacceptn      ({atb_cpu_powerdown_qacceptn_i, atb_sys_powerdown_qacceptn_i}),
        .dev_qdeny         ({atb_cpu_powerdown_qdeny_i,    atb_sys_powerdown_qdeny_i   }),
        .dev_qactive       ({atb_cpu_powerdown_qactive_i,  atb_sys_powerdown_qactive_i }),
        .dev_qreqn         ({atb_cpu_powerdown_qreqn_o,    atb_sys_powerdown_qreqn_o   }),

        .ctl_qreqn         (pwr_grp3_qreqn               ),
        .ctl_qacceptn      (pwr_grp3_qacceptn            ),
        .ctl_qdeny         (pwr_grp3_qdeny               ),
        .ctl_qactive       (pwr_grp3_qactive             ),
        .aggr_active       (pwr_grp3_aggr_active         )
    );

    perseus_cb_qch_aggregator #(
          .CB_NUM_QCH       (4),
          .STOPPED_IN_RESET (1)
    ) u_pwr_grp4_qch_aggr (
        .clk    ( clk    ) ,
        .nreset ( poreset_n ) ,

        .disable_lpiqpc    (disable_assertion      ),
        .disable_lpiqpc_mod(disable_assertion_mod  ),
        .dbgrecov_mode     (dbgrecov_mode          ),
        .dbgrecov_entry    (1'b0                   ),
        .dbgrecov_reset_dev(4'b1111                ),

        .dev_qacceptn      ({chi_cpu_powerdown_qacceptnm0_i, chi_sys_powerdown_qacceptnm0_i, chi_cpu_powerdown_qacceptnm1_i, chi_sys_powerdown_qacceptnm1_i}),
        .dev_qdeny         ({chi_cpu_powerdown_qdenym0_i,    chi_sys_powerdown_qdenym0_i   , chi_cpu_powerdown_qdenym1_i,    chi_sys_powerdown_qdenym1_i   }),
        .dev_qactive       ({chi_cpu_powerdown_qactivem0_i,  chi_sys_powerdown_qactivem0_i , chi_cpu_powerdown_qactivem1_i,  chi_sys_powerdown_qactivem1_i }),
        .dev_qreqn         ({chi_cpu_powerdown_qreqnm0_o,    chi_sys_powerdown_qreqnm0_o   , chi_cpu_powerdown_qreqnm1_o,    chi_sys_powerdown_qreqnm1_o   }),

        .ctl_qreqn         (pwr_grp4_qreqn               ),
        .ctl_qacceptn      (pwr_grp4_qacceptn            ),
        .ctl_qdeny         (pwr_grp4_qdeny               ),
        .ctl_qactive       (pwr_grp4_qactive             ),
        .aggr_active       (pwr_grp4_aggr_active         )
    );

  end else begin:g_chi1

    perseus_cb_qch_aggregator #(
      .CB_NUM_QCH       (4),
      .STOPPED_IN_RESET (0)
    ) u_clk_qch_aggr (
      .clk               (clk                 ),
      .nreset            (poreset_n           ),

      .disable_lpiqpc    (disable_assertion     ),
      .disable_lpiqpc_mod(disable_assertion_mod ),
      .dbgrecov_mode     (dbgrecov_mode         ),
      .dbgrecov_entry    (dbgrecov_entry        ),
      .dbgrecov_reset_dev(4'b0000               ),

      .dev_qacceptn      ({timestamp_clk_qacceptn_i, event_clk_qacceptn_i, atb_clk_qacceptn_i, axistream_clk_qacceptn_i}),
      .dev_qdeny         ({1'b0                    , event_clk_qdeny_i,    atb_clk_qdeny_i,    axistream_clk_qdeny_i   }),
      .dev_qactive       ({1'b0                    , event_clk_qactive_i,  atb_clk_qactive_i,  axistream_clk_qactive_i }),
      .dev_qreqn         ({timestamp_clk_qreqn_o   , event_clk_qreqn_o,    atb_clk_qreqn_o,    axistream_clk_qreqn_o   }),

      .ctl_qreqn         (clk_qreqn               ),
      .ctl_qacceptn      (clk_qacceptn            ),
      .ctl_qdeny         (clk_qdeny               ),
      .ctl_qactive       (clk_qactive             ),
      .aggr_active       (            )
    );

    perseus_cb_qch_aggregator #(
      .CB_NUM_QCH       (1),
      .STOPPED_IN_RESET (0)
    ) u_warm_clk_qch_aggr (
      .clk               (clk                  ),
      .nreset            (poreset_n            ),

      .disable_lpiqpc    (disable_assertion    ),
      .disable_lpiqpc_mod(disable_assertion_mod),
      .dbgrecov_mode     (dbgrecov_mode        ),
      .dbgrecov_entry    (dbgrecov_entry       ),
      .dbgrecov_reset_dev(1'b0                 ),

      .dev_qacceptn      (chi_clk_qacceptnm0_i ),
      .dev_qdeny         (chi_clk_qdenym0_i    ),
      .dev_qactive       (chi_clk_qactivem0_i  ),
      .dev_qreqn         (chi_clk_qreqnm0_o    ),

      .ctl_qreqn         (warm_clk_qreqn       ),
      .ctl_qacceptn      (warm_clk_qacceptn    ),
      .ctl_qdeny         (warm_clk_qdeny       ),
      .ctl_qactive       (warm_clk_qactive     ),
      .aggr_active       (         )
    );

    perseus_cb_qch_aggregator #(
          .CB_NUM_QCH       (2),
          .STOPPED_IN_RESET (1)
    ) u_pwr_grp3_qch_aggr (
        .clk    ( clk    ) ,
        .nreset ( poreset_n ) ,

        .disable_lpiqpc    (disable_assertion      ),
        .disable_lpiqpc_mod(disable_assertion_mod  ),
        .dbgrecov_mode     (dbgrecov_mode          ),
        .dbgrecov_entry    (1'b0                   ),
        .dbgrecov_reset_dev(2'b00                  ),

        .dev_qacceptn      ({atb_cpu_powerdown_qacceptn_i, atb_sys_powerdown_qacceptn_i}),
        .dev_qdeny         ({atb_cpu_powerdown_qdeny_i,    atb_sys_powerdown_qdeny_i   }),
        .dev_qactive       ({atb_cpu_powerdown_qactive_i,  atb_sys_powerdown_qactive_i }),
        .dev_qreqn         ({atb_cpu_powerdown_qreqn_o,    atb_sys_powerdown_qreqn_o   }),

        .ctl_qreqn         (pwr_grp3_qreqn               ),
        .ctl_qacceptn      (pwr_grp3_qacceptn            ),
        .ctl_qdeny         (pwr_grp3_qdeny               ),
        .ctl_qactive       (pwr_grp3_qactive             ),
        .aggr_active       (pwr_grp3_aggr_active         )
    );

    perseus_cb_qch_aggregator #(
          .CB_NUM_QCH       (2),
          .STOPPED_IN_RESET (1)
    ) u_pwr_grp4_qch_aggr (
        .clk    ( clk    ) ,
        .nreset ( poreset_n ) ,

        .disable_lpiqpc    (disable_assertion      ),
        .disable_lpiqpc_mod(disable_assertion_mod  ),
        .dbgrecov_mode     (dbgrecov_mode          ),
        .dbgrecov_entry    (1'b0                   ),
        .dbgrecov_reset_dev(2'b11                  ),

        .dev_qacceptn      ({chi_cpu_powerdown_qacceptnm0_i, chi_sys_powerdown_qacceptnm0_i}),
        .dev_qdeny         ({chi_cpu_powerdown_qdenym0_i,    chi_sys_powerdown_qdenym0_i   }),
        .dev_qactive       ({chi_cpu_powerdown_qactivem0_i,  chi_sys_powerdown_qactivem0_i }),
        .dev_qreqn         ({chi_cpu_powerdown_qreqnm0_o,    chi_sys_powerdown_qreqnm0_o   }),

        .ctl_qreqn         (pwr_grp4_qreqn               ),
        .ctl_qacceptn      (pwr_grp4_qacceptn            ),
        .ctl_qdeny         (pwr_grp4_qdeny               ),
        .ctl_qactive       (pwr_grp4_qactive             ),
        .aggr_active       (pwr_grp4_aggr_active         )
    );

    assign chi_sys_powerdown_qreqnm1_o = 1'b0;
    assign chi_cpu_powerdown_qreqnm1_o = 1'b0;
    assign chi_clk_qreqnm1_o = 1'b0;
  end

  perseus_cb_qch_aggregator #(
    .CB_NUM_QCH       (2),
    .STOPPED_IN_RESET (1)
  ) u_pwr_grp1_qch_aggr (
    .clk               (clk                    ),
    .nreset            (poreset_n              ),

    .disable_lpiqpc    (disable_assertion      ),
    .disable_lpiqpc_mod(disable_assertion_mod  ),
    .dbgrecov_mode     (1'b0), 
    .dbgrecov_entry    (dbgrecov_entry         ),
    .dbgrecov_reset_dev(2'b00),

    .dev_qacceptn      ({axistream_cpu_powerdown_qacceptn_i,  axistream_sys_powerdown_qacceptn_i }),
    .dev_qdeny         ({axistream_cpu_powerdown_qdeny_i,     axistream_sys_powerdown_qdeny_i    }),
    .dev_qactive       ({axistream_cpu_powerdown_qactive_i,   axistream_sys_powerdown_qactive_i  }),
    .dev_qreqn         ({axistream_cpu_powerdown_qreqn_o,     axistream_sys_powerdown_qreqn_o    }),
    .ctl_qreqn         (pwr_grp1_qreqn               ),
    .ctl_qacceptn      (pwr_grp1_qacceptn            ),
    .ctl_qdeny         (pwr_grp1_qdeny               ),
    .ctl_qactive       (pwr_grp1_qactive             ),
    .aggr_active       (pwr_grp1_aggr_active         )
  );

  perseus_cb_qch_aggregator #(
    .CB_NUM_QCH       (2),
    .STOPPED_IN_RESET (1)
  ) u_pwr_grp2_qch_aggr (
    .clk    ( clk       ) ,
    .nreset ( poreset_n ) ,

    .disable_lpiqpc     ( disable_assertion           ) ,
    .disable_lpiqpc_mod ( disable_assertion_mod       ) ,
    .dbgrecov_mode      ( dbgrecov_mode               ) ,
    .dbgrecov_entry     ( 1'b0                        ) ,
    .dbgrecov_reset_dev ( {2{1'b1}}                   ) ,

    .dev_qacceptn ( {timestamp_powerdown_qacceptn_i , event_powerdown_qacceptn_i } ) ,
    .dev_qdeny    ( {timestamp_powerdown_qdeny_i    , event_powerdown_qdeny_i    } ) ,
    .dev_qactive  ( {timestamp_powerdown_qactive_i  , event_powerdown_qactive_i  } ) ,
    .dev_qreqn    ( {timestamp_powerdown_qreqn_o    , event_powerdown_qreqn_o    } ) ,

    .ctl_qreqn    ( pwr_grp2_qreqn       ) ,
    .ctl_qacceptn ( pwr_grp2_qacceptn    ) ,
    .ctl_qdeny    ( pwr_grp2_qdeny       ) ,
    .ctl_qactive  ( pwr_grp2_qactive     ) ,
    .aggr_active  ( pwr_grp2_aggr_active )
  );

  assign clk_qrun        = ~clk_qreq &  clk_qacceptn & ~clk_qdeny;
  assign clk_qstopped    = (clk_qreq & ~clk_qacceptn & ~clk_qdeny) | dbgrecov_entry;
  assign clk_qdenied     =  clk_qreq &  clk_qacceptn &  clk_qdeny;

  assign warm_clk_qrun     = ~warm_clk_qreq &  warm_clk_qacceptn & ~warm_clk_qdeny;
  assign warm_clk_qstopped = (warm_clk_qreq & ~warm_clk_qacceptn & ~warm_clk_qdeny) | dbgrecov_entry;
  assign warm_clk_qdenied  =  warm_clk_qreq &  warm_clk_qacceptn &  warm_clk_qdeny;

  assign clk_qrun_combined         =  (clk_qrun & warm_clk_qrun);
  assign clk_qstopped_combined     =  (clk_qstopped & warm_clk_qstopped) ;
  assign clk_qdenied_combined      =  (clk_qdenied & warm_clk_qdenied)  |
                                      (clk_qstopped & warm_clk_qdenied) |
                                      (clk_qdenied & warm_clk_qstopped);

  assign pwr_grp1_qrun       = ~pwr_grp1_qreq &  pwr_grp1_qacceptn & ~pwr_grp1_qdeny;
  assign pwr_grp1_qstopped   =  pwr_grp1_qreq & ~pwr_grp1_qacceptn & ~pwr_grp1_qdeny;
  assign pwr_grp1_qdenied    =  pwr_grp1_qreq &  pwr_grp1_qacceptn &  pwr_grp1_qdeny;
  assign pwr_grp1_done       =  pwr_grp1_qstopped | pwr_grp1_qdenied;

  assign pwr_grp2_qrun       = ~pwr_grp2_qreq &  pwr_grp2_qacceptn & ~pwr_grp2_qdeny;
  assign pwr_grp2_qstopped   =  pwr_grp2_qreq & ~pwr_grp2_qacceptn & ~pwr_grp2_qdeny;
  assign pwr_grp2_qdenied    =  pwr_grp2_qreq &  pwr_grp2_qacceptn &  pwr_grp2_qdeny;
  assign pwr_grp2_done       =  pwr_grp2_qstopped | pwr_grp2_qdenied;

  assign pwr_grp3_qrun       = ~pwr_grp3_qreq &  pwr_grp3_qacceptn & ~pwr_grp3_qdeny;
  assign pwr_grp3_qstopped   =  pwr_grp3_qreq & ~pwr_grp3_qacceptn & ~pwr_grp3_qdeny;
  assign pwr_grp3_qdenied    =  pwr_grp3_qreq &  pwr_grp3_qacceptn &  pwr_grp3_qdeny & atb_sys_powerdown_done;
  assign pwr_grp3_done       =  pwr_grp3_qstopped | pwr_grp3_qdenied;

  assign pwr_grp4_qrun       = ~pwr_grp4_qreq &  pwr_grp4_qacceptn & ~pwr_grp4_qdeny;
  assign pwr_grp4_qstopped   =  pwr_grp4_qreq & ~pwr_grp4_qacceptn & ~pwr_grp4_qdeny;
  assign pwr_grp4_qdenied    =  pwr_grp4_qreq &  pwr_grp4_qacceptn &  pwr_grp4_qdeny;
  assign pwr_grp4_done       =  pwr_grp4_qstopped | pwr_grp4_qdenied;

  assign pwr_qrun_combined         =  pwr_grp1_qrun  & pwr_grp2_qrun & pwr_grp3_qrun & pwr_grp4_qrun;

  assign pwr_qstopped_combined     =  (pwr_grp1_qstopped | dbgrecov_entry) & pwr_grp2_qstopped & pwr_grp3_qstopped & pwr_grp4_qstopped;

  assign pwr_qdenied_combined      =  (pwr_grp1_qdenied | pwr_grp2_qdenied | pwr_grp3_qdenied | pwr_grp4_qdenied) & 
                                      (pwr_grp1_done | dbgrecov_entry) & pwr_grp2_done & pwr_grp3_done & pwr_grp4_done; 

  assign pwr_qrun_grp12         =  pwr_grp1_qrun  & pwr_grp2_qrun;

  assign pwr_qstopped_grp12     =  pwr_grp1_qstopped  & pwr_grp2_qstopped;

  assign pwr_qdenied_grp12      =  (pwr_grp1_qdenied | pwr_grp2_qdenied ) & 
                                       pwr_grp1_done & pwr_grp2_done;       

  assign pwr_qrun_grp34         =  pwr_grp3_qrun  & pwr_grp4_qrun;

  assign pwr_qstopped_grp34     =  pwr_grp3_qstopped  & pwr_grp4_qstopped;

  assign pwr_qdenied_grp34      =  (pwr_grp3_qdenied | pwr_grp4_qdenied ) & 
                                       pwr_grp3_done & pwr_grp4_done;       

  assign pwr_qrun_grp13         =  pwr_grp1_qrun     & pwr_grp3_qrun;
  assign pwr_qstopped_grp13     =  pwr_grp1_qstopped & pwr_grp3_qstopped;
  assign pwr_qdenied_grp13      =  (pwr_grp1_qdenied | pwr_grp3_qdenied ) & 
                                       pwr_grp1_done & pwr_grp3_done;       

  assign idle_sysclk_req_o = pwr_grp1_aggr_active | pwr_grp2_aggr_active | pwr_grp3_aggr_active | pwr_grp4_aggr_active;

  perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_sys_cpu_syscoack_sync
  (
    .clk     (clk),
    .reset_n (reset_n), 
    .din_i   (sys_cpu_syscoack_i),
    .dout_o  (sys_cpu_syscoack_sync)
  );

  assign idle_syscoh_handshake_o = (cmpx_fsm == CMPX_CPU_PWRUP_SNPCON) | (cmpx_fsm == CMPX_CPU_PWRDN_SNPDISC) | (cmpx_fsm == CMPX_CPU_QEXIT3_SNPCON);

  assign cmpx_run = (cmpx_fsm == CMPX_CPU_IDLE) & (cur_cmpx_pstate == CMPX_CPU_RUN);
  assign next_syscoreq = (syscoreq | (cmpx_fsm == CMPX_CPU_PWRUP_SNPCON) | (cmpx_fsm == CMPX_CPU_QEXIT3_SNPCON)) & ~(cmpx_fsm == CMPX_CPU_PWRDN_SNPDISC);

  always_ff @(posedge clk or negedge reset_n) begin
    if (~reset_n)
      syscoreq <= 1'b0;
    else if (cmpx_pch_active)
      syscoreq <= next_syscoreq;
  end

  assign cpu_sys_syscoreq_o = syscoreq;


  if (CMPXABLE) begin : cmpx_shared_fl
    logic          cpu_sharedflcore_paccept_q;
    logic          shared_prequest;
    logic          sharedfl_accept_final;
    flush_pstate_t cb_sharedflcore_pstate_xlate;

    assign cpu_sharedflcore_paccept_int = cpu_sharedflcore_paccept_q;

    assign sharedfl_accept_final       = ((cb_sharedflcore_pstate == IDLE_FL_RUN) | (~sys_cpu_syscoack_sync & (cpu_sharedintfidle_i | err_irq_active) & tx_drain_ready)) &
                                         (flushfsm_state == CPU_FL_PREQUEST) & cpu_sharedflcore_paccept_int;

    assign tx_drain_request = cpu_sharedflcore_paccept_q;
    assign tx_drain_ready_core = '1;

    assign shared_prequest = (cb_sharedflcore_pstate == IDLE_FL_RUN) ? ((cmpx_fsm == CMPX_CPU_PWRDN_FLUSH ) & ~dbgrecov_mode) :  
                                                                       ((cmpx_fsm == CMPX_CPU_PWRUP_SNPCON) | (cmpx_fsm == CMPX_CPU_QEXIT3_SNPCON)); 

    always_comb case (flushfsm_state) inside
      CPU_FL_STABLE     : next_flushfsm_state = shared_prequest              ? CPU_FL_PREQUEST : CPU_FL_STABLE;
      CPU_FL_PREQUEST   : next_flushfsm_state = sharedfl_accept_final        ? CPU_FL_PACCEPT  : CPU_FL_PREQUEST;
      CPU_FL_PACCEPT    : next_flushfsm_state = CPU_FL_PCOMPLETE;
      CPU_FL_PCOMPLETE  : next_flushfsm_state = ~cpu_sharedflcore_paccept_int? CPU_FL_STABLE   : CPU_FL_PCOMPLETE;
      default           : next_flushfsm_state = flushfsm_state_t ' ('x);
    endcase

    assign cb_sharedflcore_pstate_xlate = ((run2off_q | run2emu_q) & ~(cmpx_fsm == CMPX_CPU_QEXIT3 | cmpx_fsm == CMPX_CPU_QEXIT3_SNPCON)) ? IDLE_FL_OFF : IDLE_FL_RUN;
    assign next_cb_sharedflcore_pstate  = (next_flushfsm_state == CPU_FL_PREQUEST) & (flushfsm_state == CPU_FL_STABLE) ? cb_sharedflcore_pstate_xlate :
                                                                                                                         cb_sharedflcore_pstate_q;
    always_ff @(posedge clk or negedge poreset_n)
      if (~poreset_n)
        flushfsm_state <= CPU_FL_STABLE;
      else if(cmpx_pch_active)
        flushfsm_state <= next_flushfsm_state;

    always_ff @(posedge clk or negedge poreset_n)
     if (~poreset_n)
       cb_sharedflcore_preq <= '0;
     else if(cmpx_pch_active)
       cb_sharedflcore_preq <= (next_flushfsm_state == CPU_FL_PREQUEST);

    always_ff @(posedge clk)
     if (~poreset_n)
       cpu_sharedflcore_paccept_q <= '0;
     else
       cpu_sharedflcore_paccept_q <= cpu_sharedflcore_paccept;

    always_ff @(posedge clk or negedge poreset_n)
      if (~poreset_n)
        cb_sharedflcore_pstate_q <= IDLE_FL_OFF;
      else
        cb_sharedflcore_pstate_q <= next_cb_sharedflcore_pstate;

  end 
  else begin : cmpx_noshared_fl 
    assign cpu_sharedflcore_paccept_int = 1'b1;
    assign next_flushfsm_state          = CPU_FL_STABLE;
    assign flushfsm_state               = CPU_FL_STABLE;
    assign cb_sharedflcore_preq         = 1'b0;
    assign cb_sharedflcore_pstate_q     = IDLE_FL_OFF;
    assign next_cb_sharedflcore_pstate  = IDLE_FL_OFF;
    assign tx_drain_request             = tx_drain_request_core[0];
    assign tx_drain_ready_core          = {NUM_CMPXCORES{tx_drain_ready}};
  end

  assign cb_sharedflcore_pstate = cb_sharedflcore_pstate_q;


  for( genvar core=0; core < NUM_CMPXCORES; core++ ) begin:g_core_idle
    perseus_cb_cpu_idle_ctl #(
      .CMPXABLE                        ( CMPXABLE    ),
      .SYNC_LEVELS                     ( SYNC_LEVELS ),
      .NUM_THREADS                     ( NUM_THREADS )
    ) u_idle_ctl (

      .clk                             ( clk                ),
      .reset_n                         ( reset_n            ),
      .poreset_n                       ( poreset_n          ),
      .dftcgen                         ( dftcgen_i          ),
      .cb_mbistreq                     ( cb_mbistreq_i      ),
      .force_rcg_enable                ( force_rcg_enable_i ),
      .wfxqc_cpu_archcgen              ( wfxqc_cpu_archcgen[core]        ),

      .cb_thread_nwarmrst              ( cb_thread_nwarmrst_o[core]      ),
      .cb_thread_pwrdwn_status         ( cb_thread_pwrdwn_status_o[core] ),

      .cb_flcore_preq                  ( cb_flcore_preq[core]  ),
      .cb_flcore_pstate                ( cb_flcore_pstate[core]),
      .cpu_flcore_paccept              ( cpu_flcore_paccept[core]),

      .cb_wfxqreqn                     ( cb_wfxqreqn_o[core]  ),
      .cpu_wfxqacceptn                 ( cpu_wfxqacceptn_i[core] ),
      .cpu_wfxqdeny                    ( cpu_wfxqdeny_i[core] ),

      .sys_cpu_idle_reset_req          ( sys_cpu_idle_reset_req_sync[core] ),
      .cpu_sys_idle_reset_ack          ( cpu_sys_idle_reset_ack_o[core] ),

      .cpu_sys_timer_reset_reqn        ( cpu_sys_timer_reset_reqn_o[core] ),
      .sys_cpu_timer_reset_ackn        ( sys_cpu_timer_reset_ackn_i[core] ),

      .cpu_dbgidle                     ( cpu_dbgidle_all[core]  ),
      .cpu_intfidle                    ( cpu_intfidle_all[core] ),

      .idle_wfxreq_o                   ( idle_wfxreq[core]   ),
      .idle_wfireq_o                   ( idle_wfireq[core]   ),

      .cpu_wfereq                      ( cpu_wfereq_i[core]  ),
      .cpu_wfireq                      ( cpu_wfireq_i[core]  ),
      .cpu_wfxwake                     ( cpu_wfxwake_i[core] ),
      .cpu_wfireq_rs                   ( cpu_wfireq_rs[core] ),
      .cpu_wfereq_rs                   ( cpu_wfereq_rs[core] ),
      .sticky_wfxwake                  ( sticky_wfxwake[core]),

      .cb_wfeack                       ( cb_wfeack_o[core]   ),
      .cb_wfiack                       ( cb_wfiack_o[core]   ),
      .err_irq_active                  ( err_irq_active_core[core] ),

      .warmreset_core_logical          ( warmreset_core_logical[core] ),

      .tx_drain_request                (tx_drain_request_core[core]),
      .tx_drain_ready                  (tx_drain_ready_core[core]),

      .cpu_sys_idle_wfereq             ( cpu_sys_idle_wfereq_o[core]          ),
      .cpu_sys_idle_wfireqn            ( cpu_sys_idle_wfireqn_o[core]         ),
      .cpu_sys_idle_dbgnopwrdwn        ( cpu_sys_idle_dbgnopwrdwn_o[core]     ),
      .cpu_sys_idle_pactive_run        ( cpu_sys_idle_pactive_run_o[core]     ),
      .cpu_sys_idle_pactive_warmrst    ( cpu_sys_idle_pactive_warmrst_o[core] ),
      .cpu_sys_wfx_qstate_run          ( cpu_sys_wfx_qstate_run_o[core]       ),
      .cpu_sys_wfx_qstate_run_ns       ( cpu_sys_wfx_qstate_run_ns_o[core]    ),
      .wfx_qstate_run_ns               ( wfx_qstate_run_ns_o[core]            ),
      .wfe_event_block                 ( wfe_event_block[core]                ),
      .cpu_sys_idle_paccept            ( idlepaccept[core]                    ),
      .cpu_sys_idle_pdeny              ( idlepdeny  [core]                    ),
      .sys_cpu_idle_preq               ( idlepreq   [core]                    ),
      .sys_cpu_idle_pstate             ( idlepstate [core]                    ),
      .idle_cur_pstate                 ( idle_cur_pstate[core]                ),
      .cmpx_idle_syscoack              ( sys_cpu_syscoack_sync                ),
      .cmpx_idle_complete              ( idle_complete                        ),
      .cmpx_idle_deny                  ( idle_deny                            ),
      .idle_cmpx_accept                ( idle_fwdaccept[core]                 ),
      .cpu_dbgnopwrdwn                 ( cpu_dbgnopwrdwn_i[core]          ),
      .cpu_warmrstreq                  ( cpu_warmrstreq_i[core]           ),
      .event_mst_qactive               ( event_mst_qactive[core]          ),
      .idle_in_wfx_ret                 ( idle_in_wfx_ret[core]            ),
      .idle_axist_off_noret            ( idle_axist_off_noret[core]       ),
      .idle_axist_dbgrecov             ( idle_axist_dbgrecov[core]        ),
      .idle_axist_semioff_noret        ( idle_axist_semioff_noret[core]   )

    ); 
  end 

    assign disable_assertion     = 1'b0;
    assign disable_assertion_mod = 1'b0;


endmodule
