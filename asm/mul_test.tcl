# mul_test.tcl — GTKWave startup script for asm/mul_test.vcd
#
#   gtkwave asm/mul_test.vcd -S asm/mul_test.tcl      (or: make wave)
#
# Adds the signals that trace `li` and the multiplies, sets their formats,
# and zooms to fit. Edit the lists below to change what gets loaded.

set top tb_core_asm.dut

# helper: add signals, then apply a data format to just those signals
proc add_group {fmt sigs} {
    gtkwave::/Edit/UnHighlight_All
    set n [gtkwave::addSignalsFromList $sigs]
    gtkwave::highlightSignalsFromList $sigs
    if {$fmt ne ""} { gtkwave::/Edit/Data_Format/$fmt }
    gtkwave::/Edit/UnHighlight_All
    puts "mul_test.tcl: added $n of [llength $sigs] ($fmt)"
}

# --- control: clock, reset, fetch ---
add_group Hex [list \
    tb_core_asm.clk \
    tb_core_asm.reset \
    $top.pc \
    $top.instr ]

# --- li datapath: immediate -> ALU -> writeback (signed decimal) ---
add_group Signed_Decimal [list \
    $top.imm \
    $top.alu_a \
    $top.alu_b \
    $top.alu_result \
    $top.wb_data ]

add_group Decimal [list \
    $top.rd \
    $top.reg_we ]

# --- multiplier handshake ---
add_group Hex [list \
    $top.stall \
    $top.md_start \
    $top.md_busy \
    $top.md_done \
    $top.md.a \
    $top.md.b \
    $top.md_result ]

# --- architectural registers: a0..a7 (x10..x17), t3, t4 (x28, x29) ---
set regs {}
# Icarus dumps array words as escaped identifiers, hence the leading backslash
foreach i {10 11 12 13 14 15 16 17 28 29} { lappend regs "$top.rf.\\regs\[$i\]" }
add_group Signed_Decimal $regs

# --- stores to data memory ---
add_group Hex [list \
    $top.dmem_we \
    $top.dmem_addr \
    $top.dmem_wdata ]

gtkwave::/Time/Zoom/Zoom_Full
