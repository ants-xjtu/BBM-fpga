input=""

while getopts "i:" opt; do
    case $opt in
        i) input="$OPTARG" ;;
        *) echo "Unknown option"; exit 1 ;;
    esac
done

res_dir="res/${input}"

# clear old data
rm -f *.csv
rm -f res/ila_raw_*.csv
rm -rf "${res_dir}"
mkdir -p "${res_dir}"

# running
echo "start programing and testing on FPGA..."
vivado -mode batch -source hbswitch_dbg.tcl

python scripts/merge.py -i "res/ila_raw_" -o "${res_dir}/ila_raw.csv"

# data preprocess
echo "preprocessing raw ila data..."
python scripts/data_preprocess.py -i "${res_dir}/ila_raw.csv" -o "${res_dir}"

# compute port throughput
echo "computing port throughput..."
python scripts/port_throughput.py -i "${res_dir}/port.csv" -o "${res_dir}"

# plot port throughput
echo "plot throughput for each port..."
python  scripts/draw.py -i "${res_dir}/port_throughput.csv" \
    -x "time" \
    -y "port_0" "port_1" "port_2" "port_3" "port_4" "port_5" "port_6" "port_7" \
    -t "port throughtput vs time" \
    -xl "time (us)" \
    -yl "port throughput (Gbps)" \
    --ylim 0 110 \
    -o "${res_dir}/port_throughput.png"

# plot sram voq len
echo "plot sram voq len for each voq..."
python scripts/draw.py -i "${res_dir}/sram_voq_len.csv" \
    -x "Sample in Buffer" \
    -y "sram_voq_len_0" "sram_voq_len_1" "sram_voq_len_2" "sram_voq_len_3" "sram_voq_len_4" "sram_voq_len_5" "sram_voq_len_6" "sram_voq_len_7" \
    -t "sram voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/sram_voq_len.png"

# plot dram voq len
echo "plot dram voq len for each voq..."
python  scripts/draw.py -i "${res_dir}/dram_voq_len.csv" \
    -x "Sample in Buffer" \
    -y "dram_voq_len_0" "dram_voq_len_1" "dram_voq_len_2" "dram_voq_len_3" "dram_voq_len_4" "dram_voq_len_5" "dram_voq_len_6" "dram_voq_len_7" \
    -t "dram voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/dram_voq_len.png"

# plot voq len
echo "plot voq len for each voq..."
python  scripts/draw.py -i "${res_dir}/voq_len.csv" \
    -x "Sample in Buffer" \
    -y "voq_len_0" "voq_len_1" "voq_len_2" "voq_len_3" "voq_len_4" "voq_len_5" "voq_len_6" "voq_len_7" \
    -t "voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/voq_len.png"

# plot dropped pkt
echo "plot dropped pkts for each voq..."
python  scripts/draw.py -i "${res_dir}/dropped_pkts.csv" \
    -x "Sample in Buffer" \
    -y "dropped_pkt_0" "dropped_pkt_1" "dropped_pkt_2" "dropped_pkt_3" "dropped_pkt_4" "dropped_pkt_5" "dropped_pkt_6" "dropped_pkt_7" \
    -t "dropped pkts vs time" \
    -xl "clks" \
    -yl "num of packets" \
    -o "${res_dir}/dropped_pkts.png"

# plot global packet statistics
echo "plot global packet statistics..."
python  scripts/draw.py -i "${res_dir}/global_pkt_stats.csv" \
    -x "Sample in Buffer" \
    -y "total_pkt" "accepted_pkt" "total_dropped_pkt" \
    -t "global_pkt_stats vs time" \
    -xl "clks" \
    -yl "num of packets" \
    -o "${res_dir}/global_pkt_stats.png"

# plot global buffer statistics
echo "plot global buffer statistics..."
python  scripts/draw.py -i "${res_dir}/global_buffer_stats.csv" \
    -x "Sample in Buffer" \
    -y "free_sram_cells" \
    -t "global_buffer_stats vs time" \
    -xl "clks" \
    -yl "num of cells" \
    --ylim 0 4200 \
    -o "${res_dir}/global_buffer_stats.png"

# plot write buffer statistics
echo "plot write buffer statistics..."
python  scripts/draw.py -i "${res_dir}/wbuffer_usage.csv" \
    -x "Sample in Buffer" \
    -y "wbuffer_usage" \
    -t "write buffer usage vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/wbuffer_usage.png"


