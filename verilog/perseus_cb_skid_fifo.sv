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


module perseus_cb_skid_fifo
  `PERSEUS_CB_SKID_FIFO_PARAM_DECL
  (
    input wire logic clk,
    input wire logic reset_n,

    input wire logic [FIFO_WIDTH-1:0]  data_in,
    output     logic [FIFO_WIDTH-1:0]  data_out,
    output     logic                   valid_out, 

    input wire logic                   push,      
    input wire logic                   pop,       
    input wire logic                   spec_push, 

    output     logic                   fifo_empty,
    output     logic                   fifo_full
);

  localparam FIFO_PTR_WIDTH = (FIFO_DEPTH == 1) ? 1 : $clog2(FIFO_DEPTH);

  logic                      rd_wrap_ns;
  logic                      rd_wrap_q;
  logic [FIFO_DEPTH-1:0]     valid_wr_en;
  logic [FIFO_DEPTH-1:0]     wr_en;
  logic                      wr_wrap_ns;
  logic                      wr_wrap_q;

  logic                      skid_buf_valid_en;
  logic                      skid_buf_valid_ns;
  logic [FIFO_WIDTH-1:0]     skid_fifo_data_q[FIFO_DEPTH-1:0];

  logic [FIFO_PTR_WIDTH-1:0] rd_ptr_q;
  logic [FIFO_PTR_WIDTH-1:0] wr_ptr_q;
  logic [FIFO_PTR_WIDTH-1:0] rd_ptr_ns;
  logic [FIFO_PTR_WIDTH-1:0] wr_ptr_ns;

  generate if (FIFO_DEPTH == 1)
    begin : g_single_entry

      always_ff @(posedge clk)
        if (spec_push)
          data_out[(FIFO_WIDTH-1):0] <= data_in[(FIFO_WIDTH-1):0];

      assign skid_buf_valid_en = push | pop;
      assign skid_buf_valid_ns = push;



      always_ff @(posedge clk or negedge reset_n)
        if (~reset_n)
          valid_out <= 1'b0;
        else if (skid_buf_valid_en)
          valid_out <= skid_buf_valid_ns;

      assign fifo_empty  = ~valid_out;
      assign fifo_full   = ~fifo_empty;

    end else begin : g_multi_entry

      assign wr_ptr_ns[FIFO_PTR_WIDTH-1:0] = (wr_ptr_q[FIFO_PTR_WIDTH-1:0] == (FIFO_DEPTH-1)) ?
                                             {FIFO_PTR_WIDTH{1'b0}}                           :
                                             (wr_ptr_q[FIFO_PTR_WIDTH-1:0] + {{(FIFO_PTR_WIDTH-1){1'b0}},1'b1});

      assign wr_wrap_ns =  (wr_ptr_q[FIFO_PTR_WIDTH-1:0] == (FIFO_DEPTH-1)) ^ wr_wrap_q;

      always_ff @(posedge clk or negedge reset_n)
        if (~reset_n)
          wr_ptr_q[(FIFO_PTR_WIDTH-1):0] <= {(((FIFO_PTR_WIDTH-1))-(0)+1){1'b0}};
        else if (push)
          wr_ptr_q[(FIFO_PTR_WIDTH-1):0] <= wr_ptr_ns[(FIFO_PTR_WIDTH-1):0];

      always_ff @(posedge clk or negedge reset_n)
        if (~reset_n)
          wr_wrap_q <= 1'b0;
        else if (push)
          wr_wrap_q <= wr_wrap_ns;

      assign rd_ptr_ns[FIFO_PTR_WIDTH-1:0] = (rd_ptr_q[FIFO_PTR_WIDTH-1:0] == (FIFO_DEPTH-1)) ?
                                             {FIFO_PTR_WIDTH{1'b0}}                           :
                                             (rd_ptr_q[FIFO_PTR_WIDTH-1:0] + {{(FIFO_PTR_WIDTH-1){1'b0}},1'b1});

      assign rd_wrap_ns =  (rd_ptr_q[FIFO_PTR_WIDTH-1:0] == (FIFO_DEPTH-1)) ^ rd_wrap_q;

      always_ff @(posedge clk or negedge reset_n)
        if (~reset_n)
          rd_ptr_q[(FIFO_PTR_WIDTH-1):0] <= {(((FIFO_PTR_WIDTH-1))-(0)+1){1'b0}};
        else if (pop)
          rd_ptr_q[(FIFO_PTR_WIDTH-1):0] <= rd_ptr_ns[(FIFO_PTR_WIDTH-1):0];

      always_ff @(posedge clk or negedge reset_n)
        if (~reset_n)
          rd_wrap_q <= 1'b0;
        else if (pop)
          rd_wrap_q <= rd_wrap_ns;

      for (genvar i=0; i < FIFO_DEPTH; i=i+1) begin:g_fifo_write
        assign wr_en[i] = (wr_ptr_q[FIFO_PTR_WIDTH-1:0] == i) & spec_push;

        always_ff @(posedge clk)
          if (wr_en[i])
            skid_fifo_data_q[i][(FIFO_WIDTH-1):0] <= data_in[(FIFO_WIDTH-1):0];
      end

      always_comb begin
        data_out [FIFO_WIDTH-1:0] = {FIFO_WIDTH{1'b0}};
        for (integer j=0; j < FIFO_DEPTH; j=j+1) begin:g_fifo_read
          if (rd_ptr_q == j) 
            data_out [FIFO_WIDTH-1:0] = skid_fifo_data_q [j][FIFO_WIDTH-1:0];
        end
      end 

      assign valid_out = 1'b0;

      assign fifo_empty =   (rd_ptr_q[FIFO_PTR_WIDTH-1:0] == wr_ptr_q[FIFO_PTR_WIDTH-1:0]) & ~(rd_wrap_q ^ wr_wrap_q);
      assign fifo_full  =   (rd_ptr_q[FIFO_PTR_WIDTH-1:0] == wr_ptr_q[FIFO_PTR_WIDTH-1:0]) &  (rd_wrap_q ^ wr_wrap_q);

    end 
  endgenerate



endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
