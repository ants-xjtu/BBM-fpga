# run.sh supplies the 38-probe design and an ordered sequence of name/index pairs.
set image_dir [file normalize $::env(FPGA_TOP_IMAGE_DIR)]
set capture_dir [file normalize $::env(FPGA_TOP_CAPTURE_DIR)]
set FPGA_TOP_BITSTREAM_FILE [file join $image_dir hb_switch.bit]
set FPGA_TOP_PROBES_FILE [file join $image_dir hb_switch.ltx]

open_hw_manager
connect_hw_server -url localhost:3121
set targets [get_hw_targets]
if {[llength $targets] != 1} {
    error "Expected one FPGA hardware target"
}
open_hw_target [lindex $targets 0]
set devices [get_hw_devices]
set device [lindex $devices 0]
if {[llength $devices] != 1 || ![string match -nocase xcu50* [get_property PART $device]]} {
    error "Expected one XCU50 device"
}
current_hw_device $device

foreach {name index} $argv {
    puts "Capturing $name"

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
