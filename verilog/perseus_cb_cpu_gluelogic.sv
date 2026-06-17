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

module perseus_cb_cpu_gluelogic
 #(
    parameter NUM_CHI = 2
  ) (
    input  wire logic clk,
    input  wire logic reset_n,

    output      logic chi_linkactive_stop,
    input  wire logic chi_linkactive_stopm0,
    input  wire logic chi_linkactive_stopm1,

    output      logic cpu_sys_chi_clk_qactive_o      ,
    input  wire logic idle_sysclk_req_i              ,
    input  wire logic idle_syscoh_handshake_i        ,

    input  wire logic cpu_sys_chi_clk_qactivem0_i    ,
    output      logic idle_sysclk_reqm0_o            ,
    output      logic idle_syscoh_handshakem0_o      ,

    input  wire logic cpu_sys_chi_clk_qactivem1_i    ,
    output      logic idle_sysclk_reqm1_o            ,
    output      logic idle_syscoh_handshakem1_o
);
  logic cpu_chi_clk_qactive_in;
  logic cpu_chi_clk_qactive_q;

  assign idle_sysclk_reqm0_o          = idle_sysclk_req_i       ;
  assign idle_syscoh_handshakem0_o    = idle_syscoh_handshake_i ;

  if(NUM_CHI>1) begin: g_chi2
    assign idle_sysclk_reqm1_o          = idle_sysclk_req_i         ;
    assign idle_syscoh_handshakem1_o    = idle_syscoh_handshake_i   ;

    assign cpu_chi_clk_qactive_in    = cpu_sys_chi_clk_qactivem0_i | cpu_sys_chi_clk_qactivem1_i;
    always_ff @(posedge clk or negedge reset_n) begin
      if (~reset_n)
        cpu_chi_clk_qactive_q  <= 1'b0;
      else
        cpu_chi_clk_qactive_q  <= cpu_chi_clk_qactive_in;
    end
    assign cpu_sys_chi_clk_qactive_o = cpu_chi_clk_qactive_q;

    assign chi_linkactive_stop = chi_linkactive_stopm0 & chi_linkactive_stopm1;

  end else begin: g_chi1
    assign cpu_sys_chi_clk_qactive_o    = cpu_sys_chi_clk_qactivem0_i ;

    assign idle_sysclk_reqm1_o          = 1'b0;
    assign idle_syscoh_handshakem1_o    = 1'b0;
    assign chi_linkactive_stop          = chi_linkactive_stopm0;
  end


endmodule
