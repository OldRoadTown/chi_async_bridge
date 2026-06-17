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

module perseus_cb_sys_gluelogic
  #(
    parameter NUM_CHI         = 2,
    parameter SYS_SYNC_LEVELS = 2,
    parameter ASYNC_BRIDGE    = 1
  ) (
    input  wire logic clk,
    input  wire logic reset_n,

    input  wire logic cmpx_syscoreq_i            ,
    output      logic cmpx_syscoreq_o            ,
    input  wire logic chi_syscoackm0_i           ,
    output      logic sys_cpu_syscoack_o         ,

    output      logic chi_cpu_wakeup_o           ,
    input  wire logic chi_cpu_wakeupm0_i         ,

    output      logic chi_sclk_qacceptn_o        ,
    input  wire logic chi_sclk_qacceptnm0_i      ,

    output      logic chi_sclk_qactive_o         , 
    input  wire logic chi_sclk_qactivem0_i       , 
    input  wire logic chi_clus_qactivem0_i       ,

    output      logic chi_sclk_qdeny_o           ,
    input  wire logic chi_sclk_qdenym0_i         ,

    input  wire logic chi_sclk_qreqn_i           ,
    output      logic chi_sclk_qreqnm0_o         ,

    input  wire logic cpm_chi_powerdown          ,
    output      logic block_interface_pwrdn      ,

    input  wire logic cpu_sys_chi_clk_qactive_i  ,
    output      logic cpu_sys_chi_clk_qactivem0_o,

    input  wire logic chi_syscoackm1_i           ,
    input  wire logic chi_cpu_wakeupm1_i         ,
    input  wire logic chi_sclk_qacceptnm1_i      ,
    input  wire logic chi_sclk_qactivem1_i       , 
    input  wire logic chi_sclk_qdenym1_i         ,
    output      logic chi_sclk_qreqnm1_o         ,
    output      logic cpu_sys_chi_clk_qactivem1_o
);
  logic syscoack_en;
  logic syscoack_in;
  logic syscoack_q;
  logic chi_cpu_wakeup_in;
  logic chi_cpu_wakeup_q;

  assign cpu_sys_chi_clk_qactivem0_o   = cpu_sys_chi_clk_qactive_i;

    assign chi_cpu_wakeup_in           = chi_cpu_wakeupm0_i;
    assign syscoack_in                 = chi_syscoackm0_i;
    assign syscoack_en                 = 1'b1;
    assign cpu_sys_chi_clk_qactivem1_o = 1'b0;

  always_ff @(posedge clk or negedge reset_n) begin
    if (~reset_n)
      chi_cpu_wakeup_q  <= 1'b0;
    else
      chi_cpu_wakeup_q  <= chi_cpu_wakeup_in;
  end

  assign chi_cpu_wakeup_o          = chi_cpu_wakeup_q;

  always_ff @(posedge clk or negedge reset_n) begin
    if (~reset_n)
      syscoack_q  <= 1'b0;
    else if(syscoack_en)
      syscoack_q  <= syscoack_in;
  end

  assign sys_cpu_syscoack_o = syscoack_q;

  perseus_cdc_syncn_sys #(.LEVELS(SYS_SYNC_LEVELS)) u_cdc_cmpx_syscoreq (
            .clk     (clk),
            .reset_n (reset_n),
            .din_i   (cmpx_syscoreq_i),
            .dout_o  (cmpx_syscoreq_o)
  );

  perseus_cdc_syncn_sys #(.LEVELS(SYS_SYNC_LEVELS)) u_cdc_block_pwrdn_sync
    (
      .clk     (clk),
      .reset_n (reset_n),
      .din_i   (cpm_chi_powerdown),
      .dout_o  (block_interface_pwrdn)
    );

    assign chi_sclk_qreqnm0_o  = chi_sclk_qreqn_i     ;
    assign chi_sclk_qacceptn_o = chi_sclk_qacceptnm0_i;
    assign chi_sclk_qdeny_o    = chi_sclk_qdenym0_i   ;
    assign chi_sclk_qactive_o  = chi_sclk_qactivem0_i ;
    assign chi_sclk_qreqnm1_o  = 1'b0                 ;


endmodule
