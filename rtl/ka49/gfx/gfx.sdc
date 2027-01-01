# The pixel clock is asynchronous to all others. Quartus derives its power-up
# rate, 95 MHz, the one the scaler sees; pix_direct is the fastest rate of
# direct video, when the scaler's output is unused.
set pix_clk [get_clocks -nowarn {*|pixclk|u|pll_i|*divclk}]
if {[get_collection_size $pix_clk] > 0} {
	set pix_pin [get_pins -compatibility_mode {*|pixclk|u|pll_i|*|counter[0].output_counter|divclk}]
	create_clock -add -name pix_direct -period 7.644 $pix_pin
	set pix_all [get_clocks {pix_direct *|pixclk|u|pll_i|*divclk}]
	set_clock_groups -exclusive -group $pix_clk -group [get_clocks pix_direct]
	set_clock_groups -asynchronous -group $pix_all -group [remove_from_collection [all_clocks] $pix_all]
	set_false_path -from [get_clocks pix_direct] -to [get_keepers {*ascal:ascal|*}]
} else {
	post_message -type warning "gfx.sdc: pixel clock not found"
}
