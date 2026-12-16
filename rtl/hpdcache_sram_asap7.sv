// =============================================================================
// HPDcache SRAM cuts bound to ASAP7 fakeram macros
// -----------------------------------------------------------------------------
// Replaces core/cache_subsystem/hpdcache/rtl/src/common/macros/behav/
//   hpdcache_sram_1rw.sv, hpdcache_sram_wbyteenable_1rw.sv, hpdcache_sram_wmask_1rw.sv
// (behavioural arrays that would otherwise synthesize to flip-flops).
// Same idea as upstream's rtl/syn/srams/fakeram45/ wrappers.
//
// Geometry -> macro (W = NDATA*DATA_SIZE bits per word):
//   DEPTH  64            -> ceil(W/64) x fakeram7_64x64_wm
//   DEPTH 256, W <= 32   ->      1     x fakeram7_256x32_wm
//   DEPTH 256            -> ceil(W/64) x fakeram7_256x64_wm
//   DEPTH 512            -> ceil(W/64) x fakeram7_512x64_wm
// cv32a6_imac_sv32 uses 256 x 26 (tags, 8x) and 512 x 128 (data, 4x).
// Any other depth is an elaboration error (define ASAP7_SRAM_ALLOW_FLOPS to
// accept a flop array instead).
//
// Read data is held after a read, like the behavioural model (HoldRdata).
// =============================================================================

// -----------------------------------------------------------------------------
// Core: word-wide write mask, tiles macros across the width
// -----------------------------------------------------------------------------
module hpdcache_sram_asap7_core #(
    parameter int unsigned DEPTH     = 256,
    parameter int unsigned WIDTH     = 64,
    parameter bit          HoldRdata = 1'b1
) (
    input  logic                     clk,
    input  logic                     rst_n,
    input  logic                     cs,
    input  logic                     we,
    input  logic [$clog2(DEPTH)-1:0] addr,
    input  logic [WIDTH-1:0]         wdata,
    input  logic [WIDTH-1:0]         wmask,
    output logic [WIDTH-1:0]         rdata
);
  localparam int unsigned AW     = $clog2(DEPTH);
  localparam int unsigned MW     = (DEPTH == 256 && WIDTH <= 32) ? 32 : 64;   // macro width
  localparam int unsigned NCUT   = (WIDTH + MW - 1) / MW;
  localparam int unsigned PADW   = NCUT * MW;

  logic [PADW-1:0] wdata_p, wmask_p, rdata_mem, rdata_q;
  assign wdata_p = PADW'(wdata);
  assign wmask_p = PADW'(wmask);

  for (genvar c = 0; c < NCUT; c++) begin : gen_cut
    if (DEPTH == 64) begin : gen_64x64
      fakeram7_64x64_wm i_macro (
        .clk(clk), .ce_in(cs), .we_in(we), .addr_in(addr),
        .wd_in(wdata_p[c*MW +: MW]), .w_mask_in(wmask_p[c*MW +: MW]), .rd_out(rdata_mem[c*MW +: MW]));
    end else if (DEPTH == 256 && MW == 32) begin : gen_256x32
      fakeram7_256x32_wm i_macro (
        .clk(clk), .ce_in(cs), .we_in(we), .addr_in(addr),
        .wd_in(wdata_p[c*MW +: MW]), .w_mask_in(wmask_p[c*MW +: MW]), .rd_out(rdata_mem[c*MW +: MW]));
    end else if (DEPTH == 256) begin : gen_256x64
      fakeram7_256x64_wm i_macro (
        .clk(clk), .ce_in(cs), .we_in(we), .addr_in(addr),
        .wd_in(wdata_p[c*MW +: MW]), .w_mask_in(wmask_p[c*MW +: MW]), .rd_out(rdata_mem[c*MW +: MW]));
    end else if (DEPTH == 512) begin : gen_512x64
      fakeram7_512x64_wm i_macro (
        .clk(clk), .ce_in(cs), .we_in(we), .addr_in(addr),
        .wd_in(wdata_p[c*MW +: MW]), .w_mask_in(wmask_p[c*MW +: MW]), .rd_out(rdata_mem[c*MW +: MW]));
    end else begin : gen_flops
`ifdef ASAP7_SRAM_ALLOW_FLOPS
      logic [MW-1:0] mem_q [DEPTH];
      always_ff @(posedge clk) begin
        if (cs) begin
          if (we) begin
            for (int i = 0; i < MW; i++) if (wmask_p[c*MW+i]) mem_q[addr][i] <= wdata_p[c*MW+i];
          end else begin
            rdata_mem[c*MW +: MW] <= mem_q[addr];
          end
        end
      end
`else
      $error("hpdcache_sram (ASAP7): no ASAP7 SRAM macro for DEPTH=%0d. Generate one or define ASAP7_SRAM_ALLOW_FLOPS.", DEPTH);
`endif
    end
  end

  if (HoldRdata) begin : gen_hold
    logic read_q;
    always_ff @(posedge clk or negedge rst_n) begin
      if (!rst_n) read_q <= 1'b0;
      else        read_q <= cs & ~we;
    end
    always_ff @(posedge clk) begin
      if (read_q) rdata_q <= rdata_mem;
    end
    assign rdata = read_q ? rdata_mem[WIDTH-1:0] : rdata_q[WIDTH-1:0];
  end else begin : gen_nohold
    assign rdata = rdata_mem[WIDTH-1:0];
  end
endmodule : hpdcache_sram_asap7_core

// -----------------------------------------------------------------------------
// hpdcache_sram_1rw : no write mask
// -----------------------------------------------------------------------------
module hpdcache_sram_1rw
#(
    parameter int unsigned ADDR_SIZE = 0,
    parameter int unsigned DATA_SIZE = 0,
    parameter int unsigned DEPTH = 2**ADDR_SIZE,
    parameter int unsigned NDATA = 1
)
(
    input  logic                          clk,
    input  logic                          rst_n,
    input  logic                          cs,
    input  logic                          we,
    input  logic [ADDR_SIZE-1:0]          addr,
    input  logic [NDATA-1:0][DATA_SIZE-1:0] wdata,
    output logic [NDATA-1:0][DATA_SIZE-1:0] rdata
);
  hpdcache_sram_asap7_core #(.DEPTH(DEPTH), .WIDTH(NDATA*DATA_SIZE)) i_core (
    .clk, .rst_n, .cs, .we, .addr,
    .wdata(wdata), .wmask({NDATA*DATA_SIZE{1'b1}}), .rdata(rdata));
endmodule : hpdcache_sram_1rw

// -----------------------------------------------------------------------------
// hpdcache_sram_wbyteenable_1rw : byte enables
// -----------------------------------------------------------------------------
module hpdcache_sram_wbyteenable_1rw
#(
    parameter int unsigned ADDR_SIZE = 0,
    parameter int unsigned DATA_SIZE = 0,
    parameter int unsigned DEPTH = 2**ADDR_SIZE,
    parameter int unsigned NDATA = 1
)
(
    input  logic                              clk,
    input  logic                              rst_n,
    input  logic                              cs,
    input  logic                              we,
    input  logic [ADDR_SIZE-1:0]              addr,
    input  logic [NDATA-1:0][DATA_SIZE-1:0]   wdata,
    input  logic [NDATA-1:0][DATA_SIZE/8-1:0] wbyteenable,
    output logic [NDATA-1:0][DATA_SIZE-1:0]   rdata
);
  logic [NDATA*DATA_SIZE-1:0] wmask;
  for (genvar b = 0; b < NDATA*DATA_SIZE/8; b++) begin : gen_mask
    assign wmask[b*8 +: 8] = {8{wbyteenable[b/(DATA_SIZE/8)][b%(DATA_SIZE/8)]}};
  end
  hpdcache_sram_asap7_core #(.DEPTH(DEPTH), .WIDTH(NDATA*DATA_SIZE)) i_core (
    .clk, .rst_n, .cs, .we, .addr, .wdata(wdata), .wmask(wmask), .rdata(rdata));
endmodule : hpdcache_sram_wbyteenable_1rw

// -----------------------------------------------------------------------------
// hpdcache_sram_wmask_1rw : bit write mask
// -----------------------------------------------------------------------------
module hpdcache_sram_wmask_1rw
#(
    parameter int unsigned ADDR_SIZE = 0,
    parameter int unsigned DATA_SIZE = 0,
    parameter int unsigned DEPTH = 2**ADDR_SIZE,
    parameter int unsigned NDATA = 1
)
(
    input  logic                            clk,
    input  logic                            rst_n,
    input  logic                            cs,
    input  logic                            we,
    input  logic [ADDR_SIZE-1:0]            addr,
    input  logic [NDATA-1:0][DATA_SIZE-1:0] wdata,
    input  logic [NDATA-1:0][DATA_SIZE-1:0] wmask,
    output logic [NDATA-1:0][DATA_SIZE-1:0] rdata
);
  hpdcache_sram_asap7_core #(.DEPTH(DEPTH), .WIDTH(NDATA*DATA_SIZE)) i_core (
    .clk, .rst_n, .cs, .we, .addr, .wdata(wdata), .wmask(wmask), .rdata(rdata));
endmodule : hpdcache_sram_wmask_1rw
