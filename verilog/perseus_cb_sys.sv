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

module perseus_cb_sys
  import perseus_cb_pkg::*;
  import perseus_cb_chi_pkg::*;
  `PERSEUS_CB_SYS_PARAM_DECL
  (

  input  wire logic sclk,        
  input  wire logic atclk,       
  input  wire logic periphclk,   

  input  wire logic [NUM_CMPXCORES-1:0] complexporeset_n, 
  input  wire logic [NUM_CMPXCORES-1:0] complexreset_n,   
  input  wire logic                     sreset_n,         
  input  wire logic                     atreset_n,        

  output      logic [NUM_CMPXCORES-1:0] sys_cpu_clk,
  output      logic [NUM_CMPXCORES-1:0] sys_cpu_ncomplexporeset,
  output      logic [NUM_CMPXCORES-1:0] sys_cpu_ncomplexreset,

  output      logic                     sys_cpu_sharedclk,
  output      logic                     sys_cpu_nsharedporeset,
  output      logic                     sys_cpu_nsharedreset,

  output      logic                     sys_cpu_sharedvpuclk,
  output      logic                     sys_cpu_nvpureset,

  input  wire logic sys_complexclkqreqn_i,
  output      logic cb_complexclkqacceptn_o,
  output      logic cb_complexclkqdeny_o,
  output      logic cb_complexclkqactive_o,

  input  wire logic sys_core0clkqreqn_i,
  output      logic cb_core0clkqacceptn_o,
  output      logic cb_core0clkqdeny_o,
  output      logic cb_core0clkqactive_o,

  input  wire logic sys_core1clkqreqn_i,
  output      logic cb_core1clkqacceptn_o,
  output      logic cb_core1clkqdeny_o,
  output      logic cb_core1clkqactive_o,

  input  wire logic         sys_dftcgen,             
  input  wire logic [1:0]   sys_dftrstdisable,       
  input  wire logic         sys_dftcoreclkdisable,   
  input  wire logic         sys_dftramhold,          
  input  wire logic         sys_dftmcphold,          
  input  wire logic         sys_dftholddisable,      
  input  wire logic         sys_dftstretchclkbypass, 

  output      logic         sys_cpu_dftcgen,
  output      logic [1:0]   sys_cpu_dftrstdisable,
  output      logic         sys_cpu_dftcoreclkdisable,
  output      logic         sys_cpu_dftramhold,
  output      logic         sys_cpu_dftmcphold,
  output      logic         sys_cpu_dftholddisable,
  output      logic         sys_cpu_dftstretchclkbypass,

  input  wire logic mbistreset_n, 
  input  wire logic sys_mbistreq, 

  output      logic sys_cpu_nmbistreset,
  output      logic sys_cpu_mbistreq   ,

  input  wire logic [TSTMP_CMPR_W-1:0]   sys_cntvalue_i   , 
  input  wire logic                      sys_cntvalue_en_i, 

  input  wire logic        sys_eventi,        
  output      logic        cb_evento,         

  input  wire logic        sys_core0preq_i,    
  input  wire logic [5:0]  sys_core0pstate_i,  
  output      logic        cb_core0paccept_o,  
  output      logic        cb_core0pdeny_o,    
  output      logic [17:0] cb_core0pactive_o,  

  input  wire logic        sys_core1preq_i,    
  input  wire logic [5:0]  sys_core1pstate_i,  
  output      logic        cb_core1paccept_o,  
  output      logic        cb_core1pdeny_o,    
  output      logic [17:0] cb_core1pactive_o,  

  input  wire logic        sys_sclkqreqn,      
  output      logic        cb_sclkqacceptn,    
  output      logic        cb_sclkqdeny,       
  output      logic        cb_sclkqactive,     

  input  wire logic        sys_atclkqreqn,     
  output      logic        cb_atclkqacceptn,   
  output      logic        cb_atclkqdeny,      
  output      logic        cb_atclkqactive,    

  output      logic [NUM_CMPXCORES-1:0] sys_cpu_archcgen,
  input  wire logic [NUM_CMPXCORES-1:0] cpu_sys_reset_sync_done,
  output      logic                     sys_cpu_sharedarchcgen,
  input  wire logic                     cpu_sys_sharedreset_sync_done,
  input  wire logic                     cpu_sys_vpureset_sync_done,

  output      logic [NUM_CMPXCORES-1:0] sys_cpu_warmreset_wfxwake,

  input wire logic  [NUM_CMPXCORES-1:0]     cpu_sys_idle_pdeny,
  input wire logic  [NUM_CMPXCORES-1:0]     cpu_sys_idle_paccept,
  output     logic  [NUM_CMPXCORES-1:0]     sys_cpu_idle_preq,
  output     logic  [NUM_CMPXCORES*5-1:0]   sys_cpu_idle_pstate,

  input wire logic  [NUM_CMPXCORES-1:0]     cpu_sys_idle_pactive_run,
  input wire logic  [NUM_CMPXCORES-1:0]     cpu_sys_idle_pactive_warmrst,
  input wire logic  [NUM_CMPXCORES-1:0]     cpu_sys_idle_dbgnopwrdwn,
  input wire logic  [NUM_CMPXPES-1:0]       cpu_sys_idle_wfireqn,
  input wire logic  [NUM_CMPXPES-1:0]       cpu_sys_idle_wfereq,
  input wire logic  [NUM_CMPXCORES-1:0]     cpu_sys_wfx_qstate_run,
  input wire logic  [NUM_CMPXCORES-1:0]     cpu_sys_wfx_qstate_run_ns,

  input  wire logic [NUM_CMPXPES-1:0]   cpu_sys_timer_reset_reqn,
  output      logic [NUM_CMPXPES-1:0]   sys_cpu_timer_reset_ackn,

  input  wire logic                     cpu_sys_vpu_qaccept,
  input  wire logic                     cpu_sys_vpu_qdeny,
  output      logic                     sys_cpu_vpu_qreq,
  input  wire logic                     cpu_sys_vpu_qactive_req,
  output      logic                     sys_cpu_vpu_qactive_ack,

  output      logic                     sys_cpu_discacheinvld,

  output      logic [NUM_CMPXCORES-1:0] sys_cpu_idle_reset_req,
  input  wire logic [NUM_CMPXCORES-1:0] cpu_sys_idle_reset_ack,

  output wire logic [NUM_CMPXCORES-1:0] cb_ncoreerrirq_o     , 
  output wire logic [NUM_CMPXCORES-1:0] cb_ncorefaultirq_o   , 
  output wire logic                     cb_ncomplexerrirq_o  , 
  output wire logic                     cb_ncomplexfaultirq_o, 

  input       logic [NUM_CMPXCORES-1:0] cpu_sys_coreerrirq_i     , 
  input       logic [NUM_CMPXCORES-1:0] cpu_sys_corefaultirq_i   , 
  input       logic                     cpu_sys_complexerrirq_i  , 
  input       logic                     cpu_sys_complexfaultirq_i, 

  input  wire logic [10:0]  sys_chi_nodeid_i,                    
  input  wire logic         cpu_sys_chi_clk_qactive_i,
  output      logic         sys_cpu_chi_clk_qactive_o,

  output      logic   cb_txsactivem0_o,
  input  wire logic   sys_rxsactivem0_i,

  output      logic   cb_txlinkactivereqm0_o,   
  input  wire logic   sys_txlinkactiveackm0_i,  

  input  wire logic   sys_rxlinkactivereqm0_i,  
  output      logic   cb_rxlinkactiveackm0_o,   

  output      logic                             cb_txreq0flitpendm0_o,   
  output      logic                             cb_txreq0linkflitm0_o,   
  output      logic                             cb_txreq0flitvm0_o,      
  output      logic [TXREQ_CB_FLIT_WIDTH-1:0]   cb_txreq0flitm0_o,       
  input  wire logic                             sys_txreq0lcrdvm0_i,     

  output      logic                             cb_txreq1flitpendm0_o,   
  output      logic                             cb_txreq1linkflitm0_o,   
  output      logic                             cb_txreq1flitvm0_o,      
  output      logic [TXREQ_CB_FLIT_WIDTH-1:0]   cb_txreq1flitm0_o,       
  input  wire logic                             sys_txreq1lcrdvm0_i,     

  output      logic                             cb_txrsp0flitpendm0_o,   
  output      logic                             cb_txrsp0linkflitm0_o,   
  output      logic                             cb_txrsp0flitvm0_o,      
  output      logic [TXRSP_CB_FLIT_WIDTH-1:0]   cb_txrsp0flitm0_o,       
  input  wire logic                             sys_txrsp0lcrdvm0_i,     

  output      logic                             cb_txdat0flitpendm0_o,   
  output      logic                             cb_txdat0linkflitm0_o,   
  output      logic                             cb_txdat0flitvm0_o,      
  output      logic [TXDAT_CB_FLIT_WIDTH-1:0]   cb_txdat0flitm0_o,       
  input  wire logic                             sys_txdat0lcrdvm0_i,     

  output      logic                             cb_txdat1flitpendm0_o,   
  output      logic                             cb_txdat1linkflitm0_o,   
  output      logic                             cb_txdat1flitvm0_o,      
  output      logic [TXDAT_CB_FLIT_WIDTH-1:0]   cb_txdat1flitm0_o,       
  input  wire logic                             sys_txdat1lcrdvm0_i,     

  input  wire logic                             sys_rxsnp0flitpendm0_i,  
  input  wire logic                             sys_rxsnp0linkflitm0_i,  
  input  wire logic                             sys_rxsnp0flitvm0_i,     
  input  wire logic [RXSNP_CB_FLIT_WIDTH-1:0]   sys_rxsnp0flitm0_i,      
  output      logic                             cb_rxsnp0lcrdvm0_o,      
  output      logic                             cb_rxsnp0speclcrdvm0_o,  

  input  wire logic                             sys_rxrsp0flitpendm0_i,  
  input  wire logic                             sys_rxrsp0linkflitm0_i,  
  input  wire logic                             sys_rxrsp0flitvm0_i,     
  input  wire logic [RXRSP_CB_FLIT_WIDTH-1:0]   sys_rxrsp0flitm0_i,      
  output      logic                             cb_rxrsp0lcrdvm0_o,      
  output      logic                             cb_rxrsp0speclcrdvm0_o,  

  input  wire logic                             sys_rxrsp1flitpendm0_i,  
  input  wire logic                             sys_rxrsp1linkflitm0_i,  
  input  wire logic                             sys_rxrsp1flitvm0_i,     
  input  wire logic [RXRSP_CB_FLIT_WIDTH-1:0]   sys_rxrsp1flitm0_i,      
  output      logic                             cb_rxrsp1lcrdvm0_o,      
  output      logic                             cb_rxrsp1speclcrdvm0_o,  

  input  wire logic                             sys_rxrsp2flitpendm0_i,  
  input  wire logic                             sys_rxrsp2linkflitm0_i,  
  input  wire logic                             sys_rxrsp2flitvm0_i,     
  input  wire logic [RXRSP_CB_FLIT_WIDTH-1:0]   sys_rxrsp2flitm0_i,      
  output      logic                             cb_rxrsp2lcrdvm0_o,      
  output      logic                             cb_rxrsp2speclcrdvm0_o,  

  input  wire logic                             sys_rxrsp3flitpendm0_i,  
  input  wire logic                             sys_rxrsp3linkflitm0_i,  
  input  wire logic                             sys_rxrsp3flitvm0_i,     
  input  wire logic [RXRSP_CB_FLIT_WIDTH-1:0]   sys_rxrsp3flitm0_i,      
  output      logic                             cb_rxrsp3lcrdvm0_o,      
  output      logic                             cb_rxrsp3speclcrdvm0_o,  

  input  wire logic                             sys_rxdat0flitpendm0_i,  
  input  wire logic                             sys_rxdat0linkflitm0_i,  
  input  wire logic                             sys_rxdat0flitvm0_i,     
  input  wire logic [RXDAT_CB_FLIT_WIDTH-1:0]   sys_rxdat0flitm0_i,      
  output      logic                             cb_rxdat0lcrdvm0_o,      
  output      logic                             cb_rxdat0speclcrdvm0_o,  

  input  wire logic                             sys_rxdat1flitpendm0_i,  
  input  wire logic                             sys_rxdat1linkflitm0_i,  
  input  wire logic                             sys_rxdat1flitvm0_i,     
  input  wire logic [RXDAT_CB_FLIT_WIDTH-1:0]   sys_rxdat1flitm0_i,      
  output      logic                             cb_rxdat1lcrdvm0_o,      
  output      logic                             cb_rxdat1speclcrdvm0_o,  

  output      logic         cb_syscoreqm0_o,  
  input  wire logic         sys_syscoackm0_i, 

  output      logic         sys_cpu_syscoackm0_o,
  input  wire logic         cpu_sys_syscoreqm0_i,

  output      logic         sys_cpu_chi_rxlinkactivereqm0_o,
  output      logic         sys_cpu_chi_txlinkactiveackm0_o,
  input  wire logic         cpu_sys_chi_txlinkactivereqm0_i,
  input  wire logic         cpu_sys_chi_rxlinkactiveackm0_i,

  input  wire logic         cpu_sys_chi_powerdown_qreqnm0_i,
  output      logic         sys_cpu_chi_powerdown_qacceptnm0_o,
  output      logic         sys_cpu_chi_powerdown_qdenym0_o,

  output      logic         sys_cpu_chi_powerdown_qactivem0_o,

  output      logic         sys_cpu_chi_fifo_ptr_reset_reqm0_o,
  input  wire logic         cpu_sys_chi_fifo_ptr_reset_ackm0_i,
  input  wire logic         cpu_sys_chi_fifo_ptr_reset_reqm0_i,
  output      logic         sys_cpu_chi_fifo_ptr_reset_ackm0_o,

  input  wire logic         cpu_sys_chi_txsactivem0_i,

  input  wire logic [TXREQ_FIFO_DEPTH-1:0]                      cpu_sys_chi_txreq0_wptrm0_i,
  input  wire logic [TXREQ_FIFO_DEPTH*TXREQ_INT_FLIT_WIDTH-1:0] cpu_sys_chi_txreq0_fifo_datam0_i,
  output      logic [TXREQ_FIFO_DEPTH-1:0]                      sys_cpu_chi_txreq0_rptrm0_o,

  input  wire logic [TXRSP_FIFO_DEPTH-1:0]                      cpu_sys_chi_txrsp0_wptrm0_i,
  input  wire logic [TXRSP_FIFO_DEPTH*TXRSP_INT_FLIT_WIDTH-1:0] cpu_sys_chi_txrsp0_fifo_datam0_i,
  output      logic [TXRSP_FIFO_DEPTH-1:0]                      sys_cpu_chi_txrsp0_rptrm0_o,

  input  wire logic [TXDAT_FIFO_DEPTH-1:0]                      cpu_sys_chi_txdat0_wptrm0_i,
  input  wire logic [TXDAT_FIFO_DEPTH*TXDAT_INT_FLIT_WIDTH-1:0] cpu_sys_chi_txdat0_fifo_datam0_i,
  output      logic [TXDAT_FIFO_DEPTH-1:0]                      sys_cpu_chi_txdat0_rptrm0_o,

  output      logic [RXSNP_FIFO_DEPTH-1:0]                      sys_cpu_chi_rxsnp0_wptrm0_o,
  output      logic [RXSNP_FIFO_DEPTH*RXSNP_INT_FLIT_WIDTH-1:0] sys_cpu_chi_rxsnp0_fifo_datam0_o,
  input  wire logic [RXSNP_FIFO_DEPTH-1:0]                      cpu_sys_chi_rxsnp0_rptrm0_i,

  output      logic [RXRSP_FIFO_DEPTH-1:0]                      sys_cpu_chi_rxrsp0_wptrm0_o,
  output      logic [RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0] sys_cpu_chi_rxrsp0_fifo_datam0_o,
  input  wire logic [RXRSP_FIFO_DEPTH-1:0]                      cpu_sys_chi_rxrsp0_rptrm0_i,

  output      logic [RXRSP_FIFO_DEPTH-1:0]                      sys_cpu_chi_rxrsp1_wptrm0_o,
  output      logic [RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0] sys_cpu_chi_rxrsp1_fifo_datam0_o,
  input  wire logic [RXRSP_FIFO_DEPTH-1:0]                      cpu_sys_chi_rxrsp1_rptrm0_i,

  output      logic [RXDAT_FIFO_DEPTH-1:0]                      sys_cpu_chi_rxdat0_wptrm0_o,
  output      logic [RXDAT_FIFO_DEPTH*RXDAT_INT_FLIT_WIDTH-1:0] sys_cpu_chi_rxdat0_fifo_datam0_o,
  input  wire logic [RXDAT_FIFO_DEPTH-1:0]                      cpu_sys_chi_rxdat0_rptrm0_i,

  input  wire logic                             cpu_sys_chi_txreq0flitpendm0_i,
  input  wire logic                             cpu_sys_chi_txreq0linkflitm0_i,
  input  wire logic                             cpu_sys_chi_txreq0flitvm0_i,
  input  wire logic [TXREQ_CPU_FLIT_WIDTH-1:0]  cpu_sys_chi_txreq0flitm0_i,
  output      logic                             sys_cpu_chi_txreq0lcrdvm0_o,

  input  wire logic                             cpu_sys_chi_txrsp0flitpendm0_i,
  input  wire logic                             cpu_sys_chi_txrsp0linkflitm0_i,
  input  wire logic                             cpu_sys_chi_txrsp0flitvm0_i,
  input  wire logic [TXRSP_CPU_FLIT_WIDTH-1:0]  cpu_sys_chi_txrsp0flitm0_i,
  output      logic                             sys_cpu_chi_txrsp0lcrdvm0_o,

  input  wire logic                             cpu_sys_chi_txdat0flitpendm0_i,
  input  wire logic                             cpu_sys_chi_txdat0linkflitm0_i,
  input  wire logic                             cpu_sys_chi_txdat0flitvm0_i,
  input  wire logic [TXDAT_CPU_FLIT_WIDTH-1:0]  cpu_sys_chi_txdat0flitm0_i,
  output      logic                             sys_cpu_chi_txdat0lcrdvm0_o,

  output      logic                             sys_cpu_chi_rxsnp0flitpendm0_o,
  output      logic                             sys_cpu_chi_rxsnp0linkflitm0_o,
  output      logic                             sys_cpu_chi_rxsnp0flitvm0_o,
  output      logic [RXSNP_CPU_FLIT_WIDTH-1:0]  sys_cpu_chi_rxsnp0flitm0_o,
  input  wire logic                             cpu_sys_chi_rxsnp0lcrdvm0_i,
  input  wire logic                             cpu_sys_chi_rxsnp0speclcrdvm0_i,

  output      logic                             sys_cpu_chi_rxrsp0flitpendm0_o,
  output      logic                             sys_cpu_chi_rxrsp0linkflitm0_o,
  output      logic                             sys_cpu_chi_rxrsp0flitvm0_o,
  output      logic [RXRSP_CPU_FLIT_WIDTH-1:0]  sys_cpu_chi_rxrsp0flitm0_o,
  input  wire logic                             cpu_sys_chi_rxrsp0lcrdvm0_i,
  input  wire logic                             cpu_sys_chi_rxrsp0speclcrdvm0_i,

  output      logic                             sys_cpu_chi_rxrsp1flitpendm0_o,
  output      logic                             sys_cpu_chi_rxrsp1linkflitm0_o,
  output      logic                             sys_cpu_chi_rxrsp1flitvm0_o,
  output      logic [RXRSP_CPU_FLIT_WIDTH-1:0]  sys_cpu_chi_rxrsp1flitm0_o,
  input  wire logic                             cpu_sys_chi_rxrsp1lcrdvm0_i,
  input  wire logic                             cpu_sys_chi_rxrsp1speclcrdvm0_i,

  output      logic                             sys_cpu_chi_rxdat0flitpendm0_o,
  output      logic                             sys_cpu_chi_rxdat0linkflitm0_o,
  output      logic                             sys_cpu_chi_rxdat0flitvm0_o,
  output      logic [RXDAT_CPU_FLIT_WIDTH-1:0]  sys_cpu_chi_rxdat0flitm0_o,
  input  wire logic                             cpu_sys_chi_rxdat0lcrdvm0_i,
  input  wire logic                             cpu_sys_chi_rxdat0speclcrdvm0_i,


  input  wire logic                   cpu_sys_elastopclock,
  output      logic                   cb_elastopclock,        

  output      logic [NUM_CMPXPES-1:0] cb_coreinstrret,        
  output      logic [NUM_CMPXPES-1:0] cb_coreinstrrun,        

  input  wire logic [NUM_CMPXPES-1:0] cpu_sys_coreinstrret_req,
  output      logic [NUM_CMPXPES-1:0] sys_cpu_coreinstrret_ack,

  input  wire logic                   sys_atready, 
  input  wire logic                   sys_afvalid, 
  output      logic [ATB_TDATA_W-1:0] cb_atdata  , 
  output      logic                   cb_atvalid , 
  output      logic [ATB_BYTES_W-1:0] cb_atbytes , 
  output      logic                   cb_afready , 
  output      logic [ATB_ID_W-1:0]    cb_atid    , 
  output      logic                   cb_atwakeup, 
  input  wire logic                   sys_syncreq, 

  input  wire logic [ATB_FIFO_DEPTH-1:0]    cpu_sys_atb_wptr,
  output      logic [ATB_FIFO_DEPTH-1:0]    sys_cpu_atb_rptr,
  input  wire logic [ATB_FIFO_DEPTH*ATB_FIFO_WIDTH-1:0] cpu_sys_atb_fifo_data,
  output      logic sys_cpu_atb_flushreq,
  input  wire logic cpu_sys_atb_flushack,
  input  wire logic cpu_sys_atb_flushen ,

  input  wire logic cpu_sys_atb_powerdown_qreqn   ,
  output      logic sys_cpu_atb_powerdown_qacceptn,
  output      logic sys_cpu_atb_powerdown_qdeny   ,

  input  wire logic cpu_sys_atb_syncreq_ack,
  output      logic sys_cpu_atb_syncreq_req,

  input  wire logic cpu_sys_atb_clk_qactive,
  output      logic sys_cpu_atb_powerdown_qactive,

  input  wire logic cpu_sys_atb_fifo_ptr_reset_req,
  output      logic sys_cpu_atb_fifo_ptr_reset_ack,

  output wire logic                          cb_cstvalid_o , 
  output wire logic                          cb_cstlast_o  , 
  output wire logic [TDATA_W-1:0]            cb_cstdata_o  , 
  output wire logic [PKTID_W+XPT_PEID_W-1:0] cb_cstid_o    , 
  output wire logic [TUSER_W-1:0]            cb_cstuser_o  , 
  input  wire logic                          sys_cstready_i, 

  input  wire logic                          sys_sctvalid_i, 
  input  wire logic                          sys_sctlast_i , 
  input  wire logic [TDATA_W-1:0]            sys_sctdata_i , 
  input  wire logic [PKTID_W+XPT_PEID_W-1:0] sys_sctid_i   , 
  input  wire logic [TUSER_W-1:0]            sys_sctuser_i , 
  output wire logic                          cb_sctready_o , 

  input  wire logic                    [AXI_STREAM_FIFO_DEPTH-1:0] cpu_sys_axistream_cs_wptr,
  input  wire logic [(AXI_STREAM_PAYLD_W*AXI_STREAM_FIFO_DEPTH)-1:0] cpu_sys_axistream_cs_fifo_data,
  output      logic                    [AXI_STREAM_FIFO_DEPTH-1:0] sys_cpu_axistream_cs_rptr,

  output      logic                    [AXI_STREAM_FIFO_DEPTH-1:0] sys_cpu_axistream_sc_wptr,
  output      logic [(AXI_STREAM_PAYLD_W*AXI_STREAM_FIFO_DEPTH)-1:0] sys_cpu_axistream_sc_fifo_data,
  input  wire logic                    [AXI_STREAM_FIFO_DEPTH-1:0] cpu_sys_axistream_sc_rptr,

  input  wire logic cpu_sys_axistream_powerdown_qreqn,
  output      logic sys_cpu_axistream_powerdown_qacceptn,
  output      logic sys_cpu_axistream_powerdown_qdeny,

  input  wire logic cpu_sys_axistream_clk_qactive,
  output      logic sys_cpu_axistream_powerdown_qactive,
  output      logic sys_cpu_axistream_clk_qactive,

  output      logic sys_cpu_axistream_fifo_ptr_reset_req,
  input  wire logic cpu_sys_axistream_fifo_ptr_reset_ack,
  input  wire logic cpu_sys_axistream_fifo_ptr_reset_req,
  output      logic sys_cpu_axistream_fifo_ptr_reset_ack,

  input  wire logic sys_sctwakeup_i,
  output      logic cb_cstwakeup_o,

  output      logic [NUM_CMPXPES-1:0] sys_cpu_eventi_req,
  input  wire logic [NUM_CMPXPES-1:0] cpu_sys_eventi_ack,

  input  wire logic                   cpu_sys_evento_req,
  output      logic                   sys_cpu_evento_ack,

  input  wire logic                   cpu_sys_event_powerdown_qreqn,
  output      logic                   sys_cpu_event_powerdown_qacceptn,

  input  wire logic [NUM_CMPXPES-1:0] cpu_sys_eventstrmdisable,

  output      logic                    sys_cpu_timestamp_req,
  output      logic [TSTMP_FULL_W-1:0] sys_cpu_timestamp_payload,
  input  wire logic                    cpu_sys_timestamp_ack,

  output      logic                   sys_cpu_spcnt_req,
  output      logic [SPCNT_WIDTH:0]   sys_cpu_spcnt_payload,
  input  wire logic                   cpu_sys_spcnt_ack,

  input  wire logic                   cpu_sys_timestamp_powerdown_qreqn,
  output      logic                   sys_cpu_timestamp_powerdown_qacceptn
);

  localparam NUM_THREADS = NUM_CMPXCORES/NUM_CMPXPES;

  logic [NUM_CMPXPES-1:0] tm_axis_ncnthpirq   ;
  logic [NUM_CMPXPES-1:0] tm_axis_ncnthvirq   ;
  logic [NUM_CMPXPES-1:0] tm_axis_ncnthpsirq  ;
  logic [NUM_CMPXPES-1:0] tm_axis_ncnthvsirq  ;
  logic [NUM_CMPXPES-1:0] tm_axis_ncntpnsirq  ;
  logic [NUM_CMPXPES-1:0] tm_axis_ncntpsirq   ;
  logic [NUM_CMPXPES-1:0] tm_axis_ncntvirq    ;

  logic [NUM_CMPXPES-1:0] axis_tm_virq  ;
  logic [NUM_CMPXPES-1:0] axis_tm_vfiq  ;
  logic [NUM_CMPXPES-1:0] axis_tm_irq   ;
  logic [NUM_CMPXPES-1:0] axis_tm_fiq   ;

  logic         [NUM_CMPXCORES-1:0]  cpm_archcgen;
  logic                              cpm_archsharedcgen;
  logic         [NUM_CMPXPES-1:0]    cpm_tmresetreq;
  logic         [NUM_CMPXPES-1:0]    cpu_sys_eventstrmdisable_sync;
  logic         [NUM_CMPXCORES-1:0]  crg_reset_sync_done;
  logic                              nvpureset_int;
  logic                              vpureset_sync_done;
  logic         [NUM_CMPXPES-1:0]    event_cpu_wakeup;
  logic                              force_rcg_enable;
  logic         [NUM_CMPXCORES-1:0]  complexreset_int;
  logic                              vpu_qactive;
  logic                              nsysporeset;
  logic                              nsysreset;
  logic         [NUM_CMPXCORES-1:0]  sysreset_core_logical;
  logic         [NUM_CMPXCORES-1:0]  sysporeset_core_logical;

  xpt_sri_req_t [NUM_CMPXCORES-1:0]  axis_tm_srireq;
  xpt_sri_resp_t[NUM_CMPXCORES-1:0]  tm_axis_sriresp;
  logic [NUM_CMPXCORES-1:0][31:0]    tm0_pwr_ctlr;
  logic [63:0]                       tm0_spcnt;
  logic                              tm0_spcnten;
  logic                              tm0_spcntpct;
  logic [NUM_CMPXCORES-1:0][31:0]    tm1_pwr_ctlr;
  logic [10:0]                       tm_cntvalueb;
  logic [NUM_CMPXCORES-1:0]          tm_legacy_irq_wakeup;
  logic [NUM_CMPXCORES-1:0]          tm_simd_ret_ctrl_change;
  logic [NUM_CMPXCORES-1:0]          wfx_ret_allowed;
  logic [NUM_CMPXCORES-1:0]          cpm_block_event;
  logic [NUM_CMPXPES-1:0]            tm_wfe_event;
  logic [TSTMP_FULL_W-1:0]           sys_cntvalue;
  logic                              sys_cntvalue_en;

  logic cmpx_syscoreq_async      ;
  logic cmpx_syscoreq_sync       ;
  logic chi_syscoackm0           ;
  logic chi_syscoackm1           ;
  logic chi_cpu_wakeup           ;
  logic chi_sclk_qacceptn        ;
  logic chi_sclk_qactive         ;
  logic chi_sclk_qdeny           ;
  logic chi_sclk_qreqn           ;

  logic chi_cpu_wakeupm0         ;
  logic chi_sclk_qacceptnm0      ;
  logic chi_sclk_qactivem0       ;
  logic chi_sclk_qdenym0         ;
  logic chi_sclk_qreqnm0         ;
  logic cpu_sys_chi_clk_qactivem0;

  logic chi_cpu_wakeupm1         ;
  logic chi_sclk_qacceptnm1      ;
  logic chi_sclk_qactivem1       ;
  logic chi_sclk_qdenym1         ;
  logic chi_sclk_qreqnm1         ;
  logic cpu_sys_chi_clk_qactivem1;

  logic [NUM_CMPXCORES-1:0]  cpm_axist_off_noret;
  logic [NUM_CMPXCORES-1:0]  cpm_axist_semioff_noret;
  logic                      cpm_chi_powerdown;
  logic                      block_interface_pwrdn;

  logic crg_blankreq;
  logic cmpx_blankack;


  logic                             sys_rxrsp00flitpendm0;
  logic                             sys_rxrsp00linkflitm0;
  logic                             sys_rxrsp00flitvm0;
  logic [RXRSP_CB_FLIT_WIDTH-1:0]   sys_rxrsp00flitm0;
  logic                             cb_rxrsp00lcrdvm0;
  logic                             cb_rxrsp00speclcrdvm0;

  logic                             sys_rxrsp01flitpendm0;
  logic                             sys_rxrsp01linkflitm0;
  logic                             sys_rxrsp01flitvm0;
  logic [RXRSP_CB_FLIT_WIDTH-1:0]   sys_rxrsp01flitm0;
  logic                             cb_rxrsp01lcrdvm0;
  logic                             cb_rxrsp01speclcrdvm0;

  logic                             sys_rxrsp10flitpendm0;
  logic                             sys_rxrsp10linkflitm0;
  logic                             sys_rxrsp10flitvm0;
  logic [RXRSP_CB_FLIT_WIDTH-1:0]   sys_rxrsp10flitm0;
  logic                             cb_rxrsp10lcrdvm0;
  logic                             cb_rxrsp10speclcrdvm0;

  logic                             sys_rxrsp11flitpendm0;
  logic                             sys_rxrsp11linkflitm0;
  logic                             sys_rxrsp11flitvm0;
  logic [RXRSP_CB_FLIT_WIDTH-1:0]   sys_rxrsp11flitm0;
  logic                             cb_rxrsp11lcrdvm0;
  logic                             cb_rxrsp11speclcrdvm0;



  localparam DOUBLE_PUMPED_INT = DOUBLE_PUMPED & ASYNC_BRIDGE;

  generate if (REPLICATED_RXRSP & ~(DOUBLE_PUMPED_INT)) begin: g_cb_chi_alias
    assign sys_rxrsp00flitpendm0    = sys_rxrsp0flitpendm0_i;
    assign sys_rxrsp00linkflitm0    = sys_rxrsp0linkflitm0_i;
    assign sys_rxrsp00flitvm0       = sys_rxrsp0flitvm0_i;
    assign sys_rxrsp00flitm0        = sys_rxrsp0flitm0_i;
    assign   cb_rxrsp0lcrdvm0_o     = cb_rxrsp00lcrdvm0;
    assign   cb_rxrsp0speclcrdvm0_o = cb_rxrsp00speclcrdvm0;

    assign sys_rxrsp10flitpendm0    = sys_rxrsp1flitpendm0_i;
    assign sys_rxrsp10linkflitm0    = sys_rxrsp1linkflitm0_i;
    assign sys_rxrsp10flitvm0       = sys_rxrsp1flitvm0_i;
    assign sys_rxrsp10flitm0        = sys_rxrsp1flitm0_i;
    assign   cb_rxrsp1lcrdvm0_o     = cb_rxrsp10lcrdvm0;
    assign   cb_rxrsp1speclcrdvm0_o = cb_rxrsp10speclcrdvm0;

    assign sys_rxrsp01flitpendm0    = sys_rxrsp2flitpendm0_i;
    assign sys_rxrsp01linkflitm0    = sys_rxrsp2linkflitm0_i;
    assign sys_rxrsp01flitvm0       = sys_rxrsp2flitvm0_i;
    assign sys_rxrsp01flitm0        = sys_rxrsp2flitm0_i;
    assign   cb_rxrsp2lcrdvm0_o     = cb_rxrsp01lcrdvm0;
    assign   cb_rxrsp2speclcrdvm0_o = cb_rxrsp01speclcrdvm0;

    assign sys_rxrsp11flitpendm0    = sys_rxrsp3flitpendm0_i;
    assign sys_rxrsp11linkflitm0    = sys_rxrsp3linkflitm0_i;
    assign sys_rxrsp11flitvm0       = sys_rxrsp3flitvm0_i;
    assign sys_rxrsp11flitm0        = sys_rxrsp3flitm0_i;
    assign   cb_rxrsp3lcrdvm0_o     = cb_rxrsp11lcrdvm0;
    assign   cb_rxrsp3speclcrdvm0_o = cb_rxrsp11speclcrdvm0;

  end else begin : cb_chi_noalias
    assign sys_rxrsp00flitpendm0    = sys_rxrsp0flitpendm0_i;
    assign sys_rxrsp00linkflitm0    = sys_rxrsp0linkflitm0_i;
    assign sys_rxrsp00flitvm0       = sys_rxrsp0flitvm0_i;
    assign sys_rxrsp00flitm0        = sys_rxrsp0flitm0_i;
    assign   cb_rxrsp0lcrdvm0_o     = cb_rxrsp00lcrdvm0;
    assign   cb_rxrsp0speclcrdvm0_o = cb_rxrsp00speclcrdvm0;

    assign sys_rxrsp01flitpendm0    = sys_rxrsp1flitpendm0_i;
    assign sys_rxrsp01linkflitm0    = sys_rxrsp1linkflitm0_i;
    assign sys_rxrsp01flitvm0       = sys_rxrsp1flitvm0_i;
    assign sys_rxrsp01flitm0        = sys_rxrsp1flitm0_i;
    assign   cb_rxrsp1lcrdvm0_o     = cb_rxrsp01lcrdvm0;
    assign   cb_rxrsp1speclcrdvm0_o = cb_rxrsp01speclcrdvm0;

    assign sys_rxrsp10flitpendm0    = sys_rxrsp2flitpendm0_i;
    assign sys_rxrsp10linkflitm0    = sys_rxrsp2linkflitm0_i;
    assign sys_rxrsp10flitvm0       = sys_rxrsp2flitvm0_i;
    assign sys_rxrsp10flitm0        = sys_rxrsp2flitm0_i;
    assign   cb_rxrsp2lcrdvm0_o     = cb_rxrsp10lcrdvm0;
    assign   cb_rxrsp2speclcrdvm0_o = cb_rxrsp10speclcrdvm0;

    assign sys_rxrsp11flitpendm0    = sys_rxrsp3flitpendm0_i;
    assign sys_rxrsp11linkflitm0    = sys_rxrsp3linkflitm0_i;
    assign sys_rxrsp11flitvm0       = sys_rxrsp3flitvm0_i;
    assign sys_rxrsp11flitm0        = sys_rxrsp3flitm0_i;
    assign   cb_rxrsp3lcrdvm0_o     = cb_rxrsp11lcrdvm0;
    assign   cb_rxrsp3speclcrdvm0_o = cb_rxrsp11speclcrdvm0;

  end
  endgenerate




  xpt_axi_payld_t sys_sc_payld_i;
  xpt_axi_payld_t cb_cs_payld_o;

  logic axistream_cpu_wakeup;

  perseus_cb_sys_gluelogic #(
    .NUM_CHI        ( NUM_CHI         ),
    .SYS_SYNC_LEVELS( SYS_SYNC_LEVELS ),
    .ASYNC_BRIDGE   ( ASYNC_BRIDGE    )
  ) u_sys_gluelogic (
    .clk(sclk),
    .reset_n(sreset_n),

    .cmpx_syscoreq_i       (cmpx_syscoreq_async),
    .cmpx_syscoreq_o       (cmpx_syscoreq_sync),
    .chi_syscoackm0_i      (chi_syscoackm0),
    .sys_cpu_syscoack_o    (sys_cpu_syscoackm0_o),

    .chi_cpu_wakeup_o      (chi_cpu_wakeup  ),
    .chi_cpu_wakeupm0_i    (chi_cpu_wakeupm0),

    .chi_sclk_qacceptn_o   (chi_sclk_qacceptn  ),
    .chi_sclk_qacceptnm0_i (chi_sclk_qacceptnm0),

    .chi_sclk_qactive_o    (chi_sclk_qactive  ),
    .chi_sclk_qactivem0_i  (chi_sclk_qactivem0),
    .chi_clus_qactivem0_i  (sys_rxsactivem0_i),

    .chi_sclk_qdeny_o      (chi_sclk_qdeny  ),
    .chi_sclk_qdenym0_i    (chi_sclk_qdenym0),

    .chi_sclk_qreqn_i      (chi_sclk_qreqn  ),
    .chi_sclk_qreqnm0_o    (chi_sclk_qreqnm0),

    .cpm_chi_powerdown     (cpm_chi_powerdown),
    .block_interface_pwrdn (block_interface_pwrdn),

    .cpu_sys_chi_clk_qactive_i   (cpu_sys_chi_clk_qactive_i),
    .cpu_sys_chi_clk_qactivem0_o (cpu_sys_chi_clk_qactivem0),

    .chi_syscoackm1_i      (chi_syscoackm1),
    .chi_cpu_wakeupm1_i    (chi_cpu_wakeupm1),
    .chi_sclk_qacceptnm1_i (chi_sclk_qacceptnm1),
    .chi_sclk_qactivem1_i  (chi_sclk_qactivem1),
    .chi_sclk_qdenym1_i    (chi_sclk_qdenym1),
    .chi_sclk_qreqnm1_o    (chi_sclk_qreqnm1),
    .cpu_sys_chi_clk_qactivem1_o (cpu_sys_chi_clk_qactivem1)
  );


  perseus_cb_sys_chi `PERSEUS_CB_SYS_CHI_PARAM_INST u_chi0 (
    .sclk                  ( sclk ),
    .nsreset               ( sreset_n ),
    .sys_dftcgen           ( sys_dftcgen ),

    .cpm_syscoreq          ( cmpx_syscoreq_sync     ),
    .sys_cpu_syscoack      ( chi_syscoackm0         ),

    .chi_sclk_qacceptn     ( chi_sclk_qacceptnm0 ),
    .chi_sclk_qactive      ( chi_sclk_qactivem0  ),
    .chi_sclk_qdeny        ( chi_sclk_qdenym0    ),
    .chi_sclk_qreqn        ( chi_sclk_qreqnm0    ),

    .chi_cpu_wakeup        ( chi_cpu_wakeupm0 ),

    .cb_txsactive          ( cb_txsactivem0_o ),
    .cpu_sys_chi_txsactive ( cpu_sys_chi_txsactivem0_i ),
    .sys_rxsactive         ( sys_rxsactivem0_i ),

    .cb_rxlinkactiveack    ( cb_rxlinkactiveackm0_o  ),
    .sys_rxlinkactivereq   ( sys_rxlinkactivereqm0_i ),

    .cb_txlinkactivereq    ( cb_txlinkactivereqm0_o  ),
    .sys_txlinkactiveack   ( sys_txlinkactiveackm0_i ),

    .block_interface_pwrdn ( block_interface_pwrdn ),

    .cpu_sys_chi_clk_qactive          ( cpu_sys_chi_clk_qactivem0 ),
    .sys_cpu_chi_clk_qactive          (  ),

    .cpu_sys_chi_powerdown_qreqn      ( cpu_sys_chi_powerdown_qreqnm0_i ),
    .sys_cpu_chi_powerdown_qacceptn   ( sys_cpu_chi_powerdown_qacceptnm0_o ),
    .sys_cpu_chi_powerdown_qactive    ( sys_cpu_chi_powerdown_qactivem0_o ),
    .sys_cpu_chi_powerdown_qdeny      ( sys_cpu_chi_powerdown_qdenym0_o ),

    .cpu_sys_chi_rxlinkactiveack      ( cpu_sys_chi_rxlinkactiveackm0_i ),
    .sys_cpu_chi_rxlinkactivereq      ( sys_cpu_chi_rxlinkactivereqm0_o ),

    .cpu_sys_chi_txlinkactivereq      ( cpu_sys_chi_txlinkactivereqm0_i ),
    .sys_cpu_chi_txlinkactiveack      ( sys_cpu_chi_txlinkactiveackm0_o ),

    .sys_cpu_chi_fifo_ptr_reset_req   ( sys_cpu_chi_fifo_ptr_reset_reqm0_o ),
    .cpu_sys_chi_fifo_ptr_reset_ack   ( cpu_sys_chi_fifo_ptr_reset_ackm0_i ),
    .cpu_sys_chi_fifo_ptr_reset_req   ( cpu_sys_chi_fifo_ptr_reset_reqm0_i ),
    .sys_cpu_chi_fifo_ptr_reset_ack   ( sys_cpu_chi_fifo_ptr_reset_ackm0_o ),

    .cb_syscoreq       ( cb_syscoreqm0_o ),
    .sys_syscoack      ( sys_syscoackm0_i ),

    .cb_txdatflit      ( {cb_txdat1flitm0_o[TXDAT_CB_FLIT_WIDTH-1:0], cb_txdat0flitm0_o[TXDAT_CB_FLIT_WIDTH-1:0]} ) ,
    .cb_txdatflitpend  ( {cb_txdat1flitpendm0_o, cb_txdat0flitpendm0_o} ) ,
    .cb_txdatflitv     ( {cb_txdat1flitvm0_o, cb_txdat0flitvm0_o} ) ,
    .cb_txdatlinkflit  ( {cb_txdat1linkflitm0_o, cb_txdat0linkflitm0_o} ) ,
    .sys_txdatlcrdv    ( {sys_txdat1lcrdvm0_i, sys_txdat0lcrdvm0_i} ) ,

    .cb_txreqflit      ( {cb_txreq1flitm0_o[TXREQ_CB_FLIT_WIDTH-1:0], cb_txreq0flitm0_o[TXREQ_CB_FLIT_WIDTH-1:0]} ) ,
    .cb_txreqflitpend  ( {cb_txreq1flitpendm0_o, cb_txreq0flitpendm0_o} ) ,
    .cb_txreqflitv     ( {cb_txreq1flitvm0_o, cb_txreq0flitvm0_o} ) ,
    .cb_txreqlinkflit  ( {cb_txreq1linkflitm0_o, cb_txreq0linkflitm0_o} ) ,
    .sys_txreqlcrdv    ( {sys_txreq1lcrdvm0_i, sys_txreq0lcrdvm0_i} ) ,

    .cb_txrspflit      ( cb_txrsp0flitm0_o[TXRSP_CB_FLIT_WIDTH-1:0] ) ,
    .cb_txrspflitpend  ( cb_txrsp0flitpendm0_o ) ,
    .cb_txrspflitv     ( cb_txrsp0flitvm0_o ) ,
    .cb_txrsplinkflit  ( cb_txrsp0linkflitm0_o ) ,
    .sys_txrsplcrdv    ( sys_txrsp0lcrdvm0_i ) ,

    .cb_rxdatlcrdv     ( {cb_rxdat1lcrdvm0_o, cb_rxdat0lcrdvm0_o} ) ,
    .cb_rxdatspeclcrdv ( {cb_rxdat1speclcrdvm0_o, cb_rxdat0speclcrdvm0_o} ) ,
    .sys_rxdatflit     ( {sys_rxdat1flitm0_i[RXDAT_CB_FLIT_WIDTH-1:0], sys_rxdat0flitm0_i[ RXDAT_CB_FLIT_WIDTH-1:0]} ) ,
    .sys_rxdatflitpend ( {sys_rxdat1flitpendm0_i, sys_rxdat0flitpendm0_i} ) ,
    .sys_rxdatflitv    ( {sys_rxdat1flitvm0_i, sys_rxdat0flitvm0_i} ) ,
    .sys_rxdatlinkflit ( {sys_rxdat1linkflitm0_i, sys_rxdat0linkflitm0_i} ) ,

    .cb_rxrsp0lcrdv     ( {cb_rxrsp01lcrdvm0, cb_rxrsp00lcrdvm0} ) ,
    .cb_rxrsp0speclcrdv ( {cb_rxrsp01speclcrdvm0, cb_rxrsp00speclcrdvm0} ) ,
    .sys_rxrsp0flit     ( {sys_rxrsp01flitm0[RXRSP_CB_FLIT_WIDTH-1:0], sys_rxrsp00flitm0[ RXRSP_CB_FLIT_WIDTH-1:0]} ) ,
    .sys_rxrsp0flitpend ( {sys_rxrsp01flitpendm0, sys_rxrsp00flitpendm0} ) ,
    .sys_rxrsp0flitv    ( {sys_rxrsp01flitvm0, sys_rxrsp00flitvm0} ) ,
    .sys_rxrsp0linkflit ( {sys_rxrsp01linkflitm0, sys_rxrsp00linkflitm0} ) ,

    .cb_rxrsp1lcrdv     ( {cb_rxrsp11lcrdvm0, cb_rxrsp10lcrdvm0} ) ,
    .cb_rxrsp1speclcrdv ( {cb_rxrsp11speclcrdvm0, cb_rxrsp10speclcrdvm0} ) ,
    .sys_rxrsp1flit     ( {sys_rxrsp11flitm0[RXRSP_CB_FLIT_WIDTH-1:0], sys_rxrsp10flitm0[ RXRSP_CB_FLIT_WIDTH-1:0]} ) ,
    .sys_rxrsp1flitpend ( {sys_rxrsp11flitpendm0, sys_rxrsp10flitpendm0} ) ,
    .sys_rxrsp1flitv    ( {sys_rxrsp11flitvm0, sys_rxrsp10flitvm0} ) ,
    .sys_rxrsp1linkflit ( {sys_rxrsp11linkflitm0, sys_rxrsp10linkflitm0} ) ,

    .cb_rxsnplcrdv     ( cb_rxsnp0lcrdvm0_o ) ,
    .cb_rxsnpspeclcrdv ( cb_rxsnp0speclcrdvm0_o ) ,
    .sys_rxsnpflit     ( sys_rxsnp0flitm0_i[ RXSNP_CB_FLIT_WIDTH-1:0] ) ,
    .sys_rxsnpflitpend ( sys_rxsnp0flitpendm0_i ) ,
    .sys_rxsnpflitv    ( sys_rxsnp0flitvm0_i ) ,
    .sys_rxsnplinkflit ( sys_rxsnp0linkflitm0_i ),

    .cpu_sys_chi_txdat_fifo_data ( cpu_sys_chi_txdat0_fifo_datam0_i [TXDAT_FIFO_DEPTH*TXDAT_INT_FLIT_WIDTH-1:0] ) ,
    .cpu_sys_chi_txdat_wptr      ( cpu_sys_chi_txdat0_wptrm0_i [TXDAT_FIFO_DEPTH-1:0] ) ,
    .cpu_sys_chi_txdatflit       ( cpu_sys_chi_txdat0flitm0_i [TXDAT_CPU_FLIT_WIDTH-1:0] ) ,
    .cpu_sys_chi_txdatflitpend   ( cpu_sys_chi_txdat0flitpendm0_i ) ,
    .cpu_sys_chi_txdatflitv      ( cpu_sys_chi_txdat0flitvm0_i ) ,
    .cpu_sys_chi_txdatlinkflit   ( cpu_sys_chi_txdat0linkflitm0_i ) ,
    .sys_cpu_chi_txdat_rptr      ( sys_cpu_chi_txdat0_rptrm0_o  [TXDAT_FIFO_DEPTH-1:0] ) ,
    .sys_cpu_chi_txdatlcrdv      ( sys_cpu_chi_txdat0lcrdvm0_o ) ,

    .cpu_sys_chi_txreq_fifo_data ( cpu_sys_chi_txreq0_fifo_datam0_i [TXREQ_FIFO_DEPTH*TXREQ_INT_FLIT_WIDTH-1:0] ) ,
    .cpu_sys_chi_txreq_wptr      ( cpu_sys_chi_txreq0_wptrm0_i [TXREQ_FIFO_DEPTH-1:0] ) ,
    .cpu_sys_chi_txreqflit       ( cpu_sys_chi_txreq0flitm0_i [TXREQ_CPU_FLIT_WIDTH-1:0] ) ,
    .cpu_sys_chi_txreqflitpend   ( cpu_sys_chi_txreq0flitpendm0_i ) ,
    .cpu_sys_chi_txreqflitv      ( cpu_sys_chi_txreq0flitvm0_i ) ,
    .cpu_sys_chi_txreqlinkflit   ( cpu_sys_chi_txreq0linkflitm0_i ) ,
    .sys_cpu_chi_txreq_rptr      ( sys_cpu_chi_txreq0_rptrm0_o [TXREQ_FIFO_DEPTH-1:0] ) ,
    .sys_cpu_chi_txreqlcrdv      ( sys_cpu_chi_txreq0lcrdvm0_o ) ,

    .cpu_sys_chi_txrsp_fifo_data ( cpu_sys_chi_txrsp0_fifo_datam0_i [TXRSP_FIFO_DEPTH*TXRSP_INT_FLIT_WIDTH-1:0] ) ,
    .cpu_sys_chi_txrsp_wptr      ( cpu_sys_chi_txrsp0_wptrm0_i [TXRSP_FIFO_DEPTH-1:0] ) ,
    .cpu_sys_chi_txrspflit       ( cpu_sys_chi_txrsp0flitm0_i [TXRSP_CPU_FLIT_WIDTH-1:0] ) ,
    .cpu_sys_chi_txrspflitpend   ( cpu_sys_chi_txrsp0flitpendm0_i ) ,
    .cpu_sys_chi_txrspflitv      ( cpu_sys_chi_txrsp0flitvm0_i ) ,
    .cpu_sys_chi_txrsplinkflit   ( cpu_sys_chi_txrsp0linkflitm0_i ) ,
    .sys_cpu_chi_txrsp_rptr      ( sys_cpu_chi_txrsp0_rptrm0_o [TXRSP_FIFO_DEPTH-1:0] ) ,
    .sys_cpu_chi_txrsplcrdv      ( sys_cpu_chi_txrsp0lcrdvm0_o ) ,

    .cpu_sys_chi_rxdat_rptr      ( cpu_sys_chi_rxdat0_rptrm0_i [RXDAT_FIFO_DEPTH-1:0] ) ,
    .cpu_sys_chi_rxdatlcrdv      ( cpu_sys_chi_rxdat0lcrdvm0_i ) ,
    .cpu_sys_chi_rxdatspeclcrdv  ( cpu_sys_chi_rxdat0speclcrdvm0_i ) ,
    .sys_cpu_chi_rxdat_fifo_data ( sys_cpu_chi_rxdat0_fifo_datam0_o [RXDAT_FIFO_DEPTH*RXDAT_INT_FLIT_WIDTH-1:0] ) ,
    .sys_cpu_chi_rxdat_wptr      ( sys_cpu_chi_rxdat0_wptrm0_o [RXDAT_FIFO_DEPTH-1:0] ) ,
    .sys_cpu_chi_rxdatflit       ( sys_cpu_chi_rxdat0flitm0_o [RXDAT_CPU_FLIT_WIDTH-1:0] ) ,
    .sys_cpu_chi_rxdatflitpend   ( sys_cpu_chi_rxdat0flitpendm0_o ) ,
    .sys_cpu_chi_rxdatflitv      ( sys_cpu_chi_rxdat0flitvm0_o ) ,
    .sys_cpu_chi_rxdatlinkflit   ( sys_cpu_chi_rxdat0linkflitm0_o ) ,

    .cpu_sys_chi_rxrsp0_rptr      ( cpu_sys_chi_rxrsp0_rptrm0_i [RXRSP_FIFO_DEPTH-1:0] ) ,
    .cpu_sys_chi_rxrsp0lcrdv      ( cpu_sys_chi_rxrsp0lcrdvm0_i ) ,
    .cpu_sys_chi_rxrsp0speclcrdv  ( cpu_sys_chi_rxrsp0speclcrdvm0_i ) ,
    .sys_cpu_chi_rxrsp0_fifo_data ( sys_cpu_chi_rxrsp0_fifo_datam0_o [RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0] ) ,
    .sys_cpu_chi_rxrsp0_wptr      ( sys_cpu_chi_rxrsp0_wptrm0_o [RXRSP_FIFO_DEPTH-1:0] ) ,
    .sys_cpu_chi_rxrsp0flit       ( sys_cpu_chi_rxrsp0flitm0_o [RXRSP_CPU_FLIT_WIDTH-1:0] ) ,
    .sys_cpu_chi_rxrsp0flitpend   ( sys_cpu_chi_rxrsp0flitpendm0_o ) ,
    .sys_cpu_chi_rxrsp0flitv      ( sys_cpu_chi_rxrsp0flitvm0_o ) ,
    .sys_cpu_chi_rxrsp0linkflit   ( sys_cpu_chi_rxrsp0linkflitm0_o ) ,

    .cpu_sys_chi_rxrsp1_rptr      ( cpu_sys_chi_rxrsp1_rptrm0_i [RXRSP_FIFO_DEPTH-1:0] ) ,
    .cpu_sys_chi_rxrsp1lcrdv      ( cpu_sys_chi_rxrsp1lcrdvm0_i ) ,
    .cpu_sys_chi_rxrsp1speclcrdv  ( cpu_sys_chi_rxrsp1speclcrdvm0_i ) ,
    .sys_cpu_chi_rxrsp1_fifo_data ( sys_cpu_chi_rxrsp1_fifo_datam0_o [RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0] ) ,
    .sys_cpu_chi_rxrsp1_wptr      ( sys_cpu_chi_rxrsp1_wptrm0_o [RXRSP_FIFO_DEPTH-1:0] ) ,
    .sys_cpu_chi_rxrsp1flit       ( sys_cpu_chi_rxrsp1flitm0_o [RXRSP_CPU_FLIT_WIDTH-1:0] ) ,
    .sys_cpu_chi_rxrsp1flitpend   ( sys_cpu_chi_rxrsp1flitpendm0_o ) ,
    .sys_cpu_chi_rxrsp1flitv      ( sys_cpu_chi_rxrsp1flitvm0_o ) ,
    .sys_cpu_chi_rxrsp1linkflit   ( sys_cpu_chi_rxrsp1linkflitm0_o ) ,

    .cpu_sys_chi_rxsnp_rptr      ( cpu_sys_chi_rxsnp0_rptrm0_i [RXSNP_FIFO_DEPTH-1:0] ) ,
    .cpu_sys_chi_rxsnplcrdv      ( cpu_sys_chi_rxsnp0lcrdvm0_i ) ,
    .cpu_sys_chi_rxsnpspeclcrdv  ( cpu_sys_chi_rxsnp0speclcrdvm0_i ) ,
    .sys_cpu_chi_rxsnp_fifo_data ( sys_cpu_chi_rxsnp0_fifo_datam0_o [RXSNP_FIFO_DEPTH*RXSNP_INT_FLIT_WIDTH-1:0] ) ,
    .sys_cpu_chi_rxsnp_wptr      ( sys_cpu_chi_rxsnp0_wptrm0_o [RXSNP_FIFO_DEPTH-1:0] ) ,
    .sys_cpu_chi_rxsnpflit       ( sys_cpu_chi_rxsnp0flitm0_o [RXSNP_CPU_FLIT_WIDTH-1:0] ) ,
    .sys_cpu_chi_rxsnpflitpend   ( sys_cpu_chi_rxsnp0flitpendm0_o ) ,
    .sys_cpu_chi_rxsnpflitv      ( sys_cpu_chi_rxsnp0flitvm0_o ) ,
    .sys_cpu_chi_rxsnplinkflit   ( sys_cpu_chi_rxsnp0linkflitm0_o )
  );

    assign chi_cpu_wakeupm1         = 1'b0;
    assign chi_syscoackm1           = 1'b0;
    assign chi_sclk_qactivem1       = 1'b0;
    assign chi_sclk_qacceptnm1      = 1'b1;
    assign chi_sclk_qdenym1         = 1'b0;

  assign sys_cpu_chi_clk_qactive_o = 1'b0;

  assign cb_cstid_o = { {(XPT_PEID_W-CPU_PEID_W){1'b0}},
                        cb_cs_payld_o.tid.peid[CPU_PEID_W-1:0],
                        cb_cs_payld_o.tid.pkt_id[PKTID_W-1:0]};

  assign cb_cstuser_o = cb_cs_payld_o.tuser[TUSER_W-1:0]; 
  assign cb_cstdata_o = cb_cs_payld_o.tdata[TDATA_W-1:0]; 
  assign cb_cstlast_o = cb_cs_payld_o.tlast             ; 

  assign sys_sc_payld_i.tid = { {(XPT_PEID_W-CPU_PEID_W){1'b0}}    ,
                                sys_sctid_i[CPU_PEID_W+PKTID_W-1:0]};

  assign sys_sc_payld_i.tuser = sys_sctuser_i[TUSER_W-1:0]; 
  assign sys_sc_payld_i.tdata = sys_sctdata_i[TDATA_W-1:0]; 
  assign sys_sc_payld_i.tlast = sys_sctlast_i             ; 

  perseus_cb_sys_axistream  #(
    .PERSEUS_AXI_SC_FIFO_WIDTH( AXI_STREAM_PAYLD_W    ),
    .PERSEUS_AXI_CS_FIFO_WIDTH( AXI_STREAM_PAYLD_W    ),
    .PERSEUS_AXI_SC_FIFO_DEPTH( AXI_STREAM_FIFO_DEPTH ),
    .PERSEUS_AXI_CS_FIFO_DEPTH( AXI_STREAM_FIFO_DEPTH ),
    .NUM_CMPXCORES            ( NUM_CMPXCORES         ),
    .NUM_CMPXPES              ( NUM_CMPXPES           ),
    .SYNC_LEVELS              ( SYS_SYNC_LEVELS       )
  ) u_axistream (
    .clk        (periphclk),
    .reset_n    (nsysporeset),
    .sys_dftcgen(sys_dftcgen),

    .sys_clkqreqn_i  (1'b1  ),
    .cb_clkqacceptn_o( ),
    .cb_clkqdeny_o   ( ),
    .cb_clkqactive_o ( ),

    .sys_sc_payld_i  (sys_sc_payld_i),
    .sys_sctvalid_i  (sys_sctvalid_i),
    .cb_sctready_o   (cb_sctready_o ),

    .cb_cs_payld_o   (cb_cs_payld_o ),
    .cb_cstvalid_o   (cb_cstvalid_o ),
    .sys_cstready_i  (sys_cstready_i),

    .sys_sctwakeup_i (sys_sctwakeup_i),
    .cb_cstwakeup_o  (cb_cstwakeup_o ),

    .cpu_sys_cs_fifo_data_i (cpu_sys_axistream_cs_fifo_data[AXI_STREAM_PAYLD_W*AXI_STREAM_FIFO_DEPTH-1:0]),
    .cpu_sys_cs_wptr_i      (cpu_sys_axistream_cs_wptr[AXI_STREAM_FIFO_DEPTH-1:0]),
    .sys_cpu_cs_rptr_o      (sys_cpu_axistream_cs_rptr[AXI_STREAM_FIFO_DEPTH-1:0]),

    .sys_cpu_sc_fifo_data_o (sys_cpu_axistream_sc_fifo_data[AXI_STREAM_PAYLD_W*AXI_STREAM_FIFO_DEPTH-1:0]),
    .sys_cpu_sc_wptr_o      (sys_cpu_axistream_sc_wptr[AXI_STREAM_FIFO_DEPTH-1:0]),
    .cpu_sys_sc_rptr_i      (cpu_sys_axistream_sc_rptr[AXI_STREAM_FIFO_DEPTH-1:0]),

    .cpu_sys_powerdown_qreqn_i    (cpu_sys_axistream_powerdown_qreqn   ),
    .sys_cpu_powerdown_qacceptn_o (sys_cpu_axistream_powerdown_qacceptn),
    .sys_cpu_powerdown_qdeny_o    (sys_cpu_axistream_powerdown_qdeny   ),

    .sys_cpu_fifo_ptr_reset_req_o (sys_cpu_axistream_fifo_ptr_reset_req),
    .cpu_sys_fifo_ptr_reset_ack_i (cpu_sys_axistream_fifo_ptr_reset_ack),

    .cpu_sys_fifo_ptr_reset_req_i (cpu_sys_axistream_fifo_ptr_reset_req),
    .sys_cpu_fifo_ptr_reset_ack_o (sys_cpu_axistream_fifo_ptr_reset_ack),

    .cpu_sys_clk_qactive_i       (cpu_sys_axistream_clk_qactive      ),
    .sys_cpu_powerdown_qactive_o (sys_cpu_axistream_powerdown_qactive),
    .sys_cpu_clk_qactive_o       (sys_cpu_axistream_clk_qactive      ),

    .cpu_wakeup_o (axistream_cpu_wakeup),

    .tm_ncnthpirq_i         ( tm_axis_ncnthpirq [NUM_CMPXPES-1:0] ),
    .tm_ncnthvirq_i         ( tm_axis_ncnthvirq [NUM_CMPXPES-1:0] ),
    .tm_ncnthpsirq_i        ( tm_axis_ncnthpsirq[NUM_CMPXPES-1:0] ),
    .tm_ncnthvsirq_i        ( tm_axis_ncnthvsirq[NUM_CMPXPES-1:0] ),
    .tm_ncntpnsirq_i        ( tm_axis_ncntpnsirq[NUM_CMPXPES-1:0] ),
    .tm_ncntpsirq_i         ( tm_axis_ncntpsirq [NUM_CMPXPES-1:0] ),
    .tm_ncntvirq_i          ( tm_axis_ncntvirq  [NUM_CMPXPES-1:0] ),

    .axis_fiq_o             ( axis_tm_fiq [NUM_CMPXPES-1:0] ),
    .axis_irq_o             ( axis_tm_irq [NUM_CMPXPES-1:0] ),
    .axis_vfiq_o            ( axis_tm_vfiq[NUM_CMPXPES-1:0] ),
    .axis_virq_o            ( axis_tm_virq[NUM_CMPXPES-1:0] ),

    .axis_tm_srireq_o       ( axis_tm_srireq [NUM_CMPXCORES-1:0]  ),
    .tm_axis_sriresp_i      ( tm_axis_sriresp[NUM_CMPXCORES-1:0]  ),

    .cpm_axist_off_noret    ( cpm_axist_off_noret    [NUM_CMPXCORES-1:0] ),
    .cpm_axist_semioff_noret( cpm_axist_semioff_noret[NUM_CMPXCORES-1:0] ),

    .sysreset_core_logical  ( sysreset_core_logical[NUM_CMPXCORES-1:0] )
  );

  assign chi_sclk_qreqn  = sys_sclkqreqn;
  assign cb_sclkqacceptn = chi_sclk_qacceptn;
  assign cb_sclkqdeny    = chi_sclk_qdeny;
  assign cb_sclkqactive  = chi_sclk_qactive;

  perseus_cb_sys_atb #(
    .PERSEUS_CB_ATB_DATA_WIDTH  ( ATB_TDATA_W ),
    .PERSEUS_CB_ATB_BYTES_WIDTH ( ATB_BYTES_W ),
    .PERSEUS_CB_ATB_ID_WIDTH    ( ATB_ID_W ),
    .PERSEUS_CB_ATB_FIFO_WIDTH  ( ATB_FIFO_WIDTH ),
    .PERSEUS_CB_ATB_FIFO_DEPTH  ( ATB_FIFO_DEPTH ),
    .SYS_SYNC_LEVELS            ( SYS_SYNC_LEVELS )
  ) u_atb (
    .atclk    ( atclk     ), 
    .natreset ( atreset_n ), 
    .sys_dftcgen                    ( sys_dftcgen ), 

    .sys_atclkqreqn   ( sys_atclkqreqn   ), 
    .cb_atclkqacceptn ( cb_atclkqacceptn ), 
    .cb_atclkqactive  ( cb_atclkqactive  ), 
    .cb_atclkqdeny    ( cb_atclkqdeny    ), 

    .cpu_sys_atb_powerdown_qreqn    ( cpu_sys_atb_powerdown_qreqn    ), 
    .sys_cpu_atb_powerdown_qacceptn ( sys_cpu_atb_powerdown_qacceptn ), 
    .sys_cpu_atb_powerdown_qactive  ( sys_cpu_atb_powerdown_qactive  ), 
    .sys_cpu_atb_powerdown_qdeny    ( sys_cpu_atb_powerdown_qdeny    ), 
    .cpu_sys_atb_clk_qactive        ( cpu_sys_atb_clk_qactive        ), 

    .cb_afready  ( cb_afready                   ), 
    .cb_atbytes  ( cb_atbytes[ATB_BYTES_W-1:0]  ), 
    .cb_atdata   ( cb_atdata [ATB_TDATA_W-1:0]  ), 
    .cb_atid     ( cb_atid   [ATB_ID_W-1:0]     ), 
    .cb_atvalid  ( cb_atvalid       ), 
    .cb_atwakeup ( cb_atwakeup      ), 
    .sys_afvalid ( sys_afvalid      ), 
    .sys_atready ( sys_atready      ), 

    .sys_cpu_atb_flushreq           ( sys_cpu_atb_flushreq  ), 
    .cpu_sys_atb_flushack           ( cpu_sys_atb_flushack  ), 
    .cpu_sys_atb_flushen            ( cpu_sys_atb_flushen   ), 
    .cpu_sys_atb_wptr               ( cpu_sys_atb_wptr     [ATB_FIFO_DEPTH-1:0]    ), 
    .sys_cpu_atb_rptr               ( sys_cpu_atb_rptr     [ATB_FIFO_DEPTH-1:0]    ), 
    .cpu_sys_atb_fifo_data          ( cpu_sys_atb_fifo_data[ATB_FIFO_WIDTH*ATB_FIFO_DEPTH-1:0] ), 
    .cpu_sys_atb_fifo_ptr_reset_req ( cpu_sys_atb_fifo_ptr_reset_req ), 
    .sys_cpu_atb_fifo_ptr_reset_ack ( sys_cpu_atb_fifo_ptr_reset_ack ), 
    .sys_syncreq                    ( sys_syncreq ), 
    .sys_cpu_atb_syncreq_req        ( sys_cpu_atb_syncreq_req ), 
    .cpu_sys_atb_syncreq_ack        ( cpu_sys_atb_syncreq_ack )  
  ); 

  perseus_cb_sys_timestamp #(
    .SYS_SYNC_LEVELS ( SYS_SYNC_LEVELS ) ,
    .TSTMP_CMPR_W    ( TSTMP_CMPR_W    ) ,
    .TSTMP_FULL_W    ( TSTMP_FULL_W    ) ,
    .SPCNT_EN        ( SPCNT_EN        ) ,
    .SPCNT_WIDTH     ( SPCNT_WIDTH     )
  ) u_timestamp (
    .periphclk   ( periphclk   ) , 
    .nsysporeset ( nsysporeset ) , 

    .sys_cntvalue_i    ( sys_cntvalue_i[TSTMP_CMPR_W-1:0] ) , 
    .sys_cntvalue_en_i ( sys_cntvalue_en_i                ) , 

    .sys_cntvalue_o    ( sys_cntvalue[TSTMP_FULL_W-1:0] ) , 
    .sys_cntvalue_en_o ( sys_cntvalue_en                ) , 

    .sys_cpu_timestamp_req                ( sys_cpu_timestamp_req                       ) , 
    .cpu_sys_timestamp_ack                ( cpu_sys_timestamp_ack                       ) , 
    .sys_cpu_timestamp_payload            ( sys_cpu_timestamp_payload[TSTMP_FULL_W-1:0] ) , 
    .cpu_sys_timestamp_powerdown_qreqn    ( cpu_sys_timestamp_powerdown_qreqn           ) , 
    .sys_cpu_timestamp_powerdown_qacceptn ( sys_cpu_timestamp_powerdown_qacceptn        ) , 

    .sys_cpu_spcnt_req     ( sys_cpu_spcnt_req                    ) , 
    .cpu_sys_spcnt_ack     ( cpu_sys_spcnt_ack                    ) , 
    .sys_cpu_spcnt_payload ( sys_cpu_spcnt_payload[SPCNT_WIDTH:0] ) , 
    .tm0_spcnt             ( tm0_spcnt[63:0]                      ) , 
    .tm0_spcnten           ( tm0_spcnten                          ) , 
    .tm0_spcntpct          ( tm0_spcntpct                         )   
  ); 

  perseus_cb_sys_event #(
    .NUM_CMPXCORES   ( NUM_CMPXCORES   ),
    .NUM_CMPXPES     ( NUM_CMPXPES     ),
    .NUM_THREADS     ( NUM_THREADS     ),
    .SYS_SYNC_LEVELS ( SYS_SYNC_LEVELS )
  ) u_event (
    .periphclk  ( periphclk  ), 
    .nsysreset  ( nsysreset  ), 
    .sys_eventi ( sys_eventi ), 
    .cb_evento  ( cb_evento  ), 

    .cb_coreinstrret                  ( cb_coreinstrret[NUM_CMPXPES-1:0]          ), 
    .cpu_sys_coreinstrret_req         ( cpu_sys_coreinstrret_req[NUM_CMPXPES-1:0] ), 
    .sys_cpu_coreinstrret_ack         ( sys_cpu_coreinstrret_ack[NUM_CMPXPES-1:0] ), 
    .cpu_sys_event_powerdown_qreqn    ( cpu_sys_event_powerdown_qreqn             ), 
    .sys_cpu_event_powerdown_qacceptn ( sys_cpu_event_powerdown_qacceptn          ), 
    .sys_cpu_eventi_req               ( sys_cpu_eventi_req[NUM_CMPXPES-1:0]       ), 
    .cpu_sys_eventi_ack               ( cpu_sys_eventi_ack[NUM_CMPXPES-1:0]       ), 
    .cpu_sys_evento_req               ( cpu_sys_evento_req                        ), 
    .sys_cpu_evento_ack               ( sys_cpu_evento_ack                        ), 
    .cpu_sys_neon_qactive_req         ( cpu_sys_vpu_qactive_req                   ), 
    .sys_cpu_neon_qactive_ack         ( sys_cpu_vpu_qactive_ack                   ), 
    .event_cpu_wakeup                 ( event_cpu_wakeup[NUM_CMPXPES-1:0]         ), 
    .neon_qactive                     ( vpu_qactive                               ), 
    .tm_wfe_event                     ( tm_wfe_event[NUM_CMPXPES-1:0]             ), 
    .wfx_ret_allowed                  ( wfx_ret_allowed[NUM_CMPXCORES-1:0]        ), 
    .cpm_block_event                  ( cpm_block_event[NUM_CMPXCORES-1:0]        )  
  ); 

  perseus_cb_sys_cmpx #(
    .CMPXABLE       ( CMPXABLE        ),
    .VPU_RESET_EN   ( CMPXABLE        ),
    .NUM_CMPXCORES  ( NUM_CMPXCORES   ),
    .ADVSIMD_RET_EN ( ADVSIMD_RET_EN  ),
    .SYNC_LEVELS    ( SYS_SYNC_LEVELS ),
    .NUM_THREADS    ( NUM_THREADS     )
  ) u_cmpx (
    .clk                             ( periphclk   ),
    .reset_n                         ( nsysreset   ),
    .poreset_n                       ( nsysporeset ),
    .sysreset_core_logical           ( sysreset_core_logical),
    .sysporeset_core_logical         ( sysporeset_core_logical),
    .mbistreq_i                      ( sys_mbistreq ),
    .dftcgen_i                       ( sys_dftcgen ),
    .force_rcg_enable_i              ( force_rcg_enable ),

    .sys_core0preq_i                 ( sys_core0preq_i         ),
    .sys_core0pstate_i               ( sys_core0pstate_i[5:0]  ),
    .cb_core0paccept_o               ( cb_core0paccept_o       ),
    .cb_core0pdeny_o                 ( cb_core0pdeny_o         ),
    .cb_core0pactive_o               ( cb_core0pactive_o[17:0] ),
    .sys_core1preq_i                 ( sys_core1preq_i         ),
    .sys_core1pstate_i               ( sys_core1pstate_i[5:0]  ),
    .cb_core1paccept_o               ( cb_core1paccept_o       ),
    .cb_core1pdeny_o                 ( cb_core1pdeny_o         ),
    .cb_core1pactive_o               ( cb_core1pactive_o[17:0] ),

    .sys_complexclkqreqn_i           ( sys_complexclkqreqn_i   ),
    .cb_complexclkqacceptn_o         ( cb_complexclkqacceptn_o ),
    .cb_complexclkqdeny_o            ( cb_complexclkqdeny_o    ),
    .cb_complexclkqactive_o          ( cb_complexclkqactive_o  ),
    .sys_core0clkqreqn_i             ( sys_core0clkqreqn_i   ),
    .cb_core0clkqacceptn_o           ( cb_core0clkqacceptn_o ),
    .cb_core0clkqdeny_o              ( cb_core0clkqdeny_o    ),
    .cb_core0clkqactive_o            ( cb_core0clkqactive_o  ),
    .sys_core1clkqreqn_i             ( sys_core1clkqreqn_i   ),
    .cb_core1clkqacceptn_o           ( cb_core1clkqacceptn_o ),
    .cb_core1clkqdeny_o              ( cb_core1clkqdeny_o    ),
    .cb_core1clkqactive_o            ( cb_core1clkqactive_o  ),

    .sys_cpu_idle_preq_o             ( sys_cpu_idle_preq           [NUM_CMPXCORES-1:0]   ),
    .cpu_sys_idle_paccept_i          ( cpu_sys_idle_paccept        [NUM_CMPXCORES-1:0]   ),
    .cpu_sys_idle_pdeny_i            ( cpu_sys_idle_pdeny          [NUM_CMPXCORES-1:0]   ),
    .cpu_sys_idle_pactive_run_i      ( cpu_sys_idle_pactive_run    [NUM_CMPXCORES-1:0]   ),
    .cpu_sys_idle_pactive_warmrst_i  ( cpu_sys_idle_pactive_warmrst[NUM_CMPXCORES-1:0]   ),
    .cpu_sys_idle_dbgnopwrdwn_i      ( cpu_sys_idle_dbgnopwrdwn    [NUM_CMPXCORES-1:0]   ),
    .cpu_sys_idle_wfereq_i           ( cpu_sys_idle_wfereq         [NUM_CMPXPES-1:0]     ),
    .cpu_sys_idle_wfireqn_i          ( cpu_sys_idle_wfireqn        [NUM_CMPXPES-1:0]     ),
    .sys_cpu_idle_pstate_o           ( sys_cpu_idle_pstate         [NUM_CMPXCORES*5-1:0] ),
    .cpu_sys_wfx_qstate_run_i        ( cpu_sys_wfx_qstate_run      [NUM_CMPXCORES-1:0]   ),

    .cpu_sys_syscoreq_i              ( cpu_sys_syscoreqm0_i                            ),
    .cmpx_syscoreq_o                 ( cmpx_syscoreq_async                             ),
    .sys_cpu_idle_reset_req_o        ( sys_cpu_idle_reset_req[NUM_CMPXCORES-1:0]       ),
    .cpu_sys_idle_reset_ack_i        ( cpu_sys_idle_reset_ack[NUM_CMPXCORES-1:0]       ),

    .chi_cpu_wakeup_i                ( chi_cpu_wakeup                         ),
    .event_cpu_wakeup_i              ( event_cpu_wakeup[NUM_CMPXPES-1:0]      ),
    .axistream_cpu_wakeup_i          ( axistream_cpu_wakeup                   ),

    .cpu_sys_vpu_qaccept_i           ( cpu_sys_vpu_qaccept                    ),
    .cpu_sys_vpu_qdeny_i             ( cpu_sys_vpu_qdeny                      ),
    .vpu_qactive_i                   ( vpu_qactive                            ),
    .sys_cpu_vpu_qreq_o              ( sys_cpu_vpu_qreq                       ),

    .sys_cpu_discacheinvld_o         ( sys_cpu_discacheinvld                  ),

    .cpm_archcmpxcgen_o              ( cpm_archsharedcgen                     ),
    .cpm_archcgen_o                  ( cpm_archcgen       [NUM_CMPXCORES-1:0] ),
    .ncorereset_int_o                ( complexreset_int   [NUM_CMPXCORES-1:0] ),
    .crg_reset_sync_done_i           ( crg_reset_sync_done[NUM_CMPXCORES-1:0] ),

    .nvpureset_int_o                 ( nvpureset_int                          ),
    .vpureset_sync_done_i            ( vpureset_sync_done                     ),

    .crg_blankreq                    ( crg_blankreq                           ),
    .cmpx_blankack                   ( cmpx_blankack                          ),

    .cpm_tmresetreq_o                ( cpm_tmresetreq          [NUM_CMPXPES-1:0] ),
    .cpu_sys_timer_reset_reqn_i      ( cpu_sys_timer_reset_reqn[NUM_CMPXPES-1:0] ),
    .sys_cpu_timer_reset_ackn_o      ( sys_cpu_timer_reset_ackn[NUM_CMPXPES-1:0] ),
    .cb_coreinstrrun_o               ( cb_coreinstrrun         [NUM_CMPXPES-1:0] ),

    .cb_ncomplexerrirq_o             ( cb_ncomplexerrirq_o                       ),
    .cb_ncomplexfaultirq_o           ( cb_ncomplexfaultirq_o                     ),
    .cpu_sys_complexerrirq_i         ( cpu_sys_complexerrirq_i                   ),
    .cpu_sys_complexfaultirq_i       ( cpu_sys_complexfaultirq_i                 ),

    .cb_ncoreerrirq_o                ( cb_ncoreerrirq_o      [NUM_CMPXCORES-1:0] ),
    .cb_ncorefaultirq_o              ( cb_ncorefaultirq_o    [NUM_CMPXCORES-1:0] ),
    .cpu_sys_coreerrirq_i            ( cpu_sys_coreerrirq_i  [NUM_CMPXCORES-1:0] ),
    .cpu_sys_corefaultirq_i          ( cpu_sys_corefaultirq_i[NUM_CMPXCORES-1:0] ),

    .tm_cntvalueb_i                  ( tm_cntvalueb           [10:0]              ),
    .tm_simd_ret_ctrl_change_i       ( tm_simd_ret_ctrl_change[NUM_CMPXCORES-1:0] ),
    .tm_legacy_irq_wakeup_i          ( tm_legacy_irq_wakeup   [NUM_CMPXCORES-1:0] ),
    .tm0_pwr_ctlr_i                  ( tm0_pwr_ctlr           [NUM_CMPXCORES-1:0] ),
    .tm1_pwr_ctlr_i                  ( tm1_pwr_ctlr           [NUM_CMPXCORES-1:0] ),
    .wfx_ret_allowed_o               ( wfx_ret_allowed        [NUM_CMPXCORES-1:0] ),
    .cpm_block_event_o               ( cpm_block_event        [NUM_CMPXCORES-1:0] ),
    .cpm_axist_off_noret             ( cpm_axist_off_noret    [NUM_CMPXCORES-1:0] ),
    .cpm_axist_semioff_noret         ( cpm_axist_semioff_noret[NUM_CMPXCORES-1:0] ),
    .cpm_chi_powerdown               ( cpm_chi_powerdown                          )
  ); 

  perseus_cb_sys_timers #(
    .NUM_CMPXCORES ( NUM_CMPXCORES ),
    .NUM_THREADS   ( NUM_THREADS   )
  ) u_timers (
    .periphclk           ( periphclk        ), 
    .nsysporeset         ( nsysporeset      ), 
    .sys_dftcgen         ( sys_dftcgen      ), 
    .force_rcg_enable    ( force_rcg_enable ), 

    .sys_cntvalue_i      ( sys_cntvalue[TSTMP_FULL_W-1:0] ), 
    .sys_cntvalue_en_i   ( sys_cntvalue_en                ), 

    .cpm_tmresetreq      ( cpm_tmresetreq [NUM_CMPXPES-1:0]   ), 
    .tm_srireq_i         ( axis_tm_srireq [NUM_CMPXCORES-1:0] ), 
    .tm_sriresp_o        ( tm_axis_sriresp[NUM_CMPXCORES-1:0] ), 

    .cb_ncnthpirq_o      ( tm_axis_ncnthpirq [NUM_CMPXPES-1:0] ), 
    .cb_ncnthpsirq_o     ( tm_axis_ncnthpsirq[NUM_CMPXPES-1:0] ), 
    .cb_ncnthvirq_o      ( tm_axis_ncnthvirq [NUM_CMPXPES-1:0] ), 
    .cb_ncnthvsirq_o     ( tm_axis_ncnthvsirq[NUM_CMPXPES-1:0] ), 
    .cb_ncntpnsirq_o     ( tm_axis_ncntpnsirq[NUM_CMPXPES-1:0] ), 
    .cb_ncntpsirq_o      ( tm_axis_ncntpsirq [NUM_CMPXPES-1:0] ), 
    .cb_ncntvirq_o       ( tm_axis_ncntvirq  [NUM_CMPXPES-1:0] ), 
    .sys_cpu_fiq_i       ( axis_tm_fiq  [NUM_CMPXPES-1:0]  ), 
    .sys_cpu_irq_i       ( axis_tm_irq  [NUM_CMPXPES-1:0]  ), 
    .sys_cpu_vfiq_i      ( axis_tm_vfiq [NUM_CMPXPES-1:0]  ), 
    .sys_cpu_virq_i      ( axis_tm_virq [NUM_CMPXPES-1:0]  ), 

    .cpu_sys_eventstrmdisable_sync_i ( cpu_sys_eventstrmdisable_sync[NUM_CMPXPES-1:0] ), 

    .tm_cntvalue_o       ( tm_cntvalueb[10:0]              ), 
    .tm0_pwr_ctlr_o      ( tm0_pwr_ctlr[NUM_CMPXCORES-1:0] ), 
    .tm1_pwr_ctlr_o      ( tm1_pwr_ctlr[NUM_CMPXCORES-1:0] ), 

    .tm0_spcnt_o         ( tm0_spcnt   [63:0] ), 
    .tm0_spcnten_o       ( tm0_spcnten        ), 
    .tm0_spcntpct_o      ( tm0_spcntpct       ), 

    .tm_legacy_irq_wakeup_o          ( tm_legacy_irq_wakeup   [NUM_CMPXCORES-1:0] ), 
    .tm_simd_ret_ctrl_change_o       ( tm_simd_ret_ctrl_change[NUM_CMPXCORES-1:0] ), 
    .tm_wfe_event_o                  ( tm_wfe_event           [NUM_CMPXPES-1:0]   ) 
  ); 

  perseus_cb_sys_slice #(
    .NUM_CMPXPES   ( NUM_CMPXPES     ) ,
    .SYNC_LEVELS   ( SYS_SYNC_LEVELS )
  ) u_slice (
    .cb_elastopclock               ( cb_elastopclock                                ) , 
    .cpu_sys_eventstrmdisable_sync ( cpu_sys_eventstrmdisable_sync[NUM_CMPXPES-1:0] ) , 
    .force_rcg_enable              ( force_rcg_enable                               ) , 
    .sys_cpu_dftcgen               ( sys_cpu_dftcgen                                ) , 
    .sys_cpu_dftmcphold            ( sys_cpu_dftmcphold                             ) , 
    .sys_cpu_dftramhold            ( sys_cpu_dftramhold                             ) , 
    .sys_cpu_dftrstdisable         ( sys_cpu_dftrstdisable[1:0]                     ) , 
    .sys_cpu_dftholddisable        ( sys_cpu_dftholddisable                         ) , 
    .sys_cpu_dftstretchclkbypass   ( sys_cpu_dftstretchclkbypass                    ) , 
    .cpu_sys_elastopclock          ( cpu_sys_elastopclock                           ) , 
    .cpu_sys_eventstrmdisable      ( cpu_sys_eventstrmdisable[NUM_CMPXPES-1:0]      ) , 
    .nsysporeset                   ( nsysporeset                                    ) , 
    .nsysreset                     ( nsysreset                                      ) , 
    .periphclk                     ( periphclk                                      ) , 
    .sys_dftcgen                   ( sys_dftcgen                                    ) , 
    .sys_dftcoreclkdisable         ( sys_dftcoreclkdisable                          ) , 
    .sys_dftmcphold                ( sys_dftmcphold                                 ) , 
    .sys_dftramhold                ( sys_dftramhold                                 ) , 
    .sys_dftrstdisable             ( sys_dftrstdisable[1:0]                         ) , 
    .sys_dftholddisable            ( sys_dftholddisable                             ) , 
    .sys_dftstretchclkbypass       ( sys_dftstretchclkbypass                        )   
  ); 

  perseus_cb_sys_crg #(
    .CMPXABLE         ( CMPXABLE        ),
    .NUM_CMPXCORES    ( NUM_CMPXCORES   ),
    .CPU_SYNC_LEVELS  ( CPU_SYNC_LEVELS ),
    .SYS_SYNC_LEVELS  ( SYS_SYNC_LEVELS ),
    .RESET_CNTR_WIDTH ( 5               ),
    .ASYNC_BRIDGE     ( ASYNC_BRIDGE    )
  ) u_sys_crg (
    .crg_reset_sync_done            ( crg_reset_sync_done[NUM_CMPXCORES-1:0]          ) , 
    .nsysporeset                    ( nsysporeset                                     ) , 
    .nsysreset                      ( nsysreset                                       ) , 
    .sysreset_core_logical          ( sysreset_core_logical                           ) , 
    .sysporeset_core_logical        ( sysporeset_core_logical                         ) , 
    .sys_cpu_archcgen               ( sys_cpu_archcgen[NUM_CMPXCORES-1:0]             ) , 
    .sys_cpu_sharedarchcgen         ( sys_cpu_sharedarchcgen                          ) , 
    .sys_cpu_clk                    ( sys_cpu_clk[NUM_CMPXCORES-1:0]                  ) , 
    .sys_cpu_sharedclk              ( sys_cpu_sharedclk                               ) , 
    .sys_cpu_sharedvpuclk           ( sys_cpu_sharedvpuclk                            ) , 
    .sys_cpu_mbistreq               ( sys_cpu_mbistreq                                ) , 
    .sys_cpu_ncorereset             ( sys_cpu_ncomplexreset[NUM_CMPXCORES-1:0]        ) , 
    .sys_cpu_ncpuporeset            ( sys_cpu_ncomplexporeset[NUM_CMPXCORES-1:0]      ) , 
    .sys_cpu_nsharedreset           ( sys_cpu_nsharedreset                            ) , 
    .sys_cpu_nsharedporeset         ( sys_cpu_nsharedporeset                          ) , 
    .sys_cpu_nmbistreset            ( sys_cpu_nmbistreset                             ) , 
    .sys_cpu_warmreset_wfxwake      ( sys_cpu_warmreset_wfxwake[NUM_CMPXCORES-1:0]    ) , 
    .sys_cpu_dftcoreclkdisable      ( sys_cpu_dftcoreclkdisable                       ) , 
    .blankreq_o                     ( crg_blankreq                                    ) , 
    .blankack_i                     ( cmpx_blankack                                   ) , 
    .cpu_sys_wfx_qstate_run_ns      ( cpu_sys_wfx_qstate_run_ns[NUM_CMPXCORES-1:0]    ) , 
    .sclk                           ( sclk                                            ) , 
    .cpm_archcgen                   ( cpm_archcgen[NUM_CMPXCORES-1:0]                 ) , 
    .cpu_sys_reset_sync_done        ( cpu_sys_reset_sync_done[NUM_CMPXCORES-1:0]      ) , 
    .cpm_archsharedcgen             ( cpm_archsharedcgen                              ) , 
    .cpu_sys_sharedreset_sync_done  ( cpu_sys_sharedreset_sync_done                   ) , 
    .ncorereset                     ( complexreset_n[NUM_CMPXCORES-1:0]               ) , 
    .ncorereset_int                 ( complexreset_int[NUM_CMPXCORES-1:0]             ) , 
    .ncpuporeset                    ( complexporeset_n[NUM_CMPXCORES-1:0]             ) , 
    .nmbistreset                    ( mbistreset_n                                    ) , 
    .periphclk                      ( periphclk                                       ) , 
    .sys_dftcgen                    ( sys_dftcgen                                     ) , 
    .sys_dftcoreclkdisable          ( sys_dftcoreclkdisable                           ) , 
    .sys_dftrstdisable              ( sys_dftrstdisable[1:0]                          ) , 
    .sys_mbistreq                   ( sys_mbistreq                                    ) , 
    .vpureset_sync_done             ( vpureset_sync_done                              ) , 
    .nvpureset_int                  ( nvpureset_int                                   ) , 
    .cpu_sys_vpureset_sync_done     ( cpu_sys_vpureset_sync_done                      ) , 
    .sys_cpu_nvpureset              ( sys_cpu_nvpureset                               )   
  ); 


endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
