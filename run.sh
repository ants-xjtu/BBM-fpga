#!/usr/bin/env bash
set -e

if (( $# != 0 )); then
    echo "Usage: $0" >&2
    exit 1
fi

source ./scripts/result_paths.sh

# Keep the previous captures until Vivado has exported a new set.
mkdir -p "$run_dir"
capture_dir=$(mktemp -d "${run_dir}/.capture.XXXXXX")
trap 'rm -rf -- "$capture_dir"' EXIT

echo "Programming and testing on FPGA..."
FPGA_TOP_CAPTURE_DIR="$capture_dir" vivado -mode batch -source hbswitch_dbg.tcl
if ! compgen -G "${capture_dir}/*.csv" > /dev/null; then
    echo "Vivado produced no ILA captures." >&2
    exit 1
fi

rm -f "${run_dir}"/*.csv
mv "${capture_dir}"/*.csv "$run_dir/"
