// SPDX-License-Identifier: GPL-3.0-or-later
// The CBM-II library: hold and release the machine, load the boot image, mount the IEEE drives.
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "libapi.h"
#include "libfmt.h"
#include "core_hooks.h"
#include "cbm_ii_regs.h"

namespace {

const LibApi *g_api;

enum { W = 384, H = 272, BOOT = CBM_BOOT_BYTES, SYS_PAL = 0, SYS_NTSC = 1, SYS_PAL60 = 2 };
enum { DRV_OFF = 0, DRV_4040 = 1, DRV_8250 = 2 };

struct Drive {
    SvcFile *file;
    uint32_t size;
    bool ro;
    char path[200];
};
Drive g_drv[2];
uint8_t g_boot[BOOT];
bool g_boot_any;

void say(const char *text)
{
    if (g_api && g_api->log) g_api->log(text);
}

int fail_msg(char *msg, int msglen, const char *why)
{
    if (msg && msglen > 0) snprintf(msg, (size_t)msglen, "%s", why);
    return 1;
}

int fail_op(OpOut &o, const char *why)
{
    if (o.msg && o.msglen > 0) snprintf(o.msg, (size_t)o.msglen, "%s", why);
    return OPE_FAILED;
}

uint8_t rd(uint32_t off) { return g_api->io->rd(off); }
void wr(uint32_t off, uint8_t v) { g_api->io->wr(off, v); }

void wr32(uint32_t off, uint32_t v)
{
    for (int i = 0; i < 4; i++) wr(off + (uint32_t)i, (uint8_t)(v >> (8 * i)));
}

int put_aperture(int sel, uint32_t off, const uint8_t *data, uint32_t n, char *msg, int msglen)
{
    if (!g_api || !g_api->io || !g_api->io->rom_write) return fail_msg(msg, msglen, "No ROM window");
    wr(CBM_ROM_SEL, (uint8_t)sel);
    if (rd(CBM_ROM_SEL) != (uint8_t)sel) return fail_msg(msg, msglen, "The core did not take ROM_SEL");
    g_api->io->rom_write(off, data, n);
    uint8_t *back = (uint8_t *)malloc(n ? n : 1);
    if (!back) return fail_msg(msg, msglen, "Out of memory");
    g_api->io->rom_read(off, back, n);
    int bad = memcmp(back, data, n) != 0;
    free(back);
    return bad ? fail_msg(msg, msglen, "ROM read-back differs") : 0;
}

int put_boot_image(char *msg, int msglen)
{
    uint32_t left = BOOT;
    for (int sel = 0; sel < 3; sel++) {
        uint32_t n = left > 16384u ? 16384u : left;
        if (put_aperture(sel, 0, g_boot + sel * 16384, n, msg, msglen)) return 1;
        left -= n;
    }
    g_boot_any = true;
    say("[cbm_ii] boot image placed");
    return 0;
}

int take_blob(const OpArgs &a, uint32_t want, char *msg, int msglen)
{
    if (a.n < 1 || !a.p(0) || a.len(0) != want) return fail_msg(msg, msglen, "ROM size is wrong");
    return 0;
}

int op_put_boot(CoreCtx *, const OpArgs &a, OpOut &o)
{
    if (take_blob(a, BOOT, o.msg, o.msglen)) return OPE_FAILED;
    memcpy(g_boot, a.p(0), BOOT);
    return put_boot_image(o.msg, o.msglen) ? OPE_FAILED : OPE_OK;
}

int op_put_basic(CoreCtx *, const OpArgs &a, OpOut &o)
{
    if (take_blob(a, 16384, o.msg, o.msglen)) return OPE_FAILED;
    memcpy(g_boot + 0x0000, a.p(0), 16384);
    memcpy(g_boot + 0x4000, a.p(0), 16384);
    return put_boot_image(o.msg, o.msglen) ? OPE_FAILED : OPE_OK;
}

int op_put_kernal(CoreCtx *, const OpArgs &a, OpOut &o)
{
    if (take_blob(a, 8192, o.msg, o.msglen)) return OPE_FAILED;
    memcpy(g_boot + 0x8000, a.p(0), 8192);
    return put_boot_image(o.msg, o.msglen) ? OPE_FAILED : OPE_OK;
}

int op_put_char(CoreCtx *, const OpArgs &a, OpOut &o)
{
    if (take_blob(a, 4096, o.msg, o.msglen)) return OPE_FAILED;
    memcpy(g_boot + 0xA000, a.p(0), 4096);
    return put_boot_image(o.msg, o.msglen) ? OPE_FAILED : OPE_OK;
}

int put_drive_rom(const OpArgs &a, uint32_t want, int sel, uint32_t off, OpOut &o)
{
    if (take_blob(a, want, o.msg, o.msglen)) return OPE_FAILED;
    return put_aperture(sel, off, a.p(0), want, o.msg, o.msglen) ? OPE_FAILED : OPE_OK;
}
int op_put_dos4040(CoreCtx *, const OpArgs &a, OpOut &o) { return put_drive_rom(a, 12288, 4, 0x1000, o); }
int op_put_ctl4040(CoreCtx *, const OpArgs &a, OpOut &o) { return put_drive_rom(a, 2048, 5, 0, o); }
int op_put_dos8250(CoreCtx *, const OpArgs &a, OpOut &o) { return put_drive_rom(a, 16384, 6, 0, o); }
int op_put_ctl8250(CoreCtx *, const OpArgs &a, OpOut &o) { return put_drive_rom(a, 2048, 7, 0, o); }

int set_system_op(CoreCtx *, const OpArgs &a, OpOut &o)
{
    if (!g_api->io || !g_api->board) return fail_op(o, "No register window or board service");
    int v = a.i(0);
    if (v < SYS_PAL || v > SYS_PAL60) v = SYS_PAL;
    g_api->board->video_set_system(v);
    wr(CBM_HZ, v == SYS_PAL ? 1 : 0);
    return OPE_OK;
}

int drv_kind(uint32_t n)
{
    if (n == 174848 || n == 175531 || n == 196608 || n == 197376) return DRV_4040;
    if (n == 533248 || n == 1066496) return DRV_8250;
    return DRV_OFF;
}

uint32_t drv_base(int d) { return d ? CBM_DRV_IMG1 : CBM_DRV_IMG0; }

int writeback(int d, char *msg, int msglen)
{
    Drive &dr = g_drv[d];
    if (!dr.file) return 0;
    wr(CBM_DRV_CLR, (uint8_t)(1u << d));
    uint8_t *buf = (uint8_t *)malloc(4096);
    if (!buf) return fail_msg(msg, msglen, "Out of memory");
    for (uint32_t off = 0; off < dr.size; off += 4096) {
        uint32_t n = dr.size - off < 4096 ? dr.size - off : 4096;
        g_api->io->ddr_read(drv_base(d) - CBM_DDR_WINDOW + off, buf, n);
        if (!g_api->fs->write(dr.file, off, buf, n)) {
            free(buf);
            return fail_msg(msg, msglen, "Cannot write the disk image");
        }
    }
    free(buf);
    return g_api->fs->sync(dr.file) ? 0 : fail_msg(msg, msglen, "Cannot sync the disk image");
}

int eject_drive(int d, char *msg, int msglen)
{
    Drive &dr = g_drv[d];
    if (!dr.file) return 0;
    if ((rd(CBM_DRV_ST) >> d) & 1) {
        if (writeback(d, msg, msglen)) return 1;
    }
    wr32(CBM_DRV_SIZE0 + 4u * (uint32_t)d, 0);
    wr(CBM_DRV_MNT, (uint8_t)(1u << d));
    g_api->fs->close(dr.file);
    dr.file = 0;
    dr.size = 0;
    dr.path[0] = 0;
    if (g_api->ctx && g_api->ctx->mount_notify) g_api->ctx->mount_notify(d ? "Drive 8.1" : "Drive 8");
    return 0;
}

const char *spec_path(const char *spec)
{
    if (!spec) return "";
    if (!strncmp(spec, "ro ", 3)) return spec + 3;
    return spec;
}

int mount_drive(int d, const char *spec, char *msg, int msglen)
{
    const char *path = spec_path(spec);
    if (!path[0] || path[0] != '/') return fail_msg(msg, msglen, "Disk path must start with /");
    if (!g_api->fs) return fail_msg(msg, msglen, "No file service");
    SvcFile *f = g_api->fs->open(path, strncmp(spec, "ro ", 3) != 0);
    bool ro = false;
    if (!f) {
        f = g_api->fs->open(path, false);
        ro = true;
    }
    if (!f) return fail_msg(msg, msglen, "Cannot open the disk image");
    ro = ro || !g_api->fs->writable(f);
    uint32_t n = (uint32_t)g_api->fs->fsize(f);
    int kind = drv_kind(n);
    if (kind == DRV_OFF || n > CBM_DRV_IMG_MAX) {
        g_api->fs->close(f);
        return fail_msg(msg, msglen, "Not a D64, D80 or D82");
    }
    if (eject_drive(d, msg, msglen)) {
        g_api->fs->close(f);
        return 1;
    }
    uint8_t *buf = (uint8_t *)malloc(4096);
    if (!buf) {
        g_api->fs->close(f);
        return fail_msg(msg, msglen, "Out of memory");
    }
    for (uint32_t off = 0; off < n; off += 4096) {
        uint32_t k = n - off < 4096 ? n - off : 4096;
        if (!g_api->fs->read(f, off, buf, k)) {
            free(buf);
            g_api->fs->close(f);
            return fail_msg(msg, msglen, "Cannot read the disk image");
        }
        g_api->io->ddr_write(drv_base(d) - CBM_DDR_WINDOW + off, buf, k);
    }
    free(buf);
    Drive &dr = g_drv[d];
    dr.file = f;
    dr.size = n;
    dr.ro = ro;
    snprintf(dr.path, sizeof dr.path, "%s%s", ro ? "ro " : "", path);
    wr32(CBM_DRV_BASE0 + 4u * (uint32_t)d, drv_base(d));
    wr32(CBM_DRV_SIZE0 + 4u * (uint32_t)d, n);
    uint8_t rob = rd(CBM_DRV_RO);
    wr(CBM_DRV_RO, (uint8_t)(ro ? rob | (1u << d) : rob & ~(1u << d)));
    wr(CBM_DRV_CTL, (uint8_t)(kind == DRV_4040 ? 3 : 1));
    wr(CBM_DRV_CLR, (uint8_t)(1u << d));
    wr(CBM_DRV_MNT, (uint8_t)(1u << d));
    if (g_api->ctx && g_api->ctx->mount_notify) g_api->ctx->mount_notify(d ? "Drive 8.1" : "Drive 8");
    return 0;
}

int op_mount0(CoreCtx *, const OpArgs &a, OpOut &o) { return mount_drive(0, a.s(0), o.msg, o.msglen) ? OPE_FAILED : OPE_OK; }
int op_mount1(CoreCtx *, const OpArgs &a, OpOut &o) { return mount_drive(1, a.s(0), o.msg, o.msglen) ? OPE_FAILED : OPE_OK; }
int op_eject0(CoreCtx *, const OpArgs &, OpOut &o) { return eject_drive(0, o.msg, o.msglen) ? OPE_FAILED : OPE_OK; }
int op_eject1(CoreCtx *, const OpArgs &, OpOut &o) { return eject_drive(1, o.msg, o.msglen) ? OPE_FAILED : OPE_OK; }

const char *drive8(CoreCtx *) { return g_drv[0].file ? g_drv[0].path : ""; }
const char *drive81(CoreCtx *) { return g_drv[1].file ? g_drv[1].path : ""; }

int hook_init(char *msg, int msglen)
{
    if (!g_api || !g_api->io) return fail_msg(msg, msglen, "No register window");
    wr(CBM_CTRL, (uint8_t)(rd(CBM_CTRL) | 1u));
    if (g_api->io->mode_reset) g_api->io->mode_reset(true);
    return 0;
}
int hook_release(char *msg, int msglen)
{
    if (!g_api || !g_api->io) return fail_msg(msg, msglen, "No register window");
    wr(CBM_CTRL, (uint8_t)(rd(CBM_CTRL) & ~1u));
    if (g_api->io->mode_reset) g_api->io->mode_reset(false);
    return 0;
}
int hook_start(char *, int)
{
    if (g_api && g_api->board && g_api->io) {
        g_api->board->video_set_system(SYS_PAL);
        wr(CBM_HZ, 1);
    }
    return 0;
}
int hook_flush(char *msg, int msglen)
{
    uint8_t st = g_api && g_api->io ? rd(CBM_DRV_ST) : 0;
    for (int d = 0; d < 2; d++) {
        if (((st >> d) & 1) && g_drv[d].file && writeback(d, msg, msglen)) return 1;
    }
    return 0;
}
bool hook_pending(void)
{
    return g_api && g_api->io && (rd(CBM_DRV_ST) & 3) != 0;
}
int hook_slot_spec(int slot, char *buf, int n)
{
    if (slot < 0 || slot > 1 || !buf || n <= 0) return 0;
    if (!g_drv[slot].file) { buf[0] = 0; return 0; }
    int len = (int)strlen(g_drv[slot].path);
    if (len >= n) return -1;
    memcpy(buf, g_drv[slot].path, (size_t)len + 1);
    return len;
}
int hook_slot_mount(int slot, const char *spec, char *msg, int msglen)
{
    if (slot < 0 || slot > 1) return fail_msg(msg, msglen, "No such drive");
    return mount_drive(slot, spec, msg, msglen);
}
int hook_slot_eject(int slot, char *msg, int msglen)
{
    if (slot < 0 || slot > 1) return fail_msg(msg, msglen, "No such drive");
    return eject_drive(slot, msg, msglen);
}

const ArgSpec rom_arg[] = { ARG_BLOB("data") };
const ArgSpec path_arg[] = { ARG_PATH("path") };
const ArgSpec system_arg[] = { ARG_INT("value", SYS_PAL, SYS_PAL60) };
const LibOpDecl ops[] = {
    { "cbm_ii.set_system", system_arg, 1, set_system_op },
    { "cbm_ii.put_boot", rom_arg, 1, op_put_boot },
    { "cbm_ii.put_basic", rom_arg, 1, op_put_basic },
    { "cbm_ii.put_kernal", rom_arg, 1, op_put_kernal },
    { "cbm_ii.put_char", rom_arg, 1, op_put_char },
    { "cbm_ii.put_dos4040", rom_arg, 1, op_put_dos4040 },
    { "cbm_ii.put_ctl4040", rom_arg, 1, op_put_ctl4040 },
    { "cbm_ii.put_dos8250", rom_arg, 1, op_put_dos8250 },
    { "cbm_ii.put_ctl8250", rom_arg, 1, op_put_ctl8250 },
    { "cbm_ii.mount_d0", path_arg, 1, op_mount0 },
    { "cbm_ii.mount_d1", path_arg, 1, op_mount1 },
    { "cbm_ii.eject_d0", nullptr, 0, op_eject0 },
    { "cbm_ii.eject_d1", nullptr, 0, op_eject1 },
};
const LibStateDecl states[] = {
    { "cbm_ii.drive8", drive8 },
    { "cbm_ii.drive81", drive81 },
};

const CoreHooks hooks = {
    offsetof(CoreHooks, menu_video),
    hook_init, hook_release, 0, 0, hook_flush, hook_pending,
    hook_start, 0, 0,
    hook_slot_spec, hook_slot_mount, hook_slot_eject
};
const LibExportDecl exports[] = { { "corehooks", 1, &hooks, (uint32_t)offsetof(CoreHooks, menu_video) } };

}  // namespace

extern "C" int cbm_ii_register(const LibApi *api, LibRecord *out)
{
    if (!api || api->abi_major != U2A_ABI_MAJOR) return 1;
    g_api = api;
    memset(g_drv, 0, sizeof g_drv);
    memset(g_boot, 0, sizeof g_boot);
    g_boot_any = false;
    out->ops = ops;
    out->nops = (int)(sizeof ops / sizeof ops[0]);
    out->states = states;
    out->nstates = 2;
    out->export_list = exports;
    out->nexport_list = 1;
    return 0;
}
