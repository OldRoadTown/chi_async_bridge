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

module perseus_cb_qch_aggregator
#(
  parameter CB_NUM_QCH = 5,
  parameter STOPPED_IN_RESET = 1
)
(
  input wire                    clk,
  input wire                    nreset,

  input wire                    disable_lpiqpc,
  input wire                    disable_lpiqpc_mod,
  input wire                    dbgrecov_mode,
  input wire                    dbgrecov_entry,
  input wire  [CB_NUM_QCH-1:0]  dbgrecov_reset_dev,

  input wire   [CB_NUM_QCH-1:0] dev_qacceptn,
  input wire   [CB_NUM_QCH-1:0] dev_qdeny,
  input wire   [CB_NUM_QCH-1:0] dev_qactive,
  output reg  [CB_NUM_QCH-1:0] dev_qreqn,

  input wire                    ctl_qreqn,
  output reg                   ctl_qacceptn,
  output reg                   ctl_qdeny,
  output wire                   ctl_qactive,

  output wire                   aggr_active
  );







  reg                                    aggr_fsm_clken;
  wire [2:0]                             aggr_fsm_dbgr;
  wire                                   ctl_qacceptn_dbgr;
  wire                                   ctl_qdeny_dbgr;
  wire [(CB_NUM_QCH-1):0]                dev_qreqn_dbgr;
  wire                                   qch_aggr_clken;





  reg            [2:0] aggr_fsm;
  reg            [2:0] nxt_aggr_fsm;
  reg                  nxt_ctl_qacceptn;
  reg                  nxt_ctl_qdeny;
  reg [CB_NUM_QCH-1:0] nxt_dev_qreqn;


  wire                 dev_exit_accepted;
  wire                 dev_entry_accepted;
  wire                 dev_entry_denied;
  wire                 ctl_continue;
  wire                 aggr_fsm_en;



  localparam  Q_RUN         = 3'b000;
  localparam  Q_REQUEST     = 3'b001;
  localparam  Q_STOPPED     = 3'b010;
  localparam  Q_BACKOFF     = 3'b011;
  localparam  Q_EXIT        = 3'b100;
  localparam  Q_DENIED      = 3'b101;


  assign dev_exit_accepted   = &dev_qacceptn[CB_NUM_QCH-1:0];

  assign dev_entry_accepted  = (~|dev_qacceptn[CB_NUM_QCH-1:0]) & ~ctl_qactive;

  assign dev_entry_denied    = (|dev_qdeny[CB_NUM_QCH-1:0])| ctl_qactive;

  assign ctl_continue = ctl_qreqn & (&(dev_qreqn[CB_NUM_QCH-1:0] & dev_qacceptn[CB_NUM_QCH-1:0] & ~dev_qdeny[CB_NUM_QCH-1:0]));

  assign ctl_qactive  = (|dev_qactive[CB_NUM_QCH-1:0]);


 always_comb begin
   nxt_ctl_qacceptn              = 1'b1;
   nxt_ctl_qdeny                 = 1'b0;
   nxt_dev_qreqn[CB_NUM_QCH-1:0] = {CB_NUM_QCH{1'b1}};

   case(aggr_fsm[2:0])
       Q_RUN : begin
            nxt_aggr_fsm     = ctl_qactive ? Q_DENIED : Q_REQUEST;
            nxt_ctl_qdeny    = ctl_qactive;
            nxt_dev_qreqn[CB_NUM_QCH-1:0] = {CB_NUM_QCH{ctl_qactive}};
            aggr_fsm_clken   = ~ctl_qreqn;
       end

       Q_DENIED: begin
           nxt_aggr_fsm     = Q_RUN;
           aggr_fsm_clken   = ctl_qreqn;
       end

       Q_REQUEST : begin
            nxt_aggr_fsm     = dev_entry_denied   ? Q_BACKOFF:  
                                                    Q_STOPPED;  
            nxt_ctl_qdeny    = dev_entry_denied;
            nxt_ctl_qacceptn = ~dev_entry_accepted;
            nxt_dev_qreqn[CB_NUM_QCH-1:0] = {CB_NUM_QCH{1'b0}};
            aggr_fsm_clken   = (dev_entry_accepted | dev_entry_denied);
       end

       Q_BACKOFF : begin
            nxt_aggr_fsm     = ctl_continue ? Q_RUN : Q_BACKOFF;
            nxt_ctl_qdeny    = ~ctl_continue;
            nxt_dev_qreqn[CB_NUM_QCH-1:0] = dev_qreqn[CB_NUM_QCH-1:0] | (~dev_qacceptn[CB_NUM_QCH-1:0] | dev_qdeny[CB_NUM_QCH-1:0]);
            aggr_fsm_clken   = 1'b1;
       end

       Q_STOPPED : begin
            nxt_aggr_fsm     = Q_EXIT;
            nxt_ctl_qacceptn = 1'b0;
            nxt_dev_qreqn[CB_NUM_QCH-1:0] = {CB_NUM_QCH{ctl_qreqn}};
            aggr_fsm_clken  = ctl_qreqn;
       end

       Q_EXIT : begin
            nxt_aggr_fsm     = Q_RUN;
            nxt_ctl_qacceptn = dev_exit_accepted;
            aggr_fsm_clken   = dev_exit_accepted;
       end

       default: begin
            nxt_aggr_fsm     = 3'bxxx;
            nxt_ctl_qacceptn = 1'bx;
            nxt_ctl_qdeny    = 1'bx;
            nxt_dev_qreqn[CB_NUM_QCH-1:0] = {CB_NUM_QCH{1'bx}};
            aggr_fsm_clken   = 1'bx;
       end

    endcase
    end

  assign qch_aggr_clken = aggr_fsm_clken | dbgrecov_mode;


  generate if (STOPPED_IN_RESET  ==  1)
  begin:g_stopped_in_reset

     assign aggr_fsm_dbgr[2:0] = dbgrecov_mode ? Q_STOPPED : nxt_aggr_fsm[2:0];
     assign ctl_qacceptn_dbgr  = nxt_ctl_qacceptn & ~dbgrecov_mode;
     assign ctl_qdeny_dbgr     = nxt_ctl_qdeny & ~dbgrecov_mode;

     assign dev_qreqn_dbgr[CB_NUM_QCH-1:0] = dbgrecov_mode ? (dev_qreqn[CB_NUM_QCH-1:0] & ~dbgrecov_reset_dev[CB_NUM_QCH-1:0]): nxt_dev_qreqn[CB_NUM_QCH-1:0];


  always_ff @(posedge clk or negedge nreset)
    if (~nreset)
      aggr_fsm[2:0] <= Q_STOPPED;
    else if (qch_aggr_clken)
      aggr_fsm[2:0] <= aggr_fsm_dbgr[2:0];


  always_ff @(posedge clk or negedge nreset)
    if (~nreset)
      ctl_qacceptn <= 1'b0;
    else if (qch_aggr_clken)
      ctl_qacceptn <= ctl_qacceptn_dbgr;


  always_ff @(posedge clk or negedge nreset)
    if (~nreset)
      ctl_qdeny <= 1'b0;
    else if (qch_aggr_clken)
      ctl_qdeny <= ctl_qdeny_dbgr;


  always_ff @(posedge clk or negedge nreset)
    if (~nreset)
      dev_qreqn[(CB_NUM_QCH-1):0] <= {(((CB_NUM_QCH-1))-(0)+1){1'b0}};
    else if (qch_aggr_clken)
      dev_qreqn[(CB_NUM_QCH-1):0] <= dev_qreqn_dbgr[(CB_NUM_QCH-1):0];


  end 
  else
  begin:g_run_in_reset

     assign aggr_fsm_dbgr[2:0] = dbgrecov_mode ? Q_RUN : nxt_aggr_fsm[2:0];
     assign ctl_qacceptn_dbgr  = nxt_ctl_qacceptn | dbgrecov_mode;
     assign ctl_qdeny_dbgr     = nxt_ctl_qdeny & ~dbgrecov_mode;
     assign dev_qreqn_dbgr[CB_NUM_QCH-1:0] = nxt_dev_qreqn[CB_NUM_QCH-1:0] | {CB_NUM_QCH{dbgrecov_mode}};


  always_ff @(posedge clk or negedge nreset)
    if (~nreset)
      aggr_fsm[2:0] <= Q_RUN;
    else if (qch_aggr_clken)
      aggr_fsm[2:0] <= aggr_fsm_dbgr[2:0];


  always_ff @(posedge clk or negedge nreset)
    if (~nreset)
      ctl_qacceptn <= {1{1'b1}};
    else if (qch_aggr_clken)
      ctl_qacceptn <= ctl_qacceptn_dbgr;


  always_ff @(posedge clk or negedge nreset)
    if (~nreset)
      ctl_qdeny <= 1'b0;
    else if (qch_aggr_clken)
      ctl_qdeny <= ctl_qdeny_dbgr;


  always_ff @(posedge clk or negedge nreset)
    if (~nreset)
      dev_qreqn[(CB_NUM_QCH-1):0] <= {(((CB_NUM_QCH-1))-(0)+1){1'b1}};
    else if (qch_aggr_clken)
      dev_qreqn[(CB_NUM_QCH-1):0] <= dev_qreqn_dbgr[(CB_NUM_QCH-1):0];


  end 
  endgenerate

  assign aggr_active = (aggr_fsm[2:0] != Q_STOPPED) & (aggr_fsm[2:0] != Q_RUN);


endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
