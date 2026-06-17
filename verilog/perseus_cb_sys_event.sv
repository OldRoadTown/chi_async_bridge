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




module perseus_cb_sys_event
#(
  parameter NUM_CMPXCORES   = 1,
  parameter NUM_CMPXPES     = 1,
  parameter NUM_THREADS     = 1,
  parameter SYS_SYNC_LEVELS = 2
)
(
  input wire logic                                  periphclk,
  input wire logic                                  nsysreset,

  input wire logic                                  sys_eventi,
  input wire logic   [NUM_CMPXPES-1:0]              tm_wfe_event,
  output     logic                                  cb_evento,
  output     logic   [NUM_CMPXPES-1:0]              cb_coreinstrret,
  output     logic                                  neon_qactive,

  output     logic   [NUM_CMPXPES-1:0]              sys_cpu_eventi_req,
  input wire logic   [NUM_CMPXPES-1:0]              cpu_sys_eventi_ack,

  input wire logic                                  cpu_sys_evento_req,
  output     logic                                  sys_cpu_evento_ack,

  input wire logic   [NUM_CMPXPES-1:0]              cpu_sys_coreinstrret_req,
  output     logic   [NUM_CMPXPES-1:0]              sys_cpu_coreinstrret_ack,

  input wire logic                                  cpu_sys_event_powerdown_qreqn,
  output     logic                                  sys_cpu_event_powerdown_qacceptn,

  input wire logic                                  cpu_sys_neon_qactive_req,
  output     logic                                  sys_cpu_neon_qactive_ack,

  output     logic  [NUM_CMPXPES-1:0]               event_cpu_wakeup,

  input wire logic   [NUM_CMPXCORES-1:0]            wfx_ret_allowed,
  input wire logic   [NUM_CMPXCORES-1:0]            cpm_block_event

  );

  logic                                   block_activity_pwrdn;
  logic [NUM_CMPXPES-1:0]                 block_activity_ret;
  logic [NUM_CMPXPES-1:0]                 block_activity;
  logic                                   clk;
  logic [NUM_CMPXPES-1:0]                 coreinstrret_mst_qactive;
  logic                                   cpu_sys_neon_qactive_req_sync;
  logic                                   cpu_sys_powerdown_qreqn_sync;
  logic                                   event_idle;
  logic                                   event_mst_qactive;
  logic [NUM_CMPXPES-1:0]                 event_slv_fsm_idle;
  logic [NUM_CMPXPES-1:0]                 event_slv_qactive;
  logic [NUM_CMPXPES-1:0]                 nxt_event_cpu_wakeup;
  logic                                   nxt_sys_cpu_event_powerdown_qacceptn;
  logic                                   reset_n;
  logic [NUM_CMPXPES-1:0]                 sys_eventi_int;
  logic                                   sys_eventi_q;
  logic [NUM_CMPXPES-1:0]                 wfx_ret_allowed_int;
  logic [NUM_CMPXPES-1:0]                 cpm_block_event_int;
  logic [NUM_CMPXPES-1:0]                 stall_eventi;

  assign clk = periphclk;
  assign reset_n = nsysreset;

  for( genvar j=0; j < NUM_CMPXPES; j++ ) begin:g_ret
    assign wfx_ret_allowed_int[j] = {NUM_THREADS{wfx_ret_allowed[j]}};
    assign cpm_block_event_int[j] = {NUM_THREADS{cpm_block_event[j]}};
  end

  assign stall_eventi = wfx_ret_allowed_int | cpm_block_event_int;

  always_ff @(posedge clk or negedge reset_n) begin
    if (~reset_n)
      sys_eventi_q <= 1'b0;
    else
      sys_eventi_q <= sys_eventi;
  end

  assign sys_eventi_int[NUM_CMPXPES-1:0]= {NUM_CMPXPES{sys_eventi_q}}|  tm_wfe_event[NUM_CMPXPES-1:0];



  perseus_cb_async_event_master #(
    .SYNC_LEVELS (SYS_SYNC_LEVELS),
    .CPU_DOMAIN (0)
  ) u_perseus_cb_async_evento_master
  (
       .clk                 (clk),
       .clk_fr              (clk),
       .reset_n             (reset_n),
       .eventm              (cb_evento),
       .event_async_req     (cpu_sys_evento_req),
       .event_async_ack     (sys_cpu_evento_ack),
       .event_mst_qactive   (event_mst_qactive),
       .block_activity      (1'b0)
  );
  for (genvar i=0 ; i < NUM_CMPXPES ; i=i+1)  begin : g_i

    perseus_cb_async_event_slave #(
     .SYNC_LEVELS (SYS_SYNC_LEVELS),
     .CPU_DOMAIN (0)
    ) u_perseus_cb_async_eventi_slave
    (
        .clk                 (clk),
        .reset_n             (reset_n),
        .events              (sys_eventi_int[i]),
        .event_async_req     (sys_cpu_eventi_req[i]),
        .event_async_ack     (cpu_sys_eventi_ack[i]),
        .event_slv_qactive   (event_slv_qactive[i]),
        .event_slv_fsm_idle  (event_slv_fsm_idle[i]),
        .block_activity      (block_activity[i]),
        .stall               (stall_eventi[i])
    );

    perseus_cb_async_event_master #(
     .SYNC_LEVELS (SYS_SYNC_LEVELS),
     .CPU_DOMAIN (0)
    ) u_perseus_cb_async_coreinstrret_master
    (
       .clk                 (clk),
       .clk_fr              (clk),
       .reset_n             (reset_n),
       .eventm              (cb_coreinstrret[i]),
       .event_async_req     (cpu_sys_coreinstrret_req[i]),
       .event_async_ack     (sys_cpu_coreinstrret_ack[i]),
       .event_mst_qactive   (coreinstrret_mst_qactive[i]),
       .block_activity      (1'b0)
     );
   end

  perseus_cdc_syncn_sys #(.LEVELS(SYS_SYNC_LEVELS)) u_cdc_cpu_sys_neon_qactive_req_sync
  (
    .clk     (clk),
    .reset_n (reset_n),
    .din_i   (cpu_sys_neon_qactive_req),
    .dout_o  (cpu_sys_neon_qactive_req_sync)
  );

  always_ff @(posedge clk or negedge reset_n) begin
    if (~reset_n)
      sys_cpu_neon_qactive_ack <= 1'b0;
    else
      sys_cpu_neon_qactive_ack <= cpu_sys_neon_qactive_req_sync;
  end

  assign neon_qactive = cpu_sys_neon_qactive_req_sync;


  perseus_cdc_syncn_sys #(.LEVELS(SYS_SYNC_LEVELS)) u_cdc_cpu_sys_powerdown_qreqn_sync (
    .clk     (clk),
    .reset_n (reset_n),
    .din_i   (cpu_sys_event_powerdown_qreqn),
    .dout_o  (cpu_sys_powerdown_qreqn_sync));

  assign block_activity_pwrdn = ~cpu_sys_powerdown_qreqn_sync;

  for( genvar pe=0; pe < NUM_CMPXPES; pe++ ) begin:g_blk_act
    assign block_activity_ret[pe] = cpm_block_event[pe];
    assign block_activity[pe]     = block_activity_ret[pe] | block_activity_pwrdn;
  end

  assign nxt_sys_cpu_event_powerdown_qacceptn = (~event_idle & sys_cpu_event_powerdown_qacceptn) | cpu_sys_powerdown_qreqn_sync;


  always_ff @(posedge clk or negedge reset_n) begin
    if (~reset_n)
      sys_cpu_event_powerdown_qacceptn <= 1'b0;
    else
      sys_cpu_event_powerdown_qacceptn <= nxt_sys_cpu_event_powerdown_qacceptn;
  end

  assign event_idle     =     ~event_mst_qactive &                             
                              ~(|coreinstrret_mst_qactive[NUM_CMPXPES-1:0]) &  
                              (&event_slv_fsm_idle[NUM_CMPXPES-1:0]);          

  assign nxt_event_cpu_wakeup = event_slv_qactive;   

  always_ff @(posedge clk or negedge reset_n) begin
    if (~reset_n)
      event_cpu_wakeup <= '0;
    else
      event_cpu_wakeup <= nxt_event_cpu_wakeup;
  end


endmodule
