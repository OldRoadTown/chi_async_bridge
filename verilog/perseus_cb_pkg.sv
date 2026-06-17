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

`ifndef PERSEUS_CB_PKG
`define PERSEUS_CB_PKG

package perseus_cb_pkg;


  typedef enum logic [1:0] {
    IDLE          = 2'b00,
    DBGRECOV_CORE = 2'b01,
    DBGRECOV_CMPX = 2'b10
  } dbgrecov_fsm_t;

  typedef enum logic [1:0] {
    STATIC_CONFIG_PRE_ENTRY  = 2'b00,
    STATIC_CONFIG_ENTRY      = 2'b01,
    STATIC_CONFIG_DONE       = 2'b10
  } static_config_fsm_t;

  typedef enum logic [1:0] {
    WARMRST_IDLE      = 2'b00,
    WARMRST_ASSERT    = 2'b01,
    WARMRST_DEASSERT  = 2'b10,
    WARMRST_SEQ_DONE  = 2'b11
  } warmrst_fsm_t;

  typedef enum logic [3:0] {
    CPM_P_OFF      = 4'b0000,
    CPM_P_EMUOFF   = 4'b0001,
    CPM_P_FULLRET  = 4'b0101,
    CPM_P_FUNCRET  = 4'b0111,
    CPM_P_ON       = 4'b1000,
    CPM_P_WARMRST  = 4'b1001,
    CPM_P_DBGRECOV = 4'b1010
  } cpm_pstate_t;

  typedef enum logic [2:0] {
    PWR_FSM_POR        = 3'b000,
    PWR_FSM_RUN        = 3'b001,
    PWR_FSM_DEACTIVATE = 3'b010,
    PWR_FSM_RESET_REQ  = 3'b011,
    PWR_FSM_RESET_ACK  = 3'b100,
    PWR_FSM_DONE       = 3'b101,
    PWR_FSM_DENY       = 3'b110,
    PWR_FSM_ACCEPT     = 3'b111
  } pwr_fsm_t;

  typedef enum logic [1:0] {
    SCLK_STOPPED = 2'b00,
    SCLK_RUN     = 2'b01,
    SCLK_DEAC    = 2'b10,
    SCLK_DENY    = 2'b11
  } sclk_fsm_t;

  typedef enum logic [7:0] {
    CPM_DBGRECOV            = {CPM_P_DBGRECOV,4'b000},
    CPM_DBGRECOV2ONINTRLCK  = {CPM_P_DBGRECOV,4'b001},
    CPM_DBGRECOV2ON         = {CPM_P_DBGRECOV,4'b010},

    CPM_ON                  = {CPM_P_ON,4'b000},
    CPM_ON2FUNCRET          = {CPM_P_ON,4'b001},
    CPM_ON2EMU              = {CPM_P_ON,4'b010},
    CPM_ON2OFF              = {CPM_P_ON,4'b011},
    CPM_ON2FULLRET          = {CPM_P_ON,4'b100},
    CPM_ON2OFFINTRLCK       = {CPM_P_ON,4'b101},
    CPM_ON2WARMRST          = {CPM_P_ON,4'b110},
    CPM_ON2ON               = {CPM_P_ON,4'b111},
    CPM_ON2DBGRECOV         = {CPM_P_ON,4'b1000},

    CPM_WARMRST             = {CPM_P_WARMRST, 4'b0000},
    CPM_WARMRST2ONINTRLCK   = {CPM_P_WARMRST, 4'b0001},
    CPM_WARMRST2ON          = {CPM_P_WARMRST, 4'b0010},
    CPM_WARMRST2DBGRECOV    = {CPM_P_DBGRECOV,4'b0011},

    CPM_FUNCRET             = {CPM_P_FUNCRET,4'b000},
    CPM_FUNCRET2ON          = {CPM_P_FUNCRET,4'b001},
    CPM_FUNCRET2FULLRET     = {CPM_P_FUNCRET,4'b010},
    CPM_FUNCRET2DBGRECOV    = {CPM_P_FUNCRET,4'b011},

    CPM_FULLRET             = {CPM_P_FULLRET,4'b000},
    CPM_FULLRET2ON          = {CPM_P_FULLRET,4'b001},
    CPM_FULLRET2FUNCRET     = {CPM_P_FULLRET,4'b010},
    CPM_FULLRET2DBGRECOV    = {CPM_P_FULLRET,4'b011},

    CPM_EMU                 = {CPM_P_EMUOFF,4'b000},
    CPM_EMU2ONINTRLCK       = {CPM_P_EMUOFF,4'b001},
    CPM_EMU2ON              = {CPM_P_EMUOFF,4'b010},
    CPM_EMU2OFFINTRLCK      = {CPM_P_EMUOFF,4'b011},
    CPM_EMU2OFF             = {CPM_P_EMUOFF,4'b100},
    CPM_EMU2DBGRECOV        = {CPM_P_EMUOFF,4'b101},

    CPM_OFF                 = {CPM_P_OFF,4'b000},
    CPM_OFF2ONINTRLCK       = {CPM_P_OFF,4'b001},
    CPM_OFF2ON              = {CPM_P_OFF,4'b010},
    CPM_OFF2DBGRECOV        = {CPM_P_OFF,4'b011}
  } cpm_fsm_t;

  localparam CMPX_SYS_OFF_BIT      = 0;
  localparam CMPX_SYS_EMUOFF_BIT   = 1;
  localparam CMPX_SYS_FULLRET_BIT  = 2;
  localparam CMPX_SYS_FUNCRET_BIT  = 3;
  localparam CMPX_SYS_ON_BIT       = 4;
  localparam CMPX_SYS_DBGRECOV_BIT = 5;

  typedef enum logic [5:0] {
    CMPX_SYS_INVALID  =  6'b000000,
    CMPX_SYS_OFF      = (6'b000001 << CMPX_SYS_OFF_BIT),
    CMPX_SYS_EMUOFF   = (6'b000001 << CMPX_SYS_EMUOFF_BIT),
    CMPX_SYS_FULLRET  = (6'b000001 << CMPX_SYS_FULLRET_BIT),
    CMPX_SYS_FUNCRET  = (6'b000001 << CMPX_SYS_FUNCRET_BIT),
    CMPX_SYS_ON       = (6'b000001 << CMPX_SYS_ON_BIT),
    CMPX_SYS_DBGRECOV = (6'b000001 << CMPX_SYS_DBGRECOV_BIT)
  } cpm_pstate_1hot_t;

  typedef enum logic [6:0] {
    CMPX_CPU_OFF       = 7'b0000001,
    CMPX_CPU_EMU       = 7'b0000010,
    CMPX_CPU_WFXRET    = 7'b0000100,
    CMPX_CPU_WFX       = 7'b0001000,
    CMPX_CPU_WFX_WARM  = 7'b0010000,
    CMPX_CPU_RUN_NOCHI = 7'b0100000,
    CMPX_CPU_RUN       = 7'b1000000
  } idle_pstate_1hot_t;

  typedef enum logic [2:0] {
    CMPX_SYS_IDLE         = 3'b000,
    CMPX_SYS_BLKVPU       = 3'b001,
    CMPX_SYS_UNBLKVPU     = 3'b010,
    CMPX_SYS_FORWARD      = 3'b011,
    CMPX_SYS_QEXIT        = 3'b100
  } cmpx_sys_fsm_t;

  typedef enum logic [4:0] {
    CMPX_CPU_IDLE                = 5'b00000,
    CMPX_CPU_PWRUP_BRDG          = 5'b00001,
    CMPX_CPU_PWRUP_SNPCON        = 5'b00010,
    CMPX_CPU_WFX_BRDG            = 5'b00011,
    CMPX_CPU_WFXRET_BRDG         = 5'b00100,
    CMPX_CPU_WFX_OPEN            = 5'b00101,
    CMPX_CPU_PWRDN_FLUSH         = 5'b00110,
    CMPX_CPU_PWRDN_SNPDISC       = 5'b00111,
    CMPX_CPU_PWRDN_GRP1_GRP2     = 5'b01000,
    CMPX_CPU_PWRDN_GRP2          = 5'b01001,
    CMPX_CPU_QEXIT1              = 5'b01010,
    CMPX_CPU_PWRDN_GRP3_GRP4     = 5'b01011,
    CMPX_CPU_PWRDN_GRP1_GRP3     = 5'b01100,
    CMPX_CPU_QEXIT2              = 5'b01101,
    CMPX_CPU_FORWARD             = 5'b01110,
    CMPX_CPU_COMPLETE            = 5'b01111,
    CMPX_CPU_PWRDN_GRP4          = 5'b10000,
    CMPX_CPU_QEXIT3              = 5'b10001,
    CMPX_CPU_QEXIT3_SNPCON       = 5'b10010,
    CMPX_CPU_CHI_OPEN            = 5'b10011,
    CMPX_CPU_CHI_OFF             = 5'b10100,
    CMPX_CPU_WFX_WARM_ENTRY      = 5'b10101,
    CMPX_CPU_QEXIT4              = 5'b10110
  } cmpx_cpu_fsm_t;

  typedef enum logic [1:0] {
    VPU_IDLE = 2'b00,
    VPU_REQ  = 2'b01,
    VPU_DENY = 2'b10
  } vpu_fsm_t;

  typedef enum logic [2:0] {
    IDLE_C_OFF          = 3'b000,
    IDLE_C_EMU          = 3'b001,
    IDLE_C_WFI_CG       = 3'b010,
    IDLE_C_WFI_RET      = 3'b011,
    IDLE_C_WFE_CG       = 3'b100,
    IDLE_C_WFE_RET      = 3'b101,
    IDLE_C_RUN          = 3'b111,
    IDLE_C_RUN_NOCHI    = 3'b110
  } idle_pstate_t;

  typedef enum logic {
    IDLE_FL_OFF       = 1'b0,
    IDLE_FL_RUN       = 1'b1
  } flush_pstate_t;

  typedef enum logic [1:0] {
    CPU_FL_STABLE     = 2'b00,
    CPU_FL_PREQUEST   = 2'b01,
    CPU_FL_PACCEPT    = 2'b10,
    CPU_FL_PCOMPLETE  = 2'b11
  } flushfsm_state_t;

  typedef enum logic [3:0] {
    CPU_WFX_QSTOPPED    = 4'b0000,
    CPU_WFX_QRUN        = 4'b0001,
    CPU_WFX_QREQUEST    = 4'b0010,
    CPU_WFX_QEXIT       = 4'b0011,
    CPU_WFX_QRUN_NOACK  = 4'b0100,
    CPU_WFX_CLKSTOP     = 4'b0101,
    CPU_WFX_CLKRUN      = 4'b0110,
    CPU_WFX_LOGRESET    = 4'b0111,
    CPU_WFX_QCONTINUE   = 4'b1000,
    CPU_WFX_EMU_ENTRY   = 4'b1001,
    CPU_WFX_EMU_RESET   = 4'b1010
  } wfx_qstate_t;

  typedef enum logic [4:0] {
    IDLE_FSM_OFF                 = 5'b00000,
    IDLE_FSM_PWRUP_BRDG          = 5'b00001,
    IDLE_FSM_RUN                 = 5'b00100,
    IDLE_FSM_WFI_CG_BRDG         = 5'b00101,
    IDLE_FSM_WFI_RET_BRDG        = 5'b00110,
    IDLE_FSM_WFI_CG              = 5'b00111,
    IDLE_FSM_WFI_RET             = 5'b01000,
    IDLE_FSM_WFE_CG_BRDG         = 5'b01001,
    IDLE_FSM_WFE_RET_BRDG        = 5'b01010,
    IDLE_FSM_WFE_CG              = 5'b01011,
    IDLE_FSM_WFE_RET             = 5'b01100,
    IDLE_FSM_CACHE_FLUSH         = 5'b01111,
    IDLE_FSM_SNP_DISC            = 5'b10000,
    IDLE_FSM_PWRDN               = 5'b10001,
    IDLE_FSM_PWRDN_EMU           = 5'b10010,
    IDLE_FSM_EMU                 = 5'b10101,

    IDLE_FSM_THREAD_MGMT         = 5'b11000,
    IDLE_FSM_PWRDN_THREAD        = 5'b11001,
    IDLE_FSM_PWRUP_THREAD        = 5'b11010,
    IDLE_FSM_RUN_NOCHI_BRDG      = 5'b11011,
    IDLE_FSM_RUN_NOCHI           = 5'b11100

  } idle_fsm_t;

  typedef enum logic [15:0] {
    TIMER_CNTKCTL_EL1     = 16'b11_000_1110_0001_000,
    TIMER_CNTFRQ_EL0      = 16'b11_011_1110_0000_000,
    TIMER_CNTPCT_EL0      = 16'b11_011_1110_0000_001,
    TIMER_CNTVCT_EL0      = 16'b11_011_1110_0000_010,
    TIMER_CNTP_TVAL_EL0   = 16'b11_011_1110_0010_000,
    TIMER_CNTP_CTL_EL0    = 16'b11_011_1110_0010_001,
    TIMER_CNTP_CVAL_EL0   = 16'b11_011_1110_0010_010,
    TIMER_CNTV_TVAL_EL0   = 16'b11_011_1110_0011_000,
    TIMER_CNTV_CTL_EL0    = 16'b11_011_1110_0011_001,
    TIMER_CNTV_CVAL_EL0   = 16'b11_011_1110_0011_010,
    TIMER_CNTVOFF_EL2     = 16'b11_100_1110_0000_011,
    TIMER_CNTHCTL_EL2     = 16'b11_100_1110_0001_000,
    TIMER_CNTHP_TVAL_EL2  = 16'b11_100_1110_0010_000,
    TIMER_CNTHP_CTL_EL2   = 16'b11_100_1110_0010_001,
    TIMER_CNTHP_CVAL_EL2  = 16'b11_100_1110_0010_010,
    TIMER_CNTHV_TVAL_EL2  = 16'b11_100_1110_0011_000,
    TIMER_CNTHV_CTL_EL2   = 16'b11_100_1110_0011_001,
    TIMER_CNTHV_CVAL_EL2  = 16'b11_100_1110_0011_010,
    TIMER_CNTHVS_TVAL_EL2 = 16'b11_100_1110_0100_000,
    TIMER_CNTHVS_CTL_EL2  = 16'b11_100_1110_0100_001,
    TIMER_CNTHVS_CVAL_EL2 = 16'b11_100_1110_0100_010,
    TIMER_CNTHPS_TVAL_EL2 = 16'b11_100_1110_0101_000,
    TIMER_CNTHPS_CTL_EL2  = 16'b11_100_1110_0101_001,
    TIMER_CNTHPS_CVAL_EL2 = 16'b11_100_1110_0101_010,
    TIMER_CNTPS_TVAL_EL1  = 16'b11_111_1110_0010_000,
    TIMER_CNTPS_CTL_EL1   = 16'b11_111_1110_0010_001,
    TIMER_CNTPS_CVAL_EL1  = 16'b11_111_1110_0010_010,
    TIMER_CBCTLR          = 16'b11_111_1111_0111_010,
    TIMER_PWRCTLR_EL1     = 16'b11_000_1111_0010_111
  } sri_addr_t;

  typedef enum logic [5:0] {
    CB_SYSREG_R       = 6'b0_0000_0,
    CB_SYSREG_W       = 6'b0_0000_1,
    L3_SYSREG_R       = 6'b0_0001_0,
    L3_SYSREG_W       = 6'b0_0001_1,
    STATIC_CFG        = 6'b0_0010_0,
    GIC               = 6'b0_0010_1,
    IRQ               = 6'b0_0011_0,
    PMUSNAPSHOT       = 6'b0_0011_1,
    SB_CORE_FLUSH     = 6'b0_0100_0,
    APB_CD_W          = 6'b0_0111_1,
    UB_ACCESS_00      = 6'b0_1000_0,
    UB_ACCESS_01      = 6'b0_1000_1,
    UB_AMU_R          = 6'b0_1001_0,
    UB_AMU_W          = 6'b0_1001_1,
    UB_CORE_RAS_R     = 6'b0_1010_0,
    UB_CORE_RAS_W     = 6'b0_1010_1,
    UB_MPMM_R         = 6'b0_1011_0,
    UB_MPMM_W         = 6'b0_1011_1,
    UB_L2_RAS_R       = 6'b0_1100_0,
    UB_L2_RAS_W       = 6'b0_1100_1,
    UB_ACCESS_10      = 6'b0_1101_0,
    UB_ACCESS_11      = 6'b0_1101_1,
    UB_ACCESS_12      = 6'b0_1110_0,
    UB_ACCESS_13      = 6'b0_1110_1,
    UB_ACCESS_14      = 6'b0_1111_0,
    UB_ACCESS_15      = 6'b0_1111_1,
    APB_DC_ROM_R      = 6'b1_0000_0,
    APB_DC_ROM_W      = 6'b1_0000_1,
    APB_DC_DBG_R      = 6'b1_0001_0,
    APB_DC_DBG_W      = 6'b1_0001_1,
    APB_DC_PMU_R      = 6'b1_0010_0,
    APB_DC_PMU_W      = 6'b1_0010_1,
    APB_DC_ETM_R      = 6'b1_0011_0,
    APB_DC_ETM_W      = 6'b1_0011_1,
    APB_DC_ELA_R      = 6'b1_0100_0,
    APB_DC_ELA_W      = 6'b1_0100_1,
    APB_ACCESS_10     = 6'b1_0101_0,
    APB_ACCESS_11     = 6'b1_0101_1,
    APB_ACCESS_12     = 6'b1_0110_0,
    APB_ACCESS_13     = 6'b1_0110_1,
    APB_ACCESS_14     = 6'b1_0111_0,
    APB_ACCESS_15     = 6'b1_0111_1,
    APB_DC_CLST_ROM_R = 6'b11_000_0,
    APB_DC_CLST_ROM_W = 6'b11_000_1,
    APB_DC_CLST_PMU_R = 6'b11_001_0,
    APB_DC_CLST_PMU_W = 6'b11_001_1,
    APB_DC_CLST_ELA_R = 6'b11_010_0,
    APB_DC_CLST_ELA_W = 6'b11_010_1,
    APB_CD_CLST_ELA_W = 6'b1_1011_0,
    APB_ACCESS_23     = 6'b1_1011_1,
    APB_ACCESS_24     = 6'b1_1100_0,
    APB_ACCESS_25     = 6'b1_1100_1,
    APB_ACCESS_26     = 6'b1_1101_0,
    APB_ACCESS_27     = 6'b1_1101_1,
    APB_DC_CTI_R      = 6'b1_1110_0,
    APB_DC_CTI_W      = 6'b1_1110_1,
    APB_DC_TRG_M      = 6'b1_1111_0,
    APB_DC_TRG_W      = 6'b1_1111_1
  } xpt_pkt_type_id_t;


  localparam IDLE_C_WFI        =  2'b01 ;
  localparam IDLE_C_WFI_ANY    =  3'b01?;
  localparam IDLE_C_WFE        =  2'b10 ;
  localparam IDLE_C_WFE_ANY    =  3'b10?;

  localparam SRIDATA_W  = 64 ;                
  localparam SRIADDR_W  = $bits(sri_addr_t) ; 

  localparam TDATA_W    = 16 ; 
  localparam TVALID_W   = 1  ; 
  localparam TREADY_W   = 1  ; 
  localparam TLAST_W    = 1  ; 
  localparam TUSER_W    = 3  ; 
  localparam PKTID_W    = 6  ; 

  localparam XPT_PEID_W = 3  ; 
  localparam CPU_PEID_W = 1  ; 

  localparam AXI_DATA_W = (XPT_PEID_W+PKTID_W+TDATA_W+TLAST_W+TUSER_W);

  localparam ATB_ID_W    = 7;
  localparam ATB_BYTES_W = 2;
  localparam ATB_TDATA_W = 32;

  localparam ATB_DATA_W  = (ATB_TDATA_W+ATB_BYTES_W+ATB_ID_W+1);

  localparam WARM_RESET_CNTR_WIDTH    = 5;

  localparam TSTMP_CMPR_W              = 5;
  localparam TSTMP_FULL_W              = 64;


  typedef struct packed {
    logic       nvirq;
    logic       nvfiq;
    logic       nirq;
    logic       nfiq;
  } xpt_irq_t;

  typedef struct packed {
    logic       dispblk;
    logic [3:0] pdpstate;
    logic [1:0] mpmmstate;
    logic       mpmmen;
    logic       eladisable;
    logic       dbgen;
    logic       spiden;
  } xpt_irqen_t;

  typedef struct packed {
    logic ncntpnsirq;
    logic ncntpsirq;
    logic ncntvirq;
    logic ncnthvsirq;
    logic ncnthpsirq;
    logic ncnthvirq;
    logic ncnthpirq;
  } tm_irq_t;

  typedef struct packed {
    logic ntrbirq;
    logic npmbirq;
    logic ncommirq;
    logic npmuirq;
    logic nvcpumntirq;
  } cpu_irq_t;


  typedef struct packed {
    logic [TDATA_W-1:0]                tdata;
  } sri_data_t;

  typedef struct packed {
    logic                              srreq;
    sri_addr_t                         sraddr;
    logic                              srdest;
    sri_data_t [SRIDATA_W/TDATA_W-1:0] srwdata;
    logic                              srwrite;
  } xpt_sri_req_t;

  typedef struct packed {
    sri_data_t [SRIDATA_W/TDATA_W-1:0] srrdata;
    logic                              srack;
  } xpt_sri_resp_t;

  typedef struct packed {
    logic [1:0]    cthread;
    idle_pstate_t  cstate;
  } cpu_pstate_t;

  typedef struct packed {
    logic [1:0]  pthread;
    cpm_pstate_t pstate;
  } core_pstate_t;

  typedef struct packed {
    logic [XPT_PEID_W-1:0] peid  ;
    xpt_pkt_type_id_t      pkt_id;
  } xpt_axi_tid_t;

  typedef struct packed {
    logic [CPU_PEID_W-1:0] peid  ;
    xpt_pkt_type_id_t      pkt_id;
  } cpu_axi_tid_t;

  typedef struct packed {
    xpt_axi_tid_t       tid   ;
    logic [TDATA_W-1:0] tdata ;
    logic [TLAST_W-1:0] tlast ;
    logic [TUSER_W-1:0] tuser ;
  } xpt_axi_payld_t;

  typedef struct packed {
    cpu_axi_tid_t       tid   ;
    logic [TDATA_W-1:0] tdata ;
    logic [TLAST_W-1:0] tlast ;
    logic [TUSER_W-1:0] tuser ;
  } cpu_axi_payld_t;

  typedef struct packed {
    xpt_axi_tid_t        tid   ;
    logic [TDATA_W -1:0] tdata ;
    logic [TLAST_W -1:0] tlast ;
    logic [TUSER_W -1:0] tuser ;
    logic [TVALID_W-1:0] tvalid;
    logic [TREADY_W-1:0] tready;
  } xpt_axi_pkt_t;

  typedef struct packed {
    cpu_axi_tid_t        tid   ;
    logic [TDATA_W -1:0] tdata ;
    logic [TLAST_W -1:0] tlast ;
    logic [TUSER_W -1:0] tuser ;
    logic [TVALID_W-1:0] tvalid;
    logic [TREADY_W-1:0] tready;
  } cpu_axi_pkt_t;

  function automatic logic l3_present_from_scfg (logic scfg_scu_present, logic [2:0] scfg_l3_ways);
    l3_present_from_scfg = |scfg_l3_ways & scfg_scu_present; 
  endfunction

  function automatic logic [14:0] l3_numsets_from_scfg (logic [1:0] scfg_slc_sets, logic [2:0] scfg_num_slcs);
    logic  [3:0] num_slcs_minus_one; 
    logic  [1:0] slc_sets_n;         
    logic  [6:0] num_l3_sets_msbs;   

    slc_sets_n = ~scfg_slc_sets;

    case (scfg_num_slcs)
      3'b000  : num_slcs_minus_one = 4'd0;      
      3'b001  : num_slcs_minus_one = 4'd1;      
      3'b010  : num_slcs_minus_one = 4'd2;      
      3'b011  : num_slcs_minus_one = 4'd3;      
      3'b100  : num_slcs_minus_one = 4'd5;      
      3'b101  : num_slcs_minus_one = 4'd7;      
      3'b110  : num_slcs_minus_one = 4'd11;     
      3'b111  : num_slcs_minus_one = 4'd15;     
      default : num_slcs_minus_one = {4{1'bx}};
    endcase

    num_l3_sets_msbs     = {num_slcs_minus_one, 3'b111} >> slc_sets_n;
    l3_numsets_from_scfg = {num_l3_sets_msbs, 8'hFF}; 
  endfunction

  function automatic logic [4:0] l3_assoc_from_scfg (logic [2:0] scfg_l3_ways);
    l3_assoc_from_scfg = {scfg_l3_ways[2:0], 2'b11}; 
  endfunction

endpackage

`endif 

