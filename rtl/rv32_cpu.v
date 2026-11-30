`timescale 1 ns / 1 ps

// rv32_cpu: PicoRV32 (RV32IMC) with an AXI4-Lite master, packaged so it can be
// dropped into a Vivado block design as a module reference (like microblaze_0
// in mcuDesign, but only the CPU: memory, UART, GPIO, mRCC, NewIP are separate
// AXI slaves on the interconnect).
//
// Interrupts (PicoRV32 custom IRQ scheme, see firmware/src/start.S):
//   irq 0      timer      (internal, PicoRV32 "timer" instruction)
//   irq 1      EBREAK / ECALL / illegal instruction (internal)
//   irq 2      bus error / misaligned access (internal)
//   irq 3      ext_irq[0] NewIP (level sensitive, active high)
//   irq 4      ext_irq[1] axi_uartlite (rising-edge pulse, latched)
//
// cpu_hold = 1 keeps the core in reset while the rest of the system runs, so
// the JTAG-to-AXI master can rewrite the program memory (scripts/load_firmware.tcl).

module rv32_cpu #(
	parameter integer NUM_EXT_IRQ    = 2,
	parameter [31:0]  PROGADDR_RESET = 32'h0000_0000,
	parameter [31:0]  PROGADDR_IRQ   = 32'h0000_0010
) (
	(* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 clk CLK" *)
	(* X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF M_AXI, ASSOCIATED_RESET resetn" *)
	input  wire        clk,
	(* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 resetn RST" *)
	(* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
	input  wire        resetn,

	input  wire        cpu_hold,

	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWADDR" *)
	(* X_INTERFACE_PARAMETER = "PROTOCOL AXI4LITE, DATA_WIDTH 32, ADDR_WIDTH 32, HAS_BURST 0, HAS_LOCK 0, HAS_CACHE 0, HAS_QOS 0, HAS_REGION 0, SUPPORTS_NARROW_BURST 0, MAX_BURST_LENGTH 1, NUM_READ_OUTSTANDING 1, NUM_WRITE_OUTSTANDING 1" *)
	output wire [31:0] m_axi_awaddr,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWPROT" *)
	output wire [2:0]  m_axi_awprot,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWVALID" *)
	output wire        m_axi_awvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWREADY" *)
	input  wire        m_axi_awready,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI WDATA" *)
	output wire [31:0] m_axi_wdata,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI WSTRB" *)
	output wire [3:0]  m_axi_wstrb,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI WVALID" *)
	output wire        m_axi_wvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI WREADY" *)
	input  wire        m_axi_wready,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI BRESP" *)
	input  wire [1:0]  m_axi_bresp,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI BVALID" *)
	input  wire        m_axi_bvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI BREADY" *)
	output wire        m_axi_bready,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARADDR" *)
	output wire [31:0] m_axi_araddr,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARPROT" *)
	output wire [2:0]  m_axi_arprot,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARVALID" *)
	output wire        m_axi_arvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARREADY" *)
	input  wire        m_axi_arready,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RDATA" *)
	input  wire [31:0] m_axi_rdata,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RRESP" *)
	input  wire [1:0]  m_axi_rresp,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RVALID" *)
	input  wire        m_axi_rvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RREADY" *)
	output wire        m_axi_rready,

	// MSB first: ext_irq[1] = axi_uartlite (edge), ext_irq[0] = NewIP (level).
	// Update this and LATCHED_IRQ below when adding interrupt sources.
	(* X_INTERFACE_INFO = "xilinx.com:signal:interrupt:1.0 ext_irq INTERRUPT" *)
	(* X_INTERFACE_PARAMETER = "SENSITIVITY EDGE_RISING:LEVEL_HIGH" *)
	input  wire [NUM_EXT_IRQ-1:0] ext_irq,

	output wire        trap
);

	// Core reset: system reset or JTAG hold, registered (cpu_hold comes from
	// an AXI GPIO, i.e. it is already synchronous to clk).
	reg core_resetn = 1'b0;
	always @(posedge clk)
		core_resetn <= resetn & ~cpu_hold;

	wire [31:0] irq = {{(29-NUM_EXT_IRQ){1'b0}}, ext_irq, 3'b000};

	picorv32_axi #(
		.ENABLE_COUNTERS     (1),
		.ENABLE_COUNTERS64   (0),
		.ENABLE_REGS_16_31   (1),
		.ENABLE_REGS_DUALPORT(1),
		.BARREL_SHIFTER      (1),
		.COMPRESSED_ISA      (1),
		.CATCH_MISALIGN      (1),
		.CATCH_ILLINSN       (1),
		.ENABLE_MUL          (1),
		.ENABLE_FAST_MUL     (0),
		.ENABLE_DIV          (1),
		.ENABLE_IRQ          (1),
		.ENABLE_IRQ_QREGS    (1),
		.ENABLE_IRQ_TIMER    (1),
		.MASKED_IRQ          (32'h0000_0000),
		// latched (pending until serviced): internal sources 0-2 and irq 4,
		// the axi_uartlite interrupt, which is a one-cycle pulse.
		// irq 3 (NewIP) is level sensitive: the ISR clears it with SR.DONE.
		.LATCHED_IRQ         (32'h0000_0017),
		.PROGADDR_RESET      (PROGADDR_RESET),
		.PROGADDR_IRQ        (PROGADDR_IRQ),
		.STACKADDR           (32'hFFFF_FFFF)   // stack pointer set by start.S
	) cpu (
		.clk            (clk),
		.resetn         (core_resetn),
		.trap           (trap),

		.mem_axi_awvalid(m_axi_awvalid),
		.mem_axi_awready(m_axi_awready),
		.mem_axi_awaddr (m_axi_awaddr),
		.mem_axi_awprot (m_axi_awprot),
		.mem_axi_wvalid (m_axi_wvalid),
		.mem_axi_wready (m_axi_wready),
		.mem_axi_wdata  (m_axi_wdata),
		.mem_axi_wstrb  (m_axi_wstrb),
		.mem_axi_bvalid (m_axi_bvalid),
		.mem_axi_bready (m_axi_bready),
		.mem_axi_arvalid(m_axi_arvalid),
		.mem_axi_arready(m_axi_arready),
		.mem_axi_araddr (m_axi_araddr),
		.mem_axi_arprot (m_axi_arprot),
		.mem_axi_rvalid (m_axi_rvalid),
		.mem_axi_rready (m_axi_rready),
		.mem_axi_rdata  (m_axi_rdata),

		.pcpi_valid     (),
		.pcpi_insn      (),
		.pcpi_rs1       (),
		.pcpi_rs2       (),
		.pcpi_wr        (1'b0),
		.pcpi_rd        (32'h0),
		.pcpi_wait      (1'b0),
		.pcpi_ready     (1'b0),

		.irq            (irq),
		.eoi            (),

		.trace_valid    (),
		.trace_data     ()
	);

endmodule
