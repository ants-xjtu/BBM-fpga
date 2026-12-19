#!/usr/bin/env bash
set -e

if [[ $# == 1 && ($1 == --help || $1 == -h) ]]; then
    cat <<'HELP'
Usage: bash run.sh [--dry-run] [SIGNAL|INDEX ...]
       bash run.sh --list

Use spaces or commas to select probes. With no selectors, capture the
usual 49 indices. --dry-run prints the plan without accessing hardware.
--list shows each index, its raw CSV name and any accepted aliases.

Examples:
  bash run.sh sram_usage dram_usage dram_read_throughput dram_write_throughput
  bash run.sh 6 7 51
HELP
    exit 0
fi
if [[ $# == 1 && $1 == --list ]]; then
    exec tclsh hbswitch_dbg.tcl --list
fi

dry_run=false
if [[ ${1:-} == --dry-run ]]; then
    dry_run=true
    shift
fi
plan=$(tclsh hbswitch_dbg.tcl --resolve "$@")
read -r -a indices <<< "$plan"
echo "ILA indices (${#indices[@]}): $plan"
if [[ $dry_run == true ]]; then
    exit 0
fi

source ./scripts/result_paths.sh

# Keep the previous captures until Vivado has exported a new set.
mkdir -p "$run_dir"
capture_dir=$(mktemp -d "${run_dir}/.capture.XXXXXX")
trap 'rm -rf -- "$capture_dir"' EXIT

echo "Programming and testing on FPGA..."
FPGA_TOP_CAPTURE_DIR="$capture_dir" vivado -mode batch -source hbswitch_dbg.tcl -tclargs "${indices[@]}"
shopt -s nullglob
captures=("$capture_dir"/*.csv)
if (( ${#captures[@]} != ${#indices[@]} )); then
    echo "Expected ${#indices[@]} ILA captures, received ${#captures[@]}." >&2
    exit 1
fi

rm -f "${run_dir}"/*.csv
mv "${captures[@]}" "$run_dir/"
