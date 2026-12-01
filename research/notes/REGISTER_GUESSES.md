# Quantum 2626 Register Evidence

This table supersedes the earlier Windows-first guesses. Evidence recovered by decompiling a
vendor binary is labeled **static analysis** and is not a live Linux observation.

## TCI Mailbox — Static Analysis

| Offset | Direction | Meaning |
|---:|---|---|
| `0x0070` | read | TCI DMA status; stop waits for bits `0x10001` to clear |
| `0x0074` | read | TX device/consumer position |
| `0x0078` | read | RX device/producer position |
| `0x007c` | read | configuration: low byte slot count, upper 16 bits slot size |
| `0x0080 + 4*n` | read | RX message length for slot `n` |
| `0x1000` | write | TCI DMA control: `0x101` start, `0` stop |
| `0x1004` | read/write | TX host/producer position |
| `0x1008` | read/write | RX host/consumer position |
| `0x1010/0x1014 + 8*n` | write | TX slot DMA address low/high |
| `0x1090 + 4*n` | write | TX message length for slot `n` |
| `0x10d0/0x10d4 + 8*n` | write | RX slot DMA address low/high |

## Interrupts — Static Analysis

| Offset | Meaning |
|---:|---|
| `0x10004` | interrupt status and write-one-to-clear acknowledgement |
| `0x11004` | interrupt mask; vendor code uses an in-memory shadow and exact writes, not MMIO read-modify-write |
| bit `8` | audio DMA interrupt |
| bit `31` | TCI RX interrupt |

## Audio DMA — Static Analysis And Initial Linux Implementation

| Offset | Meaning |
|---:|---|
| `0x10000` | stop-status; stop waits for low two bits to clear |
| `0x10104` | packed DMA position: low 20 bits are frame offset within the buffer; high 12 bits are the wrapping buffer-cycle counter |
| `0x10200` | low byte capture channel count, next byte playback channel count |
| `0x10300` | record addresses per segment; read-only geometry |
| `0x10304` | playback addresses per segment; read-only geometry |
| `0x10308` | record/playback page-table fetch status |
| `0x11000` | main audio DMA control: `3` start, `0` stop |
| `0x11100/0x11104` | record page-table address low/high |
| `0x11108` | record DMA buffer length in frames |
| `0x1110c` | record hardware block length in frames; 128 at the current 48 kHz baseline |
| `0x11110/0x11114` | playback page-table address low/high |
| `0x11118` | playback DMA buffer length in frames |
| `0x1111c` | playback hardware block length in frames; 128 at the current 48 kHz baseline |

Page tables consist of 4 KiB coherent pages containing little-endian 64-bit entries. Data entries
are `DMA page address | 1`; when another table page follows, the next entry after the device-reported
data-entry count is `next table page address | 1`. The current Linux slice expresses this layout
directly. The second bounded silence run reached page status `0x00000101`, raised bit-8 interrupts,
and captured transient nonzero `0x10104` values such as `0x00400003` and `0x00a00001`.

**Observed Linux, 2026-08-15:** the local `1c67:0104` reports 15 record and 15 playback addresses per
segment. `0x10200 = 0x00001a1a`, confirming 26 channels in both directions.

**Observed Windows, 2026-12-01:** a QEMU trace log of the BAR0 accesses
made by the vendor Windows driver, streaming at three rates. The guest
reached the device through VFIO PCI passthrough, and QEMU logged each access
with its `vfio_region_*` trace events. The frame rate is the bit-8 interrupt
rate times the block length:

| Rate | `0x10200` | Buffer / block (frames) | Interrupts/s | Frames/s |
|---:|---:|---:|---:|---:|
| 48 kHz | `0x1a1a` | 12032 / 256 | 187.5 | ~48,000 |
| 96 kHz | `0x1212` | 24064 / 512 | 187.5 | ~96,000 |
| 192 kHz | `0x0808` | 48128 / 1024 | 187.5 | ~192,000 |

- The device reports 18 channels per direction at 96 kHz and 8 at 192 kHz.
  The frame width changes with the band; unused channels are not blanked.
- Windows doubles the block length per speed band. This keeps the period
  at 5.33 ms and the buffer at 47 blocks (about 250 ms) in every band.
- Record and playback always used the same buffer and block lengths.
- Before each stream Windows reads `0x10200`, writes the length registers,
  then the page-table high and low words, then polls `0x10308` (`0x101`).
- 44.1, 88.2 and 176.4 kHz were not exercised.

The rate-change command sequence is in `research/notes/TCI_PROTOCOL.md`.

## Legacy Identity Reads

Offsets `0x0000`, `0x0004`, `0x0008`, `0x0010`, `0x0014`, and `0x0104` are read during vendor
initialization. Their detailed bit fields remain unknown. Earlier claims that `0x0100` was the main
stream control and that `0x10300`/`0x10304` accepted ALSA buffer addresses are retired.

## Remaining Questions

- **Resolved by static analysis, 2026-08-16:** the vendor HAL publishes linear PCM as signed,
  interleaved, 24 significant bits aligned high in a 32-bit container. The Linux DMA transport's
  S32_LE format is therefore the correct container. The Linux source now reports the
  vendor-confirmed 24-bit MSB precision through `snd_pcm_hw_constraint_msbits()`; live installation
  and read-back remain pending.
- Physical confirmation of the statically recovered Line, S/PDIF, and ADAT output order. See
  `research/notes/CHANNEL_ROUTING.md` for the exact vendor tables and current Linux mapping.
- Whether the one-sided page-fetch timeout after 369 rapid xrun recovery cycles is fully explained
  by the now-corrected buffer-position accounting; the later bounded run no longer stormed.
- Whether any model- or firmware-specific TCI differences exist for `1c67:0104`.
