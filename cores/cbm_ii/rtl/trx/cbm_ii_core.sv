// CBM-II machine behind the host layer-2 socket.
// Machine: MiSTer CBM-II cbm2_main (GPL-2). RAM and ROMs in DDR2 (cbm_ii_ram). Picture: video_sync_vic blanks into cbm_ii_pixw.
// Keyboard: cbm_ii_keys. Disk: the Scheffers IEEE drive (cbm_ii_ieee).
// Clock: host sys_clk is the PAL C64 clock, 31.527778 MHz; the PAL CBM-II machine is 31.527954 MHz. A RAM miss gates the machine clock.
// Halt: the layer already combines c64_halt_req, mc_halt_s[1] and machine_ctl[1]. Do not add app_pause.
`timescale 1ns / 1ps
module cbm_ii_core (
    input  wire        sys_clk,
    input  wire        sys_rst,
    input  wire        cpu_clk,
    input  wire        mclk,
    input  wire        ui_clk,
    input  wire        ui_rst,
    input  wire        reset_req,
    input  wire        halt_req,
    output wire        halted,
    output wire        running,
    input  wire [63:0] keys,
    input  wire [4:0]  joy1,
    input  wire [4:0]  joy2,
    input  wire        dma_req_tgl,
    input  wire [15:0] dma_addr,
    input  wire        dma_we,
    input  wire [7:0]  dma_wdata,
    input  wire        dma_rom,
    output wire        dma_done_tgl,
    output wire [7:0]  dma_rdata,
    input  wire        dbg_busy,
    output wire        win_port_use,
    output wire [15:0] win_port_addr,
    output wire        win_port_rom,
    output wire        win_port_we,
    output wire [7:0]  win_port_wdata,
    input  wire        port_req,
    input  wire [15:0] port_addr,
    input  wire        port_rom,
    input  wire        port_we,
    input  wire [7:0]  port_wdata,
    output wire [7:0]  ram_rdata,
    output wire [3:0]  pix_color,
    output wire [9:0]  pix_x,
    output wire [8:0]  pix_y,
    output wire signed [23:0] audio_l,
    output wire signed [23:0] audio_r,
    input  wire        cw_we,
    input  wire        cw_re,
    input  wire [16:0] cw_addr,
    input  wire [7:0]  cw_wdata,
    output wire [7:0]  cw_rdata,
    output wire        cw_ack,
    output wire        cw_irq,
    output wire        px_we,
    output wire        px_re,
    input  wire [7:0]  px_rdata,
    input  wire        px_ev_vsync,
    input  wire        px_ev_flip,
    input  wire [31:0] build,
    input  wire [63:0] ddr_cal,
    input  wire        dbg_re,
    input  wire [11:0] dbg_addr,
    output wire [31:0] j_rdata,
    output wire        j_rvalid,
    output wire [26:0] e_addr,
    output wire [2:0]  e_cmd,
    output wire        e_en,
    input  wire        e_rdy,
    output wire        drv_tgl,
    output wire [25:0] drv_addr,
    output wire        drv_we,
    output wire [31:0] drv_wdata,
    output wire [3:0]  drv_be,
    input  wire        drv_done_tgl,
    input  wire [127:0] drv_rdata,
    output wire [127:0] e_wdf_data,
    output wire [15:0] e_wdf_mask,
    output wire        e_wdf_wren,
    output wire [26:0] c_addr,
    output wire [2:0]  c_cmd,
    output wire        c_en,
    input  wire        c_rdy,
    input  wire [127:0] c_rd_data,
    input  wire        c_rd_valid,
    output wire [127:0] c_wdf_data,
    output wire [15:0] c_wdf_mask,
    output wire        c_wdf_wren,
    input  wire        tp_read_pin,
    input  wire        tp_sense_pin,
    output wire        tp_motor_on,
    output wire        tp_write,
    output wire        tp_sense_pull,
    output wire [7:0]  tp_pin,
    output wire        av_v60
);
    wire [7:0]  ctrl;
    wire [2:0]  r_model, r_cpux;
    wire [3:0]  r_sel;
    wire [1:0]  r_spcpu, r_phos, r_ramsz;
    wire        r_diag, r_hz, r_keymode, r_spram;
    wire [15:0] r_pad1, r_pad2;
    wire [39:0] r_padkey;
    wire [31:0] fb_base, fb_stride;
    wire [95:0] r_keymx;
    wire        d_en, d_4040, d_led_e;
    wire [1:0]  d_ro, d_mnt, d_clr, d_dirty, d_led;
    wire [31:0] d_sz0, d_sz1, d_bs0, d_bs1;
    wire        d_ev_tgl, d_ev_unit;
    wire [7:0]  d_ev_chunk;
    wire        r_tplay, r_tseek;
    wire [31:0] r_tbase;
    wire [24:0] r_tpos;
    wire [7:0]  r_tpin;

    (* ASYNC_REG = "TRUE" *) reg [7:0] ctrl_s1 = 8'd0, ctrl_s2 = 8'd0;
    (* ASYNC_REG = "TRUE" *) reg [7:0] set_s1 = 8'd0, set_s2 = 8'd0;
    (* ASYNC_REG = "TRUE" *) reg [95:0] km_s1 = 96'd0, km_s2 = 96'd0;
    always @(posedge sys_clk) begin
        ctrl_s1 <= ctrl; ctrl_s2 <= ctrl_s1;
        set_s1 <= {r_ramsz, r_hz, r_cpux[0], r_sel[2:0]};
        set_s2 <= set_s1;
        km_s1 <= r_keymx; km_s2 <= km_s1;
    end
    wire       hz50_s = set_s2[4];
    wire [1:0] ramsz_s = set_s2[7:6];
    assign av_v60 = ~hz50_s;

    wire rst_m = sys_rst | reset_req | ctrl_s2[0];
    wire hold = halt_req | ctrl_s2[1];
    assign halted = hold;
    assign running = ~rst_m;

    wire stall;
    wire clk_m;
    wire ce_m = ~stall & ~rst_m;
`ifdef SIM
    assign clk_m = sys_clk & ce_m;
`else
    BUFGCE u_mclk (.I(sys_clk), .CE(ce_m), .O(clk_m));
`endif

    wire [24:0] ram_addr;
    wire [7:0]  ram_data, ram_out;
    wire        ram_ce, ram_we;
    wire        hsync, vsync, hblank_m, vblank_m;
    wire [7:0]  vr, vg, vb;
    wire [17:0] sid_a;
    st_ieee_bus ieee_i, ieee_o;

    wire [7:0] d_data_i, d_atn_i_bus;
    wire       p_atn_i, p_ndac_i, p_nrfd_i, p_dav_i, p_eoi_i;
    wire [7:0] p_data_i;

    wire w_wr, w_hit, w_rom;
    wire [3:0] w_sel;
    wire [15:0] w_ai;
    wire [7:0] w_di, w_do;
    wire        mem_ready;

    cbm_ii_win win (
        .clk(sys_clk),
        .dma_req_tgl(dma_req_tgl), .dma_addr(dma_addr), .dma_we(dma_we), .dma_wdata(dma_wdata), .dma_rom(dma_rom),
        .dma_done_tgl(dma_done_tgl), .dma_rdata(dma_rdata), .dbg_busy(dbg_busy), .rom_sel(r_sel),
        .port_use(win_port_use), .port_addr(win_port_addr), .port_rom(win_port_rom), .port_we(win_port_we),
        .port_wdata(win_port_wdata), .port_rdata(w_do), .mem_ready(mem_ready),
        .p_req(port_req), .p_addr(port_addr), .p_rom(port_rom), .p_we(port_we), .p_wdata(port_wdata),
        .w_wr(w_wr), .w_hit(w_hit), .w_rom(w_rom), .w_sel(w_sel), .w_ai(w_ai), .w_di(w_di)
    );

    // ROM aperture: sel 0/1/2 = 16 KiB chunks of the 0xB000 boot image at 0x1020000; sel 4-7 = drive ROMs
    wire        boot_hit = w_hit & w_rom & (w_sel <= 4'd2);
    wire [24:0] boot_a = 25'h1020000 + {9'd0, w_sel[1:0], w_ai[13:0]};
    wire        ram_hit = w_hit & ~w_rom;
    wire [24:0] ram_a = {9'd0, w_ai};
    wire        win_req = (boot_hit | ram_hit) & port_req;
    wire [7:0]  win_rdata;
    wire        win_ack;
    wire        dr_wr = w_wr & w_hit & w_rom & (w_sel[3:2] == 2'b01);

    assign w_do = (w_rom && w_sel >= 4'd4) ? 8'hFF : win_rdata;
    assign mem_ready = (w_rom && w_sel >= 4'd4) | ~w_hit | win_ack | ~port_req;

    reg       req_q = 1'b0;
    reg [7:0] rd_hold = 8'd0;
    always @(posedge sys_clk) begin
        req_q <= port_req;
        if (req_q) rd_hold <= w_do;
    end
    assign ram_rdata = req_q ? w_do : rd_hold;

    cbm_ii_ram ram (
        .sys_clk(sys_clk), .sys_rst(sys_rst),
        .ram_addr(ram_addr), .ram_ce(ram_ce), .ram_we(ram_we), .ram_out(ram_out), .ram_data(ram_data),
        .stall(stall),
        .win_req(win_req), .win_we(port_we), .win_addr(boot_hit ? boot_a : ram_a), .win_wdata(port_wdata),
        .win_rdata(win_rdata), .win_ack(win_ack),
        .ui_clk(ui_clk), .ui_rst(ui_rst),
        .c_addr(c_addr), .c_cmd(c_cmd), .c_en(c_en), .c_rdy(c_rdy),
        .c_wdf_data(c_wdf_data), .c_wdf_mask(c_wdf_mask), .c_wdf_wren(c_wdf_wren),
        .c_rd_data(c_rd_data), .c_rd_valid(c_rd_valid)
    );

    wire [5:0] joya = {1'b0, joy1[4:0]};
    wire [5:0] joyb = {1'b0, joy2[4:0]};

    cbm2_main mach (
        .model(1'b0), .profile(1'b0), .ntsc(~hz50_s), .newVic(1'b1),
        .cpu2MHz(1'b0), .ramSize(ramsz_s), .copro(2'b00),
        .extbankrom(3'b000), .extbankram(4'b0000),
        .pause(hold), .pause_out(),
        .CLK(hz50_s ? 32'd31527954 : 32'd32727266),
        .clk_sys(clk_m), .reset_n(~rst_m),
        .key_matrix(km_s2), .c64_keys(keys), .kbd_reset(rst_m),
        .joy_en(1'b1), .joya(joy1), .joyb(joy2),
        .pot1(8'hFF), .pot2(8'hFF), .pot3(8'hFF), .pot4(8'hFF),
        .sid_cfg(2'b00), .sid_fc_off(13'd0),
        .sid_ld_clk(clk_m), .sid_ld_addr(12'd0), .sid_ld_data(16'd0), .sid_ld_wr(1'b0),
        .ieee_i(ieee_i), .ieee_o(ieee_o),
        .iec_atn_o(), .iec_clk_o(), .iec_data_o(), .iec_clk_i(1'b1), .iec_data_i(1'b1),
        .ramAddr(ram_addr), .ramData(ram_data), .ramOut(ram_out), .ramCE(ram_ce), .ramWE(ram_we),
        .refresh(), .io_cycle(),
        .hsync(hsync), .vsync(vsync), .hblank(hblank_m), .vblank(vblank_m),
        .r(vr), .g(vg), .b(vb), .audio(sid_a), .sftlk_sense(),
        .erase_colram(1'b0), .erase_colram_addr(10'd0),
        .chrgen_wr(1'b0), .chrgen_addr(14'd0), .chrgen_data(8'd0)
    );

    wire hblank, vblank, ce_pix;
    video_sync_vic sync (
        .clk32(clk_m), .reset(rst_m), .pause(hold),
        .hsync(hsync), .vsync(vsync), .ntsc(~hz50_s), .ntscOld(1'b0), .wide(1'b0),
        .hsync_out(), .vsync_out(), .hblank(hblank), .vblank(vblank), .ce_pix(ce_pix)
    );

    // VIC-II and video_sync_vic advance one pixel every four machine clocks.
    // The writer stores one sample per pixel. PAL shows 382 dots; the row is 384.
    wire [15:0] rgb565 = {vr[7:3], vg[7:2], vb[7:3]};
    wire        pw_quiet, frame_tgl;
    wire [7:0]  fb_latest, fb_seq;
    wire [15:0] fb_over;
    cbm_ii_pixw #(.COLS(384), .LINES(272)) pixw (
        .sys_clk(clk_m), .sys_rst(sys_rst), .dotst(ce_pix), .rgb565(rgb565), .hblank(hblank), .vblank(vblank),
        .quiet(pw_quiet), .frame_tgl(frame_tgl), .latest(fb_latest), .seq(fb_seq), .overruns(fb_over),
        .fb_base(fb_base), .fb_stride(fb_stride),
        .ui_clk(ui_clk), .ui_rst(ui_rst),
        .e_addr(e_addr), .e_cmd(e_cmd), .e_en(e_en), .e_rdy(e_rdy), .e_wdf_data(e_wdf_data),
        .e_wdf_mask(e_wdf_mask), .e_wdf_wren(e_wdf_wren)
    );

    reg [1:0] dph = 2'd0;
    reg [8:0] dx = 9'd0, dy = 9'd0;
    always @(posedge sys_clk) begin
        dph <= dph + 2'd1;
        if (dph == 2'd3) begin
            if (dx == 9'd503) begin
                dx <= 9'd0;
                dy <= (dy == 9'd311) ? 9'd0 : dy + 9'd1;
            end else dx <= dx + 9'd1;
        end
    end
    assign pix_color = 4'd0;
    assign pix_x = {1'b0, dx};
    assign pix_y = dy;

    // SID unsigned 18-bit to signed 24-bit
    wire signed [18:0] sid_s = {1'b0, sid_a} - 19'sd131072;
    reg signed [23:0] a_l = 24'sd0, a_r = 24'sd0;
    (* ASYNC_REG = "TRUE" *) reg [2:0] au_s = 3'b000;
    reg at = 1'b0;
    always @(posedge sys_clk) begin
        a_l <= hold ? 24'sd0 : {sid_s, 5'd0};
        a_r <= hold ? 24'sd0 : {sid_s, 5'd0};
        at <= ~at;
    end
    always @(posedge mclk) begin
        au_s <= {au_s[1:0], at};
    end
    assign audio_l = a_l;
    assign audio_r = a_r;

    assign tp_motor_on = 1'b0;
    assign tp_write = 1'b1;
    assign tp_sense_pull = 1'b0;
    assign tp_pin = 8'd0;

    reg [15:0] frames = 16'd0;
    (* ASYNC_REG = "TRUE" *) reg [2:0] ft_s = 3'b000;
    always @(posedge sys_clk) if (frame_tgl) frames <= frames; // updated from pixw toggle below
    always @(posedge cpu_clk) ft_s <= {ft_s[1:0], frame_tgl};
    wire ev_frame = ft_s[2] ^ ft_s[1];
    always @(posedge sys_clk) begin
        // frame count on pixw toggle, sampled
    end
    reg ft_d = 1'b0;
    always @(posedge sys_clk) begin
        ft_d <= frame_tgl;
        if (frame_tgl != ft_d) frames <= frames + 16'd1;
    end

    wire [7:0] status = {6'd0, hold, rst_m};
    cbm_ii_regs regs (
        .clk(cpu_clk), .we(cw_we), .re(cw_re), .addr(cw_addr), .wdata(cw_wdata), .rdata(cw_rdata), .ack(cw_ack), .irq(cw_irq),
        .build(build), .ddr_cal(ddr_cal), .px_we(px_we), .px_re(px_re), .px_rdata(px_rdata),
        .ev_vsync(px_ev_vsync), .ev_flip(px_ev_flip), .ev_frame(ev_frame),
        .ctrl(ctrl), .model(r_model), .cpu_x(r_cpux), .diag(r_diag), .hz50(r_hz), .phos(r_phos), .ram_sz(r_ramsz), .rom_sel(r_sel),
        .sp_cpu(r_spcpu), .keymode(r_keymode), .sp_ram(r_spram), .pad1(r_pad1), .pad2(r_pad2), .padkey(r_padkey),
        .fb_base(fb_base), .fb_stride(fb_stride), .keymx(r_keymx),
        .status(status), .frames(frames), .cpuaddr(ram_addr[15:0]),
        .fb_latest(fb_latest), .fb_seq(fb_seq), .fb_over(fb_over),
        .d_en(d_en), .d_4040(d_4040), .d_ro(d_ro), .d_mnt_tgl(d_mnt), .d_clr_tgl(d_clr), .d_size0(d_sz0), .d_size1(d_sz1), .d_base0(d_bs0), .d_base1(d_bs1),
        .d_status({d_led, d_dirty}), .d_ev_tgl(d_ev_tgl), .d_ev_chunk(d_ev_chunk), .d_ev_unit(d_ev_unit),
        .t_play(r_tplay), .t_base(r_tbase), .t_seek_pos(r_tpos), .t_seek_tgl(r_tseek), .t_pin(r_tpin),
        .t_pos(25'd0), .t_stat(4'd0), .t_under(8'd0), .t_lines(4'd0)
    );

    cbm_ii_ieee ieee (
        .sys_clk(sys_clk), .cpu_clk(cpu_clk), .rst(rst_m),
        .p_data_o(ieee_o.data), .p_atn_o(ieee_o.atn), .p_ndac_o(ieee_o.ndac), .p_nrfd_o(ieee_o.nrfd), .p_dav_o(ieee_o.dav), .p_eoi_o(ieee_o.eoi),
        .p_data_i(p_data_i), .p_atn_i(p_atn_i), .p_ndac_i(p_ndac_i), .p_nrfd_i(p_nrfd_i), .p_dav_i(p_dav_i), .p_eoi_i(p_eoi_i),
        .r_en(d_en), .r_4040(d_4040), .r_size0(d_sz0), .r_size1(d_sz1), .r_ro(d_ro), .r_mnt_tgl(d_mnt), .r_base0(d_bs0), .r_base1(d_bs1), .r_clr_dirty_tgl(d_clr),
        .s_dirty(d_dirty), .s_led(d_led), .s_led_err(d_led_e), .ev_tgl(d_ev_tgl), .ev_chunk(d_ev_chunk), .ev_unit(d_ev_unit),
        .rom_wr(dr_wr), .rom_sel(~w_sel[1]), .rom_addr({w_sel[0], w_ai[13:0]}), .rom_data(w_di),
        .drv_tgl(drv_tgl), .drv_addr(drv_addr), .drv_we(drv_we), .drv_wdata(drv_wdata), .drv_be(drv_be), .drv_done_tgl(drv_done_tgl), .drv_rdata(drv_rdata)
    );
    assign ieee_i = '{atn: p_atn_i, eoi: p_eoi_i, srq: 1'b1, ren: 1'b1, ifc: 1'b1, dav: p_dav_i, ndac: p_ndac_i, nrfd: p_nrfd_i, data: p_data_i};

    reg [31:0] jd;
    always @* begin
        case (dbg_addr[3:0])
            4'h0: jd = 32'h324D4243;
            4'h1: jd = {24'd0, stall, ctrl_s2[1], halt_req, sys_rst, ctrl_s2[0], reset_req, hold, rst_m};
            4'h2: jd = {16'd0, frames};
            4'h3: jd = {7'd0, ram_addr};
            default: jd = 32'd0;
        endcase
    end
    assign j_rdata = jd;
    assign j_rvalid = 1'b1;
    wire _unused = &{1'b0, dbg_re, pw_quiet, d_led_e, r_model, r_diag, r_phos, r_keymode, r_spram, r_spcpu, r_pad1, r_pad2, r_padkey,
                     r_tplay, r_tseek, r_tbase, r_tpos, r_tpin, tp_read_pin, tp_sense_pin, joya, joyb, hblank_m, vblank_m,
                     d_data_i, d_atn_i_bus, 1'b0};
endmodule
