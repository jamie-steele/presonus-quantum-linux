#!/usr/bin/env bash
set -euo pipefail

patch_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo_dir=$(cd -- "$patch_dir/../../.." && pwd)
driver_dir="$repo_dir/driver"
kernel_build_dir=${KDIR:-/lib/modules/$(uname -r)/build}

if ! grep -Fxq 'UPSTREAM_SOURCE_TREE_SHA256=54e58b84a3a799b02a994032d682d5e5e8232e300772acb8ecb34bd420407fa6' "$driver_dir/upstream.lock"; then
    printf '%s\n' 'This series requires the original 2026-08-20 RFC source pin.' >&2
    exit 1
fi

if ! make -C "$driver_dir" upstream-verify; then
    printf '%s\n' 'Synchronize the baseline with make -C driver upstream-sync from the repository root.' >&2
    exit 1
fi

source_file=$(readlink -f -- "$driver_dir/.upstream-src/quantum_main.c")
build_dir=$(mktemp -d "${TMPDIR:-/tmp}/quantum-miles-rfc.XXXXXX")
module_dir="$build_dir/sound/pci/quantum"
mkdir -p -- "$module_dir"
cp -a -- "$(dirname -- "$source_file")/." "$module_dir/"

printf 'Candidate build directory: %s\n' "$build_dir"
# Give git apply its own root even when TMPDIR is inside a Git checkout.
git -C "$build_dir" init --quiet --template=
for patch in "$patch_dir"/0[1-5]-*.patch; do
    git -C "$build_dir" apply --whitespace=error "$patch"
done

make -C "$kernel_build_dir" M="$module_dir" CONFIG_SND_QUANTUM=m W=1 modules
printf 'Candidate module: %s/snd-quantum.ko\n' "$module_dir"
