#!/usr/bin/env bash
set -e

if [[ $# == 1 && ($1 == --help || $1 == -h) ]]; then
    cat <<'HELP'
Usage: bash run.sh [--dry-run] [-o RAW_DIR] [--image-dir DIR] [--probe-map current|v2|legacy] [SIGNAL|INDEX ...]
       bash run.sh [--image-dir DIR] [--probe-map current|v2|legacy] --list

Use spaces or commas to select probes. The current design defaults to 0-37.
--dry-run prints the plan without accessing hardware.
--list shows each index, its raw CSV name and any accepted aliases.
-o selects a dedicated capture directory (default: results/run).
--image-dir selects the directory containing hb_switch.bit and hb_switch.ltx.
The VIO name in hb_switch.ltx selects the current, v2 or legacy indices.
Use --probe-map to specify the layout if there is no recognizable VIO name.

Examples:
  bash run.sh sram_usage dram_usage total_dropped_pkt
  bash run.sh --probe-map current 2 3 4
HELP
    exit 0
fi

source ./scripts/result_paths.sh
dry_run=false
image_dir=
probe_map=
while (( $# )); do
    case "$1" in
        --dry-run) dry_run=true ;;
        --probe-map)
            if [[ ${2:-} != current && ${2:-} != v2 && ${2:-} != legacy ]]; then
                echo "Expected current, v2 or legacy after --probe-map" >&2
                exit 1
            fi
            probe_map=$2
            shift ;;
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
export FPGA_TOP_IMAGE_DIR="$image_dir" FPGA_TOP_PROBE_MAP="$probe_map"
if [[ $# == 1 && $1 == --list ]]; then
    exec tclsh hbswitch_dbg.tcl --list
fi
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
    # A previous run may have used the legacy image with extra raw probes.
    declare -A raw_files=()
    while read -r _ name _; do
        raw_files["${name%,}.csv"]=1
    done < <(FPGA_TOP_PROBE_MAP=legacy tclsh hbswitch_dbg.tcl --list)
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
FPGA_TOP_CAPTURE_DIR="$capture_dir" \
    vivado -mode batch -nolog -nojournal -source hbswitch_dbg.tcl -tclargs "${indices[@]}"
captures=("$capture_dir"/*.csv)
if (( ${#captures[@]} != ${#indices[@]} )); then
    echo "Expected ${#indices[@]} ILA captures, received ${#captures[@]}." >&2
    exit 1
fi

rm -f -- "${previous[@]}"
mv -- "${captures[@]}" "$run_dir/"
