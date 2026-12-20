set REPO_ROOT [file dirname [file normalize [info script]]]
set image_dir [file join $REPO_ROOT fpga]
set external_image [expr {[info exists ::env(FPGA_TOP_IMAGE_DIR)] && $::env(FPGA_TOP_IMAGE_DIR) ne ""}]
if {$external_image} {
    set image_dir [file normalize $::env(FPGA_TOP_IMAGE_DIR)]
}
set FPGA_TOP_BITSTREAM_FILE [file join $image_dir hb_switch.bit]
set FPGA_TOP_PROBES_FILE [file join $image_dir hb_switch.ltx]

# New designs identify their mux layout in the VIO instance name exported by Vivado.
set requested_map ""
if {[info exists ::env(FPGA_TOP_PROBE_MAP)]} {
    set requested_map $::env(FPGA_TOP_PROBE_MAP)
}
if {$requested_map ni {"" current v2 legacy}} {
    error "Expected probe map current, v2 or legacy"
}
set probe_map $requested_map
if {[file isfile $FPGA_TOP_PROBES_FILE] && !($argv eq "--list" && $requested_map ne "")} {
    set channel [open $FPGA_TOP_PROBES_FILE r]
    set ltx [read $channel]
    close $channel
    if {[regexp {"name"\s*:\s*"(?:[^"]*/)?vio_stats_v3_i"} $ltx]} {
        set probe_map current
    } elseif {[regexp {"name"\s*:\s*"(?:[^"]*/)?vio_stats_v2_i"} $ltx]} {
        set probe_map v2
    } elseif {[regexp {"name"\s*:\s*"(?:[^"]*/)?vio_i"} $ltx]} {
        set probe_map legacy
    } elseif {$requested_map eq ""} {
        error "Unknown VIO in $FPGA_TOP_PROBES_FILE. Specify --probe-map current, v2 or legacy."
    }
    if {$requested_map ne "" && $requested_map ne $probe_map} {
        error "The requested $requested_map map conflicts with $FPGA_TOP_PROBES_FILE ($probe_map)."
    }
}
# Offline listing and dry runs also work before the first build.
if {$probe_map eq ""} { set probe_map current }

# The first name for each index is the raw CSV basename.
set throughput {
    buffer_throughput dram_read_throughput dram_write_throughput
    sram_write_throughput sram_read_throughput dram_total_throughput
    wbuffer_read_throughput tm_dram_write_throughput tm_dram_read_throughput
}
if {$probe_map ne "legacy"} {
    set probes {
        0 port_tx
        1 cell_tx
        2 {sram_usage sram_buffer_usage}
        3 {dram_usage dram_buffer_usage}
        4 total_dropped_pkt
    }
    set ports [expr {$probe_map eq "v2" ? 4 : 8}]
    set index 5
    for {set port 0} {$port < $ports} {incr port} {
        foreach signal {sram_voq_len dram_voq_len voq_len voq_state} {
            dict set probes $index ${signal}_$port
            incr index
        }
    }
    dict set probes $index $throughput
    set defaults [dict keys $probes]
} else {
    set probes {
        0  start_traffic
        3  pd_tx
        4  port_tx
        5  cell_tx
        6  {sram_usage sram_buffer_usage}
        7  {dram_usage dram_buffer_usage}
        8  total_dropped_pkt
        9  free_sram_cells
        10 wbuffer_usage
    }
    for {set port 0} {$port < 8} {incr port} {
        set base [expr {11 + 5 * $port}]
        foreach signal {sram_voq_len dram_voq_len voq_len dropped_pkt voq_state} {
            dict set probes $base ${signal}_$port
            incr base
        }
    }
    dict set probes 51 $throughput
    dict set probes 52 wbuffer_hit_cnt
    dict set probes 53 axi_aw_flat
    dict set probes 54 axi_w_flat
    dict set probes 55 axi_ar_flat
    dict set probes 56 read_first_scheduler
    dict set probes 57 wbuffer_read
    set defaults {6 7 8 9 10 3 4 5}
    for {set i 11} {$i <= 51} {incr i} { lappend defaults $i }
}

proc capture_indices {probes defaults selectors} {
    if {[llength $selectors] == 0} { return $defaults }

    dict for {index names} $probes {
        dict set lookup $index $index
        foreach name $names {
            dict set lookup $name $index
        }
    }

    set selected {}
    foreach arg $selectors {
        if {$arg eq ""} { error "Empty capture selector" }
        foreach selector [split $arg ,] {
            if {![dict exists $lookup $selector]} {
                error "Unknown capture '$selector'. See bash run.sh --list"
            }
            # Dict keys preserve first-request order and coalesce shared probes.
            dict set selected [dict get $lookup $selector] 1
        }
    }
    return [dict keys $selected]
}

# run.sh uses tclsh for offline selection and passes only indices to Vivado.
if {$argv eq "--list"} {
    dict for {index names} $probes {
        puts [format "%2d  %s" $index [join $names ", "]]
    }
    return
}
if {[lindex $argv 0] eq "--resolve"} {
    if {[catch {capture_indices $probes $defaults [lrange $argv 1 end]} indices]} {
        puts stderr $indices
        exit 2
    }
    puts $indices
    return
}
set indices [capture_indices $probes $defaults $argv]

set capture_dir [file join $REPO_ROOT results run]
if {[info exists ::env(FPGA_TOP_CAPTURE_DIR)] && $::env(FPGA_TOP_CAPTURE_DIR) ne ""} {
    set capture_dir [file join $REPO_ROOT $::env(FPGA_TOP_CAPTURE_DIR)]
}
file mkdir $capture_dir

open_hw_manager
connect_hw_server -url localhost:3121
set targets [get_hw_targets]
if {$external_image && [llength $targets] != 1} {
    error "Expected one FPGA hardware target"
}
open_hw_target [lindex $targets 0]
set devices [get_hw_devices]
set device [lindex $devices 0]
if {$external_image && ([llength $devices] != 1 || ![string match -nocase xcu50* [get_property PART $device]])} {
    error "Expected one XCU50 device"
}
current_hw_device $device

foreach index $indices {
    set name [lindex [dict get $probes $index] 0]
    puts "Capturing index $index ($name)"

    # Restart the same traffic sequence for every selected mux input.
    refresh_hw_device -update_hw_probes false $device
    set_property PROGRAM.FILE $FPGA_TOP_BITSTREAM_FILE $device
    set_property PROBES.FILE $FPGA_TOP_PROBES_FILE $device
    program_hw_devices $device
    refresh_hw_device $device

    set ila [get_hw_ilas -of_objects $device]
    set vio [get_hw_vios -of_objects $device]
    if {[llength $ila] != 1 || [llength $vio] != 1} {
        error "Expected one capture ILA and one VIO on $device"
    }
    set_property CONTROL.TRIGGER_POSITION 0 $ila
    set_property COMPARE_VALUE.0 eq1'b1 [get_hw_probes *start_traffic* -of_objects $ila]
    run_hw_ila $ila

    set_property OUTPUT_VALUE 1 [get_hw_probes user_rst_n -of_objects $vio]
    set_property OUTPUT_VALUE [format "%08X" $index] [get_hw_probes index -of_objects $vio]
    commit_hw_vio $vio
    wait_on_hw_ila $ila

    set file_name [file join $capture_dir "$name.csv"]
    write_hw_ila_data -force -csv_file $file_name [upload_hw_ila_data $ila]
}
