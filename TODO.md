# CBM-II core — remaining work

The core id is `cbm_ii`. The machine that is wired as of this writing is the Professional profile: VIC-II, 1 MHz, PAL unless the video-system setting says otherwise, RAM selectable, IEEE drive 8. The other CBM-II models belong in this same core. They are not selectable yet.

This list is the work still open in this tree.

## 1. Confirm the Professional machine

- [ ] Load the current bitstream and check the 40-column picture: full width, readable BASIC, no repeated left edge.
- [ ] Boot from the P500 ROM set (`boot0.rom`, or `basic.500` / `kernal.500` / `characters.500`).
- [ ] Type on the C64-matrix fallback keyboard. Letters, digits, RETURN, and cursor keys should reach BASIC.
- [ ] Mount a D64 on the 4040 and a D80 or D82 on the 8250, device 8, both units, and load a file.
- [ ] Switch Video system among PAL, NTSC, and PAL-60 and check that the picture and the machine rate follow.
- [ ] Set RAM to 128 KiB, 256 KiB, and 896 KiB. Each takes effect at the next reset.
- [ ] Cold reset and Reload ROMs, reset both return to the boot screen.

## 2. Model options

Register `MODEL` at `0xA1` is stored and then ignored. `cbm_ii_core.sv` hard-wires `.model(1'b0)`, `.profile(1'b0)`, `.cpu2MHz(1'b0)`, and `.newVic(1'b1)`. The menu has no model setting. `gateware.toml` does not describe `MODEL`, so the app cannot bind it yet.

MiSTer presets, and the machine inputs they produce:

| Setting | Machine | Profile | RAM | CPU | Video |
|---|---|---|---|---|---|
| P500 | Professional | low | 128 KiB | 1 MHz | VIC-II, PAL or NTSC |
| B610 | Business | low | 128 KiB | 2 MHz | CRTC, PAL |
| B620 | Business | low | 256 KiB | 2 MHz | CRTC, PAL |
| B710 | Business | high | 128 KiB | 2 MHz | CRTC, NTSC |
| B720 | Business | high | 256 KiB | 2 MHz | CRTC, NTSC |
| Custom | Professional, Business low, or Business high | from the model | 128 / 256 / 896 KiB | Custom chooses 1 or 2 MHz; a preset Business machine is 2 MHz and a preset Professional machine is 1 MHz | 7xx stays NTSC; the others choose PAL or NTSC |

- [ ] Add a model setting, applied at the next reset: P500, B610, B620, B710, B720, and Custom.
- [ ] For Custom, add model (Professional, Business low profile, Business high profile), RAM, and CPU clock.
- [ ] Drive `model`, `profile`, `ramSize`, and `cpu2MHz` from that setting. Keep the choice across a reset hold.
- [ ] Force NTSC for B710 and B720. Leave PAL/NTSC selectable for the other presets.
- [ ] Show VIC-II revision only for a Professional machine. Early is 6567R56A / 6569R1; later is the revision wired today.
- [ ] Describe the new registers in `gateware.toml`, and cover the preset-to-input mapping in the app test.

A model change also changes the ROM bank, the video chip, the picture size, and the clock. Those are the next two sections. The menu can offer the presets before that wiring is finished only if an unfinished model refuses to start and says why.

## 3. Business machines

The CRTC, the 6845, and `video_sync_crtc.sv` are already in the build. The picture path is not.

`cbm2_buslogic` places the system ROM from the model:

- Professional: `0x1020000`
- Business low profile (B6x0): `0x1000000`
- Business high profile (B7x0): `0x1010000`

The ROM window in `cbm_ii_core.sv` always writes the boot image to `0x1020000`. A Business machine would read an empty bank.

The Business character generator is a separate RAM. MiSTer fills it while the B6x0 or B7x0 image loads, from the bytes at image offset `0xA000`, with address bit 16 set for the high-profile bank. This core ties `chrgen_wr` low, so a Business screen would have no characters. The Professional VIC reads its characters from the boot image in DDR2; that path stays as it is.

MiSTer runs a Business machine at 36.000000 MHz and passes `CLK = 36000000`. This core runs from the host `sys_clk` and passes 31527954 or 32727266. A Business machine on that clock would run slow, and the CRTC timing would be wrong, unless a measured clock plan says otherwise.

The frame writer cannot hold an 80-column picture. `cbm_ii_pixw` rejects a row wider than 504 pixels. The descriptor and the writer are both 384 x 272. The CRTC shifts 8 dots per character, so a full 80-column row is wider than that limit. The visible width and height have to be measured from a running Business KERNAL before the buffer size is fixed.

- [ ] Choose and implement the Business clock. Record the host clocks the core is actually given, and the rate the machine ends up with.
- [ ] Point the ROM window at `0x1000000`, `0x1010000`, or `0x1020000` from the active model.
- [ ] Load the Business character RAM when a B6x0 or B7x0 image is placed, including the high-profile bank bit.
- [ ] On a Business machine, take sync and blank from the CRTC path (`video_sync_crtc`), and sample the CRTC pixel strobe. The VIC sampler `ce_pix` is the Professional path only.
- [ ] Raise the frame-writer width limit, size the buffer to the measured CRTC picture, and keep each row a multiple of 8 pixels.
- [ ] Show the Business picture at that size. The host descriptor is a single width and height today. Either the app changes the shown size when the model changes, or the core is left and started again with the matching description. Check which of those the pinned SDK allows before choosing.
- [ ] Pass `CLK` as 36000000 on a Business machine, and keep the Professional PAL and NTSC values.

## 4. ROM sets for each model

The description accepts only the P500 set. MiSTer loads three system images, each `0xB000` bytes: P500, B6x0, and B7x0. VICE ROM names are added beside those names, never in their place.

- [ ] Add ROM rows for the B6x0 image and the B7x0 image, plus the VICE names for those sets.
- [ ] Keep the P500 names already listed: `boot0.rom`, `p500.rom`, `basic.500`, `kernal.500`, `characters.500`.
- [ ] Place the chosen image in the bank for the active model, and refuse to release a model whose image is missing.
- [ ] Put the character bytes of a Professional set in the boot image, and the character bytes of a Business set in both the boot image and the CRTC character RAM.

## 5. Keyboard

The live keyboard is the C64 matrix fallback in `cbm_ii_keys.v`. Registers `0x170`–`0x17B` can hold the 96-bit CBM-II matrix, and the RTL uses that matrix when any bit is set. The app never writes those registers, and `desc.toml` has no raw-key section.

The fallback leaves CBM-II keys unmapped or doubled: ESC, TAB as its own key, F2/F4/F6/F8 as distinct keys, F9, F10, the numeric keypad, and the CBM-II graphics keys. Shift-lock sense is tied low.

- [ ] Deliver the USB keyboard as the CBM-II matrix, using the SDK raw-key path, and write `0x170`–`0x17B`.
- [ ] Map every CBM-II key, including shift lock.
- [ ] Keep the C64 fallback for a keyboard that only presents the C64 matrix, and stop using a C64 key for two CBM-II keys.
- [ ] Check ESC, TAB, RUN/STOP, the function keys, the cursor keys, and the numeric keypad on a Professional machine and on a Business machine. The two matrices are not the same job if the KERNAL tables differ; test both.

## 6. Other machine options

These exist on the MiSTer machine or in this register block and are not finished here.

- [ ] Drive 9: a second IEEE unit, with its own type, mounts, and ROM load. The core has one dual unit, device 8.
- [ ] External IEC, if a real drive on the board port is wanted. The machine IEC pins are tied inactive.
- [ ] PRG load, including the option to ignore the PRG start address.
- [ ] External ROM and RAM in segment 15 (`0x0800`–`0x7FFF`). `extbankrom` and `extbankram` are tied off.
- [ ] SID filter choices. `sid_cfg` and `sid_fc_off` are tied to the default.
- [ ] Clear RAM on reset, if that option is wanted.
- [ ] Joysticks on a Business machine. They are always enabled today. MiSTer enables them on a Professional machine, and on Custom only when the joystick option is on.
- [ ] Correct the stale ID comment in `app/ue2emu.toml`. The register ID is `32'h324D4243` (`CBM2`). The comment still names `32'h494D4243`.

## 7. Checks before calling a model done

- [ ] Each preset boots its own ROM set and shows its own screen: 40-column VIC-II for P500, 80-column CRTC for each Business preset.
- [ ] B610 and B620 are PAL. B710 and B720 are NTSC. P500 follows the video-system setting.
- [ ] A preset Business machine runs at 2 MHz. A preset P500 runs at 1 MHz. Custom uses the chosen clock.
- [ ] RAM size matches the preset, and Custom can select 896 KiB.
- [ ] Disk load works on the model under test, device 8.
- [ ] Rebuild the bitstream after the RTL of that model changes, and check timing (`build/cbm_ii/out/timing.rpt`).

## Left as the MiSTer core leaves it

The 8088 / Z80 coprocessor input is present on `cbm2_main`, and MiSTer ties `copro` to `2'b00`. The processor bodies in this copy are commented out. Leave the coprocessor off unless a later decision adds it.
