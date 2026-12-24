// SPDX-License-Identifier: GPL-3.0-or-later
// The CBM-II large core. Port list: blocks/host-platform/large-core-host/contract/layer2_ports.txt.
// The machine is MiSTer CBM-II (cores/cbm_ii/rtl). RAM and the boot image live in DDR2 on c_*. The picture is a 384 x 272
// RGB565 frame buffer written through e_* (cbm_ii_pixw). The IEEE 4040 / 8250 drive uses the host drive DDR2 port.
// Halt: c64_halt_req already carries the app stop; do not OR app_pause or app_stop into it.
// The large-core build renames this module to layer2.
`timescale 1ns / 1ps
module layer2_cbm_ii (
    input  wire IEC_ATN_I,
    input  wire IEC_CLOCK_I,
    input  wire IEC_DATA_I,
    input  wire SLOT_DMAn,
    input  wire SLOT_EXROMn,
    input  wire SLOT_GAMEn,
    input  wire SLOT_IRQn,
    input  wire SLOT_NMIn,
    input  wire SLOT_RST_I,
    input  wire adc_bclk,
    input  wire adc_lrck,
    input  wire adc_sdo,
    input  wire ap_gnt,
    input  wire app_cart_force_tgl,
    input  wire app_cart_kill_tgl,
    input  wire app_pause,
    input  wire app_stop,
    input  wire audio_sample_en,
    input  wire c2n_motor_i,
    input  wire c2n_read_i,
    input  wire c2n_sense_i,
    input  wire c2n_write_i,
    input  wire c64_freeze,
    input  wire c64_gclk,
    input  wire c64_halt_req,
    input  wire c64_restore,
    input  wire c_rd_valid,
    input  wire c_rdy,
    input  wire c_wdf_rdy,
    input  wire core_reset_req,
    input  wire cpu_clk,
    input  wire cpu_rst,
    input  wire cw_re,
    input  wire cw_we,
    input  wire dbg_re,
    input  wire dbg_trx_sel,
    input  wire dbg_we,
    input  wire ddr_calib,
    input  wire dma_bus,
    input  wire dma_req_tgl,
    input  wire dma_rom,
    input  wire dma_we,
    input  wire drv_c64_rst_n,
    input  wire drv_c64_stop,
    input  wire drv_done_tgl,
    input  wire drv_io_rd,
    input  wire drv_io_wr,
    input  wire drv_t16,
    input  wire drv_t1k,
    input  wire drv_t4,
    input  wire e_rd_valid,
    input  wire e_rdy,
    input  wire gcr_io_rd,
    input  wire gcr_io_wr,
    input  wire iec_port_off,
    input  wire iec_rst_n_cpu,
    input  wire mclk,
    input  wire mclk_rst,
    input  wire port_req,
    input  wire port_rom,
    input  wire port_we,
    input  wire pp_grant,
    input  wire pp_ready,
    input  wire px_ev_flip,
    input  wire px_ev_vsync,
    input  wire reu_cmd_ready,
    input  wire reu_rdata_valid,
    input  wire sid2x_clk,
    input  wire sidcv_we,
    input  wire smp_en,
    input  wire smp_f_done_tgl,
    input  wire snp_rack,
    input  wire snp_req,
    input  wire snp_rwn,
    input  wire stop_tgl,
    input  wire sys_clk,
    input  wire sys_rst,
    input  wire turbo_upd,
    input  wire ui_clk,
    input  wire ui_rst,
    input  wire [11:0] sidcv_addr,
    input  wire [127:0] c_rd_data,
    input  wire [127:0] drv_done_rdata,
    input  wire [15:0] dma_addr,
    input  wire [15:0] port_addr,
    input  wire [15:0] reu_rdata,
    input  wire [15:0] sid_base,
    input  wire [15:0] sid_mask,
    input  wire [16:0] cw_addr,
    input  wire [1:0] drv_halt_s,
    input  wire [1:0] mc_halt_s,
    input  wire [1:0] sid_res,
    input  wire [1:0] sid_waves,
    input  wire [1:0] vmode_sys,
    input  wire [23:0] dbg_addr,
    input  wire [23:0] drv_io_addr,
    input  wire [23:0] gcr_io_addr,
    input  wire [25:0] snp_addr,
    input  wire [2:0] sid_split,
    input  wire [31:0] dbg_wdata,
    input  wire [31:0] host_caps,
    input  wire [31:0] sid_gains,
    input  wire [31:0] sid_gains2,
    input  wire [31:0] smp_f_data,
    input  wire [31:0] snp_rdata,
    input  wire [31:0] snp_wdata,
    input  wire [31:0] usr_access,
    input  wire [3:0] paddle_cmp_i,
    input  wire [3:0] reu_s2,
    input  wire [3:0] sid_digi,
    input  wire [3:0] snp_be,
    input  wire [4:0] c64_joy1,
    input  wire [4:0] c64_joy2,
    input  wire [4:0] machine_ctl,
    input  wire [4:0] sid_lv_addr,
    input  wire [5:0] app_s2,
    input  wire [63:0] c64_keys,
    input  wire [63:0] ddr_cal,
    input  wire [7:0] SLOT_DATA,
    input  wire [7:0] bus_m_s2,
    input  wire [7:0] cart_type_s2,
    input  wire [7:0] cw_wdata,
    input  wire [7:0] dma_wdata,
    input  wire [7:0] drv_io_wdata,
    input  wire [7:0] gcr_io_wdata,
    input  wire [7:0] port_wdata,
    input  wire [7:0] px_rdata,
    input  wire [7:0] sidcv_wdata,
    input  wire [7:0] snp_dack_tag,
    input  wire [7:0] snp_rack_tag,
    input  wire [7:0] snp_tag,
    input  wire [7:0] turbo_en,
    input  wire [7:0] turbo_prefer,
    input  wire [9:0] cram_addr,
    output wire IEC_ATN_O,
    output wire IEC_CLOCK_O,
    output wire IEC_DATA_O,
    output wire SLOT_ADDRDIR,
    output wire SLOT_ADDROEn,
    output wire SLOT_BA,
    output wire SLOT_DATADIR,
    output wire SLOT_DATAOEn,
    output wire SLOT_DOTCLK,
    output wire SLOT_IO1n,
    output wire SLOT_IO2n,
    output wire SLOT_PHI2,
    output wire SLOT_ROMHn,
    output wire SLOT_ROMLn,
    output wire ap_req,
    output wire c2n_motor_en,
    output wire c2n_motor_o,
    output wire c2n_read_en,
    output wire c2n_read_o,
    output wire c2n_sense_o,
    output wire c2n_write_en,
    output wire c2n_write_o,
    output wire c64_atn_o,
    output wire c64_ce,
    output wire c64_clk_o,
    output wire c64_data_o,
    output wire c64_halted,
    output wire c_en,
    output wire c_wdf_wren,
    output wire cart_active,
    output wire cw_ack,
    output wire cw_irq,
    output wire d7ff_ev,
    output wire dbg_ev,
    output wire dbg_own,
    output wire dbg_stop,
    output wire dma_done_tgl,
    output wire drv_clk_o,
    output wire drv_data_o,
    output wire drv_io_ack,
    output wire drv_io_nc,
    output wire drv_tgl,
    output wire drv_we,
    output wire e_en,
    output wire e_wdf_wren,
    output wire gate_frz,
    output wire gcr_io_ack,
    output wire gcr_io_nc,
    output wire paddle_adj_en,
    output wire paddle_adj_o,
    output wire paddle_dis_en,
    output wire paddle_dis_o,
    output wire pp_eof,
    output wire pp_req,
    output wire pp_valid,
    output wire px_re,
    output wire px_we,
    output wire reu_cmd_valid,
    output wire reu_cmd_we,
    output wire sid_sock1_n,
    output wire sid_sock2_n,
    output wire sid_sock_addr,
    output wire slot_ahi_t,
    output wire slot_d_t,
    output wire slot_rst_o,
    output wire slot_rw,
    output wire smp_f_tgl,
    output wire trx_j_rvalid,
    output wire win_cram_use,
    output wire win_port_rom,
    output wire win_port_use,
    output wire win_port_we,
    output wire [127:0] c_wdf_data,
    output wire [127:0] e_wdf_data,
    output wire [15:0] ap_addr,
    output wire [15:0] c_wdf_mask,
    output wire [15:0] e_wdf_mask,
    output wire [15:0] reu_wdata,
    output wire [15:0] slot_a,
    output wire [15:0] tx_view,
    output wire [15:0] win_port_addr,
    output wire [1:0] reu_wdata_we,
    output wire [23:0] reu_cmd_addr,
    output wire [255:0] drive_dbg,
    output wire [25:0] drv_addr,
    output wire [26:0] c_addr,
    output wire [26:0] e_addr,
    output wire [26:0] smp_f_addr,
    output wire [2:0] c_cmd,
    output wire [2:0] drive_leds_n,
    output wire [2:0] e_cmd,
    output wire [31:0] drv_wdata,
    output wire [31:0] trx_j_rdata,
    output wire [3:0] cram_rdata,
    output wire [3:0] drv_be,
    output wire [3:0] pix_color,
    output wire [4:0] c64_leds,
    output wire [7:0] ap_wdata,
    output wire [7:0] cw_rdata,
    output wire [7:0] d7ff_data,
    output wire [7:0] dma_rdata_q,
    output wire [7:0] drv_io_rdata,
    output wire [7:0] gcr_io_rdata,
    output wire [7:0] pp_data,
    output wire [7:0] ram_rdata,
    output wire [7:0] sid_lv_data,
    output wire [7:0] slot_d_o,
    output wire [7:0] win_port_wdata,
    output wire [8:0] pix_y,
    output wire [9:0] pix_x,
    output wire [9:0] win_cram_addr,
    output wire signed [23:0] audio_l,
    output wire signed [23:0] audio_r
);

    wire running;
    wire halt = c64_halt_req | mc_halt_s[1] | machine_ctl[1];
    cbm_ii_core core (
        .sys_clk(sys_clk), .sys_rst(sys_rst), .cpu_clk(cpu_clk), .mclk(mclk), .ui_clk(ui_clk), .ui_rst(ui_rst),
        .reset_req(core_reset_req), .halt_req(halt), .halted(c64_halted), .running(running),
        .keys(c64_keys), .joy1(c64_joy1), .joy2(c64_joy2),
        .dma_req_tgl(dma_req_tgl), .dma_addr(dma_addr), .dma_we(dma_we), .dma_wdata(dma_wdata), .dma_rom(dma_rom),
        .dma_done_tgl(dma_done_tgl), .dma_rdata(dma_rdata_q), .dbg_busy(dbg_re | dbg_we),
        .win_port_use(win_port_use), .win_port_addr(win_port_addr), .win_port_rom(win_port_rom),
        .win_port_we(win_port_we), .win_port_wdata(win_port_wdata),
        .port_req(port_req), .port_addr(port_addr), .port_rom(port_rom), .port_we(port_we),
        .port_wdata(port_wdata), .ram_rdata(ram_rdata),
        .pix_color(pix_color), .pix_x(pix_x), .pix_y(pix_y), .audio_l(audio_l), .audio_r(audio_r),
        .cw_we(cw_we), .cw_re(cw_re), .cw_addr(cw_addr), .cw_wdata(cw_wdata), .cw_rdata(cw_rdata),
        .cw_ack(cw_ack), .cw_irq(cw_irq),
        .px_we(px_we), .px_re(px_re), .px_rdata(px_rdata), .px_ev_vsync(px_ev_vsync), .px_ev_flip(px_ev_flip),
        .build(usr_access), .ddr_cal(ddr_cal),
        .dbg_re(dbg_re && dbg_trx_sel), .dbg_addr(dbg_addr[11:0]), .j_rdata(trx_j_rdata), .j_rvalid(trx_j_rvalid),
        .e_addr(e_addr), .e_cmd(e_cmd), .e_en(e_en), .e_rdy(e_rdy), .e_wdf_data(e_wdf_data), .e_wdf_mask(e_wdf_mask), .e_wdf_wren(e_wdf_wren),
        .c_addr(c_addr), .c_cmd(c_cmd), .c_en(c_en), .c_rdy(c_rdy), .c_rd_data(c_rd_data), .c_rd_valid(c_rd_valid),
        .c_wdf_data(c_wdf_data), .c_wdf_mask(c_wdf_mask), .c_wdf_wren(c_wdf_wren),
        .drv_tgl(drv_tgl), .drv_addr(drv_addr), .drv_we(drv_we), .drv_wdata(drv_wdata), .drv_be(drv_be),
        .drv_done_tgl(drv_done_tgl), .drv_rdata(drv_done_rdata),
        .tp_read_pin(c2n_read_i), .tp_sense_pin(c2n_sense_i),
        .tp_motor_on(), .tp_write(), .tp_sense_pull(), .tp_pin()
    );

    assign c64_leds = {4'b0000, running};
    cbm_ii_clk_load ld_gclk (.clk(c64_gclk));
    cbm_ii_clk_load ld_sid2 (.clk(sid2x_clk));
    cbm_ii_clk_load ld_adc  (.clk(adc_bclk));
    assign c64_ce = 1'b1;
    assign gate_frz = 1'b1;

    reg drv_ack_r = 1'b0, gcr_ack_r = 1'b0;
    always @(posedge cpu_clk) begin
        drv_ack_r <= drv_io_rd | drv_io_wr;
        gcr_ack_r <= gcr_io_rd | gcr_io_wr;
    end
    assign drv_io_ack = drv_ack_r;
    assign gcr_io_ack = gcr_ack_r;
    assign drv_io_rdata = 8'd0;
    assign gcr_io_rdata = 8'd0;
    assign drv_io_nc = 1'b0;
    assign gcr_io_nc = 1'b0;
    assign drv_clk_o = 1'b1;
    assign drv_data_o = 1'b1;
    assign drive_dbg = 256'd0;
    assign drive_leds_n = 3'b111;
    assign c64_atn_o = 1'b1;
    assign c64_clk_o = 1'b1;
    assign c64_data_o = 1'b1;
    assign IEC_ATN_O = 1'b0;
    assign IEC_CLOCK_O = 1'b0;
    assign IEC_DATA_O = 1'b0;

    assign SLOT_ADDRDIR = 1'b1;
    assign SLOT_ADDROEn = 1'b1;
    assign SLOT_BA = 1'b1;
    assign SLOT_DATADIR = 1'b1;
    assign SLOT_DATAOEn = 1'b1;
    assign SLOT_DOTCLK = 1'b0;
    assign SLOT_IO1n = 1'b1;
    assign SLOT_IO2n = 1'b1;
    assign SLOT_PHI2 = 1'b0;
    assign SLOT_ROMHn = 1'b1;
    assign SLOT_ROMLn = 1'b1;
    assign slot_a = {16{1'b1}};
    assign slot_ahi_t = 1'b1;
    assign slot_d_o = {8{1'b1}};
    assign slot_d_t = 1'b1;
    assign slot_rst_o = 1'b0;
    assign slot_rw = 1'b1;
    assign ap_addr = 16'd0;
    assign ap_req = 1'b0;
    assign ap_wdata = 8'd0;
    assign cart_active = 1'b0;
    assign cram_rdata = 4'd0;
    assign d7ff_data = 8'd0;
    assign d7ff_ev = 1'b0;
    assign dbg_ev = 1'b0;
    assign dbg_own = 1'b0;
    assign dbg_stop = 1'b0;
    assign paddle_adj_en = 1'b0;
    assign paddle_adj_o = 1'b0;
    assign paddle_dis_en = 1'b0;
    assign paddle_dis_o = 1'b0;
    assign pp_data = 8'd0;
    assign pp_eof = 1'b0;
    assign pp_req = 1'b0;
    assign pp_valid = 1'b0;
    assign reu_cmd_addr = 24'd0;
    assign reu_cmd_valid = 1'b0;
    assign reu_cmd_we = 1'b0;
    assign reu_wdata = 16'd0;
    assign reu_wdata_we = 2'd0;
    assign sid_lv_data = 8'd0;
    assign sid_sock1_n = 1'b1;
    assign sid_sock2_n = 1'b1;
    assign sid_sock_addr = 1'b0;
    assign smp_f_addr = 27'd0;
    assign smp_f_tgl = 1'b0;
    assign c2n_motor_en = 1'b0;
    assign c2n_motor_o = 1'b0;
    assign c2n_read_en = 1'b0;
    assign c2n_read_o = 1'b0;
    assign c2n_sense_o = 1'b0;
    assign c2n_write_en = 1'b0;
    assign c2n_write_o = 1'b0;
    assign tx_view = 16'd0;
    assign win_cram_addr = 10'd0;
    assign win_cram_use = 1'b0;

endmodule
