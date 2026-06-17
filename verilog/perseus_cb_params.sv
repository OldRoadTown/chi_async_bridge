//-----------------------------------------------------------------------------
// The confidential and proprietary information contained in this file may
// only be used by a person authorised under and to the extent permitted
// by a subsisting licensing agreement from Arm Limited or its affiliates.
//
//            (C) COPYRIGHT 2018-2022 Arm Limited or its affiliates.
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


`ifndef PERSEUS_CB_UNDEFINE

`define PERSEUS_CB_TXREQ_FIFO_DEPTH      ( 2+CPU_SYNC_LEVELS+SYS_SYNC_LEVELS )
`define PERSEUS_CB_TXRSP_FIFO_DEPTH      ( 2+CPU_SYNC_LEVELS+SYS_SYNC_LEVELS )
`define PERSEUS_CB_TXDAT_FIFO_DEPTH      ( 2+CPU_SYNC_LEVELS+SYS_SYNC_LEVELS )
`define PERSEUS_CB_RXSNP_FIFO_DEPTH      ( 1+CPU_SYNC_LEVELS )
`define PERSEUS_CB_RXRSP_FIFO_DEPTH      ( 2+CPU_SYNC_LEVELS+SYS_SYNC_LEVELS )
`define PERSEUS_CB_RXDAT_FIFO_DEPTH      ( 2+CPU_SYNC_LEVELS+SYS_SYNC_LEVELS )

`define PERSEUS_CB_AXI_STREAM_FIFO_DEPTH ( 2+CPU_SYNC_LEVELS )

`define PERSEUS_CB_ATB_FIFO_DEPTH        ( 2+CPU_SYNC_LEVELS+SYS_SYNC_LEVELS )
`define PERSEUS_CB_ATB_DATA_WIDTH        32
`define PERSEUS_CB_ATB_BYTES_WIDTH       2
`define PERSEUS_CB_ATB_ID_WIDTH          7
`define PERSEUS_CB_ATB_FIFO_WIDTH        42

`define PERSEUS_CB_SYS_PARAM_DECL #( \
  parameter CMPXABLE                  = 0, \
  parameter NUM_CHI                   = 1, \
  parameter NUM_CMPXCORES             = 1, \
  parameter NUM_CMPXPES               = 1, \
  parameter TXREQ_CB_FLIT_WIDTH       = $bits(chi_cb_txreq_flit_t), \
  parameter TXDAT_CB_FLIT_WIDTH       = $bits(chi_cb_txdat_flit_t), \
  parameter TXRSP_CB_FLIT_WIDTH       = $bits(chi_cb_txrsp_flit_t), \
  parameter RXDAT_CB_FLIT_WIDTH       = $bits(chi_cb_rxdat_flit_t), \
  parameter RXSNP_CB_FLIT_WIDTH       = $bits(chi_cb_rxsnp_flit_t), \
  parameter RXRSP_CB_FLIT_WIDTH       = $bits(chi_cb_rxrsp_flit_t), \
  parameter TXREQ_CPU_FLIT_WIDTH      = $bits(chi_cb_txreq_flit_t), \
  parameter TXDAT_CPU_FLIT_WIDTH      = $bits(chi_cb_txdat_flit_t), \
  parameter TXRSP_CPU_FLIT_WIDTH      = $bits(chi_cb_txrsp_flit_t), \
  parameter RXDAT_CPU_FLIT_WIDTH      = $bits(chi_cb_rxdat_flit_t), \
  parameter RXSNP_CPU_FLIT_WIDTH      = $bits(chi_cb_rxsnp_flit_t), \
  parameter RXRSP_CPU_FLIT_WIDTH      = $bits(chi_cb_rxrsp_flit_t), \
  parameter TXREQ_INT_FLIT_WIDTH      = $bits(chi_cb_int_txreq_flit_t), \
  parameter TXDAT_INT_FLIT_WIDTH      = $bits(chi_cb_int_txdat_flit_t), \
  parameter TXRSP_INT_FLIT_WIDTH      = $bits(chi_cb_int_txrsp_flit_t), \
  parameter RXDAT_INT_FLIT_WIDTH      = $bits(chi_cb_int_rxdat_flit_t), \
  parameter RXSNP_INT_FLIT_WIDTH      = $bits(chi_cb_int_rxsnp_flit_t), \
  parameter RXRSP_INT_FLIT_WIDTH      = $bits(chi_cb_int_rxrsp_flit_t), \
  parameter CPU_DATA_W                = CHI_DATA_W, \
  parameter DOUBLE_PUMPED             = 1, \
  parameter REPLICATED_RXRSP          = 0, \
  parameter ASYNC_BRIDGE              = 1, \
  parameter TXREQ_FIFO_DEPTH          = 6, \
  parameter TXRSP_FIFO_DEPTH          = 6, \
  parameter TXDAT_FIFO_DEPTH          = 6, \
  parameter RXSNP_FIFO_DEPTH          = 6, \
  parameter RXRSP_FIFO_DEPTH          = 6, \
  parameter RXDAT_FIFO_DEPTH          = 6, \
  parameter RXSNP_SKID_DEPTH          = 1, \
  parameter RXRSP_SKID_DEPTH          = 1, \
  parameter RXDAT_SKID_DEPTH          = 1, \
  parameter AXI_STREAM_PAYLD_W        = AXI_DATA_W, \
  parameter AXI_STREAM_FIFO_DEPTH     = 4, \
  parameter ATB_FIFO_WIDTH            = ATB_DATA_W, \
  parameter ATB_FIFO_DEPTH            = 6, \
  parameter CHI_ADDR_WIDTH            = CHI_PA_W, \
  parameter PA_W                      = 40, \
  parameter ADVSIMD_RET_EN            = 0, \
  parameter SPCNT_EN                  = 1, \
  parameter SPCNT_WIDTH               = 64, \
  parameter CPU_SYNC_LEVELS           = 2, \
  parameter SYS_SYNC_LEVELS           = 2  )

`define PERSEUS_CB_CPU_PARAM_DECL #( \
  parameter CMPXABLE               = 0, \
  parameter NUM_CHI                = 1, \
  parameter NUM_CMPXCORES          = 1, \
  parameter NUM_CMPXPES            = 1, \
  parameter TXREQ_CPU_FLIT_WIDTH   = $bits(chi_cb_txreq_flit_t), \
  parameter TXDAT_CPU_FLIT_WIDTH   = $bits(chi_cb_txdat_flit_t), \
  parameter TXRSP_CPU_FLIT_WIDTH   = $bits(chi_cb_txrsp_flit_t), \
  parameter RXDAT_CPU_FLIT_WIDTH   = $bits(chi_cb_rxdat_flit_t), \
  parameter RXSNP_CPU_FLIT_WIDTH   = $bits(chi_cb_rxsnp_flit_t), \
  parameter RXRSP_CPU_FLIT_WIDTH   = $bits(chi_cb_rxrsp_flit_t), \
  parameter TXREQ_INT_FLIT_WIDTH   = $bits(chi_cb_int_txreq_flit_t), \
  parameter TXDAT_INT_FLIT_WIDTH   = $bits(chi_cb_int_txdat_flit_t), \
  parameter TXRSP_INT_FLIT_WIDTH   = $bits(chi_cb_int_txrsp_flit_t), \
  parameter RXDAT_INT_FLIT_WIDTH   = $bits(chi_cb_int_rxdat_flit_t), \
  parameter RXSNP_INT_FLIT_WIDTH   = $bits(chi_cb_int_rxsnp_flit_t), \
  parameter RXRSP_INT_FLIT_WIDTH   = $bits(chi_cb_int_rxrsp_flit_t), \
  parameter ASYNC_BRIDGE           = 1, \
  parameter DOUBLE_PUMPED          = 1, \
  parameter REPLICATED_RXRSP       = 0, \
  parameter TXREQ_FIFO_DEPTH       = 6, \
  parameter TXRSP_FIFO_DEPTH       = 6, \
  parameter TXDAT_FIFO_DEPTH       = 6, \
  parameter RXSNP_FIFO_DEPTH       = 6, \
  parameter RXRSP_FIFO_DEPTH       = 6, \
  parameter RXDAT_FIFO_DEPTH       = 6, \
  parameter RXDAT_CPU_MAX_CREDITS  = 1, \
  parameter RXRSP_CPU_MAX_CREDITS  = 1, \
  parameter RXSNP_CPU_MAX_CREDITS  = 1, \
  parameter AXI_STREAM_PAYLD_W     = AXI_DATA_W, \
  parameter AXI_STREAM_FIFO_DEPTH  = 4, \
  parameter ATB_FIFO_WIDTH         = ATB_DATA_W, \
  parameter ATB_FIFO_DEPTH         = 6, \
  parameter PA_W                   = 40, \
  parameter CPU_DATA_W             = CHI_DATA_W, \
  parameter SPCNT_EN               = 1, \
  parameter SPCNT_WIDTH            = 64, \
  parameter CPU_SYNC_LEVELS        = 2, \
  parameter SYS_SYNC_LEVELS        = 2  )


`define PERSEUS_CB_SYS_CHI_PARAM_DECL  #( \
  parameter TXREQ_CPU_FLIT_WIDTH   = 8, \
  parameter TXRSP_CPU_FLIT_WIDTH   = 8, \
  parameter TXDAT_CPU_FLIT_WIDTH   = 8, \
  parameter RXSNP_CPU_FLIT_WIDTH   = 8, \
  parameter RXRSP_CPU_FLIT_WIDTH   = 8, \
  parameter RXDAT_CPU_FLIT_WIDTH   = 8, \
  parameter TXREQ_CB_FLIT_WIDTH    = 8, \
  parameter TXRSP_CB_FLIT_WIDTH    = 8, \
  parameter TXDAT_CB_FLIT_WIDTH    = 8, \
  parameter RXSNP_CB_FLIT_WIDTH    = 8, \
  parameter RXRSP_CB_FLIT_WIDTH    = 8, \
  parameter RXDAT_CB_FLIT_WIDTH    = 8, \
  parameter TXREQ_INT_FLIT_WIDTH   = 8, \
  parameter TXRSP_INT_FLIT_WIDTH   = 8, \
  parameter TXDAT_INT_FLIT_WIDTH   = 8, \
  parameter RXSNP_INT_FLIT_WIDTH   = 8, \
  parameter RXRSP_INT_FLIT_WIDTH   = 8, \
  parameter RXDAT_INT_FLIT_WIDTH   = 8, \
  parameter TXREQ_FIFO_DEPTH       = 6, \
  parameter TXRSP_FIFO_DEPTH       = 6, \
  parameter TXDAT_FIFO_DEPTH       = 6, \
  parameter RXSNP_FIFO_DEPTH       = 6, \
  parameter RXRSP_FIFO_DEPTH       = 6, \
  parameter RXDAT_FIFO_DEPTH       = 6, \
  parameter RXSNP_SKID_DEPTH       = 1, \
  parameter RXRSP_SKID_DEPTH       = 1, \
  parameter RXDAT_SKID_DEPTH       = 1, \
  parameter ASYNC_BRIDGE           = 0, \
  parameter SYS_SYNC_LEVELS        = 2, \
  parameter DOUBLE_PUMPED          = 0, \
  parameter REPLICATED_RXRSP       = 0, \
  parameter CHI_ADDR_WIDTH         = 44, \
  parameter CPU_DATA_W             = 128 )

`define PERSEUS_CB_CPU_CHI_PARAM_DECL #( \
  parameter TXREQ_CPU_FLIT_WIDTH   = 90,\
  parameter TXRSP_CPU_FLIT_WIDTH   = 25,\
  parameter TXDAT_CPU_FLIT_WIDTH   = 174,\
  parameter RXSNP_CPU_FLIT_WIDTH   = 68,\
  parameter RXRSP_CPU_FLIT_WIDTH   = 28,\
  parameter RXDAT_CPU_FLIT_WIDTH   = 161,\
  parameter TXREQ_INT_FLIT_WIDTH   = 8, \
  parameter TXRSP_INT_FLIT_WIDTH   = 8, \
  parameter TXDAT_INT_FLIT_WIDTH   = 8, \
  parameter RXSNP_INT_FLIT_WIDTH   = 8, \
  parameter RXRSP_INT_FLIT_WIDTH   = 8, \
  parameter RXDAT_INT_FLIT_WIDTH   = 8, \
  parameter ASYNC_BRIDGE           = 1,\
  parameter TXREQ_FIFO_DEPTH       = 6,\
  parameter TXRSP_FIFO_DEPTH       = 6,\
  parameter TXDAT_FIFO_DEPTH       = 6,\
  parameter RXSNP_FIFO_DEPTH       = 6,\
  parameter RXRSP_FIFO_DEPTH       = 6,\
  parameter RXDAT_FIFO_DEPTH       = 6,\
  parameter RXSNP_CPU_MAX_CREDITS  = 0,\
  parameter RXRSP_CPU_MAX_CREDITS  = 0,\
  parameter RXDAT_CPU_MAX_CREDITS  = 0,\
  parameter DOUBLE_PUMPED          = 0, \
  parameter REPLICATED_RXRSP       = 0, \
  parameter CPU_SYNC_LEVELS        = 2 )


`define PERSEUS_CB_CHI_CHANNEL_ASYNC_TX_PARAM_DECL  #( \
  parameter type PAYLD_T  = chi_cb_txdat_flit_t, \
  parameter INPUT_WIDTH   = 291, \
  parameter OUTPUT_WIDTH  = 161, \
  parameter DEPTH         = 6, \
  parameter SKID_DEPTH    = 1, \
  parameter SYNC_LEVELS   = 2, \
  parameter CPU_DOMAIN    = 0, \
  parameter SYS_CHI       = 1, \
  parameter DOUBLE_PUMPED = 1)

`define PERSEUS_CB_CHI_CHANNEL_ASYNC_RX_PARAM_DECL  #( \
  parameter type PAYLD_T     = chi_cb_txdat_flit_t, \
  parameter type OPCODE_T    = chi_dat_opcode_t, \
  parameter INPUT_WIDTH      = 174, \
  parameter OUTPUT_WIDTH     = 320, \
  parameter DEPTH            = 6, \
  parameter MAX_CREDITS      = 1, \
  parameter SYNC_LEVELS      = 2, \
  parameter CPU_DOMAIN       = 0, \
  parameter SYS_CHI          = 1, \
  parameter DOUBLE_PUMPED    = 1, \
  parameter DOUBLE_PUMPED_TX = 0, \
  parameter WPTR_RCG         = 0)

`define PERSEUS_CB_SYNC_CHI_PARAM_DECL #( \
  parameter type PAYLD_T = chi_cb_txdat_flit_t, \
  parameter WIDTH        = 1, \
  parameter SYS_CHI      = 0, \
  parameter SKID_DEPTH   = 1)


`define PERSEUS_CB_ASYNC_RX_PARAM_DECL #( \
  parameter WIDTH         = 8, \
  parameter DEPTH         = 6, \
  parameter SYNC_LEVELS   = 2, \
  parameter CPU_DOMAIN    = 1, \
  parameter DOUBLE_PUMPED = 0  )

`define PERSEUS_CB_ASYNC_TX_PARAM_DECL #( \
  parameter WIDTH         = 8, \
  parameter DEPTH         = 6, \
  parameter SYNC_LEVELS   = 2, \
  parameter CPU_DOMAIN    = 1, \
  parameter DOUBLE_PUMPED = 0  )

`define PERSEUS_CB_ASYNC_CHI_OUT_PARAM_DECL #( \
  parameter type PAYLD_T     = chi_cb_txdat_flit_t, \
  parameter type OPCODE_T    = chi_dat_opcode_t, \
  parameter INPUT_WIDTH      = 174, \
  parameter OUTPUT_WIDTH     = 320, \
  parameter MAX_CREDITS      = 1, \
  parameter SYS_CHI          = 1, \
  parameter DOUBLE_PUMPED_TX = 0, \
  parameter CPU_DOMAIN       = 0  )

`define PERSEUS_CB_ASYNC_CPU_CHI_IN_PARAM_DECL #( \
  parameter INPUT_WIDTH   = 291, \
  parameter OUTPUT_WIDTH  = 161, \
  parameter SKID_DEPTH    = 1, \
  parameter SYS_CHI       = 1, \
  parameter DOUBLE_PUMPED = 1  )

`define PERSEUS_CB_ASYNC_SYS_CHI_IN_PARAM_DECL #( \
  parameter type PAYLD_T  = chi_cb_txdat_flit_t, \
  parameter INPUT_WIDTH   = 291, \
  parameter OUTPUT_WIDTH  = 161, \
  parameter SKID_DEPTH    = 1, \
  parameter SYS_CHI       = 1, \
  parameter DOUBLE_PUMPED = 1  )

`define PERSEUS_CB_SKID_FIFO_PARAM_DECL #( \
  parameter FIFO_WIDTH = 2, \
  parameter FIFO_DEPTH = 1)

`define PERSEUS_CB_ASYNC_CPU_PWRCTL_PARAM_DECL #( \
  parameter CHANNELS = 3, \
  parameter SYNC_LEVELS = 2)

`define PERSEUS_CB_ASYNC_SYS_PWRCTL_PARAM_DECL #( \
  parameter CHANNELS = 3, \
  parameter SYS_CHI  = 0, \
  parameter SYNC_LEVELS = 2)

`define PERSEUS_CB_CPU_ATB_PARAM_DECL #( \
  parameter PERSEUS_CB_ATB_DATA_WIDTH  = 8,  \
  parameter PERSEUS_CB_ATB_BYTES_WIDTH = 2,  \
  parameter PERSEUS_CB_ATB_ID_WIDTH    = 7,  \
  parameter PERSEUS_CB_ATB_FIFO_DEPTH  = 3,  \
  parameter PERSEUS_CB_ATB_FIFO_WIDTH  = 18, \
  parameter CPU_SYNC_LEVELS = 2)

`define PERSEUS_CB_SYS_ATB_PARAM_DECL #( \
  parameter PERSEUS_CB_ATB_DATA_WIDTH  = 8,  \
  parameter PERSEUS_CB_ATB_BYTES_WIDTH = 2,  \
  parameter PERSEUS_CB_ATB_ID_WIDTH    = 7,  \
  parameter PERSEUS_CB_ATB_FIFO_DEPTH  = 3,  \
  parameter PERSEUS_CB_ATB_FIFO_WIDTH  = 18, \
  parameter SYS_SYNC_LEVELS = 2)

`define PERSEUS_CB_AXI_CHANNEL_ASYNC_TX_PARAM_DECL #( \
  parameter WIDTH = 8, \
  parameter DEPTH = 6, \
  parameter SYNC_LEVELS = 2, \
  parameter CPU_DOMAIN = 1)

`define PERSEUS_CB_AXI_CHANNEL_ASYNC_RX_PARAM_DECL #( \
  parameter WIDTH = 8, \
  parameter DEPTH = 6, \
  parameter SYNC_LEVELS = 2, \
  parameter CPU_DOMAIN = 1)

`define PERSEUS_CB_ASYNC_AXI_OUT_PARAM_DECL #( \
  parameter WIDTH = 8)

`define PERSEUS_CB_ASYNC_AXI_IN_PARAM_DECL #( \
  parameter WIDTH = 8)

`define PERSEUS_CB_ASYNC_TX_PWRDN_PARAM_DECL #( \
  parameter CHANNELS = 3, \
  parameter SYS_CHI = 1, \
  parameter SYNC_LEVELS = 2, \
  parameter SYNC_CHI = 0, \
  parameter CPU_DOMAIN = 1)

`define PERSEUS_CB_ASYNC_RX_PWRDN_PARAM_DECL #( \
  parameter CHANNELS = 3, \
  parameter SYNC_LEVELS = 2, \
  parameter CPU_DOMAIN = 1)

`define PERSEUS_CB_SYS_PARAM_INST #( \
  .CMPXABLE                  ( CMPXABLE                          ), \
  .NUM_CHI                   ( NUM_CHI                           ), \
  .NUM_CMPXCORES             ( NUM_CMPXCORES                     ), \
  .NUM_CMPXPES               ( NUM_CMPXPES                       ), \
  .ASYNC_BRIDGE              ( ASYNC_BRIDGE                      ), \
  .TXREQ_FIFO_DEPTH          ( `PERSEUS_CB_TXREQ_FIFO_DEPTH      ), \
  .TXRSP_FIFO_DEPTH          ( `PERSEUS_CB_TXRSP_FIFO_DEPTH      ), \
  .TXDAT_FIFO_DEPTH          ( `PERSEUS_CB_TXDAT_FIFO_DEPTH      ), \
  .RXSNP_FIFO_DEPTH          ( `PERSEUS_CB_RXSNP_FIFO_DEPTH      ), \
  .RXRSP_FIFO_DEPTH          ( `PERSEUS_CB_RXRSP_FIFO_DEPTH      ), \
  .RXDAT_FIFO_DEPTH          ( `PERSEUS_CB_RXDAT_FIFO_DEPTH      ), \
  .AXI_STREAM_FIFO_DEPTH     ( `PERSEUS_CB_AXI_STREAM_FIFO_DEPTH ), \
  .ATB_FIFO_DEPTH            ( `PERSEUS_CB_ATB_FIFO_DEPTH        ), \
  .PA_W                      ( PA_W                              ), \
  .SPCNT_EN                  ( SPCNT_EN                          ), \
  .SPCNT_WIDTH               ( SPCNT_WIDTH                       ), \
  .CPU_SYNC_LEVELS           ( CPU_SYNC_LEVELS                   ), \
  .SYS_SYNC_LEVELS           ( SYS_SYNC_LEVELS                   )  )

`define PERSEUS_CB_CPU_PARAM_INST #( \
  .CMPXABLE                  ( CMPXABLE                          ), \
  .NUM_CHI                   ( NUM_CHI                           ), \
  .NUM_CMPXCORES             ( NUM_CMPXCORES                     ), \
  .NUM_CMPXPES               ( NUM_CMPXPES                       ), \
  .ASYNC_BRIDGE              ( ASYNC_BRIDGE                      ), \
  .TXREQ_FIFO_DEPTH          ( `PERSEUS_CB_TXREQ_FIFO_DEPTH      ), \
  .TXRSP_FIFO_DEPTH          ( `PERSEUS_CB_TXRSP_FIFO_DEPTH      ), \
  .TXDAT_FIFO_DEPTH          ( `PERSEUS_CB_TXDAT_FIFO_DEPTH      ), \
  .RXSNP_FIFO_DEPTH          ( `PERSEUS_CB_RXSNP_FIFO_DEPTH      ), \
  .RXRSP_FIFO_DEPTH          ( `PERSEUS_CB_RXRSP_FIFO_DEPTH      ), \
  .RXDAT_FIFO_DEPTH          ( `PERSEUS_CB_RXDAT_FIFO_DEPTH      ), \
  .AXI_STREAM_FIFO_DEPTH     ( `PERSEUS_CB_AXI_STREAM_FIFO_DEPTH ), \
  .ATB_FIFO_DEPTH            ( `PERSEUS_CB_ATB_FIFO_DEPTH        ), \
  .PA_W                      ( PA_W                              ), \
  .SPCNT_EN                  ( SPCNT_EN                          ), \
  .SPCNT_WIDTH               ( SPCNT_WIDTH                       ), \
  .CPU_SYNC_LEVELS           ( CPU_SYNC_LEVELS                   ), \
  .SYS_SYNC_LEVELS           ( SYS_SYNC_LEVELS                   )  )

`define PERSEUS_CB_CPU_CHI_PARAM_INST #( \
  .TXREQ_CPU_FLIT_WIDTH  ( TXREQ_CPU_FLIT_WIDTH  ) , \
  .TXRSP_CPU_FLIT_WIDTH  ( TXRSP_CPU_FLIT_WIDTH  ) , \
  .TXDAT_CPU_FLIT_WIDTH  ( TXDAT_CPU_FLIT_WIDTH  ) , \
  .RXSNP_CPU_FLIT_WIDTH  ( RXSNP_CPU_FLIT_WIDTH  ) , \
  .RXRSP_CPU_FLIT_WIDTH  ( RXRSP_CPU_FLIT_WIDTH  ) , \
  .RXDAT_CPU_FLIT_WIDTH  ( RXDAT_CPU_FLIT_WIDTH  ) , \
  .TXREQ_INT_FLIT_WIDTH  ( TXREQ_INT_FLIT_WIDTH  ) , \
  .TXRSP_INT_FLIT_WIDTH  ( TXRSP_INT_FLIT_WIDTH  ) , \
  .TXDAT_INT_FLIT_WIDTH  ( TXDAT_INT_FLIT_WIDTH  ) , \
  .RXSNP_INT_FLIT_WIDTH  ( RXSNP_INT_FLIT_WIDTH  ) , \
  .RXRSP_INT_FLIT_WIDTH  ( RXRSP_INT_FLIT_WIDTH  ) , \
  .RXDAT_INT_FLIT_WIDTH  ( RXDAT_INT_FLIT_WIDTH  ) , \
  .ASYNC_BRIDGE          ( ASYNC_BRIDGE          ) , \
  .TXREQ_FIFO_DEPTH      ( TXREQ_FIFO_DEPTH      ) , \
  .TXRSP_FIFO_DEPTH      ( TXRSP_FIFO_DEPTH      ) , \
  .TXDAT_FIFO_DEPTH      ( TXDAT_FIFO_DEPTH      ) , \
  .RXSNP_FIFO_DEPTH      ( RXSNP_FIFO_DEPTH      ) , \
  .RXRSP_FIFO_DEPTH      ( RXRSP_FIFO_DEPTH      ) , \
  .RXDAT_FIFO_DEPTH      ( RXDAT_FIFO_DEPTH      ) , \
  .RXSNP_CPU_MAX_CREDITS ( RXSNP_CPU_MAX_CREDITS ) , \
  .RXRSP_CPU_MAX_CREDITS ( RXRSP_CPU_MAX_CREDITS ) , \
  .RXDAT_CPU_MAX_CREDITS ( RXDAT_CPU_MAX_CREDITS ) , \
  .DOUBLE_PUMPED         ( DOUBLE_PUMPED         ) ,\
  .REPLICATED_RXRSP      ( REPLICATED_RXRSP      ) , \
  .CPU_SYNC_LEVELS       ( CPU_SYNC_LEVELS       )   )

`define PERSEUS_CB_SYS_CHI_PARAM_INST #( \
  .TXREQ_CPU_FLIT_WIDTH ( TXREQ_CPU_FLIT_WIDTH ) ,\
  .TXRSP_CPU_FLIT_WIDTH ( TXRSP_CPU_FLIT_WIDTH ) ,\
  .TXDAT_CPU_FLIT_WIDTH ( TXDAT_CPU_FLIT_WIDTH ) ,\
  .RXSNP_CPU_FLIT_WIDTH ( RXSNP_CPU_FLIT_WIDTH ) ,\
  .RXRSP_CPU_FLIT_WIDTH ( RXRSP_CPU_FLIT_WIDTH ) ,\
  .RXDAT_CPU_FLIT_WIDTH ( RXDAT_CPU_FLIT_WIDTH ) ,\
  .TXREQ_CB_FLIT_WIDTH  ( TXREQ_CB_FLIT_WIDTH  ) ,\
  .TXRSP_CB_FLIT_WIDTH  ( TXRSP_CB_FLIT_WIDTH  ) ,\
  .TXDAT_CB_FLIT_WIDTH  ( TXDAT_CB_FLIT_WIDTH  ) ,\
  .RXSNP_CB_FLIT_WIDTH  ( RXSNP_CB_FLIT_WIDTH  ) ,\
  .RXRSP_CB_FLIT_WIDTH  ( RXRSP_CB_FLIT_WIDTH  ) ,\
  .RXDAT_CB_FLIT_WIDTH  ( RXDAT_CB_FLIT_WIDTH  ) ,\
  .TXREQ_INT_FLIT_WIDTH ( TXREQ_INT_FLIT_WIDTH  ) , \
  .TXRSP_INT_FLIT_WIDTH ( TXRSP_INT_FLIT_WIDTH  ) , \
  .TXDAT_INT_FLIT_WIDTH ( TXDAT_INT_FLIT_WIDTH  ) , \
  .RXSNP_INT_FLIT_WIDTH ( RXSNP_INT_FLIT_WIDTH  ) , \
  .RXRSP_INT_FLIT_WIDTH ( RXRSP_INT_FLIT_WIDTH  ) , \
  .RXDAT_INT_FLIT_WIDTH ( RXDAT_INT_FLIT_WIDTH  ) , \
  .TXREQ_FIFO_DEPTH     ( TXREQ_FIFO_DEPTH     ) ,\
  .TXRSP_FIFO_DEPTH     ( TXRSP_FIFO_DEPTH     ) ,\
  .TXDAT_FIFO_DEPTH     ( TXDAT_FIFO_DEPTH     ) ,\
  .RXSNP_FIFO_DEPTH     ( RXSNP_FIFO_DEPTH     ) ,\
  .RXRSP_FIFO_DEPTH     ( RXRSP_FIFO_DEPTH     ) ,\
  .RXDAT_FIFO_DEPTH     ( RXDAT_FIFO_DEPTH     ) ,\
  .RXSNP_SKID_DEPTH     ( RXSNP_SKID_DEPTH     ) ,\
  .RXRSP_SKID_DEPTH     ( RXRSP_SKID_DEPTH     ) ,\
  .RXDAT_SKID_DEPTH     ( RXDAT_SKID_DEPTH     ) ,\
  .ASYNC_BRIDGE         ( ASYNC_BRIDGE         ) ,\
  .SYS_SYNC_LEVELS      ( SYS_SYNC_LEVELS      ) ,\
  .DOUBLE_PUMPED        ( DOUBLE_PUMPED        ) ,\
  .REPLICATED_RXRSP     ( REPLICATED_RXRSP     ) ,\
  .CHI_ADDR_WIDTH       ( CHI_ADDR_WIDTH       ) ,\
  .CPU_DATA_W           ( CPU_DATA_W           )  )


`define PERSEUS_CB_CPU_CHI_CHANNEL_ASYNC_TXREQ_PARAM_INST #( \
  .PAYLD_T      ( chi_cb_txreq_flit_t       ), \
  .INPUT_WIDTH  ( TXREQ_CPU_FLIT_WIDTH  ), \
  .OUTPUT_WIDTH ( TXREQ_CPU_FLIT_WIDTH  ), \
  .DEPTH        ( TXREQ_FIFO_DEPTH      ), \
  .SKID_DEPTH   ( 1               ), \
  .SYNC_LEVELS  ( CPU_SYNC_LEVELS ), \
  .CPU_DOMAIN   ( 1               ), \
  .SYS_CHI      ( 0               ), \
  .DOUBLE_PUMPED( 0               ))

`define PERSEUS_CB_CPU_CHI_CHANNEL_ASYNC_TXRSP_PARAM_INST #( \
  .PAYLD_T      ( chi_cb_txrsp_flit_t       ), \
  .INPUT_WIDTH  ( TXRSP_CPU_FLIT_WIDTH ), \
  .OUTPUT_WIDTH ( TXRSP_CPU_FLIT_WIDTH ), \
  .DEPTH        ( TXRSP_FIFO_DEPTH ), \
  .SKID_DEPTH   ( 1 ), \
  .SYNC_LEVELS  ( CPU_SYNC_LEVELS ), \
  .CPU_DOMAIN   ( 1 ), \
  .SYS_CHI      ( 0 ), \
  .DOUBLE_PUMPED( 0 ))

`define PERSEUS_CB_CPU_CHI_CHANNEL_ASYNC_TXDAT_PARAM_INST #( \
  .PAYLD_T      ( chi_cb_txdat_flit_t       ), \
  .INPUT_WIDTH  ( TXDAT_CPU_FLIT_WIDTH ), \
  .OUTPUT_WIDTH ( TXDAT_CPU_FLIT_WIDTH ), \
  .DEPTH        ( TXDAT_FIFO_DEPTH ), \
  .SKID_DEPTH   ( 1 ), \
  .SYNC_LEVELS  ( CPU_SYNC_LEVELS ), \
  .CPU_DOMAIN   ( 1 ), \
  .SYS_CHI      ( 0 ), \
  .DOUBLE_PUMPED( 0 ))

`define PERSEUS_CB_CPU_CHI_CHANNEL_ASYNC_RXSNP_PARAM_INST #( \
  .PAYLD_T      ( chi_cb_rxsnp_flit_t   ), \
  .OPCODE_T     ( chi_snp_opcode_t   ), \
  .INPUT_WIDTH  ( RXSNP_CPU_FLIT_WIDTH ), \
  .OUTPUT_WIDTH ( RXSNP_CPU_FLIT_WIDTH ), \
  .MAX_CREDITS  ( RXSNP_CPU_MAX_CREDITS ), \
  .DEPTH        ( RXSNP_FIFO_DEPTH ), \
  .SYNC_LEVELS  ( CPU_SYNC_LEVELS ), \
  .CPU_DOMAIN   ( 1 ), \
  .SYS_CHI      ( 0 ), \
  .DOUBLE_PUMPED( 0 ), \
  .WPTR_RCG     ( 0 ))

`define PERSEUS_CB_CPU_CHI_CHANNEL_ASYNC_RXRSP_PARAM_INST #( \
  .PAYLD_T          ( chi_cb_rxrsp_flit_t   ), \
  .OPCODE_T         ( chi_rsp_opcode_t   ), \
  .INPUT_WIDTH      ( RXRSP_INT_FLIT_WIDTH  ), \
  .OUTPUT_WIDTH     ( RXRSP_CPU_FLIT_WIDTH  ), \
  .MAX_CREDITS      ( RXRSP_CPU_MAX_CREDITS ), \
  .DEPTH            ( RXRSP_FIFO_DEPTH ), \
  .SYNC_LEVELS      ( CPU_SYNC_LEVELS ), \
  .CPU_DOMAIN       ( 1 ), \
  .SYS_CHI          ( 0 ), \
  .DOUBLE_PUMPED    ( 0 ), \
  .DOUBLE_PUMPED_TX ( DOUBLE_PUMPED ), \
  .WPTR_RCG         ( 1 ))

`define PERSEUS_CB_CPU_CHI_CHANNEL_ASYNC_RXDAT_PARAM_INST #( \
  .PAYLD_T          ( chi_cb_rxdat_flit_t ), \
  .OPCODE_T         ( chi_dat_opcode_t   ), \
  .INPUT_WIDTH      ( RXDAT_INT_FLIT_WIDTH ), \
  .OUTPUT_WIDTH     ( RXDAT_CPU_FLIT_WIDTH ), \
  .MAX_CREDITS      ( RXDAT_CPU_MAX_CREDITS ), \
  .DEPTH            ( RXDAT_FIFO_DEPTH ), \
  .SYNC_LEVELS      ( CPU_SYNC_LEVELS ), \
  .CPU_DOMAIN       ( 1 ), \
  .SYS_CHI          ( 0 ), \
  .DOUBLE_PUMPED    ( 0 ), \
  .DOUBLE_PUMPED_TX ( DOUBLE_PUMPED ), \
  .WPTR_RCG         ( 1 ))

`define PERSEUS_CB_CPU_SYNC_CHI_TXREQ_PARAM_INST #( \
  .PAYLD_T      ( chi_cb_txreq_flit_t      ), \
  .WIDTH        ( TXREQ_CPU_FLIT_WIDTH ), \
  .SKID_DEPTH   ( 2    ), \
  .SYS_CHI      ( 1'b0 ))

`define PERSEUS_CB_CPU_SYNC_CHI_TXRSP_PARAM_INST #( \
  .PAYLD_T      ( chi_cb_txrsp_flit_t), \
  .WIDTH        ( TXRSP_CPU_FLIT_WIDTH ), \
  .SKID_DEPTH   ( 2    ), \
  .SYS_CHI      ( 1'b0 ))

`define PERSEUS_CB_CPU_SYNC_CHI_TXDAT_PARAM_INST #( \
  .PAYLD_T  (chi_cb_txdat_flit_t), \
  .WIDTH        ( TXDAT_CPU_FLIT_WIDTH ), \
  .SKID_DEPTH   ( 2    ), \
  .SYS_CHI      ( 1'b0 ))

`define PERSEUS_CB_CPU_SYNC_CHI_RXSNP_PARAM_INST #( \
  .PAYLD_T    (chi_cb_rxsnp_flit_t), \
  .WIDTH      ( RXSNP_CPU_FLIT_WIDTH ), \
  .SKID_DEPTH ( 3    ), \
  .SYS_CHI    ( 1'b1 ))

`define PERSEUS_CB_CPU_SYNC_CHI_RXRSP_PARAM_INST #( \
  .PAYLD_T    (chi_cb_rxrsp_flit_t), \
  .WIDTH      ( RXRSP_CPU_FLIT_WIDTH ), \
  .SKID_DEPTH ( 3    ), \
  .SYS_CHI    ( 1'b1 ))

`define PERSEUS_CB_CPU_SYNC_CHI_RXDAT_PARAM_INST #( \
  .PAYLD_T    (chi_cb_rxdat_flit_t), \
  .WIDTH      ( RXDAT_CPU_FLIT_WIDTH ), \
  .SKID_DEPTH ( 3 ), \
  .SYS_CHI    ( 1'b1 ))


`define PERSEUS_CB_SYS_CHI_CHANNEL_ASYNC_TXREQ_PARAM_INST #( \
  .PAYLD_T       ( chi_cb_txreq_flit_t     ) ,\
  .OPCODE_T      ( chi_req_opcode_t     ) ,\
  .INPUT_WIDTH   ( TXREQ_CPU_FLIT_WIDTH ) ,\
  .OUTPUT_WIDTH  ( TXREQ_CPU_FLIT_WIDTH ) ,\
  .DEPTH         ( TXREQ_FIFO_DEPTH     ) ,\
  .MAX_CREDITS   ( 0                    ) ,\
  .SYNC_LEVELS   ( SYS_SYNC_LEVELS      ) ,\
  .CPU_DOMAIN    ( 0                    ) ,\
  .SYS_CHI       ( 1                    ) ,\
  .DOUBLE_PUMPED ( DOUBLE_PUMPED        ) ,\
  .WPTR_RCG      ( 0                    )  )

`define PERSEUS_CB_SYS_CHI_CHANNEL_ASYNC_TXRSP_PARAM_INST # ( \
  .PAYLD_T       ( chi_cb_txrsp_flit_t     ) ,\
  .OPCODE_T      ( chi_rsp_opcode_t     ) ,\
  .INPUT_WIDTH   ( TXRSP_CPU_FLIT_WIDTH ) ,\
  .OUTPUT_WIDTH  ( TXRSP_CPU_FLIT_WIDTH ) ,\
  .DEPTH         ( TXRSP_FIFO_DEPTH     ) ,\
  .MAX_CREDITS   ( 0                    ) ,\
  .SYNC_LEVELS   ( SYS_SYNC_LEVELS      ) ,\
  .CPU_DOMAIN    ( 0                    ) ,\
  .SYS_CHI       ( 1                    ) ,\
  .DOUBLE_PUMPED ( 0                    ) ,\
  .WPTR_RCG      ( 0                    )  )

`define PERSEUS_CB_SYS_CHI_CHANNEL_ASYNC_TXDAT_PARAM_INST # ( \
  .PAYLD_T       ( chi_cb_txdat_flit_t     ) ,\
  .OPCODE_T      ( chi_dat_opcode_t     ) ,\
  .INPUT_WIDTH   ( TXDAT_CPU_FLIT_WIDTH ) ,\
  .OUTPUT_WIDTH  ( TXDAT_CPU_FLIT_WIDTH ) ,\
  .DEPTH         ( TXDAT_FIFO_DEPTH     ) ,\
  .MAX_CREDITS   ( 0                    ) ,\
  .SYNC_LEVELS   ( SYS_SYNC_LEVELS      ) ,\
  .CPU_DOMAIN    ( 0                    ) ,\
  .SYS_CHI       ( 1                    ) ,\
  .DOUBLE_PUMPED ( DOUBLE_PUMPED        ) ,\
  .WPTR_RCG      ( 0                    )  )

`define PERSEUS_CB_SYS_CHI_CHANNEL_ASYNC_RXSNP_PARAM_INST # ( \
  .PAYLD_T       ( chi_cb_rxsnp_flit_t     ) ,\
  .INPUT_WIDTH   ( RXSNP_CPU_FLIT_WIDTH ) ,\
  .OUTPUT_WIDTH  ( RXSNP_CPU_FLIT_WIDTH ) ,\
  .DEPTH         ( RXSNP_FIFO_DEPTH     ) ,\
  .SKID_DEPTH    ( RXSNP_SKID_DEPTH     ) ,\
  .SYNC_LEVELS   ( SYS_SYNC_LEVELS      ) ,\
  .CPU_DOMAIN    ( 0                    ) ,\
  .SYS_CHI       ( 1                    ) ,\
  .DOUBLE_PUMPED ( 0                    )  )

`define PERSEUS_CB_SYS_CHI_CHANNEL_ASYNC_RXRSP_PARAM_INST # ( \
  .PAYLD_T       ( chi_cb_rxrsp_flit_t     ) ,\
  .INPUT_WIDTH   ( RXRSP_CPU_FLIT_WIDTH ) ,\
  .OUTPUT_WIDTH  ( RXRSP_INT_FLIT_WIDTH ) ,\
  .DEPTH         ( RXRSP_FIFO_DEPTH     ) ,\
  .SKID_DEPTH    ( RXRSP_SKID_DEPTH     ) ,\
  .SYNC_LEVELS   ( SYS_SYNC_LEVELS      ) ,\
  .CPU_DOMAIN    ( 0                    ) ,\
  .SYS_CHI       ( 1                    ) ,\
  .DOUBLE_PUMPED ( DOUBLE_PUMPED        )  )

`define PERSEUS_CB_SYS_CHI_CHANNEL_ASYNC_RXDAT_PARAM_INST #( \
  .PAYLD_T       ( chi_cb_rxdat_flit_t     ) ,\
  .INPUT_WIDTH   ( RXDAT_CPU_FLIT_WIDTH ) ,\
  .OUTPUT_WIDTH  ( RXDAT_INT_FLIT_WIDTH ) ,\
  .DEPTH         ( RXDAT_FIFO_DEPTH     ) ,\
  .SKID_DEPTH    ( RXDAT_SKID_DEPTH     ) ,\
  .SYNC_LEVELS   ( SYS_SYNC_LEVELS      ) ,\
  .CPU_DOMAIN    ( 0                    ) ,\
  .SYS_CHI       ( 1                    ) ,\
  .DOUBLE_PUMPED ( DOUBLE_PUMPED        )  )


`define PERSEUS_CB_ASYNC_SYS_CHI_IN_PARAM_INST #( \
  .PAYLD_T       ( PAYLD_T       ) , \
  .INPUT_WIDTH   ( INPUT_WIDTH   ) , \
  .OUTPUT_WIDTH  ( OUTPUT_WIDTH  ) , \
  .SKID_DEPTH    ( SKID_DEPTH    ) , \
  .SYS_CHI       ( 1'b1          ) , \
  .DOUBLE_PUMPED ( DOUBLE_PUMPED ))

`define PERSEUS_CB_ASYNC_CPU_CHI_IN_PARAM_INST #( \
  .INPUT_WIDTH   ( INPUT_WIDTH   ) , \
  .OUTPUT_WIDTH  ( OUTPUT_WIDTH  ) , \
  .SKID_DEPTH    ( SKID_DEPTH    ) , \
  .SYS_CHI       ( 1'b0          ) , \
  .DOUBLE_PUMPED ( DOUBLE_PUMPED ))

`define PERSEUS_CB_ASYNC_TX_CHI_PARAM_INST #( \
  .WIDTH         ( OUTPUT_WIDTH  ) , \
  .DEPTH         ( DEPTH         ) , \
  .SYNC_LEVELS   ( SYNC_LEVELS   ) , \
  .CPU_DOMAIN    ( CPU_DOMAIN    ) , \
  .DOUBLE_PUMPED ( DOUBLE_PUMPED ))

`define PERSEUS_CB_ASYNC_RX_CHI_PARAM_INST #( \
  .WIDTH         ( INPUT_WIDTH   ) , \
  .DEPTH         ( DEPTH         ) , \
  .SYNC_LEVELS   ( SYNC_LEVELS   ) , \
  .CPU_DOMAIN    ( CPU_DOMAIN    ) , \
  .DOUBLE_PUMPED ( DOUBLE_PUMPED ))

`define PERSEUS_CB_ASYNC_CHI_OUT_PARAM_INST #( \
  .PAYLD_T          ( PAYLD_T          ) , \
  .OPCODE_T         ( OPCODE_T         ) , \
  .INPUT_WIDTH      ( INPUT_WIDTH      ) , \
  .OUTPUT_WIDTH     ( OUTPUT_WIDTH     ) , \
  .MAX_CREDITS      ( MAX_CREDITS      ) , \
  .SYS_CHI          ( SYS_CHI          ) , \
  .DOUBLE_PUMPED_TX ( DOUBLE_PUMPED_TX ) , \
  .CPU_DOMAIN       ( CPU_DOMAIN       ) )

`define PERSEUS_CB_CPU_ATB_PARAM_INST #( \
  .PERSEUS_CB_ATB_DATA_WIDTH  (`PERSEUS_CB_ATB_DATA_WIDTH ),\
  .PERSEUS_CB_ATB_BYTES_WIDTH (`PERSEUS_CB_ATB_BYTES_WIDTH),\
  .PERSEUS_CB_ATB_ID_WIDTH    (`PERSEUS_CB_ATB_ID_WIDTH   ),\
  .PERSEUS_CB_ATB_FIFO_WIDTH  (`PERSEUS_CB_ATB_FIFO_WIDTH ),\
  .PERSEUS_CB_ATB_FIFO_DEPTH  (`PERSEUS_CB_ATB_FIFO_DEPTH ),\
  .CPU_SYNC_LEVELS (CPU_SYNC_LEVELS))

`define PERSEUS_CB_SYS_ATB_PARAM_INST #( \
  .PERSEUS_CB_ATB_DATA_WIDTH  (`PERSEUS_CB_ATB_DATA_WIDTH ),\
  .PERSEUS_CB_ATB_BYTES_WIDTH (`PERSEUS_CB_ATB_BYTES_WIDTH),\
  .PERSEUS_CB_ATB_ID_WIDTH    (`PERSEUS_CB_ATB_ID_WIDTH   ),\
  .PERSEUS_CB_ATB_FIFO_WIDTH  (`PERSEUS_CB_ATB_FIFO_WIDTH ),\
  .PERSEUS_CB_ATB_FIFO_DEPTH  (`PERSEUS_CB_ATB_FIFO_DEPTH ),\
  .SYS_SYNC_LEVELS (SYS_SYNC_LEVELS))

`define PERSEUS_CB_ASYNC_TX_PARAM_INST #( \
  .WIDTH(WIDTH), \
  .DEPTH(DEPTH), \
  .SYNC_LEVELS(SYNC_LEVELS), \
  .CPU_DOMAIN (CPU_DOMAIN), \
  .DOUBLE_PUMPED(0))

`define PERSEUS_CB_ASYNC_RX_PARAM_INST #( \
  .WIDTH(WIDTH), \
  .DEPTH(DEPTH), \
  .SYNC_LEVELS(SYNC_LEVELS), \
  .CPU_DOMAIN (CPU_DOMAIN), \
  .DOUBLE_PUMPED(0))

`define PERSEUS_CB_ASYNC_AXI_IN_PARAM_INST #( \
  .WIDTH(WIDTH))

`define PERSEUS_CB_ASYNC_AXI_OUT_PARAM_INST #( \
  .WIDTH(WIDTH))

`else

`undef PERSEUS_CB_TXREQ_FIFO_DEPTH
`undef PERSEUS_CB_TXRSP_FIFO_DEPTH
`undef PERSEUS_CB_TXDAT_FIFO_DEPTH
`undef PERSEUS_CB_RXSNP_FIFO_DEPTH
`undef PERSEUS_CB_RXRSP_FIFO_DEPTH
`undef PERSEUS_CB_RXDAT_FIFO_DEPTH
`undef PERSEUS_CB_AXI_STREAM_FIFO_DEPTH
`undef PERSEUS_CB_AXI_CHANNEL_ASYNC_TX_PARAM_DECL
`undef PERSEUS_CB_AXI_CHANNEL_ASYNC_RX_PARAM_DECL
`undef PERSEUS_CB_ASYNC_AXI_OUT_PARAM_DECL
`undef PERSEUS_CB_ASYNC_AXI_IN_PARAM_DECL
`undef PERSEUS_CB_ASYNC_AXI_IN_PARAM_INST
`undef PERSEUS_CB_ASYNC_AXI_OUT_PARAM_INST
`undef PERSEUS_CB_ASYNC_TX_PARAM_INST
`undef PERSEUS_CB_ASYNC_RX_PARAM_INST
`undef PERSEUS_CB_ATB_FIFO_DEPTH
`undef PERSEUS_CB_CPU_ATB_PARAM_DECL
`undef PERSEUS_CB_SYS_ATB_PARAM_DECL
`undef PERSEUS_CB_ATB_DATA_WIDTH
`undef PERSEUS_CB_ATB_BYTES_WIDTH
`undef PERSEUS_CB_ATB_ID_WIDTH
`undef PERSEUS_CB_ATB_FIFO_WIDTH
`undef PERSEUS_CB_CPU_ATB_PARAM_INST
`undef PERSEUS_CB_SYS_ATB_PARAM_INST
`undef PERSEUS_CB_ASYNC_CHI_OUT_PARAM_DECL
`undef PERSEUS_CB_ASYNC_CHI_OUT_PARAM_INST
`undef PERSEUS_CB_ASYNC_CPU_CHI_IN_PARAM_DECL
`undef PERSEUS_CB_ASYNC_CPU_CHI_IN_PARAM_INST
`undef PERSEUS_CB_ASYNC_RX_CHI_PARAM_INST
`undef PERSEUS_CB_ASYNC_RX_PARAM_DECL
`undef PERSEUS_CB_ASYNC_SYS_CHI_IN_PARAM_DECL
`undef PERSEUS_CB_ASYNC_SYS_CHI_IN_PARAM_INST
`undef PERSEUS_CB_ASYNC_TX_CHI_PARAM_INST
`undef PERSEUS_CB_ASYNC_TX_PARAM_DECL
`undef PERSEUS_CB_ASYNC_CPU_PWRCTL_PARAM_DECL
`undef PERSEUS_CB_ASYNC_SYS_PWRCTL_PARAM_DECL
`undef PERSEUS_CB_ASYNC_TX_PWRDN_PARAM_DECL
`undef PERSEUS_CB_ASYNC_RX_PWRDN_PARAM_DECL
`undef PERSEUS_CB_CHI_CHANNEL_ASYNC_RX_PARAM_DECL
`undef PERSEUS_CB_CHI_CHANNEL_ASYNC_TX_PARAM_DECL
`undef PERSEUS_CB_CPU_CHI_CHANNEL_ASYNC_RXDAT_PARAM_INST
`undef PERSEUS_CB_CPU_CHI_CHANNEL_ASYNC_RXRSP_PARAM_INST
`undef PERSEUS_CB_CPU_CHI_CHANNEL_ASYNC_RXSNP_PARAM_INST
`undef PERSEUS_CB_CPU_CHI_CHANNEL_ASYNC_TXDAT_PARAM_INST
`undef PERSEUS_CB_CPU_CHI_CHANNEL_ASYNC_TXREQ_PARAM_INST
`undef PERSEUS_CB_CPU_CHI_CHANNEL_ASYNC_TXRSP_PARAM_INST
`undef PERSEUS_CB_CPU_CHI_PARAM_DECL
`undef PERSEUS_CB_CPU_CHI_PARAM_INST
`undef PERSEUS_CB_CPU_PARAM_DECL
`undef PERSEUS_CB_CPU_PARAM_INST
`undef PERSEUS_CB_CPU_SYNC_CHI_RXDAT_PARAM_INST
`undef PERSEUS_CB_CPU_SYNC_CHI_RXRSP_PARAM_INST
`undef PERSEUS_CB_CPU_SYNC_CHI_RXSNP_PARAM_INST
`undef PERSEUS_CB_CPU_SYNC_CHI_TXDAT_PARAM_INST
`undef PERSEUS_CB_CPU_SYNC_CHI_TXREQ_PARAM_INST
`undef PERSEUS_CB_CPU_SYNC_CHI_TXRSP_PARAM_INST
`undef PERSEUS_CB_SYNC_CHI_PARAM_DECL
`undef PERSEUS_CB_SYS_CHI_CHANNEL_ASYNC_RXDAT_PARAM_INST
`undef PERSEUS_CB_SYS_CHI_CHANNEL_ASYNC_RXRSP_PARAM_INST
`undef PERSEUS_CB_SYS_CHI_CHANNEL_ASYNC_RXSNP_PARAM_INST
`undef PERSEUS_CB_SYS_CHI_CHANNEL_ASYNC_TXDAT_PARAM_INST
`undef PERSEUS_CB_SYS_CHI_CHANNEL_ASYNC_TXREQ_PARAM_INST
`undef PERSEUS_CB_SYS_CHI_CHANNEL_ASYNC_TXRSP_PARAM_INST
`undef PERSEUS_CB_SKID_FIFO_PARAM_DECL
`undef PERSEUS_CB_SYS_CHI_PARAM_DECL
`undef PERSEUS_CB_SYS_CHI_PARAM_INST
`undef PERSEUS_CB_SYS_PARAM_DECL
`undef PERSEUS_CB_SYS_PARAM_INST

`endif
