
`timescale 1 ns / 1 ps

// mRCC - mini Reset and Clock Control (STM32 RCC style)
//
// Register map (32-bit, byte offsets):
//   0x00 ENR   [0] NEWIPEN  : 1 = NewIP kernel clock enabled            (reset 0)
//   0x04 RSTR  [0] NEWIPRST : 1 = NewIP kernel held in reset            (reset 0)
//   0x08 -     reserved, reads 0
//   0x0C ID    read-only 0x52434301 ("RCC" v1)
//
// The AXI interface of the gated peripheral is never gated nor reset by
// mRCC, so the CPU can always access it: only the peripheral kernel
// (compute core) is controlled through ip_clk_en / ip_rst.

	module mRCC_slave_lite_v1_0_S00_AXI #
	(
		// Width of S_AXI data bus
		parameter integer C_S_AXI_DATA_WIDTH	= 32,
		// Width of S_AXI address bus
		parameter integer C_S_AXI_ADDR_WIDTH	= 4
	)
	(
		input wire  S_AXI_ACLK,
		input wire  S_AXI_ARESETN,
		input wire [C_S_AXI_ADDR_WIDTH-1 : 0] S_AXI_AWADDR,
		input wire [2 : 0] S_AXI_AWPROT,
		input wire  S_AXI_AWVALID,
		output wire  S_AXI_AWREADY,
		input wire [C_S_AXI_DATA_WIDTH-1 : 0] S_AXI_WDATA,
		input wire [(C_S_AXI_DATA_WIDTH/8)-1 : 0] S_AXI_WSTRB,
		input wire  S_AXI_WVALID,
		output wire  S_AXI_WREADY,
		output wire [1 : 0] S_AXI_BRESP,
		output wire  S_AXI_BVALID,
		input wire  S_AXI_BREADY,
		input wire [C_S_AXI_ADDR_WIDTH-1 : 0] S_AXI_ARADDR,
		input wire [2 : 0] S_AXI_ARPROT,
		input wire  S_AXI_ARVALID,
		output wire  S_AXI_ARREADY,
		output wire [C_S_AXI_DATA_WIDTH-1 : 0] S_AXI_RDATA,
		output wire [1 : 0] S_AXI_RRESP,
		output wire  S_AXI_RVALID,
		input wire  S_AXI_RREADY,
		// Peripheral kernel control (synchronous to S_AXI_ACLK)
		output wire ip_clk_en,   // clock enable for the NewIP core
		output wire ip_rst       // active-high synchronous reset for the NewIP core
	);

	localparam integer ADDR_LSB = (C_S_AXI_DATA_WIDTH/32) + 1;
	localparam [31:0]  RCC_ID   = 32'h52434301;

	reg  	axi_awready;
	reg  	axi_wready;
	reg  	axi_bvalid;
	reg  	axi_arready;
	reg  	axi_rvalid;
	reg [C_S_AXI_DATA_WIDTH-1 : 0] axi_rdata;

	reg [C_S_AXI_DATA_WIDTH-1:0]	reg_enr;
	reg [C_S_AXI_DATA_WIDTH-1:0]	reg_rstr;
	integer	 byte_index;

	assign S_AXI_AWREADY	= axi_awready;
	assign S_AXI_WREADY	= axi_wready;
	assign S_AXI_BRESP	= 2'b00;
	assign S_AXI_BVALID	= axi_bvalid;
	assign S_AXI_ARREADY	= axi_arready;
	assign S_AXI_RDATA	= axi_rdata;
	assign S_AXI_RRESP	= 2'b00;
	assign S_AXI_RVALID	= axi_rvalid;

	// Write channel: accept address and data together, one transfer at a time
	wire wr_en = axi_awready && S_AXI_AWVALID && axi_wready && S_AXI_WVALID;

	always @(posedge S_AXI_ACLK)
	begin
	  if (S_AXI_ARESETN == 1'b0)
	    begin
	      axi_awready <= 1'b0;
	      axi_wready  <= 1'b0;
	      axi_bvalid  <= 1'b0;
	    end
	  else
	    begin
	      if (~axi_awready && S_AXI_AWVALID && S_AXI_WVALID && ~axi_bvalid)
	        begin
	          axi_awready <= 1'b1;
	          axi_wready  <= 1'b1;
	        end
	      else
	        begin
	          axi_awready <= 1'b0;
	          axi_wready  <= 1'b0;
	        end

	      if (wr_en)
	        axi_bvalid <= 1'b1;
	      else if (S_AXI_BREADY && axi_bvalid)
	        axi_bvalid <= 1'b0;
	    end
	end

	// Register writes
	always @(posedge S_AXI_ACLK)
	begin
	  if (S_AXI_ARESETN == 1'b0)
	    begin
	      reg_enr  <= 0;
	      reg_rstr <= 0;
	    end
	  else if (wr_en)
	    begin
	      case (S_AXI_AWADDR[ADDR_LSB+1:ADDR_LSB])
	        2'h0:
	          for (byte_index = 0; byte_index <= (C_S_AXI_DATA_WIDTH/8)-1; byte_index = byte_index+1)
	            if (S_AXI_WSTRB[byte_index] == 1)
	              reg_enr[(byte_index*8) +: 8] <= S_AXI_WDATA[(byte_index*8) +: 8];
	        2'h1:
	          for (byte_index = 0; byte_index <= (C_S_AXI_DATA_WIDTH/8)-1; byte_index = byte_index+1)
	            if (S_AXI_WSTRB[byte_index] == 1)
	              reg_rstr[(byte_index*8) +: 8] <= S_AXI_WDATA[(byte_index*8) +: 8];
	        default : ;
	      endcase
	    end
	end

	// Read channel
	always @(posedge S_AXI_ACLK)
	begin
	  if (S_AXI_ARESETN == 1'b0)
	    begin
	      axi_arready <= 1'b0;
	      axi_rvalid  <= 1'b0;
	      axi_rdata   <= 0;
	    end
	  else
	    begin
	      if (~axi_arready && S_AXI_ARVALID && ~axi_rvalid)
	        axi_arready <= 1'b1;
	      else
	        axi_arready <= 1'b0;

	      if (axi_arready && S_AXI_ARVALID && ~axi_rvalid)
	        begin
	          axi_rvalid <= 1'b1;
	          case (S_AXI_ARADDR[ADDR_LSB+1:ADDR_LSB])
	            2'h0    : axi_rdata <= {31'b0, reg_enr[0]};
	            2'h1    : axi_rdata <= {31'b0, reg_rstr[0]};
	            2'h3    : axi_rdata <= RCC_ID;
	            default : axi_rdata <= 0;
	          endcase
	        end
	      else if (axi_rvalid && S_AXI_RREADY)
	        axi_rvalid <= 1'b0;
	    end
	end

	// Kernel control outputs: driven straight from flops, glitch-free
	assign ip_clk_en = reg_enr[0];
	assign ip_rst    = reg_rstr[0];

	endmodule
