# Tcl script to trigger all ILAs based on the 'start_traffic' signal

# Open hardware manager
open_hw_manager
connect_hw_server
open_hw_target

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
    # Find the probe for 'start_traffic'. Use a wildcard to be robust.
    set trigger_probe [get_hw_probes *start_traffic* -of_objects $ila_instance]

    if {[llength $trigger_probe] == 0} {
        puts "Warning: Could not find probe '*start_traffic*' for ILA $ila_instance. Skipping this ILA."
        continue
    }
    
    # Set the trigger condition to fire when start_traffic is '1' (rising edge or high level)
    # This assumes start_traffic is a single bit signal.
    set_property TRIGGER_COMPARE_VALUE eq1'b1 $trigger_probe
    set_property CONTROL.TRIGGER_CONDITION AND $trigger_probe
}

# 3. Arm all ILAs at the same time
puts "Arming all ILAs..."
run_hw_ila $ilas

# 4. Wait for any of the ILAs to be triggered
puts "Waiting for trigger event (start_traffic = 1)..."
wait_for_hw_ila $ilas

puts "Trigger condition met! All ILAs have captured data."

# --- CSV Format Configuration ---
# Set the desired radix for the output data.
# Valid options include: HEX, BIN, OCT, DEC, UNSIGNED, SIGNED, ASCII
set csv_radix HEX

# --- Data Export Logic ---
foreach ila_instance $ilas {
    # Get the instance name to create a unique filename
    set ila_name [get_property NAME $ila_instance]
    set file_name "${ila_name}_capture.csv"
    
    puts "Writing data for $ila_name to $file_name"
    
    # Get the data object for the current ILA
    set ila_data_obj [get_hw_ila_data -of_objects $ila_instance]
    
    # Write the data to a CSV file with a header.
    # Use -force to overwrite any existing file with the same name.
    if {[llength $ila_data_obj] > 0} {
        write_hw_ila_data -force -csv_options {header 1} -radix $csv_radix $file_name $ila_data_obj
    } else {
        puts "Warning: No data object found for $ila_name. Skipping CSV export for this ILA."
    }
}

puts "CSV export complete."