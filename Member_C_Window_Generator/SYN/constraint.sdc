# Unit synthesis TEMPLATE, not official top-level SDC.
create_clock -name clk -period $::env(CLK_PERIOD) [get_ports clk]
# Add the same chosen I/O delays, loads and uncertainty for all versions.
# Copy the applicable settings from the official environment before comparing.
