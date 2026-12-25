set mode $::env(MODE)
set period $::env(PERIOD)

read_liberty technology/Nangate45.lib
read_verilog results/synthesis/$mode.v
link_design pipeline_core

create_clock -name core_clk -period $period [get_ports clk]

set_input_delay -clock core_clk -max 0.2 [get_ports {instruction* mem_data* mem_fault reset}]
set_input_delay -clock core_clk -min 0.0 [get_ports {instruction* mem_data* mem_fault reset}]

set_output_delay -clock core_clk -max 0.2 [all_outputs]
set_output_delay -clock core_clk -min 0.0 [all_outputs]

set_input_transition 0.05 [get_ports {instruction* mem_data* mem_fault reset}]
set_load 5.0 [all_outputs]

# Setup and hold timing
report_checks -path_delay max -digits 4
report_checks -path_delay min -digits 4

# Register to register timing
report_checks -from [all_registers] -to [all_registers] -path_delay max -digits 4

check_setup

exit