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




module perseus_cb_sys_crg
#(
  parameter CPU_SYNC_LEVELS  = 2,
  parameter SYS_SYNC_LEVELS  = 2,
  parameter RESET_CNTR_WIDTH = 5,
  parameter NUM_CMPXCORES    = 1,
  parameter CMPXABLE         = 0,
  parameter ASYNC_BRIDGE     = 1
)
(
  input wire logic                           sclk,    
  input wire logic                           periphclk,
  input wire logic [NUM_CMPXCORES-1:0]       ncorereset,
  input wire logic [NUM_CMPXCORES-1:0]       ncpuporeset,
  input wire logic                           nmbistreset,
  input wire logic [NUM_CMPXCORES-1:0]       ncorereset_int,

  input wire logic [NUM_CMPXCORES-1:0]       cpm_archcgen,
  output     logic [NUM_CMPXCORES-1:0]       sys_cpu_archcgen,

  output     logic [NUM_CMPXCORES-1:0]       sys_cpu_clk,
  output     logic [NUM_CMPXCORES-1:0]       sys_cpu_ncorereset,
  output     logic [NUM_CMPXCORES-1:0]       sys_cpu_ncpuporeset,

  input wire logic                           cpm_archsharedcgen,
  output     logic                           sys_cpu_sharedarchcgen,

  output     logic                           sys_cpu_sharedclk,
  output     logic                           sys_cpu_nsharedreset,
  output     logic                           sys_cpu_nsharedporeset,

  output     logic                           sys_cpu_sharedvpuclk,

  output     logic                           nsysporeset,
  output     logic                           nsysreset,

  output     logic [NUM_CMPXCORES-1:0]       sysreset_core_logical,
  output     logic [NUM_CMPXCORES-1:0]       sysporeset_core_logical,

  output     logic [NUM_CMPXCORES-1:0]       crg_reset_sync_done,
  input wire logic [NUM_CMPXCORES-1:0]       cpu_sys_reset_sync_done,

  input wire logic                           cpu_sys_sharedreset_sync_done,

  output     logic [NUM_CMPXCORES-1:0]       sys_cpu_warmreset_wfxwake,
  input wire logic [NUM_CMPXCORES-1:0]       cpu_sys_wfx_qstate_run_ns,

  output     logic                           blankreq_o,
  input wire logic                           blankack_i,

  input wire logic  [1:0]                    sys_dftrstdisable,
  input wire logic                           sys_dftcgen,
  input wire logic                           sys_dftcoreclkdisable,
  input wire logic                           sys_mbistreq,
  output     logic                           sys_cpu_mbistreq,
  output     logic                           sys_cpu_nmbistreset,
  output     logic                           sys_cpu_dftcoreclkdisable,

  input wire logic                           cpu_sys_vpureset_sync_done,
  output wire logic                          vpureset_sync_done,
  input wire logic                           nvpureset_int,
  output     logic                           sys_cpu_nvpureset
);

  logic [NUM_CMPXCORES-1:0] nsysporeset_async;
  logic [NUM_CMPXCORES-1:0] nsysporeset_sync;
  logic [NUM_CMPXCORES-1:0] nsysreset_async;
  logic [NUM_CMPXCORES-1:0] sysreset_async_1;
  logic [NUM_CMPXCORES-1:0] sysreset_async_2;
  logic [NUM_CMPXCORES-1:0] nsysreset_sync;
  logic                     nsharedporeset;
  logic                     nsharedreset;
  logic [NUM_CMPXCORES-1:0] crg_core_archcgen;
  logic                     archcgen_shared;
  logic [NUM_CMPXCORES-1:0] crg_core_nwarmreset;
  logic [NUM_CMPXCORES-1:0] crg_core_ndbgreset;
  logic                     crg_archcgen;
  logic                     crg_nwarmreset;
  logic                     crg_ndbgreset;
  logic [NUM_CMPXCORES-1:0] wfxqc_cpu_archcgen;
  logic [NUM_CMPXCORES-1:0] crg_nporeset;
  logic                     mbistreq_sync;
  logic                     sharedcrg_nporeset;
  logic                     nvpureset_int_sync;
  logic                     nvpureset_int_dft;
  logic                     combined_clk_off;
  logic [NUM_CMPXCORES-1:0] core_clk_off;
  logic                     shared_clk_off;
  logic                     vpu_clk_off;
  logic                     shared_dbgreset_sync_done;
  logic [NUM_CMPXCORES-1:0] core_blankreq;
  logic                     shared_blankreq;
  logic                     vpu_blankreq;
  logic                     chi_inactive;

  for( genvar core=0; core < NUM_CMPXCORES; core++ ) begin:g_reset_async
    logic [NUM_CMPXCORES-1:0] nsysreset_syncboth;
    logic [NUM_CMPXCORES-1:0] nsysporeset_syncboth;

    assign nsysporeset_async[core] = ncpuporeset[core];

    perseus_cdc_nand2 u_cdc_nsysreset_async_1
     (
         .din0_i (ncorereset[core]),
         .din1_i (ncpuporeset[core]),
         .dout_o (sysreset_async_1[core])
     );
    perseus_cdc_nand2 u_cdc_nsysreset_async_2
     (
         .din0_i (~sysreset_async_1[core]),
         .din1_i (ncorereset_int[core]),
         .dout_o (sysreset_async_2[core])
     );
    perseus_cdc_or2 u_cdc_nsysreset_async
     (
         .din0_i (~sysreset_async_2[core]),
         .din1_i (sys_dftrstdisable[0]),
         .dout_o (nsysreset_async[core])
     );

    perseus_cdc_syncn_sys #(.LEVELS(SYS_SYNC_LEVELS)) u_cdc_nsysporeset_sync
      (
        .clk     (periphclk),
        .reset_n (nsysporeset_async[core]),
        .din_i   (1'b1),
        .dout_o  (nsysporeset_sync[core])
      );

    perseus_cdc_syncn_sys #(.LEVELS(SYS_SYNC_LEVELS)) u_cdc_nsysreset_sync
    (
      .clk     (periphclk),
      .reset_n (nsysreset_async[core]),
      .din_i   (1'b1),
      .dout_o  (nsysreset_sync[core])
    );

    perseus_cdc_syncn_sys #(.LEVELS(SYS_SYNC_LEVELS)) u_cdc_nsysreset_syncboth
    (
      .clk     (periphclk),
      .reset_n (nsysreset),
      .din_i   (nsysreset_sync    [core]),
      .dout_o  (nsysreset_syncboth[core])
    );
    assign sysreset_core_logical[core] = ~nsysreset_syncboth[core];

    perseus_cdc_syncn_sys #(.LEVELS(SYS_SYNC_LEVELS)) u_cdc_nsysporeset_syncboth
    (
      .clk     (periphclk),
      .reset_n (nsysporeset),
      .din_i   (nsysporeset_sync    [core]),
      .dout_o  (nsysporeset_syncboth[core])
    );
    assign sysporeset_core_logical[core] = ~nsysporeset_syncboth[core];
  end 

  perseus_cb_or_tree #(.WIDTH(NUM_CMPXCORES)) u_cdc_nsysporeset_or
    (.inputs_i (nsysporeset_sync[NUM_CMPXCORES-1:0]),
     .output_o (nsharedporeset)
    );

  perseus_cb_or_tree #(.WIDTH(NUM_CMPXCORES)) u_cdc_nsysreset_or
    (.inputs_i (nsysreset_sync[NUM_CMPXCORES-1:0]),
     .output_o (nsharedreset)
    );

  perseus_cdc_or2 u_cdc_nsysporeset_or2
    (
      .din0_i (nsharedporeset),
      .din1_i (sys_dftrstdisable[1]),
      .dout_o (nsysporeset)
     );

  perseus_cdc_or2 u_cdc_nsysreset_or2
    (
      .din0_i (nsharedreset),
      .din1_i (sys_dftrstdisable[1]),
      .dout_o (nsysreset)
     );

  perseus_cdc_or2 u_cdc_nvpureset_or2
    (
      .din0_i (nvpureset_int),
      .din1_i (sys_dftrstdisable[0]),
      .dout_o (nvpureset_int_dft)
     );

  perseus_cdc_syncn_sys #(.LEVELS(SYS_SYNC_LEVELS)) u_cdc_nvpureset_sync
    (
      .clk     (periphclk),
      .reset_n (nvpureset_int_dft),
      .din_i   (1'b1),
      .dout_o  (nvpureset_int_sync)
    );

  if(ASYNC_BRIDGE == 0) begin: g_sync
    perseus_cdc_syncn_cpu #(.LEVELS(CPU_SYNC_LEVELS)) u_cdc_mbistreq_sync (
        .clk     (sclk),
        .reset_n (sharedcrg_nporeset),
        .din_i   (sys_mbistreq),
        .dout_o  (mbistreq_sync)
      );
    always_ff @(posedge sclk or negedge sharedcrg_nporeset)
      if(~sharedcrg_nporeset)
        sys_cpu_mbistreq       <= '0;
      else
        sys_cpu_mbistreq       <= mbistreq_sync;

    for( genvar core=0; core < NUM_CMPXCORES; core++ ) begin:g_crg_core
      perseus_cb_crg #(
         .CMPXABLE          ( 0                ),
         .SYNC_LEVELS       ( CPU_SYNC_LEVELS  ),
         .RESET_CNTR_WIDTH  ( RESET_CNTR_WIDTH )
      ) u_crg (

        .clk                             (sclk ),
        .nwarmreset_async                (nsysreset_sync[core] ),
        .ndbgreset_async                 (nsysporeset_sync[core]  ),
        .nwarmreset_core_i               (1'b0 ), 
        .ndbgreset_core_i                (1'b0 ), 
        .archcgen                        (cpm_archcgen[core] ),
        .archcgen_core_i                 (cpu_sys_wfx_qstate_run_ns[core]),
        .clk_g                           (sys_cpu_clk[core] ),
        .nwarmreset_sync                 (sys_cpu_ncorereset[core]  ),
        .ndbgreset_sync                  (sys_cpu_ncpuporeset[core] ),
        .nwarmreset_core_o               (crg_core_nwarmreset[core] ),
        .ndbgreset_core_o                (crg_core_ndbgreset [core] ),
        .archcgen_core_o                 (crg_core_archcgen[core] ),
        .clk_off_i                       (combined_clk_off),
        .clk_off_o                       (core_clk_off[core]),
        .warmreset_sync_done_o           (sys_cpu_warmreset_wfxwake[core] ),
        .dbgreset_sync_done_o            (),
        .reset_sync_done                 (crg_reset_sync_done[core] ),
        .blankreq                        (core_blankreq[core]),
        .chi_inactive                    (chi_inactive),
        .dftrstdisable                   (sys_dftrstdisable ),
        .dftcgen                         (sys_dftcgen  ),
        .dftcoreclkdisable               (sys_dftcoreclkdisable),
        .wfxqc_cpu_archcgen              (wfxqc_cpu_archcgen[core]),
        .nmbistreset                     (nmbistreset ),
        .mbistreq_sync                   (mbistreq_sync),
        .mbistreq_async                  (sys_mbistreq),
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

    if( CMPXABLE == 1 ) begin:g_shared_sync
      logic blankreq_q;
      logic blankack_sync;
      logic set_blankreq;
      logic clr_blankreq;
      logic nxt_blankreq;

      perseus_cb_crg #(
         .CMPXABLE          ( 1                ),
         .SYNC_LEVELS       ( CPU_SYNC_LEVELS  ),
         .RESET_CNTR_WIDTH  ( RESET_CNTR_WIDTH )
      ) u_crg_shared (

        .clk                             (sclk ),
        .nwarmreset_async                (1'b0 ), 
        .ndbgreset_async                 (1'b0 ), 
        .nwarmreset_core_i               (crg_nwarmreset ),
        .ndbgreset_core_i                (crg_ndbgreset  ),
        .archcgen                        (cpm_archsharedcgen ),
        .archcgen_core_i                 (crg_archcgen ),
        .clk_g                           (sys_cpu_sharedclk ),
        .nwarmreset_sync                 (sys_cpu_nsharedreset  ),
        .ndbgreset_sync                  (sys_cpu_nsharedporeset ),
        .nwarmreset_core_o               ( ),
        .ndbgreset_core_o                ( ),
        .archcgen_core_o                 (archcgen_shared),
        .clk_off_i                       (combined_clk_off),
        .clk_off_o                       (shared_clk_off),
        .warmreset_sync_done_o           ( ),
        .dbgreset_sync_done_o            (shared_dbgreset_sync_done),
        .reset_sync_done                 ( ),
        .blankreq                        (shared_blankreq),
        .chi_inactive                    (chi_inactive),
        .dftrstdisable                   (sys_dftrstdisable ),
        .dftcgen                         (sys_dftcgen  ),
        .dftcoreclkdisable               (sys_dftcoreclkdisable),
        .wfxqc_cpu_archcgen              (),
        .nmbistreset                     (nmbistreset ),
        .mbistreq_sync                   (mbistreq_sync),
        .mbistreq_async                  (sys_mbistreq),
        .crg_nporeset                    (sharedcrg_nporeset)
      );

      perseus_cb_vpu_crg #(
         .SYNC_LEVELS       ( CPU_SYNC_LEVELS  ),
         .RESET_CNTR_WIDTH  ( RESET_CNTR_WIDTH )
      ) u_crg_vpu (

        .clk                             (sclk),
        .clk_g                           (sys_cpu_sharedvpuclk),
        .sys_cpu_nvpureset               (nvpureset_int_sync),
        .nvpureset_sync                  (sys_cpu_nvpureset),
        .archcgen_shared                 (archcgen_shared),
        .nwarmreset_shared               (crg_nwarmreset),
        .clk_off_i                       (combined_clk_off),
        .clk_off_o                       (vpu_clk_off),
        .shared_dbgreset_sync_done_i     (shared_dbgreset_sync_done),
        .reset_sync_done                 (vpureset_sync_done),
        .blankreq                        (vpu_blankreq),
        .chi_inactive                    (chi_inactive),
        .dftrstdisable                   (sys_dftrstdisable ),
        .dftcgen                         (sys_dftcgen  ),
        .dftcoreclkdisable               (sys_dftcoreclkdisable),
        .nmbistreset                     (nmbistreset ),
        .mbistreq_sync                   (mbistreq_sync),
        .mbistreq_async                  (sys_mbistreq),
        .sharedcrg_nporeset              (sharedcrg_nporeset)
      );


      perseus_cdc_syncn_sys #(.LEVELS(SYS_SYNC_LEVELS)) u_cdc_blankack_sync (
        .clk     (sclk),
        .reset_n (sharedcrg_nporeset),
        .din_i   (blankack_i),
        .dout_o  (blankack_sync)
      );

      assign chi_inactive = (blankreq_q & blankack_sync) | mbistreq_sync;

      assign set_blankreq = ((|core_blankreq) | vpu_blankreq | shared_blankreq)  & ~blankack_sync;
      assign clr_blankreq = ~((|core_blankreq) | vpu_blankreq | shared_blankreq) &  blankack_sync;

      assign nxt_blankreq = (set_blankreq | blankreq_q) & ~clr_blankreq;

      always_ff @(posedge sclk or negedge sharedcrg_nporeset)
        if (~sharedcrg_nporeset)
          blankreq_q <= 1'b0;
        else
          blankreq_q <= nxt_blankreq;

      assign blankreq_o = blankreq_q;

    end else begin:g_noshared_sync
      assign sys_cpu_sharedclk                      = 1'b0;
      assign sys_cpu_sharedvpuclk                   = 1'b0;
      assign sys_cpu_nsharedreset                   = 1'b0;
      assign sys_cpu_nsharedporeset                 = 1'b0;
      assign sys_cpu_sharedarchcgen                 = 1'b0;
      assign sys_cpu_nvpureset                      = 1'b1;
      assign vpureset_sync_done                     = 1'b1;
      assign shared_clk_off                         = 1'b0;
      assign vpu_clk_off                            = 1'b0;
      assign shared_blankreq                        = 1'b0;
      assign vpu_blankreq                           = 1'b0;
      assign chi_inactive                           = 1'b1;
      assign blankreq_o                             = 1'b0;
      assign sharedcrg_nporeset                     = crg_nporeset[0];
    end

    assign sys_cpu_archcgen[NUM_CMPXCORES-1:0] = wfxqc_cpu_archcgen[NUM_CMPXCORES-1:0];

    assign sys_cpu_dftcoreclkdisable           = 1'b0;

  end else begin: g_async

    assign sys_cpu_clk        [NUM_CMPXCORES-1:0] = {NUM_CMPXCORES{1'b0}};    
    assign sys_cpu_ncorereset [NUM_CMPXCORES-1:0] = nsysreset_sync  [NUM_CMPXCORES-1:0];
    assign sys_cpu_ncpuporeset[NUM_CMPXCORES-1:0] = nsysporeset_sync[NUM_CMPXCORES-1:0];
    assign sys_cpu_archcgen   [NUM_CMPXCORES-1:0] = cpm_archcgen    [NUM_CMPXCORES-1:0];

    assign blankreq_o                             = 1'b0;

    assign sys_cpu_dftcoreclkdisable              = sys_dftcoreclkdisable;
    assign sys_cpu_mbistreq                       = sys_mbistreq;

    assign crg_reset_sync_done[NUM_CMPXCORES-1:0] = cpu_sys_reset_sync_done[NUM_CMPXCORES-1:0];

    if(CMPXABLE == 1) begin : g_vpureset_sync_en
      perseus_cdc_syncn_sys #(.LEVELS(SYS_SYNC_LEVELS)) u_cdc_vpu_reset_sync_done (
        .clk     (periphclk),
        .reset_n (nsysreset),
        .din_i   (cpu_sys_vpureset_sync_done),
        .dout_o  (vpureset_sync_done)
      );
    end else begin : g_vpureset_sync_disen
      assign vpureset_sync_done = 1'b1;
    end

    assign sys_cpu_warmreset_wfxwake[NUM_CMPXCORES-1:0] = {NUM_CMPXCORES{1'b0}};

    if( CMPXABLE == 1 ) begin:g_shared_async
      assign sys_cpu_sharedclk                      = 1'b0; 
      assign sys_cpu_sharedvpuclk                   = 1'b0; 
      assign sys_cpu_nsharedreset                   = 1'b0; 
      assign sys_cpu_nsharedporeset                 = 1'b0; 
      assign sys_cpu_sharedarchcgen                 = cpm_archsharedcgen;
      assign sys_cpu_nvpureset                      = nvpureset_int_sync;
    end else begin:g_noshared_async
      assign sys_cpu_sharedclk                      = 1'b0;
      assign sys_cpu_sharedvpuclk                   = 1'b0;
      assign sys_cpu_nsharedreset                   = 1'b0;
      assign sys_cpu_nsharedporeset                 = 1'b0;
      assign sys_cpu_sharedarchcgen                 = 1'b0;
      assign sys_cpu_nvpureset                      = 1'b1;
    end
  end 

  assign sys_cpu_nmbistreset = nmbistreset;


endmodule
