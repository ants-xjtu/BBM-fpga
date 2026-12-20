"""Exercise run.sh and the Vivado Tcl capture loop without a board."""

import csv
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
MOCK_VIVADO = """#!/usr/bin/env tclsh
if {[lrange $argv 0 6] ne "-mode batch -nolog -nojournal -source hbswitch_dbg.tcl -tclargs"} {
    error "Unexpected Vivado invocation: $argv"
}
set argv [lrange $argv 7 end]
puts "tclargs=$argv"
foreach command {open_hw_manager connect_hw_server open_hw_target current_hw_device
                 refresh_hw_device run_hw_ila commit_hw_vio wait_on_hw_ila} {
    proc $command args {}
}
proc get_hw_targets {} { return target }
proc get_hw_devices {} { return device }
proc get_property {key device} { return xcu50 }
proc get_hw_ilas args { return ila }
proc get_hw_vios args { return vio }
proc get_hw_probes {name args} { return $name }
proc program_hw_devices {device} { puts "program $device" }
proc set_property {key value probe} {
    if {$key eq "PROGRAM.FILE" && $value ne [file join $::env(TEST_IMAGE_DIR) hb_switch.bit]} {
        error "Wrong bitstream: $value"
    }
    if {$key eq "PROBES.FILE" && $value ne [file join $::env(TEST_IMAGE_DIR) hb_switch.ltx]} {
        error "Wrong probes: $value"
    }
    if {$key eq "OUTPUT_VALUE" && $probe eq "index"} { puts "index=$value" }
}
proc upload_hw_ila_data {ila} { return data }
proc write_hw_ila_data {force csv path data} {
    if {[file tail $path] eq "dram_usage.csv" && [info exists ::env(SKIP_DRAM)]} { return }
    set f [open $path w]
    puts $f {Sample in Buffer,out_reg[31:0]}
    puts $f {RADIX,HEX}
    if {[file tail $path] eq "buffer_throughput.csv"} {
        puts $f {0,00f00000}
        puts $f {1,00000f00}
    } elseif {[string match "voq_state_*.csv" [file tail $path]]} {
        puts $f {0,00000000}
        puts $f {1,00000001}
    } else {
        puts $f {0,00000010}
        puts $f {1,00000011}
    }
    close $f
}
source hbswitch_dbg.tcl
"""


class CaptureTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        for name in ("run.sh", "hbswitch_dbg.tcl", "post-process.sh"):
            shutil.copy(ROOT / name, self.root)
        (self.root / "scripts").symlink_to(ROOT / "scripts")
        vivado = self.root / "vivado"
        vivado.write_text(MOCK_VIVADO)
        vivado.chmod(0o755)
        self.env = dict(os.environ, PATH=f"{self.root}:{os.environ['PATH']}")
        self.env["TEST_IMAGE_DIR"] = str(self.root / "fpga")
        self.env.pop("SKIP_DRAM", None)
        self.raw = self.root / "results" / "run"

    def bash(self, *args, success=True):
        result = subprocess.run(
            ["bash", *args], cwd=self.root, env=self.env, capture_output=True, text=True
        )
        self.assertEqual(result.returncode == 0, success, result.stdout + result.stderr)
        return result.stdout

    def test_offline_selection(self):
        names = ["port_tx", "cell_tx", "sram_usage", "dram_usage", "total_dropped_pkt"]
        for port in range(8):
            names.extend(f"{field}_{port}" for field in ("sram_voq_len", "dram_voq_len", "voq_len", "voq_state"))
        names.append("buffer_throughput")
        expected = "ILA indices (38): " + " ".join(map(str, range(38)))
        self.assertIn(expected, self.bash("run.sh", "--dry-run"))
        self.assertIn(expected, self.bash("run.sh", "--dry-run", *names))
        listing = self.bash("run.sh", "--list")
        self.assertEqual([(int(row.split()[0]), row.split()[1].rstrip(",")) for row in listing.splitlines()],
                         list(enumerate(names)))
        self.assertIn("ILA indices (3): 37 3 2",
                      self.bash("run.sh", "--dry-run", "37,3,2", "dram_usage"))
        for invalid in ("bogus", "2,,3", "", *map(str, range(38, 65)), "start_traffic", "pd_tx",
                        "free_sram_cells", "wbuffer_usage", "dropped_pkt_0", "voq_state_8",
                        "voq_len_8", "wbuffer_hit_cnt", "axi_aw_flat", "axi_w_flat",
                        "axi_ar_flat", "read_first_scheduler", "wbuffer_read"):
            self.bash("run.sh", "2", invalid, success=False)
        self.assertFalse(self.raw.exists())

    def test_v2_and_current_probe_indices(self):
        for layout, ports, throughput in (("v2", 4, 21), ("current", 8, 37)):
            with self.subTest(layout=layout):
                command = ("run.sh", "--probe-map", layout, "--dry-run")
                expected = " ".join(map(str, range(throughput + 1)))
                self.assertEqual(self.bash(*command).splitlines()[0],
                                 f"ILA indices ({throughput + 1}): {expected}")
                states = [f"voq_state_{port}" for port in range(ports)]
                indices = [8 + 4 * port for port in range(ports)] + [throughput]
                self.assertEqual(self.bash(*command, *states, "buffer_throughput").splitlines()[0],
                                 f"ILA indices ({ports + 1}): " + " ".join(map(str, indices)))
                self.bash(*command, f"voq_state_{ports}", success=False)

    def test_external_probe_map(self):
        images = self.root / "selected images"
        images.mkdir()
        self.env["TEST_IMAGE_DIR"] = str(images)
        (images / "hb_switch.bit").write_text("test")
        probes = images / "hb_switch.ltx"
        external = ("run.sh", "--image-dir", images)
        names = ("port_tx", "cell_tx", "sram_usage", "dram_usage", "total_dropped_pkt",
                 "voq_len_2", "voq_state_3", "dram_read_throughput")
        for instance, indices, other in (
            ("vio_i", [4, 5, 6, 7, 8, 23, 30, 51], "current"),
            ("vio_stats_v2_i", [0, 1, 2, 3, 4, 15, 20, 21], "legacy"),
            ("vio_stats_v3_i", [0, 1, 2, 3, 4, 15, 20, 37], "v2"),
        ):
            probes.write_text('{"type":"VIO_V3","name":"' + instance + '"}')
            self.bash(*external, "--probe-map", other, "--dry-run", *names, success=False)
            output = self.bash(*external, *names)
            self.assertEqual([s for s in output.splitlines() if s.startswith("index=")],
                             [f"index={i:08X}" for i in indices])
            self.assertEqual({f.stem for f in self.raw.glob("*.csv")}, {*names[:-1], "buffer_throughput"})
        probes.write_text('{"name":"unrecognized"}')
        self.bash(*external, "--dry-run", *names, success=False)
        self.bash(*external, "--probe-map", "missing", "--dry-run", success=False)
        legacy = (*external, "--probe-map", "legacy")
        self.assertIn("ILA indices (50):", self.bash(*legacy, "--dry-run"))
        self.assertIn("ILA indices (4): 0 14 50 52",
                      self.bash(*legacy, "--dry-run", "start_traffic", "dropped_pkt_0",
                                "voq_state_7", "wbuffer_hit_cnt"))

    def test_four_metrics_use_three_captures(self):
        output = self.bash("run.sh", "sram_usage", "dram_usage",
                           "dram_read_throughput", "dram_write_throughput")
        self.assertIn("tclargs=2 3 37", output)
        self.assertEqual(output.count("program device"), 3)
        self.assertEqual([s for s in output.splitlines() if s.startswith("index=")],
                         ["index=00000002", "index=00000003", "index=00000025"])
        self.assertEqual({f.stem for f in self.raw.glob("*.csv")},
                         {"sram_usage", "dram_usage", "buffer_throughput"})

        self.bash("post-process.sh", "-o", "partial")
        processed = self.root / "results" / "partial"
        self.assertFalse((processed / "port_throughput.csv").exists())
        for memory in ("sram", "dram"):
            with (processed / f"{memory}_buffer_usage.csv").open() as csv_file:
                values = [row[f"{memory}_usage"] for row in csv.DictReader(csv_file)]
            self.assertEqual(values, ["16", "17"])
        for direction in ("read", "write"):
            with (processed / f"dram_{direction}_throughput.csv").open() as csv_file:
                self.assertEqual(next(csv.DictReader(csv_file))["completed_ops"], "1")

    def test_default_then_single_port_probe(self):
        self.assertEqual(self.bash("run.sh").count("program device"), 38)
        self.bash("post-process.sh")
        processed = self.root / "results" / "default"
        self.assertTrue((processed / "port_throughput.csv").exists())
        self.assertTrue((processed / "dram_read_throughput.csv").exists())
        self.assertTrue((processed / "tm_dropped_pkts.csv").exists())
        self.assertFalse((processed / "dropped_pkts.csv").exists())
        self.assertFalse((processed / "wbuffer_usage.csv").exists())
        for signal in ("sram_voq_len", "dram_voq_len", "voq_len", "voq_state"):
            with (processed / f"{signal}.csv").open() as csv_file:
                rows = csv.reader(csv_file)
                self.assertEqual(next(rows),
                                 ["Sample in Buffer", *(f"{signal}_{p}" for p in range(8))])
                if signal == "voq_state":
                    self.assertEqual(list(rows), [["0"] * 9, ["1"] * 9])

        self.bash("run.sh", "port_tx")
        self.assertEqual([f.stem for f in self.raw.glob("*.csv")], ["port_tx"])
        output = self.bash("post-process.sh")
        self.assertNotIn("computing port throughput", output)
        self.assertNotIn("computing buffer throughput", output)
        self.assertFalse((processed / "port_throughput.csv").exists())
        self.assertFalse((processed / "dram_read_throughput.csv").exists())

    def test_select_tables_for_separate_destinations(self):
        images = self.root / "selected images"
        images.mkdir()
        (images / "hb_switch.bit").write_text("test")
        (images / "hb_switch.ltx").write_text('{"name":"vio_stats_v3_i"}')
        self.env["TEST_IMAGE_DIR"] = str(images)
        raw = self.root / "raw captures"
        self.bash("run.sh", "--image-dir", images, "-o", raw, "2", "3", "37")
        self.assertFalse(self.raw.exists())

        first = self.root / "results" / "main results"
        second = self.root / "other results"
        second.mkdir()
        (second / "port.csv").write_text("keep")
        output = self.bash("post-process.sh", "-i", raw,
                           "-o", "main results", "-f", "sram_buffer_usage.csv,dram_read_throughput.csv",
                           "-o", second, "-f", "sram_buffer_usage.csv")
        self.assertEqual(output.count("computing buffer throughput"), 1)
        self.assertEqual({f.name for f in first.iterdir()}, {"sram_buffer_usage.csv", "dram_read_throughput.csv"})
        self.assertEqual({f.name for f in second.iterdir()}, {"sram_buffer_usage.csv", "port.csv"})
        self.assertEqual((second / "port.csv").read_text(), "keep")
        self.assertEqual((first / "sram_buffer_usage.csv").read_bytes(),
                         (second / "sram_buffer_usage.csv").read_bytes())

    def test_invalid_selection_preserves_earlier_destinations(self):
        self.bash("run.sh", "2")
        name = "sram_buffer_usage.csv"
        first = self.root / "first"
        first.mkdir()
        (first / name).write_text("keep")
        linked = self.root / "linked"
        linked.symlink_to(first, target_is_directory=True)
        second = self.root / "second"
        second.mkdir()
        (second / name).symlink_to(self.raw / "sram_usage.csv")
        for directory, selected in ((linked, name), (second, name), (self.raw, name),
                                    (first, "port.csv"), (first, "../ila_raw.csv"), (first, name + ",")):
            with self.subTest(directory=directory, selected=selected):
                self.bash("post-process.sh", "-o", first, "-f", name,
                          "-o", directory, "-f", selected, success=False)
                self.assertEqual((first / name).read_text(), "keep")
        self.assertTrue((second / name).is_symlink())

    def test_incomplete_export_keeps_previous_capture(self):
        self.bash("run.sh", "--probe-map", "legacy", "52")
        self.env["SKIP_DRAM"] = "yes"
        self.bash("run.sh", "2", "3", success=False)
        self.assertEqual([f.stem for f in self.raw.glob("*.csv")], ["wbuffer_hit_cnt"])
        self.bash("run.sh", "4")
        self.assertEqual([f.stem for f in self.raw.glob("*.csv")], ["total_dropped_pkt"])


if __name__ == "__main__":
    unittest.main()
