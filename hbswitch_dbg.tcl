# Tcl script to trigger all ILAs based on the 'start_traffic' signal

set REPO_ROOT [file dirname [file normalize [info script]]]
set capture_dir [file join $REPO_ROOT results run]
if {[info exists ::env(FPGA_TOP_CAPTURE_DIR)] && $::env(FPGA_TOP_CAPTURE_DIR) ne ""} {
    set capture_dir [file join $REPO_ROOT $::env(FPGA_TOP_CAPTURE_DIR)]
}
file mkdir $capture_dir

# Open hardware manager
open_hw_manager
connect_hw_server -url localhost:3121
get_hw_targets -verbose
get_hw_devices -verbose
open_hw_target [lindex [get_hw_target] 0]

set map(0) "start_traffic"
set map(1) "port_in"
set map(2) "pkt_valid"
set map(3) "pd_tx"
set map(4) "port_tx"
set map(5) "cell_tx"
set map(6) "sram_usage"
set map(7) "dram_usage"
set map(8) "total_dropped_pkt"
set map(9) "free_sram_cells"
set map(10) "wbuffer_usage"
set map(11) "sram_voq_len_0"
set map(12) "dram_voq_len_0"
set map(13) "voq_len_0"
set map(14) "dropped_pkt_0"
set map(15) "voq_state_0"
set map(16) "sram_voq_len_1"
set map(17) "dram_voq_len_1"
set map(18) "voq_len_1"
set map(19) "dropped_pkt_1"
set map(20) "voq_state_1"
set map(21) "sram_voq_len_2"
set map(22) "dram_voq_len_2"
set map(23) "voq_len_2"
set map(24) "dropped_pkt_2"
set map(25) "voq_state_2"
set map(26) "sram_voq_len_3"
set map(27) "dram_voq_len_3"
set map(28) "voq_len_3"
set map(29) "dropped_pkt_3"
set map(30) "voq_state_3"
set map(31) "sram_voq_len_4"
set map(32) "dram_voq_len_4"
set map(33) "voq_len_4"
set map(34) "dropped_pkt_4"
set map(35) "voq_state_4"
set map(36) "sram_voq_len_5"
set map(37) "dram_voq_len_5"
set map(38) "voq_len_5"
set map(39) "dropped_pkt_5"
set map(40) "voq_state_5"
set map(41) "sram_voq_len_6"
set map(42) "dram_voq_len_6"
set map(43) "voq_len_6"
set map(44) "dropped_pkt_6"
set map(45) "voq_state_6"
set map(46) "sram_voq_len_7"
set map(47) "dram_voq_len_7"
set map(48) "voq_len_7"
set map(49) "dropped_pkt_7"
set map(50) "voq_state_7"
set map(51) "buffer_throughput"
set map(52) "wbuffer_hit_cnt"
set map(53) "axi_aw_flat"
set map(54) "axi_w_flat"
set map(55) "axi_ar_flat"
set map(56) "read_first_scheuler"
set map(57) "wbuffer_read"
set map(58) "dram_read_meta_queue_len"
set map(59) "dram_read_data_queue_len"
set map(60) "dram_read_req_cnt"
set map(61) "dram_read_data_cnt"
set map(62) "req_checked_type"
set map(63) "req_checked_valid"

set trace_admin false
set trace_port_tx true
set trace_tm true
set trace_port_0 true
set trace_port_1 true
set trace_port_2 true
set trace_port_3 true
set trace_port_4 true
set trace_port_5 true
set trace_port_6 true
set trace_port_7 true
set trace_debug false
set trace_default false
set trace_buffer true

if {$trace_default} {
    # Program and Refresh
        current_hw_device [lindex [get_hw_devices] 0]
        refresh_hw_device -update_hw_probes false [lindex [get_hw_devices] 0]
        set_property PROGRAM.FILE {fpga/hb_switch.bit} [lindex [get_hw_devices] 0]
        set_property PROBES.FILE {fpga/hb_switch.ltx} [lindex [get_hw_devices] 0]
        program_hw_devices [lindex [get_hw_devices] 0]

        refresh_hw_device [lindex [get_hw_devices] 0]

        # 1. Get all ILA instances in the design
        set ilas [get_hw_ilas]

        if {[llength $ilas] == 0} {
            puts "Error: No ILA instances found in the design."
            return
        }

        puts "Found [llength $ilas] ILA(s): $ilas"
        puts "Setting 'start_traffic' as the trigger for all ILAs."

        # 2. Configure the trigger condition for each ILA
        foreach ila_instance $ilas {
            set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas $ila_instance]
            # Find the probe for 'start_traffic'. Use a wildcard to be robust.
            set probe [get_hw_probes *start_traffic* -of_objects $ila_instance]
            puts "$probe"
            set_property COMPARE_VALUE.0 eq1'b1 $probe
        }

        # 3. Arm all ILAs at the same time
        puts "Arming all ILAs..."
        run_hw_ila $ilas

        set vio [lindex [get_hw_vios] 0]
        set_property OUTPUT_VALUE 1 [get_hw_probes user_rst_n -of_objects $vio]
        set_property OUTPUT_VALUE [format "%08X" 0] [get_hw_probes index -of_objects $vio]
        commit_hw_vio $vio

        # 4. Wait for any of the ILAs to be triggered
        puts "Waiting for trigger event (start_traffic = 1)..."
        wait_on_hw_ila $ilas

        puts "Trigger condition met! All ILAs have captured data."

        # --- CSV Format Configuration ---
        # Set the desired radix for the output data.
        # Valid options include: HEX, BIN, OCT, DEC, UNSIGNED, SIGNED, ASCII
        set csv_radix HEX

        # --- Data Export Logic ---
        foreach ila_instance $ilas {
            # Get the instance name to create a unique filename
            set ila_name [get_property NAME $ila_instance]
            set file_name [file join $capture_dir hbm_manager.csv]
            
            puts "Writing data for $ila_name to $file_name"
            
            # Get the data object for the current ILA
            set ila_data_obj [get_hw_ila_data -of_objects $ila_instance]
            
            set current_hw_ila_data [upload_hw_ila_data $ila_instance]
            # Write the data to a CSV file with a header.
            # Use -force to overwrite any existing file with the same name.
            if {[llength $ila_data_obj] > 0} {
                write_hw_ila_data -force -csv_file $file_name [current_hw_ila_data]
            } else {
                puts "Warning: No data object found for $ila_name. Skipping CSV export for this ILA."
            }
        }

        puts "CSV export complete."
}

if {$trace_admin} {
    for {set a 2} {$a < 3} {incr a} {
        # Program and Refresh
        current_hw_device [lindex [get_hw_devices] 0]
        refresh_hw_device -update_hw_probes false [lindex [get_hw_devices] 0]
        set_property PROGRAM.FILE {fpga/hb_switch.bit} [lindex [get_hw_devices] 0]
        set_property PROBES.FILE {fpga/hb_switch.ltx} [lindex [get_hw_devices] 0]
        program_hw_devices [lindex [get_hw_devices] 0]

        refresh_hw_device [lindex [get_hw_devices] 0]

        # 1. Get all ILA instances in the design
        set ilas [get_hw_ilas]

        if {[llength $ilas] == 0} {
            puts "Error: No ILA instances found in the design."
            return
        }

        puts "Found [llength $ilas] ILA(s): $ilas"
        puts "Setting 'start_traffic' as the trigger for all ILAs."

        # 2. Configure the trigger condition for each ILA
        foreach ila_instance $ilas {
            set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas $ila_instance]
            # Find the probe for 'start_traffic'. Use a wildcard to be robust.
            set probe [get_hw_probes *out* -of_objects $ila_instance]
            puts "$probe"
            set_property COMPARE_VALUE.0 eq32'h00000001 $probe
        }

        # 3. Arm all ILAs at the same time
        puts "Arming all ILAs..."
        run_hw_ila $ilas

        set vio [lindex [get_hw_vios] 0]
        set_property OUTPUT_VALUE 1 [get_hw_probes user_rst_n -of_objects $vio]
        set_property OUTPUT_VALUE [format "%08X" $a] [get_hw_probes index -of_objects $vio]
        commit_hw_vio $vio

        # 4. Wait for any of the ILAs to be triggered
        puts "Waiting for trigger event (start_traffic = 1)..."
        wait_on_hw_ila $ilas

        puts "Trigger condition met! All ILAs have captured data."

        # --- CSV Format Configuration ---
        # Set the desired radix for the output data.
        # Valid options include: HEX, BIN, OCT, DEC, UNSIGNED, SIGNED, ASCII
        set csv_radix HEX

        # --- Data Export Logic ---
        foreach ila_instance $ilas {
            # Get the instance name to create a unique filename
            set ila_name [get_property NAME $ila_instance]
            set file_name [file join $capture_dir "$map($a).csv"]
            
            puts "Writing data for $ila_name to $file_name"
            
            # Get the data object for the current ILA
            set ila_data_obj [get_hw_ila_data -of_objects $ila_instance]
            
            set current_hw_ila_data [upload_hw_ila_data $ila_instance]
            # Write the data to a CSV file with a header.
            # Use -force to overwrite any existing file with the same name.
            if {[llength $ila_data_obj] > 0} {
                write_hw_ila_data -force -csv_file $file_name [current_hw_ila_data]
            } else {
                puts "Warning: No data object found for $ila_name. Skipping CSV export for this ILA."
            }
        }

        puts "CSV export complete."

        # after 10000
    }
}

# trace tm stats
if {$trace_tm} {
    for {set a 6} {$a < 11} {incr a} {
        # Program and Refresh
        current_hw_device [lindex [get_hw_devices] 0]
        refresh_hw_device -update_hw_probes false [lindex [get_hw_devices] 0]
        set_property PROGRAM.FILE {fpga/hb_switch.bit} [lindex [get_hw_devices] 0]
        set_property PROBES.FILE {fpga/hb_switch.ltx} [lindex [get_hw_devices] 0]
        program_hw_devices [lindex [get_hw_devices] 0]

        refresh_hw_device [lindex [get_hw_devices] 0]

        # 1. Get all ILA instances in the design
        set ilas [get_hw_ilas]

        if {[llength $ilas] == 0} {
            puts "Error: No ILA instances found in the design."
            return
        }

        puts "Found [llength $ilas] ILA(s): $ilas"
        puts "Setting 'start_traffic' as the trigger for all ILAs."

        # 2. Configure the trigger condition for each ILA
        foreach ila_instance $ilas {
            set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas $ila_instance]
            # Find the probe for 'start_traffic'. Use a wildcard to be robust.
            set probe [get_hw_probes *start_traffic* -of_objects $ila_instance]
            puts "$probe"
            set_property COMPARE_VALUE.0 eq1'b1 $probe
        }

        # 3. Arm all ILAs at the same time
        puts "Arming all ILAs..."
        run_hw_ila $ilas

        set vio [lindex [get_hw_vios] 0]
        set_property OUTPUT_VALUE 1 [get_hw_probes user_rst_n -of_objects $vio]
        set_property OUTPUT_VALUE [format "%08X" $a] [get_hw_probes index -of_objects $vio]
        commit_hw_vio $vio

        # 4. Wait for any of the ILAs to be triggered
        puts "Waiting for trigger event (start_traffic = 1)..."
        wait_on_hw_ila $ilas

        puts "Trigger condition met! All ILAs have captured data."

        # --- CSV Format Configuration ---
        # Set the desired radix for the output data.
        # Valid options include: HEX, BIN, OCT, DEC, UNSIGNED, SIGNED, ASCII
        set csv_radix HEX

        # --- Data Export Logic ---
        foreach ila_instance $ilas {
            # Get the instance name to create a unique filename
            set ila_name [get_property NAME $ila_instance]
            set file_name [file join $capture_dir "$map($a).csv"]
            
            puts "Writing data for $ila_name to $file_name"
            
            # Get the data object for the current ILA
            set ila_data_obj [get_hw_ila_data -of_objects $ila_instance]
            
            set current_hw_ila_data [upload_hw_ila_data $ila_instance]
            # Write the data to a CSV file with a header.
            # Use -force to overwrite any existing file with the same name.
            if {[llength $ila_data_obj] > 0} {
                write_hw_ila_data -force -csv_file $file_name [current_hw_ila_data]
            } else {
                puts "Warning: No data object found for $ila_name. Skipping CSV export for this ILA."
            }
        }

        puts "CSV export complete."

        # after 10000
    }
}

# trace port tx
if {$trace_port_tx} {
    for {set a 3} {$a < 6} {incr a} {
        # Program and Refresh
        current_hw_device [lindex [get_hw_devices] 0]
        refresh_hw_device -update_hw_probes false [lindex [get_hw_devices] 0]
        set_property PROGRAM.FILE {fpga/hb_switch.bit} [lindex [get_hw_devices] 0]
        set_property PROBES.FILE {fpga/hb_switch.ltx} [lindex [get_hw_devices] 0]
        program_hw_devices [lindex [get_hw_devices] 0]

        refresh_hw_device [lindex [get_hw_devices] 0]

        # 1. Get all ILA instances in the design
        set ilas [get_hw_ilas]

        if {[llength $ilas] == 0} {
            puts "Error: No ILA instances found in the design."
            return
        }

        puts "Found [llength $ilas] ILA(s): $ilas"
        puts "Setting 'start_traffic' as the trigger for all ILAs."

        # 2. Configure the trigger condition for each ILA
        foreach ila_instance $ilas {
            set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas $ila_instance]
            # Find the probe for 'start_traffic'. Use a wildcard to be robust.
            set probe [get_hw_probes *start_traffic* -of_objects $ila_instance]
            puts "$probe"
            set_property COMPARE_VALUE.0 eq1'b1 $probe
        }

        # 3. Arm all ILAs at the same time
        puts "Arming all ILAs..."
        run_hw_ila $ilas

        set vio [lindex [get_hw_vios] 0]
        set_property OUTPUT_VALUE 1 [get_hw_probes user_rst_n -of_objects $vio]
        set_property OUTPUT_VALUE [format "%08X" $a] [get_hw_probes index -of_objects $vio]
        commit_hw_vio $vio

        # 4. Wait for any of the ILAs to be triggered
        puts "Waiting for trigger event (start_traffic = 1)..."
        wait_on_hw_ila $ilas

        puts "Trigger condition met! All ILAs have captured data."

        # --- CSV Format Configuration ---
        # Set the desired radix for the output data.
        # Valid options include: HEX, BIN, OCT, DEC, UNSIGNED, SIGNED, ASCII
        set csv_radix HEX

        # --- Data Export Logic ---
        foreach ila_instance $ilas {
            # Get the instance name to create a unique filename
            set ila_name [get_property NAME $ila_instance]
            set file_name [file join $capture_dir "$map($a).csv"]
            
            puts "Writing data for $ila_name to $file_name"
            
            # Get the data object for the current ILA
            set ila_data_obj [get_hw_ila_data -of_objects $ila_instance]
            
            set current_hw_ila_data [upload_hw_ila_data $ila_instance]
            # Write the data to a CSV file with a header.
            # Use -force to overwrite any existing file with the same name.
            if {[llength $ila_data_obj] > 0} {
                write_hw_ila_data -force -csv_file $file_name [current_hw_ila_data]
            } else {
                puts "Warning: No data object found for $ila_name. Skipping CSV export for this ILA."
            }
        }

        puts "CSV export complete."

        # after 10000
    }
}

# trace voq port 0
if {$trace_port_0} {
    for {set a 11} {$a < 16} {incr a} {
        # Program and Refresh
        current_hw_device [lindex [get_hw_devices] 0]
        refresh_hw_device -update_hw_probes false [lindex [get_hw_devices] 0]
        set_property PROGRAM.FILE {fpga/hb_switch.bit} [lindex [get_hw_devices] 0]
        set_property PROBES.FILE {fpga/hb_switch.ltx} [lindex [get_hw_devices] 0]
        program_hw_devices [lindex [get_hw_devices] 0]

        refresh_hw_device [lindex [get_hw_devices] 0]

        # 1. Get all ILA instances in the design
        set ilas [get_hw_ilas]

        if {[llength $ilas] == 0} {
            puts "Error: No ILA instances found in the design."
            return
        }

        puts "Found [llength $ilas] ILA(s): $ilas"
        puts "Setting 'start_traffic' as the trigger for all ILAs."

        # 2. Configure the trigger condition for each ILA
        foreach ila_instance $ilas {
            set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas $ila_instance]
            # Find the probe for 'start_traffic'. Use a wildcard to be robust.
            set probe [get_hw_probes *start_traffic* -of_objects $ila_instance]
            puts "$probe"
            set_property COMPARE_VALUE.0 eq1'b1 $probe
        }

        # 3. Arm all ILAs at the same time
        puts "Arming all ILAs..."
        run_hw_ila $ilas

        set vio [lindex [get_hw_vios] 0]
        set_property OUTPUT_VALUE 1 [get_hw_probes user_rst_n -of_objects $vio]
        set_property OUTPUT_VALUE [format "%08X" $a] [get_hw_probes index -of_objects $vio]
        commit_hw_vio $vio

        # 4. Wait for any of the ILAs to be triggered
        puts "Waiting for trigger event (start_traffic = 1)..."
        wait_on_hw_ila $ilas

        puts "Trigger condition met! All ILAs have captured data."

        # --- CSV Format Configuration ---
        # Set the desired radix for the output data.
        # Valid options include: HEX, BIN, OCT, DEC, UNSIGNED, SIGNED, ASCII
        set csv_radix HEX

        # --- Data Export Logic ---
        foreach ila_instance $ilas {
            # Get the instance name to create a unique filename
            set ila_name [get_property NAME $ila_instance]
            set file_name [file join $capture_dir "$map($a).csv"]
            
            puts "Writing data for $ila_name to $file_name"
            
            # Get the data object for the current ILA
            set ila_data_obj [get_hw_ila_data -of_objects $ila_instance]
            
            set current_hw_ila_data [upload_hw_ila_data $ila_instance]
            # Write the data to a CSV file with a header.
            # Use -force to overwrite any existing file with the same name.
            if {[llength $ila_data_obj] > 0} {
                write_hw_ila_data -force -csv_file $file_name [current_hw_ila_data]
            } else {
                puts "Warning: No data object found for $ila_name. Skipping CSV export for this ILA."
            }
        }

        puts "CSV export complete."

        # after 10000
    }
}

# trace voq port 1
if {$trace_port_1} {
    for {set a 16} {$a < 21} {incr a} {
        # Program and Refresh
        current_hw_device [lindex [get_hw_devices] 0]
        refresh_hw_device -update_hw_probes false [lindex [get_hw_devices] 0]
        set_property PROGRAM.FILE {fpga/hb_switch.bit} [lindex [get_hw_devices] 0]
        set_property PROBES.FILE {fpga/hb_switch.ltx} [lindex [get_hw_devices] 0]
        program_hw_devices [lindex [get_hw_devices] 0]

        refresh_hw_device [lindex [get_hw_devices] 0]

        # 1. Get all ILA instances in the design
        set ilas [get_hw_ilas]

        if {[llength $ilas] == 0} {
            puts "Error: No ILA instances found in the design."
            return
        }

        puts "Found [llength $ilas] ILA(s): $ilas"
        puts "Setting 'start_traffic' as the trigger for all ILAs."

        # 2. Configure the trigger condition for each ILA
        foreach ila_instance $ilas {
            set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas $ila_instance]
            # Find the probe for 'start_traffic'. Use a wildcard to be robust.
            set probe [get_hw_probes *start_traffic* -of_objects $ila_instance]
            puts "$probe"
            set_property COMPARE_VALUE.0 eq1'b1 $probe
        }

        # 3. Arm all ILAs at the same time
        puts "Arming all ILAs..."
        run_hw_ila $ilas

        set vio [lindex [get_hw_vios] 0]
        set_property OUTPUT_VALUE 1 [get_hw_probes user_rst_n -of_objects $vio]
        set_property OUTPUT_VALUE [format "%08X" $a] [get_hw_probes index -of_objects $vio]
        commit_hw_vio $vio

        # 4. Wait for any of the ILAs to be triggered
        puts "Waiting for trigger event (start_traffic = 1)..."
        wait_on_hw_ila $ilas

        puts "Trigger condition met! All ILAs have captured data."

        # --- CSV Format Configuration ---
        # Set the desired radix for the output data.
        # Valid options include: HEX, BIN, OCT, DEC, UNSIGNED, SIGNED, ASCII
        set csv_radix HEX

        # --- Data Export Logic ---
        foreach ila_instance $ilas {
            # Get the instance name to create a unique filename
            set ila_name [get_property NAME $ila_instance]
            set file_name [file join $capture_dir "$map($a).csv"]
            
            puts "Writing data for $ila_name to $file_name"
            
            # Get the data object for the current ILA
            set ila_data_obj [get_hw_ila_data -of_objects $ila_instance]
            
            set current_hw_ila_data [upload_hw_ila_data $ila_instance]
            # Write the data to a CSV file with a header.
            # Use -force to overwrite any existing file with the same name.
            if {[llength $ila_data_obj] > 0} {
                write_hw_ila_data -force -csv_file $file_name [current_hw_ila_data]
            } else {
                puts "Warning: No data object found for $ila_name. Skipping CSV export for this ILA."
            }
        }

        puts "CSV export complete."

        # after 10000
    }
}

# trace voq port 2
if {$trace_port_2} {
    for {set a 21} {$a < 26} {incr a} {
        # Program and Refresh
        current_hw_device [lindex [get_hw_devices] 0]
        refresh_hw_device -update_hw_probes false [lindex [get_hw_devices] 0]
        set_property PROGRAM.FILE {fpga/hb_switch.bit} [lindex [get_hw_devices] 0]
        set_property PROBES.FILE {fpga/hb_switch.ltx} [lindex [get_hw_devices] 0]
        program_hw_devices [lindex [get_hw_devices] 0]

        refresh_hw_device [lindex [get_hw_devices] 0]

        # 1. Get all ILA instances in the design
        set ilas [get_hw_ilas]

        if {[llength $ilas] == 0} {
            puts "Error: No ILA instances found in the design."
            return
        }

        puts "Found [llength $ilas] ILA(s): $ilas"
        puts "Setting 'start_traffic' as the trigger for all ILAs."

        # 2. Configure the trigger condition for each ILA
        foreach ila_instance $ilas {
            set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas $ila_instance]
            # Find the probe for 'start_traffic'. Use a wildcard to be robust.
            set probe [get_hw_probes *start_traffic* -of_objects $ila_instance]
            puts "$probe"
            set_property COMPARE_VALUE.0 eq1'b1 $probe
        }

        # 3. Arm all ILAs at the same time
        puts "Arming all ILAs..."
        run_hw_ila $ilas

        set vio [lindex [get_hw_vios] 0]
        set_property OUTPUT_VALUE 1 [get_hw_probes user_rst_n -of_objects $vio]
        set_property OUTPUT_VALUE [format "%08X" $a] [get_hw_probes index -of_objects $vio]
        commit_hw_vio $vio

        # 4. Wait for any of the ILAs to be triggered
        puts "Waiting for trigger event (start_traffic = 1)..."
        wait_on_hw_ila $ilas

        puts "Trigger condition met! All ILAs have captured data."

        # --- CSV Format Configuration ---
        # Set the desired radix for the output data.
        # Valid options include: HEX, BIN, OCT, DEC, UNSIGNED, SIGNED, ASCII
        set csv_radix HEX

        # --- Data Export Logic ---
        foreach ila_instance $ilas {
            # Get the instance name to create a unique filename
            set ila_name [get_property NAME $ila_instance]
            set file_name [file join $capture_dir "$map($a).csv"]
            
            puts "Writing data for $ila_name to $file_name"
            
            # Get the data object for the current ILA
            set ila_data_obj [get_hw_ila_data -of_objects $ila_instance]
            
            set current_hw_ila_data [upload_hw_ila_data $ila_instance]
            # Write the data to a CSV file with a header.
            # Use -force to overwrite any existing file with the same name.
            if {[llength $ila_data_obj] > 0} {
                write_hw_ila_data -force -csv_file $file_name [current_hw_ila_data]
            } else {
                puts "Warning: No data object found for $ila_name. Skipping CSV export for this ILA."
            }
        }

        puts "CSV export complete."

        # after 10000
    }

}

# trace voq port 3
if {$trace_port_3} {
    for {set a 26} {$a < 31} {incr a} {
        # Program and Refresh
        current_hw_device [lindex [get_hw_devices] 0]
        refresh_hw_device -update_hw_probes false [lindex [get_hw_devices] 0]
        set_property PROGRAM.FILE {fpga/hb_switch.bit} [lindex [get_hw_devices] 0]
        set_property PROBES.FILE {fpga/hb_switch.ltx} [lindex [get_hw_devices] 0]
        program_hw_devices [lindex [get_hw_devices] 0]

        refresh_hw_device [lindex [get_hw_devices] 0]

        # 1. Get all ILA instances in the design
        set ilas [get_hw_ilas]

        if {[llength $ilas] == 0} {
            puts "Error: No ILA instances found in the design."
            return
        }

        puts "Found [llength $ilas] ILA(s): $ilas"
        puts "Setting 'start_traffic' as the trigger for all ILAs."

        # 2. Configure the trigger condition for each ILA
        foreach ila_instance $ilas {
            set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas $ila_instance]
            # Find the probe for 'start_traffic'. Use a wildcard to be robust.
            set probe [get_hw_probes *start_traffic* -of_objects $ila_instance]
            puts "$probe"
            set_property COMPARE_VALUE.0 eq1'b1 $probe
        }

        # 3. Arm all ILAs at the same time
        puts "Arming all ILAs..."
        run_hw_ila $ilas

        set vio [lindex [get_hw_vios] 0]
        set_property OUTPUT_VALUE 1 [get_hw_probes user_rst_n -of_objects $vio]
        set_property OUTPUT_VALUE [format "%08X" $a] [get_hw_probes index -of_objects $vio]
        commit_hw_vio $vio

        # 4. Wait for any of the ILAs to be triggered
        puts "Waiting for trigger event (start_traffic = 1)..."
        wait_on_hw_ila $ilas

        puts "Trigger condition met! All ILAs have captured data."

        # --- CSV Format Configuration ---
        # Set the desired radix for the output data.
        # Valid options include: HEX, BIN, OCT, DEC, UNSIGNED, SIGNED, ASCII
        set csv_radix HEX

        # --- Data Export Logic ---
        foreach ila_instance $ilas {
            # Get the instance name to create a unique filename
            set ila_name [get_property NAME $ila_instance]
            set file_name [file join $capture_dir "$map($a).csv"]
            
            puts "Writing data for $ila_name to $file_name"
            
            # Get the data object for the current ILA
            set ila_data_obj [get_hw_ila_data -of_objects $ila_instance]
            
            set current_hw_ila_data [upload_hw_ila_data $ila_instance]
            # Write the data to a CSV file with a header.
            # Use -force to overwrite any existing file with the same name.
            if {[llength $ila_data_obj] > 0} {
                write_hw_ila_data -force -csv_file $file_name [current_hw_ila_data]
            } else {
                puts "Warning: No data object found for $ila_name. Skipping CSV export for this ILA."
            }
        }

        puts "CSV export complete."

        # after 10000
    }

}

# trace voq port 4
if {$trace_port_4} {
    for {set a 31} {$a < 36} {incr a} {
        # Program and Refresh
        current_hw_device [lindex [get_hw_devices] 0]
        refresh_hw_device -update_hw_probes false [lindex [get_hw_devices] 0]
        set_property PROGRAM.FILE {fpga/hb_switch.bit} [lindex [get_hw_devices] 0]
        set_property PROBES.FILE {fpga/hb_switch.ltx} [lindex [get_hw_devices] 0]
        program_hw_devices [lindex [get_hw_devices] 0]

        refresh_hw_device [lindex [get_hw_devices] 0]

        # 1. Get all ILA instances in the design
        set ilas [get_hw_ilas]

        if {[llength $ilas] == 0} {
            puts "Error: No ILA instances found in the design."
            return
        }

        puts "Found [llength $ilas] ILA(s): $ilas"
        puts "Setting 'start_traffic' as the trigger for all ILAs."

        # 2. Configure the trigger condition for each ILA
        foreach ila_instance $ilas {
            set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas $ila_instance]
            # Find the probe for 'start_traffic'. Use a wildcard to be robust.
            set probe [get_hw_probes *start_traffic* -of_objects $ila_instance]
            puts "$probe"
            set_property COMPARE_VALUE.0 eq1'b1 $probe
        }

        # 3. Arm all ILAs at the same time
        puts "Arming all ILAs..."
        run_hw_ila $ilas

        set vio [lindex [get_hw_vios] 0]
        set_property OUTPUT_VALUE 1 [get_hw_probes user_rst_n -of_objects $vio]
        set_property OUTPUT_VALUE [format "%08X" $a] [get_hw_probes index -of_objects $vio]
        commit_hw_vio $vio

        # 4. Wait for any of the ILAs to be triggered
        puts "Waiting for trigger event (start_traffic = 1)..."
        wait_on_hw_ila $ilas

        puts "Trigger condition met! All ILAs have captured data."

        # --- CSV Format Configuration ---
        # Set the desired radix for the output data.
        # Valid options include: HEX, BIN, OCT, DEC, UNSIGNED, SIGNED, ASCII
        set csv_radix HEX

        # --- Data Export Logic ---
        foreach ila_instance $ilas {
            # Get the instance name to create a unique filename
            set ila_name [get_property NAME $ila_instance]
            set file_name [file join $capture_dir "$map($a).csv"]
            
            puts "Writing data for $ila_name to $file_name"
            
            # Get the data object for the current ILA
            set ila_data_obj [get_hw_ila_data -of_objects $ila_instance]
            
            set current_hw_ila_data [upload_hw_ila_data $ila_instance]
            # Write the data to a CSV file with a header.
            # Use -force to overwrite any existing file with the same name.
            if {[llength $ila_data_obj] > 0} {
                write_hw_ila_data -force -csv_file $file_name [current_hw_ila_data]
            } else {
                puts "Warning: No data object found for $ila_name. Skipping CSV export for this ILA."
            }
        }

        puts "CSV export complete."

        # after 10000
    }
}

# trace voq port 5
if {$trace_port_5} {
    for {set a 36} {$a < 41} {incr a} {
        # Program and Refresh
        current_hw_device [lindex [get_hw_devices] 0]
        refresh_hw_device -update_hw_probes false [lindex [get_hw_devices] 0]
        set_property PROGRAM.FILE {fpga/hb_switch.bit} [lindex [get_hw_devices] 0]
        set_property PROBES.FILE {fpga/hb_switch.ltx} [lindex [get_hw_devices] 0]
        program_hw_devices [lindex [get_hw_devices] 0]

        refresh_hw_device [lindex [get_hw_devices] 0]

        # 1. Get all ILA instances in the design
        set ilas [get_hw_ilas]

        if {[llength $ilas] == 0} {
            puts "Error: No ILA instances found in the design."
            return
        }

        puts "Found [llength $ilas] ILA(s): $ilas"
        puts "Setting 'start_traffic' as the trigger for all ILAs."

        # 2. Configure the trigger condition for each ILA
        foreach ila_instance $ilas {
            set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas $ila_instance]
            # Find the probe for 'start_traffic'. Use a wildcard to be robust.
            set probe [get_hw_probes *start_traffic* -of_objects $ila_instance]
            puts "$probe"
            set_property COMPARE_VALUE.0 eq1'b1 $probe
        }

        # 3. Arm all ILAs at the same time
        puts "Arming all ILAs..."
        run_hw_ila $ilas

        set vio [lindex [get_hw_vios] 0]
        set_property OUTPUT_VALUE 1 [get_hw_probes user_rst_n -of_objects $vio]
        set_property OUTPUT_VALUE [format "%08X" $a] [get_hw_probes index -of_objects $vio]
        commit_hw_vio $vio

        # 4. Wait for any of the ILAs to be triggered
        puts "Waiting for trigger event (start_traffic = 1)..."
        wait_on_hw_ila $ilas

        puts "Trigger condition met! All ILAs have captured data."

        # --- CSV Format Configuration ---
        # Set the desired radix for the output data.
        # Valid options include: HEX, BIN, OCT, DEC, UNSIGNED, SIGNED, ASCII
        set csv_radix HEX

        # --- Data Export Logic ---
        foreach ila_instance $ilas {
            # Get the instance name to create a unique filename
            set ila_name [get_property NAME $ila_instance]
            set file_name [file join $capture_dir "$map($a).csv"]
            
            puts "Writing data for $ila_name to $file_name"
            
            # Get the data object for the current ILA
            set ila_data_obj [get_hw_ila_data -of_objects $ila_instance]
            
            set current_hw_ila_data [upload_hw_ila_data $ila_instance]
            # Write the data to a CSV file with a header.
            # Use -force to overwrite any existing file with the same name.
            if {[llength $ila_data_obj] > 0} {
                write_hw_ila_data -force -csv_file $file_name [current_hw_ila_data]
            } else {
                puts "Warning: No data object found for $ila_name. Skipping CSV export for this ILA."
            }
        }

        puts "CSV export complete."

        # after 10000
    }
}

# trace voq port 6
if {$trace_port_6} {
    for {set a 41} {$a < 46} {incr a} {
        # Program and Refresh
        current_hw_device [lindex [get_hw_devices] 0]
        refresh_hw_device -update_hw_probes false [lindex [get_hw_devices] 0]
        set_property PROGRAM.FILE {fpga/hb_switch.bit} [lindex [get_hw_devices] 0]
        set_property PROBES.FILE {fpga/hb_switch.ltx} [lindex [get_hw_devices] 0]
        program_hw_devices [lindex [get_hw_devices] 0]

        refresh_hw_device [lindex [get_hw_devices] 0]

        # 1. Get all ILA instances in the design
        set ilas [get_hw_ilas]

        if {[llength $ilas] == 0} {
            puts "Error: No ILA instances found in the design."
            return
        }

        puts "Found [llength $ilas] ILA(s): $ilas"
        puts "Setting 'start_traffic' as the trigger for all ILAs."

        # 2. Configure the trigger condition for each ILA
        foreach ila_instance $ilas {
            set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas $ila_instance]
            # Find the probe for 'start_traffic'. Use a wildcard to be robust.
            set probe [get_hw_probes *start_traffic* -of_objects $ila_instance]
            puts "$probe"
            set_property COMPARE_VALUE.0 eq1'b1 $probe
        }

        # 3. Arm all ILAs at the same time
        puts "Arming all ILAs..."
        run_hw_ila $ilas

        set vio [lindex [get_hw_vios] 0]
        set_property OUTPUT_VALUE 1 [get_hw_probes user_rst_n -of_objects $vio]
        set_property OUTPUT_VALUE [format "%08X" $a] [get_hw_probes index -of_objects $vio]
        commit_hw_vio $vio

        # 4. Wait for any of the ILAs to be triggered
        puts "Waiting for trigger event (start_traffic = 1)..."
        wait_on_hw_ila $ilas

        puts "Trigger condition met! All ILAs have captured data."

        # --- CSV Format Configuration ---
        # Set the desired radix for the output data.
        # Valid options include: HEX, BIN, OCT, DEC, UNSIGNED, SIGNED, ASCII
        set csv_radix HEX

        # --- Data Export Logic ---
        foreach ila_instance $ilas {
            # Get the instance name to create a unique filename
            set ila_name [get_property NAME $ila_instance]
            set file_name [file join $capture_dir "$map($a).csv"]
            
            puts "Writing data for $ila_name to $file_name"
            
            # Get the data object for the current ILA
            set ila_data_obj [get_hw_ila_data -of_objects $ila_instance]
            
            set current_hw_ila_data [upload_hw_ila_data $ila_instance]
            # Write the data to a CSV file with a header.
            # Use -force to overwrite any existing file with the same name.
            if {[llength $ila_data_obj] > 0} {
                write_hw_ila_data -force -csv_file $file_name [current_hw_ila_data]
            } else {
                puts "Warning: No data object found for $ila_name. Skipping CSV export for this ILA."
            }
        }

        puts "CSV export complete."

        # after 10000
    }
}

# trace voq port 7
if {$trace_port_7} {
    for {set a 46} {$a < 51} {incr a} {
        # Program and Refresh
        current_hw_device [lindex [get_hw_devices] 0]
        refresh_hw_device -update_hw_probes false [lindex [get_hw_devices] 0]
        set_property PROGRAM.FILE {fpga/hb_switch.bit} [lindex [get_hw_devices] 0]
        set_property PROBES.FILE {fpga/hb_switch.ltx} [lindex [get_hw_devices] 0]
        program_hw_devices [lindex [get_hw_devices] 0]

        refresh_hw_device [lindex [get_hw_devices] 0]

        # 1. Get all ILA instances in the design
        set ilas [get_hw_ilas]

        if {[llength $ilas] == 0} {
            puts "Error: No ILA instances found in the design."
            return
        }

        puts "Found [llength $ilas] ILA(s): $ilas"
        puts "Setting 'start_traffic' as the trigger for all ILAs."

        # 2. Configure the trigger condition for each ILA
        foreach ila_instance $ilas {
            set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas $ila_instance]
            # Find the probe for 'start_traffic'. Use a wildcard to be robust.
            set probe [get_hw_probes *start_traffic* -of_objects $ila_instance]
            puts "$probe"
            set_property COMPARE_VALUE.0 eq1'b1 $probe
        }

        # 3. Arm all ILAs at the same time
        puts "Arming all ILAs..."
        run_hw_ila $ilas

        set vio [lindex [get_hw_vios] 0]
        set_property OUTPUT_VALUE 1 [get_hw_probes user_rst_n -of_objects $vio]
        set_property OUTPUT_VALUE [format "%08X" $a] [get_hw_probes index -of_objects $vio]
        commit_hw_vio $vio

        # 4. Wait for any of the ILAs to be triggered
        puts "Waiting for trigger event (start_traffic = 1)..."
        wait_on_hw_ila $ilas

        puts "Trigger condition met! All ILAs have captured data."

        # --- CSV Format Configuration ---
        # Set the desired radix for the output data.
        # Valid options include: HEX, BIN, OCT, DEC, UNSIGNED, SIGNED, ASCII
        set csv_radix HEX

        # --- Data Export Logic ---
        foreach ila_instance $ilas {
            # Get the instance name to create a unique filename
            set ila_name [get_property NAME $ila_instance]
            set file_name [file join $capture_dir "$map($a).csv"]
            
            puts "Writing data for $ila_name to $file_name"
            
            # Get the data object for the current ILA
            set ila_data_obj [get_hw_ila_data -of_objects $ila_instance]
            
            set current_hw_ila_data [upload_hw_ila_data $ila_instance]
            # Write the data to a CSV file with a header.
            # Use -force to overwrite any existing file with the same name.
            if {[llength $ila_data_obj] > 0} {
                write_hw_ila_data -force -csv_file $file_name [current_hw_ila_data]
            } else {
                puts "Warning: No data object found for $ila_name. Skipping CSV export for this ILA."
            }
        }

        puts "CSV export complete."

        # after 10000
    }
}

# trace buffer
if {$trace_buffer} {
    for {set a 51} {$a < 52} {incr a} {
        # Program and Refresh
        current_hw_device [lindex [get_hw_devices] 0]
        refresh_hw_device -update_hw_probes false [lindex [get_hw_devices] 0]
        set_property PROGRAM.FILE {fpga/hb_switch.bit} [lindex [get_hw_devices] 0]
        set_property PROBES.FILE {fpga/hb_switch.ltx} [lindex [get_hw_devices] 0]
        program_hw_devices [lindex [get_hw_devices] 0]

        refresh_hw_device [lindex [get_hw_devices] 0]

        # 1. Get all ILA instances in the design
        set ilas [get_hw_ilas]

        if {[llength $ilas] == 0} {
            puts "Error: No ILA instances found in the design."
            return
        }

        puts "Found [llength $ilas] ILA(s): $ilas"
        puts "Setting 'start_traffic' as the trigger for all ILAs."

        # 2. Configure the trigger condition for each ILA
        foreach ila_instance $ilas {
            set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas $ila_instance]
            # Find the probe for 'start_traffic'. Use a wildcard to be robust.
            set probe [get_hw_probes *start_traffic* -of_objects $ila_instance]
            puts "$probe"
            set_property COMPARE_VALUE.0 eq1'b1 $probe
        }

        # 3. Arm all ILAs at the same time
        puts "Arming all ILAs..."
        run_hw_ila $ilas

        set vio [lindex [get_hw_vios] 0]
        set_property OUTPUT_VALUE 1 [get_hw_probes user_rst_n -of_objects $vio]
        set_property OUTPUT_VALUE [format "%08X" $a] [get_hw_probes index -of_objects $vio]
        commit_hw_vio $vio

        # 4. Wait for any of the ILAs to be triggered
        puts "Waiting for trigger event (start_traffic = 1)..."
        wait_on_hw_ila $ilas

        puts "Trigger condition met! All ILAs have captured data."

        # --- CSV Format Configuration ---
        # Set the desired radix for the output data.
        # Valid options include: HEX, BIN, OCT, DEC, UNSIGNED, SIGNED, ASCII
        set csv_radix HEX

        # --- Data Export Logic ---
        foreach ila_instance $ilas {
            # Get the instance name to create a unique filename
            set ila_name [get_property NAME $ila_instance]
            set file_name [file join $capture_dir "$map($a).csv"]
            
            puts "Writing data for $ila_name to $file_name"
            
            # Get the data object for the current ILA
            set ila_data_obj [get_hw_ila_data -of_objects $ila_instance]
            
            set current_hw_ila_data [upload_hw_ila_data $ila_instance]
            # Write the data to a CSV file with a header.
            # Use -force to overwrite any existing file with the same name.
            if {[llength $ila_data_obj] > 0} {
                write_hw_ila_data -force -csv_file $file_name [current_hw_ila_data]
            } else {
                puts "Warning: No data object found for $ila_name. Skipping CSV export for this ILA."
            }
        }

        puts "CSV export complete."

        # after 10000
    }
}

# debug
if {$trace_debug} {
    for {set a 52} {$a < 53} {incr a} {
        # Program and Refresh
        current_hw_device [lindex [get_hw_devices] 0]
        refresh_hw_device -update_hw_probes false [lindex [get_hw_devices] 0]
        set_property PROGRAM.FILE {fpga/hb_switch.bit} [lindex [get_hw_devices] 0]
        set_property PROBES.FILE {fpga/hb_switch.ltx} [lindex [get_hw_devices] 0]
        program_hw_devices [lindex [get_hw_devices] 0]

        refresh_hw_device [lindex [get_hw_devices] 0]

        # 1. Get all ILA instances in the design
        set ilas [get_hw_ilas]

        if {[llength $ilas] == 0} {
            puts "Error: No ILA instances found in the design."
            return
        }

        puts "Found [llength $ilas] ILA(s): $ilas"
        puts "Setting 'start_traffic' as the trigger for all ILAs."

        # 2. Configure the trigger condition for each ILA
        foreach ila_instance $ilas {
            set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas $ila_instance]
            # Find the probe for 'start_traffic'. Use a wildcard to be robust.
            set probe [get_hw_probes *start_traffic* -of_objects $ila_instance]
            puts "$probe"
            set_property COMPARE_VALUE.0 eq1'b1 $probe
        }

        # 3. Arm all ILAs at the same time
        puts "Arming all ILAs..."
        run_hw_ila $ilas

        set vio [lindex [get_hw_vios] 0]
        set_property OUTPUT_VALUE 1 [get_hw_probes user_rst_n -of_objects $vio]
        set_property OUTPUT_VALUE [format "%08X" $a] [get_hw_probes index -of_objects $vio]
        commit_hw_vio $vio

        # 4. Wait for any of the ILAs to be triggered
        puts "Waiting for trigger event (start_traffic = 1)..."
        wait_on_hw_ila $ilas

        puts "Trigger condition met! All ILAs have captured data."

        # --- CSV Format Configuration ---
        # Set the desired radix for the output data.
        # Valid options include: HEX, BIN, OCT, DEC, UNSIGNED, SIGNED, ASCII
        set csv_radix HEX

        # --- Data Export Logic ---
        foreach ila_instance $ilas {
            # Get the instance name to create a unique filename
            set ila_name [get_property NAME $ila_instance]
            set file_name [file join $capture_dir "$map($a).csv"]
            
            puts "Writing data for $ila_name to $file_name"
            
            # Get the data object for the current ILA
            set ila_data_obj [get_hw_ila_data -of_objects $ila_instance]
            
            set current_hw_ila_data [upload_hw_ila_data $ila_instance]
            # Write the data to a CSV file with a header.
            # Use -force to overwrite any existing file with the same name.
            if {[llength $ila_data_obj] > 0} {
                write_hw_ila_data -force -csv_file $file_name [current_hw_ila_data]
            } else {
                puts "Warning: No data object found for $ila_name. Skipping CSV export for this ILA."
            }
        }

        puts "CSV export complete."

        # after 10000
    }
}
