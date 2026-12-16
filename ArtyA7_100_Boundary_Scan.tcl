# Arty A7-100T boundary-scan helpers, version 1.0 (Vivado Tcl 8.6).
# Generated from the supplied xc7a100t_csg324.bsd and
# Arty-A7-100-Master.xdc (board Rev. D / Rev. E).
#
# Usage:
#   source {C:/path/to/arty_a7_100t_vivado_1.0.tcl}
#   bs_targets
#   bs_connect                 ;# only if exactly one target is present
#   bs_read SW0
#   bs_read_inputs             ;# all 4 switches and 4 buttons, one capture
#   bs_set LD4 1               ;# first discrete green LED (XDC led[0])
#   bs_rgb 0 1 0 0             ;# first RGB LED: red on, green/blue off
#   bs_exit                    ;# return pin control to the loaded design
#   bs_disconnect
#
# Pins: SW0..SW3, BTN0..BTN3 (read-only), CLK100MHZ (read-only),
# LD4..LD7 (discrete LEDs; aliases LED0..LED3), RGB0_R/G/B..RGB3_R/G/B.
# All LED/RGB channels are active HIGH. RGB channels may be very bright
# with a static high drive; use short tests rather than a sustained display.
# No onboard seven-segment/BCD display. bs_bcd* return a clear error.
#
# SAMPLE observes pins while the programmed design runs. EXTEST drives
# the boundary register instead of the design and releases other outputs
# according to the BSDL disable values. It does not test internal Verilog.
# Supports one XC7A100T in the selected JTAG chain; not the A7-35T.
# FPGA IDCODE verifies the device, not the board's identity or revision.
# Disconnect before switching scripts or programming. Do not source Basys 3
# and Arty scripts while either has an active/pending connection.
# Source in a fresh Vivado Tcl process for first testing.
#
# bs_with_connection { ... } guarantees a cleanup attempt on normal Tcl
# completion/errors. An MCP host must call bs_shutdown during graceful
# shutdown; forced process termination/cable loss cannot ensure release.

if {([info exists bs_connected] && $bs_connected) || ([info exists bs_target] && $bs_target ne "")} {
    error "Boundary scan is active or cleanup pending; run bs_disconnect before sourcing"
}

set BS_BOARD arty_a7_100t
set BS_LEN 989
set BS_IRLEN 6
set BS_SAMPLE 0x01
set BS_EXTEST 0x26
set BS_IDCODE 0x09
set BS_IDCODE_VALUE 0x03631093
set BS_HAS_DISPLAY 0
set BS_PINS [dict create \
    SW0 {907 908 909} \
    SW1 {904 905 906} \
    SW2 {901 902 903} \
    SW3 {898 899 900} \
    BTN0 {943 944 945} \
    BTN1 {916 917 918} \
    BTN2 {913 914 915} \
    BTN3 {910 911 912} \
    LD4 {204 205 206} \
    LD5 {201 202 203} \
    LD6 {538 539 540} \
    LD7 {535 536 537} \
    RGB0_R {237 238 239} \
    RGB0_G {234 235 236} \
    RGB0_B {240 241 242} \
    RGB1_R {228 229 230} \
    RGB1_G {225 226 227} \
    RGB1_B {231 232 233} \
    RGB2_R {219 220 221} \
    RGB2_G {216 217 218} \
    RGB2_B {222 223 224} \
    RGB3_R {210 211 212} \
    RGB3_G {207 208 209} \
    RGB3_B {213 214 215} \
    CLK100MHZ {279 280 281} \
    LED0 {204 205 206} \
    LED1 {201 202 203} \
    LED2 {538 539 540} \
    LED3 {535 536 537} \
    JA1 {829 830 831} \
    JA2 {808 809 810} \
    JA3 {805 806 807} \
    JA4 {796 797 798} \
    JA7 {793 794 795} \
    JA8 {772 773 774} \
    JA9 {769 770 771} \
    JA10 {682 683 684} \
    JB1 {766 767 768} \
    JB2 {763 764 765} \
    JB3 {760 761 762} \
    JB4 {757 758 759} \
    JB7 {694 695 696} \
    JB8 {691 692 693} \
    JB9 {688 689 690} \
    JB10 {685 686 687} \
    JC1 {562 563 564} \
    JC2 {559 560 561} \
    JC3 {556 557 558} \
    JC4 {553 554 555} \
    JC7 {550 551 552} \
    JC8 {547 548 549} \
    JC9 {544 545 546} \
    JC10 {541 542 543} \
    JD1 {282 283 284} \
    JD2 {276 277 278} \
    JD3 {273 274 275} \
    JD4 {270 271 272} \
    JD7 {267 268 269} \
    JD8 {264 265 266} \
    JD9 {261 262 263} \
    JD10 {258 259 260}
]
set BS_PACKAGE_PINS [dict create SW0 A8 SW1 C11 SW2 C10 SW3 A10 BTN0 D9 BTN1 C9 BTN2 B9 BTN3 B8 LD4 H5 LD5 J5 LD6 T9 LD7 T10 RGB0_R G6 RGB0_G F6 RGB0_B E1 RGB1_R G3 RGB1_G J4 RGB1_B G4 RGB2_R J3 RGB2_G J2 RGB2_B H4 RGB3_R K1 RGB3_G H6 RGB3_B K2 CLK100MHZ E3 LED0 H5 LED1 J5 LED2 T9 LED3 T10 \
    JA1 G13 JA2 B11 JA3 A11 JA4 D12 JA7 D13 JA8 B18 JA9 A18 JA10 K16 \
    JB1 E15 JB2 E16 JB3 D15 JB4 C15 JB7 J17 JB8 J18 JB9 K15 JB10 J15 \
    JC1 U12 JC2 V12 JC3 V10 JC4 V11 JC7 U14 JC8 V14 JC9 T13 JC10 U13 \
    JD1 D4 JD2 D3 JD3 F4 JD4 F3 JD7 E2 JD8 D2 JD9 H2 JD10 G2]
set BS_PMOD_OUTPUTS [list JA1 JA2 JA3 JA4 JA7 JA8 JA9 JA10 JB1 JB2 JB3 JB4 JB7 JB8 JB9 JB10 JC1 JC2 JC3 JC4 JC7 JC8 JC9 JC10 JD1 JD2 JD3 JD4 JD7 JD8 JD9 JD10]
set BS_OUTPUTS [list LD4 LD5 LD6 LD7 RGB0_R RGB0_G RGB0_B RGB1_R RGB1_G RGB1_B RGB2_R RGB2_G RGB2_B RGB3_R RGB3_G RGB3_B LED0 LED1 LED2 LED3 {*}$BS_PMOD_OUTPUTS]
set BS_INPUTS [list SW0 SW1 SW2 SW3 BTN0 BTN1 BTN2 BTN3]
set bs_vec {}
set bs_mode sample
set bs_reverse 0
set bs_connected 0
set bs_target ""

proc bs_init_vec {} {
    global bs_vec BS_LEN
    set bs_vec {}
    for {set i 0} {$i < $BS_LEN} {incr i} { lappend bs_vec 1 }
}

proc bs_bits2hex {bits} {
    global bs_reverse
    if {$bs_reverse} { set bits [lreverse $bits] }
    set n [llength $bits]
    set ndig [expr {($n + 3) / 4}]   ;# digits needed, rounded up
    set hex ""
    # Build the string from the most significant digit down to digit 0.
    for {set d [expr {$ndig - 1}]} {$d >= 0} {incr d -1} {
        set v 0
        for {set b 0} {$b < 4} {incr b} {
            set i [expr {4 * $d + $b}]
            if {$i < $n && [lindex $bits $i]} { set v [expr {$v | (1 << $b)}] }
        }
        append hex [format %X $v]
    }
    return $hex
}

proc bs_hex2bits {hex n} {
    global bs_reverse
    set hex [string trim $hex]
    regsub {^0[xX]} $hex {} hex
    if {![regexp {^[0-9a-fA-F]+$} $hex]} {error "Malformed TDO hexadecimal value"}
    set ndig [expr {($n + 3) / 4}]
    if {[string length $hex] > $ndig} {error "TDO value is longer than the expected register"}
    # Left-pad with zeros so the string has exactly ndig digits.
    while {[string length $hex] < $ndig} { set hex "0$hex" }
    set bits {}
    for {set i 0} {$i < $n} {incr i} {
        # Bit i lives in digit i/4 counted from the RIGHT end of the string.
        set c [string index $hex end-[expr {$i / 4}]]
        scan $c %x v
        lappend bits [expr {($v >> ($i % 4)) & 1}]
    }
    if {$bs_reverse} { set bits [lreverse $bits] }
    return $bits
}

proc bs_ir {code} {
    bs_check_connected
    global BS_IRLEN
    set bits {}
    for {set b 0} {$b < $BS_IRLEN} {incr b} { lappend bits [expr {($code >> $b) & 1}] }
    scan_ir_hw_jtag $BS_IRLEN -tdi [bs_bits2hex $bits]
}

proc bs_shift {} {
    global bs_vec BS_LEN
    bs_check_connected
    set tdo [scan_dr_hw_jtag $BS_LEN -tdi [bs_bits2hex $bs_vec]]
    return [bs_hex2bits $tdo $BS_LEN]
}

proc bs_cells {name} {
    global BS_PINS
    if {![dict exists $BS_PINS $name]} {
        error "unknown pin '$name' - add it to BS_PINS in arty_a7_100t_vivado_1.0.tcl"
    }
    return [dict get $BS_PINS $name]
}

proc bs_check_connected {} {
    global bs_connected
    if {!$bs_connected} { error "not connected - run bs_connect first" }
    global bs_target
    if {[current_hw_target] ne $bs_target} {
        error "Current JTAG target changed; select the connected target or disconnect"
    }
}

proc bs_enter_extest {} {
    global bs_mode BS_SAMPLE BS_EXTEST
    if {$bs_mode ne "extest"} {
        bs_ir $BS_SAMPLE   ;# step 1: select SAMPLE/PRELOAD
        bs_shift           ;#         preload our vector
        bs_ir $BS_EXTEST   ;# step 2: switch to EXTEST
        set bs_mode extest
    }
}

proc bs_connect {{target ""}} {
    global bs_connected bs_reverse bs_mode bs_target BS_IDCODE_VALUE
    if {$bs_connected || $bs_target ne ""} { error "Connection or cleanup pending; run bs_disconnect first" }
    bs_init_vec
    set bs_mode sample
    set bs_reverse 0
    set bs_target ""
    try {
        catch {open_hw_manager}
        if {[llength [get_hw_servers -quiet]] == 0} { connect_hw_server }
        set targets [get_hw_targets -quiet]
        if {$target eq ""} {
            if {[llength $targets] != 1} {
                error "Expected one JTAG target; select an explicit target from get_hw_targets"
            }
            set target [lindex $targets 0]
        } elseif {[lsearch -exact $targets $target] < 0} {
            error "Unknown JTAG target: $target"
        }
        # Never close an unrelated target automatically.
        set bs_target $target
        current_hw_target $target
        open_hw_target -jtag_mode true $target
        run_state_hw_jtag RESET
        run_state_hw_jtag IDLE
        set tdo [scan_dr_hw_jtag 32 -tdi 00000000]
        set found 0
        foreach rev {0 1} {
            set bs_reverse $rev
            set v 0
            set b 0
            foreach bit [bs_hex2bits $tdo 32] {
                if {$bit} { set v [expr {$v | (1 << $b)}] }
                incr b
            }
            if {($v & 0x0FFFFFFF) == ($BS_IDCODE_VALUE & 0x0FFFFFFF)} {
                set found 1
                break
            }
        }
        if {!$found} { error "Unexpected IDCODE (TDO = $tdo); expected Arty A7-100T XC7A100T" }
        set bs_connected 1
        puts [format "connected: IDCODE 0x%08X" $v]
    } on error {message options} {
        set cleanup [bs_cleanup]
        if {$cleanup ne ""} { append message "; cleanup: $cleanup" }
        return -options $options $message
    }
}

proc bs_disconnect {} {
    set problem [bs_cleanup]
    if {$problem ne ""} { error "Boundary-scan cleanup incomplete: $problem" }
}

proc bs_pins {} {
    global BS_PINS
    return [dict keys $BS_PINS]
}

proc bs_read {name} {
    global bs_mode BS_SAMPLE
    set in [lindex [bs_cells $name] 2]
    bs_check_connected
    if {$bs_mode ne "extest"} { bs_ir $BS_SAMPLE }
    return [lindex [bs_shift] $in]
}

proc bs_set {name val} {
    bs_drive [list $name $val]
}

proc bs_release {name} {
    global bs_vec bs_mode
    bs_check_connected
    bs_check_output $name
    lset bs_vec [lindex [bs_cells $name] 0] 1
    if {$bs_mode eq "extest"} { bs_shift }
}

proc bs_watch {name {count 20} {ms 250}} {
    if {![string is integer -strict $count] || $count < 1 || $count > 10000} { error "count must be 1..10000" }
    if {![string is integer -strict $ms] || $ms < 0 || $ms > 60000} { error "ms must be 0..60000" }
    for {set i 0} {$i < $count} {incr i} {
        puts "$name = [bs_read $name]"
        after $ms
    }
}

proc bs_drive {pairs} {
    global bs_vec
    bs_check_connected
    if {[llength $pairs] == 0 || [llength $pairs] % 2} {
        error "Expected a nonempty list of PIN value pairs"
    }
    # Validate the complete request before changing state or sending any scans.
    foreach {name val} $pairs {
        bs_check_output $name
        bs_check_bit $val
    }
    set next $bs_vec
    foreach {name val} $pairs {
        lassign [bs_cells $name] ctl out in
        lset next $ctl 0
        lset next $out $val
    }
    set bs_vec $next
    bs_enter_extest
    bs_shift
    return
}

proc bs_exit {} {
    global bs_mode BS_IDCODE
    bs_check_connected
    bs_init_vec                            ;# all pins back to Hi-Z...
    if {$bs_mode eq "extest"} { bs_shift } ;# ...and send that to the chip
    bs_ir $BS_IDCODE                       ;# leave EXTEST
    set bs_mode sample
    return
}

proc bs_check_bit {value} {
    if {$value ni {0 1}} { error "Pin values must be exactly 0 or 1" }
}

proc bs_check_output {name} {
    global BS_OUTPUTS
    bs_cells $name
    if {$name ni $BS_OUTPUTS} {error "Pin $name is read-only; only onboard LED/RGB outputs and mapped PMOD pins may be driven"}
}

proc bs_cleanup {} {
    global bs_connected bs_target bs_mode bs_reverse
    set problems {}
    set target $bs_target
    if {$target ne ""} {
        if {[catch {current_hw_target} selected]} {
            lappend problems "Cannot determine current target: $selected"
        } elseif {$selected eq $target} {
            if {[catch {run_state_hw_jtag RESET} why]} { lappend problems "TAP reset failed: $why" }
        } else {
            lappend problems "Target changed; TAP reset skipped to avoid touching another board"
        }
        if {[catch {close_hw_target $target} why]} { lappend problems "Target close failed: $why" }
    }
    set bs_connected 0
    set bs_mode sample
    set bs_reverse 0
    bs_init_vec
    # Retain target identity on failure so cleanup can be retried.
    if {[llength $problems] == 0} { set bs_target "" }
    return [join $problems "; "]
}

proc bs_with_connection {script {target ""}} {
    bs_connect $target
    try {
        uplevel 1 $script
    } finally {
        bs_disconnect
    }
}

bs_init_vec

proc bs_targets {} {
    catch {open_hw_manager}
    if {[llength [get_hw_servers -quiet]] == 0} {connect_hw_server}
    return [get_hw_targets -quiet]
}
proc bs_pin_info {name} {
    global BS_PACKAGE_PINS BS_OUTPUTS
    return [dict create name $name package_pin [dict get $BS_PACKAGE_PINS $name] cells [bs_cells $name] direction [expr {$name in $BS_OUTPUTS ? "output" : "input"}]]
}
proc bs_read_inputs {{pins ""}} {
    global BS_INPUTS bs_mode BS_SAMPLE
    bs_check_connected
    if {$pins eq ""} {set pins $BS_INPUTS}
    foreach name $pins {
        if {$name ni $BS_INPUTS} {error "Expected a switch/button pin, got $name"}
    }
    if {$bs_mode ne "extest"} {bs_ir $BS_SAMPLE}
    set captured [bs_shift]
    set values [dict create]
    foreach name $pins {dict set values $name [lindex $captured [lindex [bs_cells $name] 2]]}
    return $values
}
proc bs_rgb {index red green blue} {
    if {![string is integer -strict $index] || $index < 0 || $index > 3} {error "RGB index must be 0..3"}
    foreach value [list $red $green $blue] {bs_check_bit $value}
    bs_drive [list RGB${index}_R $red RGB${index}_G $green RGB${index}_B $blue]
    return
}
proc bs_status {} {
    global BS_BOARD BS_LEN bs_connected bs_mode bs_target
    return [dict create board $BS_BOARD connected $bs_connected mode $bs_mode target $bs_target boundary_length $BS_LEN has_display 0]
}
proc bs_shutdown {} {bs_disconnect}
proc bs_bcd {args} {error "The Arty A7-100T does not have an onboard seven-segment display"}
proc bs_bcd_show {args} {error "The Arty A7-100T does not have an onboard seven-segment display"}
proc bs_bcd_off {args} {error "The Arty A7-100T does not have an onboard seven-segment display"}

foreach name {bs_ir bs_shift} {
    if {[llength [info commands ${name}_impl]]} {rename ${name}_impl {}}
    rename $name ${name}_impl
    proc $name {args} [format {
        try {
            %s {*}$args
        } on error {message options} {
            set cleanup [bs_cleanup]
            if {$cleanup ne ""} {append message "; cleanup: $cleanup"}
            return -options $options $message
        }
    } ${name}_impl]
}
if {[llength [info commands program_hw_devices]] && ![llength [info commands bs_original_program_hw_devices]]} {
    rename program_hw_devices bs_original_program_hw_devices
    proc program_hw_devices {args} {
        global bs_target
        if {$bs_target ne ""} {error "Run bs_disconnect successfully before programming"}
        uplevel 1 [list bs_original_program_hw_devices {*}$args]
    }
}
puts "Arty A7-100T boundary-scan helpers 1.0 loaded; run bs_targets then bs_connect"

set BS_FLASH_LEDS {LD4 LD5 LD6 LD7}
set BS_FLASH_RGB_COUNT 4
# One Tcl call performs the complete sequence, avoiding MCP round trips.
# flash_ms is an additional minimum dwell after each JTAG update; it is
# not a precise pulse width. Zero performs no Tcl delay. LEDs end off;
# EXTEST remains active until bs_exit returns control to the loaded design.
proc bs_flash_validate {flash_ms} {
    if {![string is integer -strict $flash_ms] || $flash_ms < 0 || $flash_ms > 1000} {
        error "flash_ms must be an integer 0..1000"
    }
}

# Private common worker: every frame contains the complete affected LED
# group, so the previous LED/color turns off in the SAME scan as the next
# turns on. Unrelated outputs in bs_vec are not modified.
proc bs_flash_frames {frames off flash_ms} {
    bs_flash_validate $flash_ms
    bs_check_connected
    set started [clock milliseconds]
    try {
        foreach frame $frames {
            bs_drive $frame
            if {$flash_ms > 0} {after $flash_ms}
        }
        bs_drive $off
    } on error {message options} {
        # Existing low-level scan wrappers also clean up on cable errors.
        # If an earlier error left us connected, release the target here.
        if {[info exists ::bs_connected] && $::bs_connected} {
            if {[catch {bs_cleanup} cleanup]} {
                append message "; cleanup: $cleanup"
            } elseif {$cleanup ne ""} {append message "; cleanup: $cleanup"}
        }
        return -options $options $message
    }
    return [expr {[clock milliseconds] - $started}]
}

# Basys 3: LD0..LD15. Arty A7-100T: LD4..LD7 (four green LEDs).
# Examples: bs_flash_leds 50 ;# forward, minimum 50 ms per LED
#           bs_flash_leds 50 reverse ;# reverse chase
proc bs_flash_leds {{flash_ms 100} {direction forward}} {
    global BS_FLASH_LEDS
    bs_flash_validate $flash_ms
    if {$direction ni {forward reverse}} {
        error "direction must be forward or reverse"
    }
    set order $BS_FLASH_LEDS
    if {$direction eq "reverse"} {set order [lreverse $order]}
    set off {}
    foreach pin $BS_FLASH_LEDS {lappend off $pin 0}
    set frames {}
    foreach active $order {
        set frame $off
        dict set frame $active 1
        lappend frames $frame
    }
    return [bs_flash_frames $frames $off $flash_ms]
}

# Arty A7-100T only: all four RGB LEDs red, then blue, then green.
# Example: bs_flash_rgb_leds 100
proc bs_flash_rgb_leds {{flash_ms 100}} {
    global BS_FLASH_RGB_COUNT
    bs_flash_validate $flash_ms
    if {$BS_FLASH_RGB_COUNT == 0} {
        error "bs_flash_rgb_leds supports Arty A7-100T only; Basys 3 has no RGB LEDs"
    }
    set off {}
    for {set i 0} {$i < $BS_FLASH_RGB_COUNT} {incr i} {
        foreach color {R G B} {lappend off RGB${i}_$color 0}
    }
    set frames {}
    foreach color {R B G} {
        set frame $off
        for {set i 0} {$i < $BS_FLASH_RGB_COUNT} {incr i} {
            dict set frame RGB${i}_$color 1
        }
        lappend frames $frame
    }
    return [bs_flash_frames $frames $off $flash_ms]
}

