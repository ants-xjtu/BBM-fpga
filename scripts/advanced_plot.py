import pandas as pd
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import argparse
import os
from typing import List, Dict

def advanced_plotter(plot_specs: List[str], plot_type: str, output_file: str, title: str, xlabel: str, ylabel: str, style: str):
    """
    Generates a single plot with multiple data series from various CSV files.

    Args:
        plot_specs: A list of strings, each defining a data series in the format "filepath:column:label".
        plot_type: The type of plot to generate ('line' or 'bar').
        output_file: The path to save the output plot image.
        title: The title for the plot.
        xlabel: The label for the x-axis.
        ylabel: The label for the y-axis.
        style: The matplotlib style sheet to use.
    """
    try:
        plt.style.use(style)
    except OSError:
        print(f"Warning: Matplotlib style '{style}' not found. Using default style.")

    series_list = []
    file_cache: Dict[str, pd.DataFrame] = {}

    print("--- Loading Data Series ---")
    # --- 1. Load and prepare all data series ---
    for spec in plot_specs:
        try:
            filepath, column, label = spec.split(':', 2)
        except ValueError:
            print(f"Warning: Skipping invalid plot specification: '{spec}'. Expected format 'filepath:column:label'.")
            continue

        print(f"  - File: {filepath}, Column: {column}, Label: {label}")

        # Load file from cache or from disk
        if filepath not in file_cache:
            try:
                file_cache[filepath] = pd.read_csv(filepath, index_col='batchsize')
            except FileNotFoundError:
                print(f"Warning: File not found, skipping series: {filepath}")
                continue
            except (ValueError, KeyError):
                print(f"Warning: 'batchsize' column not found or invalid in {filepath}, skipping series.")
                continue
        
        df = file_cache[filepath]

        if column not in df.columns:
            print(f"Warning: Column '{column}' not found in {filepath}, skipping series.")
            continue

        # Select the series, rename it with the desired label, and add to our list
        series = df[column].rename(label)
        series_list.append(series)

    if not series_list:
        print("Error: No valid data series to plot. Exiting.")
        return

    # --- 2. Combine into a single DataFrame for plotting ---
    # This aligns all data series by their index (batchsize)
    combined_df = pd.concat(series_list, axis=1)

    # Convert index to string to ensure categorical, evenly spaced plotting on the x-axis
    combined_df.index = combined_df.index.map(str)

    # --- 3. Generate Plot ---
    print("\n--- Generating Plot ---")
    fig, ax = plt.subplots(figsize=(14, 8))

    plot_kwargs = {'ax': ax}
    if plot_type == 'line':
        plot_kwargs['marker'] = 'o'
        plot_kwargs['linestyle'] = '-'
    
    # Use pandas' built-in plotting which handles colors and legends automatically
    combined_df.plot(kind=plot_type, **plot_kwargs)

    # --- 4. Customize and Save ---
    ax.set_title(title, fontsize=18)
    ax.set_xlabel(xlabel, fontsize=14)
    ax.set_ylabel(ylabel, fontsize=14)
    ax.grid(True, axis='y', linestyle='--', linewidth=0.6)
    ax.legend(title='Series')
    
    plt.xticks(rotation=45, ha='right')
    plt.tight_layout()

    try:
        plt.savefig(output_file)
        print(f"Successfully saved plot to: {output_file}")
    except Exception as e:
        print(f"Error saving plot: {e}")
    finally:
        plt.close(fig)

if __name__ == "__main__":
    parser = argparse.ArgumentParser(
        description="Generate a comparative plot from multiple CSV files.",
        formatter_class=argparse.RawTextHelpFormatter
    )
    parser.add_argument(
        '--plot',
        action='append',
        required=True,
        help="Define a data series to plot. Format: \"filepath:column:label\".\n" \
             "This argument can be specified multiple times.\n" \
             "Example: --plot \"summary_A.csv:WR_CMD:Type A\""
    )
    parser.add_argument(
        '--type',
        choices=['line', 'bar'],
        default='line',
        help="The type of plot to generate (default: line)."
    )
    parser.add_argument(
        '-o', '--output',
        required=True,
        help="Path to save the output plot image (e.g., my_plot.png)."
    )
    parser.add_argument(
        '--title',
        default='Comparison Plot',
        help="The title for the plot."
    )
    parser.add_argument(
        '--xlabel',
        default='Segment Size (B)',
        help="The label for the x-axis."
    )
    parser.add_argument(
        '--ylabel',
        default='Value',
        help="The label for the y-axis."
    )
    parser.add_argument(
        '--style',
        default='seaborn-v0_8-darkgrid',
        help="The matplotlib style sheet to use (e.g., 'ggplot', 'seaborn-v0_8-darkgrid', 'fivethirtyeight')."
    )

    args = parser.parse_args()
    advanced_plotter(args.plot, args.type, args.output, args.title, args.xlabel, args.ylabel, args.style)
