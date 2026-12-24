// CBM-II misc memories, rewritten for Vivado: the MiSTer originals wrap Altera altsyncram.
// Behaviour kept: registered read, one write port per array, true dual port for rom_mem.
module rom_mem #(
	parameter DATAWIDTH = 8,
	parameter ADDRWIDTH = 13,
	parameter INITFILE="UNUSED"
)(
	input	                     clock_a,
	input	     [ADDRWIDTH-1:0] address_a,
	input	     [DATAWIDTH-1:0] data_a,
	input	                     wren_a,
	output reg [DATAWIDTH-1:0] q_a,
	input	                     clock_b,
	input	     [ADDRWIDTH-1:0] address_b,
	input	     [DATAWIDTH-1:0] data_b,
	input	                     wren_b,
	output reg [DATAWIDTH-1:0] q_b
);
	(* ram_style = "block" *) reg [DATAWIDTH-1:0] mem [0:(1<<ADDRWIDTH)-1];
	always @(posedge clock_a) begin
		if (wren_a) mem[address_a] <= data_a;
		q_a <= mem[address_a];
	end
	always @(posedge clock_b) begin
		if (wren_b) mem[address_b] <= data_b;
		q_b <= mem[address_b];
	end
endmodule

module sram #(
	parameter DATAWIDTH = 8,
	parameter ADDRWIDTH = 11
)(
	input	                     clock_a,
	input	     [ADDRWIDTH-1:0] address_a,
	input	     [DATAWIDTH-1:0] data_a,
	input	                     wren_a,
	output reg [DATAWIDTH-1:0] q_a
);
	(* ram_style = "block" *) reg [DATAWIDTH-1:0] mem [0:(1<<ADDRWIDTH)-1];
	always @(posedge clock_a) begin
		if (wren_a) mem[address_a] <= data_a;
		q_a <= mem[address_a];
	end
endmodule
