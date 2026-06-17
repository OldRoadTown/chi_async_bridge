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

module perseus_cb_counter_decompress
#(
  parameter INP_W  = 4,
  parameter OUT_W  = 64
) (
  input  wire logic       clk  ,
  input  wire logic       reset_n,

  input wire logic [INP_W-1:0] counter_i,
  input wire logic             counter_en_i,

  output     logic [OUT_W-1:0] counter_o,
  output     logic             counter_valid_o
);

  localparam ITER_DIFF = (OUT_W%INP_W) ? INP_W - (OUT_W%INP_W) : '0;
  localparam ITER_W    = (OUT_W + ITER_DIFF)/INP_W;

  typedef enum logic [1:0] {
    IDLE         = 2'b00,
    UPR_UPDATE   = 2'b01,
    LWR_UPDATE   = 2'b11,
    FULL         = 2'b10
  } counter_state_t;

  logic [INP_W-1:0]   counter_rs;
  logic [ITER_W-1:0]  iter;
  logic [OUT_W-1:0]   counter_diff;
  logic [OUT_W-1:0]   counter_shift;
  logic [OUT_W-1:0]   next_counter;
  logic [OUT_W-1:0]   next_counter_full;
  logic [OUT_W-1:0]   counter_full;    
  logic [OUT_W-1:0]   counter_partial; 
  logic [OUT_W:0]     final_packet_next_counter; 

  logic               next_counter_valid;
  logic               counter_valid_q;

  counter_state_t cur_state;
  counter_state_t next_state;
  counter_state_t next_common_state;

  always_ff @(posedge clk or negedge reset_n)
    if(~reset_n)
      counter_rs <= {INP_W{1'b0}};
    else if (counter_en_i)
      counter_rs <= counter_i;

  always_ff @(posedge clk or negedge reset_n)
    if(~reset_n)
      cur_state <= counter_state_t'('0);
    else
      cur_state <= next_state;

  assign next_counter_valid = (cur_state == FULL) ? (iter[ITER_W-1]) : (cur_state != IDLE);
  always_ff @(posedge clk or negedge reset_n)
    if(~reset_n)
      counter_valid_q <= 1'b0;
    else
      counter_valid_q <= next_counter_valid;

  assign next_common_state = counter_en_i ? ((counter_i == '0) ? FULL : ((counter_i[INP_W-1]) ? UPR_UPDATE : LWR_UPDATE)) : IDLE;
  always_comb
    case(cur_state)
      IDLE      : next_state = next_common_state;
      UPR_UPDATE: next_state = next_common_state;
      LWR_UPDATE: next_state = next_common_state;
      FULL      : next_state = (iter[ITER_W-1]) ? IDLE : FULL;
      default   : next_state = counter_state_t'('x);
    endcase

  always_ff @(posedge clk or negedge reset_n)
    if(~reset_n)
      iter <= {{ITER_W-1{1'b0}},1'b1};
    else if(cur_state==FULL)
      iter <= {iter[ITER_W-2:0],iter[ITER_W-1]};

  always_comb
  begin
    if(cur_state == FULL) begin 
      next_counter_full = (!iter[ITER_W-1]) ? counter_full : next_counter;
    end else if(!next_counter_valid) begin 
      next_counter_full = counter_full;
    end else begin
      next_counter_full = next_counter;
    end
  end

  always_ff @(posedge clk or negedge reset_n)
    if(~reset_n) begin
      counter_full    <= {OUT_W{1'b0}};
      counter_partial <= {OUT_W{1'b0}};
    end else begin
      counter_full    <= next_counter_full;
      counter_partial <= next_counter;
    end

  assign counter_shift = {{(OUT_W-2*(INP_W-1)){1'b0}} , counter_rs[(INP_W-2):0] , {(INP_W-1){1'b0}}};
  assign counter_diff  = {{(OUT_W-INP_W){1'b0}}, counter_rs[(INP_W-1):0]} ;

  assign final_packet_next_counter[OUT_W:0] =  {counter_i[((OUT_W%INP_W)):0], counter_partial[OUT_W-1:OUT_W%INP_W]};

  always_comb
    case(cur_state)
      IDLE           : next_counter = counter_full;
      UPR_UPDATE     : next_counter = counter_full + counter_shift;
      LWR_UPDATE     : next_counter = counter_partial + counter_diff;
      FULL           : next_counter = (iter[ITER_W-1] & ((OUT_W%INP_W)>0)) ? final_packet_next_counter[OUT_W-1:0] :
                                                                             {counter_i[INP_W -1:0],  counter_partial[OUT_W-1:INP_W]};
      default        : next_counter = {OUT_W{1'bx}};
    endcase

  assign counter_o       = counter_full;
  assign counter_valid_o = counter_valid_q;

endmodule

`define PERSEUS_UNDEFINE
`undef PERSEUS_UNDEFINE
