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


`include "perseus_cb_params.sv"

module perseus_cb_thread_reset_ctl
#(
  parameter THREAD_RESET_CNTR_WIDTH = 3
)
(
  input  wire    clk,
  input  wire    reset_n,
  input  wire    rmr_thread_reset_req,
  input  wire    pwc_thread_reset_req,
  input  wire    timer_reset_ackn,
  input  wire    sample_config_idle,

  output reg     thread_reset_ack,
  output reg     timer_reset_reqn,
  output reg     thread_nwarmrst,
  output reg     thread_pwrdwn_status,
  output wire    thread_reset_done,
  output wire    sample_config_req

  );


  localparam  THREAD_RST_COMPLETE    = 3'b000;
  localparam  THREAD_RST_DEASSERT    = 3'b001;
  localparam  TIMER_RST_ASSERT       = 3'b010;
  localparam  TIMER_RST_DEASSERT     = 3'b011;
  localparam  THREAD_RST_ASSERT      = 3'b100;
  localparam  THREAD_SAMPLE_CONFIG   = 3'b101;



  wire       reset_counter_load;
  wire       reset_counter_clken;
  wire       thread_reset_req;
  wire       thread_reset_counter_done;
  wire [THREAD_RESET_CNTR_WIDTH-1:0]next_reset_cntr;

  reg  [2:0] thread_reset_fsm;
  reg  [THREAD_RESET_CNTR_WIDTH-1:0] reset_cntr;
  reg  [2:0] next_thread_reset_fsm;
  reg        next_timer_reset_reqn;
  reg        next_thread_nwarmrst;
  reg        next_thread_reset_ack;
  reg        next_thread_pwrdwn_status;
  reg        thread_reset_fsm_clken;

  assign thread_reset_req = rmr_thread_reset_req | pwc_thread_reset_req;

  assign sample_config_req = (thread_reset_fsm[2:0] == THREAD_SAMPLE_CONFIG);

  always @*
  begin
    case(thread_reset_fsm[2:0])
     THREAD_RST_DEASSERT : begin
          next_thread_reset_fsm[2:0] = TIMER_RST_ASSERT;
          next_timer_reset_reqn      = 1'b0;
          next_thread_nwarmrst       = 1'b1;
          next_thread_reset_ack      = 1'b0;
          next_thread_pwrdwn_status  = thread_pwrdwn_status;
          thread_reset_fsm_clken    = thread_reset_req;
     end
     TIMER_RST_ASSERT :begin
          next_thread_reset_fsm[2:0] = THREAD_RST_ASSERT;
          next_timer_reset_reqn      = 1'b0;
          next_thread_nwarmrst       = 1'b0;
          next_thread_reset_ack      = 1'b0;
          next_thread_pwrdwn_status  = pwc_thread_reset_req;
          thread_reset_fsm_clken    = ~timer_reset_ackn;
     end
     THREAD_RST_ASSERT :begin
          next_thread_reset_fsm[2:0] = THREAD_RST_COMPLETE;
          next_timer_reset_reqn      = 1'b0;
          next_thread_nwarmrst       = 1'b0;
          next_thread_reset_ack      = 1'b1;
          next_thread_pwrdwn_status  = thread_pwrdwn_status;
          thread_reset_fsm_clken    = thread_reset_counter_done;
     end
     THREAD_RST_COMPLETE :begin
          next_thread_reset_fsm[2:0] = THREAD_SAMPLE_CONFIG;
          next_timer_reset_reqn      = 1'b0;
          next_thread_nwarmrst       = 1'b0;
          next_thread_reset_ack      = 1'b1;
          next_thread_pwrdwn_status  = thread_pwrdwn_status;
          thread_reset_fsm_clken    = ~thread_reset_req & sample_config_idle;
     end
     THREAD_SAMPLE_CONFIG: begin
          next_thread_reset_fsm[2:0] = TIMER_RST_DEASSERT;
          next_timer_reset_reqn      = 1'b1;
          next_thread_nwarmrst       = 1'b0;
          next_thread_reset_ack      = 1'b1;
          next_thread_pwrdwn_status  = thread_pwrdwn_status;
          thread_reset_fsm_clken    =  1'b1;
     end

     TIMER_RST_DEASSERT :begin
          next_thread_reset_fsm[2:0] = THREAD_RST_DEASSERT;
          next_timer_reset_reqn      = 1'b1;
          next_thread_nwarmrst       = 1'b1;
          next_thread_reset_ack      = 1'b0;
          next_thread_pwrdwn_status  = 1'b0;
          thread_reset_fsm_clken    = timer_reset_ackn;
     end

     default : begin
          next_thread_reset_fsm[2:0] = 3'bxxx;
          next_timer_reset_reqn      = 1'bx;
          next_thread_nwarmrst       = 1'bx;
          next_thread_reset_ack      = 1'bx;
          next_thread_pwrdwn_status  = 1'bx;
          thread_reset_fsm_clken    = 1'bx;
     end
    endcase
  end




  always @(posedge clk or negedge reset_n)
    if (~reset_n) begin
          thread_reset_fsm[2:0] <= THREAD_RST_COMPLETE;
          timer_reset_reqn      <= 1'b0;
          thread_nwarmrst       <= 1'b0;
          thread_reset_ack      <= 1'b1;
          thread_pwrdwn_status  <= 1'b1;
    end else if(thread_reset_fsm_clken) begin
          thread_reset_fsm[2:0] <= next_thread_reset_fsm[2:0];
          timer_reset_reqn      <= next_timer_reset_reqn;
          thread_nwarmrst       <= next_thread_nwarmrst;
          thread_reset_ack      <= next_thread_reset_ack;
          thread_pwrdwn_status  <= next_thread_pwrdwn_status;
    end

  assign thread_reset_done = (thread_reset_fsm[2:0] == TIMER_RST_DEASSERT) & timer_reset_ackn;




  assign reset_counter_load = (thread_reset_fsm[2:0] == TIMER_RST_ASSERT) & ~timer_reset_ackn;

  assign next_reset_cntr[THREAD_RESET_CNTR_WIDTH-1:0] = reset_counter_load ? {THREAD_RESET_CNTR_WIDTH{1'b1}} : 
                                            (reset_cntr[THREAD_RESET_CNTR_WIDTH-1:0] - {{THREAD_RESET_CNTR_WIDTH-1{1'b0}},1'b1});

  assign reset_counter_clken = (|reset_cntr[THREAD_RESET_CNTR_WIDTH-1:0]) | reset_counter_load;

  always @(posedge clk or negedge reset_n)
    if (~reset_n)
        reset_cntr[THREAD_RESET_CNTR_WIDTH-1:0] <= {THREAD_RESET_CNTR_WIDTH{1'b1}};
    else if (reset_counter_clken)
        reset_cntr[THREAD_RESET_CNTR_WIDTH-1:0] <= next_reset_cntr[THREAD_RESET_CNTR_WIDTH-1:0];

  assign thread_reset_counter_done = ~(|reset_cntr[THREAD_RESET_CNTR_WIDTH-1:0]);



endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
