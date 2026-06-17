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

module perseus_cb_async_tx_pwrdn
import perseus_cb_pkg::*;
`PERSEUS_CB_ASYNC_TX_PWRDN_PARAM_DECL
(
  input wire                    clk,
  input wire                    clk_g,
  input wire                    reset_n,

  input wire                    powerdown_qreqn,
  output wire                   powerdown_qacceptn,
  output wire                   powerdown_qdeny,

  input wire                    force_linkdeactivation,

  input wire  [CHANNELS-1:0]    input_empty,          
  input wire  [CHANNELS-1:0]    tx_fifo_empty,        
  input wire  [CHANNELS-1:0]    rx_pend,              
  input wire  [CHANNELS-1:0]    tx_rptr_sync_zero,    
  input wire  [CHANNELS-1:0]    rx_any_link_credits,  
  output wire                   block_fifo_input_pwrdn,    
  output wire                   block_fifo_tx_qactive,     

  output wire                   fifo_reset_wptr,     

  output wire                   fifo_ptr_reset_req,
  input wire                    fifo_ptr_reset_ack,

  output wire                   txlinkactivereq,
  input wire                    txlinkactiveack,
  input wire                    rxlinkactivereq,
  output wire                   rxlinkactiveack,

  output wire                   linkactive_run,              
  output wire                   linkactive_stop,             
  output wire                   linkactive_deactivate,       
  input wire                    linkdeactivation_req,        

  input wire                    block_interface_pwrdn,
  input wire                    block_interface_cg
);







  wire                                   fifo_ptr_reset_ack_sync_q;
  reg                                    fifo_ptr_reset_req_q;
  wire                                   fifo_reset_done;
  wire                                   linkactive_en;
  reg                                    ptr_reset_req_ns;
  reg                                    qacceptn_ns;
  reg                                    qacceptn_q;
  reg                                    qdeny_ns;
  reg                                    qdeny_q;
  wire                                   rxla_activate;
  wire                                   rxla_deactivate;
  wire                                   rxla_run;
  wire                                   rxla_stop;
  wire                                   rxlinkactiveack_in;
  reg                                    rxlinkactiveack_q;
  wire                                   rxlinkactivereq_in;
  reg                                    rxlinkactivereq_q;
  reg                                    state_en;
  pwr_fsm_t                              next_state;
  pwr_fsm_t                              state_q;
  wire                                   tx_empty;
  wire                                   tx_link_activate;
  wire                                   tx_link_deactivate;
  wire                                   tx_rptr_sync_all_zero;
  wire                                   txla_activate;
  wire                                   txla_activate_in;
  wire                                   txla_deactivate;
  wire                                   txla_run;
  wire                                   txla_stop;
  reg                                    txlinkactiveack_q;
  wire                                   txlinkactivereq_in;
  reg                                    txlinkactivereq_q;





  assign tx_link_activate = ((SYS_CHI == 1) ? (|rx_pend[CHANNELS-1:0]) : 1'b0) &
                            ~tx_link_deactivate;

  generate if (SYNC_CHI == 1) begin: g_linkactive_en_sync
    assign linkactive_en = (state_q[2:0] == PWR_FSM_DEACTIVATE) | (state_q[2:0] == PWR_FSM_RUN);
  end else begin: g_linkactive_en_async
    assign linkactive_en = (block_interface_pwrdn ? ((state_q[2:0] == PWR_FSM_DEACTIVATE) | (state_q[2:0] == PWR_FSM_RUN)) : 1'b1) & ~block_interface_cg;
  end
  endgenerate



  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      txlinkactivereq_q <= 1'b0;
    else if (linkactive_en)
      txlinkactivereq_q <= txlinkactivereq_in;


  assign txlinkactivereq_in = ( txla_stop &  ( (tx_link_activate & rxla_stop) |            
                                               rxla_activate ) ) |                         
                               txla_activate |                                             
                               ( txla_run & ( (rxla_run & ~tx_link_deactivate) |           
                                              rxla_stop |                                  
                                              rxla_activate ) );                           

  assign txlinkactivereq = txlinkactivereq_q;



  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      txlinkactiveack_q <= 1'b0;
    else if (linkactive_en)
      txlinkactiveack_q <= txlinkactiveack;


  assign rxlinkactivereq_in = rxlinkactivereq            &
                              ~(tx_link_deactivate     &
                                  rxla_stop            &
                                  ~txlinkactivereq_q   &
                                  txlinkactiveack_q  )   &
                              ~(force_linkdeactivation &
                                  ~txlinkactivereq_q    &
                                  rxla_stop);


  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      rxlinkactivereq_q <= 1'b0;
    else if (linkactive_en)
      rxlinkactivereq_q <= rxlinkactivereq_in;




  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      rxlinkactiveack_q <= 1'b0;
    else if (linkactive_en)
      rxlinkactiveack_q <= rxlinkactiveack_in;


  assign rxlinkactiveack_in = (rxla_activate & ~txla_deactivate) |                               
                              rxla_run |                                                         
                              ( rxla_deactivate & ( txla_activate |                              
                                                    (| rx_any_link_credits[CHANNELS-1:0]) ) );   

  assign rxlinkactiveack = rxlinkactiveack_q;


  assign txla_stop       = ~txlinkactivereq_q & ~txlinkactiveack_q;
  assign txla_activate   =  txlinkactivereq_q & ~txlinkactiveack_q;
  assign txla_run        =  txlinkactivereq_q &  txlinkactiveack_q;
  assign txla_deactivate = ~txlinkactivereq_q &  txlinkactiveack_q;

  assign txla_activate_in = txlinkactivereq_in & ~txlinkactiveack_q;

  assign rxla_stop       = ~rxlinkactivereq_q & ~rxlinkactiveack_q;
  assign rxla_activate   =  rxlinkactivereq_q & ~rxlinkactiveack_q;
  assign rxla_run        =  rxlinkactivereq_q &  rxlinkactiveack_q;
  assign rxla_deactivate = ~rxlinkactivereq_q &  rxlinkactiveack_q;



  assign linkactive_run = rxla_run;

  assign linkactive_stop = txla_stop & rxla_stop;

  assign linkactive_deactivate = txla_deactivate;





  always_comb begin
    case(state_q[2:0])
       PWR_FSM_POR: begin
          next_state[2:0] = PWR_FSM_RUN;     
          ptr_reset_req_ns  = 1'b0;
          qacceptn_ns       = 1'b1;
          qdeny_ns          = 1'b0;
          state_en          = powerdown_qreqn;
       end

       PWR_FSM_RUN: begin
         next_state[2:0] = tx_empty ? ((SYS_CHI == 0) ? PWR_FSM_RESET_REQ :      
                                                    PWR_FSM_DEACTIVATE) :    
                                     PWR_FSM_DENY;                           
          ptr_reset_req_ns  = (SYS_CHI == 0) ? tx_empty : 1'b0;
          qacceptn_ns       = 1'b1;
          qdeny_ns          = ~tx_empty;
          state_en          = ~powerdown_qreqn;
       end

       PWR_FSM_DEACTIVATE: begin
          next_state[2:0] = PWR_FSM_RESET_REQ;           
          ptr_reset_req_ns  = 1'b1;
          qacceptn_ns       = 1'b1;
          qdeny_ns          = 1'b0;
          state_en          = linkactive_stop;
       end

      PWR_FSM_RESET_REQ: begin
          next_state[2:0] = PWR_FSM_RESET_ACK;        
          ptr_reset_req_ns  = 1'b0;
          qacceptn_ns       = 1'b1;
          qdeny_ns          = 1'b0;
          state_en          = fifo_ptr_reset_ack_sync_q & tx_rptr_sync_all_zero;
       end

      PWR_FSM_RESET_ACK: begin
          next_state[2:0] = PWR_FSM_DONE;             
          ptr_reset_req_ns  = 1'b0;
          qacceptn_ns       = 1'b1;
          qdeny_ns          = 1'b0;
          state_en          = fifo_reset_done;
       end

       PWR_FSM_DONE: begin
          next_state[2:0] = 1'b0 ? PWR_FSM_DENY:      
                                 PWR_FSM_ACCEPT;     
          ptr_reset_req_ns  = 1'b0;
          qacceptn_ns       = 1'b0;  
          qdeny_ns          = 1'b0;  
          state_en          = 1'b1;
       end

       PWR_FSM_ACCEPT: begin
          next_state[2:0] =  PWR_FSM_RUN;   
          ptr_reset_req_ns  = 1'b0;
          qacceptn_ns       = 1'b1;
          qdeny_ns          = 1'b0;
          state_en          =  powerdown_qreqn;
       end

       PWR_FSM_DENY: begin
          next_state[2:0] = PWR_FSM_RUN;    
          ptr_reset_req_ns  = 1'b0;
          qacceptn_ns       = 1'b1;
          qdeny_ns          = 1'b0;
          state_en          = powerdown_qreqn;
       end

       default: begin
          next_state[2:0] = 3'bxxx;
          ptr_reset_req_ns  = 1'bx;
          qacceptn_ns       = 1'bx;
          qdeny_ns          = 1'bx;
          state_en          = 1'bx;
       end
       endcase
  end


  always_ff @(posedge clk_g or negedge reset_n)
    if (~reset_n)
      state_q[2:0] <= 3'b000;
    else if (state_en)
      state_q[2:0] <= next_state[2:0];



  always_ff @(posedge clk_g or negedge reset_n)
    if (~reset_n)
      fifo_ptr_reset_req_q <= 1'b0;
    else if (state_en)
      fifo_ptr_reset_req_q <= ptr_reset_req_ns;



  always_ff @(posedge clk_g or negedge reset_n)
    if (~reset_n)
      qacceptn_q <= 1'b0;
    else if (state_en)
      qacceptn_q <= qacceptn_ns;


  always_ff @(posedge clk_g or negedge reset_n)
    if (~reset_n)
      qdeny_q <= 1'b0;
    else if (state_en)
      qdeny_q <= qdeny_ns;



  assign powerdown_qacceptn = qacceptn_q;
  assign powerdown_qdeny    = qdeny_q;

  assign tx_link_deactivate =
    (state_q[2:0] == PWR_FSM_DEACTIVATE)|   
    linkdeactivation_req |                  
    force_linkdeactivation;                 

  assign block_fifo_input_pwrdn = (state_q[2:0] != PWR_FSM_RUN);            


  assign tx_empty = (& {tx_fifo_empty[CHANNELS-1:0], input_empty[CHANNELS-1:0]});           


  assign tx_rptr_sync_all_zero = (& tx_rptr_sync_zero[CHANNELS-1:0]);  


  assign fifo_ptr_reset_req = fifo_ptr_reset_req_q;


    generate if (CPU_DOMAIN == 1) begin: g_fifo_ptr_reset_ack_sync_cpu
        perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_fifo_ptr_reset_ack_sync_q
          (
            .clk     (clk_g),
            .reset_n (reset_n),
            .din_i   (fifo_ptr_reset_ack),
            .dout_o  (fifo_ptr_reset_ack_sync_q)
          );

    end else begin: g_fifo_ptr_reset_ack_sync_sys
        perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_fifo_ptr_reset_ack_sync_q
          (
            .clk     (clk_g),
            .reset_n (reset_n),
            .din_i   (fifo_ptr_reset_ack),
            .dout_o  (fifo_ptr_reset_ack_sync_q)
          );
    end
    endgenerate



  assign fifo_reset_done = ~fifo_ptr_reset_req_q & ~fifo_ptr_reset_ack_sync_q;   


  assign fifo_reset_wptr = fifo_ptr_reset_req_q & fifo_ptr_reset_ack_sync_q;


  assign block_fifo_tx_qactive = (fifo_ptr_reset_req_q|fifo_ptr_reset_ack_sync_q);








endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
