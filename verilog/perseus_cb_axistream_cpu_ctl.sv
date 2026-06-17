//-----------------------------------------------------------------------------
// The confidential and proprietary information contained in this file may
// only be used by a person authorised under and to the extent permitted
// by a subsisting licensing agreement from Arm Limited or its affiliates.
//
//            (C) COPYRIGHT 2019-2022 Arm Limited or its affiliates.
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

module perseus_cb_axistream_cpu_ctl
  import perseus_cb_pkg::*;
#(
  parameter CMPXABLE      = 0,
  parameter NUM_CMPXCORES = 1,
  parameter NUM_CMPXPES = 1,
  parameter SYNC_LEVELS = 2
)
(
  input wire logic clk,
  input wire logic reset_n,

  input wire logic [NUM_CMPXCORES-1:0]          cpu_pmusnapshotack_i,
  output     logic [NUM_CMPXCORES-1:0]          cb_pmusnapshotreq_o,

  input wire logic [NUM_CMPXPES-1:0]            cpu_ntrbirq_i,
  input wire logic [NUM_CMPXPES-1:0]            cpu_npmbirq_i,
  input wire logic [NUM_CMPXPES-1:0]            cpu_ncommirq_i,
  input wire logic [NUM_CMPXPES-1:0]            cpu_npmuirq_i,
  input wire logic [NUM_CMPXPES-1:0]            cpu_nvcpumntirq_i,

  output     logic [NUM_CMPXPES-1:0]            cb_nfiq_o,
  output     logic [NUM_CMPXPES-1:0]            cb_nirq_o,
  output     logic [NUM_CMPXPES-1:0]            cb_nvfiq_o,
  output     logic [NUM_CMPXPES-1:0]            cb_nvirq_o,

  output     logic [NUM_CMPXCORES-1:0]          cb_dispblk_o,
  output     logic [NUM_CMPXCORES-1:0][3:0]     cb_pdpstate_o,
  output     logic [NUM_CMPXCORES-1:0][1:0]     cb_mpmmstate_o,
  output     logic [NUM_CMPXCORES-1:0]          cb_mpmmen_o,
  output     logic [NUM_CMPXCORES-1:0]          cb_eladisable_o,
  output     logic [NUM_CMPXCORES-1:0]          cb_dbgen_o,
  output     logic [NUM_CMPXCORES-1:0]          cb_spiden_o,


  input wire xpt_axi_payld_t                    cs_payld_i,
  input wire logic                              cs_tvalid_i,
  output     logic                              cs_tready_o,
  input wire logic                              cs_tready_i,
  output     logic                              cs_tvalid_o,
  output     xpt_axi_payld_t                    cs_payld_o,


  input wire xpt_axi_payld_t                    sc_payld_i,
  input wire logic                              sc_tvalid_i,
  output     logic                              sc_tready_o,
  input wire logic                              sc_tready_i,
  output     logic                              sc_tvalid_o,
  output     xpt_axi_payld_t                    sc_payld_o,

  output     logic [NUM_CMPXCORES-1:0]          axist_dbgidle,
  output     logic [NUM_CMPXCORES-1:0]          axist_intfidle,

  input wire logic [NUM_CMPXCORES-1:0]          idle_in_wfx_ret,
  input wire logic [NUM_CMPXCORES-1:0]          idle_axist_off_noret,
  input wire logic [NUM_CMPXCORES-1:0]          idle_axist_semioff_noret,
  input wire logic [NUM_CMPXCORES-1:0]          idle_axist_dbgrecov,
  input wire logic [NUM_CMPXCORES-1:0]          warmreset_core_logical
);


  localparam IRQSC_W    = $bits(xpt_irq_t)    ; 
  localparam IRQSCEN_W  = $bits(xpt_irqen_t)  ; 
  localparam IRQCPU_W   = $bits(cpu_irq_t)    ; 
  localparam IRQTM_W    = $bits(tm_irq_t)     ; 
  localparam FLUSH_RESP = (CMPXABLE      == 0) ? 0 : 1; 
  localparam CS_ARB_LSB = FLUSH_RESP + 1;
  localparam CS_NUM_ARB = NUM_CMPXPES + NUM_CMPXCORES + FLUSH_RESP + 2;

  logic           [NUM_CMPXCORES-1:0]           pmu_clken;
  logic           [NUM_CMPXCORES-1:0]           sc_pmureq_vld;
  logic           [NUM_CMPXCORES-1:0]           sc_pmureq_in;
  logic           [NUM_CMPXCORES-1:0]           sc_pmureq_nxt;
  logic           [NUM_CMPXCORES-1:0]           sc_pmureq_q;
  logic           [NUM_CMPXCORES-1:0]           cpu_pmuack_q;
  logic           [NUM_CMPXCORES-1:0]           cpu_pmuack_in;
  logic           [NUM_CMPXCORES-1:0]           cpu_pmuack_create;
  logic           [NUM_CMPXCORES-1:0]           cpu_pmuack_clr;
  logic           [NUM_CMPXCORES-1:0]           cpu_pmuack_set;
  logic           [NUM_CMPXCORES-1:0]           pmuack_arb_tvalid_q;
  logic           [NUM_CMPXCORES-1:0]           pmuack_arb_tvalid_nxt;
  logic           [NUM_CMPXCORES-1:0]           pmuack_arb_tvalid;
  xpt_axi_payld_t [NUM_CMPXCORES-1:0]           pmuack_arb_payld;
  logic           [NUM_CMPXCORES-1:0]           arb_pmuack_tready;
  logic                                         sc_irq_en;
  logic           [NUM_CMPXPES-1:0]             sc_irq_peid;
  logic           [2**NUM_CMPXPES-1:0]          sc_irq_peid_1hot;
  xpt_irq_t       [NUM_CMPXPES-1:0]             sc_irq_q;
  xpt_irq_t       [NUM_CMPXPES-1:0]             sc_irq_in;
  logic           [2**NUM_CMPXCORES-1:0]        sc_irqen_peid_1hot;
  xpt_irqen_t     [NUM_CMPXCORES-1:0]           sc_irqen_q;
  xpt_irqen_t     [NUM_CMPXCORES-1:0]           sc_irqen_in;
  cpu_irq_t       [NUM_CMPXPES-1:0]             cpu_irq_in;
  cpu_irq_t       [NUM_CMPXPES-1:0]             cpu_irq_q;
  cpu_irq_t       [NUM_CMPXPES-1:0]             cpu_irq_create;
  logic           [NUM_CMPXPES-1:0]             cpu_irq_en;
  logic           [NUM_CMPXPES-1:0]             cpu_irq_pyl_en;
  logic           [NUM_CMPXPES-1:0]             irq_arb_tvalid_q;
  cpu_irq_t       [NUM_CMPXPES-1:0]             irq_arb_tdata_q;
  logic           [NUM_CMPXPES-1:0]             irq_arb_tvalid;
  xpt_axi_payld_t [NUM_CMPXPES-1:0]             irq_arb_payld;
  logic           [NUM_CMPXPES-1:0]             arb_irq_tready;

  logic           [CS_NUM_ARB-1:0]              cs_arb_valid;
  logic           [CS_NUM_ARB-1:0]              cs_arb_ready;
  xpt_axi_payld_t [CS_NUM_ARB-1:0]              cs_arb_payload;

  logic                                         sc_flush_resp;
  logic                                         flush_buf_new;
  xpt_axi_tid_t                                 flush_buf;
  logic                                         flush_buf_val;
  logic                                         flush_buf_val_nxt;

  logic           [NUM_CMPXCORES-1:0]           sri_rdresp_kill;
  logic           [NUM_CMPXCORES-1:0]           cs_flush_resp;
  logic           [NUM_CMPXCORES-1:0]           cs_sri_rd;
  logic           [NUM_CMPXCORES-1:0]           sri_rdresp_kill_nxt;
  logic           [NUM_CMPXCORES-1:0]           sc_peid_dec;

  logic                                         sc_tvalid_i_qual;
  logic                                         sc_pkt_drop;
  logic                                         sc_pkt_slverr;
  logic                                         sc_pkt_pass;
  logic                                         slverr_buf_val;
  logic                                         slverr_buf_tready;
  xpt_axi_payld_t                               slverr_payld;

  logic           [NUM_CMPXCORES-1:0]           warmreset_core_logical_d1;
  logic           [NUM_CMPXCORES-1:0]           warmreset_core_logical_rise;
  logic           [NUM_CMPXCORES-1:0]           warmreset_core_logical_fall;
  logic           [NUM_CMPXCORES-1:0]           idle_off_override;
  logic           [NUM_CMPXCORES-1:0]           idle_off_override_q;
  logic           [NUM_CMPXCORES-1:0]           axist_off_noret_qual;
  logic           [NUM_CMPXCORES-1:0]           axist_semioff_noret_qual;

  always_ff @(posedge clk or negedge reset_n) begin
    if(~reset_n) begin
      warmreset_core_logical_d1 <= '1;
      idle_off_override_q       <= '0;
    end
    else begin
      warmreset_core_logical_d1 <= warmreset_core_logical;
      idle_off_override_q       <= idle_off_override;
    end
  end

  for (genvar core = 0; core < NUM_CMPXCORES; core++) begin : gen_core
    assign idle_off_override[core] = (( idle_axist_off_noret[core] |  idle_axist_semioff_noret[core]) & warmreset_core_logical_fall[core]) ? 1'b1 : 
                                     ((~idle_axist_off_noret[core] & ~idle_axist_semioff_noret[core]) | warmreset_core_logical_rise[core]) ? 1'b0 : 
                                                                                                                                             idle_off_override_q[core];
    assign warmreset_core_logical_rise[core] =  warmreset_core_logical[core] & ~warmreset_core_logical_d1[core];
    assign warmreset_core_logical_fall[core] = ~warmreset_core_logical[core] &  warmreset_core_logical_d1[core];

    assign axist_off_noret_qual[core]     = ~idle_off_override[core] & idle_axist_off_noret[core];
    assign axist_semioff_noret_qual[core] = ~idle_off_override[core] & idle_axist_semioff_noret[core];
  end

  perseus_cb_axistream_slverr
  #(.NUM_CMPXCORES       (NUM_CMPXCORES),
    .NUM_CMPXPES         (NUM_CMPXPES),
    .HOLD_PASS           (1),
    .FILTER_STATIC_CFG   (1),
    .GEN_INTFIDLE        (1))
  u_slverr
   (.clk                 (clk),
    .reset_n             (reset_n),

    .sc_tvalid_i         (sc_tvalid_i),
    .sc_tready_i         (sc_tready_o),
    .sc_payld_i          (sc_payld_i),

    .sc_pkt_slverr       (sc_pkt_slverr),
    .sc_pkt_drop         (sc_pkt_drop),
    .sc_pkt_pass         (sc_pkt_pass),

    .slverr_buf_val      (slverr_buf_val),
    .slverr_buf_tready   (slverr_buf_tready),
    .slverr_payld        (slverr_payld),

    .axist_dbgidle       (axist_dbgidle),
    .axist_intfidle      (axist_intfidle),
    .sri_rdresp_kill     (sri_rdresp_kill),
    .axist_off_noret     (axist_off_noret_qual),
    .axist_semioff_noret (axist_semioff_noret_qual)
    );

  assign sc_tvalid_i_qual = sc_tvalid_i & sc_pkt_pass;

  assign pmu_clken[NUM_CMPXCORES-1:0] = sc_pmureq_vld[NUM_CMPXCORES-1:0]     |
                                        sc_pmureq_q[NUM_CMPXCORES-1:0]       |
                                        cpu_pmuack_create[NUM_CMPXCORES-1:0] |
                                        cpu_pmuack_clr[NUM_CMPXCORES-1:0]    |
                                        cpu_pmuack_q[NUM_CMPXCORES-1:0];

  for (genvar core = 0; core < NUM_CMPXCORES; core = core + 1) begin : g_pmusnapshot_req
    assign sc_pmureq_vld[core] = sc_tvalid_i_qual                       &
                                 (sc_payld_i.tid.pkt_id == PMUSNAPSHOT) &
                                 (sc_payld_i.tid.peid[XPT_PEID_W-1:0] == core[XPT_PEID_W-1:0]);
    assign sc_pmureq_in[core]  = sc_pmureq_vld[core] ? sc_payld_i.tdata[0] :
                                                       sc_pmureq_q[core];
    assign sc_pmureq_nxt[core] = sc_pmureq_in[core] &
                                 ~warmreset_core_logical[core];

    always_ff @(posedge clk or negedge reset_n) begin
      if(~reset_n)
        sc_pmureq_q[core] <= 1'b0;
      else if(pmu_clken[core])
        sc_pmureq_q[core] <= sc_pmureq_nxt[core];
    end
  end

  for (genvar core = 0; core < NUM_CMPXCORES; core = core + 1) begin : g_pmusnapshot_ack

    assign cpu_pmuack_in[core] =
      (idle_in_wfx_ret[core])          ? cpu_pmuack_q[core] :               
      (idle_axist_off_noret[core]     |
       idle_axist_semioff_noret[core] |
       idle_axist_dbgrecov[core]      ) ? (cpu_pmuack_q[core] &              
                                           ~warmreset_core_logical[core]) : 
                                         cpu_pmusnapshotack_i[core];        

    always_ff @(posedge clk or negedge reset_n) begin
      if(~reset_n)
        cpu_pmuack_q[core] <= 1'b0;
      else if(pmu_clken[core])
        cpu_pmuack_q[core] <= cpu_pmuack_in[core];
    end

    assign cpu_pmuack_create[core]     = (cpu_pmuack_in[core] ^
                                          cpu_pmuack_q[core]) &
                                          ~idle_axist_off_noret[core] &
                                          ~idle_axist_semioff_noret[core] &
                                          ~idle_axist_dbgrecov[core]; 

    assign cpu_pmuack_clr[core]        = (pmuack_arb_tvalid_q[core] &
                                           arb_pmuack_tready[core])   |
                                         idle_axist_off_noret[core];
    assign cpu_pmuack_set[core]        = pmuack_arb_tvalid_q[core] &
                                         ~arb_pmuack_tready[core];
    assign pmuack_arb_tvalid_nxt[core] = (cpu_pmuack_create[core] &
                                           ~cpu_pmuack_clr[core])   |
                                         cpu_pmuack_set[core];

    always_ff @(posedge clk or negedge reset_n) begin
      if(~reset_n)
        pmuack_arb_tvalid_q[core] <= 1'b0;
      else if(pmu_clken[core])
        pmuack_arb_tvalid_q[core] <= pmuack_arb_tvalid_nxt[core];
    end

    assign pmuack_arb_tvalid[core]                         = pmuack_arb_tvalid_q[core];
    assign pmuack_arb_payld[core].tdata[TDATA_W-1:0]       = {{(TDATA_W-1){1'b0}}, cpu_pmuack_q[core]};
    assign pmuack_arb_payld[core].tid.pkt_id               = PMUSNAPSHOT;
    assign pmuack_arb_payld[core].tid.peid[XPT_PEID_W-1:0] = core[XPT_PEID_W-1:0];
    assign pmuack_arb_payld[core].tlast                    = 1'b1;
    assign pmuack_arb_payld[core].tuser[TUSER_W-1:0]       = {TUSER_W{1'b0}};
  end

  assign cb_pmusnapshotreq_o = sc_pmureq_q;

  assign sc_irq_en = sc_tvalid_i_qual & ( sc_payld_i.tid.pkt_id == IRQ );

  assign sc_irq_peid[CPU_PEID_W-1:0] = sc_payld_i.tid.peid[CPU_PEID_W-1:0];

  always_comb begin:g_scirq_dec1hot
    for( integer i=0; i<2**CPU_PEID_W; i++ )
      sc_irqen_peid_1hot[i] = ( sc_irq_peid[CPU_PEID_W-1:0] == i[CPU_PEID_W-1:0] );
  end

  assign sc_irq_peid_1hot[2**CPU_PEID_W-1:0] = sc_irqen_peid_1hot[2**CPU_PEID_W-1:0];

  for( genvar pe=0; pe < NUM_CMPXPES; pe++ ) begin:g_sc_iq
    assign sc_irq_in[pe] = sc_irq_peid_1hot[pe] ? sc_payld_i.tdata[IRQSC_W-1:0] :  sc_irq_q[pe];
    always_ff @(posedge clk or negedge reset_n) begin
      if(~reset_n)
        sc_irq_q[pe] <= {IRQSC_W{1'b1}};
      else if(sc_irq_en)
        sc_irq_q[pe] <= sc_irq_in[pe];
    end

    assign cb_nfiq_o [pe] = sc_irq_q[pe].nfiq;
    assign cb_nirq_o [pe] = sc_irq_q[pe].nirq;
    assign cb_nvfiq_o[pe] = sc_irq_q[pe].nvfiq;
    assign cb_nvirq_o[pe] = sc_irq_q[pe].nvirq;
  end 

  for( genvar core=0; core < NUM_CMPXCORES; core++ ) begin:g_sc_iqen
    assign sc_irqen_in[core] = sc_irqen_peid_1hot[core] ? sc_payld_i.tdata[(IRQSCEN_W+IRQSC_W)-1:IRQSC_W] : sc_irqen_q[core];
    always_ff @(posedge clk or negedge reset_n) begin
      if(~reset_n)
        sc_irqen_q[core] <= {IRQSCEN_W{1'b0}};
      else if(sc_irq_en)
        sc_irqen_q[core] <= sc_irqen_in[core];
    end

    assign cb_dispblk_o   [core] = sc_irqen_q[core].dispblk;
    assign cb_pdpstate_o  [core] = sc_irqen_q[core].pdpstate;
    assign cb_mpmmstate_o [core] = sc_irqen_q[core].mpmmstate;
    assign cb_mpmmen_o    [core] = sc_irqen_q[core].mpmmen;
    assign cb_eladisable_o[core] = sc_irqen_q[core].eladisable;
    assign cb_dbgen_o     [core] = sc_irqen_q[core].dbgen;
    assign cb_spiden_o    [core] = sc_irqen_q[core].spiden;
  end 

  for( genvar pe=0; pe < NUM_CMPXPES; pe++ ) begin:g_cpu_iq

    assign cpu_irq_in[pe] = { cpu_ntrbirq_i[pe], cpu_npmbirq_i[pe], cpu_ncommirq_i[pe],
                              cpu_npmuirq_i[pe], cpu_nvcpumntirq_i[pe] };

    always_ff @(posedge clk or negedge reset_n) begin
      if(~reset_n)
        cpu_irq_q[pe] <= {IRQCPU_W{1'b1}};
      else if(cpu_irq_en[pe])
        cpu_irq_q[pe] <= cpu_irq_in[pe];
    end

    assign cpu_irq_create[pe] = cpu_irq_in[pe] ^ cpu_irq_q[pe];
    assign cpu_irq_en    [pe] = ~irq_arb_tvalid_q[pe] | arb_irq_tready[pe];
    assign cpu_irq_pyl_en[pe] = (|cpu_irq_create[pe]) & cpu_irq_en[pe];

    always_ff @(posedge clk or negedge reset_n) begin
      if(~reset_n)
        irq_arb_tvalid_q[pe] <= 1'b0;
      else if(cpu_irq_en[pe])
        irq_arb_tvalid_q[pe] <= |cpu_irq_create[pe];
    end

    always_ff @(posedge clk or negedge reset_n) begin
      if(~reset_n)
        irq_arb_tdata_q[pe] <= {IRQCPU_W{1'b0}};
      else if(cpu_irq_pyl_en[pe])
        irq_arb_tdata_q[pe] <=  cpu_irq_in[pe];
    end

    assign irq_arb_tvalid[pe]                          = irq_arb_tvalid_q[pe];
    assign irq_arb_payld [pe].tdata[TDATA_W-1:0]       = {{TDATA_W-IRQCPU_W-IRQTM_W{1'b0}}, irq_arb_tdata_q[pe], {IRQTM_W{1'b0}} };
    assign irq_arb_payld [pe].tid.pkt_id               = IRQ;
    assign irq_arb_payld [pe].tid.peid[XPT_PEID_W-1:0] = pe[XPT_PEID_W-1:0];
    assign irq_arb_payld [pe].tlast                    = 1'b1;
    assign irq_arb_payld [pe].tuser[TUSER_W-1:0]       = {TUSER_W{1'b0}};

  end 


  assign cs_arb_valid  [CS_NUM_ARB-1:CS_ARB_LSB] = {irq_arb_tvalid[NUM_CMPXPES-1:0], pmuack_arb_tvalid[NUM_CMPXCORES-1:0], cs_tvalid_i};
  assign cs_arb_payload[CS_NUM_ARB-1:CS_ARB_LSB] = {irq_arb_payld [NUM_CMPXPES-1:0], pmuack_arb_payld [NUM_CMPXCORES-1:0], cs_payld_i};
  assign {arb_irq_tready[NUM_CMPXPES-1:0], arb_pmuack_tready[NUM_CMPXCORES-1:0], cs_tready_o} = cs_arb_ready[CS_NUM_ARB-1:CS_ARB_LSB];

  if (FLUSH_RESP) begin : gen_arb_flush
    assign cs_arb_valid  [0]       = flush_buf_val;
    assign cs_arb_payload[0].tid   = flush_buf;
    assign cs_arb_payload[0].tdata = '0;
    assign cs_arb_payload[0].tuser = '0;
    assign cs_arb_payload[0].tlast = 1'b1;
  end

  assign cs_arb_valid  [FLUSH_RESP] = slverr_buf_val;
  assign cs_arb_payload[FLUSH_RESP] = slverr_payld;
  assign slverr_buf_tready          = cs_arb_ready[FLUSH_RESP];

  perseus_cb_axistream_arb #(
    .PKT_INTERLEAVE( 0 ),
    .NUM_ARB       ( CS_NUM_ARB)
  ) u_axi_arb_cs (
    .clk         ( clk         ),
    .reset_n     ( reset_n     ),

    .valid_i     ( cs_arb_valid),
    .payload_i   ( cs_arb_payload),
    .ready_o     ( cs_arb_ready),

    .ready_i     ( cs_tready_i ),
    .valid_o     ( cs_tvalid_o ),
    .payload_o   ( cs_payld_o  )
  );

  for (genvar core = 0; core < NUM_CMPXCORES; core++) begin : gen_sri_flush_resp
    assign cs_sri_rd[core]     = cs_tvalid_i & (cs_payld_i.tid.pkt_id == CB_SYSREG_R  ) & (cs_payld_i.tid.peid == core[XPT_PEID_W-1:0]) & cs_tready_o;
    assign sc_peid_dec[core] = (sc_payld_i.tid.peid == core[XPT_PEID_W-1:0]);

    if (FLUSH_RESP) begin : gen_resp_flush
      assign cs_flush_resp[core] = flush_buf_new & sc_peid_dec[core];

      assign sri_rdresp_kill[core]     = warmreset_core_logical[core];
      assign sri_rdresp_kill_nxt[core] = 1'b0;
    end
    else begin : gen_resp_noflush
      assign cs_flush_resp[core] = (sc_tvalid_i & (sc_payld_i.tid.pkt_id == SB_CORE_FLUSH) & (sc_payld_i.tid.peid == core[XPT_PEID_W-1:0]) & sc_tready_o) |
                                   (cs_tvalid_i & (cs_payld_i.tid.pkt_id == SB_CORE_FLUSH) & (cs_payld_i.tid.peid == core[XPT_PEID_W-1:0]) & cs_tready_o);

      assign sri_rdresp_kill_nxt[core] = cs_flush_resp[core] ? 1'b1 :
                                         cs_sri_rd[core]     ? 1'b0 : sri_rdresp_kill[core];

      always_ff @(posedge clk or negedge reset_n) begin
        if(~reset_n)
          sri_rdresp_kill[core] <= 1'b0;
        else
          sri_rdresp_kill[core] <= sri_rdresp_kill_nxt[core];
      end
    end
  end 

  if (FLUSH_RESP) begin : gen_flush_resp
    logic flush_buf_cgen;
    logic flush_buf_drain;

    assign sc_flush_resp     = (sc_payld_i.tid.pkt_id == SB_CORE_FLUSH);

    assign flush_buf_new     = ~flush_buf_val & sc_flush_resp & sc_tvalid_i_qual;
    assign flush_buf_drain   = flush_buf_val & cs_arb_ready[0];

    assign flush_buf_val_nxt = flush_buf_new   ? 1'b1 :
                               flush_buf_drain ? 1'b0 : flush_buf_val;

    assign flush_buf_cgen    = flush_buf_new | flush_buf_drain;

    always_ff @(posedge clk or negedge reset_n) begin
      if(~reset_n)
        flush_buf_val <= 1'b0;
      else if (flush_buf_cgen)
        flush_buf_val <= flush_buf_val_nxt;
    end

    always_ff @(posedge clk) begin
     if (flush_buf_cgen)
       flush_buf <= sc_payld_i.tid;
    end

  end 
  else begin : gen_no_flush_resp
     assign sc_flush_resp     = 1'b0;
     assign flush_buf_val     = 1'b0;
     assign flush_buf_val_nxt = 1'b0;
     assign flush_buf         = '0;
     assign flush_buf_new     = '0;
  end 


  assign sc_tvalid_o = sc_tvalid_i_qual & ~( sc_payld_i.tid.pkt_id == IRQ ) & ~( sc_payld_i.tid.pkt_id == PMUSNAPSHOT ) & ~sc_flush_resp;
  assign sc_payld_o  = sc_payld_i;
  assign sc_tready_o = (sc_tvalid_i & sc_flush_resp) ? ~flush_buf_val  : 
                       sc_pkt_slverr                 ? ~slverr_buf_val : 
                       sc_pkt_drop                   ? 1'b1            : 
                       (sc_pkt_pass &  (sc_irq_en | (|sc_pmureq_vld[NUM_CMPXCORES-1:0]) | sc_tready_i));

endmodule
