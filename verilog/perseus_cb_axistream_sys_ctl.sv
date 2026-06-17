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

module perseus_cb_axistream_sys_ctl
  import perseus_cb_pkg::*;
#(
  parameter NUM_CMPXCORES = 1,
  parameter NUM_CMPXPES = 1,
  parameter SYNC_LEVELS = 2
)
(
  input wire logic clk,
  input wire logic reset_n,

  input wire logic [NUM_CMPXPES-1:0]            tm_ncnthpirq_i,
  input wire logic [NUM_CMPXPES-1:0]            tm_ncnthvirq_i,
  input wire logic [NUM_CMPXPES-1:0]            tm_ncnthpsirq_i,
  input wire logic [NUM_CMPXPES-1:0]            tm_ncnthvsirq_i,
  input wire logic [NUM_CMPXPES-1:0]            tm_ncntpnsirq_i,
  input wire logic [NUM_CMPXPES-1:0]            tm_ncntpsirq_i,
  input wire logic [NUM_CMPXPES-1:0]            tm_ncntvirq_i,

  output      logic [NUM_CMPXPES-1:0]           axis_fiq_o ,
  output      logic [NUM_CMPXPES-1:0]           axis_irq_o ,
  output      logic [NUM_CMPXPES-1:0]           axis_vfiq_o,
  output      logic [NUM_CMPXPES-1:0]           axis_virq_o,

  output     xpt_sri_req_t  [NUM_CMPXCORES-1:0] axis_tm_srireq_o,
  input wire xpt_sri_resp_t [NUM_CMPXCORES-1:0] tm_axis_sriresp_i,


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

  input wire logic [NUM_CMPXCORES-1:0]           cpm_axist_off_noret,
  input wire logic [NUM_CMPXCORES-1:0]           cpm_axist_semioff_noret,

  input wire logic [NUM_CMPXCORES-1:0]           sysreset_core_logical
);

  localparam SC_SKID_DEPTH = 1; 
  localparam SC_SKID_WIDTH = $bits(xpt_axi_payld_t);

  localparam IRQSC_W    = $bits(xpt_irq_t)    ; 
  localparam IRQTM_W    = $bits(tm_irq_t)     ; 

  localparam SRI_CS_ADDR_TRANSF = 0; 
  localparam SRI_CS_WR_TRANSF   = 4;
  localparam SRI_CS_MAX_TRANSF  = SRI_CS_WR_TRANSF + SRI_CS_ADDR_TRANSF + 1;
  localparam SRI_SC_WR_TRANSF   = 0;
  localparam SRI_SC_RD_TRANSF   = 3;
  localparam SRI_SC_MAX_TRANSF  = SRI_SC_RD_TRANSF + 1;

  logic                                                       sri_en;
  logic                                                       sri_req_en;
  logic                                                       sri_addr_vld;
  logic           [SRI_CS_WR_TRANSF-1:0]                      sri_data_vld;
  logic                                                       sri_rd;
  logic                                                       sri_wr;
  xpt_sri_req_t                                               sri_req_q;
  logic           [CPU_PEID_W-1:0]                            sri_req_peid_q;
  logic           [2**CPU_PEID_W-1:0]                         sri_req_peid_1hot;
  logic           [SRI_CS_MAX_TRANSF-1:0]                     sri_cs_1hot_transfer_in;
  logic           [SRI_CS_MAX_TRANSF-1:0]                     sri_cs_1hot_transfer_q;
  logic           [NUM_CMPXCORES-1:0]                         sri_cs_transfer_rst_slice;
  logic                                                       sri_cs_transfer_rst;
  xpt_sri_resp_t                                              sri_resp_mux_o;

  logic           [NUM_CMPXCORES-1:0]                         sri_ack_en;
  logic           [NUM_CMPXCORES-1:0]                         sri_ack_transfer_done;
  logic           [NUM_CMPXCORES-1:0] [SRI_SC_MAX_TRANSF-1:0] sri_sc_1hot_transfer_in;
  logic           [NUM_CMPXCORES-1:0] [SRI_SC_MAX_TRANSF-1:0] sri_sc_1hot_transfer_q;
  logic           [NUM_CMPXCORES-1:0]                         sri_resp_wr_q;
  xpt_sri_resp_t  [NUM_CMPXCORES-1:0]                         sri_resp_q;

  logic           [NUM_CMPXCORES-1:0]                         sri_arb_tvalid;
  logic           [NUM_CMPXCORES-1:0]                         sri_arb_tvalid_raw;
  xpt_axi_payld_t [NUM_CMPXCORES-1:0]                         sri_arb_payld;
  xpt_axi_payld_t [NUM_CMPXCORES-1:0]                         sri_mux_payld;
  logic           [NUM_CMPXCORES-1:0]                         arb_sri_tready;
  logic           [NUM_CMPXCORES-1:0]                         sri_arb_taccept;

  logic           [NUM_CMPXCORES-1:0]                         sri_resp_pass_inprog;
  logic           [NUM_CMPXCORES-1:0]                         sri_resp_pass_inprog_nxt;
  logic           [NUM_CMPXCORES-1:0]                         sri_resp_drop_inprog;
  logic           [NUM_CMPXCORES-1:0]                         sri_resp_drop_inprog_nxt;
  logic           [NUM_CMPXCORES-1:0]                         sri_resp_drop_new;
  logic           [NUM_CMPXCORES-1:0]                         sri_resp_pass_new;

  logic                                                       cs_arb_tvalid;
  xpt_axi_payld_t                                             cs_arb_payld;
  logic                                                       arb_cs_tready;

  logic                                                       sc_irq_en;
  logic           [NUM_CMPXPES-1:0]                           sc_irq_peid;
  logic           [2**NUM_CMPXPES-1:0]                        sc_irq_peid_1hot;
  xpt_irq_t       [NUM_CMPXPES-1:0]                           sc_irq_q;
  xpt_irq_t       [NUM_CMPXPES-1:0]                           sc_irq_in;
  tm_irq_t        [NUM_CMPXPES-1:0]                           tm_irq_in;
  tm_irq_t        [NUM_CMPXPES-1:0]                           tm_irq_q;
  tm_irq_t        [NUM_CMPXPES-1:0]                           tm_irq_create;
  logic           [NUM_CMPXPES-1:0]                           tm_irq_en;
  logic           [NUM_CMPXPES-1:0]                           tm_irq_pyl_en;
  logic           [NUM_CMPXPES-1:0]                           irq_arb_tvalid_q;
  tm_irq_t        [NUM_CMPXPES-1:0]                           irq_arb_tdata_q;
  logic           [NUM_CMPXPES-1:0]                           irq_arb_tvalid;
  xpt_axi_payld_t [NUM_CMPXPES-1:0]                           irq_arb_payld;
  logic           [NUM_CMPXPES-1:0]                           arb_irq_tready;

  logic                                                       axist_off_noret_muxed;
  logic                                                       axist_semioff_noret_muxed;

  logic                                                       sc_pkt_drop;
  logic                                                       sc_pkt_slverr;
  logic                                                       sc_pkt_pass;
  logic                                                       slverr_buf_val;
  logic                                                       slverr_buf_tready;
  xpt_axi_payld_t                                             slverr_payld;

  logic                                                       sc_tvalid_qual;
  logic                                                       sc_tready_arb;

  logic                                                       sc_tdone;
  logic                                                       sc_taccept;

  xpt_axi_payld_t                                             sc_skid_payld;
  logic                                                       sc_skid_tvalid;
  logic                                                       sc_skid_push;
  logic                                                       sc_skid_pop;
  logic                                                       sc_skid_full;
  logic                                                       sc_skid_empty;

  assign sc_skid_push   = sc_tvalid_i & ~sc_skid_full;
  assign sc_tready_o    = ~sc_skid_full;
  assign sc_skid_tvalid = ~sc_skid_empty;
  assign sc_skid_pop    = sc_skid_tvalid & ((sc_pkt_pass & sc_tready_arb)    |  
                                            sc_pkt_drop                      |  
                                            (sc_pkt_slverr & ~slverr_buf_val)); 

  perseus_cb_skid_fifo
    #(.FIFO_WIDTH (SC_SKID_WIDTH),
      .FIFO_DEPTH (SC_SKID_DEPTH))
   u_sc_skid
     (.clk        (clk),
      .reset_n    (reset_n),

      .data_in    (sc_payld_i),
      .data_out   (sc_skid_payld),
      .valid_out  (), 

      .push       (sc_skid_push),
      .spec_push  (sc_skid_push),
      .pop        (sc_skid_pop),

      .fifo_empty (sc_skid_empty),
      .fifo_full  (sc_skid_full)
     );

  perseus_cb_axistream_slverr
   #(.NUM_CMPXCORES       (NUM_CMPXCORES),
     .NUM_CMPXPES         (NUM_CMPXPES),
     .HOLD_PASS           (0))
  u_slverr
    (.clk                 (clk),
     .reset_n             (reset_n),

     .sc_tvalid_i         (sc_skid_tvalid),
     .sc_tready_i         (sc_skid_pop),
     .sc_payld_i          (sc_skid_payld),

     .sc_pkt_slverr       (sc_pkt_slverr),
     .sc_pkt_drop         (sc_pkt_drop),
     .sc_pkt_pass         (sc_pkt_pass),

     .slverr_buf_val      (slverr_buf_val),
     .slverr_buf_tready   (slverr_buf_tready),
     .slverr_payld        (slverr_payld),

     .axist_dbgidle       (),
     .axist_intfidle      (),
     .sri_rdresp_kill     ('0),
     .axist_off_noret     (cpm_axist_off_noret),
     .axist_semioff_noret (cpm_axist_semioff_noret)
    );

  assign sc_tvalid_qual = sc_skid_tvalid & sc_pkt_pass;

  assign sc_taccept    = sc_skid_pop;
  assign sc_tdone      = sc_taccept  & sc_skid_payld.tlast; 

  assign sri_rd     = ( cs_payld_i.tid.pkt_id == CB_SYSREG_R );
  assign sri_wr     = ( cs_payld_i.tid.pkt_id == CB_SYSREG_W );
  assign sri_en     = cs_tvalid_i & (sri_rd | sri_wr);

  assign sri_req_en = sri_en | sri_req_q.srreq;

  for( genvar core=0; core<NUM_CMPXCORES; core++ ) begin:g_sri_transfer
    logic core_select;
    assign core_select = (sri_en) ? ((core[CPU_PEID_W-1:0] == cs_payld_i.tid.peid[CPU_PEID_W-1:0]) ? 1'b1 : 1'b0):
                                    ((core[CPU_PEID_W-1:0] == sri_req_peid_q[CPU_PEID_W-1:0])      ? 1'b1 : 1'b0);
    assign sri_cs_transfer_rst_slice[core] = (sysreset_core_logical[core] & core_select);
   end

  assign sri_cs_transfer_rst = |sri_cs_transfer_rst_slice;

  assign sri_cs_1hot_transfer_in[SRI_CS_MAX_TRANSF-1:0] = ((sri_rd & cs_tvalid_i) | (sri_cs_transfer_rst)) ? {{(SRI_CS_MAX_TRANSF-1){1'b0}}, 1'b1} :
                                                          ((sri_wr & cs_tvalid_i) ? {sri_cs_1hot_transfer_q[SRI_CS_MAX_TRANSF-2:0], sri_cs_1hot_transfer_q[SRI_CS_MAX_TRANSF-1]} :
                                                                                     sri_cs_1hot_transfer_q[SRI_CS_MAX_TRANSF-1:0]);
  assign sri_addr_vld = sri_en & sri_cs_1hot_transfer_q[SRI_CS_ADDR_TRANSF] & ~sri_cs_transfer_rst;

  assign sri_data_vld[SRI_CS_WR_TRANSF-1:0] = {SRI_CS_WR_TRANSF{sri_wr & cs_tvalid_i}} & sri_cs_1hot_transfer_q[SRI_CS_MAX_TRANSF-1:SRI_CS_ADDR_TRANSF+1];

  always_ff @(posedge clk or negedge reset_n) begin
    if(~reset_n)
      sri_cs_1hot_transfer_q[SRI_CS_MAX_TRANSF-1:0] <= {{(SRI_CS_MAX_TRANSF-1){1'b0}}, 1'b1};
    else if(sri_req_en)
      sri_cs_1hot_transfer_q[SRI_CS_MAX_TRANSF-1:0] <= sri_cs_1hot_transfer_in[SRI_CS_MAX_TRANSF-1:0];
  end

  always_ff @(posedge clk or negedge reset_n) begin
    if(~reset_n) begin
      sri_req_q.srreq  <= 1'b0;
      sri_req_q.srdest <= 1'b0;
    end
    else if(sri_req_en) begin
      sri_req_q.srreq  <= sri_en & cs_payld_i.tlast;
      sri_req_q.srdest <= 1'b0; 
    end
  end

  always_ff @(posedge clk) begin
    if(sri_req_en)
      sri_req_q.sraddr[SRIADDR_W-1:0] <= sri_addr_vld ? cs_payld_i.tdata[SRIADDR_W-1:0] : sri_req_q.sraddr[SRIADDR_W-1:0];
  end

  always_ff @(posedge clk) begin
    if(sri_req_en) begin
      sri_req_q.srwrite              <= sri_wr & cs_tvalid_i;
      sri_req_peid_q[CPU_PEID_W-1:0] <= {CPU_PEID_W{sri_en}} & cs_payld_i.tid.peid[CPU_PEID_W-1:0];
    end
  end

  for( genvar i=0; i<SRI_CS_WR_TRANSF; i++ ) begin:g_sri_srwdata
    always_ff @(posedge clk) begin
      if(sri_req_en)
        sri_req_q.srwdata[i][TDATA_W-1:0] <= sri_data_vld[i] ? cs_payld_i.tdata[TDATA_W-1:0] : sri_req_q.srwdata[i][TDATA_W-1:0];
    end
  end


  for( genvar i=0; i<NUM_CMPXCORES; i++ ) begin:g_sri_out
    assign axis_tm_srireq_o[i] = ( i[CPU_PEID_W-1:0] == sri_req_peid_q[CPU_PEID_W-1:0] ) ? sri_req_q : {$bits(sri_req_q){1'b0}};
  end

  always_comb begin:g_dec1hot
    for( integer i=0; i<2**CPU_PEID_W; i++ )
      sri_req_peid_1hot[i] = ( sri_req_peid_q[CPU_PEID_W-1:0] == i[CPU_PEID_W-1:0] );
  end

  always_comb begin:g_tm_resp_muxor
    sri_resp_mux_o = {$bits(xpt_sri_resp_t){1'b0}};
    for( integer i=0; i<NUM_CMPXCORES; i++ )
      sri_resp_mux_o = sri_resp_mux_o | ( {$bits(xpt_sri_resp_t){sri_req_peid_1hot[i]}} & tm_axis_sriresp_i[i] );
  end

  for( genvar resp=0; resp<NUM_CMPXCORES; resp++ ) begin:g_sri_resp
    assign sri_ack_en[resp] = ( sri_req_q.srreq & sri_req_peid_1hot[resp] ) | sri_resp_q[resp].srack;

    assign sri_ack_transfer_done[resp] = sri_arb_taccept[resp] &
                                        ( sri_resp_wr_q[resp] ? sri_sc_1hot_transfer_q[resp][SRI_SC_WR_TRANSF] : sri_sc_1hot_transfer_q[resp][SRI_SC_RD_TRANSF] );

    assign sri_sc_1hot_transfer_in[resp][SRI_SC_MAX_TRANSF-1:0] = sri_resp_wr_q[resp] ? {{(SRI_SC_MAX_TRANSF-1){1'b0}}, 1'b1} :
                                                                                        {sri_sc_1hot_transfer_q[resp][SRI_SC_MAX_TRANSF-2:0], sri_sc_1hot_transfer_q[resp][SRI_SC_MAX_TRANSF-1]};

    always_ff @(posedge clk or negedge reset_n)
      if(~reset_n)
        sri_resp_wr_q[resp] <= 1'b0;
      else if(sri_ack_en[resp])
        sri_resp_wr_q[resp] <= (sri_req_q.srreq & sri_req_peid_1hot[resp]) ? sri_req_q.srwrite : sri_resp_wr_q[resp];

    always_ff @(posedge clk or negedge reset_n)
      if(~reset_n)
        sri_resp_q[resp].srack <= 1'b0;
      else if(sri_ack_en[resp])
        sri_resp_q[resp].srack <= ~sri_ack_transfer_done[resp]; 

    always_ff @(posedge clk) begin
      if(sri_ack_en[resp])
        sri_resp_q[resp].srrdata <= (sri_req_q.srreq & sri_req_peid_1hot[resp]) ? sri_resp_mux_o.srrdata :
                                                                                  sri_resp_q[resp].srrdata;
    end

    always_ff @(posedge clk or negedge reset_n) begin
      if(~reset_n)
        sri_sc_1hot_transfer_q[resp][SRI_SC_MAX_TRANSF-1:0] <= {{(SRI_SC_MAX_TRANSF-1){1'b0}}, 1'b1};
      else if(sri_ack_en[resp])
        sri_sc_1hot_transfer_q[resp][SRI_SC_MAX_TRANSF-1:0] <= (sri_arb_taccept[resp]) ? sri_sc_1hot_transfer_in[resp][SRI_SC_MAX_TRANSF-1:0] :
                                                                                         sri_sc_1hot_transfer_q[resp][SRI_SC_MAX_TRANSF-1:0];
    end

    assign sri_arb_tvalid_raw[resp] = sri_resp_q[resp].srack;

    assign sri_arb_tvalid    [resp] = sri_arb_tvalid_raw[resp] & ~sri_resp_drop_inprog[resp] & ~sri_resp_drop_new[resp];

    assign sri_arb_taccept   [resp] = (sri_arb_tvalid_raw[resp] & (sri_resp_drop_inprog[resp] | sri_resp_drop_new[resp])) | 
                                      (sri_arb_tvalid[resp]     & arb_sri_tready[resp]);                                    

    assign sri_resp_drop_new[resp]  = sri_arb_tvalid_raw[resp] & ~sri_resp_pass_inprog[resp] &  sysreset_core_logical[resp];
    assign sri_resp_pass_new[resp]  = sri_arb_tvalid[resp]     & ~sri_resp_drop_inprog[resp] & ~sysreset_core_logical[resp];

    assign sri_resp_drop_inprog_nxt[resp] = (sri_arb_tvalid_raw[resp] & sri_arb_payld[resp].tlast) ? 1'b0 :
                                            sri_resp_drop_inprog[resp]                             ? 1'b1 :
                                                                                                     sri_resp_drop_new[resp];

    assign sri_resp_pass_inprog_nxt[resp] = (sri_arb_tvalid[resp] & arb_sri_tready[resp] & sri_arb_payld[resp].tlast) ? 1'b0 :
                                            sri_resp_pass_inprog[resp]                                                ? 1'b1 :
                                                                                                                        sri_resp_pass_new[resp];

    always_ff @(posedge clk or negedge reset_n) begin
      if(~reset_n) begin
        sri_resp_drop_inprog[resp] <= 1'b0;
        sri_resp_pass_inprog[resp] <= 1'b0;
      end
      else begin
        sri_resp_drop_inprog[resp] <= sri_resp_drop_inprog_nxt[resp];
        sri_resp_pass_inprog[resp] <= sri_resp_pass_inprog_nxt[resp];
      end
    end

    assign sri_arb_payld[resp].tid.pkt_id               = sri_resp_wr_q[resp] ? CB_SYSREG_W : CB_SYSREG_R;
    assign sri_arb_payld[resp].tid.peid[XPT_PEID_W-1:0] = {{XPT_PEID_W-CPU_PEID_W{1'b0}}, resp[CPU_PEID_W-1:0] };
    assign sri_arb_payld[resp].tlast                    = sri_ack_transfer_done[resp];
    assign sri_arb_payld[resp].tuser[TUSER_W-1:0]       = {{TUSER_W-2{1'b0}}, 2'b10};

    always_comb begin:g_sri_sc_muxor
      sri_mux_payld[resp].tdata[TDATA_W-1:0] = {TDATA_W{1'b0}};
      for( integer i=0; i<SRI_SC_MAX_TRANSF; i++ )
        sri_mux_payld[resp].tdata[TDATA_W-1:0] = sri_mux_payld[resp].tdata[TDATA_W-1:0] | ( {TDATA_W{sri_sc_1hot_transfer_q[resp][i]}} & sri_resp_q[resp].srrdata[i] );
    end

    assign sri_arb_payld[resp].tdata[TDATA_W-1:0] = sri_resp_wr_q[resp] ? {TDATA_W{1'b0}} : sri_mux_payld[resp].tdata[TDATA_W-1:0];
  end 

  assign sc_irq_en = sc_tvalid_qual & sc_taccept & ( sc_skid_payld.tid.pkt_id == IRQ );

  assign sc_irq_peid[CPU_PEID_W-1:0] = sc_skid_payld.tid.peid[CPU_PEID_W-1:0];
  always_comb begin:g_scirq_dec1hot
    for( integer i=0; i<2**CPU_PEID_W; i++ )
      sc_irq_peid_1hot[i] = ( sc_irq_peid[CPU_PEID_W-1:0] == i[CPU_PEID_W-1:0] );
  end

  for( genvar pe=0; pe < NUM_CMPXPES; pe++ ) begin:g_sc_iq

    assign sc_irq_in[pe] = sc_irq_peid_1hot[pe] ? sc_skid_payld.tdata[IRQSC_W-1:0] : sc_irq_q[pe];
    always_ff @(posedge clk or negedge reset_n) begin
      if(~reset_n)
        sc_irq_q[pe] <= {IRQSC_W{1'b1}};
      else if(sc_irq_en)
        sc_irq_q[pe] <= sc_irq_in[pe];
    end

    assign axis_fiq_o [pe] = ~sc_irq_q[pe].nfiq;
    assign axis_irq_o [pe] = ~sc_irq_q[pe].nirq;
    assign axis_vfiq_o[pe] = ~sc_irq_q[pe].nvfiq;
    assign axis_virq_o[pe] = ~sc_irq_q[pe].nvirq;
  end


  for( genvar pe=0; pe < NUM_CMPXPES; pe++ ) begin:g_tm_iq
    assign tm_irq_in[pe] = { tm_ncntpnsirq_i[pe], tm_ncntpsirq_i [pe], tm_ncntvirq_i[pe],
                             tm_ncnthvsirq_i[pe], tm_ncnthpsirq_i[pe],
                             tm_ncnthvirq_i [pe], tm_ncnthpirq_i [pe] };
    always_ff @(posedge clk or negedge reset_n) begin
      if(~reset_n)
        tm_irq_q[pe] <= {IRQTM_W{1'b1}};
      else if(tm_irq_en[pe])
        tm_irq_q[pe] <= tm_irq_in[pe];
    end

    assign tm_irq_create[pe] = tm_irq_in[pe] ^ tm_irq_q[pe];
    assign tm_irq_en    [pe] = ~irq_arb_tvalid_q[pe] | arb_irq_tready[pe];
    assign tm_irq_pyl_en[pe] = (|tm_irq_create[pe]) & tm_irq_en[pe];

    always_ff @(posedge clk or negedge reset_n) begin
      if(~reset_n)
        irq_arb_tvalid_q[pe] <= 1'b0;
      else if(tm_irq_en[pe])
        irq_arb_tvalid_q[pe] <= |tm_irq_create[pe];
    end

    always_ff @(posedge clk or negedge reset_n) begin
      if(~reset_n)
        irq_arb_tdata_q[pe] <= {IRQTM_W{1'b0}};
      else if(tm_irq_pyl_en[pe])
        irq_arb_tdata_q[pe] <=  tm_irq_in[pe];
    end

    assign irq_arb_tvalid[pe]                          = irq_arb_tvalid_q[pe];
    assign irq_arb_payld [pe].tdata[TDATA_W-1:0]       = {{TDATA_W-IRQTM_W{1'b0}}, irq_arb_tdata_q[pe] };
    assign irq_arb_payld [pe].tid.pkt_id               = IRQ;
    assign irq_arb_payld [pe].tid.peid[XPT_PEID_W-1:0] = {{XPT_PEID_W-CPU_PEID_W{1'b0}}, pe[CPU_PEID_W-1:0] };
    assign irq_arb_payld [pe].tlast                    = 1'b1;
    assign irq_arb_payld [pe].tuser[TUSER_W-1:0]       = {{TUSER_W-1{1'b0}}, 1'b1};
  end 


  assign cs_arb_tvalid = cs_tvalid_i & ~sri_en;
  assign cs_arb_payld  = cs_payld_i;
  assign cs_tready_o = sri_en ? 1'b1 : arb_cs_tready;

  perseus_cb_axistream_arb #(
    .PKT_INTERLEAVE( 0 ),
    .NUM_ARB       ( 2+NUM_CMPXPES )
  ) u_axi_arb_cs (
    .clk      ( clk         ),
    .reset_n  ( reset_n     ),

    .valid_i  ( {slverr_buf_val,    irq_arb_tvalid[NUM_CMPXPES-1:0], cs_arb_tvalid} ),
    .payload_i( {slverr_payld,      irq_arb_payld [NUM_CMPXPES-1:0], cs_arb_payld } ),
    .ready_o  ( {slverr_buf_tready, arb_irq_tready[NUM_CMPXPES-1:0], arb_cs_tready} ),

    .ready_i  ( cs_tready_i ),
    .valid_o  ( cs_tvalid_o ),
    .payload_o( cs_payld_o  )
  );


  perseus_cb_axistream_arb #(
    .PKT_INTERLEAVE( 0 ),
    .NUM_ARB       ( 1+NUM_CMPXCORES )
  ) u_axi_arb_sc (
    .clk      ( clk         ),
    .reset_n  ( reset_n     ),

    .valid_i  ( {sri_arb_tvalid[NUM_CMPXCORES-1:0], sc_tvalid_qual} ),
    .payload_i( {sri_arb_payld [NUM_CMPXCORES-1:0], sc_skid_payld    } ),
    .ready_o  ( {arb_sri_tready[NUM_CMPXCORES-1:0], sc_tready_arb } ),

    .ready_i  ( sc_tready_i ),
    .valid_o  ( sc_tvalid_o ),
    .payload_o( sc_payld_o  )
  );


endmodule
