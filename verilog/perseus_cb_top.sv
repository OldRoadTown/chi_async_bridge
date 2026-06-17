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

module perseus_cb_top
  import perseus_cb_pkg::*;
  import perseus_cb_chi_pkg::*;
#(
  parameter CMPXABLE                 = 0,
  parameter NUM_CMPXCORES            = 1,
  parameter NUM_CMPXPES              = 1,
  parameter NUM_CHI                  = 2,
  parameter RXDAT_CB_SKID_DEPTH      = 1,
  parameter RXSNP_CB_SKID_DEPTH      = 1,
  parameter RXRSP_CB_SKID_DEPTH      = 1,
  parameter RXDAT_CPU_MAX_CREDITS    = 1,
  parameter RXRSP_CPU_MAX_CREDITS    = 1,
  parameter RXSNP_CPU_MAX_CREDITS    = 1,
  parameter DOUBLE_PUMPED            = 1,
  parameter REPLICATED_RXRSP         = 1,
  parameter ASYNC_BRIDGE             = 1,
  parameter PA_W                     = 40,
  parameter ADVSIMD_RET_EN           = 0,
  parameter CPU_DATA_W               = CHI_DATA_W,
  parameter SPCNT_EN                 = 0,
  parameter CPU_SYNC_LEVELS          = 2,
  parameter SYS_SYNC_LEVELS          = 2,
  parameter SPCNT_WIDTH              = 64
)
(

  input wire logic complexclk,  
  input wire logic sclk,        
  input wire logic atclk,       
  input wire logic periphclk,   

  input wire logic [NUM_CMPXCORES-1:0] complexporeset_n, 
  input wire logic [NUM_CMPXCORES-1:0] complexreset_n,   
  input wire logic                     sreset_n,         
  input wire logic                     atreset_n,        

  input  wire logic [TSTMP_CMPR_W-1:0] sys_cntvalue_i,     
  input  wire logic                    sys_cntvalue_en_i,  

  input  wire logic         sys_eventi,           
  output      logic         cb_evento,            

  input  wire logic         sys_core0preq_i,      
  input  wire logic [5:0]   sys_core0pstate_i,    
  output      logic         cb_core0paccept_o,    
  output      logic         cb_core0pdeny_o,      
  output      logic [17:0]  cb_core0pactive_o,    

  input  wire logic         sys_core1preq_i,      
  input  wire logic [5:0]   sys_core1pstate_i,    
  output      logic         cb_core1paccept_o,    
  output      logic         cb_core1pdeny_o,      
  output      logic [17:0]  cb_core1pactive_o,    

  input  wire logic         sys_complexclkqreqn_i, 
  output      logic         cb_complexclkqacceptn_o,
  output      logic         cb_complexclkqdeny_o,
  output      logic         cb_complexclkqactive_o,

  input  wire logic         sys_core0clkqreqn_i,   
  output      logic         cb_core0clkqacceptn_o,
  output      logic         cb_core0clkqdeny_o,
  output      logic         cb_core0clkqactive_o,

  input  wire logic         sys_core1clkqreqn_i,   
  output      logic         cb_core1clkqacceptn_o,
  output      logic         cb_core1clkqdeny_o,
  output      logic         cb_core1clkqactive_o,

  input  wire logic         sys_sclkqreqn_i,      
  output      logic         cb_sclkqacceptn_o,    
  output      logic         cb_sclkqdeny_o,       
  output      logic         cb_sclkqactive_o,     

  input  wire logic         sys_atclkqreqn_i,     
  output      logic         cb_atclkqacceptn_o,   
  output      logic         cb_atclkqdeny_o,      
  output      logic         cb_atclkqactive_o,    

  output      logic  [NUM_CMPXCORES-1:0] cb_ncoreerrirq_o     ,
  output      logic  [NUM_CMPXCORES-1:0] cb_ncorefaultirq_o   ,
  output      logic                      cb_ncomplexerrirq_o  ,
  output      logic                      cb_ncomplexfaultirq_o,


  output      logic cb_syscoreqm0_o,
  input  wire logic sys_syscoackm0_i,

  output      logic cb_txsactivem0_o,
  input  wire logic sys_rxsactivem0_i,

  output      logic cb_txlinkactivereqm0_o,
  input  wire logic sys_txlinkactiveackm0_i,
  input  wire logic sys_rxlinkactivereqm0_i,
  output      logic cb_rxlinkactiveackm0_o,

  output      logic                           cb_txreq0flitpendm0_o,
  output      logic                           cb_txreq0flitvm0_o,
  output      chi_cb_txreq_flit_t             cb_txreq0flitm0_o,
  output      logic                           cb_txreq0linkflitm0_o,
  input  wire logic                           sys_txreq0lcrdvm0_i,

  output      logic                           cb_txreq1flitpendm0_o,
  output      logic                           cb_txreq1flitvm0_o,
  output      chi_cb_txreq_flit_t             cb_txreq1flitm0_o,
  output      logic                           cb_txreq1linkflitm0_o,
  input  wire logic                           sys_txreq1lcrdvm0_i,

  output      logic                            cb_txrsp0flitpendm0_o,
  output      logic                            cb_txrsp0flitvm0_o,
  output      chi_cb_txrsp_flit_t              cb_txrsp0flitm0_o,
  output      logic                            cb_txrsp0linkflitm0_o,
  input  wire logic                            sys_txrsp0lcrdvm0_i,

  output      logic                            cb_txdat0flitpendm0_o,
  output      logic                            cb_txdat0flitvm0_o,
  output      chi_cb_txdat_flit_t              cb_txdat0flitm0_o,
  output      logic                            cb_txdat0linkflitm0_o,
  input  wire logic                            sys_txdat0lcrdvm0_i,

  output      logic                            cb_txdat1flitpendm0_o,
  output      logic                            cb_txdat1flitvm0_o,
  output      chi_cb_txdat_flit_t              cb_txdat1flitm0_o,
  output      logic                            cb_txdat1linkflitm0_o,
  input  wire logic                            sys_txdat1lcrdvm0_i,

  input  wire logic                            sys_rxsnp0flitpendm0_i,
  input  wire logic                            sys_rxsnp0flitvm0_i,
  input  wire chi_cb_rxsnp_flit_t              sys_rxsnp0flitm0_i,
  input  wire logic                            sys_rxsnp0linkflitm0_i,
  output      logic                            cb_rxsnp0lcrdvm0_o,
  output      logic                            cb_rxsnp0speclcrdvm0_o,

  input  wire logic                            sys_rxrsp0flitpendm0_i,
  input  wire logic                            sys_rxrsp0flitvm0_i,
  input  wire chi_cb_rxrsp_flit_t              sys_rxrsp0flitm0_i,
  input  wire logic                            sys_rxrsp0linkflitm0_i,
  output      logic                            cb_rxrsp0lcrdvm0_o,
  output      logic                            cb_rxrsp0speclcrdvm0_o,

  input  wire logic                            sys_rxrsp1flitpendm0_i,
  input  wire logic                            sys_rxrsp1flitvm0_i,
  input  wire chi_cb_rxrsp_flit_t              sys_rxrsp1flitm0_i,
  input  wire logic                            sys_rxrsp1linkflitm0_i,
  output      logic                            cb_rxrsp1lcrdvm0_o,
  output      logic                            cb_rxrsp1speclcrdvm0_o,

  input  wire logic                            sys_rxrsp2flitpendm0_i,
  input  wire logic                            sys_rxrsp2flitvm0_i,
  input  wire chi_cb_rxrsp_flit_t              sys_rxrsp2flitm0_i,
  input  wire logic                            sys_rxrsp2linkflitm0_i,
  output      logic                            cb_rxrsp2lcrdvm0_o,
  output      logic                            cb_rxrsp2speclcrdvm0_o,

  input  wire logic                            sys_rxrsp3flitpendm0_i,
  input  wire logic                            sys_rxrsp3flitvm0_i,
  input  wire chi_cb_rxrsp_flit_t              sys_rxrsp3flitm0_i,
  input  wire logic                            sys_rxrsp3linkflitm0_i,
  output      logic                            cb_rxrsp3lcrdvm0_o,
  output      logic                            cb_rxrsp3speclcrdvm0_o,

  input  wire logic                            sys_rxdat0flitpendm0_i,
  input  wire logic                            sys_rxdat0flitvm0_i,
  input  wire chi_cb_rxdat_flit_t              sys_rxdat0flitm0_i,
  input  wire logic                            sys_rxdat0linkflitm0_i,
  output      logic                            cb_rxdat0lcrdvm0_o,
  output      logic                            cb_rxdat0speclcrdvm0_o,

  input  wire logic                            sys_rxdat1flitpendm0_i,
  input  wire logic                            sys_rxdat1flitvm0_i,
  input  wire chi_cb_rxdat_flit_t              sys_rxdat1flitm0_i,
  input  wire logic                            sys_rxdat1linkflitm0_i,
  output      logic                            cb_rxdat1lcrdvm0_o,
  output      logic                            cb_rxdat1speclcrdvm0_o,


  output      logic                     cb_elastopclock_o, 

  output      logic [NUM_CMPXPES-1:0]   cb_coreinstrret_o, 
  output      logic [NUM_CMPXPES-1:0]   cb_coreinstrrun_o, 

  input  wire logic        sys_atready_i,     
  input  wire logic        sys_afvalid_i,     
  output      logic [31:0] cb_atdata_o,       
  output      logic        cb_atvalid_o,      
  output      logic [1:0]  cb_atbytes_o,      
  output      logic        cb_afready_o,      
  output      logic [6:0]  cb_atid_o,         
  output      logic        cb_atwakeup_o,     
  input  wire logic        sys_syncreq_i,     

  output      logic                   cb_cstvalid_o,   
  input  wire logic                   sys_cstready_i,  
  output      logic                   cb_cstlast_o,    
  output      logic [TDATA_W-1:0]     cb_cstdata_o,    
  output      xpt_axi_tid_t           cb_cstid_o,      
  output      logic [TUSER_W-1:0]     cb_cstuser_o,    

  input  wire logic                   sys_sctvalid_i,  
  output      logic                   cb_sctready_o,   
  input  wire logic                   sys_sctlast_i,   
  input  wire logic [TDATA_W-1:0]     sys_sctdata_i,   
  input  wire xpt_axi_tid_t           sys_sctid_i,     
  input  wire logic [TUSER_W-1:0]     sys_sctuser_i,   

  input  wire logic                   sys_sctwakeup_i,
  output      logic                   cb_cstwakeup_o ,

  input  wire logic             sys_dftcgen,                
  input  wire logic [1:0]       sys_dftrstdisable,          
  input  wire logic             sys_dftcomplexclkdisable,   
  input  wire logic             sys_dftramhold,             
  input  wire logic             sys_dftmcphold,             
  input  wire logic             sys_dftholddisable,         
  input  wire logic             sys_dftstretchclkbypass,    

  input  wire logic             mbistreset_n, 
  input  wire logic             sys_mbistreq, 


  output logic [NUM_CMPXCORES-1:0] clk,        
  output logic                     sharedclk,  

  output logic [NUM_CMPXCORES-1:0] warmreset_n, 
  output logic [NUM_CMPXCORES-1:0] dbgreset_n , 
  output logic                     sharedwarmreset_n, 
  output logic                     shareddbgreset_n,  

  output logic [NUM_CMPXPES-1:0]  cb_thread_nwarmrst,   


  output      logic [NUM_CMPXCORES-1:0] cb_eladisable,
  output      logic [NUM_CMPXCORES-1:0] cb_spiden    , 
  output      logic [NUM_CMPXCORES-1:0] cb_dbgen     , 
  output      logic [NUM_CMPXPES-1:0]   cb_nvirq     , 
  output      logic [NUM_CMPXPES-1:0]   cb_nvfiq     , 
  output      logic [NUM_CMPXPES-1:0]   cb_nirq      , 
  output      logic [NUM_CMPXPES-1:0]   cb_nfiq      , 

  input  wire logic [NUM_CMPXPES-1:0]   cpu_nvcpumntirq, 



  input  wire logic [NUM_CMPXPES-1:0]   cpu_wfireq , 
  output      logic [NUM_CMPXPES-1:0]   cb_wfiack  , 
  input  wire logic [NUM_CMPXPES-1:0]   cpu_wfereq , 
  output      logic [NUM_CMPXPES-1:0]   cb_wfeack  , 
  input  wire logic [NUM_CMPXPES-1:0]   cpu_wfxwake, 

  input  wire logic [NUM_CMPXCORES-1:0] cpu_intfidle, 
  input  wire logic [NUM_CMPXCORES-1:0] cpu_dbgidle , 

  output      logic [NUM_CMPXCORES-1:0] cb_wfxqreqn,             
  input  wire logic [NUM_CMPXCORES-1:0] cpu_wfxqacceptn,         
  input  wire logic [NUM_CMPXCORES-1:0] cpu_wfxqdeny,            
  output      logic                     cb_discacheinvld,        
  input  wire logic                     cpu_sharedintfidle,     
  input  wire logic                     cpu_shareddbgidle ,     

  output      logic [NUM_CMPXCORES-1:0] cb_flcore_preq,          
  output      logic [NUM_CMPXCORES-1:0] cb_flcore_pstate,        
  input  wire logic [NUM_CMPXCORES-1:0] cpu_flcore_paccept,      

  output      logic                     cb_sharedflcore_preq,    
  output      logic                     cb_sharedflcore_pstate,  
  input  wire logic                     cpu_sharedflcore_paccept,

  output      logic [NUM_CMPXPES-1:0]   cb_eventi,               
  input  wire logic [NUM_CMPXPES-1:0]   cpu_evento,              

  input  wire logic [NUM_CMPXPES-1:0]   cpu_eventstrmdisable,    

  output      logic                     cb_vpuqreqn,            
  input  wire logic                     cpu_vpuqacceptn,        
  input  wire logic                     cpu_vpuqdeny,           
  input  wire logic                     cpu_vpuqactive,         

  input  wire logic [NUM_CMPXPES-1:0]  cpu_warmrstreq,          
  input  wire logic [NUM_CMPXPES-1:0]  cpu_dbgnopwrdwn,         

  output      logic [NUM_CMPXPES-1:0]  cb_thread_pwrdwn_status, 

  output      logic  [NUM_CMPXCORES-1:0]      cb_mpmmen,
  output      logic  [(NUM_CMPXCORES*4)-1:0]  cb_pdpstate,
  output      logic  [(NUM_CMPXCORES*2)-1:0]  cb_mpmmstate,
  output      logic  [NUM_CMPXCORES-1:0]      cb_dispblk,

  input wire logic [NUM_CMPXCORES-1:0] cpu_ncoreerrirq_i     ,
  input wire logic [NUM_CMPXCORES-1:0] cpu_ncorefaultirq_i   ,
  input wire logic                     cpu_ncomplexerrirq_i  ,
  input wire logic                     cpu_ncomplexfaultirq_i,

  input wire logic [NUM_CMPXPES-1:0]   cpu_npmbirq,     
  input wire logic [NUM_CMPXPES-1:0]   cpu_ntrbirq,

  input  wire  logic [10:0]  sys_chi_nodeid_i,

  input  wire logic                             cpu_txsactivem0_i,      

  input  wire logic                             cpu_txreq0flitpendm0_i, 
  input  wire logic                             cpu_txreq0flitvm0_i,    
  input  wire chi_cb_txreq_flit_t               cpu_txreq0flitm0_i,     
  output      logic                             cb_txreq0lcrdvm0_o,     

  input  wire logic                             cpu_txrsp0flitpendm0_i, 
  input  wire logic                             cpu_txrsp0flitvm0_i,    
  input  wire chi_cb_txrsp_flit_t               cpu_txrsp0flitm0_i,     
  output      logic                             cb_txrsp0lcrdvm0_o,     

  input  wire logic                             cpu_txdat0flitpendm0_i, 
  input  wire logic                             cpu_txdat0flitvm0_i,    
  input  wire chi_cb_txdat_flit_t               cpu_txdat0flitm0_i,     
  output      logic                             cb_txdat0lcrdvm0_o,     

  output      logic                             cb_rxsnp0flitpendm0_o,  
  output      logic                             cb_rxsnp0flitvm0_o,     
  output      chi_cb_rxsnp_flit_t               cb_rxsnp0flitm0_o,      
  input  wire logic                             cpu_rxsnp0lcrdvm0_i,    

  output      logic                             cb_rxrsp0flitpendm0_o,  
  output      logic                             cb_rxrsp0flitvm0_o,     
  output      chi_cb_rxrsp_flit_t               cb_rxrsp0flitm0_o,      
  input  wire logic                             cpu_rxrsp0lcrdvm0_i,    

  output      logic                             cb_rxrsp1flitpendm0_o,  
  output      logic                             cb_rxrsp1flitvm0_o,     
  output      chi_cb_rxrsp_flit_t               cb_rxrsp1flitm0_o,      
  input  wire logic                             cpu_rxrsp1lcrdvm0_i,    

  output      logic                             cb_rxdat0flitpendm0_o,  
  output      logic                             cb_rxdat0flitvm0_o,     
  output      chi_cb_rxdat_flit_t               cb_rxdat0flitm0_o,      
  input  wire logic                             cpu_rxdat0lcrdvm0_i,    


  input   wire logic [NUM_CMPXPES-1:0] cpu_ncommirq,      
  input   wire logic [NUM_CMPXPES-1:0] cpu_npmuirq,       
  input   wire logic                   cpu_elastopclock,  

  output      logic [SPCNT_WIDTH-1:0] cb_spcnt,           
  output      logic                   cb_spcntpct,        
  output      logic                   cb_spcnten,         

  output      logic [NUM_CMPXCORES-1:0] cb_pmusnapshotreq ,    
  input  wire logic [NUM_CMPXCORES-1:0] cpu_pmusnapshotack,    

  input  wire logic [NUM_CMPXPES-1:0] cpu_coreinstrret,   

  output      logic [63:0] cb_tsvalueb,    
  output      logic        cb_tsvalueb_en, 

  output      logic        cb_atready,     
  output      logic        cb_afvalid,     
  input  wire logic [31:0] cpu_atdata,     
  input  wire logic        cpu_atvalid,    
  input  wire logic [1:0]  cpu_atbytes,    
  input  wire logic        cpu_afready,    
  input  wire logic [6:0]  cpu_atid,       
  output      logic        cb_syncreq,     

  input  wire logic        cpu_etmenabled, 

  input  wire logic                   cpu_cstvalid_i,  
  input  wire logic [TDATA_W-1:0]     cpu_cstdata_i,   
  input  wire logic                   cpu_cstlast_i,   
  input  wire logic [TUSER_W-1:0]     cpu_cstuser_i,   
  input  wire cpu_axi_tid_t           cpu_cstid_i,     
  output      logic                   cb_cstready_o,   

  output      logic                   cb_sctvalid_o,   
  output      logic [TDATA_W-1:0]     cb_sctdata_o,    
  output      logic                   cb_sctlast_o,    
  output      logic [TUSER_W-1:0]     cb_sctuser_o,    
  output      cpu_axi_tid_t           cb_sctid_o,      
  input  wire logic                   cpu_sctready_i,  

  output logic cb_dftcgen,             
  output logic cb_dftrstdisable,       
  output logic cb_dftramhold,          
  output logic cb_dftmcphold,          
  output logic cb_dftholddisable,      
  output logic cb_dftstretchclkbypass, 

  output logic cb_mbistreq       

);
  localparam TXREQ_CPU_FLIT_WIDTH = $bits(chi_cb_txreq_flit_t);
  localparam TXDAT_CPU_FLIT_WIDTH = $bits(chi_cb_txdat_flit_t);
  localparam TXRSP_CPU_FLIT_WIDTH = $bits(chi_cb_txrsp_flit_t);
  localparam RXDAT_CPU_FLIT_WIDTH = $bits(chi_cb_rxdat_flit_t);
  localparam RXSNP_CPU_FLIT_WIDTH = $bits(chi_cb_rxsnp_flit_t);
  localparam RXRSP_CPU_FLIT_WIDTH = $bits(chi_cb_rxrsp_flit_t);
  localparam TXREQ_CB_FLIT_WIDTH  = $bits(chi_cb_txreq_flit_t);
  localparam TXDAT_CB_FLIT_WIDTH  = $bits(chi_cb_txdat_flit_t);
  localparam TXRSP_CB_FLIT_WIDTH  = $bits(chi_cb_txrsp_flit_t);
  localparam RXDAT_CB_FLIT_WIDTH  = $bits(chi_cb_rxdat_flit_t);
  localparam RXSNP_CB_FLIT_WIDTH  = $bits(chi_cb_rxsnp_flit_t);
  localparam RXRSP_CB_FLIT_WIDTH  = $bits(chi_cb_rxrsp_flit_t);
  localparam TXREQ_INT_FLIT_WIDTH = $bits(chi_cb_int_txreq_flit_t);
  localparam TXDAT_INT_FLIT_WIDTH = $bits(chi_cb_int_txdat_flit_t);
  localparam TXRSP_INT_FLIT_WIDTH = $bits(chi_cb_int_txrsp_flit_t);
  localparam RXDAT_INT_FLIT_WIDTH = $bits(chi_cb_int_rxdat_flit_t);
  localparam RXSNP_INT_FLIT_WIDTH = $bits(chi_cb_int_rxsnp_flit_t);
  localparam RXRSP_INT_FLIT_WIDTH = $bits(chi_cb_int_rxrsp_flit_t);
  localparam AXI_STREAM_PAYLD_W   = AXI_DATA_W;

  localparam TXREQ_FIFO_DEPTH      = `PERSEUS_CB_TXREQ_FIFO_DEPTH;
  localparam TXDAT_FIFO_DEPTH      = `PERSEUS_CB_TXDAT_FIFO_DEPTH;
  localparam TXRSP_FIFO_DEPTH      = `PERSEUS_CB_TXRSP_FIFO_DEPTH;
  localparam RXSNP_FIFO_DEPTH      = `PERSEUS_CB_RXSNP_FIFO_DEPTH;
  localparam RXRSP_FIFO_DEPTH      = `PERSEUS_CB_RXRSP_FIFO_DEPTH;
  localparam RXDAT_FIFO_DEPTH      = `PERSEUS_CB_RXDAT_FIFO_DEPTH;
  localparam AXI_STREAM_FIFO_DEPTH = `PERSEUS_CB_AXI_STREAM_FIFO_DEPTH;
  localparam ATB_FIFO_DEPTH        = `PERSEUS_CB_ATB_FIFO_DEPTH;

  localparam CHI_ADDR_WIDTH = CHI_PA_W;
  wire        cb_pseldc;      
  wire [16:2] cb_paddrdc;     
  wire        cb_penabledc;   
  wire        cb_pwritedc;    
  wire [31:0] cb_pwdatadc;    
  wire [31:0] cpu_prdatadc;   
  wire        cpu_preadydc;   
  wire        cpu_pslverrdc;  
  wire        cpu_pselcd;     
  wire [4:2]  cpu_paddrcd;    
  wire        cpu_penablecd;  
  wire        cpu_pwritecd;   
  wire [7:0]  cpu_pwdatacd;   
  wire        cb_preadycd;    
  wire        cb_pslverrcd;   

  logic                                                sys_cpu_axistream_powerdown_qacceptn;
  logic                                                sys_cpu_axistream_powerdown_qactive;
  logic                                                sys_cpu_axistream_powerdown_qdeny;
  logic                                                cpu_sys_axistream_powerdown_qreqn;

  logic                                                cpu_sys_axistream_clk_qactive;
  logic                                                sys_cpu_axistream_clk_qactive;

  logic                                                sys_cpu_axistream_fifo_ptr_reset_req;
  logic                                                cpu_sys_axistream_fifo_ptr_reset_ack;

  logic                                                cpu_sys_axistream_fifo_ptr_reset_req;
  logic                                                sys_cpu_axistream_fifo_ptr_reset_ack;

  logic [AXI_STREAM_PAYLD_W*AXI_STREAM_FIFO_DEPTH-1:0] cpu_sys_axistream_cs_fifo_data;
  logic                    [AXI_STREAM_FIFO_DEPTH-1:0] cpu_sys_axistream_cs_wptr;
  logic                    [AXI_STREAM_FIFO_DEPTH-1:0] cpu_sys_axistream_sc_rptr;

  logic [AXI_STREAM_PAYLD_W*AXI_STREAM_FIFO_DEPTH-1:0] sys_cpu_axistream_sc_fifo_data;
  logic                    [AXI_STREAM_FIFO_DEPTH-1:0] sys_cpu_axistream_cs_rptr;
  logic                    [AXI_STREAM_FIFO_DEPTH-1:0] sys_cpu_axistream_sc_wptr;

  logic           cpu_sys_chi_clk_qactive;
  logic           sys_cpu_chi_clk_qactive;

  logic [NUM_CMPXCORES-1:0] cpu_sys_coreerrirq     ;
  logic [NUM_CMPXCORES-1:0] cpu_sys_corefaultirq   ;
  logic                 cpu_sys_complexerrirq  ;
  logic                 cpu_sys_complexfaultirq;

  wire                                                                          cpu_sys_atb_clk_qactive;
  wire   [ATB_FIFO_DEPTH*ATB_DATA_W-1:0]                                        cpu_sys_atb_fifo_data;
  wire                                                                          cpu_sys_atb_fifo_ptr_reset_req;
  wire                                                                          cpu_sys_atb_flushack;
  wire                                                                          cpu_sys_atb_flushen;
  wire                                                                          cpu_sys_atb_powerdown_qreqn;
  wire                                                                          cpu_sys_atb_syncreq_ack;
  wire   [ATB_FIFO_DEPTH-1:0]                                                   cpu_sys_atb_wptr;
  wire   [NUM_CMPXPES-1:0]                                                      cpu_sys_coreinstrret_req;
  wire                                                                          cpu_sys_elastopclock;
  wire                                                                          cpu_sys_event_powerdown_qreqn;
  wire   [NUM_CMPXPES-1:0]                                                      cpu_sys_eventi_ack;
  wire                                                                          cpu_sys_evento_req;
  wire   [NUM_CMPXPES-1:0]                                                      cpu_sys_eventstrmdisable;
  wire                                                                          cpu_sys_vpu_qaccept;
  wire                                                                          cpu_sys_vpu_qactive_req;
  wire                                                                          cpu_sys_vpu_qdeny;
  wire   [NUM_CMPXCORES-1:0]                                                    cpu_sys_reset_sync_done;
  wire                                                                          cpu_sys_sharedreset_sync_done;
  wire                                                                          cpu_sys_vpureset_sync_done;
  wire                                                                          cpu_sys_spcnt_ack;
  wire   [NUM_CMPXPES-1:0]                                                      cpu_sys_timer_reset_reqn;
  wire                                                                          cpu_sys_timestamp_ack;
  wire                                                                          cpu_sys_timestamp_powerdown_qreqn;
  wire   [NUM_CMPXPES-1:0]                                                      cpu_sys_vcpumntirq;
  wire   [NUM_CMPXCORES-1:0]                                                    sys_cpu_archcgen;
  wire                                                                          sys_cpu_sharedarchcgen;
  wire                                                                          sys_cpu_atb_fifo_ptr_reset_ack;
  wire                                                                          sys_cpu_atb_flushreq;
  wire                                                                          sys_cpu_atb_powerdown_qacceptn;
  wire                                                                          sys_cpu_atb_powerdown_qactive;
  wire                                                                          sys_cpu_atb_powerdown_qdeny;
  wire   [ATB_FIFO_DEPTH-1:0]                                                   sys_cpu_atb_rptr;
  wire                                                                          sys_cpu_atb_syncreq_req;
  wire   [NUM_CMPXCORES-1:0]                                                    sys_cpu_clk;
  wire                                                                          sys_cpu_sharedclk;
  wire                                                                          sys_cpu_sharedvpuclk;
  wire   [NUM_CMPXPES-1:0]                                                      sys_cpu_coreinstrret_ack;

  wire                                                                          sys_cpu_dftcgen;
  wire                                                                          sys_cpu_dftcoreclkdisable;
  wire                                                                          sys_cpu_dftmcphold;
  wire                                                                          sys_cpu_dftramhold;
  wire   [1:0]                                                                  sys_cpu_dftrstdisable;
  wire                                                                          sys_cpu_dftholddisable;
  wire                                                                          sys_cpu_dftstretchclkbypass;
  wire                                                                          sys_cpu_discacheinvld;
  wire                                                                          sys_cpu_event_powerdown_qacceptn;
  wire   [NUM_CMPXPES-1:0]                                                      sys_cpu_eventi_req;
  wire                                                                          sys_cpu_evento_ack;
  wire                                                                          sys_cpu_mbistreq;
  wire   [NUM_CMPXCORES-1:0]                                                    sys_cpu_ncomplexreset;
  wire   [NUM_CMPXCORES-1:0]                                                    sys_cpu_ncomplexporeset;
  wire                                                                          sys_cpu_nsharedreset;
  wire                                                                          sys_cpu_nsharedporeset;
  wire                                                                          sys_cpu_nvpureset;
  wire                                                                          sys_cpu_vpu_qactive_ack;
  wire                                                                          sys_cpu_vpu_qreq;
  wire                                                                          sys_cpu_mbistreset;
  wire   [SPCNT_WIDTH:0]                                                        sys_cpu_spcnt_payload;
  wire                                                                          sys_cpu_spcnt_req;
  wire                                                                          sys_cpu_sri_ack;
  wire   [63:0]                                                                 sys_cpu_sri_ack_payload;
  wire   [NUM_CMPXPES-1:0]                                                      sys_cpu_timer_reset_ackn;
  wire   [63:0]                                                                 sys_cpu_timestamp_payload;
  wire                                                                          sys_cpu_timestamp_powerdown_qacceptn;
  wire                                                                          sys_cpu_timestamp_req;

  logic         [NUM_CMPXCORES-1:0]                          sys_cpu_idle_preq;
  logic         [NUM_CMPXCORES-1:0]                          cpu_sys_idle_dbgnopwrdwn;
  logic         [NUM_CMPXCORES-1:0]                          cpu_sys_idle_paccept;
  logic         [NUM_CMPXCORES-1:0]                          cpu_sys_idle_pactive_run;
  logic         [NUM_CMPXCORES-1:0]                          cpu_sys_idle_pactive_warmrst;
  logic         [NUM_CMPXCORES-1:0]                          cpu_sys_idle_pdeny;
  logic         [NUM_CMPXPES-1:0]                            cpu_sys_idle_wfereq;
  logic         [NUM_CMPXPES-1:0]                            cpu_sys_idle_wfireqn;
  logic         [NUM_CMPXCORES-1:0]                          cpu_sys_wfx_qstate_run;
  logic         [NUM_CMPXCORES-1:0]                          cpu_sys_wfx_qstate_run_ns;
  cpu_pstate_t  [NUM_CMPXCORES-1:0]                          sys_cpu_idle_pstate;

  logic        [NUM_CMPXCORES-1:0]                           sys_cpu_idle_reset_req;
  logic        [NUM_CMPXCORES-1:0]                           cpu_sys_idle_reset_ack;

  logic        [NUM_CMPXCORES-1:0]                           sys_cpu_warmreset_wfxwake;

  logic           cpu_sys_syscoreqm0;
  logic           sys_cpu_syscoackm0;

  logic           cpu_sys_chi_fifo_ptr_reset_ackm0;
  logic           cpu_sys_chi_fifo_ptr_reset_reqm0;
  logic           sys_cpu_chi_fifo_ptr_reset_ackm0;
  logic           sys_cpu_chi_fifo_ptr_reset_reqm0;

  logic           cpu_sys_chi_rxlinkactiveackm0;
  logic           cpu_sys_chi_txlinkactivereqm0;
  logic           sys_cpu_chi_rxlinkactivereqm0;
  logic           sys_cpu_chi_txlinkactiveackm0;

  logic           cpu_sys_chi_txsactivem0;
  logic           cpu_sys_chi_powerdown_qreqnm0;
  logic           sys_cpu_chi_powerdown_qacceptnm0;
  logic           sys_cpu_chi_powerdown_qactivem0;
  logic           sys_cpu_chi_powerdown_qdenym0;

  logic           cpu_sys_chi_rxdat0lcrdvm0    ;
  logic           cpu_sys_chi_rxdat0speclcrdvm0;
  logic           cpu_sys_chi_rxrsp0lcrdvm0    ;
  logic           cpu_sys_chi_rxrsp0speclcrdvm0;
  logic           cpu_sys_chi_rxrsp1lcrdvm0    ;
  logic           cpu_sys_chi_rxrsp1speclcrdvm0;
  logic           cpu_sys_chi_rxsnp0lcrdvm0    ;
  logic           cpu_sys_chi_rxsnp0speclcrdvm0;
  logic           cpu_sys_chi_txdat0flitpendm0 ;
  logic           cpu_sys_chi_txdat0flitvm0    ;
  logic           cpu_sys_chi_txdat0linkflitm0 ;
  logic           cpu_sys_chi_txreq0flitpendm0 ;
  logic           cpu_sys_chi_txreq0flitvm0    ;
  logic           cpu_sys_chi_txreq0linkflitm0 ;
  logic           cpu_sys_chi_txrsp0flitpendm0 ;
  logic           cpu_sys_chi_txrsp0flitvm0    ;
  logic           cpu_sys_chi_txrsp0linkflitm0 ;
  logic           sys_cpu_chi_rxdat0flitpendm0 ;
  logic           sys_cpu_chi_rxdat0flitvm0    ;
  logic           sys_cpu_chi_rxdat0linkflitm0 ;
  logic           sys_cpu_chi_rxrsp0flitpendm0 ;
  logic           sys_cpu_chi_rxrsp0flitvm0    ;
  logic           sys_cpu_chi_rxrsp0linkflitm0 ;
  logic           sys_cpu_chi_rxrsp1flitpendm0 ;
  logic           sys_cpu_chi_rxrsp1flitvm0    ;
  logic           sys_cpu_chi_rxrsp1linkflitm0 ;
  logic           sys_cpu_chi_rxsnp0flitpendm0 ;
  logic           sys_cpu_chi_rxsnp0flitvm0    ;
  logic           sys_cpu_chi_rxsnp0linkflitm0 ;
  logic           sys_cpu_chi_txdat0lcrdvm0    ;
  logic           sys_cpu_chi_txreq0lcrdvm0    ;
  logic           sys_cpu_chi_txrsp0lcrdvm0    ;

  logic  [RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0] sys_cpu_chi_rxrsp0_fifo_datam0;
  logic  [RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0] sys_cpu_chi_rxrsp1_fifo_datam0;
  logic  [TXREQ_FIFO_DEPTH*TXREQ_INT_FLIT_WIDTH-1:0] cpu_sys_chi_txreq0_fifo_datam0;
  logic  [RXRSP_FIFO_DEPTH-1:0]                      cpu_sys_chi_rxrsp0_rptrm0;
  logic  [RXRSP_FIFO_DEPTH-1:0]                      cpu_sys_chi_rxrsp1_rptrm0;
  logic  [TXREQ_FIFO_DEPTH-1:0]                      cpu_sys_chi_txreq0_wptrm0;
  logic  [RXRSP_FIFO_DEPTH-1:0]                      sys_cpu_chi_rxrsp0_wptrm0;
  logic  [RXRSP_FIFO_DEPTH-1:0]                      sys_cpu_chi_rxrsp1_wptrm0;
  logic  [TXREQ_FIFO_DEPTH-1:0]                      sys_cpu_chi_txreq0_rptrm0;
  logic  [RXDAT_FIFO_DEPTH*RXDAT_INT_FLIT_WIDTH-1:0] sys_cpu_chi_rxdat0_fifo_datam0;
  logic  [RXDAT_FIFO_DEPTH-1:0]                      cpu_sys_chi_rxdat0_rptrm0;
  logic  [RXDAT_FIFO_DEPTH-1:0]                      sys_cpu_chi_rxdat0_wptrm0;
  logic  [TXDAT_FIFO_DEPTH*TXDAT_INT_FLIT_WIDTH-1:0] cpu_sys_chi_txdat0_fifo_datam0;
  logic  [TXDAT_FIFO_DEPTH-1:0]                      cpu_sys_chi_txdat0_wptrm0;
  logic  [TXDAT_FIFO_DEPTH-1:0]                      sys_cpu_chi_txdat0_rptrm0;
  logic  [RXSNP_FIFO_DEPTH*RXSNP_INT_FLIT_WIDTH-1:0] sys_cpu_chi_rxsnp0_fifo_datam0;
  logic  [TXRSP_FIFO_DEPTH*TXRSP_INT_FLIT_WIDTH-1:0] cpu_sys_chi_txrsp0_fifo_datam0;
  logic  [RXSNP_FIFO_DEPTH-1:0]                      cpu_sys_chi_rxsnp0_rptrm0;
  logic  [TXRSP_FIFO_DEPTH-1:0]                      cpu_sys_chi_txrsp0_wptrm0;
  logic  [RXSNP_FIFO_DEPTH-1:0]                      sys_cpu_chi_rxsnp0_wptrm0;
  logic  [TXRSP_FIFO_DEPTH-1:0]                      sys_cpu_chi_txrsp0_rptrm0;
  logic  [RXDAT_CPU_FLIT_WIDTH-1:0]                  sys_cpu_chi_rxdat0flitm0;
  logic  [RXRSP_CPU_FLIT_WIDTH-1:0]                  sys_cpu_chi_rxrsp0flitm0;
  logic  [RXRSP_CPU_FLIT_WIDTH-1:0]                  sys_cpu_chi_rxrsp1flitm0;
  logic  [RXSNP_CPU_FLIT_WIDTH-1:0]                  sys_cpu_chi_rxsnp0flitm0;
  logic  [TXDAT_CPU_FLIT_WIDTH-1:0]                  cpu_sys_chi_txdat0flitm0;
  logic  [TXREQ_CPU_FLIT_WIDTH-1:0]                  cpu_sys_chi_txreq0flitm0;
  logic  [TXRSP_CPU_FLIT_WIDTH-1:0]                  cpu_sys_chi_txrsp0flitm0;



  perseus_cb_cpu #(
    .NUM_CHI               ( NUM_CHI ),
    .CMPXABLE              ( CMPXABLE ),
    .NUM_CMPXCORES         ( NUM_CMPXCORES ),
    .NUM_CMPXPES           ( NUM_CMPXPES ),
    .TXREQ_CPU_FLIT_WIDTH  ( TXREQ_CPU_FLIT_WIDTH ),
    .TXDAT_CPU_FLIT_WIDTH  ( TXDAT_CPU_FLIT_WIDTH ),
    .TXRSP_CPU_FLIT_WIDTH  ( TXRSP_CPU_FLIT_WIDTH ),
    .RXSNP_CPU_FLIT_WIDTH  ( RXSNP_CPU_FLIT_WIDTH ),
    .RXDAT_CPU_FLIT_WIDTH  ( RXDAT_CPU_FLIT_WIDTH ),
    .RXRSP_CPU_FLIT_WIDTH  ( RXRSP_CPU_FLIT_WIDTH ),
    .AXI_STREAM_PAYLD_W    ( AXI_STREAM_PAYLD_W   ),
    .AXI_STREAM_FIFO_DEPTH ( AXI_STREAM_FIFO_DEPTH),
    .ASYNC_BRIDGE          ( ASYNC_BRIDGE ),
    .DOUBLE_PUMPED         ( DOUBLE_PUMPED ),
    .REPLICATED_RXRSP      ( REPLICATED_RXRSP ),
    .TXREQ_FIFO_DEPTH      ( TXREQ_FIFO_DEPTH ),
    .TXRSP_FIFO_DEPTH      ( TXRSP_FIFO_DEPTH ),
    .TXDAT_FIFO_DEPTH      ( TXDAT_FIFO_DEPTH ),
    .RXSNP_FIFO_DEPTH      ( RXSNP_FIFO_DEPTH ),
    .RXRSP_FIFO_DEPTH      ( RXRSP_FIFO_DEPTH ),
    .RXDAT_FIFO_DEPTH      ( RXDAT_FIFO_DEPTH ),
    .RXDAT_CPU_MAX_CREDITS ( RXDAT_CPU_MAX_CREDITS ),
    .RXSNP_CPU_MAX_CREDITS ( RXSNP_CPU_MAX_CREDITS ),
    .RXRSP_CPU_MAX_CREDITS ( RXRSP_CPU_MAX_CREDITS ),
    .ATB_FIFO_DEPTH        ( ATB_FIFO_DEPTH ),
    .PA_W                  ( PA_W ),
    .CPU_DATA_W            ( CPU_DATA_W ),
    .SPCNT_EN              ( SPCNT_EN ),
    .SPCNT_WIDTH           ( SPCNT_WIDTH ),
    .CPU_SYNC_LEVELS       ( CPU_SYNC_LEVELS ),
    .SYS_SYNC_LEVELS       ( SYS_SYNC_LEVELS )
  ) u_cpu (
    .complexclk        ( complexclk        ), 
    .sys_cpu_clk       ( sys_cpu_clk       ), 
    .sys_cpu_sharedclk ( sys_cpu_sharedclk ), 
    .coreclk           ( clk               ), 
    .sharedclk         ( sharedclk         ), 

    .sys_cpu_sharedvpuclk ( sys_cpu_sharedvpuclk ), 
    .sharedvpuclk         (     ), 
    .sharedvpureset_n     (     ), 

    .dbgreset_n  ( dbgreset_n  ), 
    .warmreset_n ( warmreset_n ), 
    .sharedwarmreset_n      ( sharedwarmreset_n ), 
    .shareddbgreset_n       ( shareddbgreset_n  ), 

    .sys_cpu_ncomplexporeset( sys_cpu_ncomplexporeset[NUM_CMPXCORES-1:0] ), 
    .sys_cpu_ncomplexreset  ( sys_cpu_ncomplexreset  [NUM_CMPXCORES-1:0] ), 
    .sys_cpu_nsharedporeset ( sys_cpu_nsharedporeset ), 
    .sys_cpu_nsharedreset   ( sys_cpu_nsharedreset   ), 

    .sys_cpu_nvpureset      ( sys_cpu_nvpureset      ), 

    .cb_mbistreq                ( cb_mbistreq ), 
    .sys_cpu_mbistreq           ( sys_cpu_mbistreq ), 
    .sys_cpu_nmbistreset        ( sys_cpu_mbistreset ), 

    .cb_dftcgen                 ( cb_dftcgen                  ), 
    .cb_dftmcphold              ( cb_dftmcphold               ), 
    .cb_dftramhold              ( cb_dftramhold               ), 
    .cb_dftrstdisable           ( cb_dftrstdisable            ), 
    .cb_dftholddisable          ( cb_dftholddisable           ), 
    .cb_dftstretchclkbypass     ( cb_dftstretchclkbypass      ), 
    .sys_cpu_dftcgen            ( sys_cpu_dftcgen             ), 
    .sys_cpu_dftmcphold         ( sys_cpu_dftmcphold          ), 
    .sys_cpu_dftramhold         ( sys_cpu_dftramhold          ), 
    .sys_cpu_dftrstdisable      ( sys_cpu_dftrstdisable[1:0]  ), 
    .sys_cpu_dftcoreclkdisable  ( sys_cpu_dftcoreclkdisable   ), 
    .sys_cpu_dftholddisable     ( sys_cpu_dftholddisable      ), 
    .sys_cpu_dftstretchclkbypass( sys_cpu_dftstretchclkbypass ), 

    .cb_discacheinvld      ( cb_discacheinvld      ), 
    .sys_cpu_discacheinvld ( sys_cpu_discacheinvld ), 

    .cb_flcore_preq            ( cb_flcore_preq[NUM_CMPXCORES-1:0]   ), 
    .cb_flcore_pstate          ( cb_flcore_pstate[NUM_CMPXCORES-1:0] ), 
    .cpu_flcore_paccept        ( cpu_flcore_paccept[NUM_CMPXCORES-1:0]),
    .cb_sharedflcore_preq      ( cb_sharedflcore_preq                ), 
    .cb_sharedflcore_pstate    ( cb_sharedflcore_pstate              ), 
    .cpu_sharedflcore_paccept  ( cpu_sharedflcore_paccept            ), 

    .cb_wfxqreqn           ( cb_wfxqreqn [NUM_CMPXCORES-1:0]   ), 
    .cpu_wfxqacceptn       ( cpu_wfxqacceptn[NUM_CMPXCORES-1:0]), 
    .cpu_wfxqdeny          ( cpu_wfxqdeny[NUM_CMPXCORES-1:0]), 

    .cpu_dbgidle              ( cpu_dbgidle [NUM_CMPXCORES-1:0] ), 
    .cpu_intfidle             ( cpu_intfidle[NUM_CMPXCORES-1:0] ), 
    .cpu_shareddbgidle        ( cpu_shareddbgidle               ), 
    .cpu_sharedintfidle       ( cpu_sharedintfidle              ), 

    .cb_wfeack                ( cb_wfeack  [NUM_CMPXPES-1:0]    ), 
    .cb_wfiack                ( cb_wfiack  [NUM_CMPXPES-1:0]    ), 
    .cpu_wfereq               ( cpu_wfereq [NUM_CMPXPES-1:0]    ), 
    .cpu_wfireq               ( cpu_wfireq [NUM_CMPXPES-1:0]    ), 
    .cpu_wfxwake              ( cpu_wfxwake[NUM_CMPXPES-1:0]    ), 

    .sys_cpu_warmreset_wfxwake( sys_cpu_warmreset_wfxwake[NUM_CMPXCORES-1:0]  ), 

    .cpu_dbgnopwrdwn               ( cpu_dbgnopwrdwn          ), 
    .cpu_warmrstreq                ( cpu_warmrstreq           ), 
    .cb_thread_nwarmrst            ( cb_thread_nwarmrst       ), 
    .cb_thread_pwrdwn_status       ( cb_thread_pwrdwn_status  ), 

    .cpu_sys_idle_wfereq          ( cpu_sys_idle_wfereq         [NUM_CMPXPES-1:0]        ),
    .cpu_sys_idle_wfireqn         ( cpu_sys_idle_wfireqn        [NUM_CMPXPES-1:0]        ),
    .cpu_sys_idle_paccept         ( cpu_sys_idle_paccept        [NUM_CMPXCORES-1:0]      ),
    .cpu_sys_idle_pactive_run     ( cpu_sys_idle_pactive_run    [NUM_CMPXCORES-1:0]      ),
    .cpu_sys_idle_pactive_warmrst ( cpu_sys_idle_pactive_warmrst[NUM_CMPXCORES-1:0]      ),
    .cpu_sys_idle_pdeny           ( cpu_sys_idle_pdeny          [NUM_CMPXCORES-1:0]      ),
    .sys_cpu_idle_preq            ( sys_cpu_idle_preq           [NUM_CMPXCORES-1:0]      ),
    .cpu_sys_idle_dbgnopwrdwn     ( cpu_sys_idle_dbgnopwrdwn    [NUM_CMPXCORES-1:0]      ),
    .sys_cpu_idle_pstate          ( sys_cpu_idle_pstate         [NUM_CMPXCORES-1:0]      ),
    .cpu_sys_wfx_qstate_run       ( cpu_sys_wfx_qstate_run      [NUM_CMPXCORES-1:0]      ),
    .cpu_sys_wfx_qstate_run_ns    ( cpu_sys_wfx_qstate_run_ns   [NUM_CMPXCORES-1:0]      ),

    .sys_cpu_idle_reset_req        ( sys_cpu_idle_reset_req[NUM_CMPXCORES-1:0] ), 
    .cpu_sys_idle_reset_ack        ( cpu_sys_idle_reset_ack[NUM_CMPXCORES-1:0] ), 

    .cb_vpuqreqn              ( cb_vpuqreqn     ), 
    .cpu_vpuqacceptn          ( cpu_vpuqacceptn ), 
    .cpu_vpuqactive           ( cpu_vpuqactive  ), 
    .cpu_vpuqdeny             ( cpu_vpuqdeny    ), 
    .cpu_sys_vpu_qaccept      ( cpu_sys_vpu_qaccept ), 
    .cpu_sys_vpu_qdeny        ( cpu_sys_vpu_qdeny   ), 
    .sys_cpu_vpu_qreq         ( sys_cpu_vpu_qreq    ), 
    .cpu_sys_vpu_qactive_req  ( cpu_sys_vpu_qactive_req ), 
    .sys_cpu_vpu_qactive_ack  ( sys_cpu_vpu_qactive_ack ), 

    .cpu_elastopclock         ( cpu_elastopclock ), 
    .cpu_sys_elastopclock     ( cpu_sys_elastopclock ), 
    .cpu_sys_timer_reset_reqn ( cpu_sys_timer_reset_reqn[NUM_CMPXPES-1:0] ), 

    .sys_cpu_archcgen         ( sys_cpu_archcgen[NUM_CMPXCORES-1:0]       ), 
    .sys_cpu_sharedarchcgen   ( sys_cpu_sharedarchcgen                    ), 
    .sys_cpu_timer_reset_ackn ( sys_cpu_timer_reset_ackn[NUM_CMPXPES-1:0] ), 

    .cpu_sys_reset_sync_done       ( cpu_sys_reset_sync_done[NUM_CMPXCORES-1:0]), 
    .cpu_sys_sharedreset_sync_done ( cpu_sys_sharedreset_sync_done             ), 
    .cpu_sys_vpureset_sync_done    ( cpu_sys_vpureset_sync_done                ), 

    .cpu_ncoreerrirq_i      ( cpu_ncoreerrirq_i   [NUM_CMPXCORES-1:0]), 
    .cpu_ncorefaultirq_i    ( cpu_ncorefaultirq_i [NUM_CMPXCORES-1:0]), 
    .cpu_sys_coreerrirq_o   ( cpu_sys_coreerrirq  [NUM_CMPXCORES-1:0]), 
    .cpu_sys_corefaultirq_o ( cpu_sys_corefaultirq[NUM_CMPXCORES-1:0]), 

    .cpu_ncomplexerrirq_i     ( cpu_ncomplexerrirq_i   ),
    .cpu_ncomplexfaultirq_i   ( cpu_ncomplexfaultirq_i ),
    .cpu_sys_complexerrirq_o  ( cpu_sys_complexerrirq  ),
    .cpu_sys_complexfaultirq_o( cpu_sys_complexfaultirq),

    .cpu_ntrbirq        ( cpu_ntrbirq       [NUM_CMPXPES-1:0] ), 
    .cpu_npmbirq        ( cpu_npmbirq       [NUM_CMPXPES-1:0] ), 
    .cpu_ncommirq       ( cpu_ncommirq      [NUM_CMPXPES-1:0] ), 
    .cpu_npmuirq        ( cpu_npmuirq       [NUM_CMPXPES-1:0] ), 
    .cpu_nvcpumntirq    ( cpu_nvcpumntirq   [NUM_CMPXPES-1:0] ), 

    .cb_dispblk         ( cb_dispblk    [NUM_CMPXCORES-1:0]     ), 
    .cb_pdpstate        ( cb_pdpstate   [(NUM_CMPXCORES*4)-1:0] ), 
    .cb_mpmmstate       ( cb_mpmmstate  [(NUM_CMPXCORES*2)-1:0] ), 
    .cb_mpmmen          ( cb_mpmmen     [NUM_CMPXCORES-1:0]     ), 

    .cb_eladisable      ( cb_eladisable [NUM_CMPXCORES-1:0]   ), 
    .cb_dbgen           ( cb_dbgen      [NUM_CMPXCORES-1:0]   ), 
    .cb_spiden          ( cb_spiden     [NUM_CMPXCORES-1:0]   ), 
    .cb_nvirq           ( cb_nvirq      [NUM_CMPXPES-1:0]     ), 
    .cb_nvfiq           ( cb_nvfiq      [NUM_CMPXPES-1:0]     ), 
    .cb_nirq            ( cb_nirq       [NUM_CMPXPES-1:0]     ), 
    .cb_nfiq            ( cb_nfiq       [NUM_CMPXPES-1:0]     ), 

    .cb_afvalid     ( cb_afvalid       ), 
    .cb_atready     ( cb_atready       ), 
    .cpu_afready    ( cpu_afready      ), 
    .cpu_atbytes    ( cpu_atbytes[1:0] ), 
    .cpu_atdata     ( cpu_atdata [31:0]), 
    .cpu_atid       ( cpu_atid   [6:0] ), 
    .cpu_atvalid    ( cpu_atvalid      ), 
    .cpu_etmenabled ( cpu_etmenabled   ), 
    .cb_syncreq     ( cb_syncreq       ), 
    .cpu_sys_atb_syncreq_ack ( cpu_sys_atb_syncreq_ack ), 
    .sys_cpu_atb_syncreq_req ( sys_cpu_atb_syncreq_req ), 
    .cpu_sys_atb_flushack  ( cpu_sys_atb_flushack ), 
    .cpu_sys_atb_flushen   ( cpu_sys_atb_flushen  ), 
    .sys_cpu_atb_flushreq  ( sys_cpu_atb_flushreq ), 
    .cpu_sys_atb_wptr      ( cpu_sys_atb_wptr     [ATB_FIFO_DEPTH-1:0]    ), 
    .sys_cpu_atb_rptr      ( sys_cpu_atb_rptr     [ATB_FIFO_DEPTH-1:0]    ), 
    .cpu_sys_atb_fifo_data ( cpu_sys_atb_fifo_data[ATB_FIFO_DEPTH*ATB_DATA_W-1:0] ), 
    .sys_cpu_atb_fifo_ptr_reset_ack ( sys_cpu_atb_fifo_ptr_reset_ack ), 
    .cpu_sys_atb_fifo_ptr_reset_req ( cpu_sys_atb_fifo_ptr_reset_req ), 
    .cpu_sys_atb_powerdown_qreqn    ( cpu_sys_atb_powerdown_qreqn   ), 
    .sys_cpu_atb_powerdown_qacceptn ( sys_cpu_atb_powerdown_qacceptn), 
    .sys_cpu_atb_powerdown_qdeny    ( sys_cpu_atb_powerdown_qdeny   ), 
    .sys_cpu_atb_powerdown_qactive  ( sys_cpu_atb_powerdown_qactive ), 
    .cpu_sys_atb_clk_qactive        ( cpu_sys_atb_clk_qactive ), 

    .cb_pmusnapshotreq      ( cb_pmusnapshotreq      ), 
    .cpu_pmusnapshotack     ( cpu_pmusnapshotack     ), 

    .cb_tsvalueb    ( cb_tsvalueb[63:0] ), 
    .cb_tsvalueb_en ( cb_tsvalueb_en    ), 

    .cb_spcnt    ( cb_spcnt[SPCNT_WIDTH-1:0] ), 
    .cb_spcnten  ( cb_spcnten  ), 
    .cb_spcntpct ( cb_spcntpct ), 
    .sys_cpu_spcnt_req     ( sys_cpu_spcnt_req ), 
    .cpu_sys_spcnt_ack     ( cpu_sys_spcnt_ack ), 
    .sys_cpu_spcnt_payload ( sys_cpu_spcnt_payload[SPCNT_WIDTH:0] ), 
    .sys_cpu_timestamp_req     ( sys_cpu_timestamp_req ), 
    .cpu_sys_timestamp_ack     ( cpu_sys_timestamp_ack ), 
    .sys_cpu_timestamp_payload ( sys_cpu_timestamp_payload[63:0] ), 
    .cpu_sys_timestamp_powerdown_qreqn    ( cpu_sys_timestamp_powerdown_qreqn ), 
    .sys_cpu_timestamp_powerdown_qacceptn ( sys_cpu_timestamp_powerdown_qacceptn ), 

    .cb_eventi  ( cb_eventi[NUM_CMPXPES-1:0]  ), 
    .cpu_evento ( cpu_evento ), 
    .cpu_coreinstrret         ( cpu_coreinstrret[NUM_CMPXPES-1:0] ), 
    .cpu_eventstrmdisable     ( cpu_eventstrmdisable    [NUM_CMPXPES-1:0] ), 
    .cpu_sys_eventstrmdisable ( cpu_sys_eventstrmdisable[NUM_CMPXPES-1:0] ), 
    .cpu_sys_event_powerdown_qreqn    ( cpu_sys_event_powerdown_qreqn    ), 
    .sys_cpu_event_powerdown_qacceptn ( sys_cpu_event_powerdown_qacceptn ), 
    .sys_cpu_eventi_req       ( sys_cpu_eventi_req[NUM_CMPXPES-1:0] ), 
    .cpu_sys_eventi_ack       ( cpu_sys_eventi_ack[NUM_CMPXPES-1:0] ), 
    .cpu_sys_evento_req       ( cpu_sys_evento_req ), 
    .sys_cpu_evento_ack       ( sys_cpu_evento_ack ), 
    .cpu_sys_coreinstrret_req ( cpu_sys_coreinstrret_req[NUM_CMPXPES-1:0] ), 
    .sys_cpu_coreinstrret_ack ( sys_cpu_coreinstrret_ack[NUM_CMPXPES-1:0] ), 


    .cpu_cstvalid_i (cpu_cstvalid_i                        ), 
    .cpu_cstdata_i  (cpu_cstdata_i [TDATA_W-1:0]           ), 
    .cpu_cstlast_i  (cpu_cstlast_i                         ), 
    .cpu_cstuser_i  (cpu_cstuser_i [TUSER_W-1:0]           ), 
    .cpu_cstid_i    (cpu_cstid_i   [PKTID_W+CPU_PEID_W-1:0]), 
    .cb_cstready_o  (cb_cstready_o                         ), 

    .cb_sctvalid_o  (cb_sctvalid_o                         ), 
    .cb_sctdata_o   (cb_sctdata_o  [TDATA_W-1:0]           ), 
    .cb_sctlast_o   (cb_sctlast_o                          ), 
    .cb_sctuser_o   (cb_sctuser_o  [TUSER_W-1:0]           ), 
    .cb_sctid_o     (cb_sctid_o    [PKTID_W+CPU_PEID_W-1:0]), 
    .cpu_sctready_i (cpu_sctready_i                        ), 

    .cpu_sys_axistream_cs_wptr      ( cpu_sys_axistream_cs_wptr[AXI_STREAM_FIFO_DEPTH-1:0] ),
    .cpu_sys_axistream_cs_fifo_data ( cpu_sys_axistream_cs_fifo_data[AXI_STREAM_PAYLD_W*AXI_STREAM_FIFO_DEPTH-1:0] ),
    .sys_cpu_axistream_cs_rptr      ( sys_cpu_axistream_cs_rptr[AXI_STREAM_FIFO_DEPTH-1:0] ),

    .sys_cpu_axistream_sc_wptr      ( sys_cpu_axistream_sc_wptr[AXI_STREAM_FIFO_DEPTH-1:0] ),
    .sys_cpu_axistream_sc_fifo_data ( sys_cpu_axistream_sc_fifo_data[AXI_STREAM_PAYLD_W*AXI_STREAM_FIFO_DEPTH-1:0] ),
    .cpu_sys_axistream_sc_rptr      ( cpu_sys_axistream_sc_rptr[AXI_STREAM_FIFO_DEPTH-1:0] ),

    .sys_cpu_axistream_clk_qactive  ( sys_cpu_axistream_clk_qactive ),
    .cpu_sys_axistream_clk_qactive  ( cpu_sys_axistream_clk_qactive ),

    .sys_cpu_axistream_fifo_ptr_reset_req ( sys_cpu_axistream_fifo_ptr_reset_req ),
    .cpu_sys_axistream_fifo_ptr_reset_ack ( cpu_sys_axistream_fifo_ptr_reset_ack ),
    .cpu_sys_axistream_fifo_ptr_reset_req ( cpu_sys_axistream_fifo_ptr_reset_req ),
    .sys_cpu_axistream_fifo_ptr_reset_ack ( sys_cpu_axistream_fifo_ptr_reset_ack ),

    .cpu_sys_axistream_powerdown_qreqn    ( cpu_sys_axistream_powerdown_qreqn    ),
    .sys_cpu_axistream_powerdown_qacceptn ( sys_cpu_axistream_powerdown_qacceptn ),
    .sys_cpu_axistream_powerdown_qdeny    ( sys_cpu_axistream_powerdown_qdeny    ),
    .sys_cpu_axistream_powerdown_qactive  ( sys_cpu_axistream_powerdown_qactive  ),

    .sys_cpu_chi_clk_qactive_i          ( sys_cpu_chi_clk_qactive ),
    .cpu_sys_chi_clk_qactive_o          ( cpu_sys_chi_clk_qactive ),

    .cpu_txsactivem0_i ( cpu_txsactivem0_i  ),

    .cb_txreq0lcrdvm0_o       ( cb_txreq0lcrdvm0_o     ),
    .cpu_txreq0flitm0_i       ( cpu_txreq0flitm0_i[TXREQ_CPU_FLIT_WIDTH-1:0] ),
    .cpu_txreq0flitpendm0_i   ( cpu_txreq0flitpendm0_i ),
    .cpu_txreq0flitvm0_i      ( cpu_txreq0flitvm0_i    ),

    .cb_txrsp0lcrdvm0_o       ( cb_txrsp0lcrdvm0_o     ),
    .cpu_txrsp0flitm0_i       ( cpu_txrsp0flitm0_i[TXRSP_CPU_FLIT_WIDTH-1:0] ),
    .cpu_txrsp0flitpendm0_i   ( cpu_txrsp0flitpendm0_i ),
    .cpu_txrsp0flitvm0_i      ( cpu_txrsp0flitvm0_i    ),

    .cb_rxrsp0flitm0_o        ( cb_rxrsp0flitm0_o[RXRSP_CPU_FLIT_WIDTH-1:0] ),
    .cb_rxrsp0flitpendm0_o    ( cb_rxrsp0flitpendm0_o ),
    .cb_rxrsp0flitvm0_o       ( cb_rxrsp0flitvm0_o    ),
    .cpu_rxrsp0lcrdvm0_i      ( cpu_rxrsp0lcrdvm0_i   ),

    .cb_rxrsp1flitm0_o        ( cb_rxrsp1flitm0_o[RXRSP_CPU_FLIT_WIDTH-1:0] ),
    .cb_rxrsp1flitpendm0_o    ( cb_rxrsp1flitpendm0_o ),
    .cb_rxrsp1flitvm0_o       ( cb_rxrsp1flitvm0_o    ),
    .cpu_rxrsp1lcrdvm0_i      ( cpu_rxrsp1lcrdvm0_i   ),

    .cb_rxsnp0flitm0_o        ( cb_rxsnp0flitm0_o[RXSNP_CPU_FLIT_WIDTH-1:0] ),
    .cb_rxsnp0flitpendm0_o    ( cb_rxsnp0flitpendm0_o ),
    .cb_rxsnp0flitvm0_o       ( cb_rxsnp0flitvm0_o    ),
    .cpu_rxsnp0lcrdvm0_i      ( cpu_rxsnp0lcrdvm0_i   ),

    .cb_txdat0lcrdvm0_o       ( cb_txdat0lcrdvm0_o     ),
    .cpu_txdat0flitm0_i       ( cpu_txdat0flitm0_i[TXDAT_CPU_FLIT_WIDTH-1:0] ),
    .cpu_txdat0flitpendm0_i   ( cpu_txdat0flitpendm0_i ),
    .cpu_txdat0flitvm0_i      ( cpu_txdat0flitvm0_i    ),

    .cb_rxdat0flitm0_o        ( cb_rxdat0flitm0_o[RXDAT_CPU_FLIT_WIDTH-1:0] ),
    .cb_rxdat0flitpendm0_o    ( cb_rxdat0flitpendm0_o ),
    .cb_rxdat0flitvm0_o       ( cb_rxdat0flitvm0_o    ),
    .cpu_rxdat0lcrdvm0_i      ( cpu_rxdat0lcrdvm0_i   ),

    .sys_cpu_syscoackm0_i               ( sys_cpu_syscoackm0 ),
    .cpu_sys_syscoreqm0_o               ( cpu_sys_syscoreqm0 ),

    .cpu_sys_chi_txsactivem0_o          ( cpu_sys_chi_txsactivem0 ),

    .cpu_sys_chi_fifo_ptr_reset_ackm0_o ( cpu_sys_chi_fifo_ptr_reset_ackm0 ),
    .cpu_sys_chi_fifo_ptr_reset_reqm0_o ( cpu_sys_chi_fifo_ptr_reset_reqm0 ),
    .sys_cpu_chi_fifo_ptr_reset_ackm0_i ( sys_cpu_chi_fifo_ptr_reset_ackm0 ),
    .sys_cpu_chi_fifo_ptr_reset_reqm0_i ( sys_cpu_chi_fifo_ptr_reset_reqm0 ),

    .cpu_sys_chi_powerdown_qreqnm0_o    ( cpu_sys_chi_powerdown_qreqnm0 ),
    .sys_cpu_chi_powerdown_qacceptnm0_i ( sys_cpu_chi_powerdown_qacceptnm0 ),
    .sys_cpu_chi_powerdown_qactivem0_i  ( sys_cpu_chi_powerdown_qactivem0 ),
    .sys_cpu_chi_powerdown_qdenym0_i    ( sys_cpu_chi_powerdown_qdenym0 ),

    .cpu_sys_chi_rxlinkactiveackm0_o    ( cpu_sys_chi_rxlinkactiveackm0 ),
    .cpu_sys_chi_txlinkactivereqm0_o    ( cpu_sys_chi_txlinkactivereqm0 ),
    .sys_cpu_chi_rxlinkactivereqm0_i    ( sys_cpu_chi_rxlinkactivereqm0 ),
    .sys_cpu_chi_txlinkactiveackm0_i    ( sys_cpu_chi_txlinkactiveackm0 ),

    .cpu_sys_chi_rxrsp0_rptrm0_o         ( cpu_sys_chi_rxrsp0_rptrm0[RXRSP_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_rxrsp0lcrdvm0_o         ( cpu_sys_chi_rxrsp0lcrdvm0 ),
    .cpu_sys_chi_rxrsp0speclcrdvm0_o     ( cpu_sys_chi_rxrsp0speclcrdvm0 ),
    .sys_cpu_chi_rxrsp0_fifo_datam0_i    ( sys_cpu_chi_rxrsp0_fifo_datam0[RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxrsp0_wptrm0_i         ( sys_cpu_chi_rxrsp0_wptrm0[RXRSP_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_rxrsp0flitm0_i          ( sys_cpu_chi_rxrsp0flitm0[RXRSP_CPU_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxrsp0flitpendm0_i      ( sys_cpu_chi_rxrsp0flitpendm0 ),
    .sys_cpu_chi_rxrsp0flitvm0_i         ( sys_cpu_chi_rxrsp0flitvm0 ),
    .sys_cpu_chi_rxrsp0linkflitm0_i      ( sys_cpu_chi_rxrsp0linkflitm0 ),

    .cpu_sys_chi_rxrsp1_rptrm0_o         ( cpu_sys_chi_rxrsp1_rptrm0[RXRSP_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_rxrsp1lcrdvm0_o         ( cpu_sys_chi_rxrsp1lcrdvm0 ),
    .cpu_sys_chi_rxrsp1speclcrdvm0_o     ( cpu_sys_chi_rxrsp1speclcrdvm0 ),
    .sys_cpu_chi_rxrsp1_fifo_datam0_i    ( sys_cpu_chi_rxrsp1_fifo_datam0[RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxrsp1_wptrm0_i         ( sys_cpu_chi_rxrsp1_wptrm0[RXRSP_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_rxrsp1flitm0_i          ( sys_cpu_chi_rxrsp1flitm0[RXRSP_CPU_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxrsp1flitpendm0_i      ( sys_cpu_chi_rxrsp1flitpendm0 ),
    .sys_cpu_chi_rxrsp1flitvm0_i         ( sys_cpu_chi_rxrsp1flitvm0 ),
    .sys_cpu_chi_rxrsp1linkflitm0_i      ( sys_cpu_chi_rxrsp1linkflitm0 ),

    .cpu_sys_chi_rxdat0_rptrm0_o         ( cpu_sys_chi_rxdat0_rptrm0[RXDAT_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_rxdat0lcrdvm0_o         ( cpu_sys_chi_rxdat0lcrdvm0 ),
    .cpu_sys_chi_rxdat0speclcrdvm0_o     ( cpu_sys_chi_rxdat0speclcrdvm0 ),
    .sys_cpu_chi_rxdat0_fifo_datam0_i    ( sys_cpu_chi_rxdat0_fifo_datam0[RXDAT_FIFO_DEPTH*RXDAT_INT_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxdat0_wptrm0_i         ( sys_cpu_chi_rxdat0_wptrm0[RXDAT_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_rxdat0flitm0_i          ( sys_cpu_chi_rxdat0flitm0[RXDAT_CPU_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxdat0flitpendm0_i      ( sys_cpu_chi_rxdat0flitpendm0 ),
    .sys_cpu_chi_rxdat0flitvm0_i         ( sys_cpu_chi_rxdat0flitvm0 ),
    .sys_cpu_chi_rxdat0linkflitm0_i      ( sys_cpu_chi_rxdat0linkflitm0 ),

    .cpu_sys_chi_rxsnp0_rptrm0_o         ( cpu_sys_chi_rxsnp0_rptrm0[RXSNP_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_rxsnp0lcrdvm0_o         ( cpu_sys_chi_rxsnp0lcrdvm0 ),
    .cpu_sys_chi_rxsnp0speclcrdvm0_o     ( cpu_sys_chi_rxsnp0speclcrdvm0 ),
    .sys_cpu_chi_rxsnp0_fifo_datam0_i    ( sys_cpu_chi_rxsnp0_fifo_datam0[RXSNP_FIFO_DEPTH*RXSNP_INT_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxsnp0_wptrm0_i         ( sys_cpu_chi_rxsnp0_wptrm0[RXSNP_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_rxsnp0flitm0_i          ( sys_cpu_chi_rxsnp0flitm0[RXSNP_CPU_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxsnp0flitpendm0_i      ( sys_cpu_chi_rxsnp0flitpendm0 ),
    .sys_cpu_chi_rxsnp0flitvm0_i         ( sys_cpu_chi_rxsnp0flitvm0 ),
    .sys_cpu_chi_rxsnp0linkflitm0_i      ( sys_cpu_chi_rxsnp0linkflitm0 ),

    .cpu_sys_chi_txreq0_fifo_datam0_o    ( cpu_sys_chi_txreq0_fifo_datam0[TXREQ_FIFO_DEPTH*TXREQ_INT_FLIT_WIDTH-1:0] ),
    .cpu_sys_chi_txreq0_wptrm0_o         ( cpu_sys_chi_txreq0_wptrm0[TXREQ_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_txreq0flitm0_o          ( cpu_sys_chi_txreq0flitm0[TXREQ_CPU_FLIT_WIDTH-1:0] ),
    .cpu_sys_chi_txreq0flitpendm0_o      ( cpu_sys_chi_txreq0flitpendm0 ),
    .cpu_sys_chi_txreq0flitvm0_o         ( cpu_sys_chi_txreq0flitvm0 ),
    .cpu_sys_chi_txreq0linkflitm0_o      ( cpu_sys_chi_txreq0linkflitm0 ),
    .sys_cpu_chi_txreq0_rptrm0_i         ( sys_cpu_chi_txreq0_rptrm0[TXREQ_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_txreq0lcrdvm0_i         ( sys_cpu_chi_txreq0lcrdvm0 ),

    .cpu_sys_chi_txdat0_fifo_datam0_o    ( cpu_sys_chi_txdat0_fifo_datam0[TXDAT_FIFO_DEPTH*TXDAT_INT_FLIT_WIDTH-1:0] ),
    .cpu_sys_chi_txdat0_wptrm0_o         ( cpu_sys_chi_txdat0_wptrm0[TXDAT_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_txdat0flitm0_o          ( cpu_sys_chi_txdat0flitm0[TXDAT_CPU_FLIT_WIDTH-1:0] ),
    .cpu_sys_chi_txdat0flitpendm0_o      ( cpu_sys_chi_txdat0flitpendm0 ),
    .cpu_sys_chi_txdat0flitvm0_o         ( cpu_sys_chi_txdat0flitvm0 ),
    .cpu_sys_chi_txdat0linkflitm0_o      ( cpu_sys_chi_txdat0linkflitm0 ),
    .sys_cpu_chi_txdat0_rptrm0_i         ( sys_cpu_chi_txdat0_rptrm0[TXDAT_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_txdat0lcrdvm0_i         ( sys_cpu_chi_txdat0lcrdvm0 ),

    .cpu_sys_chi_txrsp0_fifo_datam0_o    ( cpu_sys_chi_txrsp0_fifo_datam0[TXRSP_FIFO_DEPTH*TXRSP_INT_FLIT_WIDTH-1:0] ),
    .cpu_sys_chi_txrsp0_wptrm0_o         ( cpu_sys_chi_txrsp0_wptrm0[TXRSP_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_txrsp0flitm0_o          ( cpu_sys_chi_txrsp0flitm0[TXRSP_CPU_FLIT_WIDTH-1:0] ),
    .cpu_sys_chi_txrsp0flitpendm0_o      ( cpu_sys_chi_txrsp0flitpendm0 ),
    .cpu_sys_chi_txrsp0flitvm0_o         ( cpu_sys_chi_txrsp0flitvm0 ),
    .cpu_sys_chi_txrsp0linkflitm0_o      ( cpu_sys_chi_txrsp0linkflitm0 ),
    .sys_cpu_chi_txrsp0_rptrm0_i         ( sys_cpu_chi_txrsp0_rptrm0[TXRSP_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_txrsp0lcrdvm0_i         ( sys_cpu_chi_txrsp0lcrdvm0 )


  ); 

  perseus_cb_sys #(
    .NUM_CHI               ( NUM_CHI ),
    .CMPXABLE              ( CMPXABLE ),
    .NUM_CMPXCORES         ( NUM_CMPXCORES ),
    .NUM_CMPXPES           ( NUM_CMPXPES ),
    .TXREQ_CB_FLIT_WIDTH   ( TXREQ_CB_FLIT_WIDTH ),
    .TXDAT_CB_FLIT_WIDTH   ( TXDAT_CB_FLIT_WIDTH ),
    .TXRSP_CB_FLIT_WIDTH   ( TXRSP_CB_FLIT_WIDTH ),
    .RXSNP_CB_FLIT_WIDTH   ( RXSNP_CB_FLIT_WIDTH ),
    .RXDAT_CB_FLIT_WIDTH   ( RXDAT_CB_FLIT_WIDTH ),
    .RXRSP_CB_FLIT_WIDTH   ( RXRSP_CB_FLIT_WIDTH ),
    .TXREQ_CPU_FLIT_WIDTH  ( TXREQ_CPU_FLIT_WIDTH ),
    .TXDAT_CPU_FLIT_WIDTH  ( TXDAT_CPU_FLIT_WIDTH ),
    .TXRSP_CPU_FLIT_WIDTH  ( TXRSP_CPU_FLIT_WIDTH ),
    .RXSNP_CPU_FLIT_WIDTH  ( RXSNP_CPU_FLIT_WIDTH ),
    .RXDAT_CPU_FLIT_WIDTH  ( RXDAT_CPU_FLIT_WIDTH ),
    .RXRSP_CPU_FLIT_WIDTH  ( RXRSP_CPU_FLIT_WIDTH ),
    .DOUBLE_PUMPED         ( DOUBLE_PUMPED ),
    .REPLICATED_RXRSP      ( REPLICATED_RXRSP ),
    .AXI_STREAM_PAYLD_W    ( AXI_STREAM_PAYLD_W   ),
    .AXI_STREAM_FIFO_DEPTH ( AXI_STREAM_FIFO_DEPTH),
    .ASYNC_BRIDGE          ( ASYNC_BRIDGE ),
    .CHI_ADDR_WIDTH        ( CHI_ADDR_WIDTH ),
    .TXREQ_FIFO_DEPTH      ( TXREQ_FIFO_DEPTH ),
    .TXRSP_FIFO_DEPTH      ( TXRSP_FIFO_DEPTH ),
    .TXDAT_FIFO_DEPTH      ( TXDAT_FIFO_DEPTH ),
    .RXSNP_FIFO_DEPTH      ( RXSNP_FIFO_DEPTH ),
    .RXRSP_FIFO_DEPTH      ( RXRSP_FIFO_DEPTH ),
    .RXDAT_FIFO_DEPTH      ( RXDAT_FIFO_DEPTH ),
    .RXSNP_SKID_DEPTH      ( RXSNP_CB_SKID_DEPTH ),
    .RXRSP_SKID_DEPTH      ( RXRSP_CB_SKID_DEPTH ),
    .RXDAT_SKID_DEPTH      ( RXDAT_CB_SKID_DEPTH ),
    .ATB_FIFO_DEPTH        ( ATB_FIFO_DEPTH ),
    .PA_W                  ( PA_W ),
    .CPU_DATA_W            ( CPU_DATA_W ),
    .ADVSIMD_RET_EN        ( ADVSIMD_RET_EN ),
    .SPCNT_EN              ( SPCNT_EN ),
    .SPCNT_WIDTH           ( SPCNT_WIDTH ),
    .CPU_SYNC_LEVELS       ( CPU_SYNC_LEVELS ),
    .SYS_SYNC_LEVELS       ( SYS_SYNC_LEVELS )
  ) u_sys (
    .sclk                   ( sclk                   ) , 
    .atclk                  ( atclk                  ) , 
    .periphclk              ( periphclk              ) , 
    .sys_cpu_clk            ( sys_cpu_clk            ) , 
    .sys_cpu_sharedclk      ( sys_cpu_sharedclk      ) , 
    .sys_cpu_sharedvpuclk   ( sys_cpu_sharedvpuclk   ) , 
    .atreset_n              ( atreset_n              ) , 

    .complexporeset_n       ( complexporeset_n[NUM_CMPXCORES-1:0]       ) , 
    .complexreset_n         ( complexreset_n  [NUM_CMPXCORES-1:0]       ) , 
    .sreset_n               ( sreset_n               ) , 
    .sys_cpu_ncomplexporeset( sys_cpu_ncomplexporeset[NUM_CMPXCORES-1:0] ) , 
    .sys_cpu_ncomplexreset  ( sys_cpu_ncomplexreset  [NUM_CMPXCORES-1:0] ) , 
    .sys_cpu_nsharedporeset ( sys_cpu_nsharedporeset                     ), 
    .sys_cpu_nsharedreset   ( sys_cpu_nsharedreset                       ), 

    .sys_cpu_nvpureset      ( sys_cpu_nvpureset          ), 

    .mbistreset_n           ( mbistreset_n               ) , 
    .sys_mbistreq           ( sys_mbistreq               ) , 
    .sys_cpu_mbistreq       ( sys_cpu_mbistreq           ) , 
    .sys_cpu_nmbistreset    ( sys_cpu_mbistreset         ) , 

    .sys_complexclkqreqn_i      (sys_complexclkqreqn_i),
    .cb_complexclkqacceptn_o    (cb_complexclkqacceptn_o),
    .cb_complexclkqdeny_o       (cb_complexclkqdeny_o),
    .cb_complexclkqactive_o     (cb_complexclkqactive_o),

    .sys_core0clkqreqn_i        (sys_core0clkqreqn_i),
    .cb_core0clkqacceptn_o      (cb_core0clkqacceptn_o),
    .cb_core0clkqdeny_o         (cb_core0clkqdeny_o),
    .cb_core0clkqactive_o       (cb_core0clkqactive_o),

    .sys_core1clkqreqn_i        (sys_core1clkqreqn_i),
    .cb_core1clkqacceptn_o      (cb_core1clkqacceptn_o),
    .cb_core1clkqdeny_o         (cb_core1clkqdeny_o),
    .cb_core1clkqactive_o       (cb_core1clkqactive_o),

    .sys_dftcgen                ( sys_dftcgen                ) , 
    .sys_dftcoreclkdisable      ( sys_dftcomplexclkdisable   ) , 
    .sys_dftmcphold             ( sys_dftmcphold             ) , 
    .sys_dftramhold             ( sys_dftramhold             ) , 
    .sys_dftrstdisable          ( sys_dftrstdisable[1:0]     ) , 
    .sys_dftholddisable         ( sys_dftholddisable         ) , 
    .sys_dftstretchclkbypass    ( sys_dftstretchclkbypass    ) , 
    .sys_cpu_dftmcphold         ( sys_cpu_dftmcphold         ) , 
    .sys_cpu_dftramhold         ( sys_cpu_dftramhold         ) , 
    .sys_cpu_dftrstdisable      ( sys_cpu_dftrstdisable[1:0] ) , 
    .sys_cpu_dftcgen            ( sys_cpu_dftcgen            ) , 
    .sys_cpu_dftcoreclkdisable  ( sys_cpu_dftcoreclkdisable  ) , 
    .sys_cpu_dftholddisable     ( sys_cpu_dftholddisable     ) , 
    .sys_cpu_dftstretchclkbypass( sys_cpu_dftstretchclkbypass) , 

    .cpu_sys_elastopclock ( cpu_sys_elastopclock               ) , 
    .cb_elastopclock      ( cb_elastopclock_o                  ) , 

    .sys_cpu_vpu_qreq        ( sys_cpu_vpu_qreq        ) , 
    .cpu_sys_vpu_qaccept     ( cpu_sys_vpu_qaccept     ) , 
    .cpu_sys_vpu_qdeny       ( cpu_sys_vpu_qdeny       ) , 
    .cpu_sys_vpu_qactive_req ( cpu_sys_vpu_qactive_req ) , 
    .sys_cpu_vpu_qactive_ack ( sys_cpu_vpu_qactive_ack ) , 

    .sys_core0preq_i   ( sys_core0preq_i         ) , 
    .sys_core0pstate_i ( sys_core0pstate_i[5:0]  ) , 
    .cb_core0paccept_o ( cb_core0paccept_o       ) , 
    .cb_core0pactive_o ( cb_core0pactive_o[17:0] ) , 
    .cb_core0pdeny_o   ( cb_core0pdeny_o         ) , 

    .sys_core1preq_i   ( sys_core1preq_i         ) , 
    .sys_core1pstate_i ( sys_core1pstate_i[5:0]  ) , 
    .cb_core1paccept_o ( cb_core1paccept_o       ) , 
    .cb_core1pactive_o ( cb_core1pactive_o[17:0] ) , 
    .cb_core1pdeny_o   ( cb_core1pdeny_o         ) , 

    .cpu_sys_idle_wfereq          ( cpu_sys_idle_wfereq         [NUM_CMPXPES-1:0]   ),
    .cpu_sys_idle_wfireqn         ( cpu_sys_idle_wfireqn        [NUM_CMPXPES-1:0]   ),
    .cpu_sys_idle_paccept         ( cpu_sys_idle_paccept        [NUM_CMPXCORES-1:0] ),
    .cpu_sys_idle_pactive_run     ( cpu_sys_idle_pactive_run    [NUM_CMPXCORES-1:0] ),
    .cpu_sys_idle_pactive_warmrst ( cpu_sys_idle_pactive_warmrst[NUM_CMPXCORES-1:0] ),
    .cpu_sys_idle_pdeny           ( cpu_sys_idle_pdeny          [NUM_CMPXCORES-1:0] ),
    .sys_cpu_idle_preq            ( sys_cpu_idle_preq           [NUM_CMPXCORES-1:0] ),
    .cpu_sys_idle_dbgnopwrdwn     ( cpu_sys_idle_dbgnopwrdwn    [NUM_CMPXCORES-1:0] ),
    .sys_cpu_idle_pstate          ( sys_cpu_idle_pstate         [NUM_CMPXCORES-1:0] ),
    .cpu_sys_wfx_qstate_run       ( cpu_sys_wfx_qstate_run      [NUM_CMPXCORES-1:0] ),
    .cpu_sys_wfx_qstate_run_ns    ( cpu_sys_wfx_qstate_run_ns   [NUM_CMPXCORES-1:0] ),

    .sys_cpu_idle_reset_req        ( sys_cpu_idle_reset_req[NUM_CMPXCORES-1:0]      ) , 
    .cpu_sys_idle_reset_ack        ( cpu_sys_idle_reset_ack[NUM_CMPXCORES-1:0]      ) , 

    .cpu_sys_reset_sync_done      ( cpu_sys_reset_sync_done[NUM_CMPXCORES-1:0]      ) , 
    .cpu_sys_sharedreset_sync_done( cpu_sys_sharedreset_sync_done                   ) , 
    .cpu_sys_vpureset_sync_done   ( cpu_sys_vpureset_sync_done                      ) , 
    .cpu_sys_timer_reset_reqn     ( cpu_sys_timer_reset_reqn[NUM_CMPXPES-1:0]       ) , 
    .sys_cpu_archcgen             ( sys_cpu_archcgen[NUM_CMPXCORES-1:0]             ) , 
    .sys_cpu_sharedarchcgen       ( sys_cpu_sharedarchcgen                          ),  
    .sys_cpu_discacheinvld        ( sys_cpu_discacheinvld                           ) , 
    .sys_cpu_timer_reset_ackn     ( sys_cpu_timer_reset_ackn[NUM_CMPXPES-1:0]       ) , 
    .sys_cpu_warmreset_wfxwake    ( sys_cpu_warmreset_wfxwake[NUM_CMPXCORES-1:0]    ) , 

    .sys_atclkqreqn   ( sys_atclkqreqn_i   ) , 
    .cb_atclkqacceptn ( cb_atclkqacceptn_o ) , 
    .cb_atclkqactive  ( cb_atclkqactive_o  ) , 
    .cb_atclkqdeny    ( cb_atclkqdeny_o    ) , 
    .cpu_sys_atb_clk_qactive        ( cpu_sys_atb_clk_qactive        ) , 
    .cpu_sys_atb_powerdown_qreqn    ( cpu_sys_atb_powerdown_qreqn    ) , 
    .sys_cpu_atb_powerdown_qacceptn ( sys_cpu_atb_powerdown_qacceptn ) , 
    .sys_cpu_atb_powerdown_qdeny    ( sys_cpu_atb_powerdown_qdeny    ) , 
    .sys_cpu_atb_powerdown_qactive  ( sys_cpu_atb_powerdown_qactive  ) , 

    .sys_sclkqreqn   ( sys_sclkqreqn_i   ) , 
    .cb_sclkqacceptn ( cb_sclkqacceptn_o ) , 
    .cb_sclkqactive  ( cb_sclkqactive_o  ) , 
    .cb_sclkqdeny    ( cb_sclkqdeny_o    ) , 

    .cpu_sys_timestamp_powerdown_qreqn    ( cpu_sys_timestamp_powerdown_qreqn         ) , 
    .sys_cpu_timestamp_powerdown_qacceptn ( sys_cpu_timestamp_powerdown_qacceptn      ) , 
    .cpu_sys_event_powerdown_qreqn        ( cpu_sys_event_powerdown_qreqn             ) , 
    .sys_cpu_event_powerdown_qacceptn     ( sys_cpu_event_powerdown_qacceptn          ) , 

    .sys_eventi               ( sys_eventi                                ) , 
    .cb_evento                ( cb_evento                                 ) , 
    .cpu_sys_eventstrmdisable ( cpu_sys_eventstrmdisable[NUM_CMPXPES-1:0] ) , 
    .sys_cpu_eventi_req       ( sys_cpu_eventi_req[NUM_CMPXPES-1:0]       ) , 
    .cpu_sys_eventi_ack       ( cpu_sys_eventi_ack[NUM_CMPXPES-1:0]       ) , 
    .cpu_sys_evento_req       ( cpu_sys_evento_req                        ) , 
    .sys_cpu_evento_ack       ( sys_cpu_evento_ack                        ) , 
    .cb_coreinstrret          ( cb_coreinstrret_o[NUM_CMPXPES-1:0]        ) , 
    .cb_coreinstrrun          ( cb_coreinstrrun_o[NUM_CMPXPES-1:0]        ) , 
    .cpu_sys_coreinstrret_req ( cpu_sys_coreinstrret_req[NUM_CMPXPES-1:0] ) , 
    .sys_cpu_coreinstrret_ack ( sys_cpu_coreinstrret_ack[NUM_CMPXPES-1:0] ) , 

    .cpu_sys_coreerrirq_i      ( cpu_sys_coreerrirq     [NUM_CMPXCORES-1:0]) ,
    .cpu_sys_corefaultirq_i    ( cpu_sys_corefaultirq   [NUM_CMPXCORES-1:0]) ,
    .cpu_sys_complexerrirq_i   ( cpu_sys_complexerrirq                     ) ,
    .cpu_sys_complexfaultirq_i ( cpu_sys_complexfaultirq                   ) ,

    .cb_ncoreerrirq_o          ( cb_ncoreerrirq_o     [NUM_CMPXCORES-1:0]  ) ,
    .cb_ncorefaultirq_o        ( cb_ncorefaultirq_o   [NUM_CMPXCORES-1:0]  ) ,
    .cb_ncomplexerrirq_o       ( cb_ncomplexerrirq_o                       ) ,
    .cb_ncomplexfaultirq_o     ( cb_ncomplexfaultirq_o                     ) ,

    .cb_afready                     ( cb_afready_o            ) , 
    .cb_atbytes                     ( cb_atbytes_o[1:0]       ) , 
    .cb_atdata                      ( cb_atdata_o [31:0]      ) , 
    .cb_atid                        ( cb_atid_o   [6:0]       ) , 
    .cb_atvalid                     ( cb_atvalid_o            ) , 
    .cb_atwakeup                    ( cb_atwakeup_o           ) , 
    .sys_afvalid                    ( sys_afvalid_i           ) , 
    .sys_atready                    ( sys_atready_i           ) , 
    .sys_syncreq                    ( sys_syncreq_i           ) , 
    .sys_cpu_atb_syncreq_req        ( sys_cpu_atb_syncreq_req ) , 
    .cpu_sys_atb_syncreq_ack        ( cpu_sys_atb_syncreq_ack ) , 
    .sys_cpu_atb_flushreq           ( sys_cpu_atb_flushreq    ) , 
    .cpu_sys_atb_flushack           ( cpu_sys_atb_flushack    ) , 
    .cpu_sys_atb_flushen            ( cpu_sys_atb_flushen     ) , 
    .cpu_sys_atb_fifo_ptr_reset_req ( cpu_sys_atb_fifo_ptr_reset_req ) , 
    .sys_cpu_atb_fifo_ptr_reset_ack ( sys_cpu_atb_fifo_ptr_reset_ack ) , 
    .cpu_sys_atb_fifo_data          ( cpu_sys_atb_fifo_data[ATB_FIFO_DEPTH*ATB_DATA_W-1:0] ) , 
    .cpu_sys_atb_wptr               ( cpu_sys_atb_wptr[ATB_FIFO_DEPTH-1:0]    ) , 
    .sys_cpu_atb_rptr               ( sys_cpu_atb_rptr[ATB_FIFO_DEPTH-1:0]) , 

    .sys_cpu_spcnt_req         ( sys_cpu_spcnt_req                   ) , 
    .cpu_sys_spcnt_ack         ( cpu_sys_spcnt_ack                   ) , 
    .sys_cpu_spcnt_payload     ( sys_cpu_spcnt_payload[SPCNT_WIDTH:0]) , 

    .sys_cpu_timestamp_payload ( sys_cpu_timestamp_payload[63:0]     ) , 
    .sys_cpu_timestamp_req     ( sys_cpu_timestamp_req               ) , 
    .cpu_sys_timestamp_ack     ( cpu_sys_timestamp_ack               ) , 

    .sys_cntvalue_i            ( sys_cntvalue_i    ) , 
    .sys_cntvalue_en_i         ( sys_cntvalue_en_i ) , 

    .cb_cstvalid_o  (cb_cstvalid_o                          ), 
    .cb_cstlast_o   (cb_cstlast_o                           ), 
    .cb_cstdata_o   (cb_cstdata_o  [TDATA_W-1:0]            ), 
    .cb_cstid_o     (cb_cstid_o    [PKTID_W+XPT_PEID_W-1:0] ), 
    .cb_cstuser_o   (cb_cstuser_o  [TUSER_W-1:0]            ), 
    .sys_cstready_i (sys_cstready_i                         ), 

    .sys_sctvalid_i (sys_sctvalid_i                         ), 
    .sys_sctlast_i  (sys_sctlast_i                          ), 
    .sys_sctdata_i  (sys_sctdata_i [TDATA_W-1:0]            ), 
    .sys_sctid_i    (sys_sctid_i   [PKTID_W+XPT_PEID_W-1:0] ), 
    .sys_sctuser_i  (sys_sctuser_i [TUSER_W-1:0]            ), 
    .cb_sctready_o  (cb_sctready_o                          ), 

    .cpu_sys_axistream_cs_wptr      ( cpu_sys_axistream_cs_wptr[AXI_STREAM_FIFO_DEPTH-1:0] ),
    .cpu_sys_axistream_cs_fifo_data ( cpu_sys_axistream_cs_fifo_data[AXI_STREAM_PAYLD_W*AXI_STREAM_FIFO_DEPTH-1:0] ),
    .sys_cpu_axistream_cs_rptr      ( sys_cpu_axistream_cs_rptr[AXI_STREAM_FIFO_DEPTH-1:0] ),

    .sys_cpu_axistream_sc_wptr      ( sys_cpu_axistream_sc_wptr[AXI_STREAM_FIFO_DEPTH-1:0] ),
    .sys_cpu_axistream_sc_fifo_data ( sys_cpu_axistream_sc_fifo_data[AXI_STREAM_PAYLD_W*AXI_STREAM_FIFO_DEPTH-1:0] ),
    .cpu_sys_axistream_sc_rptr      ( cpu_sys_axistream_sc_rptr[AXI_STREAM_FIFO_DEPTH-1:0] ),

    .cpu_sys_axistream_clk_qactive  ( cpu_sys_axistream_clk_qactive ),
    .sys_cpu_axistream_clk_qactive  ( sys_cpu_axistream_clk_qactive ),

    .sys_cpu_axistream_fifo_ptr_reset_req ( sys_cpu_axistream_fifo_ptr_reset_req ),
    .cpu_sys_axistream_fifo_ptr_reset_ack ( cpu_sys_axistream_fifo_ptr_reset_ack ),
    .cpu_sys_axistream_fifo_ptr_reset_req ( cpu_sys_axistream_fifo_ptr_reset_req ),
    .sys_cpu_axistream_fifo_ptr_reset_ack ( sys_cpu_axistream_fifo_ptr_reset_ack ),

    .cpu_sys_axistream_powerdown_qreqn    ( cpu_sys_axistream_powerdown_qreqn    ),
    .sys_cpu_axistream_powerdown_qacceptn ( sys_cpu_axistream_powerdown_qacceptn ),
    .sys_cpu_axistream_powerdown_qdeny    ( sys_cpu_axistream_powerdown_qdeny    ),
    .sys_cpu_axistream_powerdown_qactive  ( sys_cpu_axistream_powerdown_qactive  ),

    .sys_sctwakeup_i ( sys_sctwakeup_i ),
    .cb_cstwakeup_o  ( cb_cstwakeup_o  ),

    .sys_chi_nodeid_i         ( sys_chi_nodeid_i[10:0]  ),
    .sys_cpu_chi_clk_qactive_o( sys_cpu_chi_clk_qactive ),
    .cpu_sys_chi_clk_qactive_i( cpu_sys_chi_clk_qactive ),

    .sys_syscoackm0_i         ( sys_syscoackm0_i ),
    .cb_syscoreqm0_o          ( cb_syscoreqm0_o ),

    .cb_txsactivem0_o         ( cb_txsactivem0_o ),
    .sys_rxsactivem0_i        ( sys_rxsactivem0_i ),

    .sys_txlinkactiveackm0_i  ( sys_txlinkactiveackm0_i ),
    .cb_txlinkactivereqm0_o   ( cb_txlinkactivereqm0_o  ),
    .sys_rxlinkactivereqm0_i  ( sys_rxlinkactivereqm0_i ),
    .cb_rxlinkactiveackm0_o   ( cb_rxlinkactiveackm0_o  ),

    .cb_txreq0flitpendm0_o ( cb_txreq0flitpendm0_o                      ),
    .cb_txreq0flitvm0_o    ( cb_txreq0flitvm0_o                         ),
    .cb_txreq0flitm0_o     ( cb_txreq0flitm0_o[TXREQ_CB_FLIT_WIDTH-1:0] ),
    .cb_txreq0linkflitm0_o ( cb_txreq0linkflitm0_o                      ),
    .sys_txreq0lcrdvm0_i   ( sys_txreq0lcrdvm0_i                        ),

    .cb_txreq1flitpendm0_o ( cb_txreq1flitpendm0_o                      ),
    .cb_txreq1flitvm0_o    ( cb_txreq1flitvm0_o                         ),
    .cb_txreq1flitm0_o     ( cb_txreq1flitm0_o[TXREQ_CB_FLIT_WIDTH-1:0] ),
    .cb_txreq1linkflitm0_o ( cb_txreq1linkflitm0_o                      ),
    .sys_txreq1lcrdvm0_i   ( sys_txreq1lcrdvm0_i                        ),

    .cb_txrsp0flitpendm0_o ( cb_txrsp0flitpendm0_o),
    .cb_txrsp0flitvm0_o    ( cb_txrsp0flitvm0_o),
    .cb_txrsp0flitm0_o     ( cb_txrsp0flitm0_o[TXRSP_CB_FLIT_WIDTH-1:0]),
    .cb_txrsp0linkflitm0_o ( cb_txrsp0linkflitm0_o),
    .sys_txrsp0lcrdvm0_i   ( sys_txrsp0lcrdvm0_i),

    .sys_rxrsp0flitpendm0_i    ( sys_rxrsp0flitpendm0_i                      ),
    .sys_rxrsp0flitvm0_i       ( sys_rxrsp0flitvm0_i                         ),
    .sys_rxrsp0flitm0_i        ( sys_rxrsp0flitm0_i[RXRSP_CB_FLIT_WIDTH-1:0] ),
    .sys_rxrsp0linkflitm0_i    ( sys_rxrsp0linkflitm0_i                      ),
    .cb_rxrsp0lcrdvm0_o        ( cb_rxrsp0lcrdvm0_o                          ),
    .cb_rxrsp0speclcrdvm0_o    ( cb_rxrsp0speclcrdvm0_o                      ),

    .sys_rxrsp1flitpendm0_i    ( sys_rxrsp1flitpendm0_i                      ),
    .sys_rxrsp1flitvm0_i       ( sys_rxrsp1flitvm0_i                         ),
    .sys_rxrsp1flitm0_i        ( sys_rxrsp1flitm0_i[RXRSP_CB_FLIT_WIDTH-1:0] ),
    .sys_rxrsp1linkflitm0_i    ( sys_rxrsp1linkflitm0_i                      ),
    .cb_rxrsp1lcrdvm0_o        ( cb_rxrsp1lcrdvm0_o                          ),
    .cb_rxrsp1speclcrdvm0_o    ( cb_rxrsp1speclcrdvm0_o                      ),

    .sys_rxrsp2flitpendm0_i    ( sys_rxrsp2flitpendm0_i                      ),
    .sys_rxrsp2flitvm0_i       ( sys_rxrsp2flitvm0_i                         ),
    .sys_rxrsp2flitm0_i        ( sys_rxrsp2flitm0_i[RXRSP_CB_FLIT_WIDTH-1:0] ),
    .sys_rxrsp2linkflitm0_i    ( sys_rxrsp2linkflitm0_i                      ),
    .cb_rxrsp2lcrdvm0_o        ( cb_rxrsp2lcrdvm0_o                          ),
    .cb_rxrsp2speclcrdvm0_o    ( cb_rxrsp2speclcrdvm0_o                      ),

    .sys_rxrsp3flitpendm0_i    ( sys_rxrsp3flitpendm0_i                      ),
    .sys_rxrsp3flitvm0_i       ( sys_rxrsp3flitvm0_i                         ),
    .sys_rxrsp3flitm0_i        ( sys_rxrsp3flitm0_i[RXRSP_CB_FLIT_WIDTH-1:0] ),
    .sys_rxrsp3linkflitm0_i    ( sys_rxrsp3linkflitm0_i                      ),
    .cb_rxrsp3lcrdvm0_o        ( cb_rxrsp3lcrdvm0_o                          ),
    .cb_rxrsp3speclcrdvm0_o    ( cb_rxrsp3speclcrdvm0_o                      ),

    .cb_rxsnp0lcrdvm0_o      ( cb_rxsnp0lcrdvm0_o),
    .cb_rxsnp0speclcrdvm0_o  ( cb_rxsnp0speclcrdvm0_o),
    .sys_rxsnp0flitm0_i      ( sys_rxsnp0flitm0_i[RXSNP_CB_FLIT_WIDTH-1:0] ),
    .sys_rxsnp0flitpendm0_i  ( sys_rxsnp0flitpendm0_i),
    .sys_rxsnp0flitvm0_i     ( sys_rxsnp0flitvm0_i),
    .sys_rxsnp0linkflitm0_i  ( sys_rxsnp0linkflitm0_i),

    .cb_txdat0flitpendm0_o  ( cb_txdat0flitpendm0_o   ),
    .cb_txdat0flitvm0_o     ( cb_txdat0flitvm0_o      ),
    .cb_txdat0flitm0_o      ( cb_txdat0flitm0_o[TXDAT_CB_FLIT_WIDTH-1:0] ),
    .cb_txdat0linkflitm0_o  ( cb_txdat0linkflitm0_o   ),
    .sys_txdat0lcrdvm0_i    ( sys_txdat0lcrdvm0_i     ),

    .cb_txdat1flitpendm0_o  ( cb_txdat1flitpendm0_o   ),
    .cb_txdat1flitvm0_o     ( cb_txdat1flitvm0_o      ),
    .cb_txdat1flitm0_o      ( cb_txdat1flitm0_o[TXDAT_CB_FLIT_WIDTH-1:0] ),
    .cb_txdat1linkflitm0_o  ( cb_txdat1linkflitm0_o   ),
    .sys_txdat1lcrdvm0_i    ( sys_txdat1lcrdvm0_i     ),

    .sys_rxdat0flitpendm0_i ( sys_rxdat0flitpendm0_i                      ),
    .sys_rxdat0flitvm0_i    ( sys_rxdat0flitvm0_i                         ),
    .sys_rxdat0flitm0_i     ( sys_rxdat0flitm0_i[RXDAT_CB_FLIT_WIDTH-1:0] ),
    .sys_rxdat0linkflitm0_i ( sys_rxdat0linkflitm0_i                      ),
    .cb_rxdat0lcrdvm0_o     ( cb_rxdat0lcrdvm0_o                          ),
    .cb_rxdat0speclcrdvm0_o ( cb_rxdat0speclcrdvm0_o                      ),

    .sys_rxdat1flitpendm0_i ( sys_rxdat1flitpendm0_i                      ),
    .sys_rxdat1flitvm0_i    ( sys_rxdat1flitvm0_i                         ),
    .sys_rxdat1flitm0_i     ( sys_rxdat1flitm0_i[RXDAT_CB_FLIT_WIDTH-1:0] ),
    .sys_rxdat1linkflitm0_i ( sys_rxdat1linkflitm0_i                      ),
    .cb_rxdat1lcrdvm0_o     ( cb_rxdat1lcrdvm0_o                          ),
    .cb_rxdat1speclcrdvm0_o ( cb_rxdat1speclcrdvm0_o                      ),

    .cpu_sys_syscoreqm0_i     ( cpu_sys_syscoreqm0 ),
    .sys_cpu_syscoackm0_o     ( sys_cpu_syscoackm0 ),
    .cpu_sys_chi_txsactivem0_i( cpu_sys_chi_txsactivem0 ),

    .cpu_sys_chi_rxlinkactiveackm0_i    ( cpu_sys_chi_rxlinkactiveackm0 ),
    .cpu_sys_chi_txlinkactivereqm0_i    ( cpu_sys_chi_txlinkactivereqm0 ),
    .sys_cpu_chi_rxlinkactivereqm0_o    ( sys_cpu_chi_rxlinkactivereqm0 ),
    .sys_cpu_chi_txlinkactiveackm0_o    ( sys_cpu_chi_txlinkactiveackm0 ),

    .cpu_sys_chi_fifo_ptr_reset_ackm0_i ( cpu_sys_chi_fifo_ptr_reset_ackm0 ),
    .cpu_sys_chi_fifo_ptr_reset_reqm0_i ( cpu_sys_chi_fifo_ptr_reset_reqm0 ),

    .sys_cpu_chi_fifo_ptr_reset_ackm0_o ( sys_cpu_chi_fifo_ptr_reset_ackm0 ),
    .sys_cpu_chi_fifo_ptr_reset_reqm0_o ( sys_cpu_chi_fifo_ptr_reset_reqm0 ),

    .cpu_sys_chi_powerdown_qreqnm0_i    ( cpu_sys_chi_powerdown_qreqnm0 ),
    .sys_cpu_chi_powerdown_qacceptnm0_o ( sys_cpu_chi_powerdown_qacceptnm0 ),
    .sys_cpu_chi_powerdown_qactivem0_o  ( sys_cpu_chi_powerdown_qactivem0 ),
    .sys_cpu_chi_powerdown_qdenym0_o    ( sys_cpu_chi_powerdown_qdenym0 ),

    .cpu_sys_chi_txreq0_fifo_datam0_i  ( cpu_sys_chi_txreq0_fifo_datam0[TXREQ_FIFO_DEPTH*TXREQ_INT_FLIT_WIDTH-1:0] ),
    .cpu_sys_chi_txreq0_wptrm0_i       ( cpu_sys_chi_txreq0_wptrm0[TXREQ_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_txreq0flitm0_i        ( cpu_sys_chi_txreq0flitm0[TXREQ_CPU_FLIT_WIDTH-1:0] ),
    .cpu_sys_chi_txreq0flitpendm0_i    ( cpu_sys_chi_txreq0flitpendm0 ),
    .cpu_sys_chi_txreq0flitvm0_i       ( cpu_sys_chi_txreq0flitvm0 ),
    .cpu_sys_chi_txreq0linkflitm0_i    ( cpu_sys_chi_txreq0linkflitm0 ),
    .sys_cpu_chi_txreq0_rptrm0_o       ( sys_cpu_chi_txreq0_rptrm0[TXREQ_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_txreq0lcrdvm0_o       ( sys_cpu_chi_txreq0lcrdvm0 ),

    .cpu_sys_chi_rxrsp0_rptrm0_i       ( cpu_sys_chi_rxrsp0_rptrm0[RXRSP_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_rxrsp0lcrdvm0_i       ( cpu_sys_chi_rxrsp0lcrdvm0 ),
    .cpu_sys_chi_rxrsp0speclcrdvm0_i   ( cpu_sys_chi_rxrsp0speclcrdvm0 ),
    .sys_cpu_chi_rxrsp0_fifo_datam0_o  ( sys_cpu_chi_rxrsp0_fifo_datam0[RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxrsp0_wptrm0_o       ( sys_cpu_chi_rxrsp0_wptrm0[RXRSP_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_rxrsp0flitm0_o        ( sys_cpu_chi_rxrsp0flitm0[RXRSP_CPU_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxrsp0flitpendm0_o    ( sys_cpu_chi_rxrsp0flitpendm0 ),
    .sys_cpu_chi_rxrsp0flitvm0_o       ( sys_cpu_chi_rxrsp0flitvm0 ),
    .sys_cpu_chi_rxrsp0linkflitm0_o    ( sys_cpu_chi_rxrsp0linkflitm0 ),

    .cpu_sys_chi_rxrsp1_rptrm0_i       ( cpu_sys_chi_rxrsp1_rptrm0[RXRSP_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_rxrsp1lcrdvm0_i       ( cpu_sys_chi_rxrsp1lcrdvm0 ),
    .cpu_sys_chi_rxrsp1speclcrdvm0_i   ( cpu_sys_chi_rxrsp1speclcrdvm0 ),
    .sys_cpu_chi_rxrsp1_fifo_datam0_o  ( sys_cpu_chi_rxrsp1_fifo_datam0[RXRSP_FIFO_DEPTH*RXRSP_INT_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxrsp1_wptrm0_o       ( sys_cpu_chi_rxrsp1_wptrm0[RXRSP_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_rxrsp1flitm0_o        ( sys_cpu_chi_rxrsp1flitm0[RXRSP_CPU_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxrsp1flitpendm0_o    ( sys_cpu_chi_rxrsp1flitpendm0 ),
    .sys_cpu_chi_rxrsp1flitvm0_o       ( sys_cpu_chi_rxrsp1flitvm0 ),
    .sys_cpu_chi_rxrsp1linkflitm0_o    ( sys_cpu_chi_rxrsp1linkflitm0 ),

    .cpu_sys_chi_txrsp0_fifo_datam0_i  ( cpu_sys_chi_txrsp0_fifo_datam0[TXRSP_FIFO_DEPTH*TXRSP_INT_FLIT_WIDTH-1:0] ),
    .cpu_sys_chi_txrsp0_wptrm0_i       ( cpu_sys_chi_txrsp0_wptrm0[TXRSP_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_txrsp0flitm0_i        ( cpu_sys_chi_txrsp0flitm0[TXRSP_CPU_FLIT_WIDTH-1:0] ),
    .cpu_sys_chi_txrsp0flitpendm0_i    ( cpu_sys_chi_txrsp0flitpendm0 ),
    .cpu_sys_chi_txrsp0flitvm0_i       ( cpu_sys_chi_txrsp0flitvm0 ),
    .cpu_sys_chi_txrsp0linkflitm0_i    ( cpu_sys_chi_txrsp0linkflitm0 ),
    .sys_cpu_chi_txrsp0_rptrm0_o       ( sys_cpu_chi_txrsp0_rptrm0[TXRSP_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_txrsp0lcrdvm0_o       ( sys_cpu_chi_txrsp0lcrdvm0 ),

    .cpu_sys_chi_rxsnp0_rptrm0_i       ( cpu_sys_chi_rxsnp0_rptrm0[RXSNP_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_rxsnp0lcrdvm0_i       ( cpu_sys_chi_rxsnp0lcrdvm0 ),
    .cpu_sys_chi_rxsnp0speclcrdvm0_i   ( cpu_sys_chi_rxsnp0speclcrdvm0 ),
    .sys_cpu_chi_rxsnp0_fifo_datam0_o  ( sys_cpu_chi_rxsnp0_fifo_datam0[RXSNP_FIFO_DEPTH*RXSNP_INT_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxsnp0_wptrm0_o       ( sys_cpu_chi_rxsnp0_wptrm0[RXSNP_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_rxsnp0flitm0_o        ( sys_cpu_chi_rxsnp0flitm0[RXSNP_CPU_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxsnp0flitpendm0_o    ( sys_cpu_chi_rxsnp0flitpendm0 ),
    .sys_cpu_chi_rxsnp0flitvm0_o       ( sys_cpu_chi_rxsnp0flitvm0 ),
    .sys_cpu_chi_rxsnp0linkflitm0_o    ( sys_cpu_chi_rxsnp0linkflitm0 ),

    .cpu_sys_chi_txdat0_fifo_datam0_i  ( cpu_sys_chi_txdat0_fifo_datam0[TXDAT_FIFO_DEPTH*TXDAT_INT_FLIT_WIDTH-1:0] ),
    .cpu_sys_chi_txdat0_wptrm0_i       ( cpu_sys_chi_txdat0_wptrm0[TXDAT_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_txdat0flitm0_i        ( cpu_sys_chi_txdat0flitm0[TXDAT_CPU_FLIT_WIDTH-1:0] ),
    .cpu_sys_chi_txdat0flitpendm0_i    ( cpu_sys_chi_txdat0flitpendm0 ),
    .cpu_sys_chi_txdat0flitvm0_i       ( cpu_sys_chi_txdat0flitvm0 ),
    .cpu_sys_chi_txdat0linkflitm0_i    ( cpu_sys_chi_txdat0linkflitm0 ),
    .sys_cpu_chi_txdat0_rptrm0_o       ( sys_cpu_chi_txdat0_rptrm0[TXDAT_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_txdat0lcrdvm0_o       ( sys_cpu_chi_txdat0lcrdvm0 ),

    .cpu_sys_chi_rxdat0_rptrm0_i       ( cpu_sys_chi_rxdat0_rptrm0[RXDAT_FIFO_DEPTH-1:0] ),
    .cpu_sys_chi_rxdat0lcrdvm0_i       ( cpu_sys_chi_rxdat0lcrdvm0 ),
    .cpu_sys_chi_rxdat0speclcrdvm0_i   ( cpu_sys_chi_rxdat0speclcrdvm0 ),
    .sys_cpu_chi_rxdat0_fifo_datam0_o  ( sys_cpu_chi_rxdat0_fifo_datam0[RXDAT_FIFO_DEPTH*RXDAT_INT_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxdat0_wptrm0_o       ( sys_cpu_chi_rxdat0_wptrm0[RXDAT_FIFO_DEPTH-1:0] ),
    .sys_cpu_chi_rxdat0flitm0_o        ( sys_cpu_chi_rxdat0flitm0[RXDAT_CPU_FLIT_WIDTH-1:0] ),
    .sys_cpu_chi_rxdat0flitpendm0_o    ( sys_cpu_chi_rxdat0flitpendm0 ),
    .sys_cpu_chi_rxdat0flitvm0_o       ( sys_cpu_chi_rxdat0flitvm0 ),
    .sys_cpu_chi_rxdat0linkflitm0_o    ( sys_cpu_chi_rxdat0linkflitm0 )


  ); 

endmodule

`define PERSEUS_CB_UNDEFINE
  `include "perseus_cb_params.sv"
`undef PERSEUS_CB_UNDEFINE
