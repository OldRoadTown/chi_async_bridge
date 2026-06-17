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


module perseus_cb_reset_cntr
#(
  parameter CMPXABLE            = 0,
  parameter SYNC_LEVELS        = 2,
  parameter RESET_CNTR_WIDTH   = 5
)
(
  input wire logic                     clk,
  input wire logic                     nreset_async,
  input wire logic                     nreset_core_i,
  input wire logic                     dftrstdisable,
  input wire logic                     blank_ready_i,
  input wire logic                     chi_inactive_i,

  output     logic                     nreset_sync,
  output     logic                     nreset_core_o,
  output     logic                     reset_sync_done_rs,
  output     logic                     clk_off,
  output     logic                     blankreq,
  output     logic                     ncntr_reset
);


  logic                                   clk_off_ns;
  logic                                   init_cycle;
  logic                                   ncntr_reset_sync;
  logic                                   nreset_sync_ns;
  logic [(RESET_CNTR_WIDTH-1):0]          reset_cntr;
  logic                                   reset_cntr_en;
  logic                                   reset_cntr_nonzero;
  logic [(RESET_CNTR_WIDTH-1):0]          reset_cntr_ns;
  logic                                   reset_sync_done;
  logic                                   reset_sync_done_ns;
  logic [1:0]                             blankreq_q;
  logic [1:0]                             blankreq_ns;


  if( CMPXABLE == 1 ) begin:g_shared
    assign ncntr_reset_sync = 1'b0;
    assign nreset_core_o = 1'b0;

    perseus_cdc_or2 u_cdc_ncntr_reset
      (.din0_i (nreset_core_i),
       .din1_i (dftrstdisable),
       .dout_o (ncntr_reset));
  end else begin:g_core
    perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_ncntr_reset_sync
      (
        .clk     (clk),
        .reset_n (nreset_async),
        .din_i   (1'b1),
        .dout_o  (ncntr_reset_sync)
      );

    perseus_cdc_or2 u_cdc_ncntr_reset
      (.din0_i (ncntr_reset_sync),
       .din1_i (dftrstdisable),
       .dout_o (ncntr_reset));

    assign nreset_core_o = ncntr_reset_sync;
  end

  assign reset_cntr_nonzero =  (|reset_cntr[RESET_CNTR_WIDTH-1:0]);

  assign reset_cntr_en = (reset_cntr_nonzero | ~reset_sync_done_rs) &
                         blank_ready_i &
                         (chi_inactive_i | ~blankreq);

  assign reset_cntr_ns[RESET_CNTR_WIDTH-1:0] = reset_cntr_nonzero                                                    ?
                                              (reset_cntr[RESET_CNTR_WIDTH-1:0] - {{RESET_CNTR_WIDTH-1{1'b0}},1'b1}) :
                                              {RESET_CNTR_WIDTH{1'b0}};

  always_ff @(posedge clk or negedge ncntr_reset)
    if (~ncntr_reset)
      reset_cntr[(RESET_CNTR_WIDTH-1):0] <= {(((RESET_CNTR_WIDTH-1))-(0)+1){1'b1}};
    else if (reset_cntr_en)
      reset_cntr[(RESET_CNTR_WIDTH-1):0] <= reset_cntr_ns[(RESET_CNTR_WIDTH-1):0];

  always_ff @(posedge clk or negedge ncntr_reset)
    if (~ncntr_reset) begin
      blankreq_q <= 2'b0;
    end else if (reset_cntr_en) begin
      blankreq_q <= blankreq_ns;
    end

    assign blankreq_ns = (|reset_cntr_ns[(RESET_CNTR_WIDTH-1):0]) ? 2'b11 : (blankreq_q - 2'b01);
    assign blankreq = |blankreq_q;

  assign nreset_sync_ns = (reset_cntr[RESET_CNTR_WIDTH-1:RESET_CNTR_WIDTH-2] == 2'b00);

  always_ff @(posedge clk or negedge ncntr_reset)
    if (~ncntr_reset)
      nreset_sync <= 1'b0;
    else if (reset_cntr_en)
      nreset_sync <= nreset_sync_ns;


  assign clk_off_ns = ~reset_cntr_ns[RESET_CNTR_WIDTH-1] & (|reset_cntr_ns[RESET_CNTR_WIDTH-2:0]);

  always_ff @(posedge clk or negedge ncntr_reset)
    if (~ncntr_reset)
      clk_off <= 1'b0;
    else if (reset_cntr_en)
      clk_off <= clk_off_ns;

  assign reset_sync_done_ns =  ~(|reset_cntr[RESET_CNTR_WIDTH-1:0]);

  always_ff @(posedge clk or negedge ncntr_reset)
    if (~ncntr_reset)
      reset_sync_done <= 1'b0;
    else if (reset_cntr_en)
      reset_sync_done <= reset_sync_done_ns;


  always_ff @(posedge clk or negedge ncntr_reset)
    if (~ncntr_reset)
      reset_sync_done_rs <= 1'b0;
    else if (reset_cntr_en)
      reset_sync_done_rs <= reset_sync_done;

  always_ff @(posedge clk or negedge ncntr_reset)
    if (~ncntr_reset)
      init_cycle <= {1{1'b1}};
    else if (reset_cntr_en)
      init_cycle <= 1'b0;



endmodule 
