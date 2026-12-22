#!/usr/bin/env bash
set -e

source ./scripts/result_paths.sh

# The array position is the VIO selector wired in rtl/hb_switch.sv.
probes=(port_tx cell_tx sram_usage dram_usage total_dropped_pkt)
for port in {0..7}; do
    probes+=("sram_voq_len_$port" "dram_voq_len_$port" "voq_len_$port" "voq_state_$port")
done
probes+=(buffer_throughput)
declare -A probe_index
for i in "${!probes[@]}"; do
    probe_index[${probes[i]}]=$i
done

dry_run=false
image_dir=build
image_dir_explicit=false
while (( $# )); do
    case "$1" in
        -h|--help)
            cat <<'HELP'
Usage: bash run.sh [--dry-run] [-o RAW_DIR] [--image-dir DIR] [SIGNAL ...]
       bash run.sh --list

Select statistics by name. The default is all 38 signals.
--list prints the signal names in hardware order.
--dry-run previews the selection without accessing hardware.
-o selects the raw CSV directory (default: results/run).
--image-dir selects the matching hb_switch.bit and hb_switch.ltx (default: build).

Example: bash run.sh sram_usage dram_usage total_dropped_pkt
HELP
            exit 0 ;;
        --list) printf '%s\n' "${probes[@]}"; exit 0 ;;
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
                image_dir_explicit=true
            fi
            shift ;;
        *) break ;;
    esac
    shift
done

if (( $# == 0 )); then
    set -- "${probes[@]}"
fi
# Read legacy images when a checkout has no build directory yet. New builds
# always write to build/, and an explicit --image-dir takes precedence.
if [[ $image_dir_explicit == false && $image_dir == build && ! -d $image_dir && -d fpga ]]; then
    image_dir=fpga
fi
declare -A selected
names=()
selectors=()
for name in "$@"; do
    if [[ -z $name || -z ${probe_index[$name]+x} ]]; then
        echo "Unknown statistic '$name'. See bash run.sh --list" >&2
        exit 1
    fi
    [[ ${selected[$name]} ]] && continue
    selected[$name]=1
    names+=("$name")
    selectors+=("$name" "${probe_index[$name]}")
done
echo "ILA signals (${#names[@]}): ${names[*]}"
echo "Raw captures: $run_dir"
echo "Image directory: $image_dir"
if [[ $dry_run == true ]]; then
    exit 0
fi

for image in "$image_dir"/hb_switch.{bit,ltx}; do
    if [[ ! -s $image || ! -f $image ]]; then
        echo "Missing or empty FPGA file: $image" >&2
        exit 1
    fi
done
if ! grep -Eq '"name"[[:space:]]*:[[:space:]]*"([^"]*/)?vio_stats_v3_i"' "$image_dir/hb_switch.ltx"; then
    echo "Expected a 38-probe design in $image_dir. Rebuild the bitstream and LTX together." >&2
    exit 1
fi

# Only replace raw captures from this design in a dedicated directory.
if [[ $(realpath -m -- "$run_dir") != "$(realpath -ms -- "$run_dir")" ]]; then
    echo "Refusing to replace captures through a linked directory: $run_dir" >&2
    exit 1
fi
shopt -s nullglob
previous=("$run_dir"/*.csv)
for file in "${previous[@]}"; do
    name=${file##*/}
    name=${name%.csv}
    if [[ ! -f $file || -L $file || -z ${probe_index[$name]+x} ]]; then
        echo "Expected a dedicated raw capture directory, found $file" >&2
        exit 1
    fi
done

mkdir -p -- "$run_dir"
capture_dir=$(mktemp -d "$run_dir/.capture.XXXXXX")
trap 'rm -rf -- "$capture_dir"' EXIT
FPGA_TOP_IMAGE_DIR="$image_dir" FPGA_TOP_CAPTURE_DIR="$capture_dir" \
    vivado -mode batch -nolog -nojournal -source hbswitch_dbg.tcl -tclargs "${selectors[@]}"

# Keep the old captures until every requested signal has a nonempty CSV.
captures=()
for name in "${names[@]}"; do
    file="$capture_dir/$name.csv"
    if [[ ! -f $file || ! -s $file ]]; then
        echo "Missing or empty capture for $name" >&2
        exit 1
    fi
    captures+=("$file")
done
rm -f -- "${previous[@]}"
mv -- "${captures[@]}" "$run_dir/"
