
import pandas as pd
import matplotlib
# Set a non-interactive backend to prevent issues when running in environments without a GUI
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import argparse
import os

def plot_data_from_csv(input_file, output_dir):
    """
    Reads data from a CSV file and generates line and bar plots for each data column.

    Args:
        input_file (str): Path to the input CSV file.
        output_dir (str): Directory where the plot images will be saved.
    """
    # --- 1. Setup and Data Loading ---
    print(f"Reading data from: {input_file}")
    try:
        # Use index_col='batchsize' to automatically use the batchsize column as the index
        df = pd.read_csv(input_file, index_col='batchsize')
    except FileNotFoundError:
        print(f"Error: Input file not found at '{input_file}'")
        return
    except ValueError:
        print(f"Error: 'batchsize' column not found or is invalid in '{input_file}'. Please ensure it exists.")
        return

    if not os.path.exists(output_dir):
        print(f"Creating output directory: {output_dir}")
        os.makedirs(output_dir)

    # --- 2. Plot Generation Loop ---
    # Loop through each data column in the DataFrame
    for column_name in df.columns:
        print(f"Processing column: {column_name}")
        y_values = df[column_name]
        x_values = df.index

        # --- Create and save Line Plot ---
        try:
            plt.figure(figsize=(12, 7))
            plt.plot(x_values, y_values, marker='o', linestyle='-')
            plt.title(f'Line Plot: {column_name} vs. Batch Size', fontsize=16)
            plt.xlabel('Batch Size', fontsize=12)
            plt.ylabel(column_name, fontsize=12)
            plt.grid(True, which='both', linestyle='--', linewidth=0.5)
            plt.xticks(x_values, rotation=45, ha='right')
            plt.tight_layout()  # Adjust layout to make room for labels
            
            line_plot_filename = f"{column_name.replace(' ', '_').replace('/', '_')}_line.png"
            line_plot_path = os.path.join(output_dir, line_plot_filename)
            plt.savefig(line_plot_path)
            plt.close() # Close the figure to free up memory
            print(f"  -> Saved line plot: {line_plot_path}")

        except Exception as e:
            print(f"  -> Could not generate line plot for {column_name}. Error: {e}")


        # --- Create and save Bar Chart ---
        try:
            plt.figure(figsize=(12, 7))
            # Use strings for x-axis labels in bar charts to avoid numeric scaling issues
            plt.bar([str(x) for x in x_values], y_values)
            plt.title(f'Bar Chart: {column_name} vs. Batch Size', fontsize=16)
            plt.xlabel('Batch Size', fontsize=12)
            plt.ylabel(column_name, fontsize=12)
            plt.grid(True, axis='y', linestyle='--', linewidth=0.5)
            plt.xticks(rotation=45, ha='right')
            plt.tight_layout()  # Adjust layout

            bar_plot_filename = f"{column_name.replace(' ', '_').replace('/', '_')}_bar.png"
            bar_plot_path = os.path.join(output_dir, bar_plot_filename)
            plt.savefig(bar_plot_path)
            plt.close() # Close the figure
            print(f"  -> Saved bar chart: {bar_plot_path}")

        except Exception as e:
            print(f"  -> Could not generate bar chart for {column_name}. Error: {e}")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(
        description="Generate and save line and bar plots from aggregated CSV data.",
        formatter_class=argparse.RawTextHelpFormatter
    )
    parser.add_argument(
        '-i', '--input',
        required=True,
        help="Path to the input CSV file (e.g., summary_R-linear.csv)."
    )
    parser.add_argument(
        '-o', '--output-dir',
        required=True,
        help="Directory where the generated plot images will be saved."
    )

    args = parser.parse_args()
    plot_data_from_csv(args.input, args.output_dir)
