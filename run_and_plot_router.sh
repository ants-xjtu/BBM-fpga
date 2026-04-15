input=""

while getopts "i:" opt; do
    case $opt in
        i) input="$OPTARG" ;;
        *) echo "Unknown option"; exit 1 ;;
    esac
done

res_dir="res/${input}"

# clear old data
# rm -f *.csv
# rm -f res/*.csv
# rm -rf "${res_dir}"
# mkdir -p "${res_dir}"

# running
# echo "start programing and testing on FPGA..."
# vivado -mode batch -source hbswitch_dbg.tcl

# mv res/*.csv "${res_dir}"

# python scripts/merge.py -i "${res_dir}/*.csv" -o "${res_dir}/ila_raw.csv"

# if python scripts/merge.py -i "${res_dir}/*.csv" -o "${res_dir}/ila_raw.csv"; then
#     find "${res_dir}" -maxdepth 1 -type f -name "*.csv" ! -path "${res_dir}/ila_raw.csv" -delete
# else
#     echo "merge failed, keep original csv files"
#     exit 1
# fi

python scripts/data_preprocess.py -i "${res_dir}/ila_raw.csv" -o "${res_dir}"

# compute port throughput
echo "computing port throughput..."
python scripts/port_throughput.py -i "${res_dir}/port.csv" -o "${res_dir}"

# compute buffer throughput
echo "computing buffer throughput..."
python scripts/buffer_throughput.py -i "${res_dir}/buffer_throughput.csv" -o "${res_dir}"

# plot port 0
echo "plot port 0 throughput..."
python  scripts/draw.py -i "${res_dir}/port_throughput.csv" \
    -x "time" \
    -y "port_0" \
    -t "port throughtput vs time" \
    -xl "time (us)" \
    -yl "port throughput (Gbps)" \
    -o "${res_dir}/port_0_throughput.png"

echo "plot port 0 voq stats..."
python scripts/draw.py -i "${res_dir}/sram_voq_len.csv" \
    -x "Sample in Buffer" \
    -y "sram_voq_len_0" \
    -t "sram voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/sram_voq_len_port_0.png"

python scripts/draw.py -i "${res_dir}/dram_voq_len.csv" \
    -x "Sample in Buffer" \
    -y "dram_voq_len_0" \
    -t "dram voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/dram_voq_len_port_0.png"

python scripts/draw.py -i "${res_dir}/voq_len.csv" \
    -x "Sample in Buffer" \
    -y "voq_len_0" \
    -t "voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/voq_len_port_0.png"

python scripts/draw.py -i "${res_dir}/dropped_pkts.csv" \
    -x "Sample in Buffer" \
    -y "dropped_pkt_0" \
    -t "dropped pkts vs time" \
    -xl "clks" \
    -yl "num of packets" \
    -o "${res_dir}/dropped_pkts_port_0.png"

# plot port 1
echo "plot port 1 throughput..."
python  scripts/draw.py -i "${res_dir}/port_throughput.csv" \
    -x "time" \
    -y "port_1" \
    -t "port 1 throughtput vs time" \
    -xl "time (us)" \
    -yl "port throughput (Gbps)" \
    -o "${res_dir}/port_1_throughput.png"

echo "plot port 1 voq stats..."
python scripts/draw.py -i "${res_dir}/sram_voq_len.csv" \
    -x "Sample in Buffer" \
    -y "sram_voq_len_1" \
    -t "sram voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/sram_voq_len_port_1.png"

python scripts/draw.py -i "${res_dir}/dram_voq_len.csv" \
    -x "Sample in Buffer" \
    -y "dram_voq_len_1" \
    -t "dram voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/dram_voq_len_port_1.png"

python scripts/draw.py -i "${res_dir}/voq_len.csv" \
    -x "Sample in Buffer" \
    -y "voq_len_1" \
    -t "voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/voq_len_port_1.png"

python scripts/draw.py -i "${res_dir}/dropped_pkts.csv" \
    -x "Sample in Buffer" \
    -y "dropped_pkt_1" \
    -t "dropped pkts vs time" \
    -xl "clks" \
    -yl "num of packets" \
    -o "${res_dir}/dropped_pkts_port_1.png"

# plot port 2
echo "plot port 2 throughput..."
python  scripts/draw.py -i "${res_dir}/port_throughput.csv" \
    -x "time" \
    -y "port_2" \
    -t "port 2 throughtput vs time" \
    -xl "time (us)" \
    -yl "port throughput (Gbps)" \
    -o "${res_dir}/port_2_throughput.png"

echo "plot port 2 voq stats..."
python scripts/draw.py -i "${res_dir}/sram_voq_len.csv" \
    -x "Sample in Buffer" \
    -y "sram_voq_len_2" \
    -t "sram voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/sram_voq_len_port_2.png"

python scripts/draw.py -i "${res_dir}/dram_voq_len.csv" \
    -x "Sample in Buffer" \
    -y "dram_voq_len_2" \
    -t "dram voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/dram_voq_len_port_2.png"

python scripts/draw.py -i "${res_dir}/voq_len.csv" \
    -x "Sample in Buffer" \
    -y "voq_len_2" \
    -t "voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/voq_len_port_2.png"

python scripts/draw.py -i "${res_dir}/dropped_pkts.csv" \
    -x "Sample in Buffer" \
    -y "dropped_pkt_2" \
    -t "dropped pkts vs time" \
    -xl "clks" \
    -yl "num of packets" \
    -o "${res_dir}/dropped_pkts_port_2.png"

# plot port 3
echo "plot port 3 throughput..."
python  scripts/draw.py -i "${res_dir}/port_throughput.csv" \
    -x "time" \
    -y "port_3" \
    -t "port 3 throughtput vs time" \
    -xl "time (us)" \
    -yl "port throughput (Gbps)" \
    -o "${res_dir}/port_3_throughput.png"

echo "plot port 3 voq stats..."
python scripts/draw.py -i "${res_dir}/sram_voq_len.csv" \
    -x "Sample in Buffer" \
    -y "sram_voq_len_3" \
    -t "sram voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/sram_voq_len_port_3.png"

python scripts/draw.py -i "${res_dir}/dram_voq_len.csv" \
    -x "Sample in Buffer" \
    -y "dram_voq_len_3" \
    -t "dram voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/dram_voq_len_port_3.png"

python scripts/draw.py -i "${res_dir}/voq_len.csv" \
    -x "Sample in Buffer" \
    -y "voq_len_3" \
    -t "voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/voq_len_port_3.png"

python scripts/draw.py -i "${res_dir}/dropped_pkts.csv" \
    -x "Sample in Buffer" \
    -y "dropped_pkt_3" \
    -t "dropped pkts vs time" \
    -xl "clks" \
    -yl "num of packets" \
    -o "${res_dir}/dropped_pkts_port_3.png"

# plot port 4
echo "plot port 4 throughput..."
python  scripts/draw.py -i "${res_dir}/port_throughput.csv" \
    -x "time" \
    -y "port_4" \
    -t "port 4 throughtput vs time" \
    -xl "time (us)" \
    -yl "port throughput (Gbps)" \
    -o "${res_dir}/port_4_throughput.png"

echo "plot port 4 voq stats..."
python scripts/draw.py -i "${res_dir}/sram_voq_len.csv" \
    -x "Sample in Buffer" \
    -y "sram_voq_len_4" \
    -t "sram voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/sram_voq_len_port_4.png"

python scripts/draw.py -i "${res_dir}/dram_voq_len.csv" \
    -x "Sample in Buffer" \
    -y "dram_voq_len_4" \
    -t "dram voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/dram_voq_len_port_4.png"

python scripts/draw.py -i "${res_dir}/voq_len.csv" \
    -x "Sample in Buffer" \
    -y "voq_len_4" \
    -t "voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/voq_len_port_4.png"

python scripts/draw.py -i "${res_dir}/dropped_pkts.csv" \
    -x "Sample in Buffer" \
    -y "dropped_pkt_4" \
    -t "dropped pkts vs time" \
    -xl "clks" \
    -yl "num of packets" \
    -o "${res_dir}/dropped_pkts_port_4.png"

# plot port 5
echo "plot port 5 throughput..."
python  scripts/draw.py -i "${res_dir}/port_throughput.csv" \
    -x "time" \
    -y "port_5" \
    -t "port 5 throughtput vs time" \
    -xl "time (us)" \
    -yl "port throughput (Gbps)" \
    -o "${res_dir}/port_5_throughput.png"

echo "plot port 5 voq stats..."
python scripts/draw.py -i "${res_dir}/sram_voq_len.csv" \
    -x "Sample in Buffer" \
    -y "sram_voq_len_5" \
    -t "sram voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/sram_voq_len_port_5.png"

python scripts/draw.py -i "${res_dir}/dram_voq_len.csv" \
    -x "Sample in Buffer" \
    -y "dram_voq_len_5" \
    -t "dram voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/dram_voq_len_port_5.png"

python scripts/draw.py -i "${res_dir}/voq_len.csv" \
    -x "Sample in Buffer" \
    -y "voq_len_5" \
    -t "voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/voq_len_port_5.png"

python scripts/draw.py -i "${res_dir}/dropped_pkts.csv" \
    -x "Sample in Buffer" \
    -y "dropped_pkt_5" \
    -t "dropped pkts vs time" \
    -xl "clks" \
    -yl "num of packets" \
    -o "${res_dir}/dropped_pkts_port_5.png"

# plot port 6
echo "plot port 6 throughput..."
python  scripts/draw.py -i "${res_dir}/port_throughput.csv" \
    -x "time" \
    -y "port_6" \
    -t "port 6 throughtput vs time" \
    -xl "time (us)" \
    -yl "port throughput (Gbps)" \
    -o "${res_dir}/port_6_throughput.png"

echo "plot port 6 voq stats..."
python scripts/draw.py -i "${res_dir}/sram_voq_len.csv" \
    -x "Sample in Buffer" \
    -y "sram_voq_len_6" \
    -t "sram voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/sram_voq_len_port_6.png"

python scripts/draw.py -i "${res_dir}/dram_voq_len.csv" \
    -x "Sample in Buffer" \
    -y "dram_voq_len_6" \
    -t "dram voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/dram_voq_len_port_6.png"

python scripts/draw.py -i "${res_dir}/voq_len.csv" \
    -x "Sample in Buffer" \
    -y "voq_len_6" \
    -t "voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/voq_len_port_6.png"

python scripts/draw.py -i "${res_dir}/dropped_pkts.csv" \
    -x "Sample in Buffer" \
    -y "dropped_pkt_6" \
    -t "dropped pkts vs time" \
    -xl "clks" \
    -yl "num of packets" \
    -o "${res_dir}/dropped_pkts_port_6.png"

# plot port 7
echo "plot port 7 throughput..."
python  scripts/draw.py -i "${res_dir}/port_throughput.csv" \
    -x "time" \
    -y "port_7" \
    -t "port 7 throughtput vs time" \
    -xl "time (us)" \
    -yl "port throughput (Gbps)" \
    -o "${res_dir}/port_7_throughput.png"

echo "plot port 7 voq stats..."
python scripts/draw.py -i "${res_dir}/sram_voq_len.csv" \
    -x "Sample in Buffer" \
    -y "sram_voq_len_7" \
    -t "sram voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/sram_voq_len_port_7.png"

python scripts/draw.py -i "${res_dir}/dram_voq_len.csv" \
    -x "Sample in Buffer" \
    -y "dram_voq_len_7" \
    -t "dram voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/dram_voq_len_port_7.png"

python scripts/draw.py -i "${res_dir}/voq_len.csv" \
    -x "Sample in Buffer" \
    -y "voq_len_7" \
    -t "voq length vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/voq_len_port_7.png"

python scripts/draw.py -i "${res_dir}/dropped_pkts.csv" \
    -x "Sample in Buffer" \
    -y "dropped_pkt_7" \
    -t "dropped pkts vs time" \
    -xl "clks" \
    -yl "num of packets" \
    -o "${res_dir}/dropped_pkts_port_7.png"

# plot tm statistics
echo "plot tm statistics..."
python  scripts/draw.py -i "${res_dir}/tm_dropped_pkts.csv" \
    -x "Sample in Buffer" \
    -y "total_dropped_pkt" \
    -t "global_pkt_stats vs time" \
    -xl "clks" \
    -yl "num of packets" \
    -o "${res_dir}/tm_dropped_pkts.png"

python  scripts/draw.py -i "${res_dir}/sram_buffer_usage.csv" \
    -x "Sample in Buffer" \
    -y "sram_usage" \
    -t "sram_buffer_usage vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/sram_buffer_usage.png"

python  scripts/draw.py -i "${res_dir}/dram_buffer_usage.csv" \
    -x "Sample in Buffer" \
    -y "dram_usage" \
    -t "dram_buffer_usage vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/dram_buffer_usage.png"

python  scripts/draw.py -i "${res_dir}/wbuffer_usage.csv" \
    -x "Sample in Buffer" \
    -y "wbuffer_usage" \
    -t "write buffer usage vs time" \
    -xl "clks" \
    -yl "num of cells" \
    -o "${res_dir}/wbuffer_usage.png"

# plot buffer throughput
echo "plot sram write throughput..."
python  scripts/draw.py -i "${res_dir}/sram_write_throughput.csv" \
    -x "time" \
    -y "throughput_gbps" \
    -t "sram write throughtput vs time" \
    -xl "time (us)" \
    -yl "throughput (Gbps)" \
    -o "${res_dir}/sram_write_throughput.png"

echo "plot sram read throughput..."
python  scripts/draw.py -i "${res_dir}/sram_read_throughput.csv" \
    -x "time" \
    -y "throughput_gbps" \
    -t "sram read throughtput vs time" \
    -xl "time (us)" \
    -yl "throughput (Gbps)" \
    -o "${res_dir}/sram_read_throughput.png"

echo "plot dram write throughput..."
python  scripts/draw.py -i "${res_dir}/dram_write_throughput.csv" \
    -x "time" \
    -y "throughput_gbps" \
    -t "dram write throughtput vs time" \
    -xl "time (us)" \
    -yl "throughput (Gbps)" \
    -o "${res_dir}/dram_write_throughput.png"

echo "plot dram total throughput..."
python  scripts/draw.py -i "${res_dir}/dram_total_throughput.csv" \
    -x "time" \
    -y "throughput_gbps" \
    -t "dram total throughtput vs time" \
    -xl "time (us)" \
    -yl "throughput (Gbps)" \
    -o "${res_dir}/dram_total_throughput.png"

echo "plot wbuffer read throughput..."
python  scripts/draw.py -i "${res_dir}/wbuffer_read_throughput.csv" \
    -x "time" \
    -y "throughput_gbps" \
    -t "wbuffer read throughtput vs time" \
    -xl "time (us)" \
    -yl "throughput (Gbps)" \
    -o "${res_dir}/wbuffer_read_throughput.png"

echo "plot dram read throughput..."
python  scripts/draw.py -i "${res_dir}/dram_read_throughput.csv" \
    -x "time" \
    -y "throughput_gbps" \
    -t "dram read throughtput vs time" \
    -xl "time (us)" \
    -yl "throughput (Gbps)" \
    -o "${res_dir}/dram_read_throughput.png"

echo "plot tm dram write throughput..."
python  scripts/draw.py -i "${res_dir}/tm_dram_write_throughput.csv" \
    -x "time" \
    -y "throughput_gbps" \
    -t "tm dram write throughtput vs time" \
    -xl "time (us)" \
    -yl "throughput (Gbps)" \
    -o "${res_dir}/tm_dram_write_throughput.png"

echo "plot tm dram read throughput..."
python  scripts/draw.py -i "${res_dir}/tm_dram_read_throughput.csv" \
    -x "time" \
    -y "throughput_gbps" \
    -t "tm dram read throughtput vs time" \
    -xl "time (us)" \
    -yl "throughput (Gbps)" \
    -o "${res_dir}/tm_dram_read_throughput.png"