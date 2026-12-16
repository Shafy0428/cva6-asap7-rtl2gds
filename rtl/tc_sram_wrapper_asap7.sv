// =============================================================================
// tc_sram_wrapper (ASAP7 version)
// -----------------------------------------------------------------------------
// Drop-in replacement for common/local/util/tc_sram_wrapper.sv. Upstream hides
// its RAM model behind "synthesis translate_off", so without this file every
// cache array would synthesize to nothing.
//
// CVA6's sram.sv always cuts memories into 64-bit wide, single-port slices, so
// only the depth varies. Each slice is bound to a generated ASAP7 fakeram:
//
//     NumWords = 256  ->  fakeram7_256x64_wm   (I$ / D$ tag and data arrays)
//     NumWords =  64  ->  fakeram7_64x64_wm    (shared TLB, Sv32 target)
//
// Any other shape stops elaboration with an error, so a missing macro cannot
// silently turn into thousands of flip-flops. Define ASAP7_SRAM_ALLOW_FLOPS to
// accept a flop-based array instead.
//
// Read behaviour matches CVA6's reference model (tc_sram, Latency = 1):
// read data appears the cycle after a read request and then stays stable
// through idle cycles and writes. The fakeram output is only valid in the cycle
// after a read, so a hold register (HoldRdata = 1) keeps the last read word.
// =============================================================================

module tc_sram_wrapper #(
  parameter int unsigned NumWords     = 32'd1024,
  parameter int unsigned DataWidth    = 32'd128,
  parameter int unsigned ByteWidth    = 32'd8,
  parameter int unsigned NumPorts     = 32'd2,
  parameter int unsigned Latency      = 32'd1,
  parameter              SimInit      = "none",
  parameter bit          PrintSimCfg  = 1'b0,
  parameter bit          HoldRdata    = 1'b1,
  // DEPENDENT PARAMETERS, DO NOT OVERWRITE!
  parameter int unsigned AddrWidth = (NumWords > 32'd1) ? $clog2(NumWords) : 32'd1,
  parameter int unsigned BeWidth   = (DataWidth + ByteWidth - 32'd1) / ByteWidth,
  parameter type         addr_t    = logic [AddrWidth-1:0],
  parameter type         data_t    = logic [DataWidth-1:0],
  parameter type         be_t      = logic [BeWidth-1:0]
) (
  input  logic                 clk_i,
  input  logic                 rst_ni,
  input  logic  [NumPorts-1:0] req_i,
  input  logic  [NumPorts-1:0] we_i,
  input  addr_t [NumPorts-1:0] addr_i,
  input  data_t [NumPorts-1:0] wdata_i,
  input  be_t   [NumPorts-1:0] be_i,
  output data_t [NumPorts-1:0] rdata_o
);

  // ---------------------------------------------------------------------------
  // Parameter checks
  // ---------------------------------------------------------------------------
  if (NumPorts != 1)   begin : gen_err_ports  $error("tc_sram_wrapper(ASAP7): only NumPorts=1 is supported");  end
  if (Latency  != 1)   begin : gen_err_lat    $error("tc_sram_wrapper(ASAP7): only Latency=1 is supported");   end
  if (DataWidth != 64) begin : gen_err_width  $error("tc_sram_wrapper(ASAP7): only DataWidth=64 is supported"); end
  if (ByteWidth != 8)  begin : gen_err_byte   $error("tc_sram_wrapper(ASAP7): only ByteWidth=8 is supported");  end

  // byte enables -> per-bit write mask
  logic [63:0] wmask, rdata_mem, rdata_q;
  for (genvar b = 0; b < 8; b++) begin : gen_wmask
    assign wmask[b*8 +: 8] = {8{be_i[0][b]}};
  end

  // ---------------------------------------------------------------------------
  // Macro selection
  // ---------------------------------------------------------------------------
  if (NumWords == 256) begin : gen_256x64
    fakeram7_256x64_wm i_macro (
      .clk      (clk_i),
      .ce_in    (req_i[0]),
      .we_in    (we_i[0]),
      .addr_in  (addr_i[0][7:0]),
      .wd_in    (wdata_i[0]),
      .w_mask_in(wmask),
      .rd_out   (rdata_mem)
    );
  end else if (NumWords == 64) begin : gen_64x64
    fakeram7_64x64_wm i_macro (
      .clk      (clk_i),
      .ce_in    (req_i[0]),
      .we_in    (we_i[0]),
      .addr_in  (addr_i[0][5:0]),
      .wd_in    (wdata_i[0]),
      .w_mask_in(wmask),
      .rd_out   (rdata_mem)
    );
  end else begin : gen_flops
`ifdef ASAP7_SRAM_ALLOW_FLOPS
    logic [63:0] mem_q [NumWords];
    always_ff @(posedge clk_i) begin
      if (req_i[0]) begin
        if (we_i[0]) begin
          for (int i = 0; i < 64; i++) if (wmask[i]) mem_q[addr_i[0]][i] <= wdata_i[0][i];
        end else begin
          rdata_mem <= mem_q[addr_i[0]];
        end
      end
    end
`else
    $error("tc_sram_wrapper(ASAP7): no ASAP7 SRAM macro for this depth. Generate one (scripts/tools/gen_sram_macros.sh) or define ASAP7_SRAM_ALLOW_FLOPS.");
`endif
  end

  // ---------------------------------------------------------------------------
  // Read-data hold
  // ---------------------------------------------------------------------------
  if (HoldRdata) begin : gen_hold
    logic read_q;
    always_ff @(posedge clk_i or negedge rst_ni) begin
      if (!rst_ni) read_q <= 1'b0;
      else         read_q <= req_i[0] & ~we_i[0];
    end
    // data hold register: no reset, so it maps to plain DFFs (ASAP7 has only
    // one async-reset flop, DFFASRHQNx1)
    always_ff @(posedge clk_i) begin
      if (read_q) rdata_q <= rdata_mem;
    end
    assign rdata_o[0] = read_q ? rdata_mem : rdata_q;
  end else begin : gen_nohold
    assign rdata_o[0] = rdata_mem;
  end

endmodule : tc_sram_wrapper
