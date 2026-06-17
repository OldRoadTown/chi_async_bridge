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

module perseus_sam #(
  parameter ADDR_IN_W   = 40,   
  parameter TGTID_OUT_W = 11    
) (
  input wire logic                     dvm_i,                 
  input wire logic                     dev_nr_or_fast_pft_i,  
  input wire logic                     swo_i,                 
  input wire logic                     std_i,                 

  input wire logic                     cmo_i,                 

  input wire logic     [ADDR_IN_W-1:6] addr_i,                


  input wire logic               [1:0] scfg_slc_sets_i,       
  input wire logic               [2:0] scfg_num_slcs_i,       

  output logic       [TGTID_OUT_W-1:0] tgtid_o,

  input wire logic                     clk,
  input wire logic                     reset_n,
  input wire logic                     asrt_txn_valid_i       
);

  localparam TGTID_INT_W = 8;

  logic              [TGTID_INT_W-1:0] tgtid;
  logic                          [1:0] hash_3slc;
  logic                          [2:0] hash_3slc_a;
  logic                          [1:0] hash_3slc_b;
  logic                          [2:0] hash_3slc_c;
  logic                          [3:0] hash_16slc;
  logic                          [5:0] hash64;
  logic                          [3:0] swo_16slc_idx;
  logic                          [1:0] swo_3slc_idx;
  logic                          [1:0] swo_3slc_idx_premod;


  assign tgtid = {TGTID_INT_W{dvm_i}}                           & 8'h00
               | {TGTID_INT_W{dev_nr_or_fast_pft_i & ~cmo_i}}   & 8'h02
               | {TGTID_INT_W{swo_i}}                           & {1'b1, swo_3slc_idx[1:0], swo_16slc_idx[3:0], 1'b1}
               | {TGTID_INT_W{std_i | (cmo_i & ~swo_i)}}        & {1'b0,    hash_3slc[1:0],    hash_16slc[3:0], 1'b1};

  assign tgtid_o = {{TGTID_OUT_W-TGTID_INT_W{1'b0}}, tgtid};


  assign hash_16slc = addr_i[ 9: 6] ^ addr_i[13:10] ^ addr_i[17:14] ^ addr_i[21:18]
                    ^ addr_i[25:22] ^ addr_i[29:26] ^ addr_i[33:30] ^ addr_i[37:34];


  assign hash64 = {addr_i[15:14], addr_i[11:10], addr_i[ 7: 6]}
                ^ {addr_i[27:26], addr_i[23:22], addr_i[19:18]}
                ^ {2'b00        , addr_i[35:34], addr_i[31:30]};

  assign hash_3slc_a = 2'(hash64[1:0] & ~{2{&hash64[1:0]}}) + 2'(hash64[3:2] & ~{2{&hash64[3:2]}}); 
  assign hash_3slc_b = {2{hash_3slc_a[2]}}     & 2'b01
                     | {2{~&hash_3slc_a[1:0]}} & hash_3slc_a[1:0]; 
  assign hash_3slc_c = hash_3slc_b + 2'(hash64[5:4] & ~{2{&hash64[5:4]}}); 
  assign hash_3slc   = {2{hash_3slc_c[2]}}     & 2'b01
                     | {2{~&hash_3slc_c[1:0]}} & hash_3slc_c[1:0]; 

  assign swo_16slc_idx = 4'(addr_i[20:14] >> scfg_slc_sets_i);

  assign swo_3slc_idx_premod  = (scfg_num_slcs_i[2:1] == 2'b11) ? swo_16slc_idx[2 +: 2] : 
                                (scfg_num_slcs_i[2]           ) ? swo_16slc_idx[1 +: 2] : 
                                                                  swo_16slc_idx[0 +: 2] ; 
  assign swo_3slc_idx         = swo_3slc_idx_premod & ~{2{&swo_3slc_idx_premod}}; 




endmodule
