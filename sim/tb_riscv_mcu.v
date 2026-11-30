`timescale 1 ns / 1 ps

// System testbench for riscv_mcu (block design wrapper, firmware baked into the
// RAM with scripts/bake_firmware.tcl): 12 MHz board clock, reset button, and a
// UART receiver that prints what the firmware sends at 115200 baud.
//
// Run: vivado -mode batch -source riscvDesign/scripts/simulate.tcl

module tb_riscv_mcu;

	localparam real CLK_PERIOD = 83.333;           // 12 MHz
	localparam real BIT_TIME   = 1.0e9 / 115200.0; // ns

	reg  sysclk = 1'b0;
	reg  reset  = 1'b1;
	reg  uart_rx = 1'b1;
	wire uart_tx;
	wire [1:0] led;
	wire [2:0] rgb;

	always #(CLK_PERIOD / 2.0) sysclk = ~sysclk;

	riscv_mcu_wrapper dut (
		.sysclk (sysclk),
		.reset  (reset),
		.led    (led),
		.rgb    (rgb),
		.uart_tx(uart_tx),
		.uart_rx(uart_rx)
	);

	// UART receiver -> simulator console, and a line buffer for checks
	reg [7:0] ch;
	reg [8*256-1:0] line;
	integer i, nchars = 0, pass = 0;

	initial begin
		line = 0;
		forever begin
			@(negedge uart_tx);
			#(BIT_TIME * 1.5);
			for (i = 0; i < 8; i = i + 1) begin
				ch[i] = uart_tx;
				#(BIT_TIME);
			end
			$write("%c", ch);
			nchars = nchars + 1;
			line = {line[8*255-1:0], ch};
			// the ADD test line printed by firmware/src/main.c (result read in the NewIP ISR)
			if (line[8*35-1:0] == "100 + 23 = 123 (0x0000007b)  SR=0x1")
				pass = 1;
		end
	end

	// Watch the PicoRV32 trap output (halts on an unhandled exception)
	always @(posedge dut.riscv_mcu_i.cpu_0.trap)
		$display("\n[%0t] ERROR: PicoRV32 trap", $time);

	initial begin
		#(2000);
		reset = 1'b0;
		#(30_000_000);   // 30 ms: banner, IDs and all NewIP results (UART-bound)
		$display("\n[%0t] %0d characters received", $time, nchars);
		if (pass)
			$display("TEST PASSED: NewIP ADD result received through UART");
		else
			$display("TEST FAILED: expected NewIP ADD line not seen");
		$finish;
	end

endmodule
