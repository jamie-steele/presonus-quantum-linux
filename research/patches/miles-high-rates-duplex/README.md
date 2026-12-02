# Miles Ramage’s high sample rates and duplex attach RFC

The [December 1 RFC series](https://lore.kernel.org/linux-sound/20261202042231.42930-1-miles.ramage@yahoo.com/)
contains five patches on top of [Nicholas Johnson’s August 20 RFC](https://lore.kernel.org/all/20260820083646.11383-1-nicholas.johnson-opensource@outlook.com.au/).
The patch files preserve Miles’s commit messages and diffs from the mailing-list emails,
with message IDs for provenance. The series addresses the sample-rate behavior
reported in [issue #34](https://github.com/jamie-steele/presonus-quantum-linux/issues/34)
and the timeout when a stream joins one that is already running.

## Build the candidate

From the repository root, with headers for the kernel you want to test:

```bash
make -C driver upstream-sync
bash research/patches/miles-high-rates-duplex/build.sh
```

Set `KDIR` to build against a different installed kernel header tree.
The script verifies the original RFC source, copies it into a fresh temporary
directory, applies the series in mail order, and prints the path to the built
`snd-quantum.ko`. Regular builds and release packages still use `driver/upstream.lock`.

## Hardware evidence and staging checks

Miles reports playback at all six rates, capture and duplex at 48, 96, and
192 kHz, and capture joining already-running playback on his Quantum 2626.
For local staging, use direct ALSA with the internal clock. Confirm the actual
rate and channel count at 48, 96, and 192 kHz. At matching PCM parameters,
check capture joining playback and playback joining capture. Record stream
continuity, timeouts, XRUNs, and DMA faults.

The RFC still reports a possible position jump if one direction's
`hw_params` or `hw_free` restarts shared DMA. PipeWire Pro Audio can also retain
the old channel count when switching rate bands. Treat desktop graph behavior
as a separate check after direct ALSA.
