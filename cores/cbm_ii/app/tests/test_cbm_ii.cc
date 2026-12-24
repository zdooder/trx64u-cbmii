// Host test of the CBM-II library: register, hold/release, and the video-system write.
#include <stdio.h>
#include <string.h>
#include "libapi.h"
#include "libfmt.h"
#include "core_hooks.h"
#include "cbm_ii_regs.h"

extern "C" int cbm_ii_register(const LibApi *api, LibRecord *out);

static int fails;
#define CHECK(c) do { const bool ok_ = (c); printf("%s line %d: %s\n", ok_ ? "ok  " : "FAIL", __LINE__, #c); fails += !ok_; } while (0)

static uint8_t regs[0x10000];
static int board_sys = -1, video_format_calls = 0;
static uint8_t io_rd(uint32_t r) { return r < sizeof regs ? regs[r] : 0; }
static void io_wr(uint32_t r, uint8_t v) { if (r < sizeof regs) regs[r] = v; }
static void io_video_format(uint8_t) { video_format_calls++; }
static void board_video_set_system(int sys) { board_sys = sys; }

int main()
{
    SvcIo io;
    SvcBoard board;
    LibApi api;
    LibRecord rec;
    memset(&io, 0, sizeof io);
    memset(&board, 0, sizeof board);
    memset(&api, 0, sizeof api);
    memset(&rec, 0, sizeof rec);
    io.size = sizeof io;
    io.rd = io_rd;
    io.wr = io_wr;
    io.video_format = io_video_format;
    board.size = sizeof board;
    board.video_set_system = board_video_set_system;
    api.struct_size = sizeof api;
    api.abi_major = U2A_ABI_MAJOR;
    api.abi_minor = U2A_BASE_MINOR;
    api.io = &io;
    api.board = &board;

    CHECK(cbm_ii_register(&api, &rec) == 0);
    CHECK(rec.nexport_list == 1 && strcmp(rec.export_list[0].name, "corehooks") == 0);
    const CoreHooks *h = (const CoreHooks *)rec.export_list[0].table;
    CHECK(h && h->init && h->release && h->start && h->slot_mount);
    if (!h || !h->init || !h->release) {
        printf("test_cbm_ii: FAILED\n");
        return 1;
    }

    char msg[80] = "";
    regs[CBM_CTRL] = 0x02;
    CHECK(h->init(msg, sizeof msg) == 0 && regs[CBM_CTRL] == 0x03);
    CHECK(h->release(msg, sizeof msg) == 0 && regs[CBM_CTRL] == 0x02);

    OpArgs a;
    OpOut o;
    memset(&a, 0, sizeof a);
    memset(&o, 0, sizeof o);
    a.n = 1;
    a.iv[0] = 1;
    o.msg = msg;
    o.msglen = sizeof msg;
    int found = 0;
    for (int i = 0; i < rec.nops; i++) {
        if (strcmp(rec.ops[i].name, "cbm_ii.set_system") == 0) {
            found = 1;
            CHECK(rec.ops[i].fn(0, a, o) == OPE_OK && board_sys == 1 && regs[CBM_HZ] == 0);
        }
    }
    CHECK(found && video_format_calls == 0);

    api.abi_major = U2A_ABI_MAJOR + 1;
    CHECK(cbm_ii_register(&api, &rec) != 0);

    printf(fails ? "test_cbm_ii: FAILED\n" : "test_cbm_ii: ok\n");
    return fails ? 1 : 0;
}
