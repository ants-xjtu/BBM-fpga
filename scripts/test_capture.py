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
        default = [*range(6, 11), 3, 4, 5, *range(11, 53)]
        self.assertIn("ILA indices (50): " + " ".join(map(str, default)),
                      self.bash("run.sh", "--dry-run"))
        self.assertIn("51  buffer_throughput", self.bash("run.sh", "--list"))
        self.assertIn("ILA indices (3): 51 7 6",
                      self.bash("run.sh", "--dry-run", "51,7,6", "dram_usage"))
        for invalid in ("bogus", "6,,7", "", "2", "58", "64"):
            self.bash("run.sh", "6", invalid, success=False)
        self.assertFalse(self.raw.exists())

    def test_four_metrics_use_three_captures(self):
        output = self.bash("run.sh", "sram_usage", "dram_usage",
                           "dram_read_throughput", "dram_write_throughput")
        self.assertIn("tclargs=6 7 51", output)
        self.assertEqual(output.count("program device"), 3)
        self.assertEqual([s for s in output.splitlines() if s.startswith("index=")],
                         ["index=00000006", "index=00000007", "index=00000033"])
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
        self.assertEqual(self.bash("run.sh").count("program device"), 50)
        self.bash("post-process.sh")
        processed = self.root / "results" / "default"
        self.assertTrue((processed / "port_throughput.csv").exists())
        self.assertTrue((processed / "dram_read_throughput.csv").exists())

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
        for name in ("hb_switch.bit", "hb_switch.ltx"):
            (images / name).write_text("test")
        self.env["TEST_IMAGE_DIR"] = str(images)
        raw = self.root / "raw captures"
        self.bash("run.sh", "--image-dir", images, "-o", raw, "6", "7", "51")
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
        self.bash("run.sh", "6")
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
        self.bash("run.sh", "51")
        self.env["SKIP_DRAM"] = "yes"
        self.bash("run.sh", "6", "7", success=False)
        self.assertEqual([f.stem for f in self.raw.glob("*.csv")], ["buffer_throughput"])


if __name__ == "__main__":
    unittest.main()
