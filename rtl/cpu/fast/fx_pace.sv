// The speed of a 90 or a 90A, by letting the CPUs stand still part of the time,
// and the time a read of the interval timer takes on an NVAX.
//
// debt counts what is owed, five units for a clock of standing still. Every clock
// adds 1 (5 of 6 clocks, 83.3 MHz) or 2 (5 of 7, 71.4 MHz), whatever the CPU does,
// but for the instructions of the microcoded CPU that refer to a device: devices
// keep their own time. Its clocks go to debt through own, 256 units at a time or at
// its instruction's end, and are forgotten if a device comes first.
//
// At HIGH a pause begins: the walker gets no more lines and the instructions in the
// pipeline finish. Then clocks pay in which there is a line for the walker, down to
// LOW; those of a wait for a line do not, they would have passed anyway. Emptying the
// pipeline costs some clocks too, and pays CREDIT. The microcoded CPU stands still at
// its next reference to memory, and those clocks pay. No pause pays for more than
// LONG clocks, and GAP clocks lie between two.
`default_nettype none
module fx_pace #(
	parameter ICR = 44,                    // clocks of the model's CPU that a read of ICR takes longer than here
	parameter HIGH = 640, LOW = 75, CREDIT = 45, LONG = 200, GAP = 100
) (
	input  wire         clk, rst,
	input  wire   [1:0] slow,              // 0: 100 MHz, 1: 83.3 MHz, 2: 71.4 MHz
	input  wire         work,              // something is under way in the pipeline or the other CPU
	input  wire         other,             // the other CPU runs
	input  wire         want,              // there is a line, and the walker has room
	input  wire         held,              // a reference of the other CPU waits for the end of the pause
	input  wire         dev,               // a reference to a device is under way
	input  wire         icr,               // ICR has been read
	output reg          pause
);
	reg signed [14:0] debt;
	reg signed [10:0] add;
	reg         [8:0] own;
	reg         [7:0] n;                   // clocks paid in this pause, or since it
	reg               still, icr_q, dev_q, other_q, most;
	reg               io;                  // this instruction of the other CPU has referred to a device
	reg               owe;                 // a read of ICR is paid at once, to the end
	initial begin
		debt = 15'sd0; add = 11'sd0; own = 9'd0; n = 8'd0; pause = 1'b0; still = 1'b0; icr_q = 1'b0; dev_q = 1'b0; other_q = 1'b0;
		most = 1'b0; io = 1'b0; owe = 1'b0;
	end
	wire              full = debt[13] && !debt[14];   // after 41 us without a reference that could wait
	wire              pay = pause && still;
	wire              go = pause && (most || debt <= (owe ? 15'sd5 : 15'(LOW)));
	wire              start = !pause && (owe || debt >= 15'(HIGH) && most);
	wire       [10:0] cost = !icr_q ? 11'd0 : slow[1] ? 11'(ICR * 7) : slow[0] ? 11'(ICR * 6) : 11'(ICR * 5);
	wire       [10:0] spent = !other_q || own[8] ? {2'd0, own} : 11'd0;
	wire       [10:0] less = go ? (owe ? 11'd0 : held ? -11'd10 : 11'(-CREDIT)) : pay ? -11'd5 : other_q ? 11'd0 : {9'd0, slow};
	always @(posedge clk) begin
		still <= !work && want || held; icr_q <= icr; dev_q <= dev; other_q <= other;
		io  <= other_q && (io || dev_q);
		own <= !other_q || io || dev_q || own[8] ? 9'd0 : own + {7'd0, pay ? 2'd0 : slow};
		add <= cost + spent + less;
		if (!full || add[10]) debt <= debt + 15'(add);
		pause <= pause ? !go : start;
		if (go || start)         begin n <= 8'd0; most <= 1'b0; end
		else if (!most && (!pause || still)) begin n <= n + 8'd1; most <= n == (pause ? 8'(LONG - 2) : 8'(GAP - 2)); end
		owe   <= icr_q || owe && !go;
		if (rst) begin debt <= 15'sd0; pause <= 1'b0; owe <= 1'b0; end
	end
endmodule
`default_nettype wire
