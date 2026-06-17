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

module perseus_cb_cpu_idle_ctl
  import perseus_cb_pkg::*;
  #(
    parameter CMPXABLE = 0,
    parameter SYNC_LEVELS = 2,
    parameter NUM_THREADS = 2
  ) (
    input wire logic                     clk,
    input wire logic                     poreset_n,
    input wire logic                     reset_n,

    input wire logic                     warmreset_core_logical,

    input wire logic                     dftcgen,
    input wire logic                     force_rcg_enable,
    input wire logic                     cb_mbistreq,

    input wire logic                     wfxqc_cpu_archcgen,

    output     logic   [NUM_THREADS-1:0] cb_thread_nwarmrst,

    input wire logic   [NUM_THREADS-1:0] cpu_wfireq,
    input wire logic   [NUM_THREADS-1:0] cpu_wfereq,
    input wire logic   [NUM_THREADS-1:0] cpu_wfxwake,
    input wire logic   [NUM_THREADS-1:0] cpu_dbgnopwrdwn,
    input wire logic   [NUM_THREADS-1:0] cpu_warmrstreq,
    input wire logic                     cpu_intfidle,
    input wire logic                     cpu_dbgidle,

    output     logic   [NUM_THREADS-1:0] cpu_wfireq_rs,
    output     logic   [NUM_THREADS-1:0] cpu_wfereq_rs,
    output     logic   [NUM_THREADS-1:0] sticky_wfxwake,

    output     logic   [NUM_THREADS-1:0] cb_wfiack,
    output     logic   [NUM_THREADS-1:0] cb_wfeack,

    input wire logic                     err_irq_active,

    output     logic   [NUM_THREADS-1:0] cb_thread_pwrdwn_status,

    output     logic                     cb_flcore_preq,
    output     flush_pstate_t            cb_flcore_pstate,
    input wire logic                     cpu_flcore_paccept,

    output     logic                     cb_wfxqreqn,
    input wire logic                     cpu_wfxqacceptn,
    input wire logic                     cpu_wfxqdeny,

    output     logic  [NUM_THREADS-1:0] cpu_sys_timer_reset_reqn,
    input wire logic  [NUM_THREADS-1:0] sys_cpu_timer_reset_ackn,

    input wire logic                    sys_cpu_idle_reset_req,
    output     logic                    cpu_sys_idle_reset_ack,


    input wire logic                     sys_cpu_idle_preq,
    input wire cpu_pstate_t              sys_cpu_idle_pstate,
    output     logic                     cpu_sys_idle_pdeny,
    output     logic                     cpu_sys_idle_paccept,

    output     logic                     cpu_sys_idle_pactive_run,        
    output     logic                     cpu_sys_idle_pactive_warmrst,    
    output     logic                     cpu_sys_idle_dbgnopwrdwn,        
    output     logic [NUM_THREADS-1:0]   cpu_sys_idle_wfireqn,            
    output     logic [NUM_THREADS-1:0]   cpu_sys_idle_wfereq,             
    output     logic                     cpu_sys_wfx_qstate_run,          
    output     logic                     cpu_sys_wfx_qstate_run_ns,       
    output     logic                     wfx_qstate_run_ns,
    output     logic                     wfe_event_block,

    input  wire logic                    tx_drain_ready,
    output      logic                    tx_drain_request,

    input wire logic                     cmpx_idle_syscoack,
    input wire logic                     cmpx_idle_complete,
    input wire logic                     cmpx_idle_deny,
    output     logic                     idle_cmpx_accept,

    output     cpu_pstate_t              idle_cur_pstate,

    output     logic                     idle_wfireq_o,
    output     logic                     idle_wfxreq_o,

    input wire logic                     event_mst_qactive,

    output     logic                     idle_in_wfx_ret,
    output     logic                     idle_axist_off_noret,
    output     logic                     idle_axist_dbgrecov,
    output     logic                     idle_axist_semioff_noret
);

  logic                   clk_p;
  idle_fsm_t              nxt_idle_fsm;
  idle_fsm_t              idle_fsm;
  logic                   preq_vld;
  cpu_pstate_t            cur_pstate;
  logic [6:0]             pch_state;
  logic                   idle_pdeny;
  logic                   idle_paccept;
  logic                   idle_preq_dly ;
  logic                   imm_accept;
  logic                   imm_deny;
  logic                   transition_allowed;
  logic                   idle_pactive_run;
  logic                   idle_pactive_warmrst;
  logic [NUM_THREADS-1:0] idle_wfireqn;
  logic [NUM_THREADS-1:0] idle_wfereq;
  logic                   idle_dbgnopwrdwn;
  logic [1:0]             rmr_thread_reset_req;
  logic [1:0]             pwc_thread_reset_req;
  logic                   idle_reset_ack;

  logic                   pch_active;
  logic                   preq_wfe_cg_vld;
  logic                   preq_wfi_cg_vld;
  logic                   preq_wfe_ret_vld;
  logic                   preq_wfi_ret_vld;
  logic                   preq_off_vld;
  logic                   preq_emu_vld;
  logic                   preq_run_vld;
  logic                   preq_nochi_vld;
  logic                   preq_off_vld_final;
  logic                   preq_emu_vld_final;
  logic                   brdg_emu_ready;
  logic                   brdg_off_ready;
  logic                   brdg_wfx_ret_ready;
  logic                   brdg_wfx_cg_ready;
  logic                   brdg_emu_ready_final;
  logic                   brdg_off_ready_final;
  logic                   chi_drained;

  logic [NUM_THREADS-1:0] wfi_req_vld;
  logic [NUM_THREADS-1:0] wfe_req_vld;
  logic [NUM_THREADS-1:0] set_wfiack;
  logic [NUM_THREADS-1:0] set_wfeack;
  logic [NUM_THREADS-1:0] set_sticky_wfxwake;
  logic [NUM_THREADS-1:0] clr_sticky_wfxwake;
  logic [NUM_THREADS-1:0] sticky_wfxwake_ns;
  logic [NUM_THREADS-1:0] idle_fsm_run_state;
  logic [NUM_THREADS-1:0] wfiack_ns;
  logic [NUM_THREADS-1:0] wfeack_ns;
  logic [NUM_THREADS-1:0] wfxwake_int;
  logic [NUM_THREADS-1:0] powerup_wfxwake;
  logic [NUM_THREADS-1:0] cur_tstate;
  logic [NUM_THREADS-1:0] extwarmrst_wfxwake;
  logic [NUM_THREADS-1:0] execpipe_wfxwake;
  logic [NUM_THREADS-1:0] block_wfireq_for_rmrreset;
  logic                   nxt_idle_pactive_run;
  logic                   nxt_idle_pactive_warmrst;
  logic                   idle_preq_sync;
  logic                   idle_pch_req;
  logic                   idle_pch_success;
  logic                   run2wfe;
  logic                   run2wfe_cg_vld;
  logic                   run2wfe_ret_vld;
  logic                   run2wfi;
  logic                   run2wfi_cg_vld;
  logic                   run2wfi_ret_vld;
  logic                   run2emu_vld;
  logic                   run2off_vld;
  logic                   emu2off_vld;
  logic                   treq_legal;
  logic                   treq_same;
  logic                   idle_accept_1;
  logic                   idle_accept_2;
  logic                   idle_deny_1;
  logic                   idle_deny_2;
  logic                   set_idle_paccept;
  logic                   nxt_idle_paccept;
  logic                   set_idle_pdeny;
  logic                   nxt_idle_pdeny;
  logic                   thread_mgmt_done;
  logic                   wfx_ret_allowed;
  cpu_pstate_t            idle_pstate;
  logic                   chi_atb_drained;
  logic [NUM_THREADS-1:0] sample_config_req;
  logic [NUM_THREADS-1:0] thread_reset_ack;
  logic [NUM_THREADS-1:0] sys_cpu_timer_reset_ackn_sync;
  logic [NUM_THREADS-1:0] nxt_idle_wfireqn;
  logic [NUM_THREADS-1:0] nxt_idle_wfereq;
  logic [NUM_THREADS-1:0] thread_ready;
  logic                   nxt_idle_dbgnopwrdwn;
  logic                   wfx_active;
  logic                   pwrctl_rcg_en;
  logic                   idle_paccept_dbgr;
  logic                   idle_pdeny_dbgr;
  logic                   idle_preq_dly_dbgr;
  cpu_pstate_t            idle_fsm_dbgr;
  cpu_pstate_t            cur_pstate_dbgr;
  logic                   disable_assertion;
  logic                   sys_cpu_idle_reset_req_sync;
  logic                   cmpx_idle_syscoack_int;
  wfx_qstate_t            wfx_qstate;
  wfx_qstate_t            wfx_qstate_nxt;
  wfx_qstate_t            wfx_qstate_dbg;
  logic                   cb_wfxqreqn_int;
  logic                   cpu_wfxqacceptn_q;
  logic                   cpu_wfxqdeny_q;
  logic                   cpu_wfxqacceptn_new;
  logic                   cpu_wfxqdeny_new;
  logic                   cb_wfxqreqn_nxt;
  logic                   cb_wfxqreqn_dbg;
  logic                   wfxqactive;
  logic                   wfx_qstate_exit_run;
  logic                   wfx_qstate_qrun;
  logic                   wfx_qstate_stopped_ns;
  logic                   wfx_qstate_request;
  logic                   in_idle_wfx;
  logic                   in_idle_wfi;
  logic                   in_idle_wfe;
  logic                   req_idle_wfx;
  logic                   qreq_or_stop;
  logic                   wfx_qstate_exit_noack;
  logic                   wfx_no_request;
  logic                   wfx_stop_exit;
  logic                   cpu_flcore_paccept_q;
  flushfsm_state_t        flushfsm_state;
  flushfsm_state_t        next_flushfsm_state;
  logic                   flushfsm_stable;
  flush_pstate_t          next_cb_flcore_pstate;
  logic                   flcore_preq_new;
  logic                   flcore_paccept_final;
  logic                   wfe_event_block_raw;
  logic                   wfe_event_block_raw_d1;
  logic                   wfx_logreset;
  logic                   wfx_emureset;
  logic                   wfx_qstate_emu;
  logic                   wfx_qstate_exit;
  logic                   wfxqc_cpu_archcgen_q;

  assign sys_cpu_idle_reset_req_sync = sys_cpu_idle_reset_req;

  assign idle_preq_sync   = sys_cpu_idle_preq;
  assign idle_pstate[4:0] = sys_cpu_idle_pstate[4:0];

  assign idle_pch_req     =  idle_preq_dly  & ~idle_pdeny   & ~idle_paccept; 

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n) begin
        cpu_wfireq_rs[NUM_THREADS-1:0]      <= {NUM_THREADS{1'b1}};
        cpu_wfereq_rs[NUM_THREADS-1:0]      <= {NUM_THREADS{1'b0}};
    end else begin
        cpu_wfireq_rs[NUM_THREADS-1:0]      <= cpu_wfireq[NUM_THREADS-1:0];
        cpu_wfereq_rs[NUM_THREADS-1:0]      <= cpu_wfereq[NUM_THREADS-1:0];
    end

  assign wfi_req_vld[NUM_THREADS-1:0] =  cpu_wfireq_rs[NUM_THREADS-1:0] & ~cb_wfiack[NUM_THREADS-1:0] & ~wfxwake_int[NUM_THREADS-1:0]
                                         & ~block_wfireq_for_rmrreset[NUM_THREADS-1:0];
  assign wfe_req_vld[NUM_THREADS-1:0] =  cpu_wfereq_rs[NUM_THREADS-1:0] & ~cb_wfeack[NUM_THREADS-1:0] & ~wfxwake_int[NUM_THREADS-1:0];

  assign brdg_wfx_cg_ready = cpu_intfidle & cpu_dbgidle;

  assign brdg_wfx_ret_ready = cpu_intfidle & cpu_dbgidle;

  assign brdg_emu_ready     = ~err_irq_active;

  assign brdg_off_ready     =  brdg_emu_ready & cpu_dbgidle;

  generate if (NUM_THREADS == 2) begin: g_cb_idle_two_threads




    assign run2wfe         = ((wfe_req_vld[0] &  wfe_req_vld[1])|
                             (wfi_req_vld[0] &  wfe_req_vld[1])|
                             (wfe_req_vld[0] &  wfi_req_vld[1])) ;

    assign run2wfe_cg_vld  = run2wfe & brdg_wfx_cg_ready;
    assign run2wfe_ret_vld = run2wfe & brdg_wfx_ret_ready;

    assign run2wfi         = wfi_req_vld[0] &  wfi_req_vld[1];

    assign run2wfi_cg_vld  =  run2wfi & brdg_wfx_cg_ready;
    assign run2wfi_ret_vld =  run2wfi & brdg_wfx_ret_ready;

    assign run2emu_vld = wfi_req_vld[0] &  wfi_req_vld[1] & brdg_emu_ready        & ~(|idle_pstate[4:3]);
    assign run2off_vld = wfi_req_vld[0] &  wfi_req_vld[1] & brdg_off_ready        & ~(|idle_pstate[4:3]) & ~(|cpu_dbgnopwrdwn[1:0]);
    assign emu2off_vld = wfi_req_vld[0] &  wfi_req_vld[1] & brdg_off_ready_final  & ~(|idle_pstate[4:3]) & ~(|cpu_dbgnopwrdwn[1:0]);

    assign treq_legal = &(~(idle_pstate[4:3] ^ cur_pstate[4:3]) | wfi_req_vld[1:0]);

    assign treq_same = (idle_pstate[4:3] == cur_pstate[4:3]);

    assign cur_tstate[1:0] = cur_pstate[4:3];

  end else begin: g_cb_idle_single_thread

    assign run2wfe_cg_vld  = wfe_req_vld[0] &  brdg_wfx_cg_ready;
    assign run2wfe_ret_vld = wfe_req_vld[0] &  brdg_wfx_ret_ready;

    assign run2wfi_cg_vld  = wfi_req_vld[0] & brdg_wfx_cg_ready;
    assign run2wfi_ret_vld = wfi_req_vld[0] & brdg_wfx_ret_ready;

    assign run2off_vld = wfi_req_vld[0]  & brdg_off_ready & ~cpu_dbgnopwrdwn[0];

    assign emu2off_vld = wfi_req_vld[0]  & brdg_off_ready_final & ~cpu_dbgnopwrdwn[0];

    assign run2emu_vld = cpu_wfireq_rs[0] & ~cb_wfiack[0] & ~wfxwake_int[0]  & brdg_emu_ready;

    assign treq_same  = 1'b1;

    assign treq_legal = 1'b0;

    assign cur_tstate[0] = 1'b1;

    assign run2wfe = 1'b0;
    assign run2wfi = 1'b0;
  end
  endgenerate


  always_comb
  begin
    pch_state[6:0] = {idle_pch_req,cur_pstate[2:0],idle_pstate[2:0]};
    casez(pch_state[6:0])
      {1'b1,IDLE_C_RUN      ,IDLE_C_WFI_CG   } :
        {imm_accept,         imm_deny, transition_allowed} =
        {      1'b0,  ~run2wfi_cg_vld,     run2wfi_cg_vld};

      {1'b1,IDLE_C_RUN      ,IDLE_C_WFE_CG   } :
        {imm_accept,         imm_deny, transition_allowed} =
        {      1'b0,  ~run2wfe_cg_vld,     run2wfe_cg_vld};

      {1'b1,IDLE_C_RUN      ,IDLE_C_WFI_RET  } :
        {imm_accept,         imm_deny, transition_allowed} =
        {      1'b0, ~run2wfi_ret_vld,    run2wfi_ret_vld};

      {1'b1,IDLE_C_RUN      ,IDLE_C_WFE_RET  } :
        {imm_accept,         imm_deny, transition_allowed} =
        {      1'b0, ~run2wfe_ret_vld,    run2wfe_ret_vld};

      {1'b1,IDLE_C_RUN      ,IDLE_C_EMU      } :
        {imm_accept,         imm_deny, transition_allowed} =
        {      1'b0,     ~run2emu_vld,        run2emu_vld};

      {1'b1,IDLE_C_RUN      ,IDLE_C_OFF      } :
        {imm_accept,         imm_deny, transition_allowed} =
        {      1'b0,     ~run2off_vld,        run2off_vld};

      {1'b1,IDLE_C_EMU      ,IDLE_C_OFF      } :
        {imm_accept,         imm_deny, transition_allowed} =
        {      1'b0,     ~emu2off_vld,        emu2off_vld};

      {1'b1,IDLE_C_RUN_NOCHI,IDLE_C_RUN_NOCHI} ,
      {1'b1,IDLE_C_RUN      ,IDLE_C_RUN_NOCHI} ,
      {1'b1,IDLE_C_EMU      ,IDLE_C_RUN      } ,
      {1'b1,IDLE_C_WFI_ANY  ,IDLE_C_RUN      } ,
      {1'b1,IDLE_C_WFE_ANY  ,IDLE_C_RUN      } ,
      {1'b1,IDLE_C_RUN_NOCHI,IDLE_C_RUN      } ,
      {1'b1,IDLE_C_OFF      ,IDLE_C_RUN      } :
        {imm_accept, imm_deny, transition_allowed} = {1'b0,  1'b0,  1'b1};

      {1'b1,IDLE_C_WFI_CG   ,IDLE_C_WFI_CG   } ,
      {1'b1,IDLE_C_WFE_CG   ,IDLE_C_WFE_CG   } ,
      {1'b1,IDLE_C_WFI_RET  ,IDLE_C_WFI_RET  } ,
      {1'b1,IDLE_C_WFE_RET  ,IDLE_C_WFE_RET  } ,
      {1'b1,IDLE_C_OFF      ,IDLE_C_OFF      } ,
      {1'b1,IDLE_C_EMU      ,IDLE_C_EMU      } :
        {imm_accept, imm_deny, transition_allowed}  = {1'b1,  1'b0,  1'b0};

      {1'b1,IDLE_C_RUN      ,IDLE_C_RUN      } :
        {imm_accept,                imm_deny,      transition_allowed} =
        {treq_same, (~treq_legal&~treq_same), (treq_legal&~treq_same)};

      {1'b1,IDLE_C_RUN_NOCHI,IDLE_C_WFI_CG   } ,
      {1'b1,IDLE_C_RUN_NOCHI,IDLE_C_WFE_CG   } ,
      {1'b1,IDLE_C_RUN_NOCHI,IDLE_C_WFI_RET  } ,
      {1'b1,IDLE_C_RUN_NOCHI,IDLE_C_WFE_RET  } ,
      {1'b1,IDLE_C_WFI_ANY  ,IDLE_C_RUN_NOCHI} ,
      {1'b1,IDLE_C_WFE_ANY  ,IDLE_C_RUN_NOCHI} ,
      {1'b1,IDLE_C_RUN_NOCHI,IDLE_C_EMU      } ,
      {1'b1,IDLE_C_RUN_NOCHI,IDLE_C_OFF      } ,
      {1'b1,IDLE_C_EMU      ,IDLE_C_RUN_NOCHI} ,
      {1'b1,IDLE_C_OFF      ,IDLE_C_RUN_NOCHI} ,
      {1'b1,IDLE_C_WFI_CG   ,IDLE_C_WFI_RET  } ,
      {1'b1,IDLE_C_WFI_CG   ,IDLE_C_WFE_ANY  } ,
      {1'b1,IDLE_C_WFI_CG   ,IDLE_C_EMU      } ,
      {1'b1,IDLE_C_WFI_CG   ,IDLE_C_OFF      } ,
      {1'b1,IDLE_C_WFE_CG   ,IDLE_C_WFE_RET  } ,
      {1'b1,IDLE_C_WFE_CG   ,IDLE_C_WFI_ANY  } ,
      {1'b1,IDLE_C_WFE_CG   ,IDLE_C_EMU      } ,
      {1'b1,IDLE_C_WFE_CG   ,IDLE_C_OFF      } ,
      {1'b1,IDLE_C_WFI_RET  ,IDLE_C_WFI_CG   } ,
      {1'b1,IDLE_C_WFI_RET  ,IDLE_C_WFE_ANY  } ,
      {1'b1,IDLE_C_WFI_RET  ,IDLE_C_EMU      } ,
      {1'b1,IDLE_C_WFI_RET  ,IDLE_C_OFF      } ,
      {1'b1,IDLE_C_WFE_RET  ,IDLE_C_WFE_CG   } ,
      {1'b1,IDLE_C_WFE_RET  ,IDLE_C_WFI_ANY  } ,
      {1'b1,IDLE_C_WFE_RET  ,IDLE_C_EMU      } ,
      {1'b1,IDLE_C_WFE_RET  ,IDLE_C_OFF      } ,
      {1'b1,IDLE_C_EMU      ,IDLE_C_WFI_ANY  } ,
      {1'b1,IDLE_C_EMU      ,IDLE_C_WFE_ANY  } ,
      {1'b1,IDLE_C_OFF      ,IDLE_C_WFI_ANY  } ,
      {1'b1,IDLE_C_OFF      ,IDLE_C_WFE_ANY  } ,
      {1'b1,IDLE_C_OFF      ,IDLE_C_EMU      } :
                     {imm_accept, imm_deny, transition_allowed} =
                     {      1'b0,     1'b1,               1'b0};
      {7'b0??????} : {imm_accept, imm_deny, transition_allowed} =
                     {      1'b0,     1'b1,               1'b0};
      default      : {imm_accept, imm_deny, transition_allowed} =
                     {      1'bx,     1'bx,               1'bx};
    endcase
  end

  assign preq_run_vld      =  transition_allowed & (idle_pstate[2:0]  ==  IDLE_C_RUN);
  assign preq_nochi_vld    =  transition_allowed & (idle_pstate[2:0]  ==  IDLE_C_RUN_NOCHI);
  assign preq_off_vld      =  transition_allowed & (idle_pstate[2:0]  ==  IDLE_C_OFF);
  assign preq_emu_vld      =  transition_allowed & (idle_pstate[2:0]  ==  IDLE_C_EMU);
  assign preq_wfi_cg_vld   =  transition_allowed & (idle_pstate[2:0]  ==  IDLE_C_WFI_CG);
  assign preq_wfe_cg_vld   =  transition_allowed & (idle_pstate[2:0]  ==  IDLE_C_WFE_CG);
  assign preq_wfi_ret_vld  =  transition_allowed & (idle_pstate[2:0]  ==  IDLE_C_WFI_RET);
  assign preq_wfe_ret_vld  =  transition_allowed & (idle_pstate[2:0]  ==  IDLE_C_WFE_RET);

  assign wfx_ret_allowed = idle_pstate[0] & ((idle_pstate[2:1]  ==  IDLE_C_WFE)|(idle_pstate[2:1]  ==  IDLE_C_WFI));

  assign chi_drained           = cpu_intfidle;
  assign brdg_emu_ready_final  = cpu_intfidle & ~err_irq_active;
  assign brdg_off_ready_final  = brdg_emu_ready_final & cpu_dbgidle;

  assign preq_emu_vld_final = idle_pch_req & (idle_pstate[2:0]  ==  IDLE_C_EMU) & brdg_emu_ready_final;
  assign preq_off_vld_final = idle_pch_req & (idle_pstate[2:0]  ==  IDLE_C_OFF) & brdg_off_ready_final;

  always_comb
  begin
    case(idle_fsm[4:0])

      IDLE_FSM_RUN : begin
        nxt_idle_fsm   =  (next_flushfsm_state != CPU_FL_STABLE) ? IDLE_FSM_RUN : 
                          preq_nochi_vld     ?  IDLE_FSM_RUN_NOCHI_BRDG  :
                          preq_wfe_cg_vld    ?  IDLE_FSM_WFE_CG_BRDG  :
                          preq_wfi_cg_vld    ?  IDLE_FSM_WFI_CG_BRDG  :
                          preq_wfe_ret_vld   ?  IDLE_FSM_WFE_RET_BRDG :
                          preq_wfi_ret_vld   ?  IDLE_FSM_WFI_RET_BRDG :
                          preq_emu_vld       ?  IDLE_FSM_PWRDN_THREAD :
                          preq_off_vld       ?  IDLE_FSM_PWRDN_THREAD :
                          preq_run_vld       ?  IDLE_FSM_THREAD_MGMT  :
                                                IDLE_FSM_RUN;
      end
      IDLE_FSM_RUN_NOCHI_BRDG : begin
        nxt_idle_fsm   =  cmpx_idle_complete & ~cmpx_idle_deny ? IDLE_FSM_RUN_NOCHI :
                          cmpx_idle_complete &  cmpx_idle_deny ? IDLE_FSM_RUN       :
                                                                 IDLE_FSM_RUN_NOCHI_BRDG;
      end
      IDLE_FSM_RUN_NOCHI : begin
        nxt_idle_fsm   = preq_run_vld       ? IDLE_FSM_RUN :
                                              IDLE_FSM_RUN_NOCHI;
      end
      IDLE_FSM_WFI_CG_BRDG : begin
        nxt_idle_fsm   =  cmpx_idle_complete & ~cmpx_idle_deny &  preq_wfi_cg_vld & wfx_qstate_stopped_ns ? IDLE_FSM_WFI_CG :
                          cmpx_idle_complete & (cmpx_idle_deny | ~preq_wfi_cg_vld | wfx_qstate_exit)      ? IDLE_FSM_RUN    :
                                                                                                            IDLE_FSM_WFI_CG_BRDG;
      end

      IDLE_FSM_WFI_RET_BRDG : begin
        nxt_idle_fsm   = cmpx_idle_complete & ~cmpx_idle_deny &  preq_wfi_ret_vld & wfx_qstate_stopped_ns ? IDLE_FSM_WFI_RET :
                         cmpx_idle_complete & (cmpx_idle_deny | ~preq_wfi_ret_vld | wfx_qstate_exit)      ? IDLE_FSM_RUN     :
                                                                                                            IDLE_FSM_WFI_RET_BRDG;
      end

      IDLE_FSM_WFE_CG_BRDG : begin
        nxt_idle_fsm   =  cmpx_idle_complete & ~cmpx_idle_deny &  preq_wfe_cg_vld & wfx_qstate_stopped_ns ? IDLE_FSM_WFE_CG :
                          cmpx_idle_complete & (cmpx_idle_deny | ~preq_wfe_cg_vld | wfx_qstate_exit)      ? IDLE_FSM_RUN    :
                                                                                                            IDLE_FSM_WFE_CG_BRDG;
      end

      IDLE_FSM_WFE_RET_BRDG : begin
        nxt_idle_fsm   =  cmpx_idle_complete & ~cmpx_idle_deny &  preq_wfe_ret_vld & wfx_qstate_stopped_ns ? IDLE_FSM_WFE_RET :
                          cmpx_idle_complete & (cmpx_idle_deny | ~preq_wfe_ret_vld | wfx_qstate_exit)      ? IDLE_FSM_RUN     :
                                                                                                             IDLE_FSM_WFE_RET_BRDG;
      end

      IDLE_FSM_WFI_CG : begin
        nxt_idle_fsm   = preq_run_vld   ? IDLE_FSM_RUN :
                                          IDLE_FSM_WFI_CG;
      end

      IDLE_FSM_WFI_RET : begin
        nxt_idle_fsm   = preq_run_vld   ? IDLE_FSM_RUN :
                                          IDLE_FSM_WFI_RET;
      end

      IDLE_FSM_WFE_CG : begin
        nxt_idle_fsm   = preq_run_vld   ? IDLE_FSM_RUN :
                                          IDLE_FSM_WFE_CG;
      end

      IDLE_FSM_WFE_RET : begin
        nxt_idle_fsm   = preq_run_vld   ? IDLE_FSM_RUN :
                                          IDLE_FSM_WFE_RET;
      end

      IDLE_FSM_PWRDN_THREAD : begin
        nxt_idle_fsm   = thread_mgmt_done  ? IDLE_FSM_CACHE_FLUSH:  IDLE_FSM_PWRDN_THREAD;
      end

      IDLE_FSM_CACHE_FLUSH : begin
        nxt_idle_fsm   = cpu_flcore_paccept_q & tx_drain_ready ? IDLE_FSM_SNP_DISC :
                                                                 IDLE_FSM_CACHE_FLUSH;
      end

      IDLE_FSM_SNP_DISC : begin
        nxt_idle_fsm   = (~cmpx_idle_syscoack_int & chi_drained)    ? IDLE_FSM_PWRDN :
                         (~cmpx_idle_syscoack_int & err_irq_active) ? IDLE_FSM_PWRDN :
                                                                      IDLE_FSM_SNP_DISC;
      end

      IDLE_FSM_PWRDN : begin
        nxt_idle_fsm   =  cmpx_idle_complete & ~cmpx_idle_deny &   preq_emu_vld_final                      ? IDLE_FSM_EMU :
                          cmpx_idle_complete & ~cmpx_idle_deny &   preq_off_vld_final                      ? IDLE_FSM_OFF :
                          cmpx_idle_complete & (cmpx_idle_deny | ~(preq_emu_vld_final|preq_off_vld_final)) ? IDLE_FSM_RUN :
                                                                                                             IDLE_FSM_PWRDN;
      end

      IDLE_FSM_PWRDN_EMU : begin
        nxt_idle_fsm   =  cmpx_idle_complete & ~cmpx_idle_deny &   preq_off_vld_final  ? IDLE_FSM_OFF :
                          cmpx_idle_complete & (cmpx_idle_deny |  ~preq_off_vld_final) ? IDLE_FSM_EMU :
                                                                                         IDLE_FSM_PWRDN_EMU;
      end

      IDLE_FSM_OFF : begin
        nxt_idle_fsm   = preq_run_vld ? IDLE_FSM_PWRUP_THREAD : IDLE_FSM_OFF;
      end

      IDLE_FSM_PWRUP_THREAD : begin
        nxt_idle_fsm   = ((next_flushfsm_state == CPU_FL_STABLE) & thread_mgmt_done & (&wfxwake_int[NUM_THREADS-1:0]))  ? IDLE_FSM_RUN: IDLE_FSM_PWRUP_THREAD;
      end

      IDLE_FSM_EMU : begin
        nxt_idle_fsm   =  preq_run_vld                      ? IDLE_FSM_PWRUP_THREAD :
                          preq_off_vld & preq_off_vld_final ? IDLE_FSM_PWRDN_EMU    :
                                                              IDLE_FSM_EMU;
      end

      IDLE_FSM_THREAD_MGMT: begin
        nxt_idle_fsm   = thread_mgmt_done  ? IDLE_FSM_RUN:  IDLE_FSM_THREAD_MGMT;
      end

      default: begin
        nxt_idle_fsm        = idle_fsm_t'('x);
      end
    endcase
  end

  assign idle_accept_1  = ((idle_fsm[4:0] == IDLE_FSM_WFE_CG_BRDG)  & preq_wfe_cg_vld  & wfx_qstate_stopped_ns ) |
                          ((idle_fsm[4:0] == IDLE_FSM_WFI_CG_BRDG)  & preq_wfi_cg_vld  & wfx_qstate_stopped_ns ) |
                          ((idle_fsm[4:0] == IDLE_FSM_WFE_RET_BRDG) & preq_wfe_ret_vld & wfx_qstate_stopped_ns ) |
                          ((idle_fsm[4:0] == IDLE_FSM_WFI_RET_BRDG) & preq_wfi_ret_vld & wfx_qstate_stopped_ns ) |
                          ((idle_fsm[4:0] == IDLE_FSM_RUN_NOCHI_BRDG)                                          ) |
                          ((idle_fsm[4:0] == IDLE_FSM_PWRDN)        & (preq_emu_vld_final|preq_off_vld_final)  ) |
                          ((idle_fsm[4:0] == IDLE_FSM_PWRDN_EMU)    & preq_off_vld_final                       ) |
                          ((idle_fsm[4:0] == IDLE_FSM_PWRUP_THREAD) & nxt_idle_fsm == IDLE_FSM_RUN             ) |
                          ((idle_fsm[4:0] == IDLE_FSM_THREAD_MGMT)  & thread_mgmt_done                         );


  assign idle_accept_2  = ((idle_fsm[4:0] == IDLE_FSM_RUN)|
                          (idle_fsm[4:0] == IDLE_FSM_WFI_CG)|
                          (idle_fsm[4:0] == IDLE_FSM_WFI_RET)|
                          (idle_fsm[4:0] == IDLE_FSM_WFE_CG)|
                          (idle_fsm[4:0] == IDLE_FSM_WFE_RET)|
                          (idle_fsm[4:0] == IDLE_FSM_OFF)|
                          (idle_fsm[4:0] == IDLE_FSM_EMU))& imm_accept;

   assign set_idle_paccept = idle_pch_req & cmpx_idle_complete & ~cmpx_idle_deny  & (idle_accept_1|idle_accept_2);
   assign nxt_idle_paccept = idle_preq_dly  & (idle_paccept | set_idle_paccept);

   assign idle_deny_1  = ((idle_fsm[4:0] == IDLE_FSM_RUN)|
                          (idle_fsm[4:0] == IDLE_FSM_RUN_NOCHI)|
                          (idle_fsm[4:0] == IDLE_FSM_WFI_CG)|
                          (idle_fsm[4:0] == IDLE_FSM_WFI_RET)|
                          (idle_fsm[4:0] == IDLE_FSM_WFE_CG)|
                          (idle_fsm[4:0] == IDLE_FSM_WFE_RET)|
                          (idle_fsm[4:0] == IDLE_FSM_OFF)|
                          (idle_fsm[4:0] == IDLE_FSM_EMU))& imm_deny;

   assign idle_deny_2 =
     (((idle_fsm[4:0] == IDLE_FSM_PWRDN)         & cmpx_idle_complete & (cmpx_idle_deny | ~(preq_emu_vld_final|preq_off_vld_final))) |
     ((idle_fsm[4:0] == IDLE_FSM_PWRDN_EMU)      & cmpx_idle_complete & (cmpx_idle_deny | ~preq_off_vld_final))                      |
     ((idle_fsm[4:0] == IDLE_FSM_EMU)            & cmpx_idle_complete &  preq_off_vld   & ~preq_off_vld_final)                       |
     ((idle_fsm[4:0] == IDLE_FSM_RUN_NOCHI_BRDG) & cmpx_idle_complete & (cmpx_idle_deny))                                            |
     ((idle_fsm[4:0] == IDLE_FSM_WFI_CG_BRDG)    & cmpx_idle_complete & (cmpx_idle_deny | ~preq_wfi_cg_vld ))                        |
     ((idle_fsm[4:0] == IDLE_FSM_WFE_CG_BRDG)    & cmpx_idle_complete & (cmpx_idle_deny | ~preq_wfe_cg_vld ))                        |
     ((idle_fsm[4:0] == IDLE_FSM_WFI_RET_BRDG)   & cmpx_idle_complete & (cmpx_idle_deny | ~preq_wfi_ret_vld))                        |
     ((idle_fsm[4:0] == IDLE_FSM_WFE_RET_BRDG)   & cmpx_idle_complete & (cmpx_idle_deny | ~preq_wfe_ret_vld)));

   assign set_idle_pdeny = idle_pch_req  & (idle_deny_1|idle_deny_2);
   assign nxt_idle_pdeny = idle_preq_dly & (idle_pdeny | set_idle_pdeny);

  assign pch_active = (idle_preq_sync | idle_paccept | idle_pdeny | sys_cpu_idle_reset_req_sync | ~flushfsm_stable) & ~cb_mbistreq;

  assign idle_paccept_dbgr      = nxt_idle_paccept  & ~sys_cpu_idle_reset_req_sync;
  assign idle_pdeny_dbgr        = nxt_idle_pdeny    & ~sys_cpu_idle_reset_req_sync;
  assign idle_preq_dly_dbgr     = idle_preq_sync    & ~sys_cpu_idle_reset_req_sync;
  assign idle_fsm_dbgr[4:0]     = sys_cpu_idle_reset_req_sync ? IDLE_FSM_EMU : nxt_idle_fsm[4:0];
  assign cur_pstate_dbgr[4:0]   = sys_cpu_idle_reset_req_sync ? {2'b00,IDLE_C_EMU} : idle_pstate[4:0];

  always_ff @(posedge clk or negedge poreset_n)
    if (~poreset_n) begin
      idle_paccept      <= 1'b0;
      idle_pdeny        <= 1'b0;
      idle_preq_dly     <= 1'b0;
      idle_fsm[4:0]     <= IDLE_FSM_OFF;
    end else if (pch_active) begin
      idle_paccept      <= idle_paccept_dbgr;
      idle_pdeny        <= idle_pdeny_dbgr;
      idle_preq_dly     <= idle_preq_dly_dbgr;
      idle_fsm[4:0]     <= idle_fsm_dbgr[4:0];
    end

  assign idle_pch_success = (idle_preq_dly  &  ~idle_paccept &  ~idle_pdeny & nxt_idle_paccept)| sys_cpu_idle_reset_req_sync;

  assign idle_axist_off_noret     = (idle_fsm == IDLE_FSM_OFF) & (idle_pstate.cstate == IDLE_C_OFF);
  assign idle_axist_semioff_noret = ((idle_fsm == IDLE_FSM_EMU) | (idle_fsm == IDLE_FSM_PWRDN_EMU)) & 
                                    ((idle_pstate.cstate == IDLE_C_EMU) | (idle_pstate.cstate == IDLE_C_OFF));

  assign idle_axist_dbgrecov = (idle_fsm == IDLE_FSM_EMU) & sys_cpu_idle_reset_req_sync;

  if( CMPXABLE == 1 ) begin:g_cmpx
    assign cmpx_idle_syscoack_int = 1'b0;
  end else begin:g_no_cmpx
    assign cmpx_idle_syscoack_int = cmpx_idle_syscoack;
  end

  assign flcore_preq_new      = (cb_flcore_pstate == IDLE_FL_RUN) ? (idle_fsm == IDLE_FSM_CACHE_FLUSH ) :
                                                                    ((idle_fsm == IDLE_FSM_PWRUP_THREAD) | (idle_fsm == IDLE_FSM_RUN));

  assign flcore_paccept_final  = cpu_flcore_paccept_q & ((cb_flcore_pstate == IDLE_FL_RUN) | (~cmpx_idle_syscoack_int & (cpu_intfidle | err_irq_active) & tx_drain_ready));

  assign tx_drain_request = cpu_flcore_paccept_q;

  always_comb case (flushfsm_state) inside
    CPU_FL_STABLE     : next_flushfsm_state = flcore_preq_new              ? CPU_FL_PREQUEST : CPU_FL_STABLE;
    CPU_FL_PREQUEST   : next_flushfsm_state = flcore_paccept_final         ? CPU_FL_PACCEPT  : CPU_FL_PREQUEST;
    CPU_FL_PACCEPT    : next_flushfsm_state = CPU_FL_PCOMPLETE;
    CPU_FL_PCOMPLETE  : next_flushfsm_state = ~cpu_flcore_paccept_q        ? CPU_FL_STABLE   : CPU_FL_PCOMPLETE;
    default           : next_flushfsm_state = flushfsm_state_t ' ('x);
  endcase 

  logic fl_newpreq;
  assign fl_newpreq          = (next_flushfsm_state == CPU_FL_PREQUEST) & flushfsm_stable;

  assign next_cb_flcore_pstate = ~fl_newpreq                         ? cb_flcore_pstate :
                                 (idle_fsm == IDLE_FSM_CACHE_FLUSH ) ? IDLE_FL_OFF     : IDLE_FL_RUN;

  assign flushfsm_stable     = flushfsm_state == CPU_FL_STABLE;

  always_ff @(posedge clk or negedge poreset_n)
    if(~poreset_n)
      cpu_flcore_paccept_q <= '0;
    else
      cpu_flcore_paccept_q <= cpu_flcore_paccept;

  always_ff @(posedge clk or negedge poreset_n)
    if (~poreset_n)
      flushfsm_state <= CPU_FL_STABLE;
    else
      flushfsm_state <= sys_cpu_idle_reset_req_sync ? CPU_FL_STABLE : next_flushfsm_state;

  always_ff @(posedge clk or negedge poreset_n)
    if (~poreset_n)
      cb_flcore_preq <= '0;
    else
      cb_flcore_preq <= (next_flushfsm_state == CPU_FL_PREQUEST);

  always_ff @(posedge clk or negedge poreset_n)
    if (~poreset_n)
      cur_pstate[4:0]   <= {2'b00,IDLE_C_OFF};
    else if (idle_pch_success)
      cur_pstate[4:0]   <= cur_pstate_dbgr[4:0];

  always_ff @(posedge clk or negedge poreset_n)
    if (~poreset_n)
      cb_flcore_pstate   <= IDLE_FL_OFF;
    else
      cb_flcore_pstate   <= next_cb_flcore_pstate;

  assign idle_cur_pstate = cur_pstate;

  assign idle_cmpx_accept = (idle_fsm == IDLE_FSM_WFI_CG_BRDG)  | (idle_fsm == IDLE_FSM_WFE_CG_BRDG)  |
                            (idle_fsm == IDLE_FSM_WFI_RET_BRDG) | (idle_fsm == IDLE_FSM_WFE_RET_BRDG) |
                            (idle_fsm == IDLE_FSM_SNP_DISC)     | (idle_fsm == IDLE_FSM_PWRDN_EMU);

  generate if (NUM_THREADS == 2) begin : cb_thread_reset_logic

    logic [1:0] clear_pwc_thread_reset_req;
    logic [1:0] set_pwc_thread_reset_req;
    logic [1:0] nxt_pwc_thread_reset_req;
    logic [1:0] set_rmr_thread_reset_req;
    logic [1:0] nxt_rmr_thread_reset_req;
    logic [1:0] pwc_thread_reset_req_dbgr;
    logic [1:0] thread_reset_done;
    logic       sample_config_idle;
    logic [1:0] rmr_thread_reset_req;
    logic [1:0] pwc_thread_reset_req;

    assign set_pwc_thread_reset_req[1:0]   = {2{idle_pch_req & ((idle_fsm[4:0] == IDLE_FSM_PWRDN_THREAD) | (idle_fsm[4:0] == IDLE_FSM_THREAD_MGMT))}}  &
                                             ~idle_pstate[4:3] & cur_pstate[4:3];

    assign clear_pwc_thread_reset_req[1:0] = {2{idle_pch_req & ((idle_fsm[4:0] == IDLE_FSM_PWRUP_THREAD) | (idle_fsm[4:0] == IDLE_FSM_THREAD_MGMT))}}  &
                                             idle_pstate[4:3] & ~cur_pstate[4:3];

    assign nxt_pwc_thread_reset_req[1:0]   = set_pwc_thread_reset_req[1:0] | (pwc_thread_reset_req[1:0]& ~clear_pwc_thread_reset_req[1:0]);
    assign pwc_thread_reset_req_dbgr[1:0]  = nxt_pwc_thread_reset_req[1:0] | {2{sys_cpu_idle_reset_req_sync}};

    always_ff @(posedge clk or negedge poreset_n)
      if (~poreset_n) begin
        pwc_thread_reset_req[1:0] <= 2'b11;   
      end else if (pch_active) begin
        pwc_thread_reset_req[1:0] <= pwc_thread_reset_req_dbgr[1:0];
      end

    assign thread_ready[1:0] = ( idle_pstate[4:3]  & ~pwc_thread_reset_req[1:0] & ~thread_reset_ack[1:0]) |
                               (~idle_pstate[4:3]  &  pwc_thread_reset_req[1:0] &  thread_reset_ack[1:0]);

    assign thread_mgmt_done  = &(thread_ready[1:0]);


    assign set_rmr_thread_reset_req[1:0] = cpu_warmrstreq[1:0] & cpu_wfireq_rs[1:0] & ~cb_wfiack[1:0];
    assign nxt_rmr_thread_reset_req[1:0] = (set_rmr_thread_reset_req[1:0] | rmr_thread_reset_req[1:0]) & ~thread_reset_ack[1:0];

    always_ff @(posedge clk or negedge reset_n)
      if (~reset_n)
        rmr_thread_reset_req[1:0]    <= 2'b00;   
      else
        rmr_thread_reset_req[1:0]    <= nxt_rmr_thread_reset_req[1:0];

    assign powerup_wfxwake[1:0] = ({2{((idle_fsm[4:0] == IDLE_FSM_PWRUP_THREAD)|(idle_fsm[4:0] == IDLE_FSM_THREAD_MGMT))& thread_mgmt_done}}  & idle_pstate[4:3] & ~cur_pstate[4:3]) |
                                  ({2{((idle_fsm[4:0] == IDLE_FSM_RUN)|(idle_fsm[4:0] == IDLE_FSM_THREAD_MGMT))}} & thread_reset_done[1:0] & cur_pstate[4:3]);

    perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_sys_cpu_timer_reset_ackn_sync_0
    (
      .clk     (clk),
      .reset_n (reset_n),
      .din_i   (sys_cpu_timer_reset_ackn[0]),
      .dout_o  (sys_cpu_timer_reset_ackn_sync[0])
    );

    perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_sys_cpu_timer_reset_ackn_sync_1
    (
      .clk     (clk),
      .reset_n (reset_n),
      .din_i   (sys_cpu_timer_reset_ackn[1]),
      .dout_o  (sys_cpu_timer_reset_ackn_sync[1])
    );

    perseus_cb_thread_reset_ctl #(
      .THREAD_RESET_CNTR_WIDTH (3)
    ) u_thread_reset_ctl_0 (
      .clk                    (clk),
      .reset_n                (reset_n),
      .rmr_thread_reset_req   (rmr_thread_reset_req[0]),
      .pwc_thread_reset_req   (pwc_thread_reset_req[0]),
      .timer_reset_ackn       (sys_cpu_timer_reset_ackn_sync[0]),
      .sample_config_idle     (sample_config_idle),

      .thread_reset_ack       (thread_reset_ack[0]),
      .thread_reset_done      (thread_reset_done[0]),
      .timer_reset_reqn       (cpu_sys_timer_reset_reqn[0]),
      .thread_nwarmrst        (cb_thread_nwarmrst[0]),
      .thread_pwrdwn_status   (cb_thread_pwrdwn_status[0]),
      .sample_config_req      (sample_config_req[0])
    );

    perseus_cb_thread_reset_ctl #(
      .THREAD_RESET_CNTR_WIDTH (3)
    ) u_thread_reset_ctl_1 (
      .clk                    (clk),
      .reset_n                (reset_n),
      .rmr_thread_reset_req   (rmr_thread_reset_req[1]),
      .pwc_thread_reset_req   (pwc_thread_reset_req[1]),
      .timer_reset_ackn       (sys_cpu_timer_reset_ackn_sync[1]),
      .sample_config_idle     (sample_config_idle),

      .thread_reset_ack       (thread_reset_ack[1]),
      .thread_reset_done      (thread_reset_done[1]),
      .timer_reset_reqn       (cpu_sys_timer_reset_reqn[1]),
      .thread_nwarmrst        (cb_thread_nwarmrst[1]),
      .thread_pwrdwn_status   (cb_thread_pwrdwn_status[1]),
      .sample_config_req      (sample_config_req[1])
    );

    assign sample_config_idle = ~(|sample_config_req[1:0]);

    assign block_wfireq_for_rmrreset[1:0] =  cur_tstate[1:0] & (cpu_warmrstreq[1:0]| ~cb_thread_nwarmrst[1:0]);

  end else begin: cb_thread_reset_logic_stub

    assign thread_mgmt_done = 1'b1;
    assign thread_ready[0]  = 1'b1;

    assign powerup_wfxwake[0] =  idle_fsm[4:0] == IDLE_FSM_PWRUP_THREAD;

    assign cb_thread_pwrdwn_status[0] = ((cur_pstate[2:0] == IDLE_C_OFF)|(cur_pstate[2:0] == IDLE_C_EMU)) &
                                        ~disable_assertion;
    assign cb_thread_nwarmrst[0]      = ~cb_thread_pwrdwn_status[0];

    assign block_wfireq_for_rmrreset[0] =  cpu_warmrstreq[0];

    assign sample_config_req[0]                  = 1'b0;
    assign thread_reset_ack[0]                   = 1'b0;
    assign cpu_sys_timer_reset_reqn[0]           = 1'b0;
    assign sys_cpu_timer_reset_ackn_sync[0]      = 1'b0;
  end
  endgenerate

  assign idle_fsm_run_state[NUM_THREADS-1:0]         = {NUM_THREADS{idle_fsm[4:0] == IDLE_FSM_RUN}};

  assign set_wfiack[NUM_THREADS-1:0] = cpu_wfireq_rs[NUM_THREADS-1:0] & ~cb_wfiack[NUM_THREADS-1:0] &
                                       idle_fsm_run_state[NUM_THREADS-1:0] & cb_wfxqreqn_nxt &
                                       wfxwake_int[NUM_THREADS-1:0] & ~cpu_warmrstreq[NUM_THREADS-1:0] &
                                       thread_ready[NUM_THREADS-1:0];

  assign set_wfeack[NUM_THREADS-1:0] = cpu_wfereq_rs[NUM_THREADS-1:0] & ~cb_wfeack[NUM_THREADS-1:0] &
                                       idle_fsm_run_state[NUM_THREADS-1:0] & cb_wfxqreqn_nxt &
                                       wfxwake_int[NUM_THREADS-1:0] & thread_ready[NUM_THREADS-1:0];

  assign wfiack_ns[NUM_THREADS-1:0] = set_wfiack[NUM_THREADS-1:0] | (cb_wfiack[NUM_THREADS-1:0] & cpu_wfireq_rs[NUM_THREADS-1:0]);
  assign wfeack_ns[NUM_THREADS-1:0] = set_wfeack[NUM_THREADS-1:0] | (cb_wfeack[NUM_THREADS-1:0] & cpu_wfereq_rs[NUM_THREADS-1:0]);

  assign execpipe_wfxwake[NUM_THREADS-1:0] = {NUM_THREADS{
                                                          (idle_fsm[4:0] == IDLE_FSM_WFI_CG_BRDG)  |
                                                          (idle_fsm[4:0] == IDLE_FSM_WFE_CG_BRDG)  |
                                                          (idle_fsm[4:0] == IDLE_FSM_WFI_RET_BRDG) |
                                                          (idle_fsm[4:0] == IDLE_FSM_WFE_RET_BRDG) |
                                                          (idle_fsm[4:0] == IDLE_FSM_RUN)          |
                                                          (idle_fsm[4:0] == IDLE_FSM_THREAD_MGMT)  }} &
                                             cpu_wfxwake[NUM_THREADS-1:0] & cur_tstate[NUM_THREADS-1:0];

  assign set_sticky_wfxwake[NUM_THREADS-1:0] = (execpipe_wfxwake[NUM_THREADS-1:0]) &
                                               (cpu_wfireq_rs[NUM_THREADS-1:0] | cpu_wfereq_rs[NUM_THREADS-1:0]);

  assign clr_sticky_wfxwake[NUM_THREADS-1:0] = (~cpu_wfireq_rs[NUM_THREADS-1:0] & ~cpu_wfereq_rs[NUM_THREADS-1:0]) | warmreset_core_logical;

  assign sticky_wfxwake_ns[NUM_THREADS-1:0]  = set_sticky_wfxwake[NUM_THREADS-1:0] | (sticky_wfxwake[NUM_THREADS-1:0] & ~clr_sticky_wfxwake[NUM_THREADS-1:0]);

  assign wfx_active = (|(cpu_wfireq_rs[NUM_THREADS-1:0] |cb_wfiack[NUM_THREADS-1:0] | cpu_wfereq_rs[NUM_THREADS-1:0] | cb_wfeack[NUM_THREADS-1:0] | cpu_wfxwake[NUM_THREADS-1:0]))
                       & ~cb_mbistreq;

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)begin
      cb_wfiack[NUM_THREADS-1:0]      <= {NUM_THREADS{1'b0}};
      cb_wfeack[NUM_THREADS-1:0]      <= {NUM_THREADS{1'b0}};
      sticky_wfxwake[NUM_THREADS-1:0] <= {NUM_THREADS{1'b0}};
    end else if(wfx_active) begin
      cb_wfiack[NUM_THREADS-1:0]      <= wfiack_ns[NUM_THREADS-1:0];
      cb_wfeack[NUM_THREADS-1:0]      <= wfeack_ns[NUM_THREADS-1:0];
      sticky_wfxwake[NUM_THREADS-1:0] <= sticky_wfxwake_ns[NUM_THREADS-1:0];
    end

  assign wfxwake_int[NUM_THREADS-1:0]     = (cpu_wfxwake[NUM_THREADS-1:0]|sticky_wfxwake[NUM_THREADS-1:0]) & cur_tstate[NUM_THREADS-1:0] & ~(cpu_warmrstreq[NUM_THREADS-1:0] & cpu_wfireq_rs[NUM_THREADS-1:0]);

  assign nxt_idle_pactive_run = ~( (&(wfe_req_vld[NUM_THREADS-1:0]|wfi_req_vld[NUM_THREADS-1:0])) &  
                                   brdg_wfx_cg_ready);                                               



  assign nxt_idle_pactive_warmrst             =  (NUM_THREADS == 2) ? 1'b0: (cpu_wfireq_rs[0] & cpu_warmrstreq[0]);

  assign nxt_idle_wfireqn[NUM_THREADS-1:0]     = ~(cpu_wfireq_rs[NUM_THREADS-1:0]) | block_wfireq_for_rmrreset[NUM_THREADS-1:0];
  assign nxt_idle_wfereq[NUM_THREADS-1:0]      = cpu_wfereq_rs[NUM_THREADS-1:0];
  assign nxt_idle_dbgnopwrdwn                  = (|cpu_dbgnopwrdwn[NUM_THREADS-1:0]);

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)begin
      idle_wfireqn[NUM_THREADS-1:0]     <= {NUM_THREADS{1'b0}};
      idle_wfereq[NUM_THREADS-1:0]      <= {NUM_THREADS{1'b0}};
      idle_reset_ack                    <= 1'b0;
    end else begin
      idle_wfireqn[NUM_THREADS-1:0]     <= nxt_idle_wfireqn[NUM_THREADS-1:0];
      idle_wfereq[NUM_THREADS-1:0]      <= nxt_idle_wfereq[NUM_THREADS-1:0];
      idle_reset_ack                    <= sys_cpu_idle_reset_req_sync;
    end

  always_ff @(posedge clk_p or negedge reset_n)
    if (~reset_n)begin
      idle_pactive_run                  <= 1'b0;
      idle_pactive_warmrst              <= 1'b0;
    end else begin
      idle_pactive_run                  <= nxt_idle_pactive_run;
      idle_pactive_warmrst              <= nxt_idle_pactive_warmrst;
    end

  always_ff @(posedge clk_p or negedge poreset_n) begin
    if(~poreset_n)
      idle_dbgnopwrdwn                  <= 1'b0;
    else
      idle_dbgnopwrdwn                  <= nxt_idle_dbgnopwrdwn;
  end

  assign idle_wfxreq_o = &(cpu_wfireq_rs[NUM_THREADS-1:0] | cpu_wfereq_rs[NUM_THREADS-1:0]);
  assign idle_wfireq_o = &(cpu_wfireq_rs[NUM_THREADS-1:0]);


  assign pwrctl_rcg_en =   &(cpu_wfireq[NUM_THREADS-1:0] | cb_wfiack[NUM_THREADS-1:0] |
                           cpu_wfereq[NUM_THREADS-1:0] | cb_wfeack[NUM_THREADS-1:0])|
                           sys_cpu_idle_reset_req_sync | force_rcg_enable;

  perseus_cell_clkgate u_rcg (
    .clk         (clk),
    .enable_i    (pwrctl_rcg_en),
    .dftcgen     (dftcgen),
    .clk_gated   (clk_p)
  );


generate
 if (CMPXABLE == 1)
  begin : gen_cpuqchan

   assign wfx_qstate_stopped_ns = (wfx_qstate_nxt == CPU_WFX_QSTOPPED) | (wfx_qstate_nxt == CPU_WFX_CLKSTOP);
   assign wfx_qstate_run_ns     = ~wfx_qstate_stopped_ns | req_idle_wfx;

   assign wfx_qstate_exit = (wfx_qstate_nxt == CPU_WFX_QEXIT) | (wfx_qstate == CPU_WFX_QEXIT);

   assign wfx_qstate_qrun     = cpu_wfxqacceptn_q & cb_wfxqreqn_nxt; 

   assign wfe_event_block_raw = (~wfx_qstate_qrun                   &
                                (idle_fsm != IDLE_FSM_OFF         ) &
                                (idle_fsm != IDLE_FSM_PWRUP_BRDG  ) &
                                (idle_fsm != IDLE_FSM_PWRDN       ) &
                                (idle_fsm != IDLE_FSM_PWRDN_EMU   ) &
                                (idle_fsm != IDLE_FSM_EMU         ) );

   assign wfe_event_block   = wfe_event_block_raw | wfe_event_block_raw_d1;

  always_ff @(posedge clk or negedge poreset_n)
    if (~poreset_n) begin
      wfxqc_cpu_archcgen_q <= 1'b0;
    end else begin
      wfxqc_cpu_archcgen_q <= wfxqc_cpu_archcgen;
    end

   assign wfxqactive = (wfxqc_cpu_archcgen_q &
                       (idle_fsm_run_state | (idle_fsm == IDLE_FSM_CACHE_FLUSH) | (idle_fsm == IDLE_FSM_PWRUP_THREAD)));

   assign wfx_logreset = (idle_fsm == IDLE_FSM_OFF);

   assign wfx_emureset = (sys_cpu_idle_reset_req_sync & ~wfx_qstate_emu & ~cb_mbistreq) |
                         ((idle_fsm == IDLE_FSM_PWRDN) & (nxt_idle_fsm == IDLE_FSM_EMU) & pch_active);

   assign wfx_qstate_emu = ((wfx_qstate == CPU_WFX_EMU_ENTRY) |
                            (wfx_qstate == CPU_WFX_EMU_RESET));

   assign cb_wfxqreqn = cb_wfxqreqn_int;
   assign wfx_qstate_exit_run = (in_idle_wfx | req_idle_wfx) & brdg_wfx_cg_ready;
   assign wfx_qstate_exit_noack = ~((|cpu_wfireq_rs[NUM_THREADS-1:0]) | (|cpu_wfereq_rs[NUM_THREADS-1:0])) |
                                   (|cpu_wfxwake[NUM_THREADS-1:0])                                         |
                                   (idle_fsm == IDLE_FSM_CACHE_FLUSH)                                      |
                                   (cb_flcore_preq & cb_flcore_pstate != IDLE_FL_RUN);

   assign wfx_no_request = ~((|cpu_wfireq_rs[NUM_THREADS-1:0]) | (cpu_wfereq_rs[NUM_THREADS-1:0]));
   assign wfx_qstate_request = (wfx_qstate == CPU_WFX_QREQUEST);

   assign in_idle_wfe = (idle_fsm == IDLE_FSM_WFE_CG)  | (idle_fsm == IDLE_FSM_WFE_RET);
   assign in_idle_wfi = (idle_fsm == IDLE_FSM_WFI_CG)  | (idle_fsm == IDLE_FSM_WFI_RET);
   assign in_idle_wfx = in_idle_wfi | in_idle_wfe | (idle_fsm == IDLE_FSM_OFF); 
   assign req_idle_wfx = (idle_fsm == IDLE_FSM_WFI_CG_BRDG) | (idle_fsm == IDLE_FSM_WFE_CG_BRDG) | (idle_fsm == IDLE_FSM_WFI_RET_BRDG) | (idle_fsm == IDLE_FSM_WFE_RET_BRDG);

   assign wfx_stop_exit = (~wfxqc_cpu_archcgen_q | (~(in_idle_wfx | req_idle_wfx))) &
                          (idle_fsm != IDLE_FSM_OFF) & ((idle_fsm != IDLE_FSM_EMU));

   always_comb
    begin
      case (wfx_qstate)
        CPU_WFX_QSTOPPED   : begin
          cb_wfxqreqn_nxt = 1'b0;
          wfx_qstate_nxt  = wfx_stop_exit ? CPU_WFX_CLKSTOP:
                                            CPU_WFX_QSTOPPED;
        end
        CPU_WFX_CLKSTOP    : begin
          cb_wfxqreqn_nxt = 1'b0;
          wfx_qstate_nxt  = wfxqactive ? CPU_WFX_CLKRUN:
                                         CPU_WFX_CLKSTOP;
        end
        CPU_WFX_CLKRUN     : begin
          cb_wfxqreqn_nxt = 1'b0;
          wfx_qstate_nxt  = wfxqc_cpu_archcgen_q ? CPU_WFX_QEXIT:
                                                   CPU_WFX_CLKRUN;
        end
        CPU_WFX_QRUN       : begin
          cb_wfxqreqn_nxt = 1'b1;
          wfx_qstate_nxt  = wfx_qstate_exit_run ? CPU_WFX_QREQUEST:
                                                  CPU_WFX_QRUN;
        end
        CPU_WFX_QREQUEST   : begin
          cb_wfxqreqn_nxt = 1'b0;
          wfx_qstate_nxt  = ~cpu_wfxqacceptn_q ? CPU_WFX_QSTOPPED:  
                             cpu_wfxqdeny_q    ? CPU_WFX_QCONTINUE: 
                                                 CPU_WFX_QREQUEST;  
        end
        CPU_WFX_QEXIT      : begin
          cb_wfxqreqn_nxt = 1'b1;
          wfx_qstate_nxt  = cpu_wfxqacceptn_q ? CPU_WFX_QRUN_NOACK:
                                                CPU_WFX_QEXIT;
        end
        CPU_WFX_QRUN_NOACK : begin
          cb_wfxqreqn_nxt = 1'b1;
          wfx_qstate_nxt  = wfx_qstate_exit_noack ? CPU_WFX_QRUN:
                            wfx_qstate_exit_run   ? CPU_WFX_QREQUEST:
                                                    CPU_WFX_QRUN_NOACK;
        end
        CPU_WFX_QCONTINUE  : begin
          cb_wfxqreqn_nxt = 1'b1;
          wfx_qstate_nxt  = ~cpu_wfxqdeny_q ? CPU_WFX_QRUN_NOACK:
                                              CPU_WFX_QCONTINUE;
        end
        CPU_WFX_LOGRESET   : begin
          cb_wfxqreqn_nxt = 1'b0;
          wfx_qstate_nxt  = ~cpu_wfxqacceptn_q ? CPU_WFX_QSTOPPED: 
                                                 CPU_WFX_LOGRESET; 
        end
        CPU_WFX_EMU_ENTRY   : begin
          cb_wfxqreqn_nxt = sys_cpu_idle_reset_req_sync;
          wfx_qstate_nxt  = (~warmreset_core_logical & ~sys_cpu_idle_reset_req_sync) ? CPU_WFX_EMU_ENTRY:
                                                                                       CPU_WFX_EMU_RESET;
        end
        CPU_WFX_EMU_RESET   : begin
          cb_wfxqreqn_nxt = 1'b1;
          wfx_qstate_nxt  = (warmreset_core_logical | sys_cpu_idle_reset_req_sync) ? CPU_WFX_EMU_RESET:
                                                                                     CPU_WFX_QEXIT;
        end
        default            : begin
          cb_wfxqreqn_nxt = 1'bx;
          wfx_qstate_nxt  = wfx_qstate_t'('x);
        end
      endcase
    end

   assign wfx_qstate_dbg  =  wfx_emureset ? CPU_WFX_EMU_ENTRY :
                            (wfx_logreset ? (~cpu_wfxqacceptn_q ? CPU_WFX_QSTOPPED:CPU_WFX_LOGRESET):
                                              wfx_qstate_nxt);

   assign cb_wfxqreqn_dbg = wfx_emureset ? sys_cpu_idle_reset_req_sync : (wfx_logreset ? '0 : cb_wfxqreqn_nxt);

   always_ff @(posedge clk or negedge poreset_n)
     if (~poreset_n) begin   
       cb_wfxqreqn_int <= 1'b0;
       wfx_qstate      <= CPU_WFX_QSTOPPED;
     end else begin
       cb_wfxqreqn_int <= cb_wfxqreqn_dbg;
       wfx_qstate      <= wfx_qstate_dbg;
     end

   always_ff @(posedge clk or negedge reset_n)
     if (~reset_n) begin   
       wfe_event_block_raw_d1 <= '0;
     end else  begin
       wfe_event_block_raw_d1 <= wfe_event_block_raw;
     end

   assign cpu_sys_wfx_qstate_run_ns = wfx_qstate_run_ns;
   always_ff @(posedge clk or negedge reset_n)
     if (~reset_n) begin
       cpu_wfxqacceptn_q      <= 1'b0;
       cpu_wfxqdeny_q         <= 1'b0;
       cpu_sys_wfx_qstate_run <= 1'b0;
     end else  begin
       cpu_wfxqacceptn_q      <= cpu_wfxqacceptn_new;
       cpu_wfxqdeny_q         <= cpu_wfxqdeny_new;
       cpu_sys_wfx_qstate_run <= wfx_qstate_run_ns;
     end
   assign cpu_wfxqdeny_new    =  wfx_qstate_emu ? 1'b0 :
                                (cpu_wfxqdeny                                          |
                                ((wfx_qstate == CPU_WFX_QCONTINUE) & ~cpu_wfxqacceptn) |
                                ((wfx_qstate == CPU_WFX_QREQUEST) ? ((~cpu_intfidle | cpu_wfxqdeny_q    ) ? ~cpu_wfxqacceptn : 1'b0) : 1'b0));

   assign cpu_wfxqacceptn_new =   wfx_qstate_emu ? 1'b1 :
                                ((wfx_qstate == CPU_WFX_QREQUEST) ? (( cpu_intfidle | ~cpu_wfxqacceptn_q) ?  cpu_wfxqacceptn : 1'b1) :
                                ((wfx_qstate == CPU_WFX_QCONTINUE) ? 1'b1 : cpu_wfxqacceptn));
  end
 else
  begin : no_cpu_qchan
   assign cb_wfxqreqn = 1'b0;
   assign cb_wfxqreqn_dbg = 1'b0;
   assign cb_wfxqreqn_int = 1'b1;
   assign cb_wfxqreqn_nxt = 1'b1;
   assign cpu_wfxqacceptn_q = 1'b0;
   assign cpu_wfxqdeny_q = 1'b0;
   assign cpu_wfxqacceptn_new = 1'b0;
   assign cpu_wfxqdeny_new = 1'b0;
   assign cpu_sys_wfx_qstate_run = 1'b0;
   assign cpu_sys_wfx_qstate_run_ns = 1'b0;
   assign wfx_qstate_run_ns = 1'b0;
   assign wfx_qstate_exit = 1'b0;
   assign wfx_qstate_exit_run = 1'b0;
   assign wfx_qstate_exit_noack = 1'b0;
   assign wfx_qstate_stopped_ns = 1'b1;
   assign wfx_qstate_qrun = 1'b0;
   assign wfx_qstate = CPU_WFX_QSTOPPED;
   assign wfx_qstate_nxt = CPU_WFX_QSTOPPED;
   assign wfx_qstate_dbg = CPU_WFX_QSTOPPED;
   assign wfxqactive = 1'b0;
   assign in_idle_wfx = 1'b0;
   assign in_idle_wfe = 1'b0;
   assign in_idle_wfi = 1'b0;
   assign req_idle_wfx = 1'b0;
   assign wfx_stop_exit = 1'b0;
   assign wfe_event_block = 1'b0;
   assign wfe_event_block_raw = 1'b0;
   assign wfe_event_block_raw_d1 = 1'b0;
   assign wfx_logreset = 1'b0;
   assign wfxqc_cpu_archcgen_q = 1'b0;
   assign wfx_emureset = 1'b0;
   assign wfx_qstate_emu = 1'b0;
  end
endgenerate

  assign cpu_sys_idle_pactive_run                  = idle_pactive_run;
  assign cpu_sys_idle_paccept                      = idle_paccept;
  assign cpu_sys_idle_pdeny                        = idle_pdeny;
  assign cpu_sys_idle_wfireqn[NUM_THREADS-1:0]     = idle_wfireqn[NUM_THREADS-1:0];
  assign cpu_sys_idle_wfereq[NUM_THREADS-1:0]      = idle_wfereq[NUM_THREADS-1:0];
  assign cpu_sys_idle_dbgnopwrdwn                  = idle_dbgnopwrdwn;
  assign cpu_sys_idle_pactive_warmrst              = idle_pactive_warmrst;
  assign cpu_sys_idle_reset_ack                    = idle_reset_ack;
  assign idle_in_wfx_ret                           = (idle_fsm == IDLE_FSM_WFI_RET) |
                                                     (idle_fsm == IDLE_FSM_WFE_RET);


    assign disable_assertion = 1'b0;
endmodule
