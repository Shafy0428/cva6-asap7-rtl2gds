// =============================================================================
// cva6_pd_top.sv -- Place-and-route top level for CVA6 on ASAP7
// -----------------------------------------------------------------------------
// Wraps openhwgroup/cva6 (master @ 742dc82) for physical design:
//   * the AXI4(+ATOP) master interface is exposed as flat, individually named
//     ports (m_axi_*), so the pins are readable in the floorplan and SDC;
//   * the RVFI trace port (verification only) is left open and is removed by
//     synthesis;
//   * the CV-X-IF coprocessor interface (enabled in cv64a6_imafdc_sv39) is tied
//     to "always ready, never accept": an opcode CVA6 would offload is rejected
//     and traps as an illegal instruction, exactly as without a coprocessor.
//     Standard RISC-V instructions are unaffected.
//
// The configuration is chosen by which <target>_config_pkg.sv is compiled
// (see filelists/cva6_asap7_<target>.f).
// =============================================================================

`include "axi/typedef.svh"
`include "cvxif_types.svh"

module cva6_pd_top
  import ariane_pkg::*;
#(
    parameter config_pkg::cva6_cfg_t CVA6Cfg = build_config_pkg::build_config(
        cva6_config_pkg::cva6_cfg
    )
) (
    input  logic                            clk_i,
    input  logic                            rst_ni,
    input  logic [CVA6Cfg.VLEN-1:0]         boot_addr_i,
    input  logic [CVA6Cfg.XLEN-1:0]         hart_id_i,
    input  logic [1:0]                      irq_i,
    input  logic                            ipi_i,
    input  logic                            time_irq_i,
    input  logic                            debug_req_i,

    // ---------------- AXI4 master: write address ----------------
    output logic [CVA6Cfg.AxiIdWidth-1:0]   m_axi_awid,
    output logic [CVA6Cfg.AxiAddrWidth-1:0] m_axi_awaddr,
    output logic [7:0]                      m_axi_awlen,
    output logic [2:0]                      m_axi_awsize,
    output logic [1:0]                      m_axi_awburst,
    output logic                            m_axi_awlock,
    output logic [3:0]                      m_axi_awcache,
    output logic [2:0]                      m_axi_awprot,
    output logic [3:0]                      m_axi_awqos,
    output logic [3:0]                      m_axi_awregion,
    output logic [5:0]                      m_axi_awatop,
    output logic [CVA6Cfg.AxiUserWidth-1:0] m_axi_awuser,
    output logic                            m_axi_awvalid,
    input  logic                            m_axi_awready,
    // ---------------- write data ----------------
    output logic [CVA6Cfg.AxiDataWidth-1:0]   m_axi_wdata,
    output logic [CVA6Cfg.AxiDataWidth/8-1:0] m_axi_wstrb,
    output logic                              m_axi_wlast,
    output logic [CVA6Cfg.AxiUserWidth-1:0]   m_axi_wuser,
    output logic                              m_axi_wvalid,
    input  logic                              m_axi_wready,
    // ---------------- write response ----------------
    input  logic [CVA6Cfg.AxiIdWidth-1:0]   m_axi_bid,
    input  logic [1:0]                      m_axi_bresp,
    input  logic [CVA6Cfg.AxiUserWidth-1:0] m_axi_buser,
    input  logic                            m_axi_bvalid,
    output logic                            m_axi_bready,
    // ---------------- read address ----------------
    output logic [CVA6Cfg.AxiIdWidth-1:0]   m_axi_arid,
    output logic [CVA6Cfg.AxiAddrWidth-1:0] m_axi_araddr,
    output logic [7:0]                      m_axi_arlen,
    output logic [2:0]                      m_axi_arsize,
    output logic [1:0]                      m_axi_arburst,
    output logic                            m_axi_arlock,
    output logic [3:0]                      m_axi_arcache,
    output logic [2:0]                      m_axi_arprot,
    output logic [3:0]                      m_axi_arqos,
    output logic [3:0]                      m_axi_arregion,
    output logic [CVA6Cfg.AxiUserWidth-1:0] m_axi_aruser,
    output logic                            m_axi_arvalid,
    input  logic                            m_axi_arready,
    // ---------------- read data ----------------
    input  logic [CVA6Cfg.AxiIdWidth-1:0]   m_axi_rid,
    input  logic [CVA6Cfg.AxiDataWidth-1:0] m_axi_rdata,
    input  logic [1:0]                      m_axi_rresp,
    input  logic                            m_axi_rlast,
    input  logic [CVA6Cfg.AxiUserWidth-1:0] m_axi_ruser,
    input  logic                            m_axi_rvalid,
    output logic                            m_axi_rready
);

  // ---------------------------------------------------------------------------
  // AXI types: field-for-field identical to the defaults inside cva6.sv
  // ---------------------------------------------------------------------------
  typedef logic [CVA6Cfg.AxiIdWidth-1:0]     axi_id_t;
  typedef logic [CVA6Cfg.AxiAddrWidth-1:0]   axi_addr_t;
  typedef logic [CVA6Cfg.AxiDataWidth-1:0]   axi_data_t;
  typedef logic [CVA6Cfg.AxiDataWidth/8-1:0] axi_strb_t;
  typedef logic [CVA6Cfg.AxiUserWidth-1:0]   axi_user_t;

  `AXI_TYPEDEF_AW_CHAN_T(axi_aw_chan_t, axi_addr_t, axi_id_t, axi_user_t)
  `AXI_TYPEDEF_W_CHAN_T(axi_w_chan_t, axi_data_t, axi_strb_t, axi_user_t)
  `AXI_TYPEDEF_B_CHAN_T(axi_b_chan_t, axi_id_t, axi_user_t)
  `AXI_TYPEDEF_AR_CHAN_T(axi_ar_chan_t, axi_addr_t, axi_id_t, axi_user_t)
  `AXI_TYPEDEF_R_CHAN_T(axi_r_chan_t, axi_data_t, axi_id_t, axi_user_t)
  `AXI_TYPEDEF_REQ_T(axi_req_t, axi_aw_chan_t, axi_w_chan_t, axi_ar_chan_t)
  `AXI_TYPEDEF_RESP_T(axi_rsp_t, axi_b_chan_t, axi_r_chan_t)

  axi_req_t axi_req;
  axi_rsp_t axi_rsp;

  // ---------------------------------------------------------------------------
  // CV-X-IF response: same type as cva6's default; "ready, never accept"
  // ---------------------------------------------------------------------------
  typedef `READREGFLAGS_T(CVA6Cfg) readregflags_t;
  typedef `WRITEREGFLAGS_T(CVA6Cfg) writeregflags_t;
  typedef `ID_T(CVA6Cfg) id_t;
  typedef `HARTID_T(CVA6Cfg) hartid_t;
  typedef `X_COMPRESSED_RESP_T(CVA6Cfg) x_compressed_resp_t;
  typedef `X_ISSUE_RESP_T(CVA6Cfg, writeregflags_t, readregflags_t) x_issue_resp_t;
  typedef `X_RESULT_T(CVA6Cfg, hartid_t, id_t, writeregflags_t) x_result_t;
  typedef `CVXIF_RESP_T(CVA6Cfg, x_compressed_resp_t, x_issue_resp_t, x_result_t) cvxif_resp_t;

  cvxif_resp_t cvxif_resp;
  always_comb begin
    cvxif_resp                  = '0;
    cvxif_resp.compressed_ready = 1'b1;   // compressed_resp.accept = 0
    cvxif_resp.issue_ready      = 1'b1;   // issue_resp.accept      = 0
    cvxif_resp.register_ready   = 1'b1;
  end

  // ---------------------------------------------------------------------------
  // Core
  // ---------------------------------------------------------------------------
  cva6 #(
      .CVA6Cfg      (CVA6Cfg),
      .axi_ar_chan_t(axi_ar_chan_t),
      .axi_aw_chan_t(axi_aw_chan_t),
      .axi_w_chan_t (axi_w_chan_t),
      .b_chan_t     (axi_b_chan_t),
      .r_chan_t     (axi_r_chan_t),
      .noc_req_t    (axi_req_t),
      .noc_resp_t   (axi_rsp_t)
  ) i_cva6 (
      .clk_i        (clk_i),
      .rst_ni       (rst_ni),
      .boot_addr_i  (boot_addr_i),
      .hart_id_i    (hart_id_i),
      .irq_i        (irq_i),
      .ipi_i        (ipi_i),
      .time_irq_i   (time_irq_i),
      .debug_req_i  (debug_req_i),
      .rvfi_probes_o(  /* open: verification only */),
      .cvxif_req_o  (  /* open: no coprocessor */),
      .cvxif_resp_i (cvxif_resp),
      .noc_req_o    (axi_req),
      .noc_resp_i   (axi_rsp)
  );

  // ---------------------------------------------------------------------------
  // Flatten AXI structs onto named pins
  // ---------------------------------------------------------------------------
  assign m_axi_awid     = axi_req.aw.id;
  assign m_axi_awaddr   = axi_req.aw.addr;
  assign m_axi_awlen    = axi_req.aw.len;
  assign m_axi_awsize   = axi_req.aw.size;
  assign m_axi_awburst  = axi_req.aw.burst;
  assign m_axi_awlock   = axi_req.aw.lock;
  assign m_axi_awcache  = axi_req.aw.cache;
  assign m_axi_awprot   = axi_req.aw.prot;
  assign m_axi_awqos    = axi_req.aw.qos;
  assign m_axi_awregion = axi_req.aw.region;
  assign m_axi_awatop   = axi_req.aw.atop;
  assign m_axi_awuser   = axi_req.aw.user;
  assign m_axi_awvalid  = axi_req.aw_valid;

  assign m_axi_wdata    = axi_req.w.data;
  assign m_axi_wstrb    = axi_req.w.strb;
  assign m_axi_wlast    = axi_req.w.last;
  assign m_axi_wuser    = axi_req.w.user;
  assign m_axi_wvalid   = axi_req.w_valid;

  assign m_axi_bready   = axi_req.b_ready;

  assign m_axi_arid     = axi_req.ar.id;
  assign m_axi_araddr   = axi_req.ar.addr;
  assign m_axi_arlen    = axi_req.ar.len;
  assign m_axi_arsize   = axi_req.ar.size;
  assign m_axi_arburst  = axi_req.ar.burst;
  assign m_axi_arlock   = axi_req.ar.lock;
  assign m_axi_arcache  = axi_req.ar.cache;
  assign m_axi_arprot   = axi_req.ar.prot;
  assign m_axi_arqos    = axi_req.ar.qos;
  assign m_axi_arregion = axi_req.ar.region;
  assign m_axi_aruser   = axi_req.ar.user;
  assign m_axi_arvalid  = axi_req.ar_valid;

  assign m_axi_rready   = axi_req.r_ready;

  assign axi_rsp.aw_ready = m_axi_awready;
  assign axi_rsp.w_ready  = m_axi_wready;
  assign axi_rsp.ar_ready = m_axi_arready;
  assign axi_rsp.b_valid  = m_axi_bvalid;
  assign axi_rsp.b.id     = m_axi_bid;
  assign axi_rsp.b.resp   = m_axi_bresp;
  assign axi_rsp.b.user   = m_axi_buser;
  assign axi_rsp.r_valid  = m_axi_rvalid;
  assign axi_rsp.r.id     = m_axi_rid;
  assign axi_rsp.r.data   = m_axi_rdata;
  assign axi_rsp.r.resp   = m_axi_rresp;
  assign axi_rsp.r.last   = m_axi_rlast;
  assign axi_rsp.r.user   = m_axi_ruser;

endmodule : cva6_pd_top
