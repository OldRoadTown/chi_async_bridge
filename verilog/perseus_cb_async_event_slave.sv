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

`include "perseus_cb_params.sv"

module perseus_cb_async_event_slave
#(
  parameter SYNC_LEVELS   = 2,
  parameter CPU_DOMAIN    = 1
)
(

  input wire               clk,
  input wire               reset_n,

  input wire               events,

  output reg              event_async_req,
  input wire               event_async_ack,

  output wire    event_slv_qactive,
  output wire    event_slv_fsm_idle,

  input wire     block_activity,

  input wire     stall        
  );







  wire                                   event_async_ack_sync;
  wire                                   event_int;
  reg  [1:0]                             event_slv_state;
  wire                                   events_ready;
  reg                                    next_event_async_req;
  reg  [1:0]                             next_event_slv_state;
  wire                                   next_pend_event;
  reg                                    pend_event;
  wire                                   set_pend_event;
  reg                                    state_en;





  localparam  EVENTS_FSM_IDLE   = 2'b00;
  localparam  EVENTS_FSM_REQ    = 2'b01;
  localparam  EVENTS_FSM_ACK    = 2'b10;




    generate if (CPU_DOMAIN == 1) begin: g_sync_cpu
        perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_event_async_ack_sync
          (
            .clk     (clk),
            .reset_n (reset_n),
            .din_i   (event_async_ack),
            .dout_o  (event_async_ack_sync)
          );

    end else begin: g_sync_sys
        perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_event_async_ack_sync
          (
            .clk     (clk),
            .reset_n (reset_n),
            .din_i   (event_async_ack),
            .dout_o  (event_async_ack_sync)
          );
    end
    endgenerate





  assign events_ready = (event_slv_state[1:0] == EVENTS_FSM_IDLE) & ~block_activity;


  assign set_pend_event = (~block_activity | stall) & events;
  assign next_pend_event = (set_pend_event | pend_event) & ~events_ready;


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      pend_event <= 1'b0;
    else
      pend_event <= next_pend_event;


  assign event_int = events | pend_event;



  always_comb begin
    case(event_slv_state[1:0])
    EVENTS_FSM_IDLE: begin
       next_event_slv_state[1:0]  = EVENTS_FSM_REQ;
       next_event_async_req       = 1'b1;
       state_en                  = event_int & ~block_activity;
    end

    EVENTS_FSM_REQ: begin
       next_event_slv_state[1:0]  = EVENTS_FSM_ACK;
       next_event_async_req       = 1'b0;  
       state_en                  = event_async_ack_sync;
    end

    EVENTS_FSM_ACK: begin
       next_event_slv_state[1:0]  = EVENTS_FSM_IDLE;
       next_event_async_req       = 1'b0;
       state_en                  = ~event_async_ack_sync;
    end

    default: begin
       next_event_slv_state[1:0]  = 2'bxx;
       next_event_async_req       = 1'bx;
       state_en                  = 1'bx;
    end
    endcase
  end




  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      event_slv_state[1:0] <= 2'b00;
    else if (state_en)
      event_slv_state[1:0] <= next_event_slv_state[1:0];


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      event_async_req <= 1'b0;
    else if (state_en)
      event_async_req <= next_event_async_req;



  assign event_slv_qactive = pend_event | (event_slv_state[1:0]!= EVENTS_FSM_IDLE);

  assign event_slv_fsm_idle = (event_slv_state[1:0] ==  EVENTS_FSM_IDLE);


endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
