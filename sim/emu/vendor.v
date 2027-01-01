// The vendor blocks emu uses. PLL outputs come from the bench's clocks (SIM);
// for lint they are the reference.
`default_nettype none
module altera_pll #(
	parameter fractional_vco_multiplier = "", reference_clock_frequency = "", operation_mode = "", pll_type = "", pll_subtype = "",
	parameter number_of_clocks = 1, pll_fractional_cout = 0, pll_dsm_out_sel = "",
	parameter output_clock_frequency0 = "", phase_shift0 = "", duty_cycle0 = 50, output_clock_frequency1 = "", phase_shift1 = "", duty_cycle1 = 50,
	parameter output_clock_frequency2 = "", phase_shift2 = "", duty_cycle2 = 50, output_clock_frequency3 = "", phase_shift3 = "", duty_cycle3 = 50,
	parameter output_clock_frequency4 = "", phase_shift4 = "", duty_cycle4 = 50, output_clock_frequency5 = "", phase_shift5 = "", duty_cycle5 = 50,
	parameter output_clock_frequency6 = "", phase_shift6 = "", duty_cycle6 = 50, output_clock_frequency7 = "", phase_shift7 = "", duty_cycle7 = 50,
	parameter output_clock_frequency8 = "", phase_shift8 = "", duty_cycle8 = 50, output_clock_frequency9 = "", phase_shift9 = "", duty_cycle9 = 50,
	parameter output_clock_frequency10 = "", phase_shift10 = "", duty_cycle10 = 50, output_clock_frequency11 = "", phase_shift11 = "", duty_cycle11 = 50,
	parameter output_clock_frequency12 = "", phase_shift12 = "", duty_cycle12 = 50, output_clock_frequency13 = "", phase_shift13 = "", duty_cycle13 = 50,
	parameter output_clock_frequency14 = "", phase_shift14 = "", duty_cycle14 = 50, output_clock_frequency15 = "", phase_shift15 = "", duty_cycle15 = 50,
	parameter output_clock_frequency16 = "", phase_shift16 = "", duty_cycle16 = 50, output_clock_frequency17 = "", phase_shift17 = "", duty_cycle17 = 50,
	parameter m_cnt_hi_div = 0, m_cnt_lo_div = 0, n_cnt_hi_div = 0, n_cnt_lo_div = 0, m_cnt_bypass_en = "", n_cnt_bypass_en = "",
	parameter m_cnt_odd_div_duty_en = "", n_cnt_odd_div_duty_en = "", c_cnt_hi_div0 = 0, c_cnt_lo_div0 = 0, c_cnt_prst0 = 0,
	parameter c_cnt_ph_mux_prst0 = 0, c_cnt_in_src0 = "", c_cnt_bypass_en0 = "", c_cnt_odd_div_duty_en0 = "", pll_vco_div = 0,
	parameter pll_cp_current = 0, pll_bwctrl = 0, pll_output_clk_frequency = "", pll_fractional_division = "", mimic_fbclk_type = "",
	parameter pll_fbclk_mux_1 = "", pll_fbclk_mux_2 = "", pll_m_cnt_in_src = "", pll_slf_rst = ""
) (
	input  wire                        rst, refclk, fbclk,
	output wire [number_of_clocks-1:0] outclk,
	output wire                        locked, fboutclk,
	input  wire                 [63:0] reconfig_to_pll,
	output wire                 [63:0] reconfig_from_pll
);
	assign fboutclk = 1'b0, reconfig_from_pll = 64'd0;
`ifdef SIM
	generate if (number_of_clocks == 2) begin : g_sys
		assign outclk = {tb_emu.clk100, tb_emu.clk50}, locked = tb_emu.locked;
	end else begin : g_pix
		assign outclk = tb_emu.clk_pix, locked = 1'b1;
	end endgenerate
`else
	assign outclk = {number_of_clocks{refclk}}, locked = !rst;
`endif
endmodule

module altddio_out #(
	parameter extend_oe_disable = "", intended_device_family = "", invert_output = "", lpm_hint = "", lpm_type = "", oe_reg = "",
	parameter power_up_high = "", width = 1
) (
	input  wire [width-1:0] datain_h, datain_l,
	input  wire             outclock, aclr, aset, oe, outclocken, sclr, sset,
	output wire [width-1:0] dataout
);
	assign dataout = outclock ? datain_h : datain_l;
endmodule

module pll_cfg_hdmi (
	input  wire        mgmt_clk, mgmt_reset, mgmt_write,
	output wire        mgmt_waitrequest,
	input  wire  [5:0] mgmt_address,
	input  wire [31:0] mgmt_writedata,
	output wire [63:0] reconfig_to_pll,
	input  wire [63:0] reconfig_from_pll
);
	assign mgmt_waitrequest = 1'b0, reconfig_to_pll = 64'd0;
endmodule

// one clock, port A writes, port B reads
module altsyncram #(
	parameter operation_mode = "", width_a = 1, widthad_a = 1, numwords_a = 1, width_b = 1, widthad_b = 1, numwords_b = 1,
	parameter address_aclr_b = "", address_reg_b = "", outdata_aclr_b = "", outdata_reg_b = "",
	parameter clock_enable_input_a = "", clock_enable_input_b = "", clock_enable_output_b = "",
	parameter read_during_write_mode_mixed_ports = "DONT_CARE", power_up_uninitialized = "", ram_block_type = "",
	parameter width_byteena_a = 1, intended_device_family = "", lpm_type = "", init_file = "", outdata_reg_a = ""
) (
	input  wire                 clock0, clock1, clocken0, clocken1, clocken2, clocken3, aclr0, aclr1,
	input  wire                 addressstall_a, addressstall_b, byteena_a, byteena_b,
	input  wire                 wren_a, wren_b, rden_a, rden_b,
	input  wire [widthad_a-1:0] address_a,
	input  wire [widthad_b-1:0] address_b,
	input  wire   [width_a-1:0] data_a,
	input  wire   [width_b-1:0] data_b,
	output wire   [width_a-1:0] q_a,
	output reg    [width_b-1:0] q_b,
	output wire           [2:0] eccstatus
);
	reg [width_a-1:0] mem [0:numwords_a-1];
	assign eccstatus = 3'd0;
	// a ROM: port A, one clock, filled from its .mif (lines "address : word;")
	generate if (operation_mode == "ROM") begin : rom
		reg [width_a-1:0] q;
		integer f, n, a, d;
		string line;
		initial begin
			f = $fopen(init_file, "r"); n = 0;
			if (f == 0) $fatal(1, "no %s", init_file);
			while ($fgets(line, f) != 0) if ($sscanf(line, "%h : %h;", a, d) == 2) begin mem[a] = d[width_a-1:0]; n = n + 1; end
			if (n != numwords_a) $fatal(1, "%s: %0d words", init_file, n);
			$fclose(f);
		end
		always @(posedge clock0) if (clocken0) q <= mem[address_a];
		assign q_a = q;
	end else assign q_a = 0; endgenerate
	always @(posedge clock0) begin
		if (wren_a) mem[address_a] <= data_a;
		q_b <= read_during_write_mode_mixed_ports == "DONT_CARE" && wren_a && address_a == address_b ? ~mem[address_b] : mem[address_b];
	end
endmodule
`default_nettype wire
