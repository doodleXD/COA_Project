
# Create a 50 MHz clock (period = 20.000 ns)
create_clock -name clk -period 20.000 [get_ports clk]

#  Reset Constraint
set_false_path -from [get_ports rst]

# Gives the signal 5ns to get from the pin to the first register.
set_input_delay -clock clk -max 5.000 [get_ports {a[*]}]
set_input_delay -clock clk -max 5.000 [get_ports {b[*]}]
set_input_delay -clock clk -min 0.000 [get_ports {a[*]}]
set_input_delay -clock clk -min 0.000 [get_ports {b[*]}]

# Output Delay Constraints (Relaxed for a 20ns clock)

set_output_delay -clock clk -max 5.000 [get_ports {product[*]}]
set_output_delay -clock clk -min 0.000 [get_ports {product[*]}]