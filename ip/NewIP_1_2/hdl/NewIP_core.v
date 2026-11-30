
`timescale 1 ns / 1 ps

// NewIP kernel: register file + arithmetic unit.
//
// All flops run on clk but only advance when clk_en = 1 (clock gating done
// as a clock enable, the FPGA-safe equivalent of a gated kernel clock).
// rst has priority over clk_en, so mRCC can reset the kernel even while its
// clock is disabled, like an STM32 RCC_xxxRSTR bit.
//
// Register map (word index / byte offset):
//   0 0x00 CR   [0]   EN     peripheral enable
//               [2:1] OP     0 ADD, 1 SUB, 2 MUL, 3 DIV
//               [3]   START  write 1 to start (needs EN=1), reads 1 while busy
//               [4]   IE     interrupt enable on DONE
//   1 0x04 OPA  operand A
//   2 0x08 OPB  operand B
//   3 0x0C RES  result (read-only)
//   4 0x10 SR   [0] DONE  result ready, write 1 to clear (clears irq)
//               [1] DZ    division by zero, write 1 to clear
//               [2] BUSY  computation in progress (read-only)
//   5 0x14 ID   0x55000200 (read-only, always readable)
//   6 0x18 CNT  number of completed computations (read-only)
//
// While clk_en = 0, writes are ignored and every register except ID reads 0.

	module NewIP_core #
	(
		parameter [31:0] IP_ID = 32'h55000200
	)
	(
		input  wire        clk,
		input  wire        clk_en,
		input  wire        rst,
		input  wire        reg_wr,
		input  wire [2:0]  reg_waddr,
		input  wire [31:0] reg_wdata,
		input  wire [3:0]  reg_wstrb,
		input  wire [2:0]  reg_raddr,
		output reg  [31:0] reg_rdata,
		output reg         irq
	);

	localparam OP_ADD = 2'b00,
	           OP_SUB = 2'b01,
	           OP_MUL = 2'b10,
	           OP_DIV = 2'b11;

	localparam ST_IDLE = 2'd0,
	           ST_MUL  = 2'd1,
	           ST_DIV  = 2'd2;

	localparam REG_CR  = 3'd0,
	           REG_OPA = 3'd1,
	           REG_OPB = 3'd2,
	           REG_RES = 3'd3,
	           REG_SR  = 3'd4,
	           REG_ID  = 3'd5,
	           REG_CNT = 3'd6;

	reg        cr_en;
	reg [1:0]  cr_op;
	reg        cr_ie;
	reg [31:0] opa;
	reg [31:0] opb;
	reg [31:0] res;
	reg        sr_done;
	reg        sr_dz;
	reg [31:0] cnt;

	reg [1:0]  state;
	reg [31:0] mul_p;
	reg [31:0] div_q;
	reg [31:0] div_r;
	reg [5:0]  div_n;

	wire busy = (state != ST_IDLE);

	// Byte-strobe merge for writable 32-bit registers
	function [31:0] wmerge(input [31:0] old, input [31:0] data, input [3:0] strb);
		integer i;
		begin
			for (i = 0; i < 4; i = i + 1)
				wmerge[i*8 +: 8] = strb[i] ? data[i*8 +: 8] : old[i*8 +: 8];
		end
	endfunction

	wire        wr     = reg_wr & clk_en;
	wire [31:0] cr_new = wmerge({27'b0, cr_ie, busy, cr_op, cr_en}, reg_wdata, reg_wstrb);
	wire        start  = wr && (reg_waddr == REG_CR) && cr_new[3] && cr_new[0] && !busy;

	// One restoring-division step
	wire [32:0] div_trial = {div_r, div_q[31]} - {1'b0, opb};

	always @(posedge clk)
	begin
	  if (rst)
	    begin
	      cr_en   <= 1'b0;
	      cr_op   <= OP_ADD;
	      cr_ie   <= 1'b0;
	      opa     <= 0;
	      opb     <= 0;
	      res     <= 0;
	      sr_done <= 1'b0;
	      sr_dz   <= 1'b0;
	      cnt     <= 0;
	      state   <= ST_IDLE;
	      mul_p   <= 0;
	      div_q   <= 0;
	      div_r   <= 0;
	      div_n   <= 0;
	      irq     <= 1'b0;
	    end
	  else if (clk_en)
	    begin
	      // ---------------- bus writes ----------------
	      if (wr)
	        case (reg_waddr)
	          REG_CR:
	            begin
	              cr_en <= cr_new[0];
	              cr_ie <= cr_new[4];
	              if (!busy)
	                cr_op <= cr_new[2:1];
	            end
	          REG_OPA: if (!busy) opa <= wmerge(opa, reg_wdata, reg_wstrb);
	          REG_OPB: if (!busy) opb <= wmerge(opb, reg_wdata, reg_wstrb);
	          default: ;
	        endcase

	      // SR write-1-to-clear, and START clears the previous flags
	      if (start)
	        begin
	          sr_done <= 1'b0;
	          sr_dz   <= 1'b0;
	        end
	      if (wr && (reg_waddr == REG_SR) && reg_wstrb[0])
	        begin
	          if (reg_wdata[0]) sr_done <= 1'b0;
	          if (reg_wdata[1]) sr_dz   <= 1'b0;
	        end

	      // ---------------- arithmetic unit ----------------
	      // (later assignments win, so a result completing this cycle sets DONE)
	      case (state)
	        ST_IDLE:
	          if (start)
	            case (cr_new[2:1])
	              OP_ADD: begin res <= opa + opb; sr_done <= 1'b1; cnt <= cnt + 1; end
	              OP_SUB: begin res <= opa - opb; sr_done <= 1'b1; cnt <= cnt + 1; end
	              OP_MUL: begin mul_p <= opa * opb; state <= ST_MUL; end
	              OP_DIV:
	                if (opb == 0)
	                  begin
	                    res     <= 32'hFFFFFFFF;
	                    sr_dz   <= 1'b1;
	                    sr_done <= 1'b1;
	                    cnt     <= cnt + 1;
	                  end
	                else
	                  begin
	                    div_q <= opa;
	                    div_r <= 0;
	                    div_n <= 6'd32;
	                    state <= ST_DIV;
	                  end
	            endcase
	        ST_MUL:
	          begin
	            // second pipeline stage, lets the multiplier map onto DSP48 registers
	            res     <= mul_p;
	            sr_done <= 1'b1;
	            cnt     <= cnt + 1;
	            state   <= ST_IDLE;
	          end
	        ST_DIV:
	          begin
	            if (div_trial[32])
	              begin
	                div_r <= {div_r[30:0], div_q[31]};
	                div_q <= {div_q[30:0], 1'b0};
	              end
	            else
	              begin
	                div_r <= div_trial[31:0];
	                div_q <= {div_q[30:0], 1'b1};
	              end
	            div_n <= div_n - 1;
	            if (div_n == 6'd1)
	              begin
	                res     <= div_trial[32] ? {div_q[30:0], 1'b0} : {div_q[30:0], 1'b1};
	                sr_done <= 1'b1;
	                cnt     <= cnt + 1;
	                state   <= ST_IDLE;
	              end
	          end
	        default: state <= ST_IDLE;
	      endcase

	      // Disabling the peripheral aborts a running computation
	      if (wr && (reg_waddr == REG_CR) && !cr_new[0])
	        state <= ST_IDLE;

	      // Level interrupt towards axi_intc
	      irq <= cr_ie & sr_done;
	    end
	end

	// Register read mux (sampled by the AXI interface on the address handshake)
	always @(*)
	begin
	  if (reg_raddr == REG_ID)
	    reg_rdata = IP_ID;
	  else if (!clk_en)
	    reg_rdata = 32'h0;
	  else
	    case (reg_raddr)
	      REG_CR : reg_rdata = {27'b0, cr_ie, busy, cr_op, cr_en};
	      REG_OPA: reg_rdata = opa;
	      REG_OPB: reg_rdata = opb;
	      REG_RES: reg_rdata = res;
	      REG_SR : reg_rdata = {29'b0, busy, sr_dz, sr_done};
	      REG_CNT: reg_rdata = cnt;
	      default: reg_rdata = 32'h0;
	    endcase
	end

	endmodule
