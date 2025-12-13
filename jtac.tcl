open_hw
connect_hw_server
open_hw_target
current_hw_device [lindex [get_hw_devices] 0]
refresh_hw_device [current_hw_device]

# Now run the SLR BRAM queries
proc count_bram_in_slr {slr_name} {
    set ramb36 [get_sites -filter "NAME =~ RAMB36* && SLR == $slr_name"]
    set ramb18 [get_sites -filter "NAME =~ RAMB18* && SLR == $slr_name"]

    puts "SLR$slr_name:"
    puts "  RAMB36 count = [llength $ramb36]"
    puts "  RAMB18 count = [llength $ramb18]"
    puts "  Total BRAM36-equivalent = [expr {[llength $ramb36] + ([llength $ramb18] / 2)}]"
    puts ""
}

count_bram_in_slr 0
count_bram_in_slr 1
count_bram_in_slr 2
count_bram_in_slr 3
