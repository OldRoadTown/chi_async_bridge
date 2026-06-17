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

module perseus_cb_cpu
  import perseus_cb_pkg::*;
  import perseus_cb_chi_pkg::*;
  `PERSEUS_CB_CPU_PARAM_DECL
  (
  input  wire logic                     complexclk ,       
  input  wire logic [NUM_CMPXCORES-1:0] sys_cpu_clk,       
  input  wire logic                     sys_cpu_sharedclk, 

  input  wire logic                     sys_cpu_sharedvpuclk, 

  output      logic [NUM_CMPXCORES-1:0] coreclk,           

  output      logic [NUM_CMPXCORES-1:0] warmreset_n,       
  output      logic [NUM_CMPXCORES-1:0] dbgreset_n ,       

  output      logic                     sharedclk,         
  output      logic                     sharedwarmreset_n, 
  output      logic                     shareddbgreset_n,  

  output      logic                     sharedvpuclk,      
  output      logic                     sharedvpureset_n,  

  input  wire logic [NUM_CMPXCORES-1:0] sys_cpu_ncomplexporeset,
  input  wire logic [NUM_CMPXCORES-1:0] sys_cpu_ncomplexreset  ,
  input  wire logic                     sys_cpu_nsharedporeset,
  input  wire logic                     sys_cpu_nsharedreset  ,
  input  wire logic                     sys_cpu_nvpureset  ,


  output      logic                     cb_dftcgen,             
  output      logic                     cb_dftrstdisable,       
  output      logic                     cb_dftramhold,          
  output      logic                     cb_dftmcphold,          
  output      logic                     cb_dftholddisable,      
  output      logic                     cb_dftstretchclkbypass, 

  input  wire logic                     sys_cpu_dftcgen,
  input  wire logic [1:0]               sys_cpu_dftrstdisable,
  input  wire logic                     sys_cpu_dftcoreclkdisable,
  input  wire logic                     sys_cpu_dftramhold,
  input  wire logic                     sys_cpu_dftmcphold,
  input  wire logic                     sys_cpu_dftholddisable,
  input  wire logic                     sys_cpu_dftstretchclkbypass,

  output      logic                     cb_mbistreq,       
  input  wire logic                     sys_cpu_nmbistreset,
  input  wire logic                     sys_cpu_mbistreq,

  input  wire logic [NUM_CMPXPES-1:0]   cpu_wfireq  ,      
  input  wire logic [NUM_CMPXPES-1:0]   cpu_wfereq  ,      
  input  wire logic [NUM_CMPXPES-1:0]   cpu_wfxwake ,      
  output      logic [NUM_CMPXPES-1:0]   cb_wfiack   ,      
  output      logic [NUM_CMPXPES-1:0]   cb_wfeack   ,      

  input  wire logic [NUM_CMPXCORES-1:0] cpu_intfidle,      
  input  wire logic [NUM_CMPXCORES-1:0] cpu_dbgidle ,      

  input  wire logic [NUM_CMPXPES-1:0]   cpu_warmrstreq,    
  input  wire logic [NUM_CMPXPES-1:0]   cpu_dbgnopwrdwn,   

  output      logic [NUM_CMPXCORES-1:0] cb_wfxqreqn    ,   
  input  wire logic [NUM_CMPXCORES-1:0] cpu_wfxqacceptn,   
  input  wire logic [NUM_CMPXCORES-1:0] cpu_wfxqdeny,      
  output      logic [NUM_CMPXPES-1:0]   cb_thread_nwarmrst,      
  output      logic [NUM_CMPXPES-1:0]   cb_thread_pwrdwn_status, 

  input  wire logic                     cpu_sharedintfidle,     
  input  wire logic                     cpu_shareddbgidle ,     

  output      logic [NUM_CMPXCORES-1:0] cb_flcore_preq,         
  output      logic [NUM_CMPXCORES-1:0] cb_flcore_pstate,       
  input  wire logic [NUM_CMPXCORES-1:0] cpu_flcore_paccept,     

  output      logic                     cb_sharedflcore_preq,    
  output      logic                     cb_sharedflcore_pstate,  
  input  wire logic                     cpu_sharedflcore_paccept,

  input  wire logic                     sys_cpu_discacheinvld,  
  output      logic                     cb_discacheinvld,       

  output      logic                     cb_vpuqreqn,            
  input  wire logic                     cpu_vpuqacceptn,        
  input  wire logic                     cpu_vpuqdeny,           
  input  wire logic                     cpu_vpuqactive,         

  input  wire logic [NUM_CMPXCORES-1:0] sys_cpu_archcgen,
  input  wire logic                     sys_cpu_sharedarchcgen,

  output     logic  [NUM_CMPXCORES-1:0]     cpu_sys_idle_pdeny,
  output     logic  [NUM_CMPXCORES-1:0]     cpu_sys_idle_paccept,
  input wire logic  [NUM_CMPXCORES-1:0]     sys_cpu_idle_preq,
  input wire logic  [NUM_CMPXCORES*5-1:0]   sys_cpu_idle_pstate,

  output     logic  [NUM_CMPXCORES-1:0]     cpu_sys_idle_pactive_run,
  output     logic  [NUM_CMPXCORES-1:0]     cpu_sys_idle_pactive_warmrst,
  output     logic  [NUM_CMPXCORES-1:0]     cpu_sys_idle_dbgnopwrdwn,
  output     logic  [NUM_CMPXPES-1:0]       cpu_sys_idle_wfireqn,
  output     logic  [NUM_CMPXPES-1:0]       cpu_sys_idle_wfereq,
  output     logic  [NUM_CMPXCORES-1:0]     cpu_sys_wfx_qstate_run,
  output     logic  [NUM_CMPXCORES-1:0]     cpu_sys_wfx_qstate_run_ns,

  output      logic [NUM_CMPXPES-1:0]   cpu_sys_timer_reset_reqn,
  input  wire logic [NUM_CMPXPES-1:0]   sys_cpu_timer_reset_ackn,


  output      logic                     cpu_sys_vpu_qaccept,
  output      logic                     cpu_sys_vpu_qdeny,
  input  wire logic                     sys_cpu_vpu_qreq,
  output      logic                     cpu_sys_vpu_qactive_req,
  input  wire logic                     sys_cpu_vpu_qactive_ack,

  input  wire logic [NUM_CMPXCORES-1:0] sys_cpu_warmreset_wfxwake,
  output      logic [NUM_CMPXCORES-1:0] cpu_sys_reset_sync_done,
  output      logic                     cpu_sys_sharedreset_sync_done,
  output      logic                     cpu_sys_vpureset_sync_done,

  input  wire logic [NUM_CMPXCORES-1:0] sys_cpu_idle_reset_req,
  output      logic [NUM_CMPXCORES-1:0] cpu_sys_idle_reset_ack,


  output      logic [NUM_CMPXCORES-1:0] cb_eladisable,
  output      logic [NUM_CMPXCORES-1:0] cb_spiden    , 
  output      logic [NUM_CMPXCORES-1:0] cb_dbgen     , 
  output      logic [NUM_CMPXPES-1:0]   cb_nvirq     , 
  output      logic [NUM_CMPXPES-1:0]   cb_nvfiq     , 
  output      logic [NUM_CMPXPES-1:0]   cb_nirq      , 
  output      logic [NUM_CMPXPES-1:0]   cb_nfiq      , 

  input  wire logic [NUM_CMPXCORES-1:0] cpu_ncoreerrirq_i     , 
  input  wire logic [NUM_CMPXCORES-1:0] cpu_ncorefaultirq_i   , 
  input  wire logic                     cpu_ncomplexerrirq_i  , 
  input  wire logic                     cpu_ncomplexfaultirq_i, 

  output      logic [NUM_CMPXCORES-1:0] cpu_sys_coreerrirq_o     , 
  output      logic [NUM_CMPXCORES-1:0] cpu_sys_corefaultirq_o   , 
  output      logic                     cpu_sys_complexerrirq_o  , 
  output      logic                     cpu_sys_complexfaultirq_o, 

  input  wire logic [NUM_CMPXPES-1:0]   cpu_ntrbirq     , 
  input  wire logic [NUM_CMPXPES-1:0]   cpu_npmbirq     , 
  input  wire logic [NUM_CMPXPES-1:0]   cpu_ncommirq    , 
  input  wire logic [NUM_CMPXPES-1:0]   cpu_npmuirq     , 
  input  wire logic [NUM_CMPXPES-1:0]   cpu_nvcpumntirq , 

  output      logic [NUM_CMPXCORES-1:0]      cb_dispblk,
  output      logic [(NUM_CMPXCORES*4)-1:0]  cb_pdpstate,
  output      logic [(NUM_CMPXCORES*2)-1:0]  cb_mpmmstate,
  output      logic [NUM_CMPXCORES-1:0]      cb_mpmmen,

  output      logic [NUM_CMPXPES-1:0] cb_eventi ,           
  input  wire logic [NUM_CMPXPES-1:0] cpu_evento,           
  input  wire logic [NUM_CMPXPES-1:0] cpu_eventstrmdisable, 

  input  wire logic [NUM_CMPXPES-1:0] sys_cpu_eventi_req,
  output      logic [NUM_CMPXPES-1:0] cpu_sys_eventi_ack,

  output      logic                   cpu_sys_evento_req,
  input  wire logic                   sys_cpu_evento_ack,

  output      logic                   cpu_sys_event_powerdown_qreqn,
  input  wire logic                   sys_cpu_event_powerdown_qacceptn,

  output      logic [NUM_CMPXPES-1:0] cpu_sys_eventstrmdisable,

  input  wire logic [NUM_CMPXPES-1:0] cpu_coreinstrret, 
  output      logic [NUM_CMPXPES-1:0] cpu_sys_coreinstrret_req,
  input  wire logic [NUM_CMPXPES-1:0] sys_cpu_coreinstrret_ack,

  output      logic                   cpu_sys_elastopclock, 
  input  wire logic                   cpu_elastopclock    , 

  output      logic [SPCNT_WIDTH-1:0] cb_spcnt,    
  output      logic                   cb_spcntpct, 
  output      logic                   cb_spcnten,  

  output      logic [NUM_CMPXCORES-1:0] cb_pmusnapshotreq ,    
  input  wire logic [NUM_CMPXCORES-1:0] cpu_pmusnapshotack,    

  input  wire logic sys_cpu_chi_clk_qactive_i,
  output      logic cpu_sys_chi_clk_qactive_o,

  input  wire logic cpu_txsactivem0_i, 

  input  wire logic                               cpu_txreq0flitpendm0_i, 
  input  wire logic                               cpu_txreq0flitvm0_i,    
  input  wire logic [TXREQ_CPU_FLIT_WIDTH-1:0]    cpu_txreq0flitm0_i,     
  output      logic                               cb_txreq0lcrdvm0_o,     

  input  wire logic                               cpu_txrsp0flitpendm0_i, 
  input  wire logic                               cpu_txrsp0flitvm0_i,    
  input  wire logic [TXRSP_CPU_FLIT_WIDTH-1:0]    cpu_txrsp0flitm0_i,     
  output      logic                               cb_txrsp0lcrdvm0_o,     

  input  wire logic                               cpu_txdat0flitpendm0_i, 
  input  wire logic                               cpu_txdat0flitvm0_i,    
  input  wire logic [TXDAT_CPU_FLIT_WIDTH-1:0]    cpu_txdat0flitm0_i,     
  output      logic                               cb_txdat0lcrdvm0_o,     

  output      logic                               cb_rxsnp0flitpendm0_o,  
  output      logic                               cb_rxsnp0flitvm0_o,     
  output      logic [RXSNP_CPU_FLIT_WIDTH-1:0]    cb_rxsnp0flitm0_o,      
  input  wire logic                               cpu_rxsnp0lcrdvm0_i,    

  output      logic                               cb_rxrsp0flitpendm0_o, 
  output      logic                               cb_rxrsp0flitvm0_o,    
  output      logic [RXRSP_CPU_FLIT_WIDTH-1:0]    cb_rxrsp0flitm0_o,     
  input  wire logic                               cpu_rxrsp0lcrdvm0_i,   

  output      logic                               cb_rxrsp1flitpendm0_o, 
  output      logic                               cb_rxrsp1flitvm0_o,    
  output      logic [RXRSP_CPU_FLIT_WIDTH-1:0]    cb_rxrsp1flitm0_o,     
  input  wire logic                               cpu_rxrsp1lcrdvm0_i,   

  output      logic                               cb_rxdat0flitpendm0_o,  
  output      logic                               cb_rxdat0flitvm0_o,     
  output      logic [RXDAT_CPU_FLIT_WIDTH-1:0]    cb_rxdat0flitm0_o,      
  input  wire logic                               cpu_rxdat0lcrdvm0_i,    

  output      logic cpu_sys_chi_txsactivem0_o,
  input  wire logic sys_cpu_syscoackm0_i,
  output      logic cpu_sys_syscoreqm0_o,

  input  wire logic sys_cpu_chi_rxlinkactivereqm0_i,
  input  wire logic sys_cpu_chi_txlinkactiveackm0_i,
  output      logic cpu_sys_chi_txlinkactivereqm0_o,
  output      logic cpu_sys_chi_rxlinkactiveackm0_o,

  input  wire logic sys_cpu_chi_powerdown_qactivem0_i,

  output      logic cpu_sys_chi_powerdown_qreqnm0_o,    
  input  wire logic sys_cpu_chi_powerdown_qacceptnm0_i, 
  input  wire logic sys_cpu_chi_powerdown_qdenym0_i,

  input  wire logic sys_cpu_chi_fifo_ptr_reset_reqm0_i, 
  output      logic cpu_sys_chi_fifo_ptr_reset_ackm0_o,
  output      logic cpu_sys_chi_fifo_ptr_reset_reqm0_o, 
  input  wire logic sys_cpu_chi_fifo_ptr_reset_ackm0_i,

  output      logic [TXREQ_FIFO_DEPTH-1:0]                         cpu_sys_chi_txreq0_wptrm0_o,
  output      logic [TXREQ_FIFO_DEPTH*TXREQ_INT_FLIT_WIDTH-1:0]    cpu_sys_chi_txreq0_fifo_datam0_o,
  input  wire logic [TXREQ_FIFO_DEPTH-1:0]                         sys_cpu_chi_txreq0_rptrm0_i,

  output      logic [TXRSP_FIFO_DEPTH-1:0]                         cpu_sys_chi_txrsp0_wptrm0_o,
  output      logic [TXRSP_FIFO_DEPTH*TXRSP_INT_FLIT_WIDTH-1:0]    cpu_sys_chi_txrsp0_fifo_datam0_o,
  input  wire logic [TXRSP_FIFO_DEPTH-1:0]                         sys_cpu_chi_txrsp0_rptrm0_i,

  output      logic [TXDAT_FIFO_DEPTH-1:0]                         cpu_sys_chi_txdat0_wptrm0_o,
  output      logic [TXDAT_FIFO_DEPTH*TXDAT_INT_FLIT_WIDTH-1:0]    cpu_sys_chi_txdat0_fifo_datam0_o,
  input  wire logic [TXDAT_FIFO_DEPTH-1:0]                         sys_cpu_chi_txdat0_rptrm0_i,

  input  wire logic [RXSNP_FIFO_DEPTH-1:0]                         sys_cpu_chi_rxsnp0_wptrm0_i,
  input  wire logic [RXSNP_FIFO_DEPTH*RXSNP_INT_FLIT_WIDTH-1:0]    sys_cpu_chi_rxsnp0_fifo_datam0_i,
  output      logic [RXSNP_FIFO_DEPTH-1:0]                         cpu_sys_chi_rxsnp0_rptrm0_o,

  input  wire logic [RXRSP_FIFO_DEPTH-1:0]                         sys_cpu_chi_rxrsp0_wptrm0_i,
  input  wire logic [RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0]    sys_cpu_chi_rxrsp0_fifo_datam0_i,
  output      logic [RXRSP_FIFO_DEPTH-1:0]                         cpu_sys_chi_rxrsp0_rptrm0_o,

  input  wire logic [RXRSP_FIFO_DEPTH-1:0]                         sys_cpu_chi_rxrsp1_wptrm0_i,
  input  wire logic [RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0]    sys_cpu_chi_rxrsp1_fifo_datam0_i,
  output      logic [RXRSP_FIFO_DEPTH-1:0]                         cpu_sys_chi_rxrsp1_rptrm0_o,

  input  wire logic [RXDAT_FIFO_DEPTH-1:0]                         sys_cpu_chi_rxdat0_wptrm0_i,
  input  wire logic [RXDAT_FIFO_DEPTH*RXDAT_INT_FLIT_WIDTH-1:0]    sys_cpu_chi_rxdat0_fifo_datam0_i,
  output      logic [RXDAT_FIFO_DEPTH-1:0]                         cpu_sys_chi_rxdat0_rptrm0_o,

  output      logic                               cpu_sys_chi_txreq0flitpendm0_o,
  output      logic                               cpu_sys_chi_txreq0linkflitm0_o,
  output      logic                               cpu_sys_chi_txreq0flitvm0_o,
  output      logic [TXREQ_CPU_FLIT_WIDTH-1:0]    cpu_sys_chi_txreq0flitm0_o,
  input  wire logic                               sys_cpu_chi_txreq0lcrdvm0_i,

  output      logic                               cpu_sys_chi_txrsp0flitpendm0_o,
  output      logic                               cpu_sys_chi_txrsp0linkflitm0_o,
  output      logic                               cpu_sys_chi_txrsp0flitvm0_o,
  output      logic [TXRSP_CPU_FLIT_WIDTH-1:0]    cpu_sys_chi_txrsp0flitm0_o,
  input  wire logic                               sys_cpu_chi_txrsp0lcrdvm0_i,

  output      logic                               cpu_sys_chi_txdat0flitpendm0_o,
  output      logic                               cpu_sys_chi_txdat0linkflitm0_o,
  output      logic                               cpu_sys_chi_txdat0flitvm0_o,
  output      logic [TXDAT_CPU_FLIT_WIDTH-1:0]    cpu_sys_chi_txdat0flitm0_o,
  input  wire logic                               sys_cpu_chi_txdat0lcrdvm0_i,

  input  wire logic                               sys_cpu_chi_rxsnp0flitpendm0_i,
  input  wire logic                               sys_cpu_chi_rxsnp0linkflitm0_i,
  input  wire logic                               sys_cpu_chi_rxsnp0flitvm0_i,
  input  wire logic [RXSNP_CPU_FLIT_WIDTH-1:0]    sys_cpu_chi_rxsnp0flitm0_i,
  output      logic                               cpu_sys_chi_rxsnp0lcrdvm0_o,
  output      logic                               cpu_sys_chi_rxsnp0speclcrdvm0_o,

  input  wire logic                               sys_cpu_chi_rxrsp0flitpendm0_i,
  input  wire logic                               sys_cpu_chi_rxrsp0linkflitm0_i,
  input  wire logic                               sys_cpu_chi_rxrsp0flitvm0_i,
  input  wire logic [RXRSP_CPU_FLIT_WIDTH-1:0]    sys_cpu_chi_rxrsp0flitm0_i,
  output      logic                               cpu_sys_chi_rxrsp0lcrdvm0_o,
  output      logic                               cpu_sys_chi_rxrsp0speclcrdvm0_o,

  input  wire logic                               sys_cpu_chi_rxrsp1flitpendm0_i,
  input  wire logic                               sys_cpu_chi_rxrsp1linkflitm0_i,
  input  wire logic                               sys_cpu_chi_rxrsp1flitvm0_i,
  input  wire logic [RXRSP_CPU_FLIT_WIDTH-1:0]    sys_cpu_chi_rxrsp1flitm0_i,
  output      logic                               cpu_sys_chi_rxrsp1lcrdvm0_o,
  output      logic                               cpu_sys_chi_rxrsp1speclcrdvm0_o,

  input  wire logic                               sys_cpu_chi_rxdat0flitpendm0_i,
  input  wire logic                               sys_cpu_chi_rxdat0linkflitm0_i,
  input  wire logic                               sys_cpu_chi_rxdat0flitvm0_i,
  input  wire logic [RXDAT_CPU_FLIT_WIDTH-1:0]    sys_cpu_chi_rxdat0flitm0_i,
  output      logic                               cpu_sys_chi_rxdat0lcrdvm0_o,
  output      logic                               cpu_sys_chi_rxdat0speclcrdvm0_o,


  output      logic [63:0] cb_tsvalueb   , 
  output      logic        cb_tsvalueb_en, 

  output      logic                   cb_atready , 
  output      logic                   cb_afvalid , 
  input  wire logic [ATB_TDATA_W-1:0] cpu_atdata , 
  input  wire logic                   cpu_atvalid, 
  input  wire logic [ATB_BYTES_W-1:0] cpu_atbytes, 
  input  wire logic                   cpu_afready, 
  input  wire logic [ATB_ID_W-1:0]    cpu_atid   , 
  output      logic                   cb_syncreq , 

  input  wire logic        cpu_etmenabled,   

  output      logic [ATB_FIFO_DEPTH-1:0]                cpu_sys_atb_wptr,
  output      logic [ATB_FIFO_DEPTH*ATB_FIFO_WIDTH-1:0] cpu_sys_atb_fifo_data,
  input  wire logic [ATB_FIFO_DEPTH-1:0]                sys_cpu_atb_rptr,
  input  wire logic                                                sys_cpu_atb_flushreq,
  output      logic                                                cpu_sys_atb_flushack,
  output      logic                                                cpu_sys_atb_flushen,

  output      logic cpu_sys_atb_powerdown_qreqn   , 
  input  wire logic sys_cpu_atb_powerdown_qacceptn, 
  input  wire logic sys_cpu_atb_powerdown_qdeny   ,

  output      logic cpu_sys_atb_syncreq_ack,
  input  wire logic sys_cpu_atb_syncreq_req,

  output      logic cpu_sys_atb_clk_qactive,
  input  wire logic sys_cpu_atb_powerdown_qactive,
  output      logic cpu_sys_atb_fifo_ptr_reset_req,   
  input  wire logic sys_cpu_atb_fifo_ptr_reset_ack,


  input  wire logic                          cpu_cstvalid_i, 
  input  wire logic [TDATA_W-1:0]            cpu_cstdata_i , 
  input  wire logic                          cpu_cstlast_i , 
  input  wire logic [TUSER_W-1:0]            cpu_cstuser_i , 
  input  wire logic [PKTID_W+CPU_PEID_W-1:0] cpu_cstid_i   , 
  output      logic                          cb_cstready_o , 

  output      logic                          cb_sctvalid_o , 
  output      logic [TDATA_W-1:0]            cb_sctdata_o  , 
  output      logic                          cb_sctlast_o  , 
  output      logic [TUSER_W-1:0]            cb_sctuser_o  , 
  output      logic [PKTID_W+CPU_PEID_W-1:0] cb_sctid_o    , 
  input  wire logic                          cpu_sctready_i, 

  output      logic                    [AXI_STREAM_FIFO_DEPTH-1:0] cpu_sys_axistream_cs_wptr,
  output      logic [(AXI_STREAM_PAYLD_W*AXI_STREAM_FIFO_DEPTH-1):0] cpu_sys_axistream_cs_fifo_data,
  input  wire logic                    [AXI_STREAM_FIFO_DEPTH-1:0] sys_cpu_axistream_cs_rptr,

  input  wire logic                    [AXI_STREAM_FIFO_DEPTH-1:0] sys_cpu_axistream_sc_wptr,
  input  wire logic [(AXI_STREAM_PAYLD_W*AXI_STREAM_FIFO_DEPTH-1):0] sys_cpu_axistream_sc_fifo_data,
  output      logic                    [AXI_STREAM_FIFO_DEPTH-1:0] cpu_sys_axistream_sc_rptr,

  output      logic           cpu_sys_axistream_powerdown_qreqn,    
  input  wire logic           sys_cpu_axistream_powerdown_qacceptn, 
  input  wire logic           sys_cpu_axistream_powerdown_qdeny,
  input  wire logic           sys_cpu_axistream_powerdown_qactive,

  output      logic           cpu_sys_axistream_clk_qactive,
  input  wire logic           sys_cpu_axistream_clk_qactive,

  input  wire logic           sys_cpu_axistream_fifo_ptr_reset_req, 
  output      logic           cpu_sys_axistream_fifo_ptr_reset_ack,
  output      logic           cpu_sys_axistream_fifo_ptr_reset_req, 
  input  wire logic           sys_cpu_axistream_fifo_ptr_reset_ack,

  input  wire logic                 sys_cpu_timestamp_req     ,
  input  wire logic [63:0]          sys_cpu_timestamp_payload ,
  output      logic                 cpu_sys_timestamp_ack     ,

  input  wire logic                 sys_cpu_spcnt_req     ,
  input  wire logic [SPCNT_WIDTH:0] sys_cpu_spcnt_payload ,
  output      logic                 cpu_sys_spcnt_ack     ,

  output      logic                 cpu_sys_timestamp_powerdown_qreqn,
  input  wire logic                 sys_cpu_timestamp_powerdown_qacceptn
);

  localparam NUM_THREADS = NUM_CMPXCORES/NUM_CMPXPES;

  logic [NUM_CMPXCORES-1:0] crg_warmreset_wfxwake;
  logic atb_clk_qacceptn;
  logic atb_clk_qactive;
  logic atb_clk_qdeny;
  logic atb_clk_qreqn;
  logic atb_cpu_powerdown_qacceptn;
  logic atb_cpu_powerdown_qactive;
  logic atb_cpu_powerdown_qdeny;
  logic atb_cpu_powerdown_qreqn;
  logic atb_sys_powerdown_qacceptn;
  logic atb_sys_powerdown_qactive;
  logic atb_sys_powerdown_qdeny;
  logic atb_sys_powerdown_qreqn;
  logic crg_mbistreq;
  logic dftcgen;
  logic event_clk_qacceptn;
  logic event_clk_qactive;
  logic event_clk_qdeny;
  logic event_clk_qreqn;
  logic event_powerdown_qacceptn;
  logic event_powerdown_qactive;
  logic event_powerdown_qdeny;
  logic event_powerdown_qreqn;
  logic [NUM_CMPXCORES-1:0] event_mst_qactive;
  logic force_rcg_enable;
  logic idle_atb_wfxreq;
  logic poreset_n;
  logic reset_n;
  logic timestamp_clk_qacceptn;
  logic timestamp_clk_qactive;
  logic timestamp_clk_qdeny;
  logic timestamp_clk_qreqn;
  logic timestamp_powerdown_qacceptn;
  logic timestamp_powerdown_qactive;
  logic timestamp_powerdown_qdeny;
  logic timestamp_powerdown_qreqn;

  logic cpu_sys_syscoreq             ;

  logic chi_clk_qacceptn             ;
  logic chi_clk_qactive              ;
  logic chi_clk_qdeny                ;
  logic chi_clk_qreqn                ;
  logic chi_cpu_powerdown_qacceptn   ;
  logic chi_cpu_powerdown_qactive    ;
  logic chi_cpu_powerdown_qdeny      ;
  logic chi_cpu_powerdown_qreqn      ;
  logic chi_sys_powerdown_qacceptn   ;
  logic chi_sys_powerdown_qactive    ;
  logic chi_sys_powerdown_qdeny      ;
  logic chi_sys_powerdown_qreqn      ;
  logic idle_sysclk_req              ;
  logic idle_syscoh_handshake        ;

  logic chi_clk_qacceptnm0           ;
  logic chi_clk_qactivem0            ;
  logic chi_clk_qdenym0              ;
  logic chi_clk_qreqnm0              ;
  logic chi_cpu_powerdown_qacceptnm0 ;
  logic chi_cpu_powerdown_qactivem0  ;
  logic chi_cpu_powerdown_qdenym0    ;
  logic chi_cpu_powerdown_qreqnm0    ;
  logic chi_sys_powerdown_qacceptnm0 ;
  logic chi_sys_powerdown_qactivem0  ;
  logic chi_sys_powerdown_qdenym0    ;
  logic chi_sys_powerdown_qreqnm0    ;
  logic cpu_sys_chi_clk_qactivem0    ;
  logic idle_sysclk_reqm0            ;
  logic idle_syscoh_handshakem0      ;

  logic chi_clk_qacceptnm1           ;
  logic chi_clk_qactivem1            ;
  logic chi_clk_qdenym1              ;
  logic chi_clk_qreqnm1              ;
  logic chi_cpu_powerdown_qacceptnm1 ;
  logic chi_cpu_powerdown_qactivem1  ;
  logic chi_cpu_powerdown_qdenym1    ;
  logic chi_cpu_powerdown_qreqnm1    ;
  logic chi_sys_powerdown_qacceptnm1 ;
  logic chi_sys_powerdown_qactivem1  ;
  logic chi_sys_powerdown_qdenym1    ;
  logic chi_sys_powerdown_qreqnm1    ;
  logic cpu_sys_chi_clk_qactivem1    ;
  logic idle_sysclk_reqm1            ;
  logic idle_syscoh_handshakem1      ;

  xpt_axi_payld_t cpu_cs_payld_i;
  xpt_axi_payld_t cb_sc_payld_o ;

  logic axistream_clk_qacceptn;
  logic axistream_clk_qactive ;
  logic axistream_clk_qdeny   ;
  logic axistream_clk_qreqn   ;
  logic axistream_powerdown_qacceptn;
  logic axistream_powerdown_qactive ;
  logic axistream_powerdown_qdeny   ;
  logic axistream_powerdown_qreqn   ;
  logic axistream_sys_powerdown_qacceptn;
  logic axistream_sys_powerdown_qactive ;
  logic axistream_sys_powerdown_qdeny   ;
  logic axistream_sys_powerdown_qreqn   ;
  logic axistream_cpu_powerdown_qreqn   ;
  logic axistream_cpu_powerdown_qacceptn;
  logic axistream_cpu_powerdown_qdeny   ;
  logic axistream_cpu_powerdown_qactive ;

  logic [NUM_CMPXCORES-1:0] wfxqc_cpu_archcgen;
  logic [NUM_CMPXCORES-1:0] wfx_qstate_run_ns;
  logic [NUM_CMPXCORES-1:0] wfe_event_block;

  logic [NUM_CMPXCORES-1:0][3:0] cb_pdpstate_2d;
  logic [NUM_CMPXCORES-1:0][1:0] cb_mpmmstate_2d;
  logic [NUM_CMPXCORES-1:0]      sys_cpu_idle_reset_req_sync;

  logic [NUM_CMPXCORES-1:0]      axist_dbgidle;
  logic [NUM_CMPXCORES-1:0]      axist_intfidle;

  logic [NUM_CMPXCORES-1:0]      idle_axist_off_noret;
  logic [NUM_CMPXCORES-1:0]      idle_in_wfx_ret;
  logic [NUM_CMPXCORES-1:0]      idle_axist_semioff_noret;
  logic [NUM_CMPXCORES-1:0]      idle_axist_dbgrecov;
  logic [NUM_CMPXCORES-1:0]      warmreset_core_logical;

  logic [NUM_CHI-1:0] tx_drain_ready_int;
  logic       tx_drain_ready;
  logic       tx_drain_request;
  logic       chi_linkactive_stop;
  logic       chi_linkactive_stopm0;
  logic       chi_linkactive_stopm1;
  logic       idle_linkdeactivation_req;

  assign tx_drain_ready = &tx_drain_ready_int[NUM_CHI-1:0];


  perseus_cb_cpu_gluelogic  #(
    .NUM_CHI(NUM_CHI)
  ) u_cpu_gluelogic (
    .clk      (sharedclk),
    .reset_n  (sharedwarmreset_n),

    .chi_linkactive_stop         (chi_linkactive_stop ),
    .chi_linkactive_stopm0       (chi_linkactive_stopm0),
    .chi_linkactive_stopm1       (chi_linkactive_stopm1),

    .cpu_sys_chi_clk_qactive_o   (cpu_sys_chi_clk_qactive_o),
    .idle_sysclk_req_i           (idle_sysclk_req  ),
    .idle_syscoh_handshake_i     (idle_syscoh_handshake   ),

    .cpu_sys_chi_clk_qactivem0_i (cpu_sys_chi_clk_qactivem0),
    .idle_sysclk_reqm0_o         (idle_sysclk_reqm0),
    .idle_syscoh_handshakem0_o   (idle_syscoh_handshakem0 ),

    .idle_sysclk_reqm1_o         (idle_sysclk_reqm1),
    .cpu_sys_chi_clk_qactivem1_i (cpu_sys_chi_clk_qactivem1),
    .idle_syscoh_handshakem1_o   (idle_syscoh_handshakem1 )
  );

  perseus_cb_cpu_chi `PERSEUS_CB_CPU_CHI_PARAM_INST u_chi0 (
    .clk                              ( sharedclk   ),
    .reset_n                          ( reset_n ),
    .dftcgen                          ( dftcgen ),
    .cb_mbistreq                      ( cb_mbistreq ),
    .force_rcg_enable                 ( force_rcg_enable ),

    .chi_clk_qacceptn                 ( chi_clk_qacceptnm0  ),
    .chi_clk_qactive                  ( chi_clk_qactivem0   ),
    .chi_clk_qdeny                    ( chi_clk_qdenym0     ),
    .chi_clk_qreqn                    ( chi_clk_qreqnm0     ),
    .cpu_sys_chi_clk_qactive          ( cpu_sys_chi_clk_qactivem0 ),

    .chi_linkactive_stop              ( chi_linkactive_stopm0 ),
    .idle_linkdeactivation_req        ( idle_linkdeactivation_req ),

    .chi_cpu_powerdown_qacceptn       ( chi_cpu_powerdown_qacceptnm0 ),
    .chi_cpu_powerdown_qactive        ( chi_cpu_powerdown_qactivem0 ),
    .chi_cpu_powerdown_qdeny          ( chi_cpu_powerdown_qdenym0 ),
    .chi_cpu_powerdown_qreqn          ( chi_cpu_powerdown_qreqnm0 ),

    .chi_sys_powerdown_qacceptn       ( chi_sys_powerdown_qacceptnm0 ),
    .chi_sys_powerdown_qactive        ( chi_sys_powerdown_qactivem0 ),
    .chi_sys_powerdown_qdeny          ( chi_sys_powerdown_qdenym0 ),
    .chi_sys_powerdown_qreqn          ( chi_sys_powerdown_qreqnm0 ),

    .cpu_sys_chi_powerdown_qreqn      ( cpu_sys_chi_powerdown_qreqnm0_o ),
    .sys_cpu_chi_powerdown_qacceptn   ( sys_cpu_chi_powerdown_qacceptnm0_i ),
    .sys_cpu_chi_powerdown_qactive    ( sys_cpu_chi_powerdown_qactivem0_i ),
    .sys_cpu_chi_powerdown_qdeny      ( sys_cpu_chi_powerdown_qdenym0_i ),

    .cpu_sys_chi_txsactive            ( cpu_sys_chi_txsactivem0_o ),
    .cpu_txsactive                    ( cpu_txsactivem0_i ),

    .idle_sysclk_req                  ( idle_sysclk_reqm0 ),
    .idle_syscoh_handshake            ( idle_syscoh_handshakem0 ),

    .sys_cpu_chi_rxlinkactivereq      ( sys_cpu_chi_rxlinkactivereqm0_i ),
    .cpu_sys_chi_rxlinkactiveack      ( cpu_sys_chi_rxlinkactiveackm0_o ),
    .sys_cpu_chi_txlinkactiveack      ( sys_cpu_chi_txlinkactiveackm0_i ),
    .cpu_sys_chi_txlinkactivereq      ( cpu_sys_chi_txlinkactivereqm0_o ),

    .sys_cpu_chi_fifo_ptr_reset_ack   ( sys_cpu_chi_fifo_ptr_reset_ackm0_i ),
    .cpu_sys_chi_fifo_ptr_reset_req   ( cpu_sys_chi_fifo_ptr_reset_reqm0_o ),
    .sys_cpu_chi_fifo_ptr_reset_req   ( sys_cpu_chi_fifo_ptr_reset_reqm0_i ),
    .cpu_sys_chi_fifo_ptr_reset_ack   ( cpu_sys_chi_fifo_ptr_reset_ackm0_o ),

    .cb_txdatlcrdv      ( cb_txdat0lcrdvm0_o ),
    .cpu_txdatflit      ( cpu_txdat0flitm0_i[TXDAT_CPU_FLIT_WIDTH-1:0] ),
    .cpu_txdatflitpend  ( cpu_txdat0flitpendm0_i ),
    .cpu_txdatflitv     ( cpu_txdat0flitvm0_i ),

    .cb_txreqlcrdv      ( cb_txreq0lcrdvm0_o ),
    .cpu_txreqflit      ( cpu_txreq0flitm0_i[TXREQ_CPU_FLIT_WIDTH-1:0] ),
    .cpu_txreqflitpend  ( cpu_txreq0flitpendm0_i ),
    .cpu_txreqflitv     ( cpu_txreq0flitvm0_i ),

    .cb_rxrsp0flit      ( cb_rxrsp0flitm0_o[RXRSP_CPU_FLIT_WIDTH-1:0] ),
    .cb_rxrsp0flitpend  ( cb_rxrsp0flitpendm0_o ),
    .cb_rxrsp0flitv     ( cb_rxrsp0flitvm0_o ),
    .cpu_rxrsp0lcrdv    ( cpu_rxrsp0lcrdvm0_i ),

    .cb_rxrsp1flit      ( cb_rxrsp1flitm0_o[RXRSP_CPU_FLIT_WIDTH-1:0] ),
    .cb_rxrsp1flitpend  ( cb_rxrsp1flitpendm0_o ),
    .cb_rxrsp1flitv     ( cb_rxrsp1flitvm0_o ),
    .cpu_rxrsp1lcrdv    ( cpu_rxrsp1lcrdvm0_i ),

    .cb_txrsplcrdv      ( cb_txrsp0lcrdvm0_o ),
    .cpu_txrspflit      ( cpu_txrsp0flitm0_i[TXRSP_CPU_FLIT_WIDTH-1:0] ),
    .cpu_txrspflitpend  ( cpu_txrsp0flitpendm0_i ),
    .cpu_txrspflitv     ( cpu_txrsp0flitvm0_i ),

    .cb_rxdatflit       ( cb_rxdat0flitm0_o[RXDAT_CPU_FLIT_WIDTH-1:0] ),
    .cb_rxdatflitpend   ( cb_rxdat0flitpendm0_o ),
    .cb_rxdatflitv      ( cb_rxdat0flitvm0_o ),
    .cpu_rxdatlcrdv     ( cpu_rxdat0lcrdvm0_i ),

    .cb_rxsnpflit       ( cb_rxsnp0flitm0_o[RXSNP_CPU_FLIT_WIDTH-1:0] ),
    .cb_rxsnpflitpend   ( cb_rxsnp0flitpendm0_o ),
    .cb_rxsnpflitv      ( cb_rxsnp0flitvm0_o ),
    .cpu_rxsnplcrdv     ( cpu_rxsnp0lcrdvm0_i ),

    .tx_drain_request                 ( tx_drain_request ),
    .tx_drain_ready                   ( tx_drain_ready_int[0] ),

    .cpu_sys_chi_txdat_fifo_data      ( cpu_sys_chi_txdat0_fifo_datam0_o[TXDAT_FIFO_DEPTH*TXDAT_INT_FLIT_WIDTH-1:0] ),
    .cpu_sys_chi_txdat_wptr           ( cpu_sys_chi_txdat0_wptrm0_o[TXDAT_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_txdatflit            ( cpu_sys_chi_txdat0flitm0_o[TXDAT_CPU_FLIT_WIDTH-1:0] ),
    .cpu_sys_chi_txdatflitpend        ( cpu_sys_chi_txdat0flitpendm0_o ),
    .cpu_sys_chi_txdatflitv           ( cpu_sys_chi_txdat0flitvm0_o ),
    .cpu_sys_chi_txdatlinkflit        ( cpu_sys_chi_txdat0linkflitm0_o ),
    .sys_cpu_chi_txdat_rptr           ( sys_cpu_chi_txdat0_rptrm0_i[TXDAT_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_txdatlcrdv           ( sys_cpu_chi_txdat0lcrdvm0_i ),

    .cpu_sys_chi_txreq_fifo_data      ( cpu_sys_chi_txreq0_fifo_datam0_o[TXREQ_FIFO_DEPTH*TXREQ_INT_FLIT_WIDTH-1:0] ),
    .cpu_sys_chi_txreq_wptr           ( cpu_sys_chi_txreq0_wptrm0_o[TXREQ_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_txreqflit            ( cpu_sys_chi_txreq0flitm0_o[TXREQ_CPU_FLIT_WIDTH-1:0] ),
    .cpu_sys_chi_txreqflitpend        ( cpu_sys_chi_txreq0flitpendm0_o ),
    .cpu_sys_chi_txreqflitv           ( cpu_sys_chi_txreq0flitvm0_o ),
    .cpu_sys_chi_txreqlinkflit        ( cpu_sys_chi_txreq0linkflitm0_o ),
    .sys_cpu_chi_txreq_rptr           ( sys_cpu_chi_txreq0_rptrm0_i[TXREQ_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_txreqlcrdv           ( sys_cpu_chi_txreq0lcrdvm0_i ),

    .cpu_sys_chi_rxrsp0_rptr          ( cpu_sys_chi_rxrsp0_rptrm0_o[RXRSP_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_rxrsp0lcrdv          ( cpu_sys_chi_rxrsp0lcrdvm0_o ),
    .cpu_sys_chi_rxrsp0speclcrdv      ( cpu_sys_chi_rxrsp0speclcrdvm0_o ),
    .sys_cpu_chi_rxrsp0_fifo_data     ( sys_cpu_chi_rxrsp0_fifo_datam0_i[RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxrsp0_wptr          ( sys_cpu_chi_rxrsp0_wptrm0_i[RXRSP_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_rxrsp0flit           ( sys_cpu_chi_rxrsp0flitm0_i[RXRSP_CPU_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxrsp0flitpend       ( sys_cpu_chi_rxrsp0flitpendm0_i ),
    .sys_cpu_chi_rxrsp0flitv          ( sys_cpu_chi_rxrsp0flitvm0_i ),
    .sys_cpu_chi_rxrsp0linkflit       ( sys_cpu_chi_rxrsp0linkflitm0_i ),

    .cpu_sys_chi_rxrsp1_rptr          ( cpu_sys_chi_rxrsp1_rptrm0_o[RXRSP_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_rxrsp1lcrdv          ( cpu_sys_chi_rxrsp1lcrdvm0_o ),
    .cpu_sys_chi_rxrsp1speclcrdv      ( cpu_sys_chi_rxrsp1speclcrdvm0_o ),
    .sys_cpu_chi_rxrsp1_fifo_data     ( sys_cpu_chi_rxrsp1_fifo_datam0_i[RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxrsp1_wptr          ( sys_cpu_chi_rxrsp1_wptrm0_i[RXRSP_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_rxrsp1flit           ( sys_cpu_chi_rxrsp1flitm0_i[RXRSP_CPU_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxrsp1flitpend       ( sys_cpu_chi_rxrsp1flitpendm0_i ),
    .sys_cpu_chi_rxrsp1flitv          ( sys_cpu_chi_rxrsp1flitvm0_i ),
    .sys_cpu_chi_rxrsp1linkflit       ( sys_cpu_chi_rxrsp1linkflitm0_i ),

    .cpu_sys_chi_txrsp_fifo_data      ( cpu_sys_chi_txrsp0_fifo_datam0_o[TXRSP_FIFO_DEPTH*TXRSP_INT_FLIT_WIDTH-1:0] ),
    .cpu_sys_chi_txrsp_wptr           ( cpu_sys_chi_txrsp0_wptrm0_o[TXRSP_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_txrspflit            ( cpu_sys_chi_txrsp0flitm0_o[TXRSP_CPU_FLIT_WIDTH-1:0] ),
    .cpu_sys_chi_txrspflitpend        ( cpu_sys_chi_txrsp0flitpendm0_o ),
    .cpu_sys_chi_txrspflitv           ( cpu_sys_chi_txrsp0flitvm0_o ),
    .cpu_sys_chi_txrsplinkflit        ( cpu_sys_chi_txrsp0linkflitm0_o ),
    .sys_cpu_chi_txrsp_rptr           ( sys_cpu_chi_txrsp0_rptrm0_i[TXRSP_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_txrsplcrdv           ( sys_cpu_chi_txrsp0lcrdvm0_i ),

    .cpu_sys_chi_rxdat_rptr           ( cpu_sys_chi_rxdat0_rptrm0_o[RXDAT_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_rxdatlcrdv           ( cpu_sys_chi_rxdat0lcrdvm0_o ),
    .cpu_sys_chi_rxdatspeclcrdv       ( cpu_sys_chi_rxdat0speclcrdvm0_o ),
    .sys_cpu_chi_rxdat_fifo_data      ( sys_cpu_chi_rxdat0_fifo_datam0_i[RXDAT_FIFO_DEPTH*RXDAT_INT_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxdat_wptr           ( sys_cpu_chi_rxdat0_wptrm0_i[RXDAT_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_rxdatflit            ( sys_cpu_chi_rxdat0flitm0_i[RXDAT_CPU_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxdatflitpend        ( sys_cpu_chi_rxdat0flitpendm0_i ),
    .sys_cpu_chi_rxdatflitv           ( sys_cpu_chi_rxdat0flitvm0_i ),
    .sys_cpu_chi_rxdatlinkflit        ( sys_cpu_chi_rxdat0linkflitm0_i ),

    .cpu_sys_chi_rxsnp_rptr           ( cpu_sys_chi_rxsnp0_rptrm0_o[RXSNP_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_rxsnplcrdv           ( cpu_sys_chi_rxsnp0lcrdvm0_o ),
    .cpu_sys_chi_rxsnpspeclcrdv       ( cpu_sys_chi_rxsnp0speclcrdvm0_o ),
    .sys_cpu_chi_rxsnp_fifo_data      ( sys_cpu_chi_rxsnp0_fifo_datam0_i[RXSNP_FIFO_DEPTH*RXSNP_INT_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxsnp_wptr           ( sys_cpu_chi_rxsnp0_wptrm0_i[RXSNP_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_rxsnpflit            ( sys_cpu_chi_rxsnp0flitm0_i[RXSNP_CPU_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxsnpflitpend        ( sys_cpu_chi_rxsnp0flitpendm0_i ),
    .sys_cpu_chi_rxsnpflitv           ( sys_cpu_chi_rxsnp0flitvm0_i ),
    .sys_cpu_chi_rxsnplinkflit        ( sys_cpu_chi_rxsnp0linkflitm0_i )
  );

    assign chi_clk_qacceptnm1 = 1'b1;
    assign chi_clk_qactivem1  = 1'b0;
    assign cpu_sys_chi_clk_qactivem1 = 1'b0;
    assign chi_clk_qdenym1    = 1'b0;

    assign chi_linkactive_stopm1  = 1'b1;

    assign chi_cpu_powerdown_qactivem1  = 1'b0;
    assign chi_cpu_powerdown_qacceptnm1 = 1'b1;
    assign chi_cpu_powerdown_qdenym1    = 1'b0;

    assign chi_sys_powerdown_qactivem1  = 1'b0;
    assign chi_sys_powerdown_qacceptnm1 = 1'b1;
    assign chi_sys_powerdown_qdenym1    = 1'b0;

  assign cpu_cs_payld_i.tid = { {(XPT_PEID_W-CPU_PEID_W){1'b0}}    ,
                                cpu_cstid_i[CPU_PEID_W+PKTID_W-1:0]};

  assign cpu_cs_payld_i.tuser = cpu_cstuser_i[TUSER_W-1:0] ;
  assign cpu_cs_payld_i.tdata = cpu_cstdata_i[TDATA_W-1:0] ;
  assign cpu_cs_payld_i.tlast = cpu_cstlast_i;

  assign cb_sctid_o   = cb_sc_payld_o.tid[CPU_PEID_W+PKTID_W-1:0];
  assign cb_sctuser_o = cb_sc_payld_o.tuser[TUSER_W-1:0]         ;
  assign cb_sctdata_o = cb_sc_payld_o.tdata[TDATA_W-1:0]         ;
  assign cb_sctlast_o = cb_sc_payld_o.tlast;

  for(genvar pe = 0; pe < NUM_CMPXCORES; pe++) begin : g_flatten_mpmm
    assign cb_mpmmstate[(pe*2)+:2] = cb_mpmmstate_2d[pe];
    assign cb_pdpstate [(pe*4)+:4] = cb_pdpstate_2d [pe];
  end

  perseus_cb_cpu_axistream  #(
    .PERSEUS_AXI_SC_FIFO_WIDTH(AXI_STREAM_PAYLD_W),
    .PERSEUS_AXI_CS_FIFO_WIDTH(AXI_STREAM_PAYLD_W),
    .PERSEUS_AXI_SC_FIFO_DEPTH(AXI_STREAM_FIFO_DEPTH),
    .PERSEUS_AXI_CS_FIFO_DEPTH(AXI_STREAM_FIFO_DEPTH),
    .CMPXABLE                 (CMPXABLE),
    .NUM_CMPXCORES            (NUM_CMPXCORES),
    .NUM_CMPXPES              (NUM_CMPXPES),
    .SYNC_LEVELS              (CPU_SYNC_LEVELS)
  ) u_axistream (
    .clk              (sharedclk),
    .reset_n          (poreset_n),
    .dftcgen          (dftcgen),
    .force_rcg_enable (force_rcg_enable),

    .cb_sc_payld_o  (cb_sc_payld_o ),
    .cb_sctvalid_o  (cb_sctvalid_o ),
    .cpu_sctready_i (cpu_sctready_i),

    .cpu_cs_payld_i (cpu_cs_payld_i),
    .cpu_cstvalid_i (cpu_cstvalid_i),
    .cb_cstready_o  (cb_cstready_o ),

    .cpu_sys_cs_fifo_data_o ( cpu_sys_axistream_cs_fifo_data[AXI_STREAM_PAYLD_W*AXI_STREAM_FIFO_DEPTH-1:0] ),
    .cpu_sys_cs_wptr_o      ( cpu_sys_axistream_cs_wptr[AXI_STREAM_FIFO_DEPTH-1:0]),
    .sys_cpu_cs_rptr_i      ( sys_cpu_axistream_cs_rptr[AXI_STREAM_FIFO_DEPTH-1:0]),

    .sys_cpu_sc_fifo_data_i ( sys_cpu_axistream_sc_fifo_data[AXI_STREAM_PAYLD_W*AXI_STREAM_FIFO_DEPTH-1:0] ),
    .sys_cpu_sc_wptr_i      ( sys_cpu_axistream_sc_wptr[AXI_STREAM_FIFO_DEPTH-1:0]),
    .cpu_sys_sc_rptr_o      ( cpu_sys_axistream_sc_rptr[AXI_STREAM_FIFO_DEPTH-1:0]),

    .cpu_powerdown_qreqn_i    (axistream_cpu_powerdown_qreqn   ),
    .cpu_powerdown_qacceptn_o (axistream_cpu_powerdown_qacceptn),
    .cpu_powerdown_qdeny_o    (axistream_cpu_powerdown_qdeny   ),
    .cpu_powerdown_qactive_o  (axistream_cpu_powerdown_qactive ),

    .sys_powerdown_qreqn_i    (axistream_sys_powerdown_qreqn   ),
    .sys_powerdown_qacceptn_o (axistream_sys_powerdown_qacceptn),
    .sys_powerdown_qdeny_o    (axistream_sys_powerdown_qdeny   ),
    .sys_powerdown_qactive_o  (axistream_sys_powerdown_qactive ),

    .clk_qreqn_i     (axistream_clk_qreqn   ),
    .clk_qacceptn_o  (axistream_clk_qacceptn),
    .clk_qdeny_o     (axistream_clk_qdeny   ),
    .clk_qactive_o   (axistream_clk_qactive ),

    .cpu_sys_powerdown_qreqn_o      (cpu_sys_axistream_powerdown_qreqn   ),
    .sys_cpu_powerdown_qacceptn_i   (sys_cpu_axistream_powerdown_qacceptn),
    .sys_cpu_powerdown_qdeny_i      (sys_cpu_axistream_powerdown_qdeny   ),

    .sys_cpu_fifo_ptr_reset_req_i   (sys_cpu_axistream_fifo_ptr_reset_req),
    .cpu_sys_fifo_ptr_reset_ack_o   (cpu_sys_axistream_fifo_ptr_reset_ack),

    .cpu_sys_fifo_ptr_reset_req_o   (cpu_sys_axistream_fifo_ptr_reset_req),
    .sys_cpu_fifo_ptr_reset_ack_i   (sys_cpu_axistream_fifo_ptr_reset_ack),

    .cpu_sys_clk_qactive_o          (cpu_sys_axistream_clk_qactive      ),
    .sys_cpu_powerdown_qactive_i    (sys_cpu_axistream_powerdown_qactive),
    .sys_cpu_clk_qactive_i          (sys_cpu_axistream_clk_qactive      ),

    .cb_pmusnapshotreq_o              ( cb_pmusnapshotreq  ),
    .cpu_pmusnapshotack_i             ( cpu_pmusnapshotack ),

    .cb_dispblk_o                   ( cb_dispblk      [NUM_CMPXCORES-1:0] ),
    .cb_pdpstate_o                  ( cb_pdpstate_2d  [NUM_CMPXCORES-1:0] ),
    .cb_mpmmstate_o                 ( cb_mpmmstate_2d [NUM_CMPXCORES-1:0] ),
    .cb_mpmmen_o                    ( cb_mpmmen       [NUM_CMPXCORES-1:0] ),

    .cb_eladisable_o                ( cb_eladisable[NUM_CMPXCORES-1:0] ),
    .cb_dbgen_o                     ( cb_dbgen     [NUM_CMPXCORES-1:0] ),
    .cb_spiden_o                    ( cb_spiden    [NUM_CMPXCORES-1:0] ),
    .cb_nfiq_o                      ( cb_nfiq      [NUM_CMPXPES-1:0]   ),
    .cb_nirq_o                      ( cb_nirq      [NUM_CMPXPES-1:0]   ),
    .cb_nvfiq_o                     ( cb_nvfiq     [NUM_CMPXPES-1:0]   ),
    .cb_nvirq_o                     ( cb_nvirq     [NUM_CMPXPES-1:0]   ),

    .cpu_ntrbirq_i                  ( cpu_ntrbirq    [NUM_CMPXPES-1:0]  ),
    .cpu_npmbirq_i                  ( cpu_npmbirq    [NUM_CMPXPES-1:0]  ),
    .cpu_ncommirq_i                 ( cpu_ncommirq   [NUM_CMPXPES-1:0]  ),
    .cpu_npmuirq_i                  ( cpu_npmuirq    [NUM_CMPXPES-1:0]  ),
    .cpu_nvcpumntirq_i              ( cpu_nvcpumntirq[NUM_CMPXPES-1:0]  ),

    .idle_sysclk_req_i              (idle_sysclk_req),

    .axist_dbgidle                  ( axist_dbgidle                    ),
    .axist_intfidle                 ( axist_intfidle                   ),

    .idle_in_wfx_ret                ( idle_in_wfx_ret                  ),
    .idle_axist_off_noret           ( idle_axist_off_noret             ),
    .idle_axist_semioff_noret       ( idle_axist_semioff_noret         ),
    .idle_axist_dbgrecov            ( idle_axist_dbgrecov              ),
    .warmreset_core_logical         ( warmreset_core_logical           )
  );

  perseus_cb_cpu_atb #(
    .PERSEUS_CB_ATB_DATA_WIDTH  ( ATB_TDATA_W ),
    .PERSEUS_CB_ATB_BYTES_WIDTH ( ATB_BYTES_W ),
    .PERSEUS_CB_ATB_ID_WIDTH    ( ATB_ID_W ),
    .PERSEUS_CB_ATB_FIFO_WIDTH  ( ATB_FIFO_WIDTH ),
    .PERSEUS_CB_ATB_FIFO_DEPTH  ( ATB_FIFO_DEPTH ),
    .CPU_SYNC_LEVELS            ( CPU_SYNC_LEVELS )
  ) u_atb (
    .clk              ( sharedclk     ), 
    .poreset_n        ( poreset_n ), 
    .dftcgen          ( dftcgen ), 
    .force_rcg_enable ( force_rcg_enable ), 

    .idle_atb_wfxreq  ( idle_atb_wfxreq ), 
    .idle_sysclk_req  ( idle_sysclk_req ), 

    .atb_clk_qacceptn               ( atb_clk_qacceptn ), 
    .atb_clk_qactive                ( atb_clk_qactive  ), 
    .atb_clk_qdeny                  ( atb_clk_qdeny    ), 
    .atb_clk_qreqn                  ( atb_clk_qreqn    ), 
    .cpu_sys_atb_clk_qactive        ( cpu_sys_atb_clk_qactive ), 

    .atb_cpu_powerdown_qacceptn     ( atb_cpu_powerdown_qacceptn ), 
    .atb_cpu_powerdown_qactive      ( atb_cpu_powerdown_qactive  ), 
    .atb_cpu_powerdown_qdeny        ( atb_cpu_powerdown_qdeny    ), 
    .atb_cpu_powerdown_qreqn        ( atb_cpu_powerdown_qreqn    ), 

    .atb_sys_powerdown_qacceptn     ( atb_sys_powerdown_qacceptn ), 
    .atb_sys_powerdown_qactive      ( atb_sys_powerdown_qactive  ), 
    .atb_sys_powerdown_qdeny        ( atb_sys_powerdown_qdeny    ), 
    .atb_sys_powerdown_qreqn        ( atb_sys_powerdown_qreqn    ), 

    .cpu_sys_atb_powerdown_qreqn    ( cpu_sys_atb_powerdown_qreqn    ), 
    .sys_cpu_atb_powerdown_qacceptn ( sys_cpu_atb_powerdown_qacceptn ), 
    .sys_cpu_atb_powerdown_qactive  ( sys_cpu_atb_powerdown_qactive  ), 
    .sys_cpu_atb_powerdown_qdeny    ( sys_cpu_atb_powerdown_qdeny    ), 

    .cb_afvalid     ( cb_afvalid       ), 
    .cb_atready     ( cb_atready       ), 
    .cb_syncreq     ( cb_syncreq       ), 
    .cpu_afready    ( cpu_afready      ), 
    .cpu_atbytes    ( cpu_atbytes[ATB_BYTES_W-1:0] ), 
    .cpu_atdata     ( cpu_atdata[ATB_TDATA_W-1:0]  ), 
    .cpu_atid       ( cpu_atid[ATB_ID_W-1:0]       ), 
    .cpu_atvalid    ( cpu_atvalid      ), 
    .cpu_etmenabled ( cpu_etmenabled   ), 

    .cpu_sys_atb_fifo_data          ( cpu_sys_atb_fifo_data[ATB_FIFO_WIDTH*ATB_FIFO_DEPTH-1:0] ), 
    .cpu_sys_atb_wptr               ( cpu_sys_atb_wptr[ATB_FIFO_DEPTH-1:0] ), 
    .sys_cpu_atb_rptr               ( sys_cpu_atb_rptr[ATB_FIFO_DEPTH-1:0] ), 
    .cpu_sys_atb_fifo_ptr_reset_req ( cpu_sys_atb_fifo_ptr_reset_req ), 
    .sys_cpu_atb_fifo_ptr_reset_ack ( sys_cpu_atb_fifo_ptr_reset_ack ), 
    .cpu_sys_atb_flushen            ( cpu_sys_atb_flushen  ), 
    .cpu_sys_atb_flushack           ( cpu_sys_atb_flushack ), 
    .sys_cpu_atb_flushreq           ( sys_cpu_atb_flushreq ), 
    .sys_cpu_atb_syncreq_req        ( sys_cpu_atb_syncreq_req ), 
    .cpu_sys_atb_syncreq_ack        ( cpu_sys_atb_syncreq_ack )  
  ); 

  perseus_cb_cpu_timestamp #(
    .TIMESTAMP_W    ( 64 ),
    .CPU_SYNC_LEVELS( CPU_SYNC_LEVELS ),
    .SPCNT_EN       ( SPCNT_EN        ),
    .SPCNT_WIDTH    ( SPCNT_WIDTH     )
  ) u_timestamp (
    .clk       ( sharedclk    ), 
    .poreset_n ( poreset_n ), 

    .sys_cpu_timestamp_req     ( sys_cpu_timestamp_req ), 
    .cpu_sys_timestamp_ack     ( cpu_sys_timestamp_ack ), 
    .sys_cpu_timestamp_payload ( sys_cpu_timestamp_payload[63:0] ), 
    .cb_tsvalueb               ( cb_tsvalueb[63:0]), 
    .cb_tsvalueb_en            ( cb_tsvalueb_en   ), 

    .cb_spcnt    ( cb_spcnt[SPCNT_WIDTH-1:0]), 
    .cb_spcnten  ( cb_spcnten               ), 
    .cb_spcntpct ( cb_spcntpct              ), 

    .sys_cpu_spcnt_payload ( sys_cpu_spcnt_payload[SPCNT_WIDTH:0] ), 
    .sys_cpu_spcnt_req     ( sys_cpu_spcnt_req ), 
    .cpu_sys_spcnt_ack     ( cpu_sys_spcnt_ack ), 

    .timestamp_clk_qacceptn               ( timestamp_clk_qacceptn ), 
    .timestamp_clk_qactive                ( timestamp_clk_qactive  ), 
    .timestamp_clk_qdeny                  ( timestamp_clk_qdeny    ), 
    .timestamp_clk_qreqn                  ( timestamp_clk_qreqn    ), 
    .timestamp_powerdown_qacceptn         ( timestamp_powerdown_qacceptn ), 
    .timestamp_powerdown_qactive          ( timestamp_powerdown_qactive  ), 
    .timestamp_powerdown_qdeny            ( timestamp_powerdown_qdeny    ), 
    .timestamp_powerdown_qreqn            ( timestamp_powerdown_qreqn    ), 
    .cpu_sys_timestamp_powerdown_qreqn    ( cpu_sys_timestamp_powerdown_qreqn    ), 
    .sys_cpu_timestamp_powerdown_qacceptn ( sys_cpu_timestamp_powerdown_qacceptn ) 
  ); 

  perseus_cb_cpu_event #(
    .CMPXABLE       ( CMPXABLE        ),
    .NUM_CMPXPES    ( NUM_CMPXPES     ),
    .CPU_SYNC_LEVELS( CPU_SYNC_LEVELS )
  ) u_event (
    .clk     ( sharedclk     ), 
    .dftcgen ( dftcgen ), 
    .reset_n ( reset_n ), 
    .force_rcg_enable ( force_rcg_enable ), 

    .cb_eventi          ( cb_eventi         [NUM_CMPXPES-1:0] ), 
    .cpu_evento         ( cpu_evento                          ), 
    .sys_cpu_eventi_req ( sys_cpu_eventi_req[NUM_CMPXPES-1:0] ), 
    .cpu_sys_eventi_ack ( cpu_sys_eventi_ack[NUM_CMPXPES-1:0] ), 
    .cpu_sys_evento_req ( cpu_sys_evento_req                  ), 
    .sys_cpu_evento_ack ( sys_cpu_evento_ack                  ), 
    .wfe_event_block    ( wfe_event_block[NUM_CMPXCORES-1:0]  ), 
    .event_mst_qactive  ( event_mst_qactive[NUM_CMPXCORES-1:0]), 

    .cpu_coreinstrret         ( cpu_coreinstrret        [NUM_CMPXPES-1:0] ), 
    .cpu_sys_coreinstrret_req ( cpu_sys_coreinstrret_req[NUM_CMPXPES-1:0] ), 
    .sys_cpu_coreinstrret_ack ( sys_cpu_coreinstrret_ack[NUM_CMPXPES-1:0] ), 

    .cpu_neonqactive          ( cpu_vpuqactive          ), 
    .cpu_sys_neon_qactive_req ( cpu_sys_vpu_qactive_req ), 
    .sys_cpu_neon_qactive_ack ( sys_cpu_vpu_qactive_ack ), 

    .event_clk_qreqn          ( event_clk_qreqn    ), 
    .event_clk_qacceptn       ( event_clk_qacceptn ), 
    .event_clk_qdeny          ( event_clk_qdeny    ), 
    .event_clk_qactive        ( event_clk_qactive  ), 
    .cpu_sys_event_powerdown_qreqn    ( cpu_sys_event_powerdown_qreqn    ), 
    .sys_cpu_event_powerdown_qacceptn ( sys_cpu_event_powerdown_qacceptn ), 
    .event_powerdown_qreqn    ( event_powerdown_qreqn    ), 
    .event_powerdown_qacceptn ( event_powerdown_qacceptn ), 
    .event_powerdown_qdeny    ( event_powerdown_qdeny    ), 
    .event_powerdown_qactive  ( event_powerdown_qactive  )  
  ); 


  perseus_cb_cpu_cmpx #(
    .CMPXABLE         ( CMPXABLE ),
    .NUM_CMPXCORES    ( NUM_CMPXCORES ),
    .NUM_THREADS      ( NUM_THREADS ),
    .NUM_CHI          ( NUM_CHI ),
    .SYNC_LEVELS      ( CPU_SYNC_LEVELS )
  ) u_cmpx (
    .clk              ( sharedclk   ),
    .reset_n          ( reset_n     ),
    .poreset_n        ( poreset_n   ),

    .dftcgen_i          ( dftcgen     ),
    .cb_mbistreq_i      ( cb_mbistreq ),
    .force_rcg_enable_i ( force_rcg_enable ),

    .wfxqc_cpu_archcgen         ( wfxqc_cpu_archcgen[NUM_CMPXCORES-1:0]    ), 
    .cb_thread_nwarmrst_o       ( cb_thread_nwarmrst     [NUM_CMPXPES-1:0] ),
    .cb_thread_pwrdwn_status_o  ( cb_thread_pwrdwn_status[NUM_CMPXPES-1:0] ),

    .cpu_ncoreerrirq_i          ( cpu_ncoreerrirq_i     [NUM_CMPXCORES-1:0]   ),
    .cpu_ncorefaultirq_i        ( cpu_ncorefaultirq_i   [NUM_CMPXCORES-1:0]   ),
    .cpu_ncomplexerrirq_i       ( cpu_ncomplexerrirq_i                        ),
    .cpu_ncomplexfaultirq_i     ( cpu_ncomplexfaultirq_i                      ),

    .cb_wfxqreqn_o              ( cb_wfxqreqn   [NUM_CMPXCORES-1:0] ),
    .cpu_wfxqacceptn_i          ( cpu_wfxqacceptn[NUM_CMPXCORES-1:0]),
    .cpu_wfxqdeny_i             ( cpu_wfxqdeny[NUM_CMPXCORES-1:0]),
    .cpu_sharedintfidle_i       ( cpu_sharedintfidle                ),
    .cpu_shareddbgidle_i        ( cpu_shareddbgidle                 ),

    .cb_flcore_preq             ( cb_flcore_preq[NUM_CMPXCORES-1:0]    ), 
    .cb_flcore_pstate           ( cb_flcore_pstate[NUM_CMPXCORES-1:0]  ), 
    .cpu_flcore_paccept         ( cpu_flcore_paccept[NUM_CMPXCORES-1:0]), 
    .cb_sharedflcore_preq       ( cb_sharedflcore_preq                 ), 
    .cb_sharedflcore_pstate     ( cb_sharedflcore_pstate               ), 
    .cpu_sharedflcore_paccept   ( cpu_sharedflcore_paccept             ), 

    .tx_drain_request           ( tx_drain_request                     ), 
    .tx_drain_ready             ( tx_drain_ready                       ), 

    .sys_cpu_idle_reset_req_i   ( sys_cpu_idle_reset_req[NUM_CMPXCORES-1:0] ),
    .cpu_sys_idle_reset_ack_o   ( cpu_sys_idle_reset_ack[NUM_CMPXCORES-1:0] ),
    .cpu_sys_timer_reset_reqn_o ( cpu_sys_timer_reset_reqn[NUM_CMPXPES-1:0] ),
    .sys_cpu_timer_reset_ackn_i ( sys_cpu_timer_reset_ackn[NUM_CMPXPES-1:0] ),

    .cpu_dbgidle_i              ( cpu_dbgidle [NUM_CMPXCORES-1:0] ),
    .cpu_intfidle_i             ( cpu_intfidle[NUM_CMPXCORES-1:0] ),

    .cpu_sys_syscoreq_o         ( cpu_sys_syscoreqm0_o  ),
    .idle_syscoh_handshake_o    ( idle_syscoh_handshake ),
    .sys_cpu_syscoack_i         ( sys_cpu_syscoackm0_i  ),
    .idle_atb_wfxreq_o          ( idle_atb_wfxreq       ),

    .cpu_wfereq_i               ( cpu_wfereq [NUM_CMPXPES-1:0] ),
    .cpu_wfireq_i               ( cpu_wfireq [NUM_CMPXPES-1:0] ),
    .cpu_wfxwake_i              ( cpu_wfxwake[NUM_CMPXPES-1:0] ),
    .cb_wfeack_o                ( cb_wfeack  [NUM_CMPXPES-1:0] ),
    .cb_wfiack_o                ( cb_wfiack  [NUM_CMPXPES-1:0] ),

    .warmreset_core_logical     ( warmreset_core_logical[NUM_CMPXCORES-1:0] ),

    .cpu_sys_idle_wfereq_o           ( cpu_sys_idle_wfereq         [NUM_CMPXPES-1:0]     ),
    .cpu_sys_idle_wfireqn_o          ( cpu_sys_idle_wfireqn        [NUM_CMPXPES-1:0]     ),
    .cpu_sys_idle_paccept_o          ( cpu_sys_idle_paccept        [NUM_CMPXCORES-1:0]   ),
    .cpu_sys_idle_pactive_run_o      ( cpu_sys_idle_pactive_run    [NUM_CMPXCORES-1:0]   ),
    .cpu_sys_idle_pactive_warmrst_o  ( cpu_sys_idle_pactive_warmrst[NUM_CMPXCORES-1:0]   ),
    .cpu_sys_idle_pdeny_o            ( cpu_sys_idle_pdeny          [NUM_CMPXCORES-1:0]   ),
    .cpu_sys_wfx_qstate_run_o        ( cpu_sys_wfx_qstate_run      [NUM_CMPXCORES-1:0]   ),
    .cpu_sys_wfx_qstate_run_ns_o     ( cpu_sys_wfx_qstate_run_ns   [NUM_CMPXCORES-1:0]   ),
    .wfx_qstate_run_ns_o             ( wfx_qstate_run_ns           [NUM_CMPXCORES-1:0]   ),
    .wfe_event_block                 ( wfe_event_block             [NUM_CMPXCORES-1:0]   ),
    .event_mst_qactive               ( event_mst_qactive           [NUM_CMPXCORES-1:0]   ),
    .sys_cpu_idle_preq_i             ( sys_cpu_idle_preq           [NUM_CMPXCORES-1:0]   ),
    .cpu_sys_idle_dbgnopwrdwn_o      ( cpu_sys_idle_dbgnopwrdwn    [NUM_CMPXCORES-1:0]   ),
    .sys_cpu_idle_pstate_i           ( sys_cpu_idle_pstate         [NUM_CMPXCORES*5-1:0] ),

    .cpu_dbgnopwrdwn_i               ( cpu_dbgnopwrdwn[NUM_CMPXPES-1:0]      ),
    .cpu_warmrstreq_i                ( cpu_warmrstreq [NUM_CMPXPES-1:0]      ),
    .idle_sysclk_req_o               ( idle_sysclk_req                       ),

    .atb_clk_qacceptn_i                   ( atb_clk_qacceptn                 ),
    .atb_clk_qactive_i                    ( atb_clk_qactive                  ),
    .atb_clk_qdeny_i                      ( atb_clk_qdeny                    ),
    .atb_clk_qreqn_o                      ( atb_clk_qreqn                    ),
    .atb_cpu_powerdown_qacceptn_i         ( atb_cpu_powerdown_qacceptn       ),
    .atb_cpu_powerdown_qactive_i          ( atb_cpu_powerdown_qactive        ),
    .atb_cpu_powerdown_qdeny_i            ( atb_cpu_powerdown_qdeny          ),
    .atb_cpu_powerdown_qreqn_o            ( atb_cpu_powerdown_qreqn          ),
    .atb_sys_powerdown_qacceptn_i         ( atb_sys_powerdown_qacceptn       ),
    .atb_sys_powerdown_qactive_i          ( atb_sys_powerdown_qactive        ),
    .atb_sys_powerdown_qdeny_i            ( atb_sys_powerdown_qdeny          ),
    .atb_sys_powerdown_qreqn_o            ( atb_sys_powerdown_qreqn          ),
    .chi_clk_qacceptnm0_i                 ( chi_clk_qacceptnm0               ),
    .chi_clk_qactivem0_i                  ( chi_clk_qactivem0                ),
    .chi_clk_qdenym0_i                    ( chi_clk_qdenym0                  ),
    .chi_clk_qreqnm0_o                    ( chi_clk_qreqnm0                  ),
    .chi_linkactive_stop                  ( chi_linkactive_stop              ),
    .idle_linkdeactivation_req            ( idle_linkdeactivation_req        ),
    .chi_cpu_powerdown_qacceptnm0_i       ( chi_cpu_powerdown_qacceptnm0     ),
    .chi_cpu_powerdown_qactivem0_i        ( chi_cpu_powerdown_qactivem0      ),
    .chi_cpu_powerdown_qdenym0_i          ( chi_cpu_powerdown_qdenym0        ),
    .chi_cpu_powerdown_qreqnm0_o          ( chi_cpu_powerdown_qreqnm0        ),
    .chi_sys_powerdown_qacceptnm0_i       ( chi_sys_powerdown_qacceptnm0     ),
    .chi_sys_powerdown_qactivem0_i        ( chi_sys_powerdown_qactivem0      ),
    .chi_sys_powerdown_qdenym0_i          ( chi_sys_powerdown_qdenym0        ),
    .chi_sys_powerdown_qreqnm0_o          ( chi_sys_powerdown_qreqnm0        ),
    .chi_clk_qacceptnm1_i                 ( chi_clk_qacceptnm1               ),
    .chi_clk_qactivem1_i                  ( chi_clk_qactivem1                ),
    .chi_clk_qdenym1_i                    ( chi_clk_qdenym1                  ),
    .chi_clk_qreqnm1_o                    ( chi_clk_qreqnm1                  ),
    .chi_cpu_powerdown_qacceptnm1_i       ( chi_cpu_powerdown_qacceptnm1     ),
    .chi_cpu_powerdown_qactivem1_i        ( chi_cpu_powerdown_qactivem1      ),
    .chi_cpu_powerdown_qdenym1_i          ( chi_cpu_powerdown_qdenym1        ),
    .chi_cpu_powerdown_qreqnm1_o          ( chi_cpu_powerdown_qreqnm1        ),
    .chi_sys_powerdown_qacceptnm1_i       ( chi_sys_powerdown_qacceptnm1     ),
    .chi_sys_powerdown_qactivem1_i        ( chi_sys_powerdown_qactivem1      ),
    .chi_sys_powerdown_qdenym1_i          ( chi_sys_powerdown_qdenym1        ),
    .chi_sys_powerdown_qreqnm1_o          ( chi_sys_powerdown_qreqnm1        ),
    .event_clk_qacceptn_i                 ( event_clk_qacceptn               ),
    .event_clk_qactive_i                  ( event_clk_qactive                ),
    .event_clk_qdeny_i                    ( event_clk_qdeny                  ),
    .event_clk_qreqn_o                    ( event_clk_qreqn                  ),
    .event_powerdown_qacceptn_i           ( event_powerdown_qacceptn         ),
    .event_powerdown_qactive_i            ( event_powerdown_qactive          ),
    .event_powerdown_qdeny_i              ( event_powerdown_qdeny            ),
    .event_powerdown_qreqn_o              ( event_powerdown_qreqn            ),
    .axistream_clk_qacceptn_i             ( axistream_clk_qacceptn           ),
    .axistream_clk_qactive_i              ( axistream_clk_qactive            ),
    .axistream_clk_qdeny_i                ( axistream_clk_qdeny              ),
    .axistream_clk_qreqn_o                ( axistream_clk_qreqn              ),
    .axistream_cpu_powerdown_qacceptn_i   ( axistream_cpu_powerdown_qacceptn ),
    .axistream_cpu_powerdown_qactive_i    ( axistream_cpu_powerdown_qactive  ),
    .axistream_cpu_powerdown_qdeny_i      ( axistream_cpu_powerdown_qdeny    ),
    .axistream_cpu_powerdown_qreqn_o      ( axistream_cpu_powerdown_qreqn    ),
    .axistream_sys_powerdown_qacceptn_i   ( axistream_sys_powerdown_qacceptn ),
    .axistream_sys_powerdown_qactive_i    ( axistream_sys_powerdown_qactive  ),
    .axistream_sys_powerdown_qdeny_i      ( axistream_sys_powerdown_qdeny    ),
    .axistream_sys_powerdown_qreqn_o      ( axistream_sys_powerdown_qreqn    ),
    .timestamp_clk_qacceptn_i             ( timestamp_clk_qacceptn           ),
    .timestamp_clk_qactive_i              ( timestamp_clk_qactive            ),
    .timestamp_clk_qdeny_i                ( timestamp_clk_qdeny              ),
    .timestamp_clk_qreqn_o                ( timestamp_clk_qreqn              ),
    .timestamp_powerdown_qacceptn_i       ( timestamp_powerdown_qacceptn     ),
    .timestamp_powerdown_qactive_i        ( timestamp_powerdown_qactive      ),
    .timestamp_powerdown_qdeny_i          ( timestamp_powerdown_qdeny        ),
    .timestamp_powerdown_qreqn_o          ( timestamp_powerdown_qreqn        ),

    .sys_cpu_idle_reset_req_sync          ( sys_cpu_idle_reset_req_sync      ),
    .axist_dbgidle                        ( axist_dbgidle                    ),
    .axist_intfidle                       ( axist_intfidle                   ),
    .idle_in_wfx_ret                      ( idle_in_wfx_ret                  ),
    .idle_axist_off_noret                 ( idle_axist_off_noret             ),
    .idle_axist_dbgrecov                  ( idle_axist_dbgrecov              ),
    .idle_axist_semioff_noret             ( idle_axist_semioff_noret         )
  ); 

  perseus_cb_cpu_slice #(
    .NUM_CMPXCORES  ( NUM_CMPXCORES   ),
    .NUM_CMPXPES    ( NUM_CMPXPES     ),
    .SYNC_LEVELS    ( CPU_SYNC_LEVELS )
  ) u_slice (
    .clk              ( sharedclk         ), 
    .ndbgreset        ( shareddbgreset_n  ), 
    .nwarmreset       ( sharedwarmreset_n ), 
    .poreset_n        ( poreset_n         ), 
    .reset_n          ( reset_n           ), 
    .sys_cpu_dftcgen  ( sys_cpu_dftcgen   ), 
    .dftcgen          ( dftcgen           ), 
    .cb_dftcgen       ( cb_dftcgen        ), 
    .crg_mbistreq     ( crg_mbistreq      ), 
    .cb_mbistreq      ( cb_mbistreq       ), 
    .force_rcg_enable ( force_rcg_enable  ), 

    .cb_dftmcphold            ( cb_dftmcphold      ), 
    .cb_dftramhold            ( cb_dftramhold      ), 
    .sys_cpu_dftmcphold       ( sys_cpu_dftmcphold ), 
    .sys_cpu_dftramhold       ( sys_cpu_dftramhold ), 

    .cb_dftholddisable             ( cb_dftholddisable            ), 
    .cb_dftstretchclkbypass        ( cb_dftstretchclkbypass       ), 
    .sys_cpu_dftholddisable        ( sys_cpu_dftholddisable       ), 
    .sys_cpu_dftstretchclkbypass   ( sys_cpu_dftstretchclkbypass  ), 

    .cpu_elastopclock         ( cpu_elastopclock           ), 
    .cpu_sys_elastopclock     ( cpu_sys_elastopclock       ), 
    .sys_cpu_dftrstdisable    ( sys_cpu_dftrstdisable[1:0] ), 
    .cb_dftrstdisable         ( cb_dftrstdisable           ), 
    .sys_cpu_discacheinvld    ( sys_cpu_discacheinvld      ), 
    .cb_discacheinvld         ( cb_discacheinvld           ), 

    .cpu_eventstrmdisable     ( cpu_eventstrmdisable    [NUM_CMPXPES-1:0]   ), 
    .cpu_sys_eventstrmdisable ( cpu_sys_eventstrmdisable[NUM_CMPXPES-1:0]   ), 

    .cpu_ncomplexerrirq       ( cpu_ncomplexerrirq_i                        ),
    .cpu_ncomplexfaultirq     ( cpu_ncomplexfaultirq_i                      ),
    .cpu_sys_complexerrirq    ( cpu_sys_complexerrirq_o                     ),
    .cpu_sys_complexfaultirq  ( cpu_sys_complexfaultirq_o                   ),

    .cpu_ncoreerrirq          ( cpu_ncoreerrirq_i     [NUM_CMPXCORES-1:0]   ),
    .cpu_ncorefaultirq        ( cpu_ncorefaultirq_i   [NUM_CMPXCORES-1:0]   ),
    .cpu_sys_coreerrirq       ( cpu_sys_coreerrirq_o  [NUM_CMPXCORES-1:0]   ),
    .cpu_sys_corefaultirq     ( cpu_sys_corefaultirq_o[NUM_CMPXCORES-1:0]   ),

    .cb_neonqreqn             ( cb_vpuqreqn        ), 
    .cpu_neonqacceptn         ( cpu_vpuqacceptn    ), 
    .cpu_neonqdeny            ( cpu_vpuqdeny       ), 
    .cpu_sys_neon_qaccept     ( cpu_sys_vpu_qaccept), 
    .cpu_sys_neon_qdeny       ( cpu_sys_vpu_qdeny  ), 
    .sys_cpu_neon_qreq        ( sys_cpu_vpu_qreq   )  

  ); 

  perseus_cb_cpu_crg #(
    .SYNC_LEVELS      ( CPU_SYNC_LEVELS ),
    .RESET_CNTR_WIDTH ( 5               ),
    .CMPXABLE         ( CMPXABLE        ),
    .NUM_CMPXCORES    ( NUM_CMPXCORES   ),
    .ASYNC_BRIDGE     ( ASYNC_BRIDGE    )
  ) u_cpu_crg (
    .coreclk                       ( complexclk                                   ), 
    .sys_cpu_clk                   ( sys_cpu_clk     [NUM_CMPXCORES-1:0]          ), 
    .sys_cpu_sharedclk             ( sys_cpu_sharedclk                            ), 
    .sys_cpu_archcgen              ( sys_cpu_archcgen[NUM_CMPXCORES-1:0]          ), 
    .sys_cpu_sharedarchcgen        ( sys_cpu_sharedarchcgen                       ), 
    .wfx_qstate_run                ( wfx_qstate_run_ns[NUM_CMPXCORES-1:0]         ), 
    .clk                           ( coreclk         [NUM_CMPXCORES-1:0]          ), 
    .sharedclk                     ( sharedclk                                    ), 
    .sys_cpu_ncorereset            ( sys_cpu_ncomplexreset  [NUM_CMPXCORES-1:0]   ), 
    .sys_cpu_ncpuporeset           ( sys_cpu_ncomplexporeset[NUM_CMPXCORES-1:0]   ), 

    .sharedvpuclk                  ( sharedvpuclk                                 ), 
    .sys_cpu_sharedvpuclk          ( sys_cpu_sharedvpuclk                         ), 
    .sys_cpu_nsharedreset          ( sys_cpu_nsharedreset                         ), 
    .sys_cpu_nsharedporeset        ( sys_cpu_nsharedporeset                       ), 

    .sys_cpu_nvpureset             ( sys_cpu_nvpureset                            ), 
    .nvpureset                     ( sharedvpureset_n                             ), 

    .sys_cpu_nmbistreset           ( sys_cpu_nmbistreset                          ), 
    .sys_cpu_warmreset_wfxwake     ( sys_cpu_warmreset_wfxwake[NUM_CMPXCORES-1:0] ), 

    .crg_mbistreq                  ( crg_mbistreq                                 ), 

    .crg_warmreset_wfxwake         (                                    ), 

    .ndbgreset                     ( dbgreset_n           [NUM_CMPXCORES-1:0]     ), 
    .warmreset_core_logical        ( warmreset_core_logical[NUM_CMPXCORES-1:0]    ), 
    .nwarmreset                    ( warmreset_n          [NUM_CMPXCORES-1:0]     ), 
    .nsharedwarmreset              ( sharedwarmreset_n                            ), 
    .nshareddbgreset               ( shareddbgreset_n                             ), 

    .sys_cpu_dftcgen               ( sys_cpu_dftcgen                              ), 
    .sys_cpu_dftcoreclkdisable     ( sys_cpu_dftcoreclkdisable                    ), 
    .sys_cpu_dftrstdisable         ( sys_cpu_dftrstdisable[1:0]                   ), 
    .sys_cpu_mbistreq              ( sys_cpu_mbistreq                             ), 

    .wfxqc_cpu_archcgen            ( wfxqc_cpu_archcgen[NUM_CMPXCORES-1:0]        ), 
    .cpu_sys_reset_sync_done       ( cpu_sys_reset_sync_done[NUM_CMPXCORES-1:0]   ), 
    .cpu_sys_sharedreset_sync_done ( cpu_sys_sharedreset_sync_done                ), 
    .cpu_sys_vpureset_sync_done    ( cpu_sys_vpureset_sync_done                   )  
  ); 

endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
