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

module perseus_cb_async_ts_slave
#(
  parameter SYNC_LEVELS   = 2,
  parameter WIDTH         = 1
) (
  input wire logic             clk,
  input wire logic             reset_n,

  input wire logic [WIDTH-1:0] ts_in,
  input wire logic             ts_ch,

  output     logic             ts_req,
  output     logic [WIDTH-1:0] ts_payload,
  input wire logic             ts_ack,

  input wire logic             ts_pwrdn_qreqn_sync,
  output     logic             ts_slave_por,
  output     logic             ts_slave_idle
);

  logic       nxt_ts_req;
  logic [1:0] next_ts_slv_state;
  logic       state_en;
  logic       ts_ack_sync;
  logic       ts_handshake_idle;
  logic       ts_payload_en;
  logic [1:0] ts_slv_state;
  logic       ts_transfer_complete;

  localparam  TIMESTAMP_FSM_POR    = 2'b00;
  localparam  TIMESTAMP_FSM_IDLE   = 2'b01;
  localparam  TIMESTAMP_FSM_REQ    = 2'b10;
  localparam  TIMESTAMP_FSM_PWRDN  = 2'b11;

  perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_ts_ack_sync (
            .clk     (clk),
            .reset_n (reset_n),
            .din_i   (ts_ack),
            .dout_o  (ts_ack_sync));

    assign ts_payload_en = ts_ch & ts_pwrdn_qreqn_sync & ( ts_slv_state[1:0] == TIMESTAMP_FSM_IDLE);

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      ts_payload[(WIDTH-1):0] <= {(((WIDTH-1))-(0)+1){1'b0}};
    else if (ts_payload_en)
      ts_payload[(WIDTH-1):0] <= ts_in[(WIDTH-1):0];

  assign ts_transfer_complete = ~(ts_ack_sync^ts_req);

  assign ts_handshake_idle = ~(ts_req|ts_ack_sync);

  always_comb begin
    case(ts_slv_state[1:0])

     TIMESTAMP_FSM_POR: begin
       next_ts_slv_state[1:0]   = TIMESTAMP_FSM_IDLE;
       nxt_ts_req              = 1'b0;
       state_en                = ts_pwrdn_qreqn_sync;
    end

    TIMESTAMP_FSM_IDLE: begin
       next_ts_slv_state[1:0]   = ts_pwrdn_qreqn_sync ? TIMESTAMP_FSM_REQ : TIMESTAMP_FSM_PWRDN;
       nxt_ts_req              = ts_pwrdn_qreqn_sync & ~ts_req ; 
       state_en                = ts_ch | ~ts_pwrdn_qreqn_sync;
    end

    TIMESTAMP_FSM_REQ: begin
       next_ts_slv_state[1:0]   =  ts_pwrdn_qreqn_sync ? TIMESTAMP_FSM_IDLE : TIMESTAMP_FSM_PWRDN;
       nxt_ts_req              =  ts_pwrdn_qreqn_sync & ts_req;  
       state_en                =  ts_transfer_complete;
    end

    TIMESTAMP_FSM_PWRDN: begin
       next_ts_slv_state[1:0]   =  TIMESTAMP_FSM_POR;
       nxt_ts_req              =  1'b0;
       state_en                =  ts_handshake_idle;
    end

    default: begin
       next_ts_slv_state[1:0]   = 2'bxx;
       nxt_ts_req              = 1'bx;
       state_en                = 1'bx;
    end
    endcase
  end

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      ts_slv_state[1:0] <= 2'b00;
    else if (state_en)
      ts_slv_state[1:0] <= next_ts_slv_state[1:0];

  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      ts_req <= 1'b0;
    else if (state_en)
      ts_req <= nxt_ts_req;

  assign ts_slave_por = (ts_slv_state[1:0] == TIMESTAMP_FSM_POR);
  assign ts_slave_idle = (ts_slv_state[1:0] == TIMESTAMP_FSM_IDLE);

endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
