# =============================================================================
# syn_cva6_multiVt.tcl -- Genus synthesis of CVA6 (cv32a6_imac_sv32) on ASAP7, SS corner (0.63 V, 100 C)
#
# HOW TO RUN (all paths in this script are full paths under /home/user_56/Saifur_Rahman/cva6_32):
#   cd /home/user_56/Saifur_Rahman/cva6_32
#   genus -files /home/user_56/Saifur_Rahman/cva6_32/scripts/syn_cva6_multiVt.tcl -log /home/user_56/Saifur_Rahman/cva6_32/work/syn/genus
#
# This one file does synthesis only. Floorplan, power, placement, CTS and
# routing are done by hand in Innovus afterwards.
#
# FILES IT READS (all under /home/user_56/Saifur_Rahman/cva6_32):
#   rtl/                       222 RTL files (+ header files they include)
#   constraints/cva6_32_asap7.sdc clock and I/O constraints (period = 1000 ps)
#   lib/                       5 ASAP7 RVT SS .lib + 5 ASAP7 SLVT SS .lib (multi-Vt) + 4 fakeram SS .lib
#   pdk/techlef_fixed/         asap7_tech_4x_201209.lef (copy with lines 279/444 made explicit END/SIDE)
#   pdk/LEF/                   asap7sc7p5t_28_R_4x_220121a.lef + asap7sc7p5t_28_SL_4x_220121a.lef + 4 fakeram *_4x.lef
#   pdk/qrc/                   qrcTechFile_typ03_scaled4xV06
#
# FILES IT WRITES:
#   work/syn/cva6_pd_top.syn.v     gate-level netlist   -> Innovus import
#   work/syn/cva6_pd_top.syn.sdc   constraints          -> Innovus import
#   work/syn/rpt/*.rpt             reports
#   work/lec/rtl2gate.do           Conformal LEC dofile
#
# To change the clock period: edit CLK_PERIOD in constraints/cva6_32_asap7.sdc
# =============================================================================

# ---- 0. Is the project where this script expects it? ------------------------
if {![file exists /home/user_56/Saifur_Rahman/cva6_32/rtl/cva6_pd_top.sv]} {
  puts "ERROR: /home/user_56/Saifur_Rahman/cva6_32/rtl/cva6_pd_top.sv not found -- check the project path"
  quit
}
file mkdir /home/user_56/Saifur_Rahman/cva6_32/work/syn/rpt /home/user_56/Saifur_Rahman/cva6_32/work/syn/fv /home/user_56/Saifur_Rahman/cva6_32/work/lec

set DESIGN cva6_pd_top
set_db information_level 7
set_db max_cpus_per_server 8
set_db verification_directory /home/user_56/Saifur_Rahman/cva6_32/work/syn/fv

# ---- 1. Libraries ------------------------------------------------------------
# ASAP7 standard cells come FIRST: the first library sets the units (ps, fF).
# Multi-Vt: RVT (low leakage) + SLVT (fast). Genus may use either cell type.
set STD_LIBS {
  /home/user_56/Saifur_Rahman/cva6_32/lib/asap7sc7p5t_AO_RVT_SS_nldm_211120.lib
  /home/user_56/Saifur_Rahman/cva6_32/lib/asap7sc7p5t_INVBUF_RVT_SS_nldm_220122.lib
  /home/user_56/Saifur_Rahman/cva6_32/lib/asap7sc7p5t_OA_RVT_SS_nldm_211120.lib
  /home/user_56/Saifur_Rahman/cva6_32/lib/asap7sc7p5t_SEQ_RVT_SS_nldm_220123.lib
  /home/user_56/Saifur_Rahman/cva6_32/lib/asap7sc7p5t_SIMPLE_RVT_SS_nldm_211120.lib
  /home/user_56/Saifur_Rahman/cva6_32/lib/asap7sc7p5t_AO_SLVT_SS_nldm_211120.lib
  /home/user_56/Saifur_Rahman/cva6_32/lib/asap7sc7p5t_INVBUF_SLVT_SS_nldm_220122.lib
  /home/user_56/Saifur_Rahman/cva6_32/lib/asap7sc7p5t_OA_SLVT_SS_nldm_211120.lib
  /home/user_56/Saifur_Rahman/cva6_32/lib/asap7sc7p5t_SEQ_SLVT_SS_nldm_220123.lib
  /home/user_56/Saifur_Rahman/cva6_32/lib/asap7sc7p5t_SIMPLE_SLVT_SS_nldm_211120.lib
}
set MACRO_LIBS {
  /home/user_56/Saifur_Rahman/cva6_32/lib/fakeram7_256x64_wm_SS.lib
  /home/user_56/Saifur_Rahman/cva6_32/lib/fakeram7_256x32_wm_SS.lib
  /home/user_56/Saifur_Rahman/cva6_32/lib/fakeram7_512x64_wm_SS.lib
  /home/user_56/Saifur_Rahman/cva6_32/lib/fakeram7_64x64_wm_SS.lib
}
set LEFS {
  /home/user_56/Saifur_Rahman/cva6_32/pdk/techlef_fixed/asap7_tech_4x_201209.lef
  /home/user_56/Saifur_Rahman/cva6_32/pdk/LEF/asap7sc7p5t_28_R_4x_220121a.lef
  /home/user_56/Saifur_Rahman/cva6_32/pdk/LEF/asap7sc7p5t_28_SL_4x_220121a.lef
  /home/user_56/Saifur_Rahman/cva6_32/pdk/LEF/fakeram7_256x64_wm_4x.lef
  /home/user_56/Saifur_Rahman/cva6_32/pdk/LEF/fakeram7_256x32_wm_4x.lef
  /home/user_56/Saifur_Rahman/cva6_32/pdk/LEF/fakeram7_512x64_wm_4x.lef
  /home/user_56/Saifur_Rahman/cva6_32/pdk/LEF/fakeram7_64x64_wm_4x.lef
}
set QRC /home/user_56/Saifur_Rahman/cva6_32/pdk/qrc/qrcTechFile_typ03_scaled4xV06

# stop early, with a clear message, if any input file is missing
set missing 0
foreach f [concat $STD_LIBS $MACRO_LIBS $LEFS [list $QRC /home/user_56/Saifur_Rahman/cva6_32/constraints/cva6_32_asap7.sdc]] {
  if {![file exists $f]} { puts "MISSING: $f"; incr missing }
}
if {$missing} { puts "ERROR: $missing input file(s) missing -- see MISSING lines above"; quit }

set_db library     [concat $STD_LIBS $MACRO_LIBS]
set_db lef_library $LEFS
set_db qrc_tech_file $QRC
set_db interconnect_mode ple

# Cells synthesis must not use (.avoid):
#   TAPCELL/DECAP/FILLER  physical-only cells
#   *xp* *x1p*            fractional-drive cells (weak, hard to place and route)
#   SDF*                  scan flops (no scan/DFT in this flow)
#   ICG*                  clock-gating cells (no clock gating in this flow)
foreach pat {TAPCELL* DECAP* FILLER* *xp* *x1p* SDF* ICG*} {
  set cells [get_db lib_cells -if ".base_name == $pat"]
  puts "avoid $pat : [llength $cells] lib cells"
  if {[llength $cells]} { set_db $cells .avoid true }
}

# ---- 2. Read the RTL ---------------------------------------------------------
# Compile order matters: packages first. Header (.svh) files are not listed;
# they are found through the search path (/home/user_56/Saifur_Rahman/cva6_32/rtl/, which also reaches
# /home/user_56/Saifur_Rahman/cva6_32/rtl/common_cells/registers.svh and /home/user_56/Saifur_Rahman/cva6_32/rtl/axi/typedef.svh).
set RTL_FILES {
  /home/user_56/Saifur_Rahman/cva6_32/rtl/fpnew_pkg.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/config_pkg.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cv32a6_imac_sv32_config_pkg.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/riscv_pkg.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/ariane_pkg.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/axi_pkg.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/wt_cache_pkg.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/std_cache_pkg.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/build_config_pkg.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/aes_pkg.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/triggers_pkg.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cvxif_instr_pkg.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cf_math_pkg.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hwpf_stride_pkg.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/prim_secded_pkg.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/dummy_l15_pkg.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_pkg.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/SyncDpRam.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/AsyncDpRam.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/AsyncThreePortRam.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/SyncThreePortRam.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/SyncDpRam_ind_r_w.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/fpnew_cast_multi.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/fpnew_classifier.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/gated_clk_cell.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/pa_fdsu_ctrl.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/pa_fdsu_ff1.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/pa_fdsu_pack_single.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/pa_fdsu_prepare.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/pa_fdsu_round_single.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/pa_fdsu_special.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/pa_fdsu_srt_single.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/pa_fdsu_top.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/pa_fpu_dp.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/pa_fpu_frbus.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/pa_fpu_src_type.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/ct_vfdsu_ctrl.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/ct_vfdsu_double.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/ct_vfdsu_ff1.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/ct_vfdsu_pack.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/ct_vfdsu_prepare.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/ct_vfdsu_round.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/ct_vfdsu_scalar_dp.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/ct_vfdsu_srt_radix16_bound_table.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/ct_vfdsu_srt_radix16_with_sqrt.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/ct_vfdsu_srt.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/ct_vfdsu_top.v
  /home/user_56/Saifur_Rahman/cva6_32/rtl/fpnew_divsqrt_th_32.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/fpnew_divsqrt_th_64_multi.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/fpnew_divsqrt_multi.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/fpnew_fma_multi.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/fpnew_fma.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/fpnew_noncomp.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/fpnew_opgroup_block.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/fpnew_opgroup_fmt_slice.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/fpnew_opgroup_multifmt_slice.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/fpnew_rounding.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/fpnew_top.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/defs_div_sqrt_mvp.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/control_mvp.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/div_sqrt_top_mvp.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/iteration_div_sqrt_mvp.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/norm_div_sqrt_mvp.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/nrbd_nrsc_mvp.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/preprocess_mvp.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cvxif_compressed_if_driver.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cvxif_issue_register_commit_if_driver.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cvxif_fu.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cvxif_example_coprocessor.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/instr_decoder.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/compressed_instr_decoder.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/copro_alu.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/fifo_v3.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/lfsr.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/lfsr_8bit.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/stream_arbiter.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/stream_arbiter_flushable.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/stream_mux.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/stream_demux.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/lzc.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/rr_arb_tree.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/shift_reg.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/unread.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/popcount.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/exp_backoff.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/counter.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/delta_counter.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cva6.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cva6_rvfi_probes.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/alu.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/alu_wrapper.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/aes.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/fpu_wrap.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/branch_unit.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/compressed_decoder.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/macro_decoder.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/controller.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/zcmt_decoder.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/csr_buffer.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/csr_regfile.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/trigger_module.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/decoder.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/ex_stage.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/instr_realign.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/id_stage.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/issue_read_operands.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/issue_stage.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/load_unit.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/load_store_unit.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/lsu_bypass.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/mult.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/multiplier.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/serdiv.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/perf_counters.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/ariane_regfile_ff.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/ariane_regfile_fpga.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/scoreboard.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/raw_checker.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/store_buffer.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/amo_buffer.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/store_unit.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/commit_stage.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/axi_shim.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cva6_accel_first_pass_decoder_stub.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/acc_dispatcher.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cva6_fifo_v3.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/btb.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/bht.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/bht2lvl.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/ras.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/instr_scan.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/instr_queue.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/frontend.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/wt_dcache_ctrl.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/wt_dcache_mem.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/wt_dcache_missunit.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/wt_dcache_wbuffer.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/wt_dcache.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cva6_icache.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/wt_cache_subsystem.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/wt_axi_adapter.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/tag_cmp.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/axi_adapter.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/miss_handler.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cache_ctrl.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cva6_icache_axi_wrapper.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/std_cache_subsystem.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/std_nbdcache.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_mem_req_read_arbiter.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_mem_req_write_arbiter.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_demux.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_lfsr.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_sync_buffer.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_fifo_reg.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_fifo_reg_initialized.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_fxarb.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_rrarb.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_mux.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_decoder.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_1hot_to_binary.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_prio_1hot_encoder.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_prio_bin_encoder.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_sram.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_sram_wbyteenable.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_sram_wmask.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_regbank_wbyteenable_1rw.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_regbank_wmask_1rw.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_data_downsize.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_data_upsize.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_data_resize.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hwpf_stride.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hwpf_stride_arb.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hwpf_stride_wrapper.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_amo.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_cmo.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_core_arbiter.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_ctrl.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_ctrl_pe.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_memctrl.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_cbuf.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_miss_handler.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_mshr.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_rtab.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_uncached.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_victim_plru.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_victim_random.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_victim_sel.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_wbuf.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_flush.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/prim_secded_36_29_dec.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/prim_secded_36_29_enc.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/prim_secded_39_32_dec.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/prim_secded_39_32_enc.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/prim_secded_55_48_dec.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/prim_secded_55_48_enc.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/prim_secded_72_64_dec.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/prim_secded_72_64_enc.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_mem_resp_demux.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_mem_to_axi_read.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_mem_to_axi_write.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cva6_hpdcache_subsystem.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cva6_hpdcache_subsystem_axi_arbiter.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cva6_hpdcache_if_adapter.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cva6_hpdcache_wrapper.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_sram_ecc_1rw.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_sram_wbyteenable_ecc_1rw.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_sram_wmask_ecc_1rw.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/pmp.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/pmp_entry.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/pmp_data_if.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/tc_sram_wrapper_cache_techno.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/tc_sram.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/sram.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/sram_cache.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cva6_mmu.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cva6_ptw.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cva6_tlb.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cva6_shared_tlb.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/tc_sram_wrapper_asap7.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/hpdcache_sram_asap7.sv
  /home/user_56/Saifur_Rahman/cva6_32/rtl/cva6_pd_top.sv
}
puts "Reading [llength $RTL_FILES] RTL files"

set_db init_hdl_search_path {/home/user_56/Saifur_Rahman/cva6_32/rtl}
set_db hdl_error_on_blackbox true       ;# a missing module stops the run
set_db hdl_track_filename_row_col true  ;# messages show file and line

# SYNTHESIS, COMMON_CELLS_ASSERTS_OFF, HPDCACHE_ASSERT_OFF switch off
# simulation-only code and assertions in the CVA6 sources.
read_hdl -language sv -define SYNTHESIS -define COMMON_CELLS_ASSERTS_OFF \
         -define HPDCACHE_ASSERT_OFF $RTL_FILES
elaborate $DESIGN
check_design -unresolved > /home/user_56/Saifur_Rahman/cva6_32/work/syn/rpt/check_design_unresolved.rpt

# Check 1: the 32 SRAM macros must be there
#   12 x fakeram7_256x64_wm (I$), 8 x 256x32 + 8 x 512x64 (D$), 4 x 64x64 (TLB)
set macros [get_db insts -if {.base_cell.name == fakeram7_*}]
puts "=== CHECK 1: [llength $macros] SRAM macros after elaboration (expected 32)"
set_db $macros .preserve true

# ---- 3. Constraints ----------------------------------------------------------
read_sdc /home/user_56/Saifur_Rahman/cva6_32/constraints/cva6_32_asap7.sdc
puts "=== CHECK 2: main_clk period = [get_db [get_clocks main_clk] .period] (should equal CLK_PERIOD in the SDC)"

# ---- 4. Synthesis options ----------------------------------------------------
set_db syn_generic_effort medium
set_db syn_map_effort     high
set_db syn_opt_effort     high
set_db auto_ungroup       none    ;# keep the hierarchy (easier floorplanning)

# Leakage optimization (multi-Vt): without this, Genus used SLVT for 97% of
# cells. In ASAP7 SS an SLVT cell leaks ~43x more than the same RVT cell, so we
# ask Genus to keep SLVT only where timing needs it and use RVT elsewhere.
# design_power_effort replaces the older leakage_power_effort (Genus TUI-32);
# accepted value 'high' was checked in Genus 25.1 before use.
set_db design_power_effort high

# path groups: timing is reported and optimised per group
foreach g {in2reg reg2out reg2reg in2out} { define_cost_group -name $g }
path_group -from [all_inputs]    -to [all_registers] -group in2reg  -name in2reg
path_group -from [all_registers] -to [all_outputs]   -group reg2out -name reg2out
path_group -from [all_registers] -to [all_registers] -group reg2reg -name reg2reg
path_group -from [all_inputs]    -to [all_outputs]   -group in2out  -name in2out

# ---- 5. Synthesis: generic -> map -> opt ------------------------------------
syn_generic
report_area   > /home/user_56/Saifur_Rahman/cva6_32/work/syn/rpt/area_generic.rpt
report_timing > /home/user_56/Saifur_Rahman/cva6_32/work/syn/rpt/timing_generic.rpt

syn_map
report_area   > /home/user_56/Saifur_Rahman/cva6_32/work/syn/rpt/area_map.rpt
report_timing > /home/user_56/Saifur_Rahman/cva6_32/work/syn/rpt/timing_map.rpt

syn_opt
report_area   > /home/user_56/Saifur_Rahman/cva6_32/work/syn/rpt/area_opt.rpt
report_timing > /home/user_56/Saifur_Rahman/cva6_32/work/syn/rpt/timing_opt.rpt

# ---- 6. Final reports --------------------------------------------------------
report_qor                            > /home/user_56/Saifur_Rahman/cva6_32/work/syn/rpt/qor.rpt
report_timing -max_paths 50 -nworst 1 > /home/user_56/Saifur_Rahman/cva6_32/work/syn/rpt/timing.rpt
report_timing -lint                   > /home/user_56/Saifur_Rahman/cva6_32/work/syn/rpt/timing_lint.rpt
report_area -depth 4                  > /home/user_56/Saifur_Rahman/cva6_32/work/syn/rpt/area.rpt
report_gates                          > /home/user_56/Saifur_Rahman/cva6_32/work/syn/rpt/gates.rpt
report_power -unit mW                  > /home/user_56/Saifur_Rahman/cva6_32/work/syn/rpt/power.rpt
report_power -by_hierarchy -unit mW    > /home/user_56/Saifur_Rahman/cva6_32/work/syn/rpt/power_hier.rpt
check_design -all                     > /home/user_56/Saifur_Rahman/cva6_32/work/syn/rpt/check_design.rpt
report_messages                       > /home/user_56/Saifur_Rahman/cva6_32/work/syn/rpt/messages.rpt

# ---- 7. Outputs for Innovus and LEC -----------------------------------------
write_hdl > /home/user_56/Saifur_Rahman/cva6_32/work/syn/$DESIGN.syn.v
write_sdc > /home/user_56/Saifur_Rahman/cva6_32/work/syn/$DESIGN.syn.sdc
# LEC dofile: -revised_design only (adding -golden_design gave CFM-113 before)
write_do_lec -revised_design /home/user_56/Saifur_Rahman/cva6_32/work/syn/$DESIGN.syn.v > /home/user_56/Saifur_Rahman/cva6_32/work/lec/rtl2gate.do

# Save the finished design so it can be reloaded later (read_db) for extra reports
write_db /home/user_56/Saifur_Rahman/cva6_32/work/syn/cva6_pd_top.syn.db

puts "=== Genus done. Netlist: /home/user_56/Saifur_Rahman/cva6_32/work/syn/$DESIGN.syn.v"
quit
