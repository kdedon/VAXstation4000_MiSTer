/* written by gen_ops.py: does the fast pipeline run this opcode? */
localparam [255:0] JN_RUNS = 256'h083cf33fefffffff0cffff0fdfffff0ff101000000000000dc073300ffff3032;
function jn_runs;
	input [7:0] op;
	jn_runs = JN_RUNS[op];
endfunction
