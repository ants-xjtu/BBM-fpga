import pandas as pd
import glob
import argparse
from functools import reduce


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="CSV 合并工具")

    parser.add_argument(
        "-i", "--input",
        required=True,
        help="输入待合并 CSV 文件路径模式"
    )

    parser.add_argument(
        "-o", "--output",
        required=True,
        help="输入 CSV 输出路径"
    )

    args = parser.parse_args()

    csv_files = sorted(glob.glob(args.input))

    dic = ['start_traffic_dup', 'port_in[2:0]', 'pkt_valid', 'pd_tx', 'port_tx[2:0]', 'cell_tx', 'total_pkt[31:0]', 'accepted_pkt[31:0]', 'total_dropped_pkt[31:0]', 'free_sram_cells[12:0]', 'sram_voq_len_0[11:0]', 'sram_voq_len_1[11:0]', 'sram_voq_len_2[11:0]', 'sram_voq_len_3[11:0]', 'sram_voq_len_4[11:0]', 'sram_voq_len_5[11:0]', 'sram_voq_len_6[11:0]', 'sram_voq_len_7[11:0]', 'dram_voq_len_0[14:0]', 'dram_voq_len_1[14:0]', 'dram_voq_len_2[14:0]', 'dram_voq_len_3[14:0]', 'dram_voq_len_4[14:0]', 'dram_voq_len_5[14:0]', 'dram_voq_len_6[14:0]', 'dram_voq_len_7[14:0]', 'voq_len_0[14:0]', 'voq_len_1[14:0]', 'voq_len_2[14:0]', 'voq_len_3[14:0]', 'voq_len_4[14:0]', 'voq_len_5[14:0]', 'voq_len_6[14:0]', 'voq_len_7[14:0]', 'dropped_pkt_0[31:0]', 'dropped_pkt_1[31:0]', 'dropped_pkt_2[31:0]', 'dropped_pkt_3[31:0]', 'dropped_pkt_4[31:0]', 'dropped_pkt_5[31:0]', 'dropped_pkt_6[31:0]', 'dropped_pkt_7[31:0]', 'voq_state_0', 'voq_state_1', 'voq_state_2', 'voq_state_3', 'voq_state_4', 'voq_state_5', 'voq_state_6', 'voq_state_7', 'wbuffer_usage[6:0]', 'd_dram_write_en']

    merged_df = pd.read_csv(args.input + "0.csv", header=0, 
                        skiprows=[1], low_memory=False, dtype=str)
    merged_df = merged_df.rename(columns={'out[31:0]': dic[0]})

    for i in range(1, 52):
        df = pd.read_csv(args.input + str(i) + ".csv", header=0, 
                        skiprows=[1], low_memory=False, dtype=str)
        merged_df[dic[i]] = df['out[31:0]']

    merged_df.to_csv(args.output, index=False)