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



module perseus_cb_sys_slice
#(
  parameter NUM_CMPXPES   = 1,
  parameter SYNC_LEVELS   = 2
)
(
  input  wire logic                   periphclk,
  input  wire logic                   nsysporeset,
  input  wire logic                   nsysreset,
  input  wire logic                   sys_dftcgen,
  input  wire logic [1:0]             sys_dftrstdisable,
  input  wire logic                   sys_dftcoreclkdisable,
  input  wire logic                   sys_dftramhold,
  input  wire logic                   sys_dftmcphold,
  input  wire logic                   sys_dftholddisable,
  input  wire logic                   sys_dftstretchclkbypass,
  input  wire logic                   cpu_sys_elastopclock,
  input  wire logic [NUM_CMPXPES-1:0] cpu_sys_eventstrmdisable,

  output      logic [NUM_CMPXPES-1:0] cpu_sys_eventstrmdisable_sync,
  output      logic                   sys_cpu_dftcgen,
  output      logic [1:0]             sys_cpu_dftrstdisable,
  output      logic                   sys_cpu_dftramhold,
  output      logic                   sys_cpu_dftmcphold,
  output      logic                   sys_cpu_dftholddisable,
  output      logic                   sys_cpu_dftstretchclkbypass,
  output      logic                   cb_elastopclock,
  output      logic                   force_rcg_enable

);

  assign sys_cpu_dftcgen                = sys_dftcgen;
  assign sys_cpu_dftrstdisable[1:0]     = sys_dftrstdisable[1:0];
  assign sys_cpu_dftramhold             = sys_dftramhold;
  assign sys_cpu_dftmcphold             = sys_dftmcphold;
  assign sys_cpu_dftholddisable         = sys_dftholddisable;
  assign sys_cpu_dftstretchclkbypass    = sys_dftstretchclkbypass;

  perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_elastopclock_sync (
       .clk     (periphclk),
       .reset_n (nsysporeset),
       .din_i   (cpu_sys_elastopclock),
       .dout_o  (cb_elastopclock)
       );

  for( genvar j = 0; j < NUM_CMPXPES; j = j + 1) begin : g_j
    perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_cpu_sys_eventstrmdisable_sync (
         .clk     (periphclk),
         .reset_n (nsysporeset),
         .din_i   (cpu_sys_eventstrmdisable[j]),
         .dout_o  (cpu_sys_eventstrmdisable_sync[j])
         );
  end

  always_ff @(posedge periphclk or negedge nsysreset) begin
    if (~nsysreset)
      force_rcg_enable <= {1{1'b1}};
    else
      force_rcg_enable <= 1'b0;
  end

endmodule
