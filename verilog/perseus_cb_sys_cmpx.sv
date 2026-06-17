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

module perseus_cb_sys_cmpx
  import perseus_cb_pkg::*;
#(
  parameter CMPXABLE       = 0,
  parameter VPU_RESET_EN   = 0,
  parameter NUM_CMPXCORES  = 1,
  parameter NUM_THREADS    = 1,
  parameter ADVSIMD_RET_EN = 1,
  parameter SYNC_LEVELS    = 2
)
(
  input wire logic clk,         
  input wire logic reset_n,     
  input wire logic poreset_n,   
  input wire logic [NUM_CMPXCORES-1:0]           sysreset_core_logical,  
  input wire logic [NUM_CMPXCORES-1:0]           sysporeset_core_logical,

  input wire logic dftcgen_i,
  input wire logic mbistreq_i,
  input wire logic force_rcg_enable_i,

  input wire logic                               sys_core0preq_i,
  input wire core_pstate_t                       sys_core0pstate_i,
  output     logic                               cb_core0pdeny_o,
  output     logic                               cb_core0paccept_o,
  output     logic    [17:0]                     cb_core0pactive_o,

  input wire logic                               sys_core1preq_i,
  input wire core_pstate_t                       sys_core1pstate_i,
  output     logic                               cb_core1pdeny_o,
  output     logic                               cb_core1paccept_o,
  output     logic    [17:0]                     cb_core1pactive_o,

  input  wire logic                              sys_complexclkqreqn_i,
  output      logic                              cb_complexclkqacceptn_o,
  output      logic                              cb_complexclkqdeny_o,
  output      logic                              cb_complexclkqactive_o,

  input  wire logic                              sys_core0clkqreqn_i,
  output      logic                              cb_core0clkqacceptn_o,
  output      logic                              cb_core0clkqdeny_o,
  output      logic                              cb_core0clkqactive_o,

  input  wire logic                              sys_core1clkqreqn_i,
  output      logic                              cb_core1clkqacceptn_o,
  output      logic                              cb_core1clkqdeny_o,
  output      logic                              cb_core1clkqactive_o,

  input wire logic                               cpu_sys_vpu_qaccept_i,
  input wire logic                               cpu_sys_vpu_qdeny_i,
  input wire logic                               vpu_qactive_i,
  output     logic                               sys_cpu_vpu_qreq_o,

  output     logic                               nvpureset_int_o,

  input wire logic         [NUM_CMPXCORES-1:0]   cpu_sys_idle_pdeny_i,
  input wire logic         [NUM_CMPXCORES-1:0]   cpu_sys_idle_paccept_i,
  output     logic         [NUM_CMPXCORES-1:0]   sys_cpu_idle_preq_o,
  output     cpu_pstate_t  [NUM_CMPXCORES-1:0]   sys_cpu_idle_pstate_o,

  input wire logic    [NUM_CMPXCORES-1:0]        cpu_sys_idle_pactive_run_i,
  input wire logic    [NUM_CMPXCORES-1:0]        cpu_sys_idle_pactive_warmrst_i,
  input wire logic    [NUM_CMPXCORES-1:0]        cpu_sys_idle_dbgnopwrdwn_i,
  input wire logic    [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cpu_sys_idle_wfireqn_i,
  input wire logic    [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cpu_sys_idle_wfereq_i,
  input wire logic    [NUM_CMPXCORES-1:0]        cpu_sys_wfx_qstate_run_i,

  input wire logic                               cpu_sys_syscoreq_i,
  output     logic                               cmpx_syscoreq_o,

  input wire logic    [NUM_CMPXCORES-1:0]        cpu_sys_idle_reset_ack_i,
  output     logic    [NUM_CMPXCORES-1:0]        sys_cpu_idle_reset_req_o,

  input wire logic    [NUM_CMPXCORES-1:0][31:0]  tm0_pwr_ctlr_i,
  input wire logic    [NUM_CMPXCORES-1:0][31:0]  tm1_pwr_ctlr_i,
  input wire logic    [NUM_CMPXCORES-1:0]        tm_simd_ret_ctrl_change_i,
  input wire logic    [NUM_CMPXCORES-1:0]        tm_legacy_irq_wakeup_i,

  input wire logic                               axistream_cpu_wakeup_i, 
  input wire logic                               chi_cpu_wakeup_i,       
  input wire logic   [NUM_CMPXCORES-1:0]         event_cpu_wakeup_i,

  output     logic     [NUM_CMPXCORES-1:0]       wfx_ret_allowed_o,
  output     logic     [NUM_CMPXCORES-1:0]       cpm_block_event_o,

  input wire logic     [NUM_CMPXCORES-1:0]       crg_reset_sync_done_i,
  input wire logic                               vpureset_sync_done_i,

  input wire logic                               crg_blankreq,
  output     logic                               cmpx_blankack,

  input wire logic     [10:0]                    tm_cntvalueb_i,

  output     logic                               sys_cpu_discacheinvld_o,

  output     logic     [NUM_CMPXCORES-1:0]       cpm_archcgen_o,
  output     logic                               cpm_archcmpxcgen_o,

  output     logic     [NUM_CMPXCORES-1:0]       ncorereset_int_o,

  output     logic     [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cpm_tmresetreq_o,

  input wire logic     [NUM_CMPXCORES-1:0]                  cpu_sys_corefaultirq_i,
  input wire logic     [NUM_CMPXCORES-1:0]                  cpu_sys_coreerrirq_i,
  input wire logic                                          cpu_sys_complexfaultirq_i,
  input wire logic                                          cpu_sys_complexerrirq_i,

  output     logic     [NUM_CMPXCORES-1:0]                  cb_ncorefaultirq_o,
  output     logic     [NUM_CMPXCORES-1:0]                  cb_ncoreerrirq_o,
  output     logic                                          cb_ncomplexfaultirq_o,
  output     logic                                          cb_ncomplexerrirq_o,

  input wire logic     [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cpu_sys_timer_reset_reqn_i,
  output     logic     [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] sys_cpu_timer_reset_ackn_o,

  output     logic     [NUM_CMPXCORES-1:0][NUM_THREADS-1:0] cb_coreinstrrun_o,

  output     logic     [NUM_CMPXCORES-1:0]                  cpm_axist_off_noret,
  output     logic     [NUM_CMPXCORES-1:0]                  cpm_axist_semioff_noret,

  output     logic                                          cpm_chi_powerdown
);
  localparam INCR = 1;
  localparam MAX = NUM_CMPXCORES - 1;
  localparam LOG_CMPXCORES = ((NUM_CMPXCORES>1) ? $clog2(NUM_CMPXCORES) : 1);
  localparam SYS_CMPX_PSTATE_W = $bits(cpm_pstate_1hot_t);
  localparam CPU_CMPX_PSTATE_W = $bits(idle_pstate_1hot_t);

  logic                                                   clamp_last_clk;
  logic                                                   clamp_last_clken;
  logic                                                   hold_sharedclk;
  logic                                                   next_hold_sharedclk;
  logic                                                   mbistreq_sync;
  logic              [NUM_CMPXCORES-1:0]                  sys_corepreq;
  core_pstate_t      [NUM_CMPXCORES-1:0]                  sys_corepstate;
  logic              [NUM_CMPXCORES-1:0]                  cb_corepdeny;
  logic              [NUM_CMPXCORES-1:0]                  cb_corepaccept;
  logic              [NUM_CMPXCORES-1:0][17:0]            cb_corepactive;
  logic              [NUM_CMPXCORES-1:0]                  sys_cpu_discacheinvld;
  logic                                                   sys_cpu_discacheinvld_in;
  logic                                                   sys_cpu_discacheinvld_q;

  logic              [NUM_CMPXCORES-1:0]                  cpm_archcgen;
  logic              [NUM_CMPXCORES-1:0]                  cpm_archcgen_in;
  logic              [NUM_CMPXCORES-1:0]                  cpm_archcgen_q;
  logic                                                   cpm_archcmpxcgen_in;
  logic                                                   cpm_archcmpxcgen_q;

  logic              [NUM_CMPXCORES-1:0]                  sys_coreclkqreqn;
  logic              [NUM_CMPXCORES-1:0]                  cb_coreclkqacceptn;
  logic              [NUM_CMPXCORES-1:0]                  cb_coreclkqdeny;
  logic              [NUM_CMPXCORES-1:0]                  coreclkqactive_q;
  logic              [NUM_CMPXCORES-1:0]                  coreclkqactive_in;
  logic              [NUM_CMPXCORES-1:0]                  coreclkblock;
  logic                                                   complexclkqactive_q;
  logic                                                   complexclkqactive_in;
  logic                                                   complexclkblock;
  logic              [NUM_CMPXCORES-1:0]                  coreclkqactive_twice;

  logic              [NUM_CMPXCORES-1:0]                  corepreq_q;
  logic              [NUM_CMPXCORES-1:0]                  corepreq_masked;
  logic              [NUM_CMPXCORES-1:0]                  corepreq_mux;
  logic              [NUM_CMPXCORES-1:0]                  corepreq;
  logic              [NUM_CMPXCORES-1:0]                  corepaccept;
  logic              [NUM_CMPXCORES-1:0]                  corepdeny;
  logic              [NUM_CMPXCORES-1:0][17:0]            corepactive;
  core_pstate_t      [NUM_CMPXCORES-1:0]                  corepstate_q;
  core_pstate_t      [NUM_CMPXCORES-1:0]                  corepstate;
  logic              [NUM_CMPXCORES-1:0]                  corepstate_en;
  logic                                                   rr_counter_en;
  logic              [LOG_CMPXCORES-1:0]                  next_rr_counter;
  logic              [LOG_CMPXCORES-1:0]                  rr_counter_q;
  logic              [NUM_CMPXCORES-1:0]                  preq_1hot;
  logic              [NUM_CMPXCORES-1:0]                  preq_1hot_q;
  logic              [NUM_CMPXCORES-1:0]                  preq_1hot_in;

  cpm_pstate_t       [NUM_CMPXCORES-1:0]                  cpm_cur_pstate;
  cpm_pstate_t       [NUM_CMPXCORES-1:0]                  cpm_next_pstate;
  cpm_pstate_1hot_t  [NUM_CMPXCORES-1:0]                  next_preq_pstate;
  cpm_pstate_1hot_t  [NUM_CMPXCORES-1:0]                  next_cpm_pstate;
  cpm_pstate_1hot_t  [NUM_CMPXCORES-1:0]                  cur_cpm_pstate;
  cpm_pstate_1hot_t                                       next_cmpx_pstate;
  cpm_pstate_1hot_t                                       cur_cmpx_pstate;
  logic              [NUM_CMPXCORES-1:0]                  next_cmpx_pstate_slice[SYS_CMPX_PSTATE_W-1:0];
  logic              [NUM_CMPXCORES-1:0]                  cur_cmpx_pstate_slice[SYS_CMPX_PSTATE_W-1:0];
  logic              [SYS_CMPX_PSTATE_W-1:0]              auto_next_cmpx_pstate;
  logic              [SYS_CMPX_PSTATE_W-1:0]              auto_cur_cmpx_pstate;
  idle_pstate_1hot_t [NUM_CMPXCORES-1:0]                  cur_idle_pstate;
  logic              [CPU_CMPX_PSTATE_W-1:0]              auto_cur_cpu_cmpx_pstate;
  logic              [CPU_CMPX_PSTATE_W-1:0]              auto_next_cpu_cmpx_pstate;
  idle_pstate_1hot_t                                      cur_cpu_cmpx_pstate;
  cpu_pstate_t       [NUM_CMPXCORES-1:0]                  idle_cur_pstate;

  logic              [NUM_CMPXCORES-1:0]                  sys_cpu_idle_preq;
  cpu_pstate_t       [NUM_CMPXCORES-1:0]                  sys_cpu_idle_pstate;
  logic              [NUM_CMPXCORES-1:0]                  cpu_sys_idle_pdeny;
  logic              [NUM_CMPXCORES-1:0]                  cpu_sys_idle_paccept;

  cmpx_sys_fsm_t                                          cmpx_fsm;
  cmpx_sys_fsm_t                                          next_cmpx_fsm;
  logic                                                   cmpx_fsm_clken;
  logic                                                   cmpx_preq;
  logic                                                   cmpx_pch_req;
  logic                                                   cmpx_pch_stable;
  logic                                                   cmpx_pch_corepaccept;
  logic                                                   cmpx_pch_corepdeny;
  logic              [NUM_CMPXCORES-1:0]                  cpm_funcret_allowed;
  logic                                                   cmpx_funcret_allowed;
  logic              [NUM_CMPXCORES-1:0]                  cmpx_funcret_allowed_core;
  logic              [NUM_CMPXCORES-1:0]                  cmpx_funcret_enabled_core;

  logic                                                   blk_vpu;
  logic                                                   unblk_vpu;
  logic                                                   vpu_qch_run;
  logic                                                   vpu_qch_run_q;
  logic                                                   vpu_qch_stopped;
  logic                                                   vpu_qch_denied;
  logic                                                   vpu_denial_complete;
  vpu_fsm_t                                               next_vpu_fsm;
  vpu_fsm_t                                               vpu_fsm;
  logic                                                   vpu_qch_clken;
  logic                                                   sys_cpu_vpu_qreq_ns;
  logic                                                   cpu_sys_vpu_qaccept_sync;
  logic                                                   cpu_sys_vpu_qdeny_sync;
  logic                                                   sys_cpu_vpu_qreq;

  logic              [NUM_CMPXCORES-1:0]                  sys_wfx_wakeup;
  logic              [NUM_CMPXCORES-1:0]                  sys_wfx_cg_wakeup;
  logic              [NUM_CMPXCORES-1:0]                  sys_wfx_ret_wakeup;
  logic                                                   on2funcret;
  logic                                                   on2funcret_q;
  logic                                                   next_on2funcret;
  logic                                                   funcret2on;
  logic                                                   idle2blkvpu;
  logic                                                   idle2unblkvpu;
  logic                                                   idle2forward;
  logic              [NUM_CMPXCORES-1:0]                  next_cmpx_paccept;
  logic              [NUM_CMPXCORES-1:0]                  next_cmpx_pdeny;
  logic              [NUM_CMPXCORES-1:0]                  set_cmpx_paccept;
  logic              [NUM_CMPXCORES-1:0]                  set_cmpx_pdeny;
  logic              [NUM_CMPXCORES-1:0]                  cmpx_paccept_q;
  logic              [NUM_CMPXCORES-1:0]                  cmpx_pdeny_q;
  logic                                                   cmpx_accept_1;
  logic                                                   cmpx_deny_1;
  logic                                                   cmpx_deny_2;
  logic                                                   cmpx_deny_3;
  logic                                                   cmpx_deny_4;
  logic                                                   cmpx_deny_5;
  logic              [NUM_CMPXCORES-1:0]                  cmpx_funcret_deny;
  logic              [NUM_CMPXCORES-1:0]                  cpm_legal_requests;
  logic              [NUM_CMPXCORES-1:0]                  dbgrecov_mode_deny;
  logic                                                   dbgrecov_clken;
  logic              [NUM_CMPXCORES-1:0]                  dbgrecov_req;
  logic              [NUM_CMPXCORES-1:0]                  dbgrecov_req_masked;
  dbgrecov_fsm_t                                          dbgrecov_fsm;
  dbgrecov_fsm_t                                          next_dbgrecov_fsm;
  logic              [NUM_CMPXCORES-1:0]                  cpm_dbgrecov_exit;
  logic              [NUM_CMPXCORES-1:0]                  cpm_dbgrecov_entry;
  logic              [NUM_CMPXCORES-1:0]                  cpm_pstate_off;
  logic              [NUM_CMPXCORES-1:0]                  cpm_pstate_emuoff;
  logic              [NUM_CMPXCORES-1:0]                  cpm_pstate_dbgrecov;
  logic              [NUM_CMPXCORES-1:0]                  idle_reset_req;
  logic              [NUM_CMPXCORES-1:0]                  idle_reset_req_masked;
  logic                                                   axistream_cpu_wakeup_sync;
  logic                                                   chi_cpu_wakeup_sync;
  logic                                                   cpu_sys_complexfaultirq_sync;
  logic                                                   cpu_sys_complexerrirq_sync;
  logic                                                   cpu_sys_syscoreq_sync;
  logic              [NUM_CMPXCORES-1:0]                  corepreq_pwrdn;       
  logic              [NUM_CMPXCORES-1:0]                  corepreq_pwrup;       
  logic              [NUM_CMPXCORES-1:0]                  warmrst_force_cpm_on;  
  logic              [NUM_CMPXCORES-1:0]                  stalled_requests;     
  logic              [NUM_CMPXCORES-1:0]                  corepreq_stall_snp;   
  logic              [NUM_CMPXCORES-1:0]                  pwrdn_entry_vld;      
  logic              [NUM_CMPXCORES-1:0]                  pwrdn_wfx;            
  logic              [NUM_CMPXCORES-1:0]                  pwrdn_wfx_snp;        
  logic                                                   neon_qch_run;
  logic                                                   neon_qch_stopped;
  logic                                                   nvpureset_int;
  logic                                                   nvpureset_nxt;
  logic                                                   set_nvpureset;
  logic                                                   clr_nvpureset;
  logic              [NUM_CMPXCORES-1:0]                  idle_wfereq_cmpx;
  logic              [NUM_CMPXCORES-1:0]                  cpm_blankack;
  logic                                                   next_cmpx_blankack;
  logic                                                   crg_blankreq_sync;

  logic                                                   cpm_chi_powerdown_ns;


  for( genvar core=0; core < NUM_CMPXCORES; core++ ) begin:g_core_cpm
    perseus_cb_sys_cpm #(
      .CMPXABLE       ( CMPXABLE ),
      .ADVSIMD_RET_EN ( ADVSIMD_RET_EN ),
      .SYNC_LEVELS    ( SYNC_LEVELS ),
      .NUM_THREADS    ( NUM_THREADS )
    ) u_cpm (
      .periphclk                    ( clk       ), 
      .nsysreset                    ( reset_n   ), 
      .nsysporeset                  ( poreset_n ), 
      .sys_dftcgen                  ( dftcgen_i          ), 
      .force_rcg_enable             ( force_rcg_enable_i ), 

      .ncorereset_int               ( ncorereset_int_o[core]            ), 
      .cpm_tmresetreq               ( cpm_tmresetreq_o[core]            ), 
      .crg_reset_sync_done          ( crg_reset_sync_done_i[core]       ), 
      .vpureset_sync_done           ( vpureset_sync_done_i              ), 

      .crg_blankreq_sync            ( crg_blankreq_sync                 ), 
      .cpm_blankack                 ( cpm_blankack[core]                ), 

      .sysreset_core_logical        ( sysreset_core_logical[core]       ), 
      .sysporeset_core_logical      ( sysporeset_core_logical[core]     ), 
      .sys_cpu_idle_reset_req       ( idle_reset_req[core]              ), 
      .cpu_sys_idle_reset_ack       ( cpu_sys_idle_reset_ack_i[core]    ), 
      .cpu_sys_timer_reset_reqn     ( cpu_sys_timer_reset_reqn_i[core]  ), 
      .sys_cpu_timer_reset_ackn     ( sys_cpu_timer_reset_ackn_o[core]  ), 

      .sys_wfx_wakeup               ( sys_wfx_wakeup[core]           ),
      .neon_qactive                 ( vpu_qactive_i                  ), 

      .sys_corepreq                 ( corepreq      [core]      ), 
      .sys_corepstate               ( corepstate    [core]      ), 
      .cb_corepaccept               ( corepaccept   [core]      ), 
      .cb_corepdeny                 ( corepdeny     [core]      ), 
      .cb_corepactive               ( corepactive   [core]      ), 
      .cpm_cur_pstate               ( cpm_cur_pstate[core]      ), 
      .cpm_archcgen                 ( cpm_archcgen  [core]      ), 
      .cpm_funcret_allowed          ( cpm_funcret_allowed[core] ), 

      .cb_nerrirq                   ( cb_ncoreerrirq_o[core]       ),
      .cb_nfaultirq                 ( cb_ncorefaultirq_o[core]     ),
      .cpu_sys_errirq               ( cpu_sys_coreerrirq_i[core]   ),
      .cpu_sys_faultirq             ( cpu_sys_corefaultirq_i[core] ),
      .cpu_sys_complexerrirq_sync   ( cpu_sys_complexerrirq_sync   ),
      .cpu_sys_complexfaultirq_sync ( cpu_sys_complexfaultirq_sync ),

      .cmpx_fwd_cur_pstate          ( cur_cmpx_pstate              ),
      .corepreq_stall_snp           ( corepreq_stall_snp[core]     ),
      .pwrdn_entry_vld              ( pwrdn_entry_vld[core]        ),
      .warmrst_force_cpm_on         ( warmrst_force_cpm_on[core]   ),
      .idle_cur_pstate              ( idle_cur_pstate[core]        ),
      .idle_wfereq_cmpx             ( idle_wfereq_cmpx[core]       ),

      .sys_cpu_idle_preq            ( sys_cpu_idle_preq[core]              ), 
      .sys_cpu_idle_pstate          ( sys_cpu_idle_pstate[core]            ), 
      .cpu_sys_idle_paccept         ( cpu_sys_idle_paccept[core]           ), 
      .cpu_sys_idle_pdeny           ( cpu_sys_idle_pdeny[core]             ), 
      .cpu_sys_idle_pactive_run     ( cpu_sys_idle_pactive_run_i[core]     ), 
      .cpu_sys_idle_pactive_warmrst ( cpu_sys_idle_pactive_warmrst_i[core] ), 
      .cpu_sys_idle_wfereq          ( cpu_sys_idle_wfereq_i[core]          ), 
      .cpu_sys_idle_wfireqn         ( cpu_sys_idle_wfireqn_i[core]         ), 
      .cpu_sys_idle_dbgnopwrdwn     ( cpu_sys_idle_dbgnopwrdwn_i[core]     ), 
      .cpu_sys_wfx_qstate_run       ( cpu_sys_wfx_qstate_run_i[core]       ), 
      .sys_cpu_discacheinvld        ( sys_cpu_discacheinvld[core]    ), 

      .tm0_pwr_ctlr                 ( tm0_pwr_ctlr_i[core][31:0]     ), 
      .tm1_pwr_ctlr                 ( tm1_pwr_ctlr_i[core][31:0]     ), 
      .tm_cntvalueb                 ( tm_cntvalueb_i[10:0]           ), 
      .tm_simd_ret_ctrl_change      ( tm_simd_ret_ctrl_change_i[core]), 
      .cb_coreinstrrun              ( cb_coreinstrrun_o[core]        ), 
      .wfx_ret_allowed              ( wfx_ret_allowed_o[core]        ), 
      .cpm_block_event              ( cpm_block_event_o[core]        ), 
      .cpm_axist_off_noret          ( cpm_axist_off_noret[core]      ), 
      .cpm_axist_semioff_noret      ( cpm_axist_semioff_noret[core]  )  
    ); 
  end 

  assign cpm_chi_powerdown_ns = (next_cmpx_pstate == CMPX_SYS_OFF)      |
                                (next_cmpx_pstate == CMPX_SYS_EMUOFF);

  always_ff @(posedge clk or negedge poreset_n ) begin
    if( ~poreset_n )
      cpm_chi_powerdown <= 1'b1;
    else
      cpm_chi_powerdown <= cpm_chi_powerdown_ns;
  end


  assign cpu_sys_idle_pdeny    = cpu_sys_idle_pdeny_i;
  assign cpu_sys_idle_paccept  = cpu_sys_idle_paccept_i;
  assign sys_cpu_idle_preq_o   = sys_cpu_idle_preq ;
  assign sys_cpu_idle_pstate_o = sys_cpu_idle_pstate;

  assign sys_corepreq[0]         = sys_core0preq_i;
  assign sys_corepstate[0]       = sys_core0pstate_i;
  assign cb_core0pdeny_o         = cb_corepdeny[0];
  assign cb_core0paccept_o       = cb_corepaccept[0];
  assign cb_core0pactive_o[17:0] = cb_corepactive[0][17:0];

  assign sys_coreclkqreqn[0]     = sys_core0clkqreqn_i;
  assign cb_core0clkqacceptn_o   = cb_coreclkqacceptn[0];
  assign cb_core0clkqdeny_o      = cb_coreclkqdeny[0];
  assign cb_core0clkqactive_o    = coreclkqactive_q[0];

  if( NUM_CMPXCORES == 1 ) begin:g_single_ties
    assign cb_core1pdeny_o        = 1'b0;
    assign cb_core1paccept_o      = 1'b0;
    assign cb_core1pactive_o      = {18{1'b0}};

    assign cb_core1clkqacceptn_o   = 1'b1;
    assign cb_core1clkqdeny_o      = 1'b0;
    assign cb_core1clkqactive_o    = 1'b0;

  end else begin:g_multi_ties
    assign sys_corepreq[1]         = sys_core1preq_i;
    assign sys_corepstate[1]       = sys_core1pstate_i;
    assign cb_core1pdeny_o         = cb_corepdeny[1];
    assign cb_core1paccept_o       = cb_corepaccept[1];
    assign cb_core1pactive_o[17:0] = cb_corepactive[1][17:0];

    assign sys_coreclkqreqn[1]     = sys_core1clkqreqn_i;
    assign cb_core1clkqacceptn_o   = cb_coreclkqacceptn[1];
    assign cb_core1clkqdeny_o      = cb_coreclkqdeny[1];
    assign cb_core1clkqactive_o    = coreclkqactive_q[1];
  end





  always_ff @(posedge clk or negedge poreset_n ) begin
    if( ~poreset_n )
      corepreq_q[NUM_CMPXCORES-1:0] <= {NUM_CMPXCORES{1'b0}};
    else
      corepreq_q[NUM_CMPXCORES-1:0] <= sys_corepreq[NUM_CMPXCORES-1:0];
  end

  assign corepstate_en[NUM_CMPXCORES-1:0] = sys_corepreq [NUM_CMPXCORES-1:0] & ~corepreq_q[NUM_CMPXCORES-1:0];

  for( genvar core=0; core<NUM_CMPXCORES; core++ ) begin:g_corepstate
    always_ff @(posedge clk or negedge poreset_n ) begin
      if( ~poreset_n )
        corepstate_q[core] <= {$bits(core_pstate_t){1'b0}};
      else if(corepstate_en[core])
        corepstate_q[core] <= sys_corepstate[core];
    end
  end 

  if( NUM_CMPXCORES > 1 ) begin:g_arb_preq
    assign stalled_requests = corepreq_pwrdn | warmrst_force_cpm_on | corepreq_pwrup;
    for( genvar core=0; core<NUM_CMPXCORES; core++ ) begin:g_corepstate
      assign corepreq_pwrdn[core] = (corepreq_q[core] & (corepstate_q[core].pstate == CPM_P_OFF    & ((cur_cpm_pstate[core] == CMPX_SYS_ON) | (cur_cpm_pstate[core] == CMPX_SYS_EMUOFF)) |
                                                        (corepstate_q[core].pstate == CPM_P_EMUOFF &  (cur_cpm_pstate[core] == CMPX_SYS_ON) )));

      assign corepreq_pwrup[core] = corepreq_q[core] & (corepstate_q[core].pstate == CPM_P_ON      & ((cur_cpm_pstate[core] == CMPX_SYS_OFF) | (cur_cpm_pstate[core] == CMPX_SYS_EMUOFF)));

      assign pwrdn_wfx[core]  = (sys_cpu_idle_preq[core] & ((sys_cpu_idle_pstate[core][2:1] == IDLE_C_WFI) | (sys_cpu_idle_pstate[core][2:1] == IDLE_C_WFE))) |
                                                                (idle_cur_pstate[core][2:1] == IDLE_C_WFI) |     (idle_cur_pstate[core][2:1] == IDLE_C_WFE);


      assign corepreq_stall_snp[core] = |((stalled_requests) & ~({{(NUM_CMPXCORES-1){1'b0}}, 1'b1} << core));

      assign pwrdn_wfx_snp[core]  = |(pwrdn_wfx  & ~({{(NUM_CMPXCORES-1){1'b0}}, 1'b1} << core));

      assign pwrdn_entry_vld[core] = (~auto_cur_cmpx_pstate[2] & ~pwrdn_wfx_snp[core]);

      assign corepreq_masked[core] = (corepreq_pwrdn[core] | corepreq_pwrup[core]) ? (pwrdn_entry_vld[core]) : corepreq_q[core];
    end 

    assign rr_counter_en   = |( ~sys_corepreq[NUM_CMPXCORES-1:0] & corepreq_masked[NUM_CMPXCORES-1:0] );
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
      .requests_i   ( corepreq_masked ),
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
      assign corepreq_mux[core] =  preq_1hot_q[core] ? corepreq_q[core] : 1'b0;
    end
  end else begin:g_noarb_preq
    assign corepreq_mux[0] = corepreq_q[0];
    assign preq_1hot_q [0] = corepreq_q[0];

    assign corepreq_stall_snp = '0;

    assign corepreq_masked  = '0;
    assign corepreq_pwrdn   = '0;
    assign corepreq_pwrup   = '0;
    assign pwrdn_entry_vld  = '1;
    assign pwrdn_wfx        = '0;
    assign pwrdn_wfx_snp    = '0;
    assign stalled_requests = '0;

    assign rr_counter_en   = 1'b0;
    assign next_rr_counter = {LOG_CMPXCORES{1'b0}};
    assign rr_counter_q    = {LOG_CMPXCORES{1'b0}};
    assign preq_1hot       = {NUM_CMPXCORES{1'b0}};
    assign preq_1hot_in    = {NUM_CMPXCORES{1'b0}};
  end


  for( genvar core=0; core<NUM_CMPXCORES; core++ ) begin:g_nxt_cpm_pstate
    always_comb begin
      case( corepstate_q[core].pstate )
        CPM_P_OFF     : next_preq_pstate[core] = CMPX_SYS_OFF;
        CPM_P_EMUOFF  : next_preq_pstate[core] = CMPX_SYS_EMUOFF;
        CPM_P_FULLRET : next_preq_pstate[core] = CMPX_SYS_FULLRET;
        CPM_P_FUNCRET : next_preq_pstate[core] = CMPX_SYS_FUNCRET;
        CPM_P_WARMRST : next_preq_pstate[core] = CMPX_SYS_ON;
        CPM_P_ON      : next_preq_pstate[core] = CMPX_SYS_ON;
        CPM_P_DBGRECOV: next_preq_pstate[core] = CMPX_SYS_DBGRECOV;
        default       : next_preq_pstate[core] = CMPX_SYS_INVALID;
      endcase
    end
    always_comb begin
      case( cpm_cur_pstate[core] )
        CPM_P_OFF     : cur_cpm_pstate[core] = CMPX_SYS_OFF;
        CPM_P_EMUOFF  : cur_cpm_pstate[core] = CMPX_SYS_EMUOFF;
        CPM_P_FULLRET : cur_cpm_pstate[core] = CMPX_SYS_FULLRET;
        CPM_P_FUNCRET : cur_cpm_pstate[core] = CMPX_SYS_FUNCRET;
        CPM_P_WARMRST : cur_cpm_pstate[core] = CMPX_SYS_ON;
        CPM_P_ON      : cur_cpm_pstate[core] = CMPX_SYS_ON;
        CPM_P_DBGRECOV: cur_cpm_pstate[core] = CMPX_SYS_DBGRECOV;
        default       : cur_cpm_pstate[core] = CMPX_SYS_INVALID;
      endcase
    end
    assign next_cpm_pstate   [core] = preq_1hot_q[core] ? next_preq_pstate[core]    : cur_cpm_pstate[core];
    assign cpm_next_pstate   [core] = preq_1hot_q[core] ? corepstate_q[core].pstate : cpm_cur_pstate[core];

    assign cpm_dbgrecov_entry[core] = preq_1hot_q[core] & (next_preq_pstate[core] == CMPX_SYS_DBGRECOV);

    assign cpm_dbgrecov_exit [core] = preq_1hot_q[core] & (next_preq_pstate[core] == CMPX_SYS_ON) &
                                                          (cur_cpm_pstate  [core] == CMPX_SYS_DBGRECOV);

    assign cpm_pstate_off     [core] = (cur_cpm_pstate[core] == CMPX_SYS_OFF);
    assign cpm_pstate_emuoff  [core] = (cur_cpm_pstate[core] == CMPX_SYS_EMUOFF);
    assign cpm_pstate_dbgrecov[core] = (cur_cpm_pstate[core] == CMPX_SYS_DBGRECOV);
  end

  for( genvar i=0; i<SYS_CMPX_PSTATE_W; i++ ) begin:g_next_cmpx_pstate_outer
    for( genvar j=0; j<NUM_CMPXCORES; j++ ) begin:g_next_cmpx_pstate_inner
      assign next_cmpx_pstate_slice[i][j] = next_cpm_pstate[j][i];
    end
    assign auto_next_cmpx_pstate[i] = (|next_cmpx_pstate_slice[i][NUM_CMPXCORES-1:0]);
  end

  for( genvar i=0; i<SYS_CMPX_PSTATE_W; i++ ) begin:g_cur_cmpx_pstate_outer
    for( genvar j=0; j<NUM_CMPXCORES; j++ ) begin:g_cur_cmpx_pstate_inner
      assign cur_cmpx_pstate_slice[i][j] = cur_cpm_pstate[j][i];
    end
    assign auto_cur_cmpx_pstate[i] = (|cur_cmpx_pstate_slice[i][NUM_CMPXCORES-1:0]);
  end

  always_comb begin
    case( auto_next_cmpx_pstate[SYS_CMPX_PSTATE_W-1:0] ) inside
      6'b1?????: next_cmpx_pstate = CMPX_SYS_DBGRECOV;
      6'b01????: next_cmpx_pstate = CMPX_SYS_ON;
      6'b001???: next_cmpx_pstate = CMPX_SYS_FUNCRET;
      6'b00011?: next_cmpx_pstate = CMPX_SYS_FUNCRET; 
      6'b00010?: next_cmpx_pstate = CMPX_SYS_FULLRET;
      6'b00001?: next_cmpx_pstate = CMPX_SYS_EMUOFF;
      6'b000001: next_cmpx_pstate = CMPX_SYS_OFF;
      default  : next_cmpx_pstate = CMPX_SYS_INVALID;
    endcase
  end

  always_comb begin
    case( auto_cur_cmpx_pstate[SYS_CMPX_PSTATE_W-1:0] ) inside
      6'b1?????: cur_cmpx_pstate = CMPX_SYS_DBGRECOV;
      6'b01????: cur_cmpx_pstate = CMPX_SYS_ON;
      6'b001???: cur_cmpx_pstate = CMPX_SYS_FUNCRET;
      6'b00011?: cur_cmpx_pstate = CMPX_SYS_FUNCRET; 
      6'b00010?: cur_cmpx_pstate = CMPX_SYS_FULLRET;
      6'b00001?: cur_cmpx_pstate = CMPX_SYS_EMUOFF;
      6'b000001: cur_cmpx_pstate = CMPX_SYS_OFF;
      default  : cur_cmpx_pstate = CMPX_SYS_INVALID;
    endcase
  end

  for( genvar core=0; core<NUM_CMPXCORES; core++) begin:g_cmpx_funcret_allowed
    assign cmpx_funcret_allowed_core[core] = (next_cpm_pstate[core] == CMPX_SYS_FUNCRET) |
                                             (next_cpm_pstate[core] == CMPX_SYS_FULLRET) |
                                             (next_cpm_pstate[core] == CMPX_SYS_EMUOFF)  |
                                             (next_cpm_pstate[core] == CMPX_SYS_OFF);
    assign cmpx_funcret_enabled_core[core] = (next_cpm_pstate[core] == CMPX_SYS_FUNCRET) |
                                             (next_cpm_pstate[core] == CMPX_SYS_FULLRET & ((VPU_RESET_EN == 1) ? 1'b1 : cpm_funcret_allowed));

  end
  assign cmpx_funcret_allowed = (&cmpx_funcret_allowed_core) & (|cmpx_funcret_enabled_core);

  assign cmpx_preq            = |corepreq_mux[NUM_CMPXCORES-1:0];
  assign cmpx_pch_req         =  cmpx_preq & ~(|cmpx_pdeny_q[NUM_CMPXCORES-1:0]) & ~(|cmpx_paccept_q[NUM_CMPXCORES-1:0]);
  assign cmpx_pch_stable      = ~cmpx_preq & ~(|cmpx_pdeny_q[NUM_CMPXCORES-1:0]) & ~(|cmpx_paccept_q[NUM_CMPXCORES-1:0]);
  assign cmpx_pch_corepaccept = |corepaccept[NUM_CMPXCORES-1:0];
  assign cmpx_pch_corepdeny   = |corepdeny  [NUM_CMPXCORES-1:0];

  assign neon_qch_stopped = (vpu_fsm == VPU_REQ);
  assign neon_qch_run     = (vpu_fsm == VPU_IDLE);

  assign on2funcret = (neon_qch_run & cmpx_funcret_allowed);

  assign funcret2on    = (neon_qch_stopped & ~cmpx_funcret_allowed) & ((next_cmpx_pstate == CMPX_SYS_DBGRECOV) | (next_cmpx_pstate == CMPX_SYS_ON));

  assign idle2blkvpu   = cmpx_pch_req & on2funcret & ~(|set_cmpx_pdeny);
  assign idle2unblkvpu = cmpx_pch_req & funcret2on & ~(|set_cmpx_pdeny);
  assign idle2forward  = cmpx_pch_req              & ~(|set_cmpx_pdeny);

  always_comb begin
    case( cmpx_fsm )
      CMPX_SYS_IDLE: begin
        next_cmpx_fsm   = idle2blkvpu   ? CMPX_SYS_BLKVPU   :
                          idle2unblkvpu ? CMPX_SYS_UNBLKVPU :
                                          CMPX_SYS_FORWARD;
        cmpx_fsm_clken  = ( idle2blkvpu | idle2unblkvpu | idle2forward );
      end
      CMPX_SYS_BLKVPU: begin
        next_cmpx_fsm   = vpu_qch_stopped ? CMPX_SYS_FORWARD : CMPX_SYS_IDLE;
        cmpx_fsm_clken  = (vpu_qch_stopped & ((VPU_RESET_EN == 1) ? ~vpureset_sync_done_i : 1'b1)) | vpu_denial_complete;
      end
      CMPX_SYS_UNBLKVPU: begin
        next_cmpx_fsm   = CMPX_SYS_FORWARD;
        cmpx_fsm_clken  = vpu_qch_run;
      end
      CMPX_SYS_FORWARD: begin
        next_cmpx_fsm   = (cmpx_pch_corepaccept | ~on2funcret_q) ? CMPX_SYS_IDLE : CMPX_SYS_QEXIT;
        cmpx_fsm_clken  = (cmpx_pch_corepaccept|cmpx_pch_corepdeny);
      end
      CMPX_SYS_QEXIT: begin
        next_cmpx_fsm   = CMPX_SYS_IDLE;
        cmpx_fsm_clken  = vpu_qch_run;
      end
      default     : begin
        next_cmpx_fsm  = cmpx_sys_fsm_t'('x);
        cmpx_fsm_clken = 1'bx;
      end
    endcase
  end

  assign corepreq  [NUM_CMPXCORES-1:0] = {NUM_CMPXCORES{(cmpx_fsm == CMPX_SYS_FORWARD)}} & corepreq_mux[NUM_CMPXCORES-1:0];
  assign corepstate[NUM_CMPXCORES-1:0] = corepstate_q[NUM_CMPXCORES-1:0];


  assign cmpx_accept_1 = (cmpx_fsm == CMPX_SYS_FORWARD) & (|corepaccept[NUM_CMPXCORES-1:0]);

  assign set_cmpx_paccept [NUM_CMPXCORES-1:0] = {NUM_CMPXCORES{cmpx_pch_req}} & preq_1hot_q[NUM_CMPXCORES-1:0] &
                                                {NUM_CMPXCORES{cmpx_accept_1}};
  assign next_cmpx_paccept[NUM_CMPXCORES-1:0] = {NUM_CMPXCORES{cmpx_preq}} & (cmpx_paccept_q[NUM_CMPXCORES-1:0] | set_cmpx_paccept[NUM_CMPXCORES-1:0]);


  assign cmpx_deny_1 = vpu_denial_complete | ( (cmpx_fsm == CMPX_SYS_QEXIT) & vpu_qch_run );

  assign cmpx_deny_2 = (cmpx_fsm == CMPX_SYS_FORWARD) & (|corepdeny[NUM_CMPXCORES-1:0]) & ~on2funcret_q;

  assign cmpx_deny_3 = '0;

  for( genvar i=0; i<NUM_CMPXCORES; i++ ) begin:g_cmpx_off_emu_dbgrecov_mode
    assign dbgrecov_mode_deny[i] = preq_1hot_q[i] & (corepstate_q[i].pstate != CPM_P_DBGRECOV) & (corepstate_q[i].pstate != CPM_P_OFF) &
                                   ((cpm_cur_pstate[i] == CPM_P_OFF) | (cpm_cur_pstate[i] == CPM_P_EMUOFF));
  end
  assign cmpx_deny_4 = (cmpx_fsm == CMPX_SYS_IDLE) & (dbgrecov_fsm == DBGRECOV_CMPX) & |dbgrecov_mode_deny[NUM_CMPXCORES-1:0];

  for( genvar core=0; core<NUM_CMPXCORES; core++ ) begin:g_cpm_legal_requests
    assign cpm_legal_requests[core] =  cpm_next_pstate[core] == cpm_cur_pstate[core]                                       | 
                                       (cpm_next_pstate[core] == CPM_P_DBGRECOV)                                           | 
                                       (cpm_next_pstate[core] == CPM_P_ON)                                                 | 
                                       (cpm_next_pstate[core] == CPM_P_WARMRST & (cpm_cur_pstate[core] == CPM_P_ON))       | 
                                       (cpm_next_pstate[core] == CPM_P_FUNCRET & (cpm_cur_pstate[core] == CPM_P_ON|
                                                                                  cpm_cur_pstate[core] == CPM_P_FULLRET) &
                                                                                   |cpm_funcret_allowed)                   | 
                                       (cpm_next_pstate[core] == CPM_P_FULLRET & (cpm_cur_pstate[core] == CPM_P_ON |
                                                                                  cpm_cur_pstate[core] == CPM_P_FUNCRET))  | 
                                       (cpm_next_pstate[core] == CPM_P_EMUOFF  & (cpm_cur_pstate[core] == CPM_P_ON))       | 
                                       (cpm_next_pstate[core] == CPM_P_OFF     & (cpm_cur_pstate[core] == CPM_P_ON |
                                                                                  cpm_cur_pstate[core] == CPM_P_EMUOFF));    
  end
  assign cmpx_deny_5 = (cmpx_fsm == CMPX_SYS_IDLE) & ~(&cpm_legal_requests);

  assign set_cmpx_pdeny [NUM_CMPXCORES-1:0]   = {NUM_CMPXCORES{cmpx_pch_req}} & preq_1hot_q[NUM_CMPXCORES-1:0] &
                                                ({NUM_CMPXCORES{cmpx_deny_1}} | {NUM_CMPXCORES{cmpx_deny_2}} | {NUM_CMPXCORES{cmpx_deny_3}} |
                                                 {NUM_CMPXCORES{cmpx_deny_4}} | {NUM_CMPXCORES{cmpx_deny_5}});
  assign next_cmpx_pdeny[NUM_CMPXCORES-1:0]   = {NUM_CMPXCORES{cmpx_preq}} & (cmpx_pdeny_q[NUM_CMPXCORES-1:0] | set_cmpx_pdeny[NUM_CMPXCORES-1:0]);

  always_ff @(posedge clk or negedge poreset_n) begin
    if (~poreset_n) begin
      cmpx_fsm       <= CMPX_SYS_IDLE;
    end else if (cmpx_fsm_clken) begin
      cmpx_fsm       <= next_cmpx_fsm;
    end
  end

  always_ff @(posedge clk or negedge poreset_n) begin
    if (~poreset_n) begin
      on2funcret_q <= 1'b0;
    end else if (cmpx_fsm == CMPX_SYS_IDLE) begin
      on2funcret_q <= on2funcret;
    end
  end

  always_ff @(posedge clk or negedge poreset_n) begin
    if (~poreset_n) begin
      cmpx_paccept_q[NUM_CMPXCORES-1:0]   <= {NUM_CMPXCORES{1'b0}};
      cmpx_pdeny_q  [NUM_CMPXCORES-1:0]   <= {NUM_CMPXCORES{1'b0}};
    end else begin
      cmpx_paccept_q[NUM_CMPXCORES-1:0]   <= next_cmpx_paccept[NUM_CMPXCORES-1:0];
      cmpx_pdeny_q  [NUM_CMPXCORES-1:0]   <= next_cmpx_pdeny  [NUM_CMPXCORES-1:0];
    end
  end

  assign cb_corepaccept[NUM_CMPXCORES-1:0] = cmpx_paccept_q[NUM_CMPXCORES-1:0];
  assign cb_corepdeny  [NUM_CMPXCORES-1:0] = cmpx_pdeny_q  [NUM_CMPXCORES-1:0];
  assign cb_corepactive[NUM_CMPXCORES-1:0] = corepactive   [NUM_CMPXCORES-1:0];


  perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_mbistreq_sync
  (
    .clk     (clk),
    .reset_n (1'b1),
    .din_i   (mbistreq_i),
    .dout_o  (mbistreq_sync)
  );

  if( CMPXABLE == 1 ) begin:g_archcgen_cmpx
    assign cpm_archcmpxcgen_in = (vpu_qch_clken | hold_sharedclk | (|cpm_archcgen[NUM_CMPXCORES-1:0])) & ~complexclkblock;

    assign cpm_archcgen_in[NUM_CMPXCORES-1:0] = cpm_archcgen[NUM_CMPXCORES-1:0] & ~coreclkblock[NUM_CMPXCORES-1:0] & ~{NUM_CMPXCORES{complexclkblock}};

    assign complexclkqactive_in = |{ vpu_qch_clken, hold_sharedclk, cpm_archcgen[NUM_CMPXCORES-1:0],  mbistreq_sync } | (|sys_corepreq);

    always_ff @( posedge clk or negedge poreset_n ) begin
     if( ~poreset_n )
       complexclkqactive_q <= 1'b0;
     else
       complexclkqactive_q <= complexclkqactive_in;
    end

    perseus_cb_qch_slave #(
      .STOPPED_IN_RESET( 1 )
    ) u_cmpx_qch (
      .clk                ( clk       ),
      .reset_n            ( poreset_n ),
      .qreqn_i            ( sys_complexclkqreqn_i   ),
      .qacceptn_o         ( cb_complexclkqacceptn_o ),
      .qdeny_o            ( cb_complexclkqdeny_o    ),
      .current_activity_i ( complexclkqactive_q     ),
      .block_activity_o   ( complexclkblock         ),
      .qch_slave_en_i     ( 1'b1                    )
    );

    assign cb_complexclkqactive_o = complexclkqactive_q;

    always_ff @( posedge clk or negedge poreset_n ) begin
     if( ~poreset_n )
       cpm_archcmpxcgen_q <= 1'b0; 
     else
       cpm_archcmpxcgen_q <= cpm_archcmpxcgen_in;
    end

    always_ff @( posedge clk or negedge poreset_n ) begin
     if( ~poreset_n )
       hold_sharedclk <= 1'b0; 
     else
       hold_sharedclk <= next_hold_sharedclk;
    end
    assign next_hold_sharedclk = (hold_sharedclk | ((|sys_wfx_wakeup[NUM_CMPXCORES-1:0]) &
                                 (cur_cmpx_pstate == CMPX_SYS_ON | cur_cmpx_pstate == CMPX_SYS_FUNCRET | vpu_qch_clken))) &
                                 ~(cur_cpu_cmpx_pstate == CMPX_CPU_RUN);

  end else begin:g_archcgen_1core
    assign cpm_archcgen_in[0] = ( |{cpm_archcgen[0],vpu_qch_clken} ) & ~coreclkblock[0];

    assign cpm_archcmpxcgen_in     = 1'b0;
    assign cpm_archcmpxcgen_q      = 1'b0;
    assign cb_complexclkqacceptn_o = 1'b0;
    assign cb_complexclkqdeny_o    = 1'b0;
    assign cb_complexclkqactive_o  = 1'b0;
    assign complexclkblock         = 1'b0;
    assign complexclkqactive_in    = 1'b0;
    assign complexclkqactive_q     = 1'b0;
    assign hold_sharedclk          = 1'b0;
    assign next_hold_sharedclk     = 1'b0;
  end

  always_ff @( posedge clk or negedge poreset_n ) begin
   if( ~poreset_n )
     cpm_archcgen_q[NUM_CMPXCORES-1:0] <= {NUM_CMPXCORES{1'b0}}; 
   else
     cpm_archcgen_q[NUM_CMPXCORES-1:0] <= cpm_archcgen_in[NUM_CMPXCORES-1:0];
  end

  assign cpm_archcmpxcgen_o                = cpm_archcmpxcgen_q;
  assign cpm_archcgen_o[NUM_CMPXCORES-1:0] = cpm_archcgen_q[NUM_CMPXCORES-1:0];

  for( genvar core=0; core < NUM_CMPXCORES; core++ ) begin:g_qch

    assign coreclkqactive_in[core] = cpm_archcgen[core] | mbistreq_sync;
    assign coreclkqactive_twice[core] =  cpm_archcgen[core] | coreclkqactive_q[core];

    always_ff @( posedge clk or negedge poreset_n ) begin
     if( ~poreset_n )
       coreclkqactive_q[core] <= 1'b0;
     else
       coreclkqactive_q[core] <= coreclkqactive_in[core];
    end

    perseus_cb_qch_slave #(
      .STOPPED_IN_RESET( 1 )
    ) u_core_qch (
      .clk                ( clk                      ),
      .reset_n            ( poreset_n                ),
      .qreqn_i            ( sys_coreclkqreqn  [core] ),
      .qacceptn_o         ( cb_coreclkqacceptn[core] ),
      .qdeny_o            ( cb_coreclkqdeny   [core] ),
      .current_activity_i ( coreclkqactive_twice[core] ),
      .block_activity_o   ( coreclkblock      [core] ),
      .qch_slave_en_i     ( 1'b1                     )
    );
  end 

  assign clamp_last_clken = |{cpm_archcgen_q[NUM_CMPXCORES-1:0], cpm_archcmpxcgen_q} |
                             (cur_cmpx_pstate != CMPX_SYS_FULLRET);

  perseus_cell_clkgate u_clamp_last_rcg (
    .clk         (clk                ),
    .enable_i    (clamp_last_clken   ),
    .dftcgen     (dftcgen_i          ),
    .clk_gated   (clamp_last_clk     )
  );

  perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_vpu_qaccept_sync
  (
    .clk     (clamp_last_clk),
    .reset_n (poreset_n),
    .din_i   (cpu_sys_vpu_qaccept_i),
    .dout_o  (cpu_sys_vpu_qaccept_sync)
  );

  perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_vpu_qdeny_sync
  (
    .clk     (clamp_last_clk),
    .reset_n (poreset_n),
    .din_i   (cpu_sys_vpu_qdeny_i),
    .dout_o  (cpu_sys_vpu_qdeny_sync)
  );

  assign blk_vpu   = (cmpx_fsm == CMPX_SYS_BLKVPU);     
  assign unblk_vpu = ((cmpx_fsm == CMPX_SYS_UNBLKVPU) |  
                     (cmpx_fsm == CMPX_SYS_QEXIT));      

  assign vpu_qch_run       =  ~sys_cpu_vpu_qreq & ~cpu_sys_vpu_qaccept_sync & ~cpu_sys_vpu_qdeny_sync;   
  assign vpu_qch_stopped   =   sys_cpu_vpu_qreq &  cpu_sys_vpu_qaccept_sync & ~cpu_sys_vpu_qdeny_sync;   
  assign vpu_qch_denied    =   sys_cpu_vpu_qreq & ~cpu_sys_vpu_qaccept_sync &  cpu_sys_vpu_qdeny_sync;   

  generate if(VPU_RESET_EN == 1) begin : g_nvpureset_int
    always_ff @(posedge clk or negedge poreset_n) begin
      if (~poreset_n) begin
        nvpureset_int <= 1'b1;
      end else begin
        nvpureset_int <= nvpureset_nxt;
      end
    end
    assign nvpureset_nxt   = (nvpureset_int | set_nvpureset) & ~clr_nvpureset;
    assign set_nvpureset   = (cmpx_fsm == CMPX_SYS_UNBLKVPU) | (cmpx_fsm == CMPX_SYS_QEXIT);
    assign clr_nvpureset   = ((cmpx_fsm == CMPX_SYS_BLKVPU) & vpu_qch_stopped);
  end else begin : g_no_nvpureset_int
    assign nvpureset_nxt   = 1'b0;
    assign set_nvpureset   = 1'b0;
    assign clr_nvpureset   = 1'b0;
    assign nvpureset_int   = 1'b1;
  end
  endgenerate
  assign nvpureset_int_o = nvpureset_int;


  always_comb
  begin
    case( vpu_fsm )
      VPU_IDLE : begin
        next_vpu_fsm          = blk_vpu &  cmpx_funcret_allowed & vpu_qch_run_q ? VPU_REQ  :
                                blk_vpu & ~cmpx_funcret_allowed                 ? VPU_DENY :
                                                                                  VPU_IDLE ;
        sys_cpu_vpu_qreq_ns   = blk_vpu & cmpx_funcret_allowed & vpu_qch_run_q;
      end
      VPU_REQ  :begin
        next_vpu_fsm          = vpu_qch_denied                      ? VPU_DENY:
                                (unblk_vpu  & ((VPU_RESET_EN == 1) ? vpureset_sync_done_i : 1'b1)) ? VPU_IDLE:
                                                                      VPU_REQ;
        sys_cpu_vpu_qreq_ns   = ~(vpu_qch_denied|(unblk_vpu & ((VPU_RESET_EN == 1) ? vpureset_sync_done_i : 1'b1)));
      end
      VPU_DENY  :begin
        next_vpu_fsm          = vpu_qch_run ? VPU_IDLE : VPU_DENY;
        sys_cpu_vpu_qreq_ns   = 1'b0;
      end
      default     : begin
        next_vpu_fsm          = vpu_fsm_t'('x);
        sys_cpu_vpu_qreq_ns   = 1'bx;
      end
    endcase
  end

  assign vpu_denial_complete = (vpu_fsm == VPU_DENY) & vpu_qch_run;

  assign vpu_qch_clken =  (blk_vpu | unblk_vpu);

  always_ff @(posedge clk or negedge poreset_n)
    if (~poreset_n) begin
      vpu_fsm           <= VPU_IDLE;
      sys_cpu_vpu_qreq  <= 1'b0;
    end else if (vpu_qch_clken)
  begin
    vpu_fsm           <= next_vpu_fsm;
    sys_cpu_vpu_qreq  <= sys_cpu_vpu_qreq_ns;
  end

 always_ff @(posedge clk)
    vpu_qch_run_q <= vpu_qch_run;

  assign sys_cpu_vpu_qreq_o = sys_cpu_vpu_qreq;

  assign dbgrecov_clken = |{dbgrecov_req[NUM_CMPXCORES-1:0], (dbgrecov_fsm != IDLE)};

  assign dbgrecov_req       [NUM_CMPXCORES-1:0] = cpm_pstate_dbgrecov[NUM_CMPXCORES-1:0];
  assign dbgrecov_req_masked[NUM_CMPXCORES-1:0] = cpm_pstate_dbgrecov[NUM_CMPXCORES-1:0] |
                                                  cpm_pstate_off     [NUM_CMPXCORES-1:0] |
                                                  cpm_pstate_emuoff  [NUM_CMPXCORES-1:0] ;

  if( NUM_CMPXCORES > 1 ) begin:g_dbgrecov_multi
    always_comb begin
      case( dbgrecov_fsm )
        IDLE: begin
          next_dbgrecov_fsm =  (|dbgrecov_req[NUM_CMPXCORES-1:0])        ? DBGRECOV_CORE
                                                                         : IDLE;
        end
        DBGRECOV_CORE: begin
          next_dbgrecov_fsm = (&dbgrecov_req_masked[NUM_CMPXCORES-1:0]) ? DBGRECOV_CMPX:
                              (~(|dbgrecov_req[NUM_CMPXCORES-1:0])       ? IDLE
                                                                         : DBGRECOV_CORE);
        end
        DBGRECOV_CMPX: begin
          next_dbgrecov_fsm = ~(&dbgrecov_req_masked[NUM_CMPXCORES-1:0]) ? DBGRECOV_CORE
                                                                         : DBGRECOV_CMPX;
        end
        default: begin
          next_dbgrecov_fsm = dbgrecov_fsm_t'('x);
        end
      endcase
    end 
  end else begin:g_dbgrecov_single
    assign next_dbgrecov_fsm      = dbgrecov_req[0] ? DBGRECOV_CMPX : IDLE;
  end 

  always_ff @(posedge clk or negedge poreset_n) begin
    if (~poreset_n)
      dbgrecov_fsm  <= IDLE;
    else if(dbgrecov_clken)
      dbgrecov_fsm  <= next_dbgrecov_fsm;
  end

  assign sys_cpu_discacheinvld_in = |sys_cpu_discacheinvld[NUM_CMPXCORES-1:0];

  always_ff @(posedge clk or negedge poreset_n) begin
    if(~poreset_n)
      sys_cpu_discacheinvld_q <= 1'b0;
    else if(dbgrecov_clken)
      sys_cpu_discacheinvld_q <= sys_cpu_discacheinvld_in;
  end

  assign sys_cpu_idle_reset_req_o[NUM_CMPXCORES-1:0] = idle_reset_req[NUM_CMPXCORES-1:0];
  assign sys_cpu_discacheinvld_o                     = sys_cpu_discacheinvld_q;

  perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_complexfaultirq_sync
  (
    .clk     (clamp_last_clk),
    .reset_n (poreset_n),
    .din_i   (cpu_sys_complexfaultirq_i),
    .dout_o  (cpu_sys_complexfaultirq_sync)
  );

  perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_complexerrirq_sync
  (
    .clk     (clamp_last_clk),
    .reset_n (poreset_n),
    .din_i   (cpu_sys_complexerrirq_i),
    .dout_o  (cpu_sys_complexerrirq_sync)
  );

  assign cb_ncomplexfaultirq_o = ~cpu_sys_complexfaultirq_sync;
  assign cb_ncomplexerrirq_o   = ~cpu_sys_complexerrirq_sync;

  perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_syscoreq_sync
  (
    .clk     (clamp_last_clk),
    .reset_n (reset_n),  
    .din_i   (cpu_sys_syscoreq_i),
    .dout_o  (cpu_sys_syscoreq_sync)
  );

  assign cmpx_syscoreq_o = cpu_sys_syscoreq_sync;


  perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_axistream_cpu_wakeup_sync
  (
    .clk     (clk),
    .reset_n (poreset_n),
    .din_i   (axistream_cpu_wakeup_i),
    .dout_o  (axistream_cpu_wakeup_sync)
  );

  perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_chi_cpu_wakeup_sync
  (
    .clk     (clk),
    .reset_n (poreset_n),
    .din_i   (chi_cpu_wakeup_i),
    .dout_o  (chi_cpu_wakeup_sync)
  );

  for( genvar core=0; core < NUM_CMPXCORES; core++ ) begin:g_cpu_cmpx_pstate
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
  end

  always_comb begin
    auto_cur_cpu_cmpx_pstate[CPU_CMPX_PSTATE_W-1:0] = {CPU_CMPX_PSTATE_W{1'b0}};
    for( integer i=0; i<NUM_CMPXCORES; i++ )
      auto_cur_cpu_cmpx_pstate[CPU_CMPX_PSTATE_W-1:0] = auto_cur_cpu_cmpx_pstate[CPU_CMPX_PSTATE_W-1:0] | cur_idle_pstate[i][CPU_CMPX_PSTATE_W-1:0];
  end

  always_comb begin
    case( auto_cur_cpu_cmpx_pstate[CPU_CMPX_PSTATE_W-1:0] ) inside
      7'b1??????: cur_cpu_cmpx_pstate = CMPX_CPU_RUN;
      7'b01?????: cur_cpu_cmpx_pstate = CMPX_CPU_RUN_NOCHI;
      7'b0001?1?: cur_cpu_cmpx_pstate = CMPX_CPU_WFX_WARM; 
      7'b000?11?: cur_cpu_cmpx_pstate = CMPX_CPU_WFX_WARM; 
      7'b0001?0?: cur_cpu_cmpx_pstate = CMPX_CPU_WFX;
      7'b000010?: cur_cpu_cmpx_pstate = CMPX_CPU_WFXRET;
      7'b000001?: cur_cpu_cmpx_pstate = CMPX_CPU_EMU;
      7'b0000001: cur_cpu_cmpx_pstate = CMPX_CPU_OFF;
      default   : cur_cpu_cmpx_pstate = idle_pstate_1hot_t'('x);
    endcase
  end

  for( genvar core=0; core < NUM_CMPXCORES; core++ ) begin:g_wakeup
    logic  sys_wfi_wakeup;
    logic  sys_wfe_wakeup;

    assign sys_wfi_wakeup = axistream_cpu_wakeup_sync | chi_cpu_wakeup_sync;
    assign sys_wfe_wakeup = event_cpu_wakeup_i[core];

    assign sys_wfx_wakeup[core] =
      (((cur_cpu_cmpx_pstate == CMPX_CPU_WFX) | (cur_cpu_cmpx_pstate == CMPX_CPU_WFXRET)) &
                             ((idle_cur_pstate[core][2:1] == IDLE_C_WFI |
                               idle_cur_pstate[core][2:1] == IDLE_C_WFE) & sys_wfi_wakeup))   |
      ((cur_cpu_cmpx_pstate == CMPX_CPU_WFX_WARM) &
                             ((idle_cur_pstate[core][2:1] == IDLE_C_WFI |
                               idle_cur_pstate[core][2:1] == IDLE_C_WFE) & chi_cpu_wakeup_sync))   |
      ((idle_wfereq_cmpx[core] | (idle_cur_pstate[core][2:1] == IDLE_C_WFE)) & sys_wfe_wakeup) |
      ( tm_legacy_irq_wakeup_i[core] &
        (idle_cur_pstate[core][2:1] == IDLE_C_WFI | idle_cur_pstate[core][2:1] == IDLE_C_WFE));
  end

  perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_crg_blankreq_sync
  (
    .clk     (clk),
    .reset_n (poreset_n),
    .din_i   (crg_blankreq),
    .dout_o  (crg_blankreq_sync)
  );

  assign next_cmpx_blankack = &cpm_blankack[NUM_CMPXCORES-1:0];

  always_ff @(posedge clk or negedge poreset_n ) begin
    if(~poreset_n)
      cmpx_blankack <= 1'b0;
    else
      cmpx_blankack <= next_cmpx_blankack;
  end

endmodule
