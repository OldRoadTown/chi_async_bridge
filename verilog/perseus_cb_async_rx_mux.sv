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

module perseus_cb_async_rx_mux
  #(
      parameter DEPTH     = 8,
      parameter WIDTH     = 32
  )
  (
    input wire   [DEPTH*WIDTH-1:0]   data_i,
    input wire   [DEPTH-1:0]         ctrl_i,
    output wire  [WIDTH-1:0]         data_o
  );

  genvar i, j, k;


  wire [DEPTH-1:0] data_i_filtered_t [WIDTH-1:0];

  generate
    for (i=0 ; i < DEPTH ; i=i+1)
      begin : g_i
        for (j=0 ; j < WIDTH ; j=j+1)
          begin : g_j
            perseus_cdc_nand2 u_cdc_nand2
              (
               .din0_i (data_i[(i*WIDTH)+j]),
               .din1_i (ctrl_i[i]),
               .dout_o (data_i_filtered_t[j][i])
              );
          end
      end

    for (k=0 ; k < WIDTH ; k=k+1)
      begin : g_k
        assign data_o[k] = ~(&(data_i_filtered_t[k]));
      end
  endgenerate




endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
