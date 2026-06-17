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

`include "perseus_cb_params.sv"

module perseus_cb_sync_chi
  import perseus_cb_pkg::*;
  import perseus_cb_chi_pkg::*;
  `PERSEUS_CB_SYNC_CHI_PARAM_DECL
  (
    input  wire logic clk,
    input  wire logic inreset_n,
    input  wire logic outreset_n,
    input  wire logic dftcgen,
    input  wire logic force_rcg_enable,

    output      logic             lcrdvout,
    output      logic             speclcrdvout,
    input  wire logic             flitpendin,
    input  wire logic             flitvin,
    input  wire logic [WIDTH-1:0] flitin,
    input  wire logic             linkflitin,

    input  wire logic             lcrdvin,
    output      logic             flitpendout,
    output      logic             flitvout,
    output      logic [WIDTH-1:0] flitout,
    output      logic             linkflitout,

    input  wire logic linkactive_run,
    input  wire logic linkactive_deactivate,
    output      logic any_link_credits,
    output      logic empty,
    output      logic qactive,

    input  wire logic tx_drain_request,
    output      logic tx_disc_drained
);

  localparam MAX_INPUT_CREDITS = (SYS_CHI == 1) ? 2 : 1;

  logic                 clk_g;
  logic                 flitout_en;
  logic [(WIDTH-1):0]   flitout_in;
  logic [(WIDTH-1):0]   flitout_q;
  logic                 flitpendin_q;
  logic                 flitpendout_en;
  logic                 flitpendout_in;
  logic                 flitpendout_q;
  logic                 flitvin_qual;
  logic                 flitvout_en;
  logic                 flitvout_in;
  logic                 flitvout_q;
  logic [1:0]           input_credit_count_ns;
  logic [1:0]           input_credit_count_ns_v0;
  logic [1:0]           input_credit_count_ns_v1;
  logic [1:0]           input_credit_count_q;
  logic                 lcrdvin_q;
  logic                 lcrdvout_ns;
  logic                 lcrdvout_ns_v0;
  logic                 lcrdvout_ns_v1;
  logic                 lcrdvout_q;
  logic                 linkflit_ctl;
  logic                 linkflitout_in;
  logic                 linkflitout_q;
  logic                 linkflitvin_qual;
  logic                 max_credits_supplied;
  logic                 output_busy;
  logic                 output_busy_early;
  logic                 output_credit_avail;
  logic                 output_credit_count_en;
  logic [3:0]           output_credit_count_in;
  logic [3:0]           output_credit_count_q;
  logic [(WIDTH-1):0]   payload;
  logic                 rcg_en;
  logic                 skid_count_fifo_bypass;
  logic [1:0]           skid_count_ns;
  logic [1:0]           skid_count_ns_v0;
  logic [1:0]           skid_count_ns_v1;
  logic [1:0]           skid_count_q;
  logic [(WIDTH-1):0]   skid_data_q;
  logic                 skid_fifo_empty;
  logic                 skid_fifo_pop;
  logic                 skid_fifo_push;
  logic                 skid_fifo_push_raw;
  logic                 valid;

  PAYLD_T   tmp_flitin;

  assign tmp_flitin   = PAYLD_T'(flitin);
  assign linkflit_ctl = (SYS_CHI == 1) ? linkflitin : 1'b0;

  assign linkflitvin_qual  = flitvin & linkflit_ctl;

  assign flitvin_qual = flitvin & ~linkflit_ctl;

  assign skid_fifo_push_raw = ~linkflit_ctl & (output_busy | ~skid_fifo_empty);
  assign skid_fifo_push = flitvin & skid_fifo_push_raw;
  assign skid_fifo_pop  = ~output_busy & ~skid_fifo_empty;

  perseus_cb_skid_fifo #(
    .FIFO_WIDTH (WIDTH),
    .FIFO_DEPTH (SKID_DEPTH)
  ) u_skid_fifo (
    .clk          ( clk_g   ) ,
    .reset_n      ( inreset_n ) ,

    .data_in      ( flitin[WIDTH-1:0]      ) ,
    .data_out     ( skid_data_q[WIDTH-1:0] ) ,
    .valid_out    (            ) ,

    .push         ( skid_fifo_push         ) ,
    .pop          ( skid_fifo_pop          ) ,
    .spec_push    ( skid_fifo_push         ) ,

    .fifo_empty   ( skid_fifo_empty        ) ,
    .fifo_full    (            )
  );

  logic [$clog2(SKID_DEPTH):0] drain_pop_count;
  logic [$clog2(SKID_DEPTH):0] drain_pop_count_nxt;
  logic tx_disc_drained_nxt;

  always_ff @(posedge clk_g or negedge inreset_n)
    if(~inreset_n) begin
      tx_disc_drained <= 1'b0;
      drain_pop_count <= '0;
    end else begin
      tx_disc_drained <= tx_disc_drained_nxt;
      drain_pop_count <= drain_pop_count_nxt;
    end

  assign tx_disc_drained_nxt = (tx_disc_drained | skid_fifo_empty | (drain_pop_count == SKID_DEPTH)) & tx_drain_request;
  assign drain_pop_count_nxt = tx_drain_request ? drain_pop_count + skid_fifo_pop : skid_count_ns;

  assign valid = flitvin_qual | ~skid_fifo_empty;

  assign payload[WIDTH-1:0] = ~skid_fifo_empty ? skid_data_q[WIDTH-1:0] : flitin[WIDTH-1:0];



  assign skid_count_ns_v0[1:0] = skid_count_q[1:0] + {1'b0,skid_fifo_pop} - {1'b0,lcrdvout_ns_v0};

  assign skid_count_fifo_bypass = ~skid_fifo_push_raw;

  assign skid_count_ns_v1[1:0] = skid_count_q[1:0] + {1'b0,skid_fifo_pop} + {1'b0,skid_count_fifo_bypass} - {1'b0,lcrdvout_ns_v1};

  assign skid_count_ns[1:0] = flitvin ? skid_count_ns_v1[1:0] : skid_count_ns_v0[1:0];

  always_ff @(posedge clk_g or negedge inreset_n)
    if (~inreset_n)
      skid_count_q[1:0] <= SKID_DEPTH;
    else
      skid_count_q[1:0] <= skid_count_ns[1:0];

  assign input_credit_count_ns_v0[1:0] = input_credit_count_q[1:0] + {1'b0,lcrdvout_ns_v0};
  assign input_credit_count_ns_v1[1:0] = input_credit_count_q[1:0] + {1'b0,lcrdvout_ns_v1} - {2'b01};
  assign input_credit_count_ns[1:0]    = flitvin ? input_credit_count_ns_v1[1:0] : input_credit_count_ns_v0[1:0];

  always_ff @(posedge clk_g or negedge inreset_n)
    if (~inreset_n)
      input_credit_count_q[1:0] <= 2'b00;
    else
      input_credit_count_q[1:0] <= input_credit_count_ns[1:0];

  assign any_link_credits = (|input_credit_count_q[1:0]);

  always_ff @(posedge clk or negedge inreset_n)
    if (~inreset_n)
      flitpendin_q <= 1'b0;
    else
      flitpendin_q <= flitpendin;

  assign output_busy_early = ~(|output_credit_count_in[3:0]) | linkactive_deactivate;



  assign lcrdvout_ns_v1 = ((skid_count_q[1:0] != 2'b00) |  ~output_busy_early  | linkflit_ctl) & linkactive_run;

  assign max_credits_supplied = (input_credit_count_q[1:0] >= MAX_INPUT_CREDITS[1:0]);

  generate if (SYS_CHI == 1) begin: g_sys
    assign lcrdvout_ns_v0 = ((skid_count_q[1:0] != 2'b00) | (~output_busy_early & ~skid_fifo_empty)) & linkactive_run & ~max_credits_supplied;
    assign lcrdvout_ns    = flitvin ? lcrdvout_ns_v1 : lcrdvout_ns_v0;

    always_ff @(posedge clk_g or negedge inreset_n)
      if (~inreset_n)
        lcrdvout_q <= 1'b0;
      else
        lcrdvout_q <= lcrdvout_ns;

    assign lcrdvout = (SKID_DEPTH > 1) ?  lcrdvout_q : lcrdvout_ns;


  end else begin: g_cpu
    assign lcrdvout_ns_v0 = ((skid_count_q[1:0] != 2'b00) | (~output_busy_early & ~skid_fifo_empty)) & linkactive_run & ~max_credits_supplied;
    assign lcrdvout_ns    = flitvin ? lcrdvout_ns_v1 : lcrdvout_ns_v0;
    assign lcrdvout       = lcrdvout_ns;

    assign lcrdvout_q = 1'b0;
  end
  endgenerate

  assign speclcrdvout = 1'b0;

  always_ff @(posedge clk or negedge outreset_n)
    if (~outreset_n)
      flitpendout_q <= 1'b0;
    else if (flitpendout_en)
      flitpendout_q <= flitpendout_in;

  assign flitpendout_en = flitpendout_in | flitpendout_q;
  assign flitpendout_in = flitpendin | valid | (linkactive_deactivate & (output_credit_count_in[3:0] != 4'b0000));

  always_ff @(posedge clk_g or negedge outreset_n)
    if (~outreset_n)
      flitvout_q <= 1'b0;
    else if (flitvout_en)
      flitvout_q <= flitvout_in;

  assign flitvout_en = flitvout_in | flitvout_q;
  assign flitvout_in = flitpendout_q & ( (valid & ~output_busy) |                                                
                                         (linkactive_deactivate & (output_credit_count_in[3:0] != 4'b0000)) );   

  always_ff @(posedge clk_g)
    if (flitout_en)
      flitout_q[(WIDTH-1):0] <= flitout_in[(WIDTH-1):0];

  assign flitout_en = flitpendout_q & ( (valid & ~output_busy) |
                                        (linkactive_deactivate & (output_credit_count_in[3:0] != 4'b0000)) );

  assign flitout_in[WIDTH-1:0] = linkactive_deactivate ? {WIDTH{1'b0}} : payload[WIDTH-1:0];

  always_ff @(posedge clk_g)
    if (flitout_en)
      linkflitout_q <= linkflitout_in;

  assign linkflitout_in = flitpendout_q & linkactive_deactivate & (output_credit_count_in[3:0] != 4'b0000);

  assign flitpendout        = flitpendout_q;
  assign flitvout           = flitvout_q;
  assign flitout[WIDTH-1:0] = flitout_q[WIDTH-1:0];
  assign linkflitout        = linkflitout_q;

  always_ff @(posedge clk or negedge outreset_n)
    if (~outreset_n)
      lcrdvin_q <= 1'b0;
    else
      lcrdvin_q <= lcrdvin;

  always_ff @(posedge clk_g or negedge outreset_n)
    if (~outreset_n)
      output_credit_count_q[3:0] <= 4'b0000;
    else if (output_credit_count_en)
      output_credit_count_q[3:0] <= output_credit_count_in[3:0];

  assign output_credit_count_en      = lcrdvin_q | flitvout_q;
  assign output_credit_count_in[3:0] = output_credit_count_q[3:0] + {3'b000, lcrdvin_q} - {3'b000, flitvout_q};
  assign output_credit_avail         = | {lcrdvin, output_credit_count_in[3:0]};

  assign output_busy = ~output_credit_avail | linkactive_deactivate;

  assign qactive = flitvin_qual | ~skid_fifo_empty | (flitvout_q & ~linkflitout_q);

  assign empty =   ~qactive;

  assign rcg_en = (flitpendout_q         | 
                  ~skid_fifo_empty      | 
                  flitvout_q            | 
                  lcrdvin_q             | 
                  linkactive_deactivate | 
                  ~max_credits_supplied | 
                  lcrdvout_q            | 
                  (tx_drain_request ^ tx_disc_drained) | 
                  force_rcg_enable);

  perseus_cell_clkgate u_rcg (.clk       (clk),
                              .enable_i  (rcg_en),
                              .dftcgen   (dftcgen),
                              .clk_gated (clk_g));


endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
