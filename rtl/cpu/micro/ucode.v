/*
 * Copyright (c) 2021 Anders Magnusson (ragge@tethuvudet.se).
 * All rights reserved.
 *
 * Redistribution and use in source and binary forms, with or without
 * modification, are permitted provided that the following conditions
 * are met:
 * 1. Redistributions of source code must retain the above copyright
 *    notice, this list of conditions and the following disclaimer.
 * 2. Redistributions in binary form must reproduce the above copyright
 *    notice, this list of conditions and the following disclaimer in the
 *    documentation and/or other materials provided with the distribution.
 *
 * THIS SOFTWARE IS PROVIDED BY THE AUTHOR ``AS IS'' AND ANY EXPRESS OR
 * IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES
 * OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED.
 * IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR ANY DIRECT, INDIRECT,
 * INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT
 * NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
 * DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
 * THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
 * (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF
 * THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
 */


`timescale 1ns / 1ps
`default_nettype none

`define	IHASARGS	8
`define	IEMUL		9
`define	SETADDV		10
`define	USE8		11
`define	WBACK		12
`define	USE16		13

/* 16/19 nmatches psw bits */
`define	CCC		16
`define	CCV		17
`define	CCZ		18
`define	CCN		19

`define	MOVE2		20
`define	WBACK2		21
`define	SETCMPNZ	25
`define	SETNZ		26
`define	CLV		27
`define	CLC		28
`define	SETC		35
`define	SETV		36
`define	INTOV		29	/* integer overflow (V set) traps if PSL<IV> */
`define	FPDOK		14	/* may resume with PSL<FPD> set (no operand decode) */
/* 47-58 is step offset */

`define	DOHALT		63

module ucode(
	input			clk,

	/* instruction ROM: the opcode, <8> set for a two-byte (FD xx) one */
	input			i_enable,
	input [8:0]		i_opcode,

	output [8:0]		i_argoff,
	output			i_hasargs,
	output			i_emul,

	output			i_dohalt,

	output			i_wback,
	output			i_use8,
	output			i_use16,

	output			i_setcmpnz,
	output			i_setnz,
	output			i_clv,
	output			i_clc,
	output			i_setc,
	output			i_setv,
	output			i_intov,

	output			i_move2,
	output			i_wback2,

	output			i_fpdok,

	output [11:0]		i_stepoff,

	/* Microcode step ROM */
	input			s_enable,
	input [11:0]		s_stepoff,
	input			s_latch,	/* the step read moves on to execute */

	/* the step just read (its operands are selected from these) */
	output [3:0]		p_left,
	output [3:0]		p_right,
	output [15:0]		p_const,
	output [11:0]		p_addr,
	output			p_goto,
	output			p_cond,		/* a conditional goto */
	output [3:0]		p_dest,

	output [3:0]		s_left,
	output [3:0]		s_right,
	output [3:0]		s_op,

	output			s_eoi,
	output			s_zcond,
	output			s_nzcond,
	output			s_wback,
	output			s_savc,
	output			s_ncond,
	output			s_nncond,
	output			s_wback2,
	output			s_goto,
	output			s_savnz,
	output			s_rmem,
	output			s_wipr,
	output			s_wmem,
	output			s_wreg,
	output [3:0]		s_dest,
	output			s_savv,
	output			s_use8,
	output			s_use16,
	output			s_resopflt,
	output			s_phys,
	output [1:0]		s_size,
	output			s_wint,
	output			s_probe,
	output			s_xpush,
	output			s_cmsz,		/* ALU at the compatibility mode operand size */
	output			s_pushm,	/* push the registers of a mask (S_MM) */
	output			s_popm,		/* pop them */
	output			s_mmx,		/* with pushm/popm: mask bit n is Rn;
						   alone: the longword copy (S_MM) */

	output [15:0]		s_const,
	output [15:0]		s_addr,

	/* Argument ROM */
	input			a_enable,
	input [8:0]		a_argoff,

	output [2:0]		a_argcode,
	output [1:0]		a_argsz,
	output [2:0]		a_rargno,
	output 			a_wargno,

	output			a_emul,
	output			a_last,
	output			a_octa,		/* 16 bytes (octaword, H_floating) */
	output			a_fpu,		/* a floating operand: read into an FPU slot */
	output [2:0]		a_fmt,		/* its format: 0 F, 1 D, 2 G, 3 H */
	output [7:0]		a_arg
);

parameter	I_ROM_WIDTH = 64;
parameter	I_ROM_ADDRS = 512;
parameter	A_ROM_WIDTH = 64;
parameter	A_ROM_ADDRS = 512;
parameter	S_ROM_WIDTH = 72;
parameter	S_ROM_ADDRS = 4096;

	(* ramstyle = "M10K" *)
	reg [I_ROM_WIDTH-1:0] ucinsn_rom [I_ROM_ADDRS-1:0];
	reg [I_ROM_WIDTH-1:0] ucinsn_data;
`ifdef MISTER
	initial $readmemh("rtl/uc-insn.hex", ucinsn_rom, 0, I_ROM_ADDRS-1);
`else
	initial $readmemh("uc-insn.hex", ucinsn_rom, 0, I_ROM_ADDRS-1);
`endif

`ifdef VERILATOR
	reg [A_ROM_WIDTH-1:0] ucargs_rom [A_ROM_ADDRS-1:0];
	reg [A_ROM_WIDTH-1:0] ucargs_data;
`ifdef MISTER
	initial $readmemh("rtl/uc-args.hex", ucargs_rom, 0, A_ROM_ADDRS-1);
`else
	initial $readmemh("uc-args.hex", ucargs_rom, 0, A_ROM_ADDRS-1);
`endif
	always @(posedge clk)
		if (a_enable)
			ucargs_data <= ucargs_rom[a_argoff];
`else
	/* named outright: inferred, it ends up in logic. The low 24 bits. */
	wire [23:0] ucargs_data;
	altsyncram #(
		.operation_mode("ROM"), .width_a(24), .widthad_a(9), .numwords_a(512),
		.width_byteena_a(1), .init_file("rtl/uc-args.mif"), .outdata_reg_a("UNREGISTERED"),
		.ram_block_type("M10K"), .intended_device_family("Cyclone V"), .lpm_type("altsyncram")
	) ucargs_rom (
		.clock0(clk), .clocken0(a_enable), .address_a(a_argoff), .q_a(ucargs_data),
		.wren_a(1'b0), .data_a(24'd0), .rden_a(1'b1), .aclr0(1'b0), .aclr1(1'b0),
		.addressstall_a(1'b0), .addressstall_b(1'b0), .byteena_a(1'b1), .byteena_b(1'b1),
		.address_b(1'b1), .data_b(1'b1), .wren_b(1'b0), .rden_b(1'b1), .q_b(), .eccstatus(),
		.clock1(1'b1), .clocken1(1'b1), .clocken2(1'b1), .clocken3(1'b1));
`endif

	/*
	 * Step ROM in three parts, so that the unused quarter takes no memory:
	 * 0-2047, 2048-3071 and 3072-3199 each in block RAM, the rest 0.
	 */
	(* ramstyle = "M10K" *)
	reg [S_ROM_WIDTH-1:0] ucstep_lo [0:2047];
	(* ramstyle = "M10K" *)
	reg [S_ROM_WIDTH-1:0] ucstep_mid [0:1023];
	(* ramstyle = "M10K" *)
	reg [S_ROM_WIDTH-1:0] ucstep_hi [0:127];
	reg [S_ROM_WIDTH-1:0] lo_q, mid_q, hi_q;
	reg [1:0] s_part;
	reg s_hiv;			/* in the third part */
`ifdef MISTER
	initial $readmemh("rtl/uc-step-lo.hex", ucstep_lo, 0, 2047);
	initial $readmemh("rtl/uc-step-mid.hex", ucstep_mid, 0, 1023);
	initial $readmemh("rtl/uc-step-hi.hex", ucstep_hi, 0, 127);
`else
	initial $readmemh("uc-step-lo.hex", ucstep_lo, 0, 2047);
	initial $readmemh("uc-step-mid.hex", ucstep_mid, 0, 1023);
	initial $readmemh("uc-step-hi.hex", ucstep_hi, 0, 127);
`endif

	always @(posedge clk)
		if (i_enable)
			ucinsn_data <= ucinsn_rom[i_opcode];

	always @(posedge clk)
		if (s_enable) begin
			lo_q <= ucstep_lo[s_stepoff[10:0]];
			mid_q <= ucstep_mid[s_stepoff[9:0]];
			s_part <= s_stepoff[11:10];
			hi_q <= ucstep_hi[s_stepoff[6:0]];
			s_hiv <= ~|s_stepoff[9:7];
		end

	wire [S_ROM_WIDTH-1:0] ucstep_data = !s_part[1] ? lo_q : !s_part[0] ? mid_q :
	    s_hiv ? hi_q : {S_ROM_WIDTH{1'b0}};

	/*
	 * The step that executes. The ROM output register holds the next
	 * step (read while this one selects its operands), so that one step
	 * can select its operands while the one before it executes.
	 */
	reg [S_ROM_WIDTH-1:0] ex_data;
	always @(posedge clk)
		if (s_latch)
			ex_data <= ucstep_data;

	assign p_left = ucstep_data[11:8];
	assign p_right = ucstep_data[7:4];
	assign p_const = ucstep_data[71:56];
	assign p_addr = ucstep_data[51:40];
	assign p_goto = ucstep_data[23];
	assign p_cond = |{ ucstep_data[21:20], ucstep_data[17:16] };
	assign p_dest = ucstep_data[29:26];

	assign s_op = ex_data[3:0];
	assign s_right = ex_data[7:4];
	assign s_left = ex_data[11:8];
	assign s_wipr = ex_data[12];	// 12-14 wipr,wmem,wreg,rmem
	assign s_wmem = ex_data[13];	// 15-17 cond+enab
	assign s_wreg = ex_data[14];
	assign s_eoi = ex_data[15];
	assign s_zcond = ex_data[16];
	assign s_nzcond = ex_data[17];
	assign s_wback = ex_data[18];
	assign s_savc = ex_data[19];
	assign s_ncond = ex_data[20];
	assign s_nncond = ex_data[21];
	assign s_wback2 = ex_data[22];
	assign s_goto = ex_data[23];
	assign s_savnz = ex_data[24];
	assign s_rmem = ex_data[25];
	assign s_dest = ex_data[29:26];
	assign s_savv = ex_data[30];
	assign s_use8 = ex_data[31];
	assign s_resopflt = ex_data[32];
	assign s_use16 = ex_data[33];
	assign s_phys = ex_data[34];
	assign s_size = ex_data[36:35];
	assign s_wint = ex_data[37];	// read with write (modify) intent
	assign s_probe = ex_data[38];	// translate/check only (PROBEx, TBCHK)
	assign s_xpush = ex_data[39];	// exception/interrupt frame push
	assign s_addr = { 4'b0, ex_data[51:40] };	// goto: 4096 steps
	assign s_cmsz = ex_data[52];	// ALU at the compat mode operand size
	assign s_pushm = ex_data[53];
	assign s_popm = ex_data[54];
	assign s_mmx = ex_data[55];
	assign s_const = ex_data[71:56];

	assign i_argoff = { ucinsn_data[15], ucinsn_data[7:0] };
	assign i_hasargs = ucinsn_data[`IHASARGS];
	assign i_emul = ucinsn_data[`IEMUL];
	assign i_dohalt = ucinsn_data[`DOHALT];
	assign i_wback = ucinsn_data[`WBACK];
	assign i_use8 = ucinsn_data[`USE8];
	assign i_use16 = ucinsn_data[`USE16];

	assign i_setcmpnz = ucinsn_data[`SETCMPNZ];
	assign i_setnz = ucinsn_data[`SETNZ];
	assign i_clv = ucinsn_data[`CLV];
	assign i_clc = ucinsn_data[`CLC];
	assign i_setc = ucinsn_data[`SETC];
	assign i_setv = ucinsn_data[`SETV];
	assign i_intov = ucinsn_data[`INTOV];

	assign i_move2 = ucinsn_data[`MOVE2];
	assign i_wback2 = ucinsn_data[`WBACK2];

	assign i_fpdok = ucinsn_data[`FPDOK];
	assign i_stepoff = ucinsn_data[58:47];

	assign a_argcode = ucargs_data[2:0];
	assign a_argsz = ucargs_data[4:3];
	assign a_emul = ucargs_data[5];
	assign a_last = ucargs_data[6];
	assign a_octa = ucargs_data[7];
	assign a_arg = ucargs_data[15:8];
	assign a_rargno = ucargs_data[18:16];
	assign a_wargno = ucargs_data[19];
	assign a_fpu = ucargs_data[20];
	assign a_fmt = ucargs_data[23:21];

endmodule
