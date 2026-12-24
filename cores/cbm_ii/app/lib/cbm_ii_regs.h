// Register offsets in the core window (0x101A0000). Match cores/cbm_ii/rtl/trx/cbm_ii_regs.v.
#ifndef CBM_II_REGS_H
#define CBM_II_REGS_H

#define CBM_CTRL        0x0A0
#define CBM_STATUS      0x0A4
#define CBM_HZ          0x0A5
#define CBM_RAMSZ       0x0A7
#define CBM_FRAMES      0x0A8
#define CBM_ROM_SEL     0x0B0
#define CBM_FB_LATEST   0x0C0
#define CBM_FB_BASE     0x0C4
#define CBM_FB_STRIDE   0x0C8
#define CBM_DRV_CTL     0x0D0
#define CBM_DRV_RO      0x0D1
#define CBM_DRV_MNT     0x0D2
#define CBM_DRV_CLR     0x0D3
#define CBM_DRV_ST      0x0D4
#define CBM_DRV_SIZE0   0x0D8
#define CBM_DRV_BASE0   0x0E0
#define CBM_KEY0        0x170
#define CBM_FB_ADDR     0x01C00000u
#define CBM_DRV_IMG0    0x01100000u
#define CBM_DRV_IMG1    0x01220000u
#define CBM_DRV_IMG_MAX 0x00120000u
#define CBM_BOOT_BYTES  0xB000u
#define CBM_DDR_WINDOW  0x01000000u

#endif
