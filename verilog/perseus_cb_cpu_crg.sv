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




module perseus_cb_cpu_crg
#(
  parameter SYNC_LEVELS      = 2,
  parameter RESET_CNTR_WIDTH = 5,
  parameter NUM_CMPXCORES    = 1,
  parameter CMPXABLE         = 0,
  parameter ASYNC_BRIDGE     = 1
)
(
  input wire logic                           coreclk,       
  input wire logic [NUM_CMPXCORES-1:0]       sys_cpu_clk,   
  input wire logic [NUM_CMPXCORES-1:0]       sys_cpu_ncorereset,
  input wire logic [NUM_CMPXCORES-1:0]       sys_cpu_ncpuporeset,

  input wire logic                           sys_cpu_sharedclk,     
  input wire logic                           sys_cpu_nsharedreset,
  input wire logic                           sys_cpu_nsharedporeset,

  output     logic                           sharedvpuclk,
  input wire logic                           sys_cpu_sharedvpuclk,     
  input wire logic                           sys_cpu_nvpureset,
  output     logic                           nvpureset,

  input wire logic [NUM_CMPXCORES-1:0]       sys_cpu_archcgen,
  input wire logic                           sys_cpu_sharedarchcgen,
  input wire logic [NUM_CMPXCORES-1:0]       wfx_qstate_run,

  output     logic [NUM_CMPXCORES-1:0]       clk,
  output     logic [NUM_CMPXCORES-1:0]       nwarmreset,
  output     logic [NUM_CMPXCORES-1:0]       ndbgreset,
  output     logic [NUM_CMPXCORES-1:0]       warmreset_core_logical,

  output     logic                           sharedclk,
  output     logic                           nsharedwarmreset,
  output     logic                           nshareddbgreset,

  output     logic [NUM_CMPXCORES-1:0]       crg_warmreset_wfxwake,
  input wire logic [NUM_CMPXCORES-1:0]       sys_cpu_warmreset_wfxwake,

  output     logic [NUM_CMPXCORES-1:0]       cpu_sys_reset_sync_done,
  output     logic                           cpu_sys_sharedreset_sync_done,
  output     logic                           cpu_sys_vpureset_sync_done,

  output     logic [NUM_CMPXCORES-1:0]       wfxqc_cpu_archcgen,
  input wire logic  [1:0]                    sys_cpu_dftrstdisable,
  input wire logic                           sys_cpu_dftcgen,
  input wire logic                           sys_cpu_dftcoreclkdisable,
  input wire logic                           sys_cpu_mbistreq,
  input wire logic                           sys_cpu_nmbistreset,
  output     logic                           crg_mbistreq
);

  logic [NUM_CMPXCORES-1:0] crg_core_archcgen;
  logic [NUM_CMPXCORES-1:0] crg_core_nwarmreset;
  logic [NUM_CMPXCORES-1:0] crg_core_ndbgreset;
  logic                     crg_archcgen;
  logic                     archcgen_shared;
  logic                     crg_nwarmreset;
  logic                     crg_ndbgreset;
  logic [NUM_CMPXCORES-1:0] crg_nporeset;
  logic                     sharedcrg_nporeset;
  logic                     mbistreq_sync;
  logic                     combined_clk_off;
  logic [NUM_CMPXCORES-1:0] core_clk_off;
  logic                     shared_clk_off;
  logic                     vpu_clk_off;
  logic                     shared_dbgreset_sync_done;


  if(ASYNC_BRIDGE == 1) begin: g_async
    perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_mbistreq_sync (
        .clk     (coreclk),
        .reset_n (sharedcrg_nporeset),
        .din_i   (sys_cpu_mbistreq),
        .dout_o  (mbistreq_sync)
      );
    always_ff @(posedge coreclk or negedge sharedcrg_nporeset)
      if(~sharedcrg_nporeset)
        crg_mbistreq       <= '0;
      else
        crg_mbistreq       <= mbistreq_sync;

    for( genvar core=0; core < NUM_CMPXCORES; core++ ) begin:g_crg_core
      perseus_cb_crg #(
         .CMPXABLE          ( 0                ),
         .SYNC_LEVELS       ( SYNC_LEVELS      ),
         .RESET_CNTR_WIDTH  ( RESET_CNTR_WIDTH )
      ) u_crg (

       .clk                             (coreclk ),
       .nwarmreset_async                (sys_cpu_ncorereset[core] ),
       .ndbgreset_async                 (sys_cpu_ncpuporeset[core]  ),
       .nwarmreset_core_i               (1'b0 ), 
       .ndbgreset_core_i                (1'b0 ), 
       .archcgen                        (sys_cpu_archcgen[core]),
       .archcgen_core_i                 (wfx_qstate_run[core]),
       .clk_g                           (clk[core] ),
       .nwarmreset_sync                 (nwarmreset[core]),
       .ndbgreset_sync                  (ndbgreset[core]),
       .nwarmreset_core_o               (crg_core_nwarmreset[core] ),
       .ndbgreset_core_o                (crg_core_ndbgreset [core] ),
       .archcgen_core_o                 (crg_core_archcgen[core] ),
       .clk_off_i                       (combined_clk_off),
       .clk_off_o                       (core_clk_off[core]),
       .warmreset_sync_done_o           (crg_warmreset_wfxwake[core]),
       .dbgreset_sync_done_o            (),
       .reset_sync_done                 (cpu_sys_reset_sync_done[core]),
       .blankreq                        (),
       .chi_inactive                    (1'b1), 
       .dftrstdisable                   (sys_cpu_dftrstdisable ),
       .dftcgen                         (sys_cpu_dftcgen  ),
       .dftcoreclkdisable               (sys_cpu_dftcoreclkdisable),
       .wfxqc_cpu_archcgen              (wfxqc_cpu_archcgen[core]),
       .nmbistreset                     (sys_cpu_nmbistreset),
       .mbistreq_sync                   (mbistreq_sync),
       .mbistreq_async                  (sys_cpu_mbistreq),
       .crg_nporeset                    (crg_nporeset[core])
      );
    end

    assign crg_archcgen   = |crg_core_archcgen  [NUM_CMPXCORES-1:0];

    perseus_cb_or_tree #(.WIDTH(NUM_CMPXCORES)) u_cdc_crg_nwarmreset_or
    (.inputs_i (crg_core_nwarmreset[NUM_CMPXCORES-1:0]),
     .output_o (crg_nwarmreset)
    );
    perseus_cb_or_tree #(.WIDTH(NUM_CMPXCORES)) u_cdc_crg_ndbgreset_or
    (.inputs_i (crg_core_ndbgreset[NUM_CMPXCORES-1:0]),
     .output_o (crg_ndbgreset)
    );

    assign combined_clk_off = (|core_clk_off) | vpu_clk_off | shared_clk_off;
    if( CMPXABLE == 1 ) begin:g_shared_crg

      perseus_cb_crg #(
         .CMPXABLE          ( 1                ),
         .SYNC_LEVELS       ( SYNC_LEVELS      ),
         .RESET_CNTR_WIDTH  ( RESET_CNTR_WIDTH )
      ) u_crg_shared (

        .clk                             (coreclk ),
        .nwarmreset_async                (1'b0 ), 
        .ndbgreset_async                 (1'b0 ), 
        .nwarmreset_core_i               (crg_nwarmreset ),
        .ndbgreset_core_i                (crg_ndbgreset  ),
        .archcgen                        (sys_cpu_sharedarchcgen ),
        .archcgen_core_i                 (crg_archcgen ),
        .clk_g                           (sharedclk ),
        .nwarmreset_sync                 (nsharedwarmreset  ),
        .ndbgreset_sync                  (nshareddbgreset ),
        .nwarmreset_core_o               ( ),
        .ndbgreset_core_o                ( ),
        .archcgen_core_o                 (archcgen_shared),
        .clk_off_i                       (combined_clk_off),
        .clk_off_o                       (shared_clk_off),
        .warmreset_sync_done_o           (),
        .dbgreset_sync_done_o            (shared_dbgreset_sync_done),
        .reset_sync_done                 (cpu_sys_sharedreset_sync_done),
        .blankreq                        (),
        .chi_inactive                    (1'b1), 
        .dftrstdisable                   (sys_cpu_dftrstdisable ),
        .dftcgen                         (sys_cpu_dftcgen  ),
        .dftcoreclkdisable               (sys_cpu_dftcoreclkdisable),
        .wfxqc_cpu_archcgen              (),
        .nmbistreset                     (sys_cpu_nmbistreset ),
        .mbistreq_sync                   (mbistreq_sync),
        .mbistreq_async                  (sys_cpu_mbistreq),
        .crg_nporeset                    (sharedcrg_nporeset)
      );

      perseus_cb_vpu_crg #(
         .CMPXABLE          ( 1                ),
         .SYNC_LEVELS       ( SYNC_LEVELS      ),
         .RESET_CNTR_WIDTH  ( RESET_CNTR_WIDTH )
      ) u_crg_vpu (

        .clk                             (coreclk),
        .clk_g                           (sharedvpuclk),
        .sys_cpu_nvpureset               (sys_cpu_nvpureset),
        .nvpureset_sync                  (nvpureset),
        .archcgen_shared                 (archcgen_shared),
        .nwarmreset_shared               (crg_nwarmreset),
        .clk_off_i                       (combined_clk_off),
        .clk_off_o                       (vpu_clk_off),
        .shared_dbgreset_sync_done_i     (shared_dbgreset_sync_done),
        .reset_sync_done                 (cpu_sys_vpureset_sync_done),
        .blankreq                        (),
        .chi_inactive                    (1'b1), 
        .dftrstdisable                   (sys_cpu_dftrstdisable ),
        .dftcgen                         (sys_cpu_dftcgen  ),
        .dftcoreclkdisable               (sys_cpu_dftcoreclkdisable),
        .nmbistreset                     (sys_cpu_nmbistreset ),
        .mbistreq_sync                   (mbistreq_sync),
        .mbistreq_async                  (sys_cpu_mbistreq),
        .sharedcrg_nporeset              (sharedcrg_nporeset)
      );
    end else begin:g_noshared_crg
      assign sharedclk                     = clk[0];
      assign sharedvpuclk                  = clk[0];
      assign nsharedwarmreset              = nwarmreset[0];
      assign nshareddbgreset               = ndbgreset[0];
      assign cpu_sys_sharedreset_sync_done = 1'b0;
      assign nvpureset                     = sys_cpu_nvpureset;
      assign cpu_sys_vpureset_sync_done    = 1'b0;
      assign shared_clk_off                = 1'b0;
      assign vpu_clk_off                   = 1'b0;
      assign sharedcrg_nporeset            = crg_nporeset[0];
    end

  end else begin: g_sync
    assign clk       [NUM_CMPXCORES-1:0]                  = sys_cpu_clk        [NUM_CMPXCORES-1:0];
    assign nwarmreset[NUM_CMPXCORES-1:0]                  = sys_cpu_ncorereset [NUM_CMPXCORES-1:0];
    assign ndbgreset [NUM_CMPXCORES-1:0]                  = sys_cpu_ncpuporeset[NUM_CMPXCORES-1:0];

    assign crg_mbistreq                                   = sys_cpu_mbistreq;
    assign crg_warmreset_wfxwake[NUM_CMPXCORES-1:0]       = sys_cpu_warmreset_wfxwake[NUM_CMPXCORES-1:0];
    assign wfxqc_cpu_archcgen[NUM_CMPXCORES-1:0]          = sys_cpu_archcgen[NUM_CMPXCORES-1:0];

    if( CMPXABLE == 1 ) begin:g_shared_sync
      assign sharedclk        = sys_cpu_sharedclk;
      assign sharedvpuclk     = sys_cpu_sharedvpuclk;
      assign nsharedwarmreset = sys_cpu_nsharedreset;
      assign nshareddbgreset  = sys_cpu_nsharedporeset;
      assign nvpureset        = sys_cpu_nvpureset;
    end else begin:g_noshared_sync
      assign sharedclk        = clk[0];
      assign sharedvpuclk     = clk[0];
      assign nsharedwarmreset = nwarmreset[0];
      assign nshareddbgreset  = ndbgreset[0];
      assign nvpureset        = 1'b1;
    end

    assign cpu_sys_reset_sync_done       = {NUM_CMPXCORES{1'b0}};
    assign cpu_sys_sharedreset_sync_done = 1'b0;
    assign cpu_sys_vpureset_sync_done    = 1'b0;

  end 

  for( genvar core=0; core < NUM_CMPXCORES; core++ ) begin:g_core
    logic nwarmreset_syncboth;
    perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_nwarmreset_syncboth
    (
      .clk     (sharedclk),
      .reset_n (nshareddbgreset),
      .din_i   (nwarmreset[core]),
      .dout_o  (nwarmreset_syncboth)
    );
    assign warmreset_core_logical[core] = ~nwarmreset_syncboth;
  end 

endmodule
