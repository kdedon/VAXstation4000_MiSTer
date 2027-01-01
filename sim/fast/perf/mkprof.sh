# mkprof.sh DIR: build DIR/prof/obj/Vfx_core, which prints why T4 was idle; feed its output to prof.py
cd "$(dirname "$0")/.."; F=../../rtl/cpu/fast; S=${1:?work directory}; mkdir -p "$S/prof"; cp $F/fx_core.sv $S/dbg.sv; python3 - $S/dbg.sv <<'P'
import sys
p=sys.argv[1]; s=open(p).read(); i=s.rindex('endmodule')
s=s[:i]+'''	reg [3:0] y0, yd, y1, y2, y3, y4; reg [7:0] o1, od, oa, ob, oc, o4, lastop;
	always @(posedge clk) begin
		if (acc0 && o_first) lastop <= o_op;
		if (d1_take) begin y0 <= t0.v ? 4'd0 : ix0 ? 4'd9 : cq != Q_NO ? 4'd1 : dead ? 4'd2 : redir || d0_redir ? 4'd3 : !o_valid ? 4'd4 : 4'd5; o1 <= t0.v ? op : lastop; end
		if (d2_free) begin yd <= d1_go ? (d1_ix ? 4'd9 : 4'd0) : t1.v ? 4'd6 : y0; od <= o1; end
		if (!rot) begin y1 <= d2.v ? 4'd0 : yd; oa <= od; end else begin y1 <= 4'd7; oa <= t4.op; end
		y2 <= y1; ob <= oa; y3 <= y2; oc <= ob; y4 <= y3; o4 <= oc;
		if (sst != 3'd0) $display("W handover %h 0", o4);
		else if (t4v && use4) $display("W use %h 0", t4.op);
		else if (t4v || ph != 2'd0) $display("W round %h 0", t4.op);
		else case (y4)
			4'd1: $display("W string-wait %h 0", o4); 4'd2: $display("W dead %h 0", o4); 4'd3: $display("W redir %h 0", o4);
			4'd4: $display("W no-instr %h 0", o4); 4'd5: $display("W imm %h 0", o4); 4'd6: $display("W reg-wait %h 0", o4);
			4'd9: $display("W index %h 0", o4); default: $display("W killed %h 0", o4); endcase
		if (t4v && start && sst == 3'd0) $display("Z %h %s %h", t4.op, wpunt ? "punt" : t4.ptr ? "ptr" : wait4 ? (l_miss ? "miss" : l_tbm ? "tb" : "hz") : t4.x2 ? "cross2" : l_cross ? "cross1" : md4 ? "md" : (frp && rdf) ? "frp" : "wq", l_va);
	end
'''+s[i:]
open(p,'w').write(s)
P
verilator --cc --exe --build -j 2 -O2 -Wno-fatal -I$F -Mdir $S/prof/obj --top-module fx_core $S/dbg.sv $F/fe_fetch.sv $F/fe_walk.sv $F/fx_int.sv $F/fx_load.sv $F/fx_md.sv $PWD/tb/tb_core.cpp 2>&1 | grep -i '%Error'
