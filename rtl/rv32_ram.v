`timescale 1 ns / 1 ps

// rv32_ram: 64 KB program/data RAM behind axi_bram_ctrl (BRAM_PORTA slave),
// inferred as block RAM with byte write enables.
//
// INIT_FILE: optional $readmemh image (one 32-bit hex word per line, word 0 =
// address 0x0), written by scripts/bake_firmware.tcl. It is used by synthesis
// (bitstream boots the firmware) and by simulation. Replaces blk_mem_gen,
// whose COE setting Vivado resets when the BRAM controller parameters propagate.

module rv32_ram #(
	parameter INIT_FILE = ""
) (
	(* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 BRAM_PORTA CLK" *)
	(* X_INTERFACE_PARAMETER = "MASTER_TYPE BRAM_CTRL, MEM_SIZE 65536, MEM_WIDTH 32, MEM_ECC NONE, READ_LATENCY 1, READ_WRITE_MODE READ_WRITE" *)
	input  wire        clka,
	(* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 BRAM_PORTA RST" *)
	input  wire        rsta,
	(* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 BRAM_PORTA EN" *)
	input  wire        ena,
	(* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 BRAM_PORTA WE" *)
	input  wire [3:0]  wea,
	(* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 BRAM_PORTA ADDR" *)
	input  wire [15:0] addra,     // byte address
	(* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 BRAM_PORTA DIN" *)
	input  wire [31:0] dina,
	(* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 BRAM_PORTA DOUT" *)
	output reg  [31:0] douta
);

	localparam integer WORDS = 16384;

	(* ram_style = "block" *)
	reg [31:0] mem [0:WORDS-1];

	integer i;
	initial begin
		for (i = 0; i < WORDS; i = i + 1)
			mem[i] = 32'h0;
		if (INIT_FILE != "")
			$readmemh(INIT_FILE, mem);
	end

	always @(posedge clka) begin
		if (ena) begin
			for (i = 0; i < 4; i = i + 1)
				if (wea[i])
					mem[addra[15:2]][i*8 +: 8] <= dina[i*8 +: 8];
			douta <= mem[addra[15:2]];
		end
	end

endmodule
