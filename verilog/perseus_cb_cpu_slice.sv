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



module perseus_cb_cpu_slice
#(
  parameter NUM_CMPXCORES = 1,
  parameter NUM_CMPXPES   = 1,
  parameter SYNC_LEVELS   = 1
)
(
  input  wire logic                     clk,
  input  wire logic                     nwarmreset,
  input  wire logic                     ndbgreset,
  input  wire logic [NUM_CMPXCORES-1:0] cpu_ncorefaultirq,
  input  wire logic [NUM_CMPXCORES-1:0] cpu_ncoreerrirq,
  input  wire logic                     cpu_ncomplexfaultirq,
  input  wire logic                     cpu_ncomplexerrirq,
  input  wire logic                     cpu_neonqacceptn,
  input  wire logic                     cpu_neonqdeny,
  input  wire logic                     cpu_elastopclock,
  input  wire logic [NUM_CMPXPES-1:0]   cpu_eventstrmdisable,
  input  wire logic                     sys_cpu_neon_qreq,
  input  wire logic                     sys_cpu_discacheinvld,
  input  wire logic                     sys_cpu_dftcgen,
  input  wire logic [1:0]               sys_cpu_dftrstdisable,
  input  wire logic                     sys_cpu_dftramhold,
  input  wire logic                     sys_cpu_dftmcphold,
  input  wire logic                     sys_cpu_dftholddisable,
  input  wire logic                     sys_cpu_dftstretchclkbypass,
  input  wire logic                     crg_mbistreq,

  output      logic                     cb_discacheinvld,
  output      logic                     cb_dftcgen,
  output      logic                     cb_dftrstdisable,
  output      logic                     cb_dftramhold,
  output      logic                     cb_dftmcphold,
  output      logic                     cb_dftholddisable,
  output      logic                     cb_dftstretchclkbypass,
  output      logic                     cb_neonqreqn,
  output      logic                     cb_mbistreq,
  output      logic [NUM_CMPXCORES-1:0] cpu_sys_corefaultirq,
  output      logic [NUM_CMPXCORES-1:0] cpu_sys_coreerrirq,
  output      logic                     cpu_sys_complexfaultirq,
  output      logic                     cpu_sys_complexerrirq,
  output      logic                     cpu_sys_neon_qaccept,
  output      logic                     cpu_sys_neon_qdeny,
  output      logic                     cpu_sys_elastopclock,
  output      logic [NUM_CMPXPES-1:0]   cpu_sys_eventstrmdisable,
  output      logic                     poreset_n,
  output      logic                     reset_n,
  output      logic                     dftcgen,
  output      logic                     force_rcg_enable
);


  logic                                cb_neonqreq;
  logic            [NUM_CMPXCORES-1:0] cpu_coreerrirq;
  logic            [NUM_CMPXCORES-1:0] cpu_corefaultirq;
  logic                                cpu_complexerrirq;
  logic                                cpu_complexfaultirq;
  logic                                cpu_neonqaccept;
  logic                                irq_qactive_ns;
  logic                                sys_cpu_discacheinvld_sync;


  perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_sys_cpu_discacheinvld_sync (
        .clk     (clk),
        .reset_n (1'b1),    
        .din_i   (sys_cpu_discacheinvld),
        .dout_o  (sys_cpu_discacheinvld_sync)
        );

  assign cb_discacheinvld = sys_cpu_discacheinvld_sync | cb_mbistreq;

  perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_cb_neonqreq_sync (
       .clk     (clk),
       .reset_n (poreset_n),
       .din_i   (sys_cpu_neon_qreq),
       .dout_o  (cb_neonqreq)
       );

  assign cb_neonqreqn = ~cb_neonqreq;
  assign cb_mbistreq = crg_mbistreq;

  assign cb_dftcgen             = sys_cpu_dftcgen;
  assign cb_dftrstdisable       = sys_cpu_dftrstdisable[0];
  assign cb_dftramhold          = sys_cpu_dftramhold;
  assign cb_dftmcphold          = sys_cpu_dftmcphold;
  assign cb_dftholddisable      = sys_cpu_dftholddisable;
  assign cb_dftstretchclkbypass = sys_cpu_dftstretchclkbypass;

  assign cpu_neonqaccept                      = ~cpu_neonqacceptn;
  assign cpu_corefaultirq[NUM_CMPXCORES-1:0]  = ~cpu_ncorefaultirq;
  assign cpu_coreerrirq  [NUM_CMPXCORES-1:0]  = ~cpu_ncoreerrirq;
  assign cpu_complexfaultirq                  = ~cpu_ncomplexfaultirq;
  assign cpu_complexerrirq                    = ~cpu_ncomplexerrirq;

  always_ff @(posedge clk or negedge poreset_n) begin
    if (~poreset_n)
      cpu_sys_neon_qaccept <= 1'b0;
    else
      cpu_sys_neon_qaccept <= cpu_neonqaccept;
  end

  always_ff @(posedge clk or negedge poreset_n) begin
    if (~poreset_n)
      cpu_sys_neon_qdeny <= 1'b0;
    else
      cpu_sys_neon_qdeny <= cpu_neonqdeny;
  end

  always_ff @(posedge clk or negedge poreset_n) begin
    if (~poreset_n)
      cpu_sys_elastopclock <= 1'b0;
    else
      cpu_sys_elastopclock <= cpu_elastopclock;
  end

  always_ff @(posedge clk or negedge poreset_n) begin
    if (~poreset_n)
      cpu_sys_corefaultirq[NUM_CMPXCORES-1:0] <= {NUM_CMPXCORES{1'b0}};
    else
      cpu_sys_corefaultirq[NUM_CMPXCORES-1:0] <= cpu_corefaultirq[NUM_CMPXCORES-1:0];
  end

  always_ff @(posedge clk or negedge poreset_n) begin
    if (~poreset_n)
      cpu_sys_coreerrirq[NUM_CMPXCORES-1:0] <= {NUM_CMPXCORES{1'b0}};
    else
      cpu_sys_coreerrirq[NUM_CMPXCORES-1:0] <= cpu_coreerrirq[NUM_CMPXCORES-1:0];
  end

  always_ff @(posedge clk or negedge poreset_n) begin
    if (~poreset_n)
      cpu_sys_complexfaultirq <= 1'b0;
    else
      cpu_sys_complexfaultirq <= cpu_complexfaultirq;
  end

  always_ff @(posedge clk or negedge poreset_n) begin
    if (~poreset_n)
      cpu_sys_complexerrirq <= 1'b0;
    else
      cpu_sys_complexerrirq <= cpu_complexerrirq;
  end

  always_ff @(posedge clk or negedge poreset_n) begin
    if (~poreset_n)
      cpu_sys_eventstrmdisable[(NUM_CMPXPES-1):0] <= {(((NUM_CMPXPES-1))-(0)+1){1'b0}};
    else
      cpu_sys_eventstrmdisable[(NUM_CMPXPES-1):0] <= cpu_eventstrmdisable[(NUM_CMPXPES-1):0];
  end

  assign poreset_n = ndbgreset;

  assign reset_n  = nwarmreset;

  assign dftcgen = sys_cpu_dftcgen;


  always_ff @(posedge clk or negedge reset_n) begin
    if (~reset_n)
      force_rcg_enable <= {1{1'b1}};
    else
      force_rcg_enable <= 1'b0;
  end

endmodule
