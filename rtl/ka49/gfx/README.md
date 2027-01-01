# LCSPX graphics board

`ka49_gfx.v` is the board in the slot at 38000000: decode, drawing engine,
registers, Bt459, option ROM, picture.

```
 register port --+-- vxt_spx ------ line counter <---- line ----+
                 |      |  registers, ROM    --- vbf, lego --> gfx_scan --> vxt_bt459 --> r g b
                 +-- vxt_spx_engine                              |             ^
                 +-- vxt_bt459                                   +-- table ----+
                        engine, ROM, picture --> gfx_mem --> DDRAM arbiter, master 0
```

| File | |
|---|---|
| `vxt_spx.v`, `vxt_spx_engine.v`, `vxt_bt459.v`, `vxt_vid_sync.v` | The engine and its parts, shared with the VXT 2000 |
| `gfx_mem.v` | Picture, option ROM, engine onto one DDRAM port |
| `gfx_scan.v` | Raster, line ring, LEGO table |
| `gfx_pixclk.v`, `vxt_pixclk.v`, `gfx.sdc` | Pixel clock; the instance must be called `pixclk` |

## At the framework

- `CLK_VIDEO` = `clk_pix`, `CE_PIXEL` = 1, `VGA_DE` = `vid_de`; sync is active high.
- `vid_direct`: hps_io's `direct_video`. `vid_hz72`: an option, only seen with it.
- `gfx_pixclk` also needs `pll_cfg_hdmi` (in the framework).
- Option ROM: boot1.rom or the BIOS page's Graphics ROM, through the machine's loader.

## Modes

The option ROM programs one geometry for both of its monitors, 1280 x 1024 in
1696 x 1063; the 66 and 72 Hz boards differ in the oscillator. It asks which one in
bit 17 of a ROM longword: 0 is 72 Hz (the service manual has it the other way).

| | clk_pix | Line | Line rate | Picture rate | Reported |
|---|---|---|---|---|---|
| Scaler | 95.00 MHz | 1360 | 69.85 kHz | 65.71 Hz | 66 Hz |
| Direct, 66 Hz | 118.98 | 1696 | 70.15 | 66.00 | 66 Hz |
| Direct, 72 Hz | 130.81 | 1696 | 77.13 | 72.56 | 72 Hz |

The scaler takes about 100 MHz. At 95 MHz a line of 1696 would last 17.9 us and the
picture 53 Hz: vertical blank and the time to draw a frame would grow by a quarter.
Shortening the horizontal blank keeps the line, and with it everything the
software can see (it can read the line counter's low bit and vertical sync, and
takes interrupts per picture), within 0.5 % of the 66 Hz board. 72 Hz would need
105 MHz with the same blanking, so it is not offered through the scaler.

The picture is always 1280 x 1024 from address 0. The horizontal registers are kept
but have no effect; the vertical ones set the line counter, which the raster follows.

## Memory timing

At 50 MHz a line is 715 clocks (72 Hz: 648) and needs 160 words. The ring holds
512 words = 3.2 lines: 4 M10K. The fetch reads half lines, six ahead, so 80 words
are asked for two and a half lines before they are shown, and while fewer than
three are ahead the engine waits.

LEGO table: 1339 entries of 16 pixels, 2678 words, between the end of line 1023 and
the Bt459's register load at line 1056. A burst brings 16 entries: 84 bursts of
latency + 35 clocks. One request for each entry would not fit once the latency passes
about 5 clocks more than the entry's own 14.

## Bench

```
make -C sim/gfx             all tests; T="raster lego" for some
make -C sim/gfx mut         planted bugs
```
