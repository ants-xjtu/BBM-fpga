import argparse
import glob
import os
import pandas as pd


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="CSV 合并工具")

    parser.add_argument(
        "-i", "--input",
        required=True,
        help="输入待合并 CSV 文件路径模式，例如 './dump*.csv'"
    )

    parser.add_argument(
        "-o", "--output",
        required=True,
        help="输出 CSV 路径"
    )

    args = parser.parse_args()

    csv_files = sorted(glob.glob(args.input))

    if not csv_files:
        raise FileNotFoundError(f"没有匹配到任何 CSV 文件: {args.input}")

    # 读取第一个文件
    first_file = csv_files[0]
    merged_df = pd.read_csv(
        first_file,
        header=0,
        skiprows=[1],
        low_memory=False,
        dtype=str
    )

    # 保留第一列
    merged_df = merged_df.iloc[:, [0]].copy()

    for file in csv_files:
        df = pd.read_csv(
            file,
            header=0,
            skiprows=[1],
            low_memory=False,
            dtype=str
        )

        # 检查第一列是否一致
        if not df.iloc[:, 0].equals(merged_df.iloc[:, 0]):
            raise ValueError(f"文件第一列不一致: {file}")

        # 取目标列
        col_name = 'out_reg[31:0]'
        if col_name not in df.columns:
            raise ValueError(f"文件中不存在列 {col_name}: {file}")

        new_col_name = os.path.splitext(os.path.basename(file))[0]
        merged_df[new_col_name] = df[col_name]

    merged_df.to_csv(args.output, index=False)