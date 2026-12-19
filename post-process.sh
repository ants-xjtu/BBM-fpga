#!/usr/bin/env bash
set -e

source ./scripts/result_paths.sh
output_dir="$default_data_dir"

while getopts "o:" opt; do
    case $opt in
        o) output_dir="$OPTARG" ;;
        *) exit 1 ;;
    esac
done
shift $((OPTIND - 1))

if [[ -z "$output_dir" || $# -ne 0 ]]; then
    echo "Usage: $0 [-o <data_dir>]" >&2
    exit 1
fi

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

python scripts/merge.py -i "${run_dir}/*.csv" -o "${output_dir}/ila_raw.csv"
python scripts/data_preprocess.py -i "${output_dir}/ila_raw.csv" -o "${output_dir}"

# Compute only the metrics present in this capture.
if [[ -f "${run_dir}/port_tx.csv" && -f "${run_dir}/cell_tx.csv" \
    && -f "${output_dir}/port.csv" ]]; then
    echo "computing port throughput..."
    python scripts/port_throughput.py -i "${output_dir}/port.csv" -o "${output_dir}"
fi

if [[ -f "${run_dir}/buffer_throughput.csv" \
    && -f "${output_dir}/buffer_throughput.csv" ]]; then
    echo "computing buffer throughput..."
    python scripts/buffer_throughput.py -i "${output_dir}/buffer_throughput.csv" -o "${output_dir}"
fi
