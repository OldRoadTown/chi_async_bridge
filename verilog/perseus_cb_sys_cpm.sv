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


module perseus_cb_sys_cpm
  import perseus_cb_pkg::*;
  #(
    parameter CMPXABLE       = 0,
    parameter ADVSIMD_RET_EN = 0,
    parameter SYNC_LEVELS    = 2,
    parameter NUM_THREADS    = 1
  )
(

  input wire logic             periphclk,
  input wire logic             nsysporeset,
  input wire logic             nsysreset,
  input wire logic             sysreset_core_logical,
  input wire logic             sysporeset_core_logical,
  input wire logic             sys_dftcgen,
  input wire logic             force_rcg_enable,

  input wire logic             sys_corepreq,                   
  input wire core_pstate_t     sys_corepstate,                 
  output     logic             cb_corepdeny,
  output     logic             cb_corepaccept,
  output     logic     [17:0]  cb_corepactive,
  output     cpm_pstate_t      cpm_cur_pstate,

  input wire logic             sys_wfx_wakeup,
  input wire logic             neon_qactive,                      

  input wire logic             cpu_sys_idle_pdeny,                 
  input wire logic             cpu_sys_idle_paccept,               
  output     logic             sys_cpu_idle_preq,
  output     cpu_pstate_t      sys_cpu_idle_pstate,

  input wire logic                     cpu_sys_idle_pactive_run,       
  input wire logic                     cpu_sys_idle_pactive_warmrst,   
  input wire logic                     cpu_sys_idle_dbgnopwrdwn,       
  input wire logic  [NUM_THREADS-1:0]  cpu_sys_idle_wfireqn,           
  input wire logic  [NUM_THREADS-1:0]  cpu_sys_idle_wfereq,            
  input wire logic                     cpu_sys_wfx_qstate_run,         

  input wire logic             cpu_sys_idle_reset_ack,
  output     logic             sys_cpu_idle_reset_req,

  input wire logic    [31:0]   tm0_pwr_ctlr,
  input wire logic    [31:0]   tm1_pwr_ctlr,
  input wire logic             tm_simd_ret_ctrl_change,
  output     logic             cpm_funcret_allowed,

  output     logic             wfx_ret_allowed,
  output     logic             cpm_block_event,

  input wire logic             crg_reset_sync_done,
  input wire logic             vpureset_sync_done,

  input wire logic             crg_blankreq_sync,
  output     logic             cpm_blankack,

  input wire logic    [10:0]   tm_cntvalueb,

  output     logic             sys_cpu_discacheinvld,

  output     logic             cpm_archcgen,

  output     logic             ncorereset_int,

  output     logic [NUM_THREADS-1:0]  cpm_tmresetreq,

  input wire logic                    cpu_sys_faultirq,
  input wire logic                    cpu_sys_errirq,
  input wire logic                    cpu_sys_complexerrirq_sync,
  input wire logic                    cpu_sys_complexfaultirq_sync,

  input wire cpm_pstate_1hot_t        cmpx_fwd_cur_pstate,

  input      logic                    corepreq_stall_snp,
  input      logic                    pwrdn_entry_vld,
  output     logic                    warmrst_force_cpm_on,
  output     cpu_pstate_t             idle_cur_pstate,
  output     logic                    idle_wfereq_cmpx,

  input wire logic  [NUM_THREADS-1:0] cpu_sys_timer_reset_reqn,

  output     logic                     cb_nfaultirq,
  output     logic                     cb_nerrirq,
  output     logic   [NUM_THREADS-1:0] sys_cpu_timer_reset_ackn,

  output     logic  [NUM_THREADS-1:0] cb_coreinstrrun,

  output     logic                    cpm_axist_off_noret,
  output     logic                    cpm_axist_semioff_noret
  );

  logic         cpu_sys_idle_pdeny_sync;
  logic         cpu_sys_idle_paccept_sync;
  logic         cpu_sys_idle_pactive_run_sync;
  logic         cpu_sys_wfx_qstate_run_sync;
  logic         wfx_qstate_run;
  logic         wfx_ret_en;
  logic         neon_ret_conditions_met;
  logic         neon_ret_clken;
  logic         neon_ret_rdy;
  logic         neon_in_ret;
  logic         cpm_pactive_clken;
  logic         cpm_pch_req;
  logic         preq_on;
  logic         preq_warmrst;
  logic         preq_nret;
  logic         preq_cret;
  logic         preq_emu;
  logic         preq_off;
  logic         on2nret_vld;
  logic         on2cret_vld;
  logic         on2emu_vld;
  logic         on2off_vld;
  logic         nret2on_vld;
  logic         nret2cret_vld;
  logic         cret2on_vld;
  logic         cret2nret_vld;
  logic         emu2on_vld;
  logic         emu2off_vld;
  logic         off2on_vld;
  logic         set_cpm_paccept;
  logic         nxt_cpm_paccept;
  logic         set_cpm_pdeny;
  logic         nxt_cpm_pdeny;
  logic         cpm_clken;
  logic         cpm_pch_stable;
  logic         cpm_clk;
  cpm_pstate_t  cur_cpm_pstate;
  logic   [1:0] cur_idle_tstate;
  logic         nxt_sys_cpu_discacheinvld;
  logic         idle_pactive_run_int;
  logic         nochi_request;
  logic         cpu_irqs_asserted;
  logic         idle_pch_stable;
  logic         idle_pch_stable_dly;
  logic         idle_pch_success;
  logic         idle_pch_failure;
  logic         idle_cur_pstate_clken;
  logic         nxt_idle_preq;
  logic         set_nxt_idle_preq;
  logic         clear_nxt_idle_preq;
  logic         nxt_cpm_archcgen;
  logic         c_wfi;
  logic         c_wfe;
  logic         c_run;
  logic         c_run_nochi;
  logic         c_emu;
  logic         c_off;
  logic         c_wfx;
  logic         blk_neon;
  logic         unblk_neon;
  logic         neon_qch_run;
  logic         neon_qch_stopped;
  logic         neon_qch_clken;
  logic         neon_ret_clk;
  logic         neon_ret_cntr_rdy;
  logic         init_clken;
  logic         idle_pch_clken;
  logic         cpm_pstate_clken;
  logic         sysporeset;
  logic         cpu_sys_idle_dbgnopwrdwn_sync;
  logic [NUM_THREADS-1:0]   cpu_sys_timer_reset_reqn_sync;
  logic [NUM_THREADS-1:0]   cpu_sys_idle_wfireqn_sync;
  logic [NUM_THREADS-1:0]   cpu_sys_idle_wfereq_sync;

  logic         cpu_sys_errirq_sync;
  logic         cpu_sys_faultirq_sync;
  logic         sys_coreonack_sync;
  logic         wfe_ret_en_t0;
  logic         wfe_ret_en_t1;
  logic         wfi_ret_en_t0;
  logic         wfi_ret_en_t1;
  logic         wfx_ret_en_t0;
  logic         wfx_ret_en_t1;
  logic         corepwrdnen_t0;
  logic         corepwrdnen_t1;
  logic         neon_ret_allowed;
  logic         neon_ret_ctl_t0_gt;
  logic         wfx_ret_ctl_t0_gt;
  logic         wfx_ret_conditions_met;
  logic         wfx_ret_clken;
  logic         wfx_ret_clk;
  logic         wfx_ret_cntr_rdy;
  logic         wfx_ret_rdy;
  logic         thread_pwrdn_req_t0;
  logic         thread_pwrdn_req_t1;
  logic         core_pwrdn_req;
  logic         core_pwrdn_req_eff;
  logic         preq_dbgr;
  logic         treq_same;
  logic         treq_zero;
  logic         threads_not_required;
  logic         on2dbgr_vld;
  logic         on2warmrst_vld;
  logic         on2on_vld;
  logic         off2dbgr_vld;
  logic         warmrst2on_vld;
  logic         warmrst2dbgr_vld;
  logic         dbgr2on_vld;
  logic         cpm_fsm_on;
  logic         cpm_fsm_funcret;
  logic         cpm_fsm_fullret;
  logic         cpm_fsm_emu;
  logic         cpm_fsm_off;
  logic         cpm_fsm_dbgr;
  logic         cpm_fsm_dbgr2on;
  logic         cpm_fsm_on2funcret;
  logic         cpm_fsm_on2emu;
  logic         cpm_fsm_on2off;
  logic         cpm_fsm_on2fullret;
  logic         cpm_fsm_on2dbgrecov;
  logic         cpm_fsm_funcret2on;
  logic         cpm_fsm_funcret2fullret;
  logic         cpm_fsm_fullret2on;
  logic         cpm_fsm_fullret2funcret;
  logic         cpm_fsm_emu2on;
  logic         cpm_fsm_emu2off;
  logic         cpm_fsm_off2on;
  logic         cpm_fsm_off2dbgrecov;
  logic         cpm_fsm_on2on;
  logic         cpm_fsm_on2warmrst;
  logic         cpm_fsm_warmrst;
  logic         cpm_fsm_warmrst2onintrlck;
  logic         cpm_fsm_warmrst2on;
  logic         cpm_fsm_warmrst2dbgrecov;
  logic         cpm_fsm_emu2offintrlck;
  logic         cpm_fsm_on2offintrlck;
  logic         cpm_fsm_off2onintrlck;
  logic         cpm_fsm_dbgr2onintrlck;
  logic         cpm_fsm_funcret2dbgrecov;
  logic         cpm_fsm_fullret2dbgrecov;
  logic         cpm_fsm_emu2dbgrecov;
  logic         nret2dbgr_vld;
  logic         cret2dbgr_vld;
  logic         emu2dbgr_vld;
  logic         sysreset;
  logic         cpm_accept_1;
  logic         cpm_accept_2;
  logic         cpm_accept_3;
  logic         cpm_accept_4;
  logic         cpm_accept_5;
  logic         cpm_deny_1;
  logic         cpm_deny_2;
  logic         cpm_deny_3;
  logic         nxt_cb_coreonreq;
  logic  [2:0]  wfx_ret_ctl_t0;
  logic  [2:0]  wfx_ret_ctl_t1;
  logic  [2:0]  wfx_ret_ctl;
  logic  [2:0]  neon_ret_ctl;
  logic  [1:0]  nxt_cpm_tactive;
  logic  [1:0]  cpm_tstate_q;
  cpu_pstate_t  nxt_idle_pstate_masked;
  logic         crg_reset_sync_done_sync;
  logic         static_config_entry;
  logic         static_config_clken;

  static_config_fsm_t  static_config_fsm;
  static_config_fsm_t  next_static_config_fsm;

  cpm_pstate_t  cpm_pstate;
  logic         clamp_last_clk;
  logic         clamp_last_clken;
  logic         idle_pactive_warmrst_sync;
  logic         warm_reset_req;
  logic         warm_reset_counter_done;
  logic         warm_reset_counter_clken;
  logic         warm_reset_counter_load;
  logic [WARM_RESET_CNTR_WIDTH-1:0]  nxt_warm_reset_counter;
  logic        idle_reset_asserted;
  logic        idle_reset_active;
  logic        idle_paccept_dly_dbgr;
  logic        idle_pdeny_dly_dbgr;
  logic        idle_preq_dbgr;
  cpu_pstate_t idle_cur_pstate_dbgr;
  logic        corereset_int_dbgr;
  logic [WARM_RESET_CNTR_WIDTH-1:0] warm_reset_counter_dbgr;
  vpu_fsm_t   vpu_fsm_dbgr;
  logic        sys_cpu_neon_qreq_dbgr;
  logic        cpu_sys_idle_reset_ack_sync;
  logic        set_idle_reset_req;
  logic        nxt_idle_reset_req;

  logic  [WARM_RESET_CNTR_WIDTH-1:0] warm_reset_counter;
  logic         prev_wfx_ret_allowed;
  logic         prev_neon_ret_allowed;
  logic  [3:0]  nxt_cpm_pactive;
  logic  [3:0]  cpm_pactive;
  cpm_fsm_t     next_cpm_fsm;
  logic         cpm_fsm_clken;
  cpm_fsm_t     cpm_fsm;
  logic         cpm_pdeny;
  logic         cpm_paccept;
  logic         cpm_preq;
  logic         init1_cycle;
  logic         init2_cycle;
  cpu_pstate_t  nxt_idle_pstate;
  logic         idle_paccept_dly;
  logic         idle_pdeny_dly;
  vpu_fsm_t     vpu_fsm_ns;
  logic         sys_cpu_neon_qreq_ns;
  vpu_fsm_t     vpu_fsm;
  logic         idle_preq;
  cpu_pstate_t  idle_pstate;
  logic  [1:0]  cpm_tactive;
  cpu_pstate_t  auto_idle_pstate;
  warmrst_fsm_t nxt_warmrst_fsm;
  warmrst_fsm_t warmrst_fsm;
  warmrst_fsm_t warmrst_fsm_dbgr;
  logic         warm_reset_active;
  logic         warmrst_force_idle_emu;
  logic         warm_reset_in_progress;
  logic         warmrst_clken_dbgr;

  logic  [NUM_THREADS-1:0]  idle_wfireq;
  logic  [NUM_THREADS-1:0]  idle_wfereq;
  logic  [NUM_THREADS-1:0]  idle_wfireq_int;
  logic  [NUM_THREADS-1:0]  idle_wfereq_int;

  logic       nxt_corereset_int;
  logic       corereset_int;
  logic       warmrst_clken;
  logic       idle_reset_req;

  logic [4:0] internal_pactive_sel;
  logic [4:0] auto_idle_pstate_sel;

  assign sysporeset = ~nsysporeset;
  assign sysreset   = ~nsysreset;

  logic cb_coreonreq;
  logic sys_coreonack;
  assign sys_coreonack = cb_coreonreq;

  perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpm_sys_coreonack_sync
  (
    .clk     (periphclk),
    .reset_n (nsysporeset),
    .din_i   (sys_coreonack),
    .dout_o  (sys_coreonack_sync)
    );


  generate if (NUM_THREADS == 2) begin: g_mt_ret


    assign neon_ret_allowed = (ADVSIMD_RET_EN == 0) ? 1'b0 :                    
                                                      ((|tm0_pwr_ctlr[12:10]) | ~cur_idle_tstate[0]) &  
                                                      ((|tm1_pwr_ctlr[12:10]) | ~cur_idle_tstate[1]);

    assign neon_ret_ctl_t0_gt    = tm0_pwr_ctlr[12:10] > tm1_pwr_ctlr[12:10];

    assign neon_ret_ctl[2:0]     = neon_ret_ctl_t0_gt ? tm0_pwr_ctlr[12:10] : tm1_pwr_ctlr[12:10];

    assign wfi_ret_en_t0 = |tm0_pwr_ctlr[6:4];
    assign wfe_ret_en_t0 = |tm0_pwr_ctlr[9:7];

    assign wfi_ret_en_t1 = |tm1_pwr_ctlr[6:4];
    assign wfe_ret_en_t1 = |tm1_pwr_ctlr[9:7];

    assign wfx_ret_en_t0 = idle_wfereq[0] ? wfe_ret_en_t0 : wfi_ret_en_t0;
    assign wfx_ret_en_t1 = idle_wfereq[1] ? wfe_ret_en_t1 : wfi_ret_en_t1;

    assign wfx_ret_allowed  =  ((wfx_ret_en_t0 | ~cur_idle_tstate[0]) & (wfx_ret_en_t1 | ~cur_idle_tstate[1]));

    assign wfx_ret_ctl_t0[2:0]  =  idle_wfereq[0]  ? tm0_pwr_ctlr[9:7] : tm0_pwr_ctlr[6:4];
    assign wfx_ret_ctl_t1[2:0]  =  idle_wfereq[1]  ? tm1_pwr_ctlr[9:7] : tm1_pwr_ctlr[6:4];

    assign wfx_ret_ctl_t0_gt    = wfx_ret_ctl_t0[2:0] > wfx_ret_ctl_t1[2:0];

    assign wfx_ret_ctl[2:0]     = wfx_ret_ctl_t0_gt ? wfx_ret_ctl_t0[2:0] : wfx_ret_ctl_t1[2:0];

    assign wfx_ret_en    = wfe_ret_en_t0 | wfi_ret_en_t0 | wfe_ret_en_t1 | wfi_ret_en_t1;

  end else begin: g_st_ret
    assign neon_ret_allowed  = (ADVSIMD_RET_EN == 0) ? 1'b0 :  
                                                       (|tm0_pwr_ctlr[12:10]);         

    assign neon_ret_ctl[2:0] = tm0_pwr_ctlr[12:10];

    assign wfx_ret_allowed   = idle_wfereq[0] ? (|tm0_pwr_ctlr[9:7]) : (|tm0_pwr_ctlr[6:4]);
    assign wfx_ret_ctl[2:0]  = idle_wfereq[0] ? tm0_pwr_ctlr[9:7] : tm0_pwr_ctlr[6:4];

    assign wfx_ret_en    = (|tm0_pwr_ctlr[6:4])|(|tm0_pwr_ctlr[9:7]);

    assign wfi_ret_en_t0 = 1'b0;
    assign wfe_ret_en_t0 = 1'b0;
    assign wfi_ret_en_t1 = 1'b0;
    assign wfe_ret_en_t1 = 1'b0;
    assign wfx_ret_en_t0 = 1'b0;
    assign wfx_ret_en_t1 = 1'b0;
    assign neon_ret_ctl_t0_gt = 1'b0;
    assign wfx_ret_ctl_t0_gt  = 1'b0;
    assign wfx_ret_ctl_t0[2:0] = {3{1'b0}};
    assign wfx_ret_ctl_t1[2:0] = {3{1'b0}};
  end
  endgenerate

  assign cpm_funcret_allowed = neon_ret_allowed;


    assign wfx_ret_conditions_met    = wfx_ret_allowed & c_wfx & ~sys_wfx_wakeup & ~idle_pactive_run_int & ~core_pwrdn_req_eff & idle_pch_stable & ~corepreq_stall_snp;


    assign neon_ret_conditions_met  = neon_ret_allowed & ~tm_simd_ret_ctrl_change &
                                      ~neon_qactive & ~core_pwrdn_req_eff & ~warm_reset_in_progress;


    assign neon_ret_clken = neon_ret_allowed |  prev_neon_ret_allowed  | init1_cycle | force_rcg_enable;
    assign wfx_ret_clken  = wfx_ret_allowed  |  prev_wfx_ret_allowed   | init1_cycle | force_rcg_enable;

    perseus_cell_clkgate u_wfx_ret_clk(
      .clk         (periphclk         ),
      .enable_i    (wfx_ret_clken     ),
      .dftcgen     (sys_dftcgen       ),
      .clk_gated   (wfx_ret_clk ));

    perseus_cell_clkgate u_neon_ret_clk(
      .clk         (periphclk         ),
      .enable_i    (neon_ret_clken    ),
      .dftcgen     (sys_dftcgen       ),
      .clk_gated   (neon_ret_clk));

    perseus_cb_cpm_ret_cntr u_wfx_ret_cntr(
      .clk               (wfx_ret_clk   ),
      .nreset            (nsysporeset         ),
      .ret_ctl           (wfx_ret_ctl[2:0]    ),
      .conditions_met    (wfx_ret_conditions_met  ),
      .force_rdy         (1'b0                ),
      .cntvalueb         (tm_cntvalueb[10:0]   ),
      .ret_cntr_rdy      (wfx_ret_cntr_rdy    ));


    perseus_cb_cpm_ret_cntr u_neon_ret_cntr(
      .clk               (neon_ret_clk  ),
      .nreset            (nsysporeset         ),
      .ret_ctl           (neon_ret_ctl[2:0]   ),
      .conditions_met    (neon_ret_conditions_met ),
      .force_rdy         (wfx_ret_rdy         ),
      .cntvalueb         (tm_cntvalueb[10:0]  ),
      .ret_cntr_rdy      (neon_ret_cntr_rdy   )  );

    always_ff @(posedge periphclk or negedge nsysporeset)
      if (~nsysporeset)
        prev_wfx_ret_allowed  <= 1'b0;
      else
        prev_wfx_ret_allowed <= wfx_ret_allowed;

    always_ff @(posedge periphclk or negedge nsysporeset)
      if (~nsysporeset)
        prev_neon_ret_allowed  <= 1'b0;
      else
        prev_neon_ret_allowed <= neon_ret_allowed;

    assign wfx_ret_rdy  =  wfx_ret_allowed  & wfx_ret_cntr_rdy  & ~sys_wfx_wakeup & ~idle_pactive_run_int & ~corepreq_stall_snp;

    assign neon_ret_rdy =  neon_ret_allowed & ((neon_ret_cntr_rdy & ~neon_qactive) | wfx_ret_rdy);



    assign neon_in_ret = (cur_cpm_pstate  ==  CPM_P_FUNCRET) |
                         ((cur_cpm_pstate ==  CPM_P_FULLRET) & neon_qch_stopped);

    assign corepwrdnen_t0 = tm0_pwr_ctlr[0];
    assign corepwrdnen_t1 = tm1_pwr_ctlr[0];

    generate if (NUM_THREADS == 2) begin: g_mt_pactive

      assign thread_pwrdn_req_t0 = (idle_wfireq[0] & corepwrdnen_t0) | ~idle_cur_pstate[3];
      assign thread_pwrdn_req_t1 = (idle_wfireq[1] & corepwrdnen_t1) | ~idle_cur_pstate[4];

      assign core_pwrdn_req_eff  = thread_pwrdn_req_t0 & thread_pwrdn_req_t1;


      assign nxt_cpm_tactive[0] = ~thread_pwrdn_req_t0;
      assign nxt_cpm_tactive[1] = ~thread_pwrdn_req_t1;


    end else begin: g_st_pactive
      assign thread_pwrdn_req_t0 = 1'b0;
      assign thread_pwrdn_req_t1 = 1'b0;

      assign  core_pwrdn_req_eff = (idle_wfireq[0] & corepwrdnen_t0)| c_off | (c_emu & ~warm_reset_in_progress);

      assign nxt_cpm_tactive[0] = 1'b0;
      assign nxt_cpm_tactive[1] = 1'b0;

    end
    endgenerate

    assign cpu_irqs_asserted = cpu_sys_faultirq_sync        |
                               cpu_sys_errirq_sync          |
                               cpu_sys_complexfaultirq_sync |
                               cpu_sys_complexerrirq_sync;

    assign internal_pactive_sel = {warmrst_force_cpm_on, core_pwrdn_req_eff,neon_in_ret,wfx_ret_rdy,neon_ret_rdy};
    always_comb
    begin
      case(internal_pactive_sel) inside
        5'b1???? : nxt_cpm_pactive[3:0] = {1'b1, neon_ret_allowed, wfx_ret_en, cpu_sys_idle_dbgnopwrdwn_sync};
        5'b00000 : nxt_cpm_pactive[3:0] = {1'b1, neon_ret_allowed, wfx_ret_en, cpu_sys_idle_dbgnopwrdwn_sync};
        5'b00001 : nxt_cpm_pactive[3:0] = {1'b0, neon_ret_allowed, wfx_ret_en, cpu_sys_idle_dbgnopwrdwn_sync};
        5'b0001? : nxt_cpm_pactive[3:0] = {1'b0, neon_ret_allowed, wfx_ret_en, cpu_sys_idle_dbgnopwrdwn_sync};
        5'b00100 : nxt_cpm_pactive[3:0] = {            2'b11, wfx_ret_en, cpu_sys_idle_dbgnopwrdwn_sync};
        5'b00101 : nxt_cpm_pactive[3:0] = {            2'b01, wfx_ret_en, cpu_sys_idle_dbgnopwrdwn_sync};
        5'b0011? : nxt_cpm_pactive[3:0] = {            2'b00, wfx_ret_en, cpu_sys_idle_dbgnopwrdwn_sync};
        5'b01??? : nxt_cpm_pactive[3:0] = {cpu_irqs_asserted,  2'b00, cpu_sys_idle_dbgnopwrdwn_sync};
        default  : nxt_cpm_pactive[3:0] = {4{1'bx}};
      endcase
    end

    always_ff @(posedge periphclk or negedge nsysporeset)
      if (~nsysporeset)
        cpm_pactive[3:0]       <= 4'b0000;       
      else if(cpm_pactive_clken)
        cpm_pactive[3:0]       <= nxt_cpm_pactive[3:0];

    always_ff @(posedge periphclk or negedge nsysporeset)
      if (~nsysporeset)
        cpm_tactive[1:0]       <= 2'b00;       
      else if(cpm_pactive_clken)
        cpm_tactive[1:0]       <= nxt_cpm_tactive[1:0];

    assign cpm_pactive_clken = (cpm_pactive[3:0] != nxt_cpm_pactive[3:0])|
                               (cpm_tactive[1:0] != nxt_cpm_tactive[1:0]);


    assign cpm_pch_req     =  cpm_preq   & ~cpm_pdeny & ~cpm_paccept &  
                              idle_pch_stable &  ~warm_reset_in_progress;

    assign preq_nret    = cpm_pch_req & (cpm_pstate == CPM_P_FUNCRET);
    assign preq_cret    = cpm_pch_req & (cpm_pstate == CPM_P_FULLRET);
    assign preq_emu     = cpm_pch_req & (cpm_pstate == CPM_P_EMUOFF);
    assign preq_off     = cpm_pch_req & (cpm_pstate == CPM_P_OFF);
    assign preq_dbgr    = cpm_pch_req & (cpm_pstate == CPM_P_DBGRECOV);
    assign preq_warmrst = cpm_pch_req & (cpm_pstate == CPM_P_WARMRST);
    assign preq_on      = cpm_pch_req & (cpm_pstate == CPM_P_ON);

    assign cpm_pch_stable = ~cpm_preq   & ~cpm_pdeny & ~cpm_paccept & 
                            idle_pch_stable;

    assign treq_same     = cpm_tstate_q[1:0] == cur_idle_tstate[1:0]; 
    assign treq_zero     = (~|cpm_tstate_q[1:0]);                   

    assign threads_not_required  = (~|cpm_tstate_q[1:0]) & (~|nxt_cpm_tactive[1:0]);

    assign on2nret_vld   = preq_nret & (nxt_cpm_pactive[3:2] == 2'b01)   & (c_run|c_wfe|c_wfi) & treq_same;
    assign on2cret_vld   = preq_cret & (nxt_cpm_pactive[3:1] == 3'b001)  & (c_wfi|c_wfe)       & treq_same;
    assign on2emu_vld    = preq_emu  & (nxt_cpm_pactive[3:1] == 3'b000)  & (c_wfi|c_run)       & threads_not_required;
    assign on2off_vld    = preq_off  & (~|nxt_cpm_pactive[3:0])          & (c_wfi|c_run)       & threads_not_required;
    assign on2dbgr_vld   = preq_dbgr & treq_zero;

    assign on2warmrst_vld      = preq_warmrst;
    assign warmrst2on_vld      = preq_on;
    assign warmrst2dbgr_vld    = preq_dbgr;

    assign on2on_vld     = preq_on &
                           ~treq_same &
                           ( ((thread_pwrdn_req_t0|cpm_tstate_q[0]) | (cpm_tstate_q[0] == cur_idle_tstate[0])) &
                             ((thread_pwrdn_req_t1|cpm_tstate_q[1]) | (cpm_tstate_q[1] == cur_idle_tstate[1])) );



    assign nret2cret_vld = preq_cret & (nxt_cpm_pactive[3:1] == 3'b001) & treq_same;
    assign nret2on_vld   = preq_on   &  neon_in_ret   & treq_same;
    assign nret2dbgr_vld = preq_dbgr & treq_zero;

    assign cret2on_vld   = preq_on   &                  treq_same & c_wfx;
    assign cret2nret_vld = preq_nret &  neon_in_ret   & treq_same & c_wfx;
    assign cret2dbgr_vld = preq_dbgr & treq_zero;

    assign emu2on_vld    = preq_on & c_emu;
    assign emu2off_vld   = preq_off & (~|nxt_cpm_pactive[3:0]) & c_emu  & threads_not_required;
    assign emu2dbgr_vld  = preq_dbgr & treq_zero;

    assign off2on_vld    = preq_on    & c_off;
    assign off2dbgr_vld  = preq_dbgr  & c_off & treq_zero;

    assign dbgr2on_vld   = preq_on & (c_emu|c_off);  



    always_comb
    begin
      case(cpm_fsm)
        CPM_ON : begin
          next_cpm_fsm       = on2dbgr_vld      ? CPM_ON2DBGRECOV:
                               on2on_vld        ? CPM_ON2ON:
                               on2warmrst_vld   ? CPM_ON2WARMRST:
                               on2nret_vld      ? CPM_ON2FUNCRET:
                               on2cret_vld      ? CPM_ON2FULLRET:
                               on2emu_vld       ? CPM_ON2EMU:
                                                  CPM_ON2OFF;

          cpm_fsm_clken      = (on2dbgr_vld|on2on_vld|on2warmrst_vld|on2nret_vld|on2cret_vld|on2emu_vld|on2off_vld);
        end

        CPM_ON2FULLRET : begin
          next_cpm_fsm       = CPM_FULLRET;
          cpm_fsm_clken      = 1'b1;
        end

        CPM_ON2EMU: begin
          next_cpm_fsm       = c_emu & idle_pch_success ? CPM_EMU: CPM_ON;
          cpm_fsm_clken      = (c_emu & idle_pch_success) | idle_pch_failure;
        end

        CPM_ON2DBGRECOV: begin
          next_cpm_fsm       = CPM_DBGRECOV;
          cpm_fsm_clken      = idle_reset_asserted;
        end

        CPM_ON2WARMRST: begin
          next_cpm_fsm       = CPM_WARMRST;
          cpm_fsm_clken      = idle_reset_asserted;
        end

        CPM_WARMRST: begin
          next_cpm_fsm       = warmrst2on_vld ? CPM_WARMRST2ONINTRLCK :
                                                CPM_WARMRST2DBGRECOV;
          cpm_fsm_clken      = warmrst2on_vld | warmrst2dbgr_vld;
        end

        CPM_WARMRST2ONINTRLCK: begin
          next_cpm_fsm       = CPM_WARMRST2ON;
          cpm_fsm_clken      = sys_coreonack_sync & ~idle_reset_active & crg_reset_sync_done_sync & vpureset_sync_done;
        end

        CPM_WARMRST2ON: begin
          next_cpm_fsm       = CPM_ON;
          cpm_fsm_clken      = treq_same & c_run & idle_pch_success;
        end

        CPM_WARMRST2DBGRECOV: begin
          next_cpm_fsm       = CPM_DBGRECOV;
          cpm_fsm_clken      = 1'b1;
        end

        CPM_ON2ON: begin
          next_cpm_fsm       = CPM_ON;
          cpm_fsm_clken      = (c_run & treq_same & idle_pch_success) | idle_pch_failure;
        end

        CPM_EMU: begin
          next_cpm_fsm       = emu2on_vld   ? CPM_EMU2ONINTRLCK :
                               emu2dbgr_vld ? CPM_EMU2DBGRECOV :
                                              CPM_EMU2OFF;
          cpm_fsm_clken      = (emu2on_vld|emu2dbgr_vld|emu2off_vld);
        end

        CPM_EMU2ONINTRLCK: begin
          next_cpm_fsm       = CPM_EMU2ON;
          cpm_fsm_clken      = crg_reset_sync_done_sync & vpureset_sync_done;
        end


        CPM_EMU2ON: begin
          next_cpm_fsm       = CPM_ON;
          cpm_fsm_clken      = c_run & idle_pch_success;
        end

        CPM_EMU2OFF: begin
          next_cpm_fsm       = c_off & idle_pch_success  ? CPM_EMU2OFFINTRLCK :CPM_EMU;
          cpm_fsm_clken      = (c_off & idle_pch_success) | idle_pch_failure;
        end

        CPM_EMU2OFFINTRLCK: begin
          next_cpm_fsm       = CPM_OFF;
          cpm_fsm_clken      = ~sys_coreonack_sync;
        end

        CPM_EMU2DBGRECOV: begin
          next_cpm_fsm       = CPM_DBGRECOV;
          cpm_fsm_clken      = 1'b1;
        end

        CPM_ON2OFF: begin
          next_cpm_fsm       = c_off & idle_pch_success ? CPM_ON2OFFINTRLCK : CPM_ON;
          cpm_fsm_clken      = (c_off & idle_pch_success) | idle_pch_failure;
        end

        CPM_ON2OFFINTRLCK: begin
          next_cpm_fsm       = CPM_OFF;
          cpm_fsm_clken      = ~sys_coreonack_sync;
        end


        CPM_OFF: begin
          next_cpm_fsm       = off2dbgr_vld ? CPM_OFF2DBGRECOV: CPM_OFF2ONINTRLCK;
          cpm_fsm_clken      = (off2dbgr_vld | off2on_vld);
        end

        CPM_OFF2DBGRECOV: begin
          next_cpm_fsm       = CPM_DBGRECOV;
          cpm_fsm_clken      = 1'b1;
        end

        CPM_OFF2ONINTRLCK: begin
          next_cpm_fsm       = CPM_OFF2ON;
          cpm_fsm_clken      = sys_coreonack_sync & ~idle_reset_active & crg_reset_sync_done_sync & vpureset_sync_done;
        end

        CPM_OFF2ON :begin
          next_cpm_fsm       = CPM_ON;
          cpm_fsm_clken      = treq_same & c_run & idle_pch_success;
        end

        CPM_DBGRECOV: begin
          next_cpm_fsm       = CPM_DBGRECOV2ONINTRLCK;
          cpm_fsm_clken      = dbgr2on_vld;
        end

        CPM_DBGRECOV2ONINTRLCK: begin
          next_cpm_fsm       = CPM_DBGRECOV2ON;
          cpm_fsm_clken      = sys_coreonack_sync & ~idle_reset_active & crg_reset_sync_done_sync & vpureset_sync_done;
        end

        CPM_DBGRECOV2ON: begin
          next_cpm_fsm       = CPM_ON;
          cpm_fsm_clken      = treq_same & c_run & idle_pch_success;
        end

        CPM_ON2FUNCRET:begin
          next_cpm_fsm       = CPM_FUNCRET;
          cpm_fsm_clken      = neon_qch_stopped;
        end

        CPM_FUNCRET: begin
          next_cpm_fsm       = nret2on_vld   ? CPM_FUNCRET2ON :
                               nret2dbgr_vld ? CPM_FUNCRET2DBGRECOV :
                                               CPM_FUNCRET2FULLRET;
          cpm_fsm_clken      = (nret2on_vld | nret2dbgr_vld| nret2cret_vld);
        end

        CPM_FUNCRET2FULLRET:begin
          next_cpm_fsm       = CPM_FULLRET;
          cpm_fsm_clken      = 1'b1;
        end

        CPM_FUNCRET2ON: begin
          next_cpm_fsm      = CPM_ON;
          cpm_fsm_clken     = neon_qch_run;
        end

        CPM_FUNCRET2DBGRECOV:begin
          next_cpm_fsm       = CPM_DBGRECOV;
          cpm_fsm_clken      = idle_reset_asserted;
        end

        CPM_FULLRET: begin
          next_cpm_fsm       = cret2on_vld   ? CPM_FULLRET2ON :
                               cret2dbgr_vld ? CPM_FULLRET2DBGRECOV :
                                               CPM_FULLRET2FUNCRET;
          cpm_fsm_clken      = (cret2on_vld | cret2dbgr_vld | cret2nret_vld);
        end

        CPM_FULLRET2FUNCRET:begin
          next_cpm_fsm       = CPM_FUNCRET;
          cpm_fsm_clken      = 1'b1;
        end

        CPM_FULLRET2ON:begin
          next_cpm_fsm       = CPM_ON;
          cpm_fsm_clken      = 1'b1;
        end

        CPM_FULLRET2DBGRECOV:begin
          next_cpm_fsm       = CPM_DBGRECOV;
          cpm_fsm_clken      = idle_reset_asserted;
        end


        default: begin
          next_cpm_fsm       = cpm_fsm_t'('x);
          cpm_fsm_clken      = 1'bx;
        end
      endcase
    end

    assign cpm_fsm_on                = ( cpm_fsm == CPM_ON                  );
    assign cpm_fsm_funcret           = ( cpm_fsm == CPM_FUNCRET             );
    assign cpm_fsm_fullret           = ( cpm_fsm == CPM_FULLRET             );
    assign cpm_fsm_emu               = ( cpm_fsm == CPM_EMU                 );
    assign cpm_fsm_off               = ( cpm_fsm == CPM_OFF                 );
    assign cpm_fsm_dbgr              = ( cpm_fsm == CPM_DBGRECOV            );
    assign cpm_fsm_dbgr2on           = ( cpm_fsm == CPM_DBGRECOV2ON         );
    assign cpm_fsm_on2funcret        = ( cpm_fsm == CPM_ON2FUNCRET          );
    assign cpm_fsm_on2emu            = ( cpm_fsm == CPM_ON2EMU              );
    assign cpm_fsm_on2off            = ( cpm_fsm == CPM_ON2OFF              );
    assign cpm_fsm_on2offintrlck     = ( cpm_fsm == CPM_ON2OFFINTRLCK       );
    assign cpm_fsm_on2fullret        = ( cpm_fsm == CPM_ON2FULLRET          );
    assign cpm_fsm_on2dbgrecov       = ( cpm_fsm == CPM_ON2DBGRECOV         );
    assign cpm_fsm_on2on             = ( cpm_fsm == CPM_ON2ON               );
    assign cpm_fsm_on2warmrst        = ( cpm_fsm == CPM_ON2WARMRST          );
    assign cpm_fsm_warmrst           = ( cpm_fsm == CPM_WARMRST             );
    assign cpm_fsm_warmrst2on        = ( cpm_fsm == CPM_WARMRST2ON          );
    assign cpm_fsm_warmrst2onintrlck = ( cpm_fsm == CPM_WARMRST2ONINTRLCK   );
    assign cpm_fsm_warmrst2dbgrecov  = ( cpm_fsm == CPM_WARMRST2DBGRECOV    );
    assign cpm_fsm_funcret2on        = ( cpm_fsm == CPM_FUNCRET2ON          );
    assign cpm_fsm_funcret2fullret   = ( cpm_fsm == CPM_FUNCRET2FULLRET     );
    assign cpm_fsm_funcret2dbgrecov  = ( cpm_fsm == CPM_FUNCRET2DBGRECOV    );
    assign cpm_fsm_fullret2on        = ( cpm_fsm == CPM_FULLRET2ON          );
    assign cpm_fsm_fullret2funcret   = ( cpm_fsm == CPM_FULLRET2FUNCRET     );
    assign cpm_fsm_fullret2dbgrecov  = ( cpm_fsm == CPM_FULLRET2DBGRECOV    );
    assign cpm_fsm_emu2on            = ( cpm_fsm == CPM_EMU2ON              );
    assign cpm_fsm_emu2off           = ( cpm_fsm == CPM_EMU2OFF             );
    assign cpm_fsm_emu2offintrlck    = ( cpm_fsm == CPM_EMU2OFFINTRLCK      );
    assign cpm_fsm_emu2dbgrecov      = ( cpm_fsm == CPM_EMU2DBGRECOV        );
    assign cpm_fsm_off2on            = ( cpm_fsm == CPM_OFF2ON              );
    assign cpm_fsm_off2onintrlck     = ( cpm_fsm == CPM_OFF2ONINTRLCK       );
    assign cpm_fsm_off2dbgrecov      = ( cpm_fsm == CPM_OFF2DBGRECOV        );
    assign cpm_fsm_dbgr2onintrlck    = ( cpm_fsm == CPM_DBGRECOV2ONINTRLCK  );

    assign cpm_axist_off_noret     = (cpm_fsm_off | cpm_fsm_on2offintrlck | cpm_fsm_emu2offintrlck); 

    assign cpm_axist_semioff_noret = cpm_fsm_emu              | cpm_fsm_emu2off           | 
                                     cpm_fsm_dbgr             | cpm_fsm_warmrst           | 
                                     cpm_fsm_on2warmrst       |                             
                                     cpm_fsm_on2dbgrecov      | cpm_fsm_emu2dbgrecov      | 
                                     cpm_fsm_off2dbgrecov     | cpm_fsm_funcret2dbgrecov  | 
                                     cpm_fsm_fullret2dbgrecov | cpm_fsm_warmrst2dbgrecov;   


    assign cpm_accept_1 =  (((cpm_fsm_on2emu      & c_emu)|
                           (cpm_fsm_emu2on      & c_run)|
                           (cpm_fsm_off2on      & c_run)|
                           (cpm_fsm_on2warmrst)|
                           (cpm_fsm_warmrst2on)|
                           (cpm_fsm_on2on       & c_run & treq_same)) & idle_pch_success)|
                           (cpm_fsm_dbgr2on & c_run & treq_same & idle_pch_success);

    assign cpm_accept_2 = ( cpm_fsm_on2offintrlck | cpm_fsm_emu2offintrlck ) & ~sys_coreonack_sync;


    assign cpm_accept_3 =   (cpm_fsm_on2funcret & neon_qch_stopped)|
                            (cpm_fsm_funcret2on & neon_qch_run);

    assign cpm_accept_4 = cpm_fsm_on2fullret       | cpm_fsm_fullret2on      |
                          cpm_fsm_funcret2fullret  | cpm_fsm_fullret2funcret |
                          cpm_fsm_off2dbgrecov     | cpm_fsm_emu2dbgrecov    |
                          ((cpm_fsm_fullret2dbgrecov | cpm_fsm_funcret2dbgrecov |
                            cpm_fsm_on2dbgrecov | cpm_fsm_warmrst2dbgrecov) & idle_reset_asserted);


    assign cpm_accept_5 =((cpm_fsm_on      &preq_on  )|
                          (cpm_fsm_warmrst &preq_warmrst)|
                          (cpm_fsm_funcret &preq_nret)|
                          (cpm_fsm_fullret &preq_cret)|
                          (cpm_fsm_emu     &preq_emu )|
                          (cpm_fsm_off     &preq_off )|
                          (cpm_fsm_dbgr    &preq_dbgr)) & treq_same;

    assign set_cpm_paccept = cpm_pch_req & (cpm_accept_1|cpm_accept_2|cpm_accept_3|cpm_accept_4|cpm_accept_5);


    assign nxt_cpm_paccept = cpm_preq   & (cpm_paccept | set_cpm_paccept);



    assign cpm_deny_1 = (cpm_fsm_on2emu  |
                         cpm_fsm_on2off  |
                         cpm_fsm_emu2off |
                         cpm_fsm_on2on ) & idle_pch_failure;

    assign cpm_deny_2 = 1'b0;

    assign cpm_deny_3 = ((cpm_fsm_on       & ~(preq_on      & treq_same)) |
                        (cpm_fsm_warmrst  & ~(preq_warmrst & treq_same))  |
                        (cpm_fsm_funcret  & ~(preq_nret    & treq_same))  |
                        (cpm_fsm_fullret  & ~(preq_cret    & treq_same))  |
                        (cpm_fsm_emu      & ~(preq_emu     & treq_same))  |
                        (cpm_fsm_off      & ~(preq_off     & treq_same))  |
                        (cpm_fsm_dbgr     & ~(preq_dbgr    & treq_same))) & ~cpm_fsm_clken;

    assign set_cpm_pdeny  =   cpm_pch_req & (cpm_deny_1|cpm_deny_2|cpm_deny_3);

    assign nxt_cpm_pdeny  =   cpm_preq   & (cpm_pdeny | set_cpm_pdeny);

    assign cpm_clken = sys_corepreq|cpm_paccept|cpm_pdeny| init1_cycle| init2_cycle| force_rcg_enable;

    perseus_cell_clkgate u_cpm_clk(
      .clk         (periphclk         ),
      .enable_i    (cpm_clken         ),
      .dftcgen     (sys_dftcgen       ),
      .clk_gated   (cpm_clk     ));

    always_ff @(posedge cpm_clk or negedge nsysporeset)
      if (~nsysporeset)
        cpm_fsm <= CPM_OFF;
      else if (cpm_fsm_clken)
        cpm_fsm <= next_cpm_fsm;

    always_ff @(posedge cpm_clk or negedge nsysporeset)
      if (~nsysporeset) begin
        cpm_paccept       <= 1'b0;
        cpm_pdeny         <= 1'b0;
        cpm_preq          <= 1'b0;
      end else begin
        cpm_paccept   <= nxt_cpm_paccept;
        cpm_pdeny     <= nxt_cpm_pdeny;
        cpm_preq      <= sys_corepreq;
      end

    assign cpm_pstate = sys_corepstate.pstate;
    assign cpm_tstate_q[1:0] = (NUM_THREADS == 2) ? sys_corepstate.pthread : 2'b00;

    assign cur_cpm_pstate[3:0]   = cpm_fsm[7:4];
    assign cpm_cur_pstate[3:0]   = cur_cpm_pstate[3:0];


    assign init_clken = init1_cycle | init2_cycle | cpm_fsm_dbgr;

    always_ff @(posedge periphclk or negedge nsysporeset)
      if (~nsysporeset) begin
        init1_cycle               <= 1'b1; 
        init2_cycle               <= 1'b1; 
        sys_cpu_discacheinvld     <= 1'b0;
      end else if (init_clken) begin
        init1_cycle               <= 1'b0;
        init2_cycle               <= init1_cycle;
        sys_cpu_discacheinvld     <= nxt_sys_cpu_discacheinvld;
      end

    assign nxt_sys_cpu_discacheinvld = sys_cpu_discacheinvld | cpm_fsm_dbgr;

    assign static_config_entry      = (static_config_fsm == STATIC_CONFIG_ENTRY);

    always_comb
    begin
      case(static_config_fsm[1:0])
        STATIC_CONFIG_PRE_ENTRY : begin
                    next_static_config_fsm = STATIC_CONFIG_ENTRY;
                    static_config_clken    = ~sysporeset_core_logical;
                  end
        STATIC_CONFIG_ENTRY : begin
                    next_static_config_fsm = STATIC_CONFIG_DONE;
                    static_config_clken    = cpm_fsm_on;
                  end
        STATIC_CONFIG_DONE : begin
                    next_static_config_fsm = STATIC_CONFIG_PRE_ENTRY;
                    static_config_clken    = ~crg_reset_sync_done_sync;
                  end
        default : begin
                    next_static_config_fsm = static_config_fsm_t'('x);
                    static_config_clken    = 'x;
                  end
      endcase
    end

    always_ff @( posedge periphclk or negedge nsysporeset ) begin
     if( ~nsysporeset )
       static_config_fsm <= STATIC_CONFIG_PRE_ENTRY;
     else if(static_config_clken)
       static_config_fsm <= next_static_config_fsm;
    end



    perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_idle_pactive_warmrst_sync
    (
      .clk     (periphclk),
      .reset_n (nsysporeset),
      .din_i   (cpu_sys_idle_pactive_warmrst),
      .dout_o  (idle_pactive_warmrst_sync)
      );

    assign warmrst_force_cpm_on     = idle_pactive_warmrst_sync | warm_reset_in_progress;

    assign warmrst_force_idle_emu =
      ((idle_pactive_warmrst_sync & cpm_fsm_on) | warm_reset_active) &
      pwrdn_entry_vld                                                &
      ~c_run_nochi                                                   &
      ~((idle_pstate[2:0] == IDLE_C_RUN_NOCHI) & idle_preq);


    assign warm_reset_req = (idle_pactive_warmrst_sync & c_emu & cpm_fsm_on) & idle_pch_stable;

    assign warm_reset_active      =  warm_reset_req                  |
                                     (warmrst_fsm == WARMRST_ASSERT) |
                                     (warmrst_fsm == WARMRST_DEASSERT);

    assign warm_reset_in_progress =  warm_reset_req |
                                     (warmrst_fsm != WARMRST_IDLE);

    always_comb
    begin
      case(warmrst_fsm)
        WARMRST_IDLE : begin 
          nxt_warmrst_fsm           = warm_reset_req ? WARMRST_ASSERT : WARMRST_IDLE;
          nxt_corereset_int         = warm_reset_req;
          warmrst_clken             = warm_reset_req|cpm_preq;
        end
        WARMRST_ASSERT : begin 
          nxt_warmrst_fsm           = WARMRST_DEASSERT;
          nxt_corereset_int         = 1'b0;
          warmrst_clken             = warm_reset_counter_done & ~crg_reset_sync_done_sync & ~idle_pactive_warmrst_sync;
        end
        WARMRST_DEASSERT :begin    
          nxt_warmrst_fsm           = WARMRST_SEQ_DONE;
          nxt_corereset_int         = 1'b0;
          warmrst_clken             = crg_reset_sync_done_sync;
        end
        WARMRST_SEQ_DONE :begin    
          nxt_warmrst_fsm           = WARMRST_IDLE;
          nxt_corereset_int         = 1'b0;
          warmrst_clken             = c_run;
        end
        default : begin
          nxt_warmrst_fsm           = warmrst_fsm_t'(2'bxx);
          nxt_corereset_int         = 1'bx;
          warmrst_clken             = 1'bx;
        end
      endcase
    end

    assign warmrst_fsm_dbgr   = idle_reset_req ? WARMRST_IDLE :  nxt_warmrst_fsm;
    assign corereset_int_dbgr = nxt_corereset_int & ~idle_reset_req;
    assign warmrst_clken_dbgr = warmrst_clken | idle_reset_req;

    always_ff @(posedge periphclk or negedge nsysporeset)
      if (~nsysporeset) begin
        warmrst_fsm   <= WARMRST_IDLE;
        corereset_int <= 1'b1; 
      end else if (warmrst_clken_dbgr) begin
        warmrst_fsm   <= warmrst_fsm_dbgr;
        corereset_int <= corereset_int_dbgr;
      end

    assign ncorereset_int = ~corereset_int;

    assign warm_reset_counter_load = (warmrst_fsm == WARMRST_IDLE) & warm_reset_req;

    assign nxt_warm_reset_counter[WARM_RESET_CNTR_WIDTH-1:0] = warm_reset_counter_load ? {WARM_RESET_CNTR_WIDTH{1'b1}} : 
                                                                                         (warm_reset_counter[WARM_RESET_CNTR_WIDTH-1:0] - {{WARM_RESET_CNTR_WIDTH-1{1'b0}},1'b1});

    assign warm_reset_counter_clken = (|warm_reset_counter[WARM_RESET_CNTR_WIDTH-1:0]) | warm_reset_counter_load | idle_reset_req;

    assign warm_reset_counter_dbgr[WARM_RESET_CNTR_WIDTH-1:0] = idle_reset_req ? {WARM_RESET_CNTR_WIDTH{1'b1}} :
                                                                                 nxt_warm_reset_counter[WARM_RESET_CNTR_WIDTH-1:0];

    always_ff @(posedge periphclk or negedge nsysporeset)
      if (~nsysporeset)
        warm_reset_counter[WARM_RESET_CNTR_WIDTH-1:0] <= {WARM_RESET_CNTR_WIDTH{1'b1}};
      else if (warm_reset_counter_clken)
        warm_reset_counter[WARM_RESET_CNTR_WIDTH-1:0] <= warm_reset_counter_dbgr[WARM_RESET_CNTR_WIDTH-1:0];

    assign warm_reset_counter_done = ~(|warm_reset_counter[WARM_RESET_CNTR_WIDTH-1:0]);

    assign idle_pactive_run_int  = cpu_sys_idle_pactive_run_sync |
                                   sys_wfx_wakeup;

    if (NUM_THREADS == 2) begin: g_auto_idle_pstate_mt
      assign auto_idle_pstate_sel = {idle_pactive_run_int, idle_wfereq_int[0], idle_wfireq_int[0], idle_wfereq_int[1], idle_wfireq_int[1]};

      always_comb
        case(auto_idle_pstate_sel) inside
          5'b1????  : auto_idle_pstate[2:0] = IDLE_C_RUN;                     

          5'b01?1?  : auto_idle_pstate[2:0] = {IDLE_C_WFE, wfx_ret_allowed};  
          5'b01?01  : auto_idle_pstate[2:0] = {IDLE_C_WFE, wfx_ret_allowed};  
          5'b01?00  : auto_idle_pstate[2:0] = IDLE_C_RUN;                     

          5'b0011?  : auto_idle_pstate[2:0] = {IDLE_C_WFE, wfx_ret_allowed};  
          5'b00101  : auto_idle_pstate[2:0] = {IDLE_C_WFI, wfx_ret_allowed};  
          5'b00100  : auto_idle_pstate[2:0] = IDLE_C_RUN;                     

          5'b0001?  : auto_idle_pstate[2:0] = IDLE_C_RUN;                     
          5'b00001  : auto_idle_pstate[2:0] = IDLE_C_RUN;                     
          5'b00000  : auto_idle_pstate[2:0] = IDLE_C_RUN;                     

          default   : auto_idle_pstate[2:0] =  3'bxxx;
        endcase

    end else begin: g_auto_idle_pstate_st
      assign auto_idle_pstate_sel = {warmrst_force_idle_emu,
                                     nochi_request,
                                     (idle_pactive_run_int|c_run_nochi),
                                     idle_wfereq_int[0],
                                     idle_wfireq_int[0]};
      always_comb
        case(auto_idle_pstate_sel[4:0]) inside
          5'b1????  : auto_idle_pstate[2:0] =  IDLE_C_EMU;
          5'b01???  : auto_idle_pstate[2:0] =  IDLE_C_RUN_NOCHI;
          5'b001??  : auto_idle_pstate[2:0] =  IDLE_C_RUN;
          5'b0?01?  : auto_idle_pstate[2:0] = {IDLE_C_WFE, wfx_ret_allowed};
          5'b0?001  : auto_idle_pstate[2:0] = {IDLE_C_WFI, wfx_ret_allowed};
          5'b00000  : auto_idle_pstate[2:0] =  IDLE_C_RUN;
          default   : auto_idle_pstate[2:0] =  3'bxxx;
        endcase
    end

    always_comb
    begin
      case(cpm_fsm)



        CPM_ON,
        CPM_ON2FUNCRET,
        CPM_FUNCRET,
        CPM_FUNCRET2ON    : nxt_idle_pstate[4:0] = cpm_pch_req   ? idle_cur_pstate[4:0]: {idle_cur_pstate[4:3],auto_idle_pstate[2:0]};


        CPM_ON2EMU        : nxt_idle_pstate[4:0] = c_wfi         ? {idle_cur_pstate[4:3], IDLE_C_RUN}:
                                                                   {2'b00               , IDLE_C_EMU};
        CPM_ON2OFF        : nxt_idle_pstate[4:0] = c_wfi         ? {idle_cur_pstate[4:3], IDLE_C_RUN}:
                                                                   {2'b00               , IDLE_C_OFF};

        CPM_EMU2OFF       : nxt_idle_pstate[4:0] =                 {2'b00               , IDLE_C_OFF};
        CPM_EMU2ON,
        CPM_OFF2ON,
        CPM_WARMRST2ON,
        CPM_DBGRECOV2ON   : nxt_idle_pstate[4:0] =                 {cpm_tstate_q[1:0]   , IDLE_C_RUN};

        CPM_ON2WARMRST,
        CPM_ON2ON         : nxt_idle_pstate[4:0] = c_wfx         ? {idle_cur_pstate[4:3] , IDLE_C_RUN}:
                                                                   {cpm_tstate_q[1:0]    , IDLE_C_RUN};
        CPM_WARMRST2ONINTRLCK,
        CPM_DBGRECOV,
        CPM_DBGRECOV2ONINTRLCK,
        CPM_ON2FULLRET,
        CPM_ON2OFFINTRLCK,
        CPM_ON2DBGRECOV,
        CPM_FUNCRET2FULLRET,
        CPM_FUNCRET2DBGRECOV,
        CPM_FULLRET,
        CPM_FULLRET2ON,
        CPM_FULLRET2FUNCRET,
        CPM_FULLRET2DBGRECOV,
        CPM_EMU,
        CPM_EMU2ONINTRLCK,
        CPM_EMU2OFFINTRLCK,
        CPM_EMU2DBGRECOV,
        CPM_WARMRST,
        CPM_WARMRST2DBGRECOV,
        CPM_OFF,
        CPM_OFF2ONINTRLCK,
        CPM_OFF2DBGRECOV  : nxt_idle_pstate[4:0] = idle_cur_pstate[4:0];
        default           : nxt_idle_pstate[4:0] = {5{1'bx}};
      endcase
    end

    assign  nxt_idle_pstate_masked[4:0] =  nxt_idle_pstate[4:0] & ((NUM_THREADS == 2) ? 5'b11111 : 5'b00111);

    assign idle_pch_stable  = ~idle_preq & ~cpu_sys_idle_paccept_sync & ~cpu_sys_idle_pdeny_sync;   
    assign idle_pch_success = idle_pch_stable & idle_paccept_dly;   
    assign idle_pch_failure = idle_pch_stable & idle_pdeny_dly;     

    assign idle_pch_stable_dly = idle_pch_stable & ~idle_paccept_dly & ~idle_pdeny_dly;


    assign nxt_idle_preq   = (idle_preq | set_nxt_idle_preq) & clear_nxt_idle_preq;

    assign set_nxt_idle_preq =
      (idle_pch_stable_dly &
      (nxt_idle_pstate_masked[4:0] != idle_cur_pstate[4:0]) &
      ~cpm_blankack);
    assign clear_nxt_idle_preq =
      ~(cpu_sys_idle_paccept_sync|cpu_sys_idle_pdeny_sync);


    assign idle_pch_clken = nxt_idle_preq             |
                            idle_preq                 |
                            cpu_sys_idle_paccept_sync |
                            cpu_sys_idle_pdeny_sync   |
                            idle_paccept_dly          |
                            idle_pdeny_dly            |
                            idle_reset_req            |
                            set_idle_reset_req;


    assign idle_paccept_dly_dbgr = cpu_sys_idle_paccept_sync & ~idle_reset_req;
    assign idle_pdeny_dly_dbgr   = cpu_sys_idle_pdeny_sync & ~idle_reset_req;
    assign idle_preq_dbgr        = nxt_idle_preq & ~idle_reset_req;


    always_ff @(posedge periphclk or negedge nsysporeset)
      if (~nsysporeset) begin
        idle_paccept_dly  <= 1'b0;
        idle_pdeny_dly    <= 1'b0;
        idle_preq         <= 1'b0;
      end else if (idle_pch_clken)
    begin
      idle_paccept_dly  <= idle_paccept_dly_dbgr;
      idle_pdeny_dly    <= idle_pdeny_dly_dbgr;
      idle_preq         <= idle_preq_dbgr;
    end

    always_ff @(posedge periphclk or negedge nsysporeset)
      if (~nsysporeset)
        idle_pstate[4:0]  <= {2'b00,IDLE_C_OFF};
      else if (nxt_idle_preq & ~idle_preq)
        idle_pstate[4:0]  <= nxt_idle_pstate_masked[4:0];


    assign idle_cur_pstate_clken = (idle_preq & cpu_sys_idle_paccept_sync)|idle_reset_req;
    assign idle_cur_pstate_dbgr[4:0] = idle_reset_req ?  {2'b00,IDLE_C_EMU} :  idle_pstate[4:0];

    always_ff @(posedge periphclk or negedge nsysporeset)
      if (~nsysporeset)
        idle_cur_pstate[4:0]  <= {2'b00,IDLE_C_OFF};
      else if (idle_cur_pstate_clken)
        idle_cur_pstate[4:0]  <= idle_cur_pstate_dbgr[4:0];

    assign c_wfi       = idle_cur_pstate[2:1] == IDLE_C_WFI;
    assign c_wfe       = idle_cur_pstate[2:1] == IDLE_C_WFE;
    assign c_run       = idle_cur_pstate[2:0] == IDLE_C_RUN;
    assign c_run_nochi = idle_cur_pstate[2:0] == IDLE_C_RUN_NOCHI;
    assign c_emu       = idle_cur_pstate[2:0] == IDLE_C_EMU;
    assign c_off       = idle_cur_pstate[2:0] == IDLE_C_OFF;

    assign c_wfx = c_wfi|c_wfe;

    assign cpm_block_event = c_wfx | (((idle_pstate[2:1] == IDLE_C_WFI) | (idle_pstate[2:1] == IDLE_C_WFE)) & idle_preq);

    assign cur_idle_tstate[1:0] = idle_cur_pstate[4:3];

    assign blk_neon   = cpm_fsm_on2funcret;        
    assign unblk_neon = cpm_fsm_funcret2on|        
                        cpm_fsm_funcret2dbgrecov ; 

    assign neon_qch_run       =  (vpu_fsm == VPU_IDLE); 
    assign neon_qch_stopped   =  (vpu_fsm == VPU_REQ);  

    always_comb
    begin
      case( vpu_fsm )
        VPU_IDLE : begin
          vpu_fsm_ns         = blk_neon   ? VPU_REQ : VPU_IDLE;
        end
        VPU_REQ  :begin
          vpu_fsm_ns         = unblk_neon ? VPU_IDLE: VPU_REQ;
        end
        default  :begin
          vpu_fsm_ns         = vpu_fsm_t'('x);
        end
      endcase
    end

    assign neon_qch_clken =  (blk_neon | unblk_neon) | idle_reset_req;
    assign vpu_fsm_dbgr   = idle_reset_req ? VPU_IDLE : vpu_fsm_ns;

    always_ff @(posedge periphclk or negedge nsysporeset) begin
      if (~nsysporeset)
        vpu_fsm <= VPU_IDLE;
      else if (neon_qch_clken)
        vpu_fsm <= vpu_fsm_dbgr;
    end


    assign nxt_cb_coreonreq = (cb_coreonreq |cpm_fsm_off2onintrlck | cpm_fsm_dbgr2onintrlck) &
                              ~(cpm_fsm_on2offintrlck | cpm_fsm_emu2offintrlck);

    always_ff @(posedge cpm_clk or negedge nsysporeset)
      if (~nsysporeset)
        cb_coreonreq         <= 1'b0;
      else
        cb_coreonreq         <= nxt_cb_coreonreq;
    assign wfx_qstate_run = cpu_sys_wfx_qstate_run_sync & (c_wfi | c_wfe | c_off);

    assign nxt_cpm_archcgen  = c_run | c_run_nochi | c_emu |   
                               idle_pch_clken |                
                               static_config_entry |           
                               wfx_qstate_run  |               
                               idle_reset_active;              

    always_ff @(posedge periphclk or negedge nsysporeset)
      if (~nsysporeset)
        cpm_archcgen      <= 1'b0;     
      else
        cpm_archcgen      <= nxt_cpm_archcgen;

    assign clamp_last_clken = cpm_archcgen |
                              (cmpx_fwd_cur_pstate != CMPX_SYS_FULLRET);

    perseus_cell_clkgate u_clamp_last_rcg(
      .clk         (periphclk         ),
      .enable_i    (clamp_last_clken  ),
      .dftcgen     (sys_dftcgen       ),
      .clk_gated   (clamp_last_clk    ));

    generate
      for (genvar i=0 ; i < NUM_THREADS ; i=i+1) begin: g_i

      perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_idle_wfireqn_sync
      (
        .clk     (clamp_last_clk),
        .reset_n (nsysporeset),
        .din_i   (cpu_sys_idle_wfireqn[i]),
        .dout_o  (cpu_sys_idle_wfireqn_sync[i])
        );

      perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_idle_wfereq_sync
      (
        .clk     (clamp_last_clk),
        .reset_n (nsysporeset),
        .din_i   (cpu_sys_idle_wfereq[i]),
        .dout_o  (cpu_sys_idle_wfereq_sync[i])
        );

    end
    endgenerate

    perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_faultirq_sync
    (
      .clk     (clamp_last_clk),
      .reset_n (nsysporeset),
      .din_i   (cpu_sys_faultirq),
      .dout_o  (cpu_sys_faultirq_sync)
      );

    perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_errirq_sync
    (
      .clk     (clamp_last_clk),
      .reset_n (nsysporeset),
      .din_i   (cpu_sys_errirq),
      .dout_o  (cpu_sys_errirq_sync)
      );

    perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_idle_reset_ack_sync
    (
      .clk     (clamp_last_clk),
      .reset_n (nsysporeset),
      .din_i   (cpu_sys_idle_reset_ack),
      .dout_o  (cpu_sys_idle_reset_ack_sync)
      );

    perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_idle_dbgnopwrdwn_sync
    (
      .clk     (clamp_last_clk),
      .reset_n (nsysporeset),
      .din_i   (cpu_sys_idle_dbgnopwrdwn),
      .dout_o  (cpu_sys_idle_dbgnopwrdwn_sync)
      );


    perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_crg_reset_sync_done_sync
    (
      .clk     (clamp_last_clk),
      .reset_n (nsysreset),      
      .din_i   (crg_reset_sync_done),
      .dout_o  (crg_reset_sync_done_sync)
      );

    perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_idle_pdeny_sync
    (
      .clk     (clamp_last_clk),
      .reset_n (nsysporeset),
      .din_i   (cpu_sys_idle_pdeny),
      .dout_o  (cpu_sys_idle_pdeny_sync)
      );

    perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_idle_paccept_sync
    (
      .clk     (clamp_last_clk),
      .reset_n (nsysporeset),
      .din_i   (cpu_sys_idle_paccept),
      .dout_o  (cpu_sys_idle_paccept_sync)
      );

    perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_idle_pactive_run_sync
    (
      .clk     (clamp_last_clk),
      .reset_n (nsysporeset),
      .din_i   (cpu_sys_idle_pactive_run),
      .dout_o  (cpu_sys_idle_pactive_run_sync)
      );

    perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_wfx_qstate_run_sync
    (
      .clk     (clamp_last_clk),
      .reset_n (nsysporeset),
      .din_i   (cpu_sys_wfx_qstate_run),
      .dout_o  (cpu_sys_wfx_qstate_run_sync)
      );


    assign cb_nfaultirq                    = ~cpu_sys_faultirq_sync;
    assign cb_nerrirq                      = ~cpu_sys_errirq_sync;
    assign idle_wfireq[NUM_THREADS-1:0]    = ~cpu_sys_idle_wfireqn_sync[NUM_THREADS-1:0];
    assign idle_wfereq[NUM_THREADS-1:0]    =  cpu_sys_idle_wfereq_sync[NUM_THREADS-1:0];

    assign idle_wfireq_int[NUM_THREADS-1:0] = ~cpu_sys_idle_wfireqn_sync[NUM_THREADS-1:0] & ~{NUM_THREADS{corepreq_stall_snp}};
    assign idle_wfereq_int[NUM_THREADS-1:0] =  cpu_sys_idle_wfereq_sync[NUM_THREADS-1:0] &  ~{NUM_THREADS{corepreq_stall_snp}};
    assign idle_wfereq_cmpx                 =  |idle_wfereq_int;

    generate if (NUM_THREADS == 2) begin: g_cb_timer_reset
      for (genvar i=0 ; i < NUM_THREADS ; i=i+1) begin: g_i
        perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_timer_reset_reqn_sync
        (
          .clk     (periphclk),
          .reset_n (nsysporeset),
          .din_i   (cpu_sys_timer_reset_reqn[i]),
          .dout_o  (cpu_sys_timer_reset_reqn_sync[i])
          );
      end

      always_ff @(posedge periphclk or negedge nsysporeset)
        if(~nsysporeset)
          sys_cpu_timer_reset_ackn[1:0]  <= 2'b00;
        else if(cpm_archcgen)
          sys_cpu_timer_reset_ackn[1:0]  <= cpu_sys_timer_reset_reqn_sync[1:0];

      assign cpm_tmresetreq[1:0]  = (~cpu_sys_timer_reset_reqn_sync[1:0] & sys_cpu_timer_reset_ackn[1:0]) | sysreset_core_logical;
    end else begin: g_cb_timer_reset_tieoffs
      assign sys_cpu_timer_reset_ackn[0]      = 1'b0;
      assign cpu_sys_timer_reset_reqn_sync[0] = 1'b0;
      assign cpm_tmresetreq[0]                = sysreset_core_logical;
    end
    endgenerate


    assign idle_reset_asserted = idle_reset_req & cpu_sys_idle_reset_ack_sync;

    assign idle_reset_active = idle_reset_req | cpu_sys_idle_reset_ack_sync;


    assign set_idle_reset_req  = cpm_fsm_on2dbgrecov | cpm_fsm_funcret2dbgrecov | cpm_fsm_fullret2dbgrecov | cpm_fsm_on2warmrst;
    assign nxt_idle_reset_req  = (set_idle_reset_req |  idle_reset_req) & ~(cpm_fsm_dbgr2onintrlck | cpm_fsm_warmrst2onintrlck);

    always_ff @(posedge periphclk or negedge nsysporeset)
      if (~nsysporeset)
        idle_reset_req      <= 1'b0;
      else
        idle_reset_req      <= nxt_idle_reset_req;

    assign cb_coreinstrrun[NUM_THREADS-1:0] = ~(idle_wfireq[NUM_THREADS-1:0]|idle_wfereq[NUM_THREADS-1:0]);

    assign cb_corepdeny        = cpm_pdeny;
    assign cb_corepaccept      = cpm_paccept;
    assign cb_corepactive[17:0]= { cpm_tactive[1],
      cpm_tactive[0],  
      {7{1'b0}},
      cpm_pactive[3],  
      cpm_pactive[2],  
      1'b0,
      cpm_pactive[1],  
      3'b000,
      cpm_pactive[0],  
      1'b0 };          

    assign sys_cpu_idle_preq          = idle_preq;
    assign sys_cpu_idle_pstate[4:0]   = idle_pstate[4:0];
    assign sys_cpu_idle_reset_req     = idle_reset_req;
    assign nochi_request = (crg_blankreq_sync&(c_run|c_run_nochi));
    assign cpm_blankack  = crg_blankreq_sync &
                           idle_pch_stable   &
                           (idle_cur_pstate[2:0] != IDLE_C_RUN);


endmodule
