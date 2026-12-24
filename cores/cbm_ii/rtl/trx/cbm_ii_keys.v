// The CBM-II keyboard matrix (16 columns x 6 rows). The MiSTer core scans PS/2; this board gives the host's C64 matrix
// and, when the app writes them, the 96 USB-held keys (cbm_ii_regs 0x170-0x17B). A pressed key pulls its PCx line low when
// the matching PAx / PBx column is low, as cbm2_keyboard.vhd does. Combinational. Written for this project.
`timescale 1ns / 1ps
module cbm_ii_keys (
    input  wire [7:0]  pai,
    input  wire [7:0]  pbi,
    output wire [5:0]  pco,
    input  wire [95:0] keys,            // bit row*16+col, 1 = down; USB held set from the app, else 0
    input  wire [63:0] c64,             // host C64 matrix, bit col*8+row, 1 = down
    output wire        sftlk_sense
);
    // C64 fallback: letters, digits and the keys the C64 has, onto the CBM-II matrix. USB keys win when any USB bit is set.
    wire usb = |keys;
    wire [95:0] k;
    // helper: C64 index
    wire k_del = c64[0], k_ret = c64[1], k_crr = c64[2], k_f7 = c64[3], k_f1 = c64[4], k_f3 = c64[5], k_f5 = c64[6], k_crd = c64[7];
    wire k_3 = c64[8], k_w = c64[9], k_a = c64[10], k_4 = c64[11], k_z = c64[12], k_s = c64[13], k_e = c64[14], k_lsh = c64[15];
    wire k_5 = c64[16], k_r = c64[17], k_d = c64[18], k_6 = c64[19], k_c = c64[20], k_f = c64[21], k_t = c64[22], k_x = c64[23];
    wire k_7 = c64[24], k_y = c64[25], k_g = c64[26], k_8 = c64[27], k_b = c64[28], k_h = c64[29], k_u = c64[30], k_v = c64[31];
    wire k_9 = c64[32], k_i = c64[33], k_j = c64[34], k_0 = c64[35], k_m = c64[36], k_k = c64[37], k_o = c64[38], k_n = c64[39];
    wire k_plus = c64[40], k_p = c64[41], k_l = c64[42], k_minus = c64[43], k_dot = c64[44], k_colon = c64[45], k_at = c64[46], k_comma = c64[47];
    wire k_pound = c64[48], k_star = c64[49], k_semi = c64[50], k_home = c64[51], k_rsh = c64[52], k_eq = c64[53], k_up = c64[54], k_slash = c64[55];
    wire k_1 = c64[56], k_lar = c64[57], k_ctrl = c64[58], k_2 = c64[59], k_spc = c64[60], k_cbm = c64[61], k_q = c64[62], k_stop = c64[63];
    wire sh = k_lsh | k_rsh;
    // row 0: F1 F2 F3 F4 F5 F6 F7 F8 F9 F10 CuD CuU HOM RVS GRA RUN
    wire [15:0] r0 = {k_stop, 1'b0, 1'b0, k_home, k_crd, k_crr, k_f1, k_f7, k_f7, k_f5, k_f5, k_f3, k_f3, k_f1, k_f1, k_f1};
    // row 1: ESC 1 2 3 4 5 7 8 9 0 = CuL ...
    wire [15:0] r1 = {1'b0, k_star, 1'b0, 1'b0, sh & k_crr, k_eq, k_0, k_9, k_8, k_7, k_5, k_4, k_3, k_2, k_1, k_lar};
    // row 2: TAB Q W E R 6 U I O - <- CuR
    wire [15:0] r2 = {1'b0, 1'b0, 1'b0, 1'b0, k_crr & ~sh, k_lar, k_minus, k_o, k_i, k_u, k_6, k_r, k_e, k_w, k_q, k_ctrl};
    // row 3: unused A S D T Y J K L P ] DEL
    wire [15:0] r3 = {k_plus, 1'b0, 1'b0, 1'b0, k_del, k_colon, k_p, k_l, k_k, k_j, k_y, k_t, k_d, k_s, k_a, 1'b0};
    // row 4: SHI Z X F G H M , ; [ RET C=
    wire [15:0] r4 = {k_ret, 1'b0, 1'b0, 1'b0, k_cbm, k_ret, k_at, k_semi, k_comma, k_m, k_h, k_g, k_f, k_x, k_z, sh};
    // row 5: CTR unused C V B N SPA . / ' PI
    wire [15:0] r5 = {1'b0, 1'b0, 1'b0, 1'b0, k_pound, k_slash, k_dot, k_spc, k_n, k_b, k_v, k_c, 1'b0, k_ctrl, 1'b0, 1'b0};
    wire [95:0] fb = {r5, r4, r3, r2, r1, r0};
    assign k = usb ? keys : fb;
    assign sftlk_sense = 1'b0;

    function hit;
        input [15:0] row;
        input [7:0] pb;
        input [7:0] pa;
        integer i;
        begin
            hit = 1'b1;
            for (i = 0; i < 8; i = i + 1) begin
                if (row[i] && !pb[i]) hit = 1'b0;
                if (row[8 + i] && !pa[i]) hit = 1'b0;
            end
        end
    endfunction
    assign pco[0] = hit(k[15:0], pbi, pai);
    assign pco[1] = hit(k[31:16], pbi, pai);
    assign pco[2] = hit(k[47:32], pbi, pai);
    assign pco[3] = hit(k[63:48], pbi, pai);
    assign pco[4] = hit(k[79:64], pbi, pai);
    assign pco[5] = hit(k[95:80], pbi, pai);
endmodule
