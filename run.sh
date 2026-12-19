#!/usr/bin/env bash
set -e

if [[ $# == 1 && ($1 == --help || $1 == -h) ]]; then
    cat <<'HELP'
Usage: bash run.sh [--dry-run] [-o RAW_DIR] [--image-dir DIR] [SIGNAL|INDEX ...]
       bash run.sh --list

Use spaces or commas to select probes. With no selectors, capture the
usual 50 indices. --dry-run prints the plan without accessing hardware.
--list shows each index, its raw CSV name and any accepted aliases.
-o selects a dedicated capture directory (default: results/run).
--image-dir selects the directory containing hb_switch.bit and hb_switch.ltx.

Examples:
  bash run.sh sram_usage dram_usage dram_read_throughput dram_write_throughput
  bash run.sh 6 7 51
HELP
    exit 0
fi
if [[ $# == 1 && $1 == --list ]]; then
    exec tclsh hbswitch_dbg.tcl --list
fi

source ./scripts/result_paths.sh
dry_run=false
image_dir=
while (( $# )); do
    case "$1" in
        --dry-run) dry_run=true ;;
        -o|--image-dir)
            if [[ -z ${2:-} || $2 == -* ]]; then
                echo "Expected a directory after $1" >&2
                exit 1
            fi
            if [[ $1 == -o ]]; then
                run_dir=$(resolve_result_dir "$2")
            else
                image_dir=$2
            fi
            shift ;;
        *) break ;;
    esac
    shift
done
plan=$(tclsh hbswitch_dbg.tcl --resolve "$@")
read -r -a indices <<< "$plan"
echo "ILA indices (${#indices[@]}): $plan"
echo "Raw captures: $run_dir"
echo "Image directory: ${image_dir:-fpga}"
if [[ $dry_run == true ]]; then
    exit 0
fi

if [[ -n $image_dir ]]; then
    for image in "$image_dir"/hb_switch.{bit,ltx}; do
        if [[ ! -s $image || ! -f $image ]]; then
            echo "Missing or empty FPGA file: $image" >&2
            exit 1
        fi
    done
fi

# Refuse a mixed directory before programming the board or replacing any CSVs.
shopt -s nullglob
previous=("$run_dir"/*.csv)
if (( ${#previous[@]} )); then
    declare -A raw_files=()
    while read -r _ name _; do
        raw_files["${name%,}.csv"]=1
    done < <(tclsh hbswitch_dbg.tcl --list)
    for file in "${previous[@]}"; do
        if [[ ! -f $file || -L $file || ! ${raw_files[${file##*/}]} ]]; then
            echo "Expected a dedicated raw capture directory, found $file" >&2
            exit 1
        fi
    done
fi

# Keep the previous captures until Vivado has exported a new set.
mkdir -p -- "$run_dir"
capture_dir=$(mktemp -d "${run_dir}/.capture.XXXXXX")
trap 'rm -rf -- "$capture_dir"' EXIT

echo "Programming and testing on FPGA..."
FPGA_TOP_CAPTURE_DIR="$capture_dir" FPGA_TOP_IMAGE_DIR="$image_dir" \
    vivado -mode batch -nolog -nojournal -source hbswitch_dbg.tcl -tclargs "${indices[@]}"
captures=("$capture_dir"/*.csv)
if (( ${#captures[@]} != ${#indices[@]} )); then
    echo "Expected ${#indices[@]} ILA captures, received ${#captures[@]}." >&2
    exit 1
fi

rm -f -- "${previous[@]}"
mv -- "${captures[@]}" "$run_dir/"
