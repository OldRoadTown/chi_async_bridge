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


module perseus_cb_crg
#(
  parameter CMPXABLE           = 0,
  parameter SYNC_LEVELS        = 2,
  parameter RESET_CNTR_WIDTH   = 5
)
(
  input wire logic                    clk,
  input wire logic                    nwarmreset_async,
  input wire logic                    ndbgreset_async,
  input wire logic                    nwarmreset_core_i,
  input wire logic                    ndbgreset_core_i,
  input wire logic                    archcgen,
  input wire logic                    archcgen_core_i,

  output     logic                    clk_g,
  output     logic                    nwarmreset_sync,
  output     logic                    ndbgreset_sync,
  output     logic                    nwarmreset_core_o,
  output     logic                    ndbgreset_core_o,
  output     logic                    archcgen_core_o,

  input wire logic                    clk_off_i,
  output     logic                    clk_off_o,

  output     logic                    warmreset_sync_done_o,
  output     logic                    dbgreset_sync_done_o,
  output     logic                    reset_sync_done,

  output     logic                    wfxqc_cpu_archcgen,
  output     logic                    crg_nporeset,

  output     logic                    blankreq,
  input wire logic                    chi_inactive,

  input wire logic  [1:0]             dftrstdisable,
  input wire logic                    dftcgen,
  input wire logic                    dftcoreclkdisable,
  input wire logic                    mbistreq_sync,
  input wire logic                    mbistreq_async,
  input wire logic                    nmbistreset
);


  logic                                   arch_cg_enable;
  logic                                   arch_cg_senable;
  logic                                   archcgen_sync;
  logic                                   archcgen_int;
  logic                                   archcgen_q;
  logic                                   archcgen_nxt;
  logic                                   archcgen_noblank;
  logic                                   crg_nreset;
  logic                                   dbgreset_clk_off;
  logic                                   dbgreset_sync_done;
  logic                                   ndbg_mbist_reset_async;
  logic                                   ndbgreset;
  logic                                   nwarm_mbist_reset_async;
  logic                                   nwarmreset;
  logic                                   reset_sync_done_ns;
  logic                                   resetctl_clk;
  logic                                   resetctl_en;
  logic                                   warmreset_clk_off;
  logic                                   dbgblank_ready;
  logic                                   warmblank_ready;
  logic                                   dbgblankreq;
  logic                                   warmblankreq;
  logic                                   warmreset_sync_done;


  perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_archcgen_sync
    (
      .clk     (clk),
      .reset_n (crg_nporeset),
      .din_i   (archcgen),
      .dout_o  (archcgen_sync)
    );

  assign archcgen_int     = archcgen_sync | archcgen_core_i;
  assign archcgen_noblank = (archcgen_int | mbistreq_sync);
  assign clk_off_o        = (warmreset_clk_off) | (dbgreset_clk_off);
  assign archcgen_nxt     = archcgen_noblank & (~clk_off_i & ~clk_off_o);

  assign archcgen_core_o = archcgen_int;

  always_ff @(posedge clk or negedge crg_nporeset) begin
    if(~crg_nporeset) begin
      archcgen_q         <= '0;
    end else begin
      archcgen_q         <= archcgen_nxt;
    end
  end

  assign wfxqc_cpu_archcgen = archcgen_noblank;

  assign arch_cg_enable  = archcgen_q & ~dftcoreclkdisable;
  assign arch_cg_senable = dftcgen    & ~dftcoreclkdisable;


  perseus_cell_clkgate u_arch_cg(
                                   .clk         (clk              ),
                                   .enable_i    (arch_cg_enable   ),
                                   .dftcgen     (arch_cg_senable  ),
                                   .clk_gated   (clk_g            ));




   logic nwarmreset_or;
   logic nwarmreset_ornand;
   logic nwarmreset_orand;
   logic ndbgreset_or;
   logic ndbgreset_ornand;
   logic ndbgreset_orand;

   perseus_cdc_or2 u_cdc_nwarm_reset_or1
    (.din0_i (nwarmreset_async),
     .din1_i (mbistreq_async),
     .dout_o (nwarmreset_or));

   perseus_cdc_nand2 u_cdc_nwarm_reset_nand
    (.din0_i (nwarmreset_or),
     .din1_i (nmbistreset),
     .dout_o (nwarmreset_ornand));

   assign nwarmreset_orand = ~nwarmreset_ornand;

   perseus_cdc_or2 u_cdc_nwarm_reset_or2
    (.din0_i (nwarmreset_orand),
     .din1_i (dftrstdisable[1]),
     .dout_o (nwarm_mbist_reset_async));

   perseus_cdc_or2 u_cdc_ndbg_reset_or1
    (.din0_i (ndbgreset_async),
     .din1_i (mbistreq_async),
     .dout_o (ndbgreset_or));

   perseus_cdc_nand2 u_cdc_ndbg_reset_nand
    (.din0_i (ndbgreset_or),
     .din1_i (nmbistreset),
     .dout_o (ndbgreset_ornand));

   assign ndbgreset_orand = ~ndbgreset_ornand;

   perseus_cdc_or2 u_cdc_ndbg_reset_or2
    (.din0_i (ndbgreset_orand),
     .din1_i (dftrstdisable[1]),
     .dout_o (ndbg_mbist_reset_async));

  assign resetctl_en = ~reset_sync_done;

  perseus_cell_clkgate u_rcg (   .clk       (clk),
                                 .enable_i  (resetctl_en),
                                 .dftcgen   (dftcgen),
                                 .clk_gated (resetctl_clk));

  assign dbgblank_ready = archcgen_noblank & (~clk_off_i | clk_off_o);
  perseus_cb_reset_cntr  #(
    .CMPXABLE           (CMPXABLE),
    .SYNC_LEVELS        (SYNC_LEVELS),
    .RESET_CNTR_WIDTH   (RESET_CNTR_WIDTH)
  )u_dbgreset_cntr  (
     .clk                      (resetctl_clk),
     .nreset_async             (ndbg_mbist_reset_async),
     .nreset_core_i            (ndbgreset_core_i),
     .dftrstdisable            (dftrstdisable[0]),
     .blank_ready_i            (dbgblank_ready),

     .nreset_sync              (ndbgreset),
     .nreset_core_o            (ndbgreset_core_o),
     .reset_sync_done_rs       (dbgreset_sync_done),
     .clk_off                  (dbgreset_clk_off),
     .blankreq                 (dbgblankreq),
     .chi_inactive_i           (chi_inactive),
     .ncntr_reset              (crg_nporeset)
  );


  assign warmblank_ready = dbgblank_ready & dbgreset_sync_done;

  perseus_cb_reset_cntr  #(
    .CMPXABLE           (CMPXABLE),
    .SYNC_LEVELS        (SYNC_LEVELS),
    .RESET_CNTR_WIDTH   (RESET_CNTR_WIDTH)
  )u_warmreset_cntr  (
     .clk                      (resetctl_clk),
     .nreset_async             (nwarm_mbist_reset_async),
     .nreset_core_i            (nwarmreset_core_i),
     .dftrstdisable            (dftrstdisable[0]),
     .blank_ready_i            (warmblank_ready),

     .nreset_sync              (nwarmreset),
     .nreset_core_o            (nwarmreset_core_o),
     .reset_sync_done_rs       (warmreset_sync_done),
     .clk_off                  (warmreset_clk_off),
     .blankreq                 (warmblankreq),
     .chi_inactive_i           (chi_inactive),
     .ncntr_reset              (crg_nreset)
  );

  assign blankreq = warmblankreq | dbgblankreq;

  assign warmreset_sync_done_o = warmreset_sync_done;
  assign dbgreset_sync_done_o  = dbgreset_sync_done;
  assign reset_sync_done_ns = warmreset_sync_done & dbgreset_sync_done;
  always_ff @(posedge resetctl_clk or negedge crg_nreset)
    if (~crg_nreset)
      reset_sync_done <= 1'b0;
    else
      reset_sync_done <= reset_sync_done_ns;

  perseus_cdc_or2 u_cdc_nwarmreset_sync
    (.din0_i (nwarmreset),
     .din1_i (dftrstdisable[1]),
     .dout_o (nwarmreset_sync)
    );

  perseus_cdc_or2 u_cdc_ndbgreset_sync
    (.din0_i (ndbgreset),
     .din1_i (dftrstdisable[1]),
     .dout_o (ndbgreset_sync)
    );

endmodule
