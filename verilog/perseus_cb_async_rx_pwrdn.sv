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

module perseus_cb_async_rx_pwrdn `PERSEUS_CB_ASYNC_RX_PWRDN_PARAM_DECL
(
  input wire                    clk,
  input wire                    reset_n,

  output wire                   block_fifo_output_pwrdn,    
  input wire  [CHANNELS-1:0]    rx_wptr_sync_zero,    
  output wire                   fifo_reset_rptr,      
  output wire                   block_fifo_rx_qactive, 

  input wire                    fifo_ptr_reset_req,
  output wire                   fifo_ptr_reset_ack
);







  wire                                   all_wptr_sync_zero;
  wire                                   fifo_ptr_reset_ack_in;
  reg                                    fifo_ptr_reset_ack_q;
  wire                                   fifo_ptr_reset_req_sync_q;




    generate if (CPU_DOMAIN == 1) begin: g_sync_cpu
        perseus_cdc_syncn_cpu #(.LEVELS(SYNC_LEVELS)) u_cdc_fifo_ptr_reset_req_sync
          (
            .clk     (clk),
            .reset_n (reset_n),
            .din_i   (fifo_ptr_reset_req),
            .dout_o  (fifo_ptr_reset_req_sync_q)
          );

    end else begin: g_sync_sys
        perseus_cdc_syncn_sys #(.LEVELS(SYNC_LEVELS)) u_cdc_fifo_ptr_reset_req_sync
          (
            .clk     (clk),
            .reset_n (reset_n),
            .din_i   (fifo_ptr_reset_req),
            .dout_o  (fifo_ptr_reset_req_sync_q)
          );
    end
    endgenerate



  always_ff @(posedge clk or negedge reset_n)
    if (~reset_n)
      fifo_ptr_reset_ack_q <= 1'b0;
    else
      fifo_ptr_reset_ack_q <= fifo_ptr_reset_ack_in;


  assign fifo_ptr_reset_ack_in = fifo_ptr_reset_req_sync_q |
                                 (fifo_ptr_reset_ack_q & (fifo_ptr_reset_req_sync_q | ~all_wptr_sync_zero));

  assign all_wptr_sync_zero = (& rx_wptr_sync_zero[CHANNELS-1:0]);


  assign fifo_ptr_reset_ack = fifo_ptr_reset_ack_q;


  assign fifo_reset_rptr = fifo_ptr_reset_req_sync_q;

  assign block_fifo_output_pwrdn = (fifo_ptr_reset_req_sync_q | fifo_ptr_reset_ack_q);

  assign block_fifo_rx_qactive = (fifo_ptr_reset_req_sync_q | fifo_ptr_reset_ack_q);



endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
