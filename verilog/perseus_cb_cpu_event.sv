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



module perseus_cb_cpu_event
#(
  parameter CMPXABLE        = 0,
  parameter NUM_CMPXPES     = 2,
  parameter CPU_SYNC_LEVELS = 2
)
(

  input wire logic                      clk,
  input wire logic                      reset_n,

  input wire logic                      dftcgen,
  input wire logic                      force_rcg_enable,

  output     logic   [NUM_CMPXPES-1:0]  cb_eventi,
  input wire logic   [NUM_CMPXPES-1:0]  cpu_evento,

  input wire logic   [NUM_CMPXPES-1:0]  cpu_coreinstrret,

  input wire logic                      cpu_neonqactive,

  input wire logic   [NUM_CMPXPES-1:0]  sys_cpu_eventi_req,
  output     logic   [NUM_CMPXPES-1:0]  cpu_sys_eventi_ack,

  output     logic                      cpu_sys_neon_qactive_req,
  input wire logic                      sys_cpu_neon_qactive_ack,

  output     logic                      cpu_sys_evento_req,
  input wire logic                      sys_cpu_evento_ack,

  output     logic   [NUM_CMPXPES-1:0]  cpu_sys_coreinstrret_req,
  input wire logic   [NUM_CMPXPES-1:0]  sys_cpu_coreinstrret_ack,

  input wire logic   [NUM_CMPXPES-1:0]  wfe_event_block,
  output     logic   [NUM_CMPXPES-1:0]  event_mst_qactive,

  input wire logic                      event_clk_qreqn,
  output     logic                      event_clk_qacceptn,
  output     logic                      event_clk_qdeny,
  output     logic                      event_clk_qactive,

  input wire logic                      event_powerdown_qreqn,
  output     logic                      event_powerdown_qacceptn,
  output     logic                      event_powerdown_qdeny,
  output     logic                      event_powerdown_qactive,

  output     logic                      cpu_sys_event_powerdown_qreqn,
  input wire logic                      sys_cpu_event_powerdown_qacceptn

  );


  logic                                   block_activity_cg;
  logic [NUM_CMPXPES-1:0]                 block_activity_master;
  logic                                   clk_g;
  logic [NUM_CMPXPES-1:0]                 coreinstrret_slv_qactive;
  logic                                   cpu_event_rcg_en;
  logic                                   event_slv_qactive;
  logic                                   nxt_cpu_sys_neon_qactive_req;
  logic                                   nxt_event_clk_qactive;
  logic                                   nxt_event_powerdown_qactive;
  logic                                   sys_cpu_neon_qactive_ack_sync;
  logic                                   sys_cpu_powerdown_qacceptn_sync;
  logic [NUM_CMPXPES-1:0]                 unused_coreinstrret_slv_fsm_idle;
  logic                                   unused_event_slv_fsm_idle;
  logic                                   cpu_evento_all;


  assign cpu_evento_all = (|cpu_evento);

  perseus_cb_async_event_slave #(
    .SYNC_LEVELS ( CPU_SYNC_LEVELS ),
    .CPU_DOMAIN  ( 1               )
  ) u_perseus_cb_async_evento_slave
  (
       .clk                 (clk_g),
       .reset_n             (reset_n),
       .events              (cpu_evento_all),
       .event_async_req     (cpu_sys_evento_req),
       .event_async_ack     (sys_cpu_evento_ack),
       .event_slv_qactive   (event_slv_qactive),
       .event_slv_fsm_idle  (unused_event_slv_fsm_idle),
       .block_activity      (1'b0),
       .stall               (1'b0)
  );


  for( genvar i=0 ; i < NUM_CMPXPES ; i=i+1 )  begin : g_i
    if (CMPXABLE) begin : gen_block_cmpx
       assign block_activity_master[i] = block_activity_cg | wfe_event_block[i];
    end
    else begin : gen_block_nocmpx
       assign block_activity_master[i] = block_activity_cg;
    end

    perseus_cb_async_event_master #(
     .SYNC_LEVELS (CPU_SYNC_LEVELS),
     .CPU_DOMAIN  (1)
    ) u_perseus_cb_async_eventi_master
    (
        .clk                 (clk_g),
        .clk_fr              (clk),
        .reset_n             (reset_n),
        .eventm              (cb_eventi[i]),
        .event_async_req     (sys_cpu_eventi_req[i]),
        .event_async_ack     (cpu_sys_eventi_ack[i]),
        .event_mst_qactive   (event_mst_qactive[i]),
        .block_activity      (block_activity_master[i])
    );

    perseus_cb_async_event_slave #(
           .SYNC_LEVELS (CPU_SYNC_LEVELS),
           .CPU_DOMAIN (1)
    ) u_perseus_cb_async_coreinstrret_slave
    (
        .clk                 (clk_g),
        .reset_n             (reset_n),
        .events              (cpu_coreinstrret[i]),
        .event_async_req     (cpu_sys_coreinstrret_req[i]),
        .event_async_ack     (sys_cpu_coreinstrret_ack[i]),
        .event_slv_qactive   (coreinstrret_slv_qactive[i]),
        .event_slv_fsm_idle  (unused_coreinstrret_slv_fsm_idle[i]),
        .block_activity      (1'b0),
        .stall               (1'b0)
    );
  end


  perseus_cdc_syncn_cpu #(.LEVELS(CPU_SYNC_LEVELS)) u_cdc_sys_cpu_neon_qactive_ack_sync
         (
           .clk     (clk_g),
           .reset_n (reset_n),
           .din_i   (sys_cpu_neon_qactive_ack),
           .dout_o  (sys_cpu_neon_qactive_ack_sync)
         );

  assign nxt_cpu_sys_neon_qactive_req = cpu_neonqactive | (cpu_sys_neon_qactive_req & ~sys_cpu_neon_qactive_ack_sync);

  always_ff @(posedge clk_g or negedge reset_n) begin
    if (~reset_n)
      cpu_sys_neon_qactive_req <= 1'b0;
    else
      cpu_sys_neon_qactive_req <= nxt_cpu_sys_neon_qactive_req;
  end


  perseus_cdc_syncn_cpu #(.LEVELS(CPU_SYNC_LEVELS)) u_cdc_sys_cpu_powerdown_qacceptn_sync (
            .clk     (clk),
            .reset_n (reset_n),
            .din_i   (sys_cpu_event_powerdown_qacceptn),
            .dout_o  (sys_cpu_powerdown_qacceptn_sync));

  assign cpu_sys_event_powerdown_qreqn = event_powerdown_qreqn;

  assign event_powerdown_qacceptn = sys_cpu_powerdown_qacceptn_sync;
  assign event_powerdown_qdeny    = 1'b0;

  assign nxt_event_powerdown_qactive =  event_slv_qactive |                                     
                                       (|coreinstrret_slv_qactive[NUM_CMPXPES-1:0]) |           
                                       cpu_sys_neon_qactive_req|sys_cpu_neon_qactive_ack_sync | 
                                       cpu_evento_all | cpu_neonqactive | (|cpu_coreinstrret[NUM_CMPXPES-1:0]) ;  

  always_ff @(posedge clk or negedge reset_n) begin
    if (~reset_n)
      event_powerdown_qactive <= 1'b0;
    else
      event_powerdown_qactive <= nxt_event_powerdown_qactive;
  end

  assign nxt_event_clk_qactive =   (|event_mst_qactive[NUM_CMPXPES-1:0]) | nxt_event_powerdown_qactive;

  always_ff @(posedge clk or negedge reset_n) begin
    if (~reset_n)
      event_clk_qactive <= 1'b0;
    else
      event_clk_qactive <= nxt_event_clk_qactive;
  end

  perseus_cb_qch_slave #(
        .STOPPED_IN_RESET (0)
  ) u_perseus_cb_qch_slave_cg (
                  .clk                       (clk),
                  .reset_n                   (reset_n),

                  .qreqn_i                   (event_clk_qreqn),
                  .qacceptn_o                (event_clk_qacceptn),
                  .qdeny_o                   (event_clk_qdeny),

                  .current_activity_i        (nxt_event_clk_qactive),
                  .block_activity_o          (block_activity_cg),

                  .qch_slave_en_i            (1'b1)
                 );




  assign cpu_event_rcg_en    =  nxt_event_clk_qactive |                    
                                force_rcg_enable;

  perseus_cell_clkgate u_cpu_event_rcg     (
                                    .clk       (clk),
                                    .enable_i  (cpu_event_rcg_en),
                                    .dftcgen   (dftcgen),
                                    .clk_gated (clk_g));




 endmodule
