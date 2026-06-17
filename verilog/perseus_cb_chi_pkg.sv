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

`ifndef PERSEUS_CB_CHI_PKG
`define PERSEUS_CB_CHI_PKG

package perseus_cb_chi_pkg;


  typedef enum logic [6:0] {
    CHI_REQ_REQLCRDRETURN         = 7'h00,
    CHI_REQ_READCLEAN             = 7'h02,
    CHI_REQ_READONCE              = 7'h03,
    CHI_REQ_READNOSNP             = 7'h04,
    CHI_REQ_PCRDRETURN            = 7'h05,
    CHI_REQ_READUNIQUE            = 7'h07,
    CHI_REQ_CLEANSHARED           = 7'h08,
    CHI_REQ_CLEANINVALID          = 7'h09,
    CHI_REQ_CLEANUNIQUE           = 7'h0b,
    CHI_REQ_MAKEUNIQUE            = 7'h0c,
    CHI_REQ_EVICT                 = 7'h0d,
    CHI_REQ_CLEANSHAREDPERSISTSEP = 7'h13,
    CHI_REQ_DVMOP                 = 7'h14,
    CHI_REQ_WRITEEVICTFULL        = 7'h15,
    CHI_REQ_WRITECLEANFULL        = 7'h17,
    CHI_REQ_WRITEUNIQUEPTL        = 7'h18,
    CHI_REQ_WRITEUNIQUEFULL       = 7'h19,
    CHI_REQ_WRITEBACKFULL         = 7'h1b,
    CHI_REQ_WRITENOSNPPTL         = 7'h1c,
    CHI_REQ_WRITENOSNPFULL        = 7'h1d,
    CHI_REQ_WRITEUNIQUEFULLSTASH  = 7'h20,
    CHI_REQ_WRITEUNIQUEPTLSTASH   = 7'h21,
    CHI_REQ_STASHONCESHARED       = 7'h22,
    CHI_REQ_STASHONCEUNIQUE       = 7'h23,
    CHI_REQ_READNOTSHAREDDIRTY    = 7'h26,
    CHI_REQ_CLEANSHAREDPERSIST    = 7'h27,
    CHI_REQ_ATOMICSTOREADD        = 7'h28,
    CHI_REQ_ATOMICSTORECLR        = 7'h29,
    CHI_REQ_ATOMICSTOREEOR        = 7'h2a,
    CHI_REQ_ATOMICSTORESET        = 7'h2b,
    CHI_REQ_ATOMICSTORESMAX       = 7'h2c,
    CHI_REQ_ATOMICSTORESMIN       = 7'h2d,
    CHI_REQ_ATOMICSTOREUMAX       = 7'h2e,
    CHI_REQ_ATOMICSTOREUMIN       = 7'h2f,
    CHI_REQ_ATOMICLOADADD         = 7'h30,
    CHI_REQ_ATOMICLOADCLR         = 7'h31,
    CHI_REQ_ATOMICLOADEOR         = 7'h32,
    CHI_REQ_ATOMICLOADSET         = 7'h33,
    CHI_REQ_ATOMICLOADSMAX        = 7'h34,
    CHI_REQ_ATOMICLOADSMIN        = 7'h35,
    CHI_REQ_ATOMICLOADUMAX        = 7'h36,
    CHI_REQ_ATOMICLOADUMIN        = 7'h37,
    CHI_REQ_ATOMICSWAP            = 7'h38,
    CHI_REQ_ATOMICCOMPARE         = 7'h39,
    CHI_REQ_PREFETCHTGT           = 7'h3a,
    CHI_REQ_MAKEREADUNIQUE        = 7'h41,
    CHI_REQ_WRITEEVICTOREVICT     = 7'h42,
    CHI_REQ_WRITEUNIQUEZERO       = 7'h43,
    CHI_REQ_WRITENOSNPZERO        = 7'h44,
    CHI_REQ_WRNOSNPSEP            = 7'h46,
    CHI_REQ_WRNOSNPSEPCOMP        = 7'h47,
    CHI_REQ_WRITESHAREDCLEANFULL  = 7'h49,
    CHI_REQ_READSHAREDREJECT      = 7'h4a,
    CHI_REQ_READNSDREJECT         = 7'h4b,
    CHI_REQ_READEXCLUNC           = 7'h4c,
    CHI_REQ_READEXCLCON           = 7'h4d,
    CHI_REQ_WNSCLEANSHARED        = 7'h50,
    CHI_REQ_WNSCLEANINVALID       = 7'h51,
    CHI_REQ_WNSCLEANSHAREDPERSIST = 7'h52,
    CHI_REQ_WNSCSPSEP             = 7'h53,
    CHI_REQ_WUCLEANSHARED         = 7'h54,
    CHI_REQ_WUCLEANINVALID        = 7'h55,
    CHI_REQ_WUCLEANSHAREDPERSIST  = 7'h56,
    CHI_REQ_WUCSPSEP              = 7'h57,
    CHI_REQ_WBCLEANSHARED         = 7'h58,
    CHI_REQ_WBCLEANINVALID        = 7'h59,
    CHI_REQ_WBCLEANSHAREDPERSIST  = 7'h5a,
    CHI_REQ_WBCSPSEP              = 7'h5b,
    CHI_REQ_WCCLEANSHARED         = 7'h5c,
    CHI_REQ_WCCLEANINVALID        = 7'h5d,
    CHI_REQ_WCCLEANSHAREDPERSIST  = 7'h5e,
    CHI_REQ_WCCSPSEP              = 7'h5f
  } chi_req_opcode_t;

  typedef enum logic [4:0] {
    CHI_SNP_SNPLCRDRETURN        = 5'h00,
    CHI_SNP_SNPSHARED            = 5'h01,
    CHI_SNP_SNPCLEAN             = 5'h02,
    CHI_SNP_SNPONCE              = 5'h03,
    CHI_SNP_SNPNOTSHAREDDIRTY    = 5'h04,
    CHI_SNP_SNPUNIQUESTASH       = 5'h05,
    CHI_SNP_SNPMAKEINVALIDSTASH  = 5'h06,
    CHI_SNP_SNPUNIQUE            = 5'h07,
    CHI_SNP_SNPCLEANSHARED       = 5'h08,
    CHI_SNP_SNPCLEANINVALID      = 5'h09,
    CHI_SNP_SNPMAKEINVALID       = 5'h0a,
    CHI_SNP_SNPSTASHUNIQUE       = 5'h0b,
    CHI_SNP_SNPSTASHSHARED       = 5'h0c,
    CHI_SNP_SNPDVMOP             = 5'h0d,
    CHI_SNP_RESERVED_0E          = 5'h0e,
    CHI_SNP_RESERVED_0F          = 5'h0f,
    CHI_SNP_RESERVED_10          = 5'h10,
    CHI_SNP_SNPSHAREDFWD         = 5'h11,
    CHI_SNP_SNPCLEANFWD          = 5'h12,
    CHI_SNP_SNPONCEFWD           = 5'h13,
    CHI_SNP_SNPNOTSHAREDDIRTYFWD = 5'h14,
    CHI_SNP_SNPUNIQUEFWD         = 5'h17
  } chi_snp_opcode_t;

  typedef enum logic [3:0] {
    CHI_DAT_DATLCRDRETURN     = 4'h0,
    CHI_DAT_SNPRESPDATA       = 4'h1,
    CHI_DAT_COPYBACKWRDATA    = 4'h2,
    CHI_DAT_NONCOPYBACKWRDATA = 4'h3,
    CHI_DAT_COMPDATA          = 4'h4,
    CHI_DAT_SNPRESPDATAPTL    = 4'h5,
    CHI_DAT_SNPRESPDATAFWDED  = 4'h6,
    CHI_DAT_WRITEDATACANCEL   = 4'h7,
    CHI_DAT_DATASEPRESP       = 4'hb,
    CHI_DAT_NCBWRDATACOMPACK  = 4'hc
  } chi_dat_opcode_t;

  typedef enum logic [4:0] {
    CHI_RSP_RSPLCRDRETURN = 5'h00,
    CHI_RSP_SNPRESP       = 5'h01,
    CHI_RSP_COMPACK       = 5'h02,
    CHI_RSP_RETRYACK      = 5'h03,
    CHI_RSP_COMP          = 5'h04,
    CHI_RSP_COMPDBIDRESP  = 5'h05,
    CHI_RSP_DBIDRESP      = 5'h06,
    CHI_RSP_PCRDGRANT     = 5'h07,
    CHI_RSP_READRECEIPT   = 5'h08,
    CHI_RSP_SNPRESPFWDED  = 5'h09,
    CHI_RSP_TAGMATCH      = 5'h0a,
    CHI_RSP_RESPSEPDATA   = 5'h0b,
    CHI_RSP_PERSIST       = 5'h0c,
    CHI_RSP_COMPPERSIST   = 5'h0d,
    CHI_RSP_DBIDRESPORD   = 5'h0e,
    CHI_RSP_COMPCMO       = 5'h14
  } chi_rsp_opcode_t;


  typedef enum logic [2:0] {
    CHI_RSP_RESP_I     = 3'b000,
    CHI_RSP_RESP_SC    = 3'b001,
    CHI_RSP_RESP_UC    = 3'b010,
    CHI_RSP_RESP_UD_PD = 3'b110,
    CHI_RSP_RESP_SD_PD = 3'b111
  } chi_rsp_resp_t;

  typedef enum logic [2:0] {
    CHI_DAT_SNPRESPDATA_I     = 3'b000,
    CHI_DAT_SNPRESPDATA_SC    = 3'b001,
    CHI_DAT_SNPRESPDATA_UC_UD = 3'b010,
    CHI_DAT_SNPRESPDATA_SD    = 3'b011,
    CHI_DAT_SNPRESPDATA_I_PD  = 3'b100,
    CHI_DAT_SNPRESPDATA_SC_PD = 3'b101,
    CHI_DAT_SNPRESPDATA_UC_PD = 3'b110
  } chi_dat_snprespdata_resp_t;

  typedef enum logic [2:0] {
    CHI_DAT_COMPDATA_I     = 3'b000,
    CHI_DAT_COMPDATA_SC    = 3'b001,
    CHI_DAT_COMPDATA_UC    = 3'b010,
    CHI_DAT_COMPDATA_UD_PD = 3'b110,
    CHI_DAT_COMPDATA_SD_PD = 3'b111
  } chi_dat_compdata_resp_t;

  typedef enum logic [2:0] {
    CHI_DAT_WRITEDATA_I     = 3'b000,
    CHI_DAT_WRITEDATA_SC    = 3'b001,
    CHI_DAT_WRITEDATA_UC    = 3'b010,
    CHI_DAT_WRITEDATA_UD_PD = 3'b110,
    CHI_DAT_WRITEDATA_SD_PD = 3'b111
  } chi_dat_writedata_resp_t;

  typedef enum logic [1:0] {
    CHI_RSP_RESPERR_OK        = 2'b00,
    CHI_RSP_RESPERR_EXOK      = 2'b01,
    CHI_RSP_RESPERR_DERR      = 2'b10,
    CHI_RSP_RESPERR_NDERR     = 2'b11
  } chi_resperr_t;


  typedef enum logic [2:0] {
    CHI_REQ_SIZE_1B  = 3'b000,
    CHI_REQ_SIZE_2B  = 3'b001,
    CHI_REQ_SIZE_4B  = 3'b010,
    CHI_REQ_SIZE_8B  = 3'b011,
    CHI_REQ_SIZE_16B = 3'b100,
    CHI_REQ_SIZE_32B = 3'b101,
    CHI_REQ_SIZE_64B = 3'b110
  } chi_size_t;

  typedef enum logic [2:0] {
    CHI_RSP_FWDSTATE_I     = 3'b000,
    CHI_RSP_FWDSTATE_SC    = 3'b001,
    CHI_RSP_FWDSTATE_UC    = 3'b010,
    CHI_RSP_FWDSTATE_UD_PD = 3'b110,
    CHI_RSP_FWDSTATE_SD_PD = 3'b111
  } chi_rsp_fwdstate_t;

  typedef enum logic [2:0] {
    CHI_RSP_DATAPULL_NOREAD = 3'b000,
    CHI_RSP_DATAPULL_READ   = 3'b001
  } chi_rsp_datapull_t;

  typedef enum logic [3:0] {
    CHI_DAT_FWDSTATE_I     = 4'b0000,
    CHI_DAT_FWDSTATE_SC    = 4'b0001,
    CHI_DAT_FWDSTATE_UC    = 4'b0010,
    CHI_DAT_FWDSTATE_UD_PD = 4'b0110,
    CHI_DAT_FWDSTATE_SD_PD = 4'b0111
  } chi_dat_fwdstate_t;

  typedef enum logic [3:0] {
    CHI_DAT_DATAPULL_NOREAD = 4'b0000,
    CHI_DAT_DATAPULL_READ   = 4'b0001
  } chi_dat_datapull_t;

  typedef enum logic [3:0] {
    CHI_DATASOURCE_DEFAULT                 = 4'b0000,
    CHI_DATASOURCE_PEER_CPU                = 4'b0001,
    CHI_DATASOURCE_LOCAL_CLUSTER           = 4'b0010,
    CHI_DATASOURCE_ICN                     = 4'b0011,
    CHI_DATASOURCE_PEER_CLUSTER            = 4'b0100,
    CHI_DATASOURCE_REMOTE                  = 4'b0101,
    CHI_DATASOURCE_DRAM_PF_USEFUL          = 4'b0110,
    CHI_DATASOURCE_DRAM_PF_NOT_USEFUL      = 4'b0111,
    CHI_DATASOURCE_LOCAL_CLUSTER_UNUSED_PF = 4'b1010,
    CHI_DATASOURCE_ICN_UNUSED_PF           = 4'b1011
  } chi_datasource_t;

  localparam MAX_PA_W = 52;

  localparam DATA_W   = 256;
  localparam TXNID_W  = 12;
  localparam TGTID_W  = 11;
  localparam LPID_W   = 5;

  localparam CHI_PA_W = MAX_PA_W;
  localparam CHI_DATA_W = DATA_W;

  typedef struct packed {
    logic [7:0] sbz;          
    logic [1:0] replacement;
    logic       unused_prefetch;
  } chi_slcrephint_t;

  typedef union packed {
    logic [TGTID_W-1:0]  returnnid;
    logic [TGTID_W-1:0]  stashnid;
    chi_slcrephint_t slcrephint;
  } cf_chi_req_returnnid_t;

  typedef union packed {
    logic endian;
    logic stashnidvalid;
    logic deep;
  } cf_chi_req_endian_t;

  typedef struct packed {
    logic [TXNID_W-(LPID_W+1)-1:0] sbz; 
    logic                          lpidvalid;
    logic [LPID_W-1:0]             lpid;
  } chi_stash_lpid_t;

  typedef union packed {
    logic [TXNID_W-1:0] returntxnid;
    chi_stash_lpid_t    stashlpid;
  } cf_chi_req_returntxnid_t;

  typedef struct packed {
    logic allocate;
    logic cacheable;
    logic device;
    logic ewa;
  } chi_memattr_t;

  typedef union packed {
    logic excl;
    logic snoopme;
  } cf_chi_req_excl_t;

  typedef struct packed {
    logic       pmg;
    logic [8:0] partid;
    logic       mpam_ns;
  } chi_mpam_t;

  typedef enum logic [1:0] {
    CHI_TAG_INVALID = 2'b00,
    CHI_TAG_TRANSFER = 2'b01,
    CHI_TAG_UPDATE   = 2'b10,
    CHI_TAG_MATCH    = 2'b11
  } chi_tag_op_t;

  typedef struct packed {
    logic        ttbr;
    logic [1:0]  exclevel;
    chi_tag_op_t tag_op;
  } chi_memtag_t;

  typedef struct packed {
    logic       ia_or_oc;            
    logic       stream_or_transient; 
    logic       prefetch;            
    logic [1:0] subsource;           
  } chi_srcattr_t;

  typedef union packed {
    chi_rsp_fwdstate_t fwdstate;
    chi_rsp_datapull_t datapull;
  } cf_chi_rsp_fwdstate_t;


  typedef union packed {
    chi_dat_fwdstate_t fwdstate;
    chi_dat_datapull_t datapull;
    chi_datasource_t   datasource;
  } cf_chi_dat_fwdstate_t;

  typedef struct packed {
     logic       outer_alloc; 
     logic [3:0] pbha;        
  } dat_rsvdc_t;

  typedef struct packed {
    logic [TXNID_W-8-1:0] sbz; 
    logic [7:0]           vmidext;
  } chi_vmidext_t;

  typedef union packed {
    logic [TXNID_W-1:0] fwdtxnid;
    chi_stash_lpid_t    stash_lpid;
    chi_vmidext_t       vmidext;
  } cf_chi_snp_fwdtxnid_t;

  typedef union packed {
    logic donotgotosd;
    logic donotdatapull;
  } cf_chi_snp_donotgotosd_t;

  typedef struct packed {
     chi_mpam_t                mpam;
     logic                     tracetag;
     chi_memtag_t              memtag;
     logic                     expcompack;
     cf_chi_req_excl_t         cf_excl;
     logic [LPID_W-1:0]        lpid;
     logic                     snpattr;
     chi_memattr_t             memattr;
     logic [3:0]               pcrdtype;
     logic [1:0]               order;
     logic                     allowretry;
     logic                     likelyshared;
     logic                     ns;
     logic [CHI_PA_W-1:0]      addr;
     chi_size_t                size;
     chi_req_opcode_t          opcode;
     cf_chi_req_returntxnid_t  cf_returntxnid;
     cf_chi_req_endian_t       cf_endian;
     cf_chi_req_returnnid_t    cf_returnnid;
     logic [TXNID_W-1:0]       txnid;
     logic [TGTID_W-1:0]       srcid;
     logic [TGTID_W-1:0]       tgtid;
     logic [3:0]               qos;
  } chi_txreq_flit_t;

  typedef struct packed {
     logic                 tracetag;
     chi_tag_op_t          tag_op;
     logic [3:0]           pcrdtype;
     logic [TXNID_W-1:0]   dbid;
     logic [2:0]           cbusy;
     cf_chi_rsp_fwdstate_t cf_fwdstate;
     logic [2:0]           resp;
     chi_resperr_t         resperr;
     chi_rsp_opcode_t      opcode;
     logic [TXNID_W-1:0]   txnid;
     logic [TGTID_W-1:0]   srcid;
     logic [TGTID_W-1:0]   tgtid;
     logic [3:0]           qos;
  } chi_txrsp_flit_t;

  typedef struct packed {
     logic [DATA_W/64-1:0] poison;
     logic [DATA_W-1:0]    data;
     logic [DATA_W/8-1:0]  be;
     logic                 tracetag;
     logic [1:0]           tag_upd;
     logic [7:0]           tag;
     chi_tag_op_t          tag_op;
     logic [1:0]           dataid;
     logic [1:0]           ccid;
     logic [TXNID_W-1:0]   dbid;
     logic [2:0]           cbusy;
     cf_chi_dat_fwdstate_t cf_fwdstate;
     logic [2:0]           resp;
     chi_resperr_t         resperr;
     chi_dat_opcode_t      opcode;
     logic [TGTID_W-1:0]   homenid;
     logic [TXNID_W-1:0]   txnid;
     logic [TGTID_W-1:0]   srcid;
     logic [TGTID_W-1:0]   tgtid;
     logic [3:0]           qos;
  } chi_txdat_flit_t;

  typedef struct packed {
     chi_mpam_t               mpam;
     logic                    tracetag;
     logic                    rettosrc;
     cf_chi_snp_donotgotosd_t cf_donotgotosd;
     logic                    ns;
     logic [CHI_PA_W-1:3]     addr;
     chi_snp_opcode_t         opcode;
     cf_chi_snp_fwdtxnid_t    cf_fwdtxnid;
     logic [TGTID_W-1:0]      fwdnid;
     logic [TXNID_W-1:0]      txnid;
     logic [TGTID_W-1:0]      srcid;
     logic [3:0]              qos;
  } chi_rxsnp_flit_t;

  typedef struct packed {
     logic                 tracetag;
     chi_tag_op_t          tag_op;
     logic [3:0]           pcrdtype;
     logic [TXNID_W-1:0]   dbid;
     logic [2:0]           cbusy;
     cf_chi_rsp_fwdstate_t cf_fwdstate;
     chi_rsp_resp_t        resp;
     chi_resperr_t         resperr;
     chi_rsp_opcode_t      opcode;
     logic [TXNID_W-1:0]   txnid;
     logic [TGTID_W-1:0]   srcid;
     logic [TGTID_W-1:0]   tgtid;
     logic [3:0]           qos;
  } chi_rxrsp_flit_t;

  typedef struct packed {
     logic [DATA_W/64-1:0] poison;
     logic [DATA_W-1:0]    data;
     logic [DATA_W/8-1:0]  be;
     logic                 tracetag;
     logic [1:0]           tag_upd;
     logic [7:0]           tag;
     chi_tag_op_t          tag_op;
     logic [1:0]           dataid;
     logic [1:0]           ccid;
     logic [TXNID_W-1:0]   dbid;
     logic [2:0]           cbusy;
     cf_chi_dat_fwdstate_t cf_fwdstate;
     logic [2:0]           resp;
     chi_resperr_t         resperr;
     chi_dat_opcode_t      opcode;
     logic [TGTID_W-1:0]   homenid;
     logic [TXNID_W-1:0]   txnid;
     logic [TGTID_W-1:0]   srcid;
     logic [TGTID_W-1:0]   tgtid;
     logic [3:0]           qos;
  } chi_rxdat_flit_t;


  function automatic logic is_fwd_snp(chi_snp_opcode_t snp_op);
    return snp_op[4]; 
  endfunction : is_fwd_snp


  typedef struct packed {
    chi_srcattr_t     srcattr;
    logic [3:0]       pbha;
    chi_txreq_flit_t  std_flit;
  } chi_cb_txreq_flit_t;

  typedef struct packed {
    chi_txrsp_flit_t  std_flit;
  } chi_cb_txrsp_flit_t;

  typedef struct packed {
    dat_rsvdc_t       attr;
    chi_txdat_flit_t  std_flit;
  } chi_cb_txdat_flit_t;

  typedef struct packed {
    logic [3:0]       pbha;
    chi_rxsnp_flit_t  std_flit;
  } chi_cb_rxsnp_flit_t;

  typedef struct packed {
    chi_rxrsp_flit_t  std_flit;
  } chi_cb_rxrsp_flit_t;

  typedef struct packed {
    chi_rxdat_flit_t  std_flit;
  } chi_cb_rxdat_flit_t;


  typedef struct packed {
    chi_srcattr_t     srcattr;
    logic [3:0]       pbha;
    chi_txreq_flit_t  int_flit;
  } chi_cb_int_txreq_flit_t;

  typedef struct packed {
    chi_txrsp_flit_t  int_flit;
  } chi_cb_int_txrsp_flit_t;

  typedef struct packed {
    dat_rsvdc_t       attr;
    chi_txdat_flit_t  int_flit;
  } chi_cb_int_txdat_flit_t;

  typedef struct packed {
    logic [3:0]       pbha;
    chi_rxsnp_flit_t  int_flit;
  } chi_cb_int_rxsnp_flit_t;

  typedef struct packed {
    logic             flitv;
    chi_rxrsp_flit_t  int_flit;
  } chi_cb_int_rxrsp_flit_t;

  typedef struct packed {
    logic             flitv;
    chi_rxdat_flit_t  int_flit;
  } chi_cb_int_rxdat_flit_t;

endpackage

`endif 


