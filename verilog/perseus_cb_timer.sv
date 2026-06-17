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



module perseus_cb_timer
  import perseus_cb_pkg::*;
(
  input  wire                 periphclk,
  input  wire                 ntmreset,
  input  wire                 tm_resetreq,
  input  wire                 dftcgen,
  input  wire                 srreq,
  input  wire sri_addr_t      sraddr,
  input  wire [SRIDATA_W-1:0] srwdata,
  input  wire                 srwrite,
  input  wire [63:0]          cntvalueb_rs,
  input  wire                 force_rcg_enable,
  input  wire                 eventstrmdisable,
  input  wire                 irq,
  input  wire                 fiq,
  input  wire                 virq,
  input  wire                 vfiq,
  output wire [SRIDATA_W-1:0] srrdata,
  output wire                 tm_ncntpsirq,
  output wire                 tm_ncntpnsirq,
  output wire                 tm_ncnthpirq,
  output wire                 tm_ncnthpsirq,
  output wire                 tm_ncntvirq,
  output wire                 tm_ncnthvirq,
  output wire                 tm_ncnthvsirq,
  output wire                 tm_wfe_event,
  output wire [31:0]          tm_pwr_ctlr,
  output wire                 tm_simd_ret_ctrl_change,
  output wire                 tm_legacy_irq_wakeup
);



  reg   [3:0] cntkctl_evnti;
  reg         cntkctl_evntdir;
  reg         cntkctl_evnten;
  reg         vcnt_usr_access;
  reg         pcnt_usr_access;
  reg         cntv_usr_access;
  reg         cntp_usr_access;
  reg         cnthctl_el1pten;
  reg         cnthctl_el1pcten;
  reg         cnthctl_el0pten;
  reg         cnthctl_el0vten;
  reg   [3:0] cnthctl_evnti;
  reg         cnthctl_evntdir;
  reg         cnthctl_evnten;
  reg         cntp_kernel_access;
  reg         pcnt_kernel_access;
  reg         cntp_ctl_mask_intrpt;
  reg         cntp_ctl_mask_intrpt_ns;
  reg         cntp_ctl_timer_en;
  reg         cntp_ctl_timer_en_ns;
  reg         cntv_ctl_mask_intrpt;
  reg         cntv_ctl_timer_en;
  reg         cnthv_ctl_mask_intrpt;
  reg         cnthvs_ctl_mask_intrpt;
  reg         cnthv_ctl_timer_en;
  reg         cnthvs_ctl_timer_en;
  reg         cnthp_ctl_mask_intrpt;
  reg         cnthps_ctl_mask_intrpt;
  reg         cnthp_ctl_timer_en;
  reg         cnthps_ctl_timer_en;
  reg  [31:0] cp_cntfrq;
  reg  [63:0] cp_cntvoff;
  reg  [63:0] cp_cntp_cval;
  reg  [63:0] cp_cntp_cval_ns;
  reg  [63:0] cp_cntv_cval;
  reg  [63:0] cp_cnthv_cval;
  reg  [63:0] cp_cnthvs_cval;
  reg  [63:0] cp_cnthp_cval;
  reg  [63:0] cp_cnthps_cval;
  reg         msk_cntpsirq_rs;
  reg         msk_cntpnsirq_rs;
  reg         msk_cnthpirq_rs;
  reg         msk_cnthpsirq_rs;
  reg         msk_cntvirq_rs;
  reg         msk_cnthvirq_rs;
  reg         msk_cnthvsirq_rs;
  reg         pcnt_sample_bit;
  reg         vcnt_sample_bit;
  reg         timer_wfe_event;
  reg         pwr_ctlr_pwrdnen;
  reg   [2:0] pwr_ctlr_wfi_ret_ctrl;
  reg   [2:0] pwr_ctlr_wfe_ret_ctrl;
  reg   [2:0] pwr_ctlr_simd_ret_ctrl;
  reg         wfx_irq_qual;
  reg         wfx_fiq_qual;
  reg         wfx_virq_qual;
  reg         wfx_vfiq_qual;
  reg         simd_ret_ctrl_change;


  wire        srreq_int;
  wire        clk_timer;
  wire        cntp_ctl_int_ro;
  wire        cntp_ctl_int_ro_ns;
  wire        cntv_ctl_int_ro;
  wire        cnthv_ctl_int_ro;
  wire        cnthvs_ctl_int_ro;
  wire        cnthp_ctl_int_ro;
  wire        cnthps_ctl_int_ro;
  wire [31:0] cp_cntfrq_rd;
  wire [31:0] cp_cnthctl_rd;
  wire        cp_cnthp_cval_en;
  wire        cp_cnthps_cval_en;
  wire [31:0] cp_cnthp_tval_rd;
  wire [31:0] cp_cnthps_tval_rd;
  wire [31:0] cp_cnthp_ctl_rd;
  wire [31:0] cp_cnthps_ctl_rd;
  wire [31:0] cp_cntkctl_rd;
  wire        cp_cntp_cval_en;
  wire [31:0] cp_cntp_tval_rd;
  wire [31:0] cp_cntp_tval_ns_rd;
  wire [31:0] cp_cntp_ctl_rd;
  wire [31:0] cp_cntp_ctl_ns_rd;
  wire        cp_cntv_cval_en;
  wire        cp_cnthv_cval_en;
  wire        cp_cnthvs_cval_en;
  wire        cp_cntp_cval_ns_en;
  wire [31:0] cp_cntv_tval_rd;
  wire [31:0] cp_cntv_ctl_rd;
  wire [31:0] cp_cnthv_tval_rd;
  wire [31:0] cp_cnthvs_tval_rd;
  wire [31:0] cp_cnthv_ctl_rd;
  wire [31:0] cp_cnthvs_ctl_rd;
  wire [63:0] cp_cntpct_rd;
  wire [63:0] cp_cntvct_rd;
  wire [63:0] cp_cntvoff_rd;
  wire [63:0] nxt_cp_cval;
  wire [63:0] cp_cntp_cval_rd;
  wire [63:0] cp_cntp_cval_ns_rd;
  wire [63:0] nxt_cp_cntv_cval;
  wire [63:0] nxt_cp_cnthv_cval;
  wire [63:0] nxt_cp_cnthvs_cval;
  wire [63:0] cp_cntv_cval_rd;
  wire [63:0] cp_cnthv_cval_rd;
  wire [63:0] cp_cnthvs_cval_rd;
  wire [63:0] cp_cnthp_cval_rd;
  wire [63:0] cp_cnthps_cval_rd;
  wire [31:0] cp_cntp_tval;
  wire [31:0] cp_cntp_tval_ns;
  wire [31:0] cp_cntv_tval;
  wire [31:0] cp_cnthv_tval;
  wire [31:0] cp_cnthvs_tval;
  wire [31:0] cp_cnthp_tval;
  wire [31:0] cp_cnthps_tval;
  wire [31:0] cp_pwr_ctlr_rd;
  wire [31:0] pwr_ctlr_el1;
  wire [63:0] cp_cntpct;
  wire [63:0] cp_cntvct;
  wire  [3:0] cb_ctlr;
  wire        rd_cntfrq_el0;
  wire        rd_cntkctl_el1;
  wire        rd_cntps_tval_el1;
  wire        rd_cntp_tval_el0;
  wire        rd_cntps_ctl_el1;
  wire        rd_cntp_ctl_el0;
  wire        rd_cntv_tval_el0;
  wire        rd_cntv_ctl_el0;
  wire        rd_cnthv_tval_el2;
  wire        rd_cnthv_ctl_el2;
  wire        rd_cnthctl_el2;
  wire        rd_cnthp_tval_el2;
  wire        rd_cnthp_ctl_el2;
  wire        rd_cntpct_el0;
  wire        rd_cntvct_el0;
  wire        rd_cntvoff_el2;
  wire        rd_cntps_cval_el1;
  wire        rd_cntp_cval_el0;
  wire        rd_cntv_cval_el0;
  wire        rd_cnthv_cval_el2;
  wire        rd_cnthp_cval_el2;
  wire        rd_pwr_ctlr_el1;

  wire        rd_cnthvs_ctl_el2;
  wire        rd_cnthvs_cval_el2;
  wire        rd_cnthvs_tval_el2;
  wire        rd_cnthps_ctl_el2;
  wire        rd_cnthps_cval_el2;
  wire        rd_cnthps_tval_el2;
  wire        wr_cnthvs_ctl_el2;
  wire        wr_cnthvs_cval_el2;
  wire        wr_cnthvs_tval_el2;
  wire        wr_cnthps_ctl_el2;
  wire        wr_cnthps_cval_el2;
  wire        wr_cnthps_tval_el2;

  wire        wr_cntfrq_el0;
  wire        wr_cntkctl_el1;
  wire        wr_cntps_tval_el1;
  wire        wr_cntp_tval_el0;
  wire        wr_cntps_ctl_el1;
  wire        wr_cntp_ctl_el0;
  wire        wr_cntv_tval_el0;
  wire        wr_cntv_ctl_el0;
  wire        wr_cnthv_tval_el2;
  wire        wr_cnthv_ctl_el2;
  wire        wr_cnthctl_el2;
  wire        wr_cnthp_tval_el2;
  wire        wr_cnthp_ctl_el2;
  wire        wr_cntvoff_el2;
  wire        wr_cntps_cval_el1;
  wire        wr_cntp_cval_el0;
  wire        wr_cntv_cval_el0;
  wire        wr_cnthv_cval_el2;
  wire        wr_cnthp_cval_el2;
  wire        wr_pwr_ctlr_el1;
  wire        wr_cb_ctlr;
  wire        nxt_pcnt_sample_bit;
  wire        nxt_vcnt_sample_bit;
  wire        ptval_wr_en;
  wire [63:0] pcmp_value;
  wire [63:0] vcmp_value;
  wire [63:0] hvcmp_value;
  wire [63:0] hvscmp_value;
  wire [63:0] cmp_cntv_cval;
  wire [63:0] cmp_cnthv_cval;
  wire [63:0] cmp_cnthvs_cval;
  wire [63:0] srwdata_rst0;
  wire [1:0]  srwdata_rst1;
  wire        cntpsirq_triggered;
  wire        cntpnsirq_triggered;
  wire        cnthpirq_triggered;
  wire        cnthpsirq_triggered;
  wire        cntvirq_triggered;
  wire        cnthvsirq_triggered;
  wire        cnthvirq_triggered;
  wire        cntpsirq;
  wire        cntpnsirq;
  wire        cnthpirq;
  wire        cnthpsirq;
  wire        cntvirq;
  wire        cnthvirq;
  wire        cnthvsirq;
  wire        msk_cntpsirq;
  wire        msk_cntpnsirq;
  wire        msk_cnthpirq;
  wire        msk_cnthpsirq;
  wire        msk_cntvirq;
  wire        msk_cnthvsirq;
  wire        msk_cnthvirq;
  wire        wfe_pevnt;
  wire        wfe_vevnt;
  wire        nxt_timer_wfe_event;
  wire        timer_clock_en;
  wire        nxt_simd_ret_ctrl_change;
  wire        irq_clken;
  wire        event_clken;


  assign srreq_int = srreq & ~tm_resetreq;

  assign  timer_clock_en   =  force_rcg_enable | srreq_int | simd_ret_ctrl_change | tm_resetreq;

  perseus_cell_clkgate u_rcg (   .clk       (periphclk),
                                 .enable_i  (timer_clock_en),
                                 .dftcgen   (dftcgen),
                                 .clk_gated (clk_timer));



  assign rd_cntfrq_el0      = srreq_int & ~srwrite & (sraddr == TIMER_CNTFRQ_EL0);
  assign rd_cntkctl_el1     = srreq_int & ~srwrite & (sraddr == TIMER_CNTKCTL_EL1);
  assign rd_cntps_tval_el1  = srreq_int & ~srwrite & (sraddr == TIMER_CNTPS_TVAL_EL1);
  assign rd_cntp_tval_el0   = srreq_int & ~srwrite & (sraddr == TIMER_CNTP_TVAL_EL0);
  assign rd_cntps_ctl_el1   = srreq_int & ~srwrite & (sraddr == TIMER_CNTPS_CTL_EL1);
  assign rd_cntp_ctl_el0    = srreq_int & ~srwrite & (sraddr == TIMER_CNTP_CTL_EL0);
  assign rd_cntv_tval_el0   = srreq_int & ~srwrite & (sraddr == TIMER_CNTV_TVAL_EL0);
  assign rd_cntv_ctl_el0    = srreq_int & ~srwrite & (sraddr == TIMER_CNTV_CTL_EL0);
  assign rd_cnthv_tval_el2  = srreq_int & ~srwrite & (sraddr == TIMER_CNTHV_TVAL_EL2);
  assign rd_cnthv_ctl_el2   = srreq_int & ~srwrite & (sraddr == TIMER_CNTHV_CTL_EL2);
  assign rd_cnthctl_el2     = srreq_int & ~srwrite & (sraddr == TIMER_CNTHCTL_EL2);
  assign rd_cnthp_tval_el2  = srreq_int & ~srwrite & (sraddr == TIMER_CNTHP_TVAL_EL2);
  assign rd_cnthp_ctl_el2   = srreq_int & ~srwrite & (sraddr == TIMER_CNTHP_CTL_EL2);
  assign rd_cntpct_el0      = srreq_int & ~srwrite & (sraddr == TIMER_CNTPCT_EL0);
  assign rd_cntvct_el0      = srreq_int & ~srwrite & (sraddr == TIMER_CNTVCT_EL0);
  assign rd_cntvoff_el2     = srreq_int & ~srwrite & (sraddr == TIMER_CNTVOFF_EL2);
  assign rd_cntps_cval_el1  = srreq_int & ~srwrite & (sraddr == TIMER_CNTPS_CVAL_EL1);
  assign rd_cntp_cval_el0   = srreq_int & ~srwrite & (sraddr == TIMER_CNTP_CVAL_EL0);
  assign rd_cntv_cval_el0   = srreq_int & ~srwrite & (sraddr == TIMER_CNTV_CVAL_EL0);
  assign rd_cnthv_cval_el2  = srreq_int & ~srwrite & (sraddr == TIMER_CNTHV_CVAL_EL2);
  assign rd_cnthp_cval_el2  = srreq_int & ~srwrite & (sraddr == TIMER_CNTHP_CVAL_EL2);
  assign rd_pwr_ctlr_el1    = srreq_int & ~srwrite & (sraddr == TIMER_PWRCTLR_EL1);

  assign rd_cnthvs_ctl_el2  = srreq_int & ~srwrite & (sraddr == TIMER_CNTHVS_CTL_EL2);
  assign rd_cnthvs_cval_el2 = srreq_int & ~srwrite & (sraddr == TIMER_CNTHVS_CVAL_EL2);
  assign rd_cnthvs_tval_el2 = srreq_int & ~srwrite & (sraddr == TIMER_CNTHVS_TVAL_EL2);
  assign rd_cnthps_ctl_el2  = srreq_int & ~srwrite & (sraddr == TIMER_CNTHPS_CTL_EL2);
  assign rd_cnthps_cval_el2 = srreq_int & ~srwrite & (sraddr == TIMER_CNTHPS_CVAL_EL2);
  assign rd_cnthps_tval_el2 = srreq_int & ~srwrite & (sraddr == TIMER_CNTHPS_TVAL_EL2);


  assign wr_cntfrq_el0      = (srreq_int &  srwrite & (sraddr == TIMER_CNTFRQ_EL0))   | tm_resetreq;
  assign wr_cntkctl_el1     = (srreq_int &  srwrite & (sraddr == TIMER_CNTKCTL_EL1))  | tm_resetreq;
  assign wr_cntps_tval_el1  = (srreq_int &  srwrite & (sraddr == TIMER_CNTPS_TVAL_EL1));
  assign wr_cntp_tval_el0   = (srreq_int &  srwrite & (sraddr == TIMER_CNTP_TVAL_EL0));
  assign wr_cntps_ctl_el1   = (srreq_int &  srwrite & (sraddr == TIMER_CNTPS_CTL_EL1)) | tm_resetreq;
  assign wr_cntp_ctl_el0    = (srreq_int &  srwrite & (sraddr == TIMER_CNTP_CTL_EL0))  | tm_resetreq;
  assign wr_cntv_tval_el0   = (srreq_int &  srwrite & (sraddr == TIMER_CNTV_TVAL_EL0));
  assign wr_cntv_ctl_el0    = (srreq_int &  srwrite & (sraddr == TIMER_CNTV_CTL_EL0))  | tm_resetreq;
  assign wr_cnthv_tval_el2  = (srreq_int &  srwrite & (sraddr == TIMER_CNTHV_TVAL_EL2));
  assign wr_cnthv_ctl_el2   = (srreq_int &  srwrite & (sraddr == TIMER_CNTHV_CTL_EL2)) | tm_resetreq;
  assign wr_cnthp_tval_el2  = (srreq_int &  srwrite & (sraddr == TIMER_CNTHP_TVAL_EL2));
  assign wr_cnthctl_el2     = (srreq_int &  srwrite & (sraddr == TIMER_CNTHCTL_EL2))   | tm_resetreq;
  assign wr_cnthp_ctl_el2   = (srreq_int &  srwrite & (sraddr == TIMER_CNTHP_CTL_EL2)) | tm_resetreq;
  assign wr_cntvoff_el2     = (srreq_int &  srwrite & (sraddr == TIMER_CNTVOFF_EL2));
  assign wr_cntps_cval_el1  = (srreq_int &  srwrite & (sraddr == TIMER_CNTPS_CVAL_EL1));
  assign wr_cntp_cval_el0   = (srreq_int &  srwrite & (sraddr == TIMER_CNTP_CVAL_EL0));
  assign wr_cntv_cval_el0   = (srreq_int &  srwrite & (sraddr == TIMER_CNTV_CVAL_EL0));
  assign wr_cnthv_cval_el2  = (srreq_int &  srwrite & (sraddr == TIMER_CNTHV_CVAL_EL2));
  assign wr_cnthp_cval_el2  = (srreq_int &  srwrite & (sraddr == TIMER_CNTHP_CVAL_EL2));
  assign wr_pwr_ctlr_el1    = (srreq_int &  srwrite & (sraddr == TIMER_PWRCTLR_EL1))  | tm_resetreq;
  assign wr_cb_ctlr         = (srreq_int &  srwrite & (sraddr == TIMER_CBCTLR)) | tm_resetreq;

  assign wr_cnthvs_ctl_el2  = (srreq_int & srwrite & (sraddr == TIMER_CNTHVS_CTL_EL2) ) | tm_resetreq;
  assign wr_cnthvs_cval_el2 = (srreq_int & srwrite & (sraddr == TIMER_CNTHVS_CVAL_EL2));
  assign wr_cnthvs_tval_el2 = (srreq_int & srwrite & (sraddr == TIMER_CNTHVS_TVAL_EL2));
  assign wr_cnthps_ctl_el2  = (srreq_int & srwrite & (sraddr == TIMER_CNTHPS_CTL_EL2) ) | tm_resetreq;
  assign wr_cnthps_cval_el2 = (srreq_int & srwrite & (sraddr == TIMER_CNTHPS_CVAL_EL2));
  assign wr_cnthps_tval_el2 = (srreq_int & srwrite & (sraddr == TIMER_CNTHPS_TVAL_EL2));

  assign srwdata_rst0[63:0] =  {srwdata[63:32], {{32{~tm_resetreq}} & srwdata[31:0]}};
  assign srwdata_rst1[1:0]  =  {2{tm_resetreq}} | srwdata[1:0];



  always @(posedge clk_timer or negedge ntmreset)
    if (~ntmreset)
       cp_cntfrq <= {32{1'b0}};
    else if (wr_cntfrq_el0)
      cp_cntfrq <= srwdata_rst0[31:0];

  assign cp_cntfrq_rd = {32{rd_cntfrq_el0}} & cp_cntfrq;


  always @(posedge clk_timer or negedge ntmreset)
    if (~ntmreset) begin
      cntp_usr_access <= 1'b0;
      cntv_usr_access <= 1'b0;
      cntkctl_evnti   <= 4'b0000;
      cntkctl_evntdir <= 1'b0;
      cntkctl_evnten  <= 1'b0;
      vcnt_usr_access <= 1'b0;
      pcnt_usr_access <= 1'b0;
    end else if (wr_cntkctl_el1) begin
      cntp_usr_access <= srwdata_rst0[9];
      cntv_usr_access <= srwdata_rst0[8];
      cntkctl_evnti   <= srwdata_rst0[7:4];
      cntkctl_evntdir <= srwdata_rst0[3];
      cntkctl_evnten  <= srwdata_rst0[2];
      vcnt_usr_access <= srwdata_rst0[1];
      pcnt_usr_access <= srwdata_rst0[0];
    end

  assign cp_cntkctl_rd = ({32{rd_cntkctl_el1}} &
                          {{22{1'b0}},        
                          cntp_usr_access,    
                          cntv_usr_access,    
                          cntkctl_evnti,      
                          cntkctl_evntdir,    
                          cntkctl_evnten,     
                          vcnt_usr_access,    
                          pcnt_usr_access});  


  assign cp_cntp_tval    = cp_cntp_cval[31:0] - cntvalueb_rs[31:0];
  assign cp_cntp_tval_rd = {32{rd_cntps_tval_el1}} & cp_cntp_tval;

  assign cp_cntp_tval_ns    = cp_cntp_cval_ns[31:0] - cntvalueb_rs[31:0];
  assign cp_cntp_tval_ns_rd = {32{rd_cntp_tval_el0}} & cp_cntp_tval_ns;


  always @(posedge clk_timer or negedge ntmreset)
    if (~ntmreset) begin
       cntp_ctl_timer_en    <= 1'b0;
       cntp_ctl_mask_intrpt <= 1'b0;
    end else if (wr_cntps_ctl_el1) begin
       cntp_ctl_timer_en    <= srwdata_rst0[0];
       cntp_ctl_mask_intrpt <= srwdata_rst0[1];
    end


  assign cntp_ctl_int_ro = cntpsirq;

  assign cp_cntp_ctl_rd = ({32{rd_cntps_ctl_el1}} &
                           {{29{1'b0}},
                            cntp_ctl_int_ro,
                            cntp_ctl_mask_intrpt,
                            cntp_ctl_timer_en});

  always @(posedge clk_timer or negedge ntmreset)
    if (~ntmreset) begin
      cntp_ctl_timer_en_ns    <= 1'b0;
      cntp_ctl_mask_intrpt_ns <= 1'b0;
    end else if (wr_cntp_ctl_el0) begin
      cntp_ctl_timer_en_ns    <= srwdata_rst0[0];
      cntp_ctl_mask_intrpt_ns <= srwdata_rst0[1];
    end

  assign cntp_ctl_int_ro_ns = cntpnsirq;

  assign cp_cntp_ctl_ns_rd = ({32{rd_cntp_ctl_el0}} &
                              {{29{1'b0}},
                               cntp_ctl_int_ro_ns,
                               cntp_ctl_mask_intrpt_ns,
                               cntp_ctl_timer_en_ns});


  assign cp_cntv_tval    = cp_cntv_cval[31:0] - cp_cntvct[31:0];
  assign cp_cntv_tval_rd = {32{rd_cntv_tval_el0}} & cp_cntv_tval;


  always @(posedge clk_timer or negedge ntmreset)
    if (~ntmreset) begin
      cntv_ctl_timer_en    <= 1'b0;
      cntv_ctl_mask_intrpt <= 1'b0;
    end else if (wr_cntv_ctl_el0) begin
      cntv_ctl_timer_en    <= srwdata_rst0[0];
      cntv_ctl_mask_intrpt <= srwdata_rst0[1];
    end


  assign cntv_ctl_int_ro = cntvirq;

  assign cp_cntv_ctl_rd = ({32{rd_cntv_ctl_el0}} &
                           {{29{1'b0}},
                            cntv_ctl_int_ro,
                            cntv_ctl_mask_intrpt,
                            cntv_ctl_timer_en});


  assign cp_cnthv_tval    = cp_cnthv_cval[31:0] - cp_cntpct[31:0];
  assign cp_cnthv_tval_rd = {32{rd_cnthv_tval_el2}} & cp_cnthv_tval;


  always @(posedge clk_timer or negedge ntmreset)
    if (~ntmreset) begin
      cnthv_ctl_timer_en    <= 1'b0;
      cnthv_ctl_mask_intrpt <= 1'b0;
    end else if (wr_cnthv_ctl_el2) begin
      cnthv_ctl_timer_en    <= srwdata_rst0[0];
      cnthv_ctl_mask_intrpt <= srwdata_rst0[1];
    end


  assign cnthv_ctl_int_ro = cnthvirq;

  assign cp_cnthv_ctl_rd = ({32{rd_cnthv_ctl_el2}} &
                           {{29{1'b0}},
                            cnthv_ctl_int_ro,
                            cnthv_ctl_mask_intrpt,
                            cnthv_ctl_timer_en});


  assign cp_cnthvs_tval    = cp_cnthvs_cval[31:0] - cp_cntpct[31:0];
  assign cp_cnthvs_tval_rd = {32{rd_cnthvs_tval_el2}} & cp_cnthvs_tval;


  always @(posedge clk_timer or negedge ntmreset)
    if (~ntmreset) begin
      cnthvs_ctl_timer_en    <= 1'b0;
      cnthvs_ctl_mask_intrpt <= 1'b0;
    end else if (wr_cnthvs_ctl_el2) begin
      cnthvs_ctl_timer_en    <= srwdata_rst0[0];
      cnthvs_ctl_mask_intrpt <= srwdata_rst0[1];
    end


  assign cnthvs_ctl_int_ro = cnthvsirq;

  assign cp_cnthvs_ctl_rd = ({32{rd_cnthvs_ctl_el2}} &
                           {{29{1'b0}},
                            cnthvs_ctl_int_ro,
                            cnthvs_ctl_mask_intrpt,
                            cnthvs_ctl_timer_en});


  always @(posedge clk_timer or negedge ntmreset)
    if (~ntmreset) begin
      cnthctl_el1pten    <= 1'b0;
      cnthctl_el1pcten   <= 1'b0;
      cnthctl_el0pten    <= 1'b0;
      cnthctl_el0vten    <= 1'b0;
      cnthctl_evnti      <= 4'b0000;
      cnthctl_evntdir    <= 1'b0;
      cnthctl_evnten     <= 1'b0;
      cntp_kernel_access <= 1'b1;
      pcnt_kernel_access <= 1'b1;
    end else if (wr_cnthctl_el2) begin
      cnthctl_el1pten    <= srwdata_rst0[11];
      cnthctl_el1pcten   <= srwdata_rst0[10];
      cnthctl_el0pten    <= srwdata_rst0[9];
      cnthctl_el0vten    <= srwdata_rst0[8];
      cnthctl_evnti      <= srwdata_rst0[7:4];
      cnthctl_evntdir    <= srwdata_rst0[3];
      cnthctl_evnten     <= srwdata_rst0[2];
      cntp_kernel_access <= srwdata_rst1[1];
      pcnt_kernel_access <= srwdata_rst1[0];
    end

  assign cp_cnthctl_rd = ({32{rd_cnthctl_el2}} &
                          {{20{1'b0}},          
                          cnthctl_el1pten,      
                          cnthctl_el1pcten,     
                          cnthctl_el0pten,      
                          cnthctl_el0vten,      
                          cnthctl_evnti,        
                          cnthctl_evntdir,      
                          cnthctl_evnten,       
                          cntp_kernel_access,   
                          pcnt_kernel_access}); 


  assign cp_cnthp_tval    =  cp_cnthp_cval[31:0] - cntvalueb_rs[31:0];
  assign cp_cnthp_tval_rd = {32{rd_cnthp_tval_el2}} & cp_cnthp_tval;


  always @(posedge clk_timer or negedge ntmreset)
    if (~ntmreset) begin
       cnthp_ctl_timer_en    <= 1'b0;
       cnthp_ctl_mask_intrpt <= 1'b0;
    end else if (wr_cnthp_ctl_el2) begin
       cnthp_ctl_timer_en    <= srwdata_rst0[0];
       cnthp_ctl_mask_intrpt <= srwdata_rst0[1];
    end

  assign cnthp_ctl_int_ro = cnthpirq;

  assign cp_cnthp_ctl_rd = ({32{rd_cnthp_ctl_el2}} &
                            {{29{1'b0}},
                             cnthp_ctl_int_ro,
                             cnthp_ctl_mask_intrpt,
                             cnthp_ctl_timer_en});


  assign cp_cnthps_tval    =  cp_cnthps_cval[31:0] - cntvalueb_rs[31:0];
  assign cp_cnthps_tval_rd = {32{rd_cnthps_tval_el2}} & cp_cnthps_tval;


  always @(posedge clk_timer or negedge ntmreset)
    if (~ntmreset) begin
       cnthps_ctl_timer_en    <= 1'b0;
       cnthps_ctl_mask_intrpt <= 1'b0;
    end else if (wr_cnthps_ctl_el2) begin
       cnthps_ctl_timer_en    <= srwdata_rst0[0];
       cnthps_ctl_mask_intrpt <= srwdata_rst0[1];
    end

  assign cnthps_ctl_int_ro = cnthpsirq;

  assign cp_cnthps_ctl_rd = ({32{rd_cnthps_ctl_el2}} &
                            {{29{1'b0}},
                             cnthps_ctl_int_ro,
                             cnthps_ctl_mask_intrpt,
                             cnthps_ctl_timer_en});


  always @(posedge clk_timer or negedge ntmreset)
    if (~ntmreset)
      cp_cntvoff[63:0] <= {64{1'b0}};
    else if (wr_cntvoff_el2)
      cp_cntvoff[63:0] <= srwdata_rst0[63:0];

  assign cp_cntvoff_rd = {64{rd_cntvoff_el2}} & cp_cntvoff;


  assign cp_cntpct    = cntvalueb_rs;
  assign cp_cntpct_rd = {64{rd_cntpct_el0}} & cp_cntpct;


  assign cp_cntvct    = cntvalueb_rs - cp_cntvoff;
  assign cp_cntvct_rd = {64{rd_cntvct_el0}} & cp_cntvct;


  assign ptval_wr_en   = wr_cntps_tval_el1 | wr_cntp_tval_el0 | wr_cnthp_tval_el2 | wr_cnthps_tval_el2;
  assign pcmp_value    = cntvalueb_rs + {{32{srwdata_rst0[31]}}, srwdata_rst0[31:0]};

  assign nxt_cp_cval   = ptval_wr_en ? pcmp_value : srwdata_rst0[63:0];

  assign cp_cntp_cval_en = wr_cntps_cval_el1 | wr_cntps_tval_el1;

  always @(posedge clk_timer)
    if (cp_cntp_cval_en)
       cp_cntp_cval <= nxt_cp_cval;

  assign cp_cntp_cval_rd = {64{rd_cntps_cval_el1}} & cp_cntp_cval;

  assign cp_cntp_cval_ns_en = wr_cntp_cval_el0 | wr_cntp_tval_el0;

  always @(posedge clk_timer)
    if (cp_cntp_cval_ns_en)
       cp_cntp_cval_ns <= nxt_cp_cval;

  assign cp_cntp_cval_ns_rd = {64{rd_cntp_cval_el0}} & cp_cntp_cval_ns;


  assign vcmp_value       = cp_cntvct + {{32{srwdata_rst0[31]}}, srwdata_rst0[31:0]};
  assign nxt_cp_cntv_cval = wr_cntv_tval_el0 ? vcmp_value : srwdata_rst0[63:0];

  assign cp_cntv_cval_en = wr_cntv_cval_el0 | wr_cntv_tval_el0;

  always @(posedge clk_timer)
    if (cp_cntv_cval_en)
       cp_cntv_cval <= nxt_cp_cntv_cval;

  assign cp_cntv_cval_rd = {64{rd_cntv_cval_el0}} & cp_cntv_cval;


  assign hvcmp_value       = cp_cntpct + {{32{srwdata_rst0[31]}}, srwdata_rst0[31:0]};
  assign nxt_cp_cnthv_cval = wr_cnthv_tval_el2 ? hvcmp_value : srwdata_rst0[63:0];

  assign cp_cnthv_cval_en = wr_cnthv_cval_el2 | wr_cnthv_tval_el2;

  always @(posedge clk_timer)
    if (cp_cnthv_cval_en)
       cp_cnthv_cval <= nxt_cp_cnthv_cval;

  assign cp_cnthv_cval_rd = {64{rd_cnthv_cval_el2}} & cp_cnthv_cval;


  assign hvscmp_value       = cp_cntpct + {{32{srwdata_rst0[31]}}, srwdata_rst0[31:0]};
  assign nxt_cp_cnthvs_cval = wr_cnthvs_tval_el2 ? hvscmp_value : srwdata_rst0[63:0];

  assign cp_cnthvs_cval_en = wr_cnthvs_cval_el2 | wr_cnthvs_tval_el2;

  always @(posedge clk_timer)
    if (cp_cnthvs_cval_en)
       cp_cnthvs_cval <= nxt_cp_cnthvs_cval;

  assign cp_cnthvs_cval_rd = {64{rd_cnthvs_cval_el2}} & cp_cnthvs_cval;


  assign cp_cnthp_cval_en = wr_cnthp_cval_el2 | wr_cnthp_tval_el2;

  always @(posedge clk_timer)
    if (cp_cnthp_cval_en)
       cp_cnthp_cval <= nxt_cp_cval;

  assign cp_cnthp_cval_rd = {64{rd_cnthp_cval_el2}} & cp_cnthp_cval;


  assign cp_cnthps_cval_en = wr_cnthps_cval_el2 | wr_cnthps_tval_el2;

  always @(posedge clk_timer)
    if (cp_cnthps_cval_en)
       cp_cnthps_cval <= nxt_cp_cval;

  assign cp_cnthps_cval_rd = {64{rd_cnthps_cval_el2}} & cp_cnthps_cval;


  assign nxt_pcnt_sample_bit = cp_cntpct[cnthctl_evnti] & cnthctl_evnten;
  assign nxt_vcnt_sample_bit = cp_cntvct[cntkctl_evnti] & cntkctl_evnten;

  assign cmp_cntv_cval  = cp_cntvct - cp_cntv_cval;
  assign cmp_cnthv_cval = cp_cntpct - cp_cnthv_cval;
  assign cmp_cnthvs_cval = cp_cntpct - cp_cnthvs_cval;


  assign cntpsirq_triggered  = cp_cntpct >= cp_cntp_cval;
  assign cntpnsirq_triggered = cp_cntpct >= cp_cntp_cval_ns;
  assign cnthpirq_triggered  = cp_cntpct >= cp_cnthp_cval;
  assign cnthpsirq_triggered = cp_cntpct >= cp_cnthps_cval;
  assign cntvirq_triggered   = (~cp_cntv_cval[63] & ~cmp_cntv_cval[63]) |
                               (cp_cntvct[63]     & ~cmp_cntv_cval[63]) |
                               (cp_cntvct[63]     & ~cp_cntv_cval[63]);


  assign cnthvirq_triggered  = (~cp_cnthv_cval[63] & ~cmp_cnthv_cval[63]) |
                               (cp_cntpct[63]     & ~cmp_cnthv_cval[63]) |
                               (cp_cntpct[63]     & ~cp_cnthv_cval[63]);
  assign cnthvsirq_triggered = (~cp_cnthvs_cval[63] & ~cmp_cnthvs_cval[63]) |
                               (cp_cntpct[63]     & ~cmp_cnthvs_cval[63]) |
                               (cp_cntpct[63]     & ~cp_cnthvs_cval[63]);


  assign cntpsirq     = cntpsirq_triggered & cntp_ctl_timer_en;
  assign msk_cntpsirq = cntpsirq & ~cntp_ctl_mask_intrpt;

  assign cntpnsirq     = cntpnsirq_triggered & cntp_ctl_timer_en_ns;
  assign msk_cntpnsirq = cntpnsirq & ~cntp_ctl_mask_intrpt_ns;

  assign cnthpirq     = cnthpirq_triggered & cnthp_ctl_timer_en;
  assign msk_cnthpirq = cnthpirq & ~cnthp_ctl_mask_intrpt;

  assign cnthpsirq     = cnthpsirq_triggered & cnthps_ctl_timer_en;
  assign msk_cnthpsirq = cnthpsirq & ~cnthps_ctl_mask_intrpt;

  assign cntvirq     = cntvirq_triggered & cntv_ctl_timer_en;
  assign msk_cntvirq = cntvirq & ~cntv_ctl_mask_intrpt;

  assign cnthvirq     = cnthvirq_triggered & cnthv_ctl_timer_en;
  assign msk_cnthvirq = cnthvirq & ~cnthv_ctl_mask_intrpt;

  assign cnthvsirq     = cnthvsirq_triggered & cnthvs_ctl_timer_en;
  assign msk_cnthvsirq = cnthvsirq & ~cnthvs_ctl_mask_intrpt;




  always @(posedge clk_timer or negedge ntmreset)
    if (~ntmreset)begin
       pwr_ctlr_pwrdnen       <= 1'b0;
       pwr_ctlr_wfi_ret_ctrl  <= 3'b000;
       pwr_ctlr_wfe_ret_ctrl  <= 3'b000;
       pwr_ctlr_simd_ret_ctrl <= 3'b000;
    end else if (wr_pwr_ctlr_el1) begin
       pwr_ctlr_pwrdnen       <= srwdata_rst0[0];
       pwr_ctlr_wfi_ret_ctrl  <= srwdata_rst0[6:4];
       pwr_ctlr_wfe_ret_ctrl  <= srwdata_rst0[9:7];
       pwr_ctlr_simd_ret_ctrl <= srwdata_rst0[12:10];
    end

  assign pwr_ctlr_el1[31:0] = {{19{1'b0}},
                              pwr_ctlr_simd_ret_ctrl,
                              pwr_ctlr_wfe_ret_ctrl,
                              pwr_ctlr_wfi_ret_ctrl,
                              3'b000,
                              pwr_ctlr_pwrdnen};

  assign cp_pwr_ctlr_rd = ({32{rd_pwr_ctlr_el1}} & pwr_ctlr_el1[31:0]);


  assign nxt_simd_ret_ctrl_change = wr_pwr_ctlr_el1 & (pwr_ctlr_simd_ret_ctrl[2:0] != srwdata_rst0[12:10]);


  always @(posedge clk_timer or negedge ntmreset)
    if (~ntmreset)
      simd_ret_ctrl_change <= 1'b0;
    else
      simd_ret_ctrl_change <= nxt_simd_ret_ctrl_change;


  always @(posedge clk_timer or negedge ntmreset)
    if (~ntmreset)begin
       wfx_irq_qual       <= 1'b0;
       wfx_fiq_qual       <= 1'b0;
       wfx_virq_qual      <= 1'b0;
       wfx_vfiq_qual      <= 1'b0;
    end else if (wr_cb_ctlr) begin
       wfx_irq_qual       <= srwdata_rst0[0];
       wfx_fiq_qual       <= srwdata_rst0[1];
       wfx_virq_qual      <= srwdata_rst0[2];
       wfx_vfiq_qual      <= srwdata_rst0[3];
    end

   assign cb_ctlr[3:0] =       {wfx_vfiq_qual,
                                wfx_virq_qual,
                                wfx_fiq_qual,
                                wfx_irq_qual};


  assign srrdata = ({{32{1'b0}},(cp_cntfrq_rd       |
                                          cp_cntkctl_rd      |
                                          cp_cntp_tval_rd    |
                                          cp_cntp_tval_ns_rd |
                                          cp_cntp_ctl_rd     |
                                          cp_cntp_ctl_ns_rd  |
                                          cp_cntv_tval_rd    |
                                          cp_cntv_ctl_rd     |
                                          cp_cnthv_tval_rd   |
                                          cp_cnthv_ctl_rd    |
                                          cp_cnthvs_tval_rd  |
                                          cp_cnthvs_ctl_rd   |
                                          cp_cnthctl_rd      |
                                          cp_cnthp_tval_rd   |
                                          cp_cnthps_tval_rd  |
                                          cp_cnthp_ctl_rd    |
                                          cp_cnthps_ctl_rd   |
                                          cp_pwr_ctlr_rd)})  |
                                         (cp_cntpct_rd       | 
                                          cp_cntvct_rd       |
                                          cp_cntvoff_rd      |
                                          cp_cntp_cval_rd    |
                                          cp_cntp_cval_ns_rd |
                                          cp_cntv_cval_rd    |
                                          cp_cnthv_cval_rd   |
                                          cp_cnthvs_cval_rd  |
                                          cp_cnthp_cval_rd   |
                                          cp_cnthps_cval_rd);


  always @(posedge periphclk or negedge ntmreset)
    if (~ntmreset) begin
      msk_cntpsirq_rs  <= 1'b0;
      msk_cntpnsirq_rs <= 1'b0;
      msk_cnthpirq_rs  <= 1'b0;
      msk_cnthpsirq_rs <= 1'b0;
      msk_cntvirq_rs   <= 1'b0;
      msk_cnthvirq_rs  <= 1'b0;
      msk_cnthvsirq_rs <= 1'b0;
    end else if(irq_clken) begin
      msk_cntpsirq_rs  <= msk_cntpsirq;
      msk_cntpnsirq_rs <= msk_cntpnsirq;
      msk_cnthpirq_rs  <= msk_cnthpirq;
      msk_cnthpsirq_rs <= msk_cnthpsirq;
      msk_cntvirq_rs   <= msk_cntvirq;
      msk_cnthvirq_rs  <= msk_cnthvirq;
      msk_cnthvsirq_rs <= msk_cnthvsirq;
    end

  assign irq_clken       = (msk_cntpsirq_rs  | (cntp_ctl_timer_en    & ~cntp_ctl_mask_intrpt    )) |
                           (msk_cntpnsirq_rs | (cntp_ctl_timer_en_ns & ~cntp_ctl_mask_intrpt_ns )) |
                           (msk_cnthpirq_rs  | (cnthp_ctl_timer_en   & ~cnthp_ctl_mask_intrpt   )) |
                           (msk_cnthpsirq_rs | (cnthps_ctl_timer_en  & ~cnthps_ctl_mask_intrpt  )) |
                           (msk_cntvirq_rs   | (cntv_ctl_timer_en    & ~cntv_ctl_mask_intrpt    )) |
                           (msk_cnthvirq_rs  | (cnthv_ctl_timer_en   & ~cnthv_ctl_mask_intrpt   )) |
                           (msk_cnthvsirq_rs | (cnthvs_ctl_timer_en  & ~cnthvs_ctl_mask_intrpt  )) ;


  always @(posedge periphclk or negedge ntmreset)
   if (~ntmreset) begin
     pcnt_sample_bit <= 1'b0;
     vcnt_sample_bit <= 1'b0;
     timer_wfe_event <= 1'b0;
   end else if (event_clken) begin
     pcnt_sample_bit <= nxt_pcnt_sample_bit;
     vcnt_sample_bit <= nxt_vcnt_sample_bit;
     timer_wfe_event <= nxt_timer_wfe_event;
   end

  assign wfe_pevnt = cnthctl_evntdir ? (~nxt_pcnt_sample_bit & pcnt_sample_bit) : (nxt_pcnt_sample_bit & ~pcnt_sample_bit);
  assign wfe_vevnt = cntkctl_evntdir ? (~nxt_vcnt_sample_bit & vcnt_sample_bit) : (nxt_vcnt_sample_bit & ~vcnt_sample_bit);

  assign nxt_timer_wfe_event = (cnthctl_evnten & wfe_pevnt) | (cntkctl_evnten & ~eventstrmdisable & wfe_vevnt);

  assign event_clken     = (pcnt_sample_bit  ^ nxt_pcnt_sample_bit) |
                           (vcnt_sample_bit  ^ nxt_vcnt_sample_bit) |
                           (timer_wfe_event  ^ nxt_timer_wfe_event);


  assign tm_legacy_irq_wakeup    =  (cb_ctlr[0] & irq )|
                                    (cb_ctlr[1] & fiq )|
                                    (cb_ctlr[2] & virq)|
                                    (cb_ctlr[3] & vfiq);



  assign tm_ncntpsirq           = ~msk_cntpsirq_rs;
  assign tm_ncntpnsirq          = ~msk_cntpnsirq_rs;
  assign tm_ncnthpirq           = ~msk_cnthpirq_rs;
  assign tm_ncnthpsirq          = ~msk_cnthpsirq_rs;
  assign tm_ncntvirq            = ~msk_cntvirq_rs;
  assign tm_ncnthvirq           = ~msk_cnthvirq_rs;
  assign tm_ncnthvsirq          = ~msk_cnthvsirq_rs;
  assign tm_wfe_event           = timer_wfe_event;
  assign tm_pwr_ctlr[31:0]      = pwr_ctlr_el1[31:0];
  assign tm_simd_ret_ctrl_change= simd_ret_ctrl_change;



endmodule 

