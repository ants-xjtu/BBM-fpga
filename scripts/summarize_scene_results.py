#!/usr/bin/env python3

"""Summarize and compare per-algorithm results for each scene under res/."""

from __future__ import annotations

import argparse
from concurrent.futures import ProcessPoolExecutor, as_completed
import math
import multiprocessing
import os
import tempfile
from dataclasses import dataclass, field
from pathlib import Path
import re
import sys
from typing import Any

mplconfigdir = Path(tempfile.gettempdir()) / "matplotlib-codex"
mplconfigdir.mkdir(parents=True, exist_ok=True)
os.environ.setdefault("MPLCONFIGDIR", str(mplconfigdir))

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.path import Path as MplPath
import pandas as pd
import yaml


SCRIPT_DIR = Path(__file__).resolve().parent
STYLE_PATH = SCRIPT_DIR / "monorepo_paper.mplstyle"
DEFAULT_TARGETS_PATH = SCRIPT_DIR / "summary_targets.default.yaml"
SUMMARY_DIR_NAME = "summary"
DEFAULT_FORMATS = ("png", "pdf")
SAMPLE_PERIOD_US = 0.0025
FIGURE_PADDING_INCHES = 0.1
MAJOR_GRID_STYLE = (0, (0.5, 1.5))
MINOR_GRID_STYLE = (0, (0.5, 1.5))

COLORS = (
    "#a00000",
    "#00a000",
    "#5060d0",
    "#f25900",
    "#500050",
    "#ffb700",
    "#000000",
    "#808080",
)
MARKER_STYLES = (
    {"marker": "o", "markersize": 7, "markerfacecolor": "None"},
    {"marker": "x", "markersize": 7, "markerfacecolor": "None"},
    {"marker": ">", "markersize": 7},
    {"marker": "+", "markersize": 8, "markerfacecolor": "None"},
    {"marker": "*", "markersize": 8},
)
PORT_THROUGHPUT_RE = re.compile(r"^port_(\d+)_throughput\.png$")
SRAM_VOQ_LEN_RE = re.compile(r"^sram_voq_len_port_(\d+)\.png$")
DRAM_VOQ_LEN_RE = re.compile(r"^dram_voq_len_port_(\d+)\.png$")
VOQ_LEN_RE = re.compile(r"^voq_len_port_(\d+)\.png$")
DROPPED_PKTS_RE = re.compile(r"^dropped_pkts_port_(\d+)\.png$")


@dataclass(frozen=True)
class TargetSpec:
    name: str
    csv: str
    x: str
    y: str
    title: str
    xlabel: str
    ylabel: str
    read_csv_kwargs: dict[str, Any] = field(default_factory=dict)

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> "TargetSpec":
        required = ("name", "csv", "x", "y", "title", "xlabel", "ylabel")
        missing = [key for key in required if key not in data]
        if missing:
            raise ValueError(f"missing target fields: {', '.join(missing)}")

        kwargs = data.get("read_csv_kwargs") or {}
        if not isinstance(kwargs, dict):
            raise ValueError("read_csv_kwargs must be a mapping")

        return cls(
            name=str(data["name"]),
            csv=str(data["csv"]),
            x=str(data["x"]),
            y=str(data["y"]),
            title=str(data["title"]),
            xlabel=str(data["xlabel"]),
            ylabel=str(data["ylabel"]),
            read_csv_kwargs=dict(kwargs),
        )


EXACT_AUTO_TARGETS = {
    "tm_dropped_pkts.png": TargetSpec(
        name="tm_dropped_pkts",
        csv="tm_dropped_pkts.csv",
        x="Sample in Buffer",
        y="total_dropped_pkt",
        title="global pkt stats vs time",
        xlabel="clks",
        ylabel="num of packets",
    ),
    "sram_buffer_usage.png": TargetSpec(
        name="sram_buffer_usage",
        csv="sram_buffer_usage.csv",
        x="Sample in Buffer",
        y="sram_usage",
        title="sram buffer usage vs time",
        xlabel="clks",
        ylabel="num of cells",
    ),
    "dram_buffer_usage.png": TargetSpec(
        name="dram_buffer_usage",
        csv="dram_buffer_usage.csv",
        x="Sample in Buffer",
        y="dram_usage",
        title="dram buffer usage vs time",
        xlabel="clks",
        ylabel="num of cells",
    ),
    "wbuffer_usage.png": TargetSpec(
        name="wbuffer_usage",
        csv="wbuffer_usage.csv",
        x="Sample in Buffer",
        y="wbuffer_usage",
        title="write buffer usage vs time",
        xlabel="clks",
        ylabel="num of cells",
    ),
    "sram_write_throughput.png": TargetSpec(
        name="sram_write_throughput",
        csv="sram_write_throughput.csv",
        x="time",
        y="throughput_gbps",
        title="sram write throughput vs time",
        xlabel="time (us)",
        ylabel="throughput (Gbps)",
    ),
    "sram_read_throughput.png": TargetSpec(
        name="sram_read_throughput",
        csv="sram_read_throughput.csv",
        x="time",
        y="throughput_gbps",
        title="sram read throughput vs time",
        xlabel="time (us)",
        ylabel="throughput (Gbps)",
    ),
    "dram_write_throughput.png": TargetSpec(
        name="dram_write_throughput",
        csv="dram_write_throughput.csv",
        x="time",
        y="throughput_gbps",
        title="dram write throughput vs time",
        xlabel="time (us)",
        ylabel="throughput (Gbps)",
    ),
    "dram_total_throughput.png": TargetSpec(
        name="dram_total_throughput",
        csv="dram_total_throughput.csv",
        x="time",
        y="throughput_gbps",
        title="dram total throughput vs time",
        xlabel="time (us)",
        ylabel="throughput (Gbps)",
    ),
    "wbuffer_read_throughput.png": TargetSpec(
        name="wbuffer_read_throughput",
        csv="wbuffer_read_throughput.csv",
        x="time",
        y="throughput_gbps",
        title="wbuffer read throughput vs time",
        xlabel="time (us)",
        ylabel="throughput (Gbps)",
    ),
    "dram_read_throughput.png": TargetSpec(
        name="dram_read_throughput",
        csv="dram_read_throughput.csv",
        x="time",
        y="throughput_gbps",
        title="dram read throughput vs time",
        xlabel="time (us)",
        ylabel="throughput (Gbps)",
    ),
    "tm_dram_write_throughput.png": TargetSpec(
        name="tm_dram_write_throughput",
        csv="tm_dram_write_throughput.csv",
        x="time",
        y="throughput_gbps",
        title="tm dram write throughput vs time",
        xlabel="time (us)",
        ylabel="throughput (Gbps)",
    ),
    "tm_dram_read_throughput.png": TargetSpec(
        name="tm_dram_read_throughput",
        csv="tm_dram_read_throughput.csv",
        x="time",
        y="throughput_gbps",
        title="tm dram read throughput vs time",
        xlabel="time (us)",
        ylabel="throughput (Gbps)",
    ),
}


def warn(message: str) -> None:
    print(f"[warning] {message}", file=sys.stderr)


def is_hidden_or_summary(path: Path) -> bool:
    return path.name.startswith(".") or path.name == SUMMARY_DIR_NAME


def scene_directories(res_root: Path, selected_scenes: list[str] | None) -> list[Path]:
    if selected_scenes:
        scenes = [res_root / scene for scene in selected_scenes]
    else:
        scenes = [path for path in sorted(res_root.iterdir()) if path.is_dir() and not path.name.startswith(".")]

    missing = [scene for scene in scenes if not scene.is_dir()]
    if missing:
        missing_names = ", ".join(str(scene) for scene in missing)
        raise FileNotFoundError(f"scene directories not found: {missing_names}")

    return scenes


def parse_scene_algorithm_specs(
    specs: list[str] | None,
) -> dict[str, list[str]] | None:
    if not specs:
        return None

    scene_algorithms: dict[str, list[str]] = {}
    for spec in specs:
        scene_name, separator, algorithm_csv = spec.partition("=")
        scene_name = scene_name.strip()
        algorithms = [name.strip() for name in algorithm_csv.split(",")]

        if (
            not separator
            or not scene_name
            or Path(scene_name).is_absolute()
            or len(Path(scene_name).parts) != 1
            or scene_name == SUMMARY_DIR_NAME
            or scene_name.startswith(".")
            or not algorithms
            or any(not name for name in algorithms)
        ):
            raise ValueError(
                "algorithm selections must use "
                "SCENE=ALGORITHM[,ALGORITHM...] with direct subdirectory names: "
                f"{spec!r}"
            )
        if scene_name in scene_algorithms:
            raise ValueError(f"duplicate algorithm selection for scene: {scene_name!r}")

        scene_algorithms[scene_name] = algorithms

    return scene_algorithms


def parse_scene_cutoff_specs(
    specs: list[str] | None,
) -> dict[str, float] | None:
    if not specs:
        return None

    scene_cutoff_times: dict[str, float] = {}
    for spec in specs:
        scene_name, separator, cutoff_text = spec.partition("=")
        scene_name = scene_name.strip()
        cutoff_text = cutoff_text.strip()

        if (
            not separator
            or not scene_name
            or Path(scene_name).is_absolute()
            or len(Path(scene_name).parts) != 1
            or scene_name == SUMMARY_DIR_NAME
            or scene_name.startswith(".")
            or not cutoff_text
        ):
            raise ValueError(
                "cutoff times must use SCENE=TIME with a direct scene name: "
                f"{spec!r}"
            )
        if scene_name in scene_cutoff_times:
            raise ValueError(f"duplicate cutoff time for scene: {scene_name!r}")

        try:
            cutoff_time = float(cutoff_text)
        except ValueError as exc:
            raise ValueError(f"invalid cutoff time for scene {scene_name!r}: {cutoff_text!r}") from exc
        if not math.isfinite(cutoff_time) or cutoff_time <= 0:
            raise ValueError(
                f"cutoff time for scene {scene_name!r} must be a positive finite number"
            )

        scene_cutoff_times[scene_name] = cutoff_time

    return scene_cutoff_times


def parse_scene_start_specs(
    specs: list[str] | None,
) -> dict[str, float] | None:
    if not specs:
        return None

    scene_start_times: dict[str, float] = {}
    for spec in specs:
        scene_name, separator, start_text = spec.partition("=")
        scene_name = scene_name.strip()
        start_text = start_text.strip()

        if (
            not separator
            or not scene_name
            or Path(scene_name).is_absolute()
            or len(Path(scene_name).parts) != 1
            or scene_name == SUMMARY_DIR_NAME
            or scene_name.startswith(".")
            or not start_text
        ):
            raise ValueError(
                "start times must use SCENE=TIME with a direct scene name: "
                f"{spec!r}"
            )
        if scene_name in scene_start_times:
            raise ValueError(f"duplicate start time for scene: {scene_name!r}")

        try:
            start_time = float(start_text)
        except ValueError as exc:
            raise ValueError(
                f"invalid start time for scene {scene_name!r}: {start_text!r}"
            ) from exc
        if not math.isfinite(start_time) or start_time < 0:
            raise ValueError(
                f"start time for scene {scene_name!r} must be a non-negative finite number"
            )

        scene_start_times[scene_name] = start_time

    return scene_start_times


def algorithm_directories(
    scene_dir: Path,
    selected_algorithms: list[str] | None = None,
) -> list[Path]:
    if not selected_algorithms:
        return [
            path
            for path in sorted(scene_dir.iterdir())
            if path.is_dir() and not is_hidden_or_summary(path)
        ]

    invalid_names = [
        name
        for name in selected_algorithms
        if Path(name).is_absolute()
        or len(Path(name).parts) != 1
        or name in ("", ".", "..", SUMMARY_DIR_NAME)
        or name.startswith(".")
    ]
    if invalid_names:
        names = ", ".join(repr(name) for name in invalid_names)
        raise ValueError(
            f"algorithm names must be direct, non-hidden subdirectory names: {names}"
        )

    duplicate_names = [
        name
        for index, name in enumerate(selected_algorithms)
        if name in selected_algorithms[:index]
    ]
    if duplicate_names:
        names = ", ".join(repr(name) for name in duplicate_names)
        raise ValueError(f"duplicate algorithm names: {names}")

    algorithms = [scene_dir / name for name in selected_algorithms]
    missing = [path for path in algorithms if not path.is_dir()]
    if missing:
        missing_names = ", ".join(str(path) for path in missing)
        raise FileNotFoundError(f"algorithm directories not found: {missing_names}")

    return algorithms


def target_from_png_name(png_name: str) -> TargetSpec | None:
    match = PORT_THROUGHPUT_RE.match(png_name)
    if match:
        port = match.group(1)
        return TargetSpec(
            name=f"port_{port}_throughput",
            csv="port_throughput.csv",
            x="time",
            y=f"port_{port}",
            title=f"port {port} throughput vs time",
            xlabel="time (us)",
            ylabel="port throughput (Gbps)",
        )

    match = SRAM_VOQ_LEN_RE.match(png_name)
    if match:
        port = match.group(1)
        return TargetSpec(
            name=f"sram_voq_len_port_{port}",
            csv="sram_voq_len.csv",
            x="Sample in Buffer",
            y=f"sram_voq_len_{port}",
            title="sram voq length vs time",
            xlabel="clks",
            ylabel="num of cells",
        )

    match = DRAM_VOQ_LEN_RE.match(png_name)
    if match:
        port = match.group(1)
        return TargetSpec(
            name=f"dram_voq_len_port_{port}",
            csv="dram_voq_len.csv",
            x="Sample in Buffer",
            y=f"dram_voq_len_{port}",
            title="dram voq length vs time",
            xlabel="clks",
            ylabel="num of cells",
        )

    match = VOQ_LEN_RE.match(png_name)
    if match:
        port = match.group(1)
        return TargetSpec(
            name=f"voq_len_port_{port}",
            csv="voq_len.csv",
            x="Sample in Buffer",
            y=f"voq_len_{port}",
            title="voq length vs time",
            xlabel="clks",
            ylabel="num of cells",
        )

    match = DROPPED_PKTS_RE.match(png_name)
    if match:
        port = match.group(1)
        return TargetSpec(
            name=f"dropped_pkts_port_{port}",
            csv="dropped_pkts.csv",
            x="Sample in Buffer",
            y=f"dropped_pkt_{port}",
            title="dropped pkts vs time",
            xlabel="clks",
            ylabel="num of packets",
        )

    return EXACT_AUTO_TARGETS.get(png_name)


def discover_targets(scene_dir: Path, algorithms: list[Path]) -> list[TargetSpec]:
    png_names = {
        path.name
        for algorithm in algorithms
        for path in algorithm.glob("*.png")
    }

    targets: list[TargetSpec] = []
    for png_name in sorted(png_names):
        target = target_from_png_name(png_name)
        if target is None:
            warn(f"no automatic mapping for '{scene_dir.name}/{png_name}', skipped")
            continue
        targets.append(target)
    return targets


def load_targets_from_yaml(target_file: Path) -> list[TargetSpec]:
    with target_file.open("r", encoding="utf-8") as handle:
        data = yaml.safe_load(handle) or {}

    if isinstance(data, list):
        entries = data
    elif isinstance(data, dict):
        entries = data.get("targets", [])
    else:
        raise ValueError("target file must contain a mapping or a list")

    if not isinstance(entries, list):
        raise ValueError("'targets' must be a list")

    return [TargetSpec.from_dict(entry) for entry in entries]


def try_parse_numeric(value: Any) -> float | None:
    if pd.isna(value):
        return None
    try:
        return float(value)
    except (TypeError, ValueError):
        return None


def normalize_order_key(value: Any) -> str:
    numeric_value = try_parse_numeric(value)
    if numeric_value is not None:
        return f"num:{numeric_value:.15g}"
    return f"str:{value}"


def apply_axis_style(ax: plt.Axes) -> None:
    ax.minorticks_on()
    ax.grid(
        visible=True,
        axis="both",
        which="major",
        ls=MAJOR_GRID_STYLE,
        linewidth=2,
        alpha=0.9,
    )
    ax.grid(
        visible=True,
        axis="both",
        which="minor",
        ls=MINOR_GRID_STYLE,
        linewidth=1.5,
        alpha=0.3,
    )


def clip_gridlines_to_x_range(ax: plt.Axes, left: float, right: float) -> None:
    ax.figure.canvas.draw()
    clip_path = MplPath(
        [(left, 0.0), (right, 0.0), (right, 1.0), (left, 1.0), (left, 0.0)],
        [
            MplPath.MOVETO,
            MplPath.LINETO,
            MplPath.LINETO,
            MplPath.LINETO,
            MplPath.CLOSEPOLY,
        ],
    )
    clip_transform = ax.get_xaxis_transform()
    for axis in (ax.xaxis, ax.yaxis):
        for tick in (*axis.get_major_ticks(), *axis.get_minor_ticks()):
            tick.gridline.set_clip_on(True)
            tick.gridline.set_clip_path(clip_path, clip_transform)


def read_series(algorithm_dir: Path, target: TargetSpec) -> pd.DataFrame | None:
    csv_path = algorithm_dir / target.csv
    if not csv_path.is_file():
        warn(f"missing CSV for algorithm '{algorithm_dir.name}': {csv_path}")
        return None

    try:
        df = pd.read_csv(csv_path, **target.read_csv_kwargs)
    except Exception as exc:
        warn(f"failed to read '{csv_path}': {exc}")
        return None

    missing_columns = [column for column in (target.x, target.y) if column not in df.columns]
    if missing_columns:
        warn(
            f"missing columns in '{csv_path}': {', '.join(missing_columns)}; "
            f"available columns: {', '.join(map(str, df.columns))}"
        )
        return None

    series_df = df[[target.x, target.y]].copy()
    series_df = series_df.dropna(how="all")
    series_df = series_df.drop_duplicates(subset=[target.x], keep="last")
    series_df.rename(columns={target.y: algorithm_dir.name}, inplace=True)
    return series_df


def merge_target_data(algorithms: list[Path], target: TargetSpec) -> pd.DataFrame | None:
    merged_df: pd.DataFrame | None = None
    ordered_x_values: list[Any] = []
    seen_x_values: set[str] = set()
    all_numeric_x = True

    for algorithm_dir in algorithms:
        series_df = read_series(algorithm_dir, target)
        if series_df is None or series_df.empty:
            continue

        for value in series_df[target.x].tolist():
            if pd.isna(value):
                continue
            order_key = normalize_order_key(value)
            if order_key not in seen_x_values:
                seen_x_values.add(order_key)
                ordered_x_values.append(value)
            if try_parse_numeric(value) is None:
                all_numeric_x = False

        if merged_df is None:
            merged_df = series_df
        else:
            merged_df = merged_df.merge(series_df, on=target.x, how="outer")

    if merged_df is None or merged_df.empty:
        return None

    if all_numeric_x:
        sort_values = pd.to_numeric(merged_df[target.x], errors="coerce")
        merged_df = (
            merged_df.assign(_sort_key=sort_values)
            .sort_values("_sort_key", kind="mergesort")
            .drop(columns="_sort_key")
        )
    else:
        order_map = {normalize_order_key(value): index for index, value in enumerate(ordered_x_values)}
        merged_df = (
            merged_df.assign(
                _sort_key=merged_df[target.x].map(
                    lambda value: order_map.get(normalize_order_key(value), len(order_map))
                )
            )
            .sort_values("_sort_key", kind="mergesort")
            .drop(columns="_sort_key")
        )

    merged_df.reset_index(drop=True, inplace=True)
    return merged_df


def plot_target(
    merged_df: pd.DataFrame,
    target: TargetSpec,
    output_base: Path,
    formats: list[str],
    cutoff_time: float | None = None,
    convert_samples_to_us: bool = True,
    start_time: float | None = None,
) -> None:
    plt.style.use(str(STYLE_PATH))
    fig, ax = plt.subplots(figsize=(11.5, 5.4))
    apply_axis_style(ax)

    plot_df = merged_df
    x_series = plot_df[target.x]
    x_scale = (
        SAMPLE_PERIOD_US
        if convert_samples_to_us and target.x == "Sample in Buffer"
        else 1.0
    )
    numeric_x = pd.to_numeric(x_series, errors="coerce") * x_scale
    x_is_numeric = numeric_x.notna().sum() == x_series.notna().sum()

    if start_time is not None:
        if x_is_numeric:
            plot_df = plot_df.loc[numeric_x >= start_time].copy()
            x_series = plot_df[target.x]
            numeric_x = pd.to_numeric(x_series, errors="coerce") * x_scale
        else:
            warn(
                f"target '{target.name}' has a non-numeric x-axis; "
                "scene start time ignored"
            )

    if cutoff_time is not None:
        if x_is_numeric:
            plot_df = plot_df.loc[numeric_x <= cutoff_time].copy()
            x_series = plot_df[target.x]
            numeric_x = pd.to_numeric(x_series, errors="coerce") * x_scale
        else:
            warn(
                f"target '{target.name}' has a non-numeric x-axis; "
                "scene cutoff time ignored"
            )

    if x_is_numeric:
        x_values = numeric_x.to_numpy()
    else:
        x_values = list(range(len(x_series)))

    y_columns = [column for column in merged_df.columns if column != target.x]
    target_markers = 12
    markevery = max(1, len(plot_df) // target_markers) if len(plot_df) else 1

    for index, column in enumerate(y_columns):
        plot_kwargs = {
            "label": column,
            "color": COLORS[index % len(COLORS)],
            "linestyle": "-",
            "markevery": markevery,
            "zorder": 100,
        }
        plot_kwargs.update(MARKER_STYLES[index % len(MARKER_STYLES)])
        ax.plot(x_values, plot_df[column], **plot_kwargs)

    ax.set_title(target.title)
    if x_is_numeric and (
        target.x == "time"
        or (convert_samples_to_us and target.x == "Sample in Buffer")
    ):
        ax.set_xlabel("time (us)")
    else:
        ax.set_xlabel(target.xlabel)
    ax.set_ylabel(target.ylabel)
    ax.legend(ncols=2 if len(y_columns) > 3 else 1, columnspacing=0.8, handlelength=1.8)

    if x_is_numeric:
        left = (
            start_time
            if start_time is not None
            else (min(x_values) if len(x_values) else 0.0)
        )
        right = (
            cutoff_time
            if cutoff_time is not None
            else (max(x_values) if len(x_values) else None)
        )
        if right is None or right <= left:
            right = left + max(abs(left) * 0.01, 1.0)
        ax.set_xlim(left=left, right=right)
    else:
        ax.set_xticks(list(range(len(x_series))))
        ax.set_xticklabels([str(value) for value in x_series], rotation=45, ha="right")

    if x_is_numeric:
        for label in ax.get_xticklabels():
            label.set_rotation(45)
            label.set_ha("right")

    fig.tight_layout()
    clip_gridlines_to_x_range(ax, *ax.get_xlim())

    for fmt in formats:
        output_path = output_base.with_suffix(f".{fmt}")
        save_kwargs = {
            "bbox_inches": "tight",
            "pad_inches": FIGURE_PADDING_INCHES,
        }
        if fmt == "png":
            save_kwargs["dpi"] = 300
        fig.savefig(output_path, **save_kwargs)

    plt.close(fig)


def summarize_scene(
    scene_dir: Path,
    targets: list[TargetSpec],
    formats: list[str],
    selected_algorithms: list[str] | None = None,
    cutoff_time: float | None = None,
    convert_samples_to_us: bool = True,
    start_time: float | None = None,
) -> tuple[int, int]:
    algorithms = algorithm_directories(scene_dir, selected_algorithms)
    if not algorithms:
        warn(f"scene '{scene_dir.name}' has no algorithm directories, skipped")
        return 0, 0

    summary_dir = scene_dir / SUMMARY_DIR_NAME
    summary_dir.mkdir(parents=True, exist_ok=True)

    success_count = 0
    skipped_count = 0

    for target in targets:
        merged_df = merge_target_data(algorithms, target)
        if merged_df is None:
            warn(f"scene '{scene_dir.name}' target '{target.name}' has no usable data, skipped")
            skipped_count += 1
            continue

        output_base = summary_dir / target.name
        merged_df.to_csv(output_base.with_suffix(".csv"), index=False)
        plot_target(
            merged_df,
            target,
            output_base,
            formats,
            cutoff_time=cutoff_time,
            convert_samples_to_us=convert_samples_to_us,
            start_time=start_time,
        )
        success_count += 1

    return success_count, skipped_count


def summarize_scene_job(
    scene_dir_str: str,
    targets: list[TargetSpec],
    formats: list[str],
    selected_algorithms: list[str] | None,
    cutoff_time: float | None,
    convert_samples_to_us: bool,
    start_time: float | None,
) -> tuple[str, int, int, int]:
    scene_dir = Path(scene_dir_str)
    algorithms = algorithm_directories(scene_dir, selected_algorithms)
    success_count, skipped_count = summarize_scene(
        scene_dir,
        targets,
        formats,
        selected_algorithms,
        cutoff_time=cutoff_time,
        convert_samples_to_us=convert_samples_to_us,
        start_time=start_time,
    )
    return scene_dir.name, len(algorithms), success_count, skipped_count


def resolve_jobs(scene_count: int, requested_jobs: int | None) -> int:
    if scene_count <= 1:
        return 1
    if requested_jobs is not None:
        return max(1, min(requested_jobs, scene_count))
    cpu_count = os.cpu_count() or 1
    return max(1, min(cpu_count, scene_count))


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Summarize per-scene experiment results across algorithms.",
    )
    parser.add_argument(
        "--res-root",
        default="res",
        help="Root directory containing scene folders (default: res).",
    )
    parser.add_argument(
        "--scene",
        nargs="+",
        help="Specific scene names to process. Default: process all scenes under res root.",
    )
    parser.add_argument(
        "--algorithms",
        nargs="+",
        metavar="SCENE=ALGORITHM,...",
        help=(
            "Per-scene algorithm subdirectory names, in plot order; for example, "
            "motivation_1=bbm,dt motivation_2=bbm,large_dram. "
            "When --scene is omitted, process only the scenes listed here. "
            "Default: use all algorithm subdirectories in each selected scene."
        ),
    )
    parser.add_argument(
        "--start-times",
        nargs="+",
        metavar="SCENE=TIME",
        help=(
            "Per-scene non-negative x-axis start time; for example, motivation_1=100 "
            "motivation_2=250. The unit is microseconds for time axes and converted "
            "sample axes, or raw samples when sample conversion is disabled. Data "
            "before the start time is excluded from figures, while summary CSV files "
            "remain complete."
        ),
    )
    parser.add_argument(
        "--cutoff-times",
        nargs="+",
        metavar="SCENE=TIME",
        help=(
            "Per-scene positive x-axis cutoff; for example, motivation_1=500 "
            "motivation_2=1200. The unit is microseconds for time axes and converted "
            "sample axes, or raw samples when sample conversion is disabled. Data "
            "beyond the cutoff is excluded from figures, while summary CSV files "
            "remain complete."
        ),
    )
    parser.add_argument(
        "--convert-samples-to-us",
        action=argparse.BooleanOptionalAction,
        default=True,
        help=(
            "Convert 'Sample in Buffer' x-axis values using 1 sample = 2.5 ns "
            "(default: enabled). Use --no-convert-samples-to-us to keep raw samples."
        ),
    )
    parser.add_argument(
        "--targets",
        help=(
            "YAML file describing explicit summary targets. "
            "Default: use scripts/summary_targets.default.yaml."
        ),
    )
    parser.add_argument(
        "--formats",
        nargs="+",
        choices=("png", "pdf"),
        default=list(DEFAULT_FORMATS),
        help="Output figure formats (default: png pdf).",
    )
    parser.add_argument(
        "--jobs",
        type=int,
        help="Number of scenes to process in parallel. Default: min(scene count, CPU count).",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    res_root = Path(args.res_root).resolve()

    if not res_root.is_dir():
        raise FileNotFoundError(f"result root not found: {res_root}")

    scene_algorithms = parse_scene_algorithm_specs(args.algorithms)
    scene_start_times = parse_scene_start_specs(args.start_times)
    scene_cutoff_times = parse_scene_cutoff_specs(args.cutoff_times)
    if scene_start_times and scene_cutoff_times:
        for scene_name in scene_start_times.keys() & scene_cutoff_times.keys():
            if scene_start_times[scene_name] >= scene_cutoff_times[scene_name]:
                raise ValueError(
                    f"start time for scene {scene_name!r} must be less than its cutoff time"
                )

    selected_scene_names = args.scene
    if selected_scene_names is None:
        if scene_algorithms:
            selected_scene_names = list(scene_algorithms)
        elif scene_cutoff_times:
            selected_scene_names = list(scene_cutoff_times)
        elif scene_start_times:
            selected_scene_names = list(scene_start_times)

    scenes = scene_directories(res_root, selected_scene_names)
    if scene_algorithms:
        selected_scene_set = {scene.name for scene in scenes}
        missing_selections = [
            scene.name for scene in scenes if scene.name not in scene_algorithms
        ]
        extra_selections = [
            scene for scene in scene_algorithms if scene not in selected_scene_set
        ]
        if missing_selections:
            names = ", ".join(missing_selections)
            raise ValueError(f"algorithm selections missing for scenes: {names}")
        if extra_selections:
            names = ", ".join(extra_selections)
            raise ValueError(f"algorithm selections provided for unselected scenes: {names}")

    if scene_cutoff_times:
        selected_scene_set = {scene.name for scene in scenes}
        extra_cutoffs = [
            scene for scene in scene_cutoff_times if scene not in selected_scene_set
        ]
        if extra_cutoffs:
            names = ", ".join(extra_cutoffs)
            raise ValueError(f"cutoff times provided for unselected scenes: {names}")

    if scene_start_times:
        selected_scene_set = {scene.name for scene in scenes}
        extra_starts = [
            scene for scene in scene_start_times if scene not in selected_scene_set
        ]
        if extra_starts:
            names = ", ".join(extra_starts)
            raise ValueError(f"start times provided for unselected scenes: {names}")

    target_file = Path(args.targets).resolve() if args.targets else DEFAULT_TARGETS_PATH.resolve()
    targets = load_targets_from_yaml(target_file)
    print(f"[info] using target config '{target_file}' with {len(targets)} targets")
    jobs = resolve_jobs(len(scenes), args.jobs)

    processed_scenes = 0
    generated_targets = 0

    if jobs == 1:
        for scene_dir in scenes:
            selected_algorithms = (
                scene_algorithms[scene_dir.name] if scene_algorithms else None
            )
            cutoff_time = (
                scene_cutoff_times.get(scene_dir.name) if scene_cutoff_times else None
            )
            start_time = (
                scene_start_times.get(scene_dir.name) if scene_start_times else None
            )
            algorithms = algorithm_directories(scene_dir, selected_algorithms)
            print(
                f"[info] processing scene '{scene_dir.name}' "
                f"with {len(algorithms)} algorithms and {len(targets)} targets"
            )
            success_count, skipped_count = summarize_scene(
                scene_dir,
                targets,
                list(args.formats),
                selected_algorithms,
                cutoff_time,
                args.convert_samples_to_us,
                start_time,
            )
            print(
                f"[info] scene '{scene_dir.name}' completed: "
                f"{success_count} targets generated, {skipped_count} targets skipped"
            )
            processed_scenes += 1
            generated_targets += success_count
    else:
        print(f"[info] processing {len(scenes)} scenes in parallel with {jobs} workers")
        mp_context = multiprocessing.get_context("spawn")
        with ProcessPoolExecutor(max_workers=jobs, mp_context=mp_context) as executor:
            future_to_scene = {
                executor.submit(
                    summarize_scene_job,
                    str(scene_dir),
                    targets,
                    list(args.formats),
                    scene_algorithms[scene_dir.name] if scene_algorithms else None,
                    scene_cutoff_times.get(scene_dir.name) if scene_cutoff_times else None,
                    args.convert_samples_to_us,
                    scene_start_times.get(scene_dir.name) if scene_start_times else None,
                ): scene_dir
                for scene_dir in scenes
            }
            for future in as_completed(future_to_scene):
                scene_dir = future_to_scene[future]
                scene_name, algorithm_count, success_count, skipped_count = future.result()
                print(
                    f"[info] scene '{scene_name}' completed: "
                    f"{success_count} targets generated, {skipped_count} targets skipped "
                    f"across {algorithm_count} algorithms"
                )
                processed_scenes += 1
                generated_targets += success_count

    if processed_scenes == 0:
        warn("no scenes were processed")
        return 1

    print(f"[info] finished: {processed_scenes} scenes processed, {generated_targets} targets generated")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
