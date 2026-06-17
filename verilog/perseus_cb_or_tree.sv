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


module perseus_cb_or_tree #(parameter WIDTH = 1) (
  input  wire [WIDTH-1:0] inputs_i,
  output wire             output_o
);

  wire [$clog2(WIDTH):0] [WIDTH-1:0] or_matrix;


  assign or_matrix[$clog2(WIDTH)] = inputs_i;

  for (genvar i = 0; i < WIDTH; i = i + 1) begin : g_matrix1
    for (genvar j = 0; j < $clog2(WIDTH); j = j + 1) begin : g_matrix2
      if (j == ($clog2(WIDTH)-1)) begin : g_matrix3
        if (i < WIDTH - 2**j) begin : g_matrix4

          perseus_cdc_or2 u_or2 (
            .din0_i (or_matrix[j+1][2*i]),
            .din1_i (or_matrix[j+1][2*i+1]),
            .dout_o (or_matrix[j][i])
          );

        end else if (i < 2**j) begin : g_matrix5

          assign or_matrix[j][i] = or_matrix[j+1][i+(WIDTH-2**j)];

        end else begin : g_matrix6

          assign or_matrix[j][i] = 1'b0;

        end
      end else if (i < 2**j) begin : g_matrix7

        perseus_cdc_or2 u_or2 (
          .din0_i (or_matrix[j+1][2*i]),
          .din1_i (or_matrix[j+1][2*i+1]),
          .dout_o (or_matrix[j][i])
        );

      end else begin : g_matrix8

        assign or_matrix[j][i] = 1'b0;

      end
    end
  end

  assign output_o = or_matrix[0][0];

endmodule

