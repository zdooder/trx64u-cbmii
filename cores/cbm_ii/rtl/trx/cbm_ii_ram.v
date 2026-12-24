// The CBM-II 25-bit SDRAM image in the board DDR2, behind the host real-time port c_*.
// One direct-mapped 16-byte line cache. A miss or a write holds the machine (stall) until DDR2 answers.
// Map: DDR2 byte = BASE + ramAddr. The CBM-II boot image sits at ramAddr 0x1020000 (MiSTer boot0).
// c_addr is the DDR2 16-bit word address (byte >> 1), as snes_mem.v. Read cmd 001, write cmd 000 with a byte mask.
// Written for this project.
`timescale 1ns / 1ps
module cbm_ii_ram (
    input  wire        sys_clk,
    input  wire        sys_rst,
    input  wire [24:0] ram_addr,
    input  wire        ram_ce,
    input  wire        ram_we,
    input  wire [7:0]  ram_out,
    output wire [7:0]  ram_data,
    output wire        stall,
    // app window (sys_clk): one byte, held until ack
    input  wire        win_req,
    input  wire        win_we,
    input  wire [24:0] win_addr,
    input  wire [7:0]  win_wdata,
    output reg  [7:0]  win_rdata = 8'd0,
    output reg         win_ack = 1'b0,
    // ui_clk DDR2
    input  wire        ui_clk,
    input  wire        ui_rst,
    output reg  [26:0] c_addr = 27'd0,
    output reg  [2:0]  c_cmd = 3'd0,
    output wire        c_en,
    input  wire        c_rdy,
    output reg  [127:0] c_wdf_data = 128'd0,
    output reg  [15:0] c_wdf_mask = 16'hFFFF,
    output wire        c_wdf_wren,
    input  wire [127:0] c_rd_data,
    input  wire        c_rd_valid
);
    localparam [31:0] BASE = 32'h04000000;

    reg         win_done = 1'b0;
    wire        use_win = win_req & ~win_done;
    wire [24:0] a = use_win ? win_addr : ram_addr;
    wire        want = use_win | ram_ce;
    wire [20:0] line = a[24:4];
    wire [3:0]  lane = a[3:0];
    wire [5:0]  idx = line[5:0];
    wire [14:0] tag = line[20:6];

    (* ram_style = "block" *) reg [127:0] data [0:63];
    reg [14:0] tags [0:63];
    reg [63:0] valid = 64'd0;
    wire       hit = valid[idx] && (tags[idx] == tag);
    wire [127:0] hit_line = data[idx];
    assign ram_data = hit_line[8 * lane +: 8];

    wire miss = want & ~hit;
    wire wr_need = want & ((use_win & win_we) | (~use_win & ram_ce & ram_we));
    assign stall = (ram_ce & ~use_win & (~hit | wr_busy)) | (use_win & ~win_ack);

    reg        wr_busy = 1'b0;
    reg        wr_seen = 1'b0;
    reg        rq_tgl = 1'b0, rq_wr = 1'b0;
    reg [26:0] rq_addr = 27'd0;
    reg [3:0]  rq_lane = 4'd0;
    reg [7:0]  rq_byte = 8'd0;
    reg [5:0]  rq_idx = 6'd0;
    reg [14:0] rq_tag = 15'd0;
    reg        dn_tgl = 1'b0;
    (* ASYNC_REG = "TRUE" *) reg [2:0] dn_s = 3'b000;
    reg [127:0] ui_line = 128'd0;
    reg [1:0]  ms = 2'd0;
    localparam M_IDLE = 2'd0, M_WAIT = 2'd1, M_FILL = 2'd2;

    wire [31:0] byte_a = BASE + {7'd0, a};
    wire        wr_pulse = wr_need & hit & ~wr_seen;
    wire [7:0]  wr_byte = use_win ? win_wdata : ram_out;
    wire [127:0] wr_line = (hit_line & ~(128'hFF << (8 * lane))) | ({120'd0, wr_byte} << (8 * lane));

    always @(posedge sys_clk) begin
        win_ack <= 1'b0;
        dn_s <= {dn_s[1:0], dn_tgl};
        if (!win_req) win_done <= 1'b0;
        if (win_ack) win_done <= 1'b1;
        if (sys_rst) begin
            valid <= 64'd0;
            ms <= M_IDLE;
            wr_busy <= 1'b0;
            wr_seen <= 1'b0;
            win_done <= 1'b0;
        end else begin
            if (!wr_need) wr_seen <= 1'b0;
            case (ms)
            M_IDLE: begin
                if (wr_pulse) begin
                    data[idx] <= wr_line;
                    wr_busy <= 1'b1;
                    wr_seen <= 1'b1;
                    rq_wr <= 1'b1;
                    rq_addr <= {byte_a[27:4], 3'b000};
                    rq_lane <= lane;
                    rq_byte <= wr_byte;
                    rq_tgl <= ~rq_tgl;
                    ms <= M_WAIT;
                end else if (miss) begin
                    rq_wr <= 1'b0;
                    rq_addr <= byte_a[27:1];
                    rq_idx <= idx;
                    rq_tag <= tag;
                    rq_tgl <= ~rq_tgl;
                    ms <= M_WAIT;
                end else if (use_win & hit & ~win_we) begin
                    win_rdata <= hit_line[8 * lane +: 8];
                    win_ack <= 1'b1;
                end
            end
            M_WAIT: if (dn_s[2] != dn_s[1]) begin
                if (rq_wr) begin
                    wr_busy <= 1'b0;
                    ms <= M_IDLE;
                    if (use_win) begin
                        win_rdata <= win_wdata;
                        win_ack <= 1'b1;
                    end
                end else ms <= M_FILL;
            end
            M_FILL: begin
                data[rq_idx] <= ui_line;
                tags[rq_idx] <= rq_tag;
                valid[rq_idx] <= 1'b1;
                ms <= M_IDLE;
            end
            default: ms <= M_IDLE;
            endcase
        end
    end

    localparam [1:0] U_IDLE = 2'd0, U_ISSUE = 2'd1, U_WAITR = 2'd2;
    reg [1:0] us = U_IDLE;
    (* ASYNC_REG = "TRUE" *) reg [2:0] rq_s = 3'b000;
    reg [26:0] u_addr = 27'd0;
    reg        u_wr = 1'b0;
    reg [3:0]  u_lane = 4'd0;
    reg [7:0]  u_byte = 8'd0;
    reg        c_en_i = 1'b0, c_wr_i = 1'b0;
    integer li;
    always @(posedge ui_clk) begin
        rq_s <= {rq_s[1:0], rq_tgl};
        if (ui_rst) begin
            us <= U_IDLE; c_en_i <= 1'b0; c_wr_i <= 1'b0;
        end else case (us)
            U_IDLE: if (rq_s[2] != rq_s[1]) begin
                u_addr <= rq_addr; u_wr <= rq_wr; u_lane <= rq_lane; u_byte <= rq_byte; us <= U_ISSUE;
            end
            U_ISSUE: begin
                c_en_i <= 1'b1;
                c_addr <= u_addr;
                if (u_wr) begin
                    c_cmd <= 3'b000; c_wr_i <= 1'b1;
                    for (li = 0; li < 16; li = li + 1) c_wdf_data[8 * li +: 8] <= u_byte;
                    c_wdf_mask <= ~(16'h0001 << u_lane);
                end else begin
                    c_cmd <= 3'b001; c_wr_i <= 1'b0;
                end
                if (c_en_i && c_rdy) begin
                    c_en_i <= 1'b0; c_wr_i <= 1'b0;
                    if (u_wr) begin dn_tgl <= ~dn_tgl; us <= U_IDLE; end else us <= U_WAITR;
                end
            end
            U_WAITR: if (c_rd_valid) begin ui_line <= c_rd_data; dn_tgl <= ~dn_tgl; us <= U_IDLE; end
            default: us <= U_IDLE;
        endcase
    end
    assign c_en = c_en_i;
    assign c_wdf_wren = c_wr_i;
endmodule
