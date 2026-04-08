import pandas as pd
import math
import argparse

# ======== 可配置区域 ========
group_size = 400                        # 每组的行数
index_col = "port_tx"                   # 下标列列名
value_col = "cell_tx"                   # 值列列名 (0/1)
min_index = 0                           # 下标最小值
max_index = 7                           # 下标最大值
bits_per_transfer = 4096
clock_period = 2.5
time_per_group = group_size * clock_period
# ===========================


def process_csv(input_csv, output_csv):
    # 读取 CSV
    df = pd.read_csv(input_csv)

    # 计算需要的组数
    total_rows = len(df)
    total_groups = math.ceil(total_rows / group_size)

    print(df)
    print(f"total rows: {total_rows}")
    print(f"total groups: {total_groups}")

    # 下标范围
    index_range = list(range(min_index, max_index + 1))

    # 用来存储最终结果（每个元素是字典）
    results = []

    # 按组处理
    for g in range(total_groups):
        start = g * group_size
        end = min(start + group_size, total_rows)

        group = df.iloc[start:end]

        group_scores = {"time": g}

        # 遍历所有下标
        for idx in index_range:
            cell_txs = group[(group[index_col] == idx) & (group[value_col] == 1)].shape[0]

            gbps = bits_per_transfer * cell_txs / time_per_group

            group_scores[f"port_{idx}"] = gbps

        results.append(group_scores)

    # 转成 DataFrame
    output_df = pd.DataFrame(results)

    # 输出到 CSV
    output_df.to_csv(output_csv, index=False)
    print(f"统计完成！结果已保存到: {output_csv}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="ILA CSV 统计工具")

    parser.add_argument(
        "-i", "--input",
        required=True,
        help="输入 ILA CSV 文件路径"
    )

    parser.add_argument(
        "-o", "--output",
        required=True,
        help="输入文件输出路径"
    )

    args = parser.parse_args()

    process_csv(args.input, f"{args.output}/port_throughput.csv")

