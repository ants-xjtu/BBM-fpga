
import pandas as pd
import argparse
import os
import re
import json
from collections import defaultdict

def aggregate_csvs_by_type(input_files, output_prefix):
    """
    Aggregates data from multiple CSV files, grouping by type and batch size,
    and writes the results to separate CSV files for each type.
    """
    results_by_type = defaultdict(dict)
    all_batch_sizes = set()

    filename_pattern = re.compile(r'.*-(\d+(?:K?B))-(.+)\.csv')

    for file_path in input_files:
        match = filename_pattern.search(os.path.basename(file_path))
        if not match:
            print(f"Warning: Skipping file with unrecognized name format: {file_path}")
            continue

        batch_size_str = match.group(1)
        file_type = match.group(2)

        try:
            if batch_size_str.upper().endswith('KB'):
                num = int(batch_size_str[:-2])
                batch_size = num * 1024
            elif batch_size_str.upper().endswith('B'):
                num = int(batch_size_str[:-1])
                batch_size = num
            else:
                batch_size = int(batch_size_str)
        except ValueError:
            print(f"Warning: Could not parse batch size '{batch_size_str}' in file: {file_path}")
            continue
        
        all_batch_sizes.add(batch_size)

        try:
            # Read the full CSV file, forcing all columns to be read as strings.
            df = pd.read_csv(file_path, dtype=str)

            # Define 0-based indices for columns to keep.
            cols_to_keep_indices = [4] + list(range(19, 39))
            df_selected = df.iloc[:, cols_to_keep_indices].copy()

            # Rename columns immediately after selection to handle them uniformly.
            def rename_col(col_name):
                match = re.match(r'^MC\d+\.AM\.(.*)', str(col_name))
                return match.group(1) if match else col_name
            df_selected.rename(columns=rename_col, inplace=True)

            # Identify columns by their new, renamed versions.
            col5_new_name = df_selected.columns[0]
            hex_new_names = df_selected.columns[1:]

            # Convert hex columns to integer for calculations.
            for col_name in hex_new_names:
                df_selected[col_name] = pd.to_numeric(df_selected[col_name].apply(
                    lambda x: int(x, 16) if pd.notna(x) and str(x).strip() != '' else None
                ), errors='coerce')

            # Convert the 5th column to numeric as well.
            df_selected[col5_new_name] = pd.to_numeric(df_selected[col5_new_name], errors='coerce')

            # Calculate the mean for the processed columns.
            mean_values = df_selected.mean()

            # Apply rounding rules before storing the results.
            formatted_means = {}
            for col_name, mean_val in mean_values.items():
                if pd.isna(mean_val):
                    formatted_means[col_name] = None
                    continue
                
                if col_name == col5_new_name:
                    formatted_means[col_name] = round(mean_val, 2)
                else:
                    formatted_means[col_name] = int(round(mean_val))
            
            results_by_type[file_type][batch_size] = formatted_means
        except Exception as e:
            print(f"Error processing file {file_path}: {e}")

    if not results_by_type:
        print("No data was aggregated. Please check input files and naming convention.")
        return

    print("--- Aggregated Data (JSON) ---")
    print(json.dumps(results_by_type, indent=4))
    print("------------------------------")

    # --- New logic for conditional PS0/PS1 selection and final CSV generation ---
    sorted_batch_sizes = sorted(list(all_batch_sizes))
    batch_size_to_index = {bs: i for i, bs in enumerate(sorted_batch_sizes)}

    for file_type, all_data_for_type in results_by_type.items():
        output_filename = f"{output_prefix}{file_type}.csv"

        # First, find all unique base column names (e.g., 'WR_CMD') for this type
        base_col_names = set()
        col5_name = None
        for batch_data in all_data_for_type.values():
            for col_name in batch_data.keys():
                if str(col_name).endswith('_PS0') or str(col_name).endswith('_PS1'):
                    base_col_names.add(col_name[:-4])
                else:
                    base_col_names.add(col_name)
                    col5_name = col_name # Identify the 5th column's name
        
        sorted_base_cols = sorted(list(base_col_names))

        # Prepare a dictionary to build the new DataFrame
        final_data = {name: [] for name in sorted_base_cols}

        # Loop through all globally sorted batch sizes to build rows
        for batch_size in sorted_batch_sizes:
            row_data = all_data_for_type.get(batch_size, {})
            batch_index = batch_size_to_index[batch_size]
            suffix_to_use = '_PS0' if batch_index % 2 == 0 else '_PS1'

            # Populate data for each column based on the PS0/PS1 rule
            for base_name in sorted_base_cols:
                if base_name == col5_name:
                    final_data[base_name].append(row_data.get(base_name))
                else:
                    col_with_suffix = f"{base_name}{suffix_to_use}"
                    final_data[base_name].append(row_data.get(col_with_suffix))

        # Create the final DataFrame for this type
        result_df = pd.DataFrame(final_data)
        result_df.insert(0, 'batchsize', sorted_batch_sizes)
        result_df.set_index('batchsize', inplace=True)

        # Write to CSV
        result_df.to_csv(output_filename)
        print(f"Successfully aggregated data for type '{file_type}' into {output_filename}")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(
        description="Aggregate multiple CSV files into separate summary CSVs based on type.",
        formatter_class=argparse.RawTextHelpFormatter
    )
    parser.add_argument(
        'input_files', 
        metavar='FILE', 
        nargs='+', 
        help="One or more input CSV files to process."
    )
    parser.add_argument(
        '-p', '--prefix', 
        dest='output_prefix', 
        required=True, 
        help="Prefix for the output CSV files. E.g., 'summary_' will create 'summary_typeA.csv'."
    )

    args = parser.parse_args()
    
    aggregate_csvs_by_type(args.input_files, args.output_prefix)
