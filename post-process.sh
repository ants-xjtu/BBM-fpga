#!/usr/bin/env bash
set -e

source ./scripts/result_paths.sh
output_dir="$default_data_dir"

while getopts "i:o:" opt; do
    case $opt in
        i) run_dir="$OPTARG" ;;
        o) output_dir="$OPTARG" ;;
        *) exit 1 ;;
    esac
done
shift $((OPTIND - 1))

if [[ -z "$run_dir" || -z "$output_dir" || $# -ne 0 ]]; then
    echo "Usage: $0 [-i <raw_dir>] [-o <data_dir>]" >&2
    exit 1
fi

run_dir=$(resolve_result_dir "$run_dir")
if ! compgen -G "${run_dir}/*.csv" > /dev/null; then
    echo "Missing raw captures: $run_dir. Run bash run.sh first." >&2
    exit 1
fi

output_dir=$(resolve_result_dir "$output_dir")
mkdir -p -- "$output_dir"
if [[ "$run_dir" -ef "$output_dir" ]]; then
    echo "Choose a different -o directory to avoid overwriting raw captures." >&2
    exit 1
fi

# Decode a fresh set before replacing any metrics from a previous capture.
tables=$(mktemp -d "$output_dir/.decode.XXXXXX")
trap 'rm -rf -- "$tables"' EXIT
python scripts/merge.py -i "${run_dir}/*.csv" -o "$tables/ila_raw.csv"
python scripts/data_preprocess.py -i "$tables/ila_raw.csv" -o "$tables"

# Compute only the metrics present in this capture.
if [[ -f "${run_dir}/port_tx.csv" && -f "${run_dir}/cell_tx.csv" \
    && -f "$tables/port.csv" ]]; then
    echo "computing port throughput..."
    python scripts/port_throughput.py -i "$tables/port.csv" -o "$tables"
fi

if [[ -f "${run_dir}/buffer_throughput.csv" \
    && -f "$tables/buffer_throughput.csv" ]]; then
    echo "computing buffer throughput..."
    python scripts/buffer_throughput.py -i "$tables/buffer_throughput.csv" -o "$tables"
fi

# A smaller capture must not inherit metrics for probes that were not selected.
for file in "$output_dir"/{port,voq_len,voq_state,sram_voq_len,dram_voq_len,dropped_pkts,tm_dropped_pkts}.csv \
            "$output_dir"/{sram_buffer_usage,dram_buffer_usage,wbuffer_usage}.csv \
            "$output_dir"/{port,buffer,wbuffer_read,dram_total}_throughput.csv \
            "$output_dir"/{sram,dram,tm_dram}_{read,write}_throughput.csv; do
    if [[ -f $file && ! -e $tables/${file##*/} ]]; then
        rm -f -- "$file"
    fi
done
mv -- "$tables"/*.csv "$output_dir/"
