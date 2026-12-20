#!/usr/bin/env bash
set -e

source ./scripts/result_paths.sh || exit 1
res_dir="$default_data_dir"

while getopts "i:" opt; do
    case $opt in
        i) res_dir="$OPTARG" ;;
        *) exit 1 ;;
    esac
done
shift $((OPTIND - 1))

if [[ -z "$res_dir" || $# -ne 0 ]]; then
    echo "Usage: $0 [-i <data_dir>]" >&2
    exit 1
fi

res_dir=$(resolve_result_dir "$res_dir")
if [ ! -d "$res_dir" ]; then
    echo "Missing data directory: $res_dir" >&2
    exit 1
fi

# The decoder writes only the tables and queue columns that were captured.
# Legacy images also provide per-port drops and WBuffer usage.
plot_counter() {
    local file="$res_dir/$1.csv" column=$2 title=$3 unit=$4 output=$5 header
    [[ -f "$file" ]] || return 0
    IFS= read -r header < "$file" || return 1
    [[ ",${header%$'\r'}," == *",$column,"* ]] || return 0
    python scripts/draw.py -i "$file" -x "Sample in Buffer" -y "$column" \
        -t "$title vs time" -xl "clks" -yl "$unit" -o "$res_dir/$output.png"
}

for port in {0..7}; do
    # Port throughput is derived from port_tx and cell_tx for all eight ports.
    if [[ -f "$res_dir/port_throughput.csv" ]]; then
        python scripts/draw.py -i "$res_dir/port_throughput.csv" -x time -y "port_$port" \
            -t "port $port throughput vs time" -xl "time (us)" -yl "port throughput (Gbps)" \
            -o "$res_dir/port_${port}_throughput.png"
    fi
    plot_counter sram_voq_len "sram_voq_len_$port" "sram voq length" "num of cells" "sram_voq_len_port_$port"
    plot_counter dram_voq_len "dram_voq_len_$port" "dram voq length" "num of cells" "dram_voq_len_port_$port"
    plot_counter voq_len "voq_len_$port" "voq length" "num of cells" "voq_len_port_$port"
    plot_counter dropped_pkts "dropped_pkt_$port" "dropped pkts" "num of packets" "dropped_pkts_port_$port"
done

plot_counter tm_dropped_pkts total_dropped_pkt global_pkt_stats "num of packets" tm_dropped_pkts
plot_counter sram_buffer_usage sram_usage sram_buffer_usage "num of cells" sram_buffer_usage
plot_counter dram_buffer_usage dram_usage dram_buffer_usage "num of cells" dram_buffer_usage
plot_counter wbuffer_usage wbuffer_usage "write buffer usage" "num of cells" wbuffer_usage

# All layouts export the same eight buffer throughput metrics.
for metric in sram_write sram_read dram_write dram_total wbuffer_read dram_read tm_dram_write tm_dram_read; do
    table="$res_dir/${metric}_throughput"
    [[ -f "$table.csv" ]] || continue
    python scripts/draw.py -i "$table.csv" -x time -y throughput_gbps \
        -t "${metric//_/ } throughput vs time" -xl "time (us)" -yl "throughput (Gbps)" -o "$table.png"
done
