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




module perseus_cb_cpm_ret_cntr (
  input  wire             clk,
  input  wire             nreset,

  input  wire    [2:0]    ret_ctl,
  input  wire             conditions_met,
  input  wire   [10:0]    cntvalueb,
  input  wire             force_rdy,

  output wire             ret_cntr_rdy

  );


  localparam  RET_CNTR_FSM_IDLE        = 2'b00;
  localparam  RET_CNTR_FSM_RUNNING     = 2'b01;
  localparam  RET_CNTR_FSM_TARGET_HIT  = 2'b10;


  wire       ret_cntr_target_hit;
  wire       ret_cntr_entry;
  wire [10:0] next_ret_cntr_target_value;
  wire [1:0] next_ret_cntr_fsm_force;
  wire [10:0] next_ret_cntr_target_value_force;
  wire       ret_cntr_target_value_en;
  wire [1:0] ret_cntr_top_delta;

  reg  [10:0] ret_cntr_target_value;
  reg  [1:0] next_ret_cntr_fsm;
  reg  [1:0] ret_cntr_fsm;
  reg        ret_cntr_fsm_clken;


  assign  ret_cntr_entry = (ret_cntr_fsm[1:0] == RET_CNTR_FSM_IDLE) & conditions_met;


  assign next_ret_cntr_target_value[10:0] =
                                 ({11{ret_cntr_entry}} & cntvalueb[10:0]) +
                                    {1'b0,
                                     (ret_ctl[2:0] == 3'b111), 
                                     (ret_ctl[2:0] == 3'b110), 
                                     (ret_ctl[2:0] == 3'b101), 
                                     (ret_ctl[2:0] == 3'b100), 
                                     (ret_ctl[2:0] == 3'b011), 
                                     1'b0,
                                     (ret_ctl[2:0] == 3'b010), 
                                     1'b0,
                                     (ret_ctl[2:0] == 3'b001), 
                                     1'b0};

  always @*
  begin
    case(ret_cntr_fsm[1:0])
     RET_CNTR_FSM_IDLE : begin
          next_ret_cntr_fsm[1:0] = RET_CNTR_FSM_RUNNING;
          ret_cntr_fsm_clken    = conditions_met;
     end
     RET_CNTR_FSM_RUNNING :begin
          next_ret_cntr_fsm[1:0] =  conditions_met ? RET_CNTR_FSM_TARGET_HIT : RET_CNTR_FSM_IDLE;
          ret_cntr_fsm_clken    = (~conditions_met | ret_cntr_target_hit);
     end
     RET_CNTR_FSM_TARGET_HIT :begin
          next_ret_cntr_fsm[1:0] = RET_CNTR_FSM_IDLE;
          ret_cntr_fsm_clken    = ~conditions_met;
     end
     default : begin
          next_ret_cntr_fsm[1:0] = 2'bxx;
          ret_cntr_fsm_clken    = 1'bx;
     end
    endcase
  end

  assign next_ret_cntr_target_value_force[10:0] = next_ret_cntr_target_value[10:0] & {11{~force_rdy}};
  assign next_ret_cntr_fsm_force[1:0] = force_rdy ? RET_CNTR_FSM_TARGET_HIT : next_ret_cntr_fsm[1:0];

  assign ret_cntr_target_value_en = ret_cntr_entry|force_rdy;

  always @(posedge clk or negedge nreset)
    if (~nreset) begin
      ret_cntr_target_value          <= {11{1'b0}};
    end else if (ret_cntr_target_value_en) begin
      ret_cntr_target_value          <= next_ret_cntr_target_value_force;
    end





   assign ret_cntr_top_delta[1:0] =  ret_cntr_target_value[10:9] - cntvalueb[10:9];

   assign ret_cntr_target_hit = ((ret_cntr_fsm == RET_CNTR_FSM_RUNNING) &
                                (((cntvalueb[10:0] >= ret_cntr_target_value[10:0]) &
                                  ~((ret_cntr_target_value[10:9] == 2'b00) & (cntvalueb[10:9] >= 2'b10))) |
                                  (ret_cntr_top_delta >= 2'b10)));


  assign ret_cntr_rdy     = ret_cntr_fsm[1];


  always @(posedge clk or negedge nreset)
    if (~nreset)
      ret_cntr_fsm[1:0] <= RET_CNTR_FSM_IDLE;
    else if(ret_cntr_fsm_clken|force_rdy)
      ret_cntr_fsm[1:0] <= next_ret_cntr_fsm_force[1:0];


endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE






