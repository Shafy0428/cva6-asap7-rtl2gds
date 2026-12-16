#-----------------------------------------------------------
# SDC for cva6_pd_top (CVA6 cv32a6_imac_sv32) on ASAP7
# Units: time in ps, capacitance in fF
#-----------------------------------------------------------

set_units -time ps -capacitance fF

#-----------------------------------------------------------
# Values
#-----------------------------------------------------------
set CLK_PERIOD  1250     ;# 1250 ps = 800 MHz
set IO_DELAY    375      ;# 30% of the clock period
set CLK_UNCERT  63       ;# 5% of the clock period

#-----------------------------------------------------------
# Clock
#-----------------------------------------------------------
create_clock -name main_clk -period $CLK_PERIOD [get_ports clk_i]
set_clock_uncertainty $CLK_UNCERT [get_clocks main_clk]
set_clock_transition  30          [get_clocks main_clk]

#-----------------------------------------------------------
# Reset
#-----------------------------------------------------------
set_input_delay $IO_DELAY -clock main_clk [get_ports rst_ni]

#-----------------------------------------------------------
# Interrupts and debug request
# These come from outside without a clock relation,
# so they are not timed (false path).
#-----------------------------------------------------------
set_input_delay $IO_DELAY -clock main_clk [get_ports {irq_i[*] ipi_i time_irq_i debug_req_i}]
set_false_path -from [get_ports {irq_i[*] ipi_i time_irq_i debug_req_i}]

#-----------------------------------------------------------
# Boot address and hart id
# These are fixed values, so they are not timed (false path).
#-----------------------------------------------------------
set_input_delay $IO_DELAY -clock main_clk [get_ports {boot_addr_i[*] hart_id_i[*]}]
set_false_path -from [get_ports {boot_addr_i[*] hart_id_i[*]}]

#-----------------------------------------------------------
# AXI inputs
#-----------------------------------------------------------
set_input_delay $IO_DELAY -clock main_clk [get_ports m_axi_awready]
set_input_delay $IO_DELAY -clock main_clk [get_ports m_axi_wready]
set_input_delay $IO_DELAY -clock main_clk [get_ports m_axi_bid*]
set_input_delay $IO_DELAY -clock main_clk [get_ports m_axi_bresp*]
set_input_delay $IO_DELAY -clock main_clk [get_ports m_axi_buser*]
set_input_delay $IO_DELAY -clock main_clk [get_ports m_axi_bvalid]
set_input_delay $IO_DELAY -clock main_clk [get_ports m_axi_arready]
set_input_delay $IO_DELAY -clock main_clk [get_ports m_axi_rid*]
set_input_delay $IO_DELAY -clock main_clk [get_ports m_axi_rdata*]
set_input_delay $IO_DELAY -clock main_clk [get_ports m_axi_rresp*]
set_input_delay $IO_DELAY -clock main_clk [get_ports m_axi_rlast]
set_input_delay $IO_DELAY -clock main_clk [get_ports m_axi_ruser*]
set_input_delay $IO_DELAY -clock main_clk [get_ports m_axi_rvalid]

#-----------------------------------------------------------
# Outputs (all outputs of the top are AXI signals)
#-----------------------------------------------------------
set_output_delay $IO_DELAY -clock main_clk [all_outputs]

#-----------------------------------------------------------
# Input transition and output load
#-----------------------------------------------------------
set_input_transition 40 [remove_from_collection [all_inputs] [get_ports clk_i]]
set_load 3 [all_outputs]

#-----------------------------------------------------------
# Design rules
#-----------------------------------------------------------
set_max_transition 250 [current_design]
set_max_fanout     32  [current_design]
