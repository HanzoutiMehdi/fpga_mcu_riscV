
`timescale 1 ns / 1 ps

// NewIP AXI4-Lite slave interface.
//
// This block is always clocked by S_AXI_ACLK and only reset by the system
// reset S_AXI_ARESETN, so the bus always answers even when mRCC has the
// NewIP kernel clock disabled or held in reset. It just turns AXI
// transactions into simple register read/write strobes for NewIP_core.

	module NewIP_slave_lite_v1_0_S00_AXI #
	(
		// Width of S_AXI data bus
		parameter integer C_S_AXI_DATA_WIDTH	= 32,
		// Width of S_AXI address bus
		parameter integer C_S_AXI_ADDR_WIDTH	= 5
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
		// Register access port towards NewIP_core
		output wire        reg_wr,      // one-cycle write strobe
		output wire [2:0]  reg_waddr,   // word index
		output wire [C_S_AXI_DATA_WIDTH-1:0]     reg_wdata,
		output wire [(C_S_AXI_DATA_WIDTH/8)-1:0] reg_wstrb,
		output wire [2:0]  reg_raddr,   // word index
		input  wire [C_S_AXI_DATA_WIDTH-1:0]     reg_rdata
	);

	localparam integer ADDR_LSB = (C_S_AXI_DATA_WIDTH/32) + 1;

	reg  	axi_awready;
	reg  	axi_wready;
	reg  	axi_bvalid;
	reg  	axi_arready;
	reg  	axi_rvalid;
	reg [C_S_AXI_DATA_WIDTH-1 : 0] axi_rdata;

	assign S_AXI_AWREADY	= axi_awready;
	assign S_AXI_WREADY	= axi_wready;
	assign S_AXI_BRESP	= 2'b00;
	assign S_AXI_BVALID	= axi_bvalid;
	assign S_AXI_ARREADY	= axi_arready;
	assign S_AXI_RDATA	= axi_rdata;
	assign S_AXI_RRESP	= 2'b00;
	assign S_AXI_RVALID	= axi_rvalid;

	// Write channel: accept address and data together, one transfer at a time
	assign reg_wr    = axi_awready && S_AXI_AWVALID && axi_wready && S_AXI_WVALID;
	assign reg_waddr = S_AXI_AWADDR[ADDR_LSB+2:ADDR_LSB];
	assign reg_wdata = S_AXI_WDATA;
	assign reg_wstrb = S_AXI_WSTRB;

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

	      if (reg_wr)
	        axi_bvalid <= 1'b1;
	      else if (S_AXI_BREADY && axi_bvalid)
	        axi_bvalid <= 1'b0;
	    end
	end

	// Read channel: data is sampled from the core on the address handshake
	assign reg_raddr = S_AXI_ARADDR[ADDR_LSB+2:ADDR_LSB];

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
	          axi_rdata  <= reg_rdata;
	        end
	      else if (axi_rvalid && S_AXI_RREADY)
	        axi_rvalid <= 1'b0;
	    end
	end

	endmodule
