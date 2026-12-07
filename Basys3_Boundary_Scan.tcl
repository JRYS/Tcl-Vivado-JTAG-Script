# Hardened Basys 3 boundary-scan helpers. Tcl 8.6 / Vivado.
# Inputs SW0..SW15 and BTN* are read-only. Drives accept exactly 0 or 1.
# Use bs_with_connection { ... } for guaranteed cleanup on Tcl errors.
# Call bs_shutdown from the MCP server's graceful shutdown handler.
# Abrupt process termination or power loss cannot guarantee cleanup.
if {([info exists bs_connected] && $bs_connected) || ([info exists bs_target] && $bs_target ne "")} {
    error "Boundary scan is active; run bs_disconnect before sourcing again"
}

# =============================================================================
# basys3_vivado.tcl - boundary-scan helpers for the Digilent Basys 3,
#                     for the Vivado Tcl console (Hardware Manager JTAG mode)
# =============================================================================
#
# This is the Vivado version of basys3.cfg (the OpenOCD version). The commands
# are the same; only the low-level JTAG access is different. It uses Vivado's
# normal Digilent driver, so no Zadig driver swap is needed.
#
# FPGA: XC7A35T-CPG236. Cell numbers come from xa7a35t_cpg236.bsd
# (BOUNDARY_LENGTH 812, IR length 6).
#
# Getting started (in the Vivado Tcl console, board plugged in, JP1 = JTAG):
#   source C:/path/to/basys3_vivado.tcl
#   bs_connect           open the board in JTAG mode and check the IDCODE
#   bs_bcd_show 1234 5   ...use any of the commands below...
#   bs_disconnect        release all pins and close the board again
#
# Commands:
#   bs_connect ?target?  open the board in JTAG mode (first target by default)
#   bs_disconnect        bs_exit, then close the target so Vivado can program again
#   bs_pins              list known pin names
#   bs_read SW0          read a pin (0/1)
#   bs_set  LD0 1        drive a pin high/low (enters EXTEST automatically)
#   bs_release LD0       stop driving a pin (back to Hi-Z)
#   bs_watch SW0 20 250  print a pin 20 times, every 250 ms
#   bs_drive {LD0 1 LD1 1}  drive several pins in one scan
#   bs_bcd 0 7           show 7 on digit 0 (rightmost); value 0-9 (A-F also work)
#   bs_bcd 2 5 1         show 5 on digit 2 with the decimal point lit
#   bs_bcd_show 1234 5   multiplex "1234" across all four digits for 5 seconds
#   bs_bcd_off           blank the display
#   bs_exit              release all pins and leave EXTEST
#
# While the target is open in JTAG mode, Vivado's normal Hardware Manager
# features (Program Device, ILA, ...) are not available. Run bs_disconnect,
# then Open Target as usual.
#
# -----------------------------------------------------------------------------
# HOW BOUNDARY SCAN WORKS (a short primer)
# -----------------------------------------------------------------------------
# Every I/O pin of the FPGA has small "cells" (flip-flops) wired in one long
# chain, the boundary register. On this chip it is 812 cells long. Most I/O pins
# have three cells:
#
#   control cell  1 = output disabled (pin floats, Hi-Z), 0 = output enabled
#   output cell   the value the pin drives when the output is enabled
#   input cell    captures the level actually present on the pin
#
# JTAG gives us two kinds of scans (Vivado command in brackets):
#   IR scan  [scan_ir_hw_jtag]  loads the instruction register: it picks
#                               WHAT the chip does.
#   DR scan  [scan_dr_hw_jtag]  shifts bits through the selected data
#                               register (here: the boundary register). New
#                               bits go in, captured bits come out, both at
#                               the same time.
#
# The instructions we use:
#   SAMPLE/PRELOAD (0x01)  look at the pins without touching them, and
#                          preload output values ready for EXTEST
#   EXTEST         (0x26)  the boundary register takes over the pins: our
#                          bits now drive them (the loaded design is cut off)
#   IDCODE         (0x09)  harmless default; used to leave EXTEST
#
# In this file a "vector" is a Tcl list of 812 bits, one per cell,
# where list index = cell number from the BSDL file.
# -----------------------------------------------------------------------------


# =============================================================================
# 1. Boundary-scan constants
# =============================================================================
set BS_LEN     812       ;# BOUNDARY_LENGTH from the BSDL file
set BS_IRLEN   6         ;# instruction register length of the Artix-7
set BS_SAMPLE  0x01      ;# SAMPLE/PRELOAD instruction code
set BS_EXTEST  0x26      ;# EXTEST instruction code
set BS_IDCODE  0x09      ;# IDCODE instruction code
set BS_IDCODE_VALUE 0x0362D093   ;# XC7A35T IDCODE (top 4 bits = silicon version)

# Pin table: name -> {control_cell output_cell input_cell}
# (cell numbers from xa7a35t_cpg236.bsd, package pins from Basys-3-Master.xdc)
#
# To add a pin, look up its package pin (e.g. U16) in the XDC, then find the
# "output3" line for IO_U16 in the BSDL:
#     " 365 (BC_2, IO_U16, output3, X, 364, 1, Z),"
#        ^output cell                   ^control cell
# The input cell is on the next line (" 366 (BC_2, IO_U16, input, X),").
#
# Note: Tcl does not allow comments between the lines of the table below,
# because each line ends with a backslash that continues the same command.
set BS_PINS [dict create \
    LD0  {364 365 366} \
    LD1  {484 485 486} \
    LD2  {415 416 417} \
    LD3  {412 413 414} \
    LD4  {409 410 411} \
    LD5  {367 368 369} \
    LD6  {355 356 357} \
    LD7  {358 359 360} \
    LD8  {361 362 363} \
    LD9  {142 143 144} \
    LD10  {139 140 141} \
    LD11  {124 125 126} \
    LD12  {253 254 255} \
    LD13  {256 257 258} \
    LD14  {211 212 213} \
    LD15  {289 290 291} \
    SW0  {388 389 390} \
    SW1  {391 392 393} \
    SW2  {385 386 387} \
    SW3  {382 383 384} \
    SW4  {376 377 378} \
    SW5  {379 380 381} \
    SW6  {370 371 372} \
    SW7  {373 374 375} \
    SW8  {148 149 150} \
    SW9  {163 164 165} \
    SW10  {169 170 171} \
    SW11 {166 167 168} \
    SW12  {145 146 147} \
    SW13  {157 158 159} \
    SW14  {160 161 162} \
    SW15  {172 173 174} \
    BTNC {394 395 396} \
    BTNU {400 401 402} \
    BTNL {406 407 408} \
    BTNR {403 404 405} \
    BTND {397 398 399} \
    SEG0 {100 101 102} \
    SEG1 {97 98 99} \
    SEG2 {94 95 96} \
    SEG3 {91 92 93} \
    SEG4 {82 83  84} \
    SEG5 {79 80 81} \
    SEG6 {64 65 66} \
    DP {61 62 63} \
    AN0 {121 122 123} \
    AN1 {112 113 114} \
    AN2 {109 110 111} \
    AN3 {103 104 105} \
    JA1 {307 308 309} \
    JA2 {295 296 297} \
    JA3 {313 314 315} \
    JA4 {319 320 321} \
    JA7 {310 311 312} \
    JA8 {298 299 300} \
    JA9 {316 317 318} \
    JA10 {322 323 324} \
    JB1 {769 770 771} \
    JB2 {733 734 735} \
    JB3 {736 737 738} \
    JB4 {724 725 726} \
    JB7 {766 767 768} \
    JB8 {730 731 732} \
    JB9 {739 740 741} \
    JB10 {727 728 729} \
    JC1 {430 431 432} \
    JC2 {439 440 441} \
    JC3 {427 428 429} \
    JC4 {421 422 423} \
    JC7 {433 434 435} \
    JC8 {436 437 438} \
    JC9 {424 425 426} \
    JC10 {418 419 420} \
    JXADC1 {286 287 288} \
    JXADC2 {280 281 282} \
    JXADC3 {274 275 276} \
    JXADC4 {268 269 270} \
    JXADC7 {283 284 285} \
    JXADC8 {277 278 279} \
    JXADC9 {271 272 273} \
    JXADC10 {265 266 267}
]


# =============================================================================
# 2. State kept between commands
# =============================================================================
# bs_vec        the 812-bit vector we shift in next. It remembers every pin
#               you have set, so setting LD1 does not undo LD0.
# bs_mode       "sample" (just watching the pins) or "extest" (driving them).
# bs_reverse    bit order of Vivado's hex strings, detected by bs_connect:
#               0 = the LAST hex digit's lowest bit is shifted first
#               1 = the FIRST hex digit's highest bit is shifted first
# bs_connected  1 once bs_connect has succeeded.
set bs_vec       {}
set bs_mode      sample
set bs_reverse   0
set bs_connected 0
set bs_target ""


# =============================================================================
# 3. Low-level helpers: bits <-> Vivado hex strings
# =============================================================================

# -----------------------------------------------------------------------------
# bs_init_vec
#   Reset bs_vec to all ones. A 1 in every control cell disables every
#   output, so this is the safe "touch nothing" state (all pins Hi-Z).
# -----------------------------------------------------------------------------
proc bs_init_vec {} {
    global bs_vec BS_LEN
    set bs_vec {}
    for {set i 0} {$i < $BS_LEN} {incr i} { lappend bs_vec 1 }
}
bs_init_vec   ;# run it once now so bs_vec starts out safe

# -----------------------------------------------------------------------------
# bs_bits2hex bits
#   Turn a bit list (element 0 = first bit to shift in) into the hex string
#   that -tdi expects. Each hex digit holds 4 bits; the string is written
#   most-significant digit first, like an ordinary number. 812 bits make
#   exactly 203 hex digits.
#   Example (bs_reverse = 0):  bits 1 0 0 1 0 0  ->  "09"
# -----------------------------------------------------------------------------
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

# -----------------------------------------------------------------------------
# bs_hex2bits hex n
#   The opposite of bs_bits2hex: turn a returned TDO hex string into a list
#   of n bits, element 0 = first bit shifted out.
#   Accepts an optional 0x prefix, either case, and short strings.
# -----------------------------------------------------------------------------
proc bs_hex2bits {hex n} {
    global bs_reverse
    set hex [string trim $hex]
    regsub {^0[xX]} $hex {} hex
    set ndig [expr {($n + 3) / 4}]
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

# -----------------------------------------------------------------------------
# bs_ir code
#   Load a 6-bit instruction (e.g. 0x26 for EXTEST) into the IR.
# -----------------------------------------------------------------------------
proc bs_ir {code} {
    bs_check_connected
    global BS_IRLEN
    set bits {}
    for {set b 0} {$b < $BS_IRLEN} {incr b} { lappend bits [expr {($code >> $b) & 1}] }
    scan_ir_hw_jtag $BS_IRLEN -tdi [bs_bits2hex $bits]
}

# -----------------------------------------------------------------------------
# bs_shift
#   Shift bs_vec into the boundary register with ONE DR scan, and return what
#   came out: the pin levels the chip captured, as a list of 812 bits where
#   list index = cell number. Whether the shifted-in bits actually drive the
#   pins depends on the current instruction (they only do in EXTEST).
# -----------------------------------------------------------------------------
proc bs_shift {} {
    global bs_vec BS_LEN
    bs_check_connected
    set tdo [scan_dr_hw_jtag $BS_LEN -tdi [bs_bits2hex $bs_vec]]
    return [bs_hex2bits $tdo $BS_LEN]
}

# -----------------------------------------------------------------------------
# bs_cells name
#   Look up a pin name in BS_PINS and return its three cell numbers
#   (control output input). Gives a clear error for unknown names.
# -----------------------------------------------------------------------------
proc bs_cells {name} {
    global BS_PINS
    if {![dict exists $BS_PINS $name]} {
        error "unknown pin '$name' - add it to BS_PINS in basys3_vivado.tcl"
    }
    return [dict get $BS_PINS $name]
}

# -----------------------------------------------------------------------------
# bs_check_connected
#   Stop with a helpful message if bs_connect has not been run yet.
# -----------------------------------------------------------------------------
proc bs_check_connected {} {
    global bs_connected
    if {!$bs_connected} { error "not connected - run bs_connect first" }
    global bs_target
    if {[current_hw_target] ne $bs_target} {
        error "Current JTAG target changed; select the connected target or disconnect"
    }
}

# -----------------------------------------------------------------------------
# bs_enter_extest
#   Switch the chip into EXTEST so our vector drives the pins.
#   Done in two steps to avoid glitches:
#     1. SAMPLE/PRELOAD + shift: load our vector into the cells while the
#        pins are still untouched.
#     2. EXTEST: the pins now take on the values we just preloaded.
#   Does nothing if we are already in EXTEST.
# -----------------------------------------------------------------------------
proc bs_enter_extest {} {
    global bs_mode BS_SAMPLE BS_EXTEST
    if {$bs_mode ne "extest"} {
        bs_ir $BS_SAMPLE   ;# step 1: select SAMPLE/PRELOAD
        bs_shift           ;#         preload our vector
        bs_ir $BS_EXTEST   ;# step 2: switch to EXTEST
        set bs_mode extest
    }
}


# =============================================================================
# 4. Connecting and disconnecting
# =============================================================================

# -----------------------------------------------------------------------------
# bs_connect ?target?
#   Open the board in Vivado's raw JTAG mode and check that the FPGA answers.
#     1. Open the Hardware Manager and connect to the local hw_server
#        (starting it if needed).
#     2. Close the target if it is already open normally, then reopen it
#        with -jtag_mode true.
#     3. Reset the TAP. After a reset the Artix-7 selects IDCODE by itself,
#        so a plain 32-bit DR scan reads the IDCODE without loading any
#        instruction. That is a safe way to check the connection, and to
#        find out which bit order Vivado's hex strings use.
#   target: name from get_hw_targets; default = the first one.
#   Example:  bs_connect
# -----------------------------------------------------------------------------
proc bs_connect {{target ""}} {
    global bs_connected bs_reverse bs_mode bs_target BS_IDCODE_VALUE
    if {$bs_connected || $bs_target ne ""} { error "Connection or cleanup pending; run bs_disconnect first" }
    bs_init_vec
    set bs_mode sample
    set bs_reverse 0
    set bs_target ""
    try {
        if {[llength [get_hw_servers -quiet]] == 0} {
            open_hw_manager
            connect_hw_server
        }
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
        if {!$found} { error "Unexpected IDCODE (TDO = $tdo); expected Basys 3 XC7A35T" }
        set bs_connected 1
        puts [format "connected: IDCODE 0x%08X" $v]
    } on error {message options} {
        set cleanup [bs_cleanup]
        if {$cleanup ne ""} { append message "; cleanup: $cleanup" }
        return -options $options $message
    }
}

# -----------------------------------------------------------------------------
# bs_disconnect
#   Release every pin (bs_exit) and close the JTAG-mode target, so Vivado's
#   normal Hardware Manager features work again.
#   Example:  bs_disconnect
# -----------------------------------------------------------------------------
proc bs_disconnect {} {
    set problem [bs_cleanup]
    if {$problem ne ""} { error "Boundary-scan cleanup incomplete: $problem" }
}


# =============================================================================
# 5. Commands for single pins
# =============================================================================

# -----------------------------------------------------------------------------
# bs_pins
#   List every pin name defined in BS_PINS.
# -----------------------------------------------------------------------------
proc bs_pins {} {
    global BS_PINS
    return [dict keys $BS_PINS]
}

# -----------------------------------------------------------------------------
# bs_read name
#   Return the level on a pin: 0 or 1.
#   Example:  bs_read SW0
#   - Not in EXTEST: selects SAMPLE first, which only observes, so a loaded
#     FPGA design keeps running normally.
#   - In EXTEST: reads without changing the instruction, so pins you are
#     driving keep their values (bs_shift re-sends the same vector).
# -----------------------------------------------------------------------------
proc bs_read {name} {
    global bs_mode BS_SAMPLE
    set in [lindex [bs_cells $name] 2]
    bs_check_connected
    if {$bs_mode ne "extest"} { bs_ir $BS_SAMPLE }
    return [lindex [bs_shift] $in]
}


# -----------------------------------------------------------------------------
# bs_set name value
#   Drive a pin low (0) or high (1).
#   Example:  bs_set LD0 1
#   The first bs_set switches the chip into EXTEST. From then on the FPGA
#   design no longer controls ANY pin, and every pin you have not set
#   floats (Hi-Z). Use bs_exit to hand the pins back.
# -----------------------------------------------------------------------------
proc bs_set {name val} {
    bs_drive [list $name $val]
}

# -----------------------------------------------------------------------------
# bs_release name
#   Stop driving a pin: set its control cell back to 1 (Hi-Z).
#   Other pins you set keep their values, and the chip stays in EXTEST.
# -----------------------------------------------------------------------------
proc bs_release {name} {
    global bs_vec bs_mode
    bs_check_connected
    bs_check_output $name
    lset bs_vec [lindex [bs_cells $name] 0] 1
    if {$bs_mode eq "extest"} { bs_shift }
}

# -----------------------------------------------------------------------------
# bs_watch name ?count? ?ms?
#   Print a pin's level repeatedly: count times (default 20), waiting ms
#   milliseconds between reads (default 250).
#   Example:  bs_watch SW0 40 100    (flip the switch while it runs)
# -----------------------------------------------------------------------------
proc bs_watch {name {count 20} {ms 250}} {
    if {![string is integer -strict $count] || $count < 1 || $count > 10000} { error "count must be 1..10000" }
    if {![string is integer -strict $ms] || $ms < 0 || $ms > 60000} { error "ms must be 0..60000" }
    for {set i 0} {$i < $count} {incr i} {
        puts "$name = [bs_read $name]"
        after $ms
    }
}


# =============================================================================
# 6. 7-segment display
# =============================================================================
# The Basys 3 display is common-anode and everything is active LOW:
#   AN0..AN3   low = digit enabled (AN0 = rightmost digit)
#   SEG0..SEG6 low = segment lit (SEG0=a, SEG1=b ... SEG6=g), DP low = point lit
#
#        a
#      f   b
#        g
#      e   c
#        d   dp
#
# All four digits share the same SEG and DP lines. Every digit whose AN is
# low shows the SAME pattern. To show different characters on different
# digits, bs_bcd_show lights one digit at a time, fast (multiplexing).
#
# BS_7SEG holds the pattern for each value 0..15 (0-9, then A-F).
# Bit i of a pattern = 1 means segment SEGi is lit. Example:
#   7 = 0x07 = binary 0000111 -> SEG0, SEG1, SEG2 lit (a, b, c)
#   1 = 0x06 = binary 0000110 -> SEG1, SEG2 lit (b, c)
set BS_7SEG [list 0x3F 0x06 0x5B 0x4F 0x66 0x6D 0x7D 0x07 0x7F 0x6F \
                   0x77 0x7C 0x39 0x5E 0x79 0x71]

# -----------------------------------------------------------------------------
# bs_drive pairs
#   Drive several pins with a single scan, so they all change at the same
#   instant instead of one after another.
#   pairs is a list: PIN value PIN value ...
#   Example:  bs_drive {LD0 1 LD1 1 LD2 0}
# -----------------------------------------------------------------------------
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

# -----------------------------------------------------------------------------
# bs_bcd_pairs digit v dp   (helper, used by bs_bcd and bs_bcd_show)
#   Build the PIN value list that shows value v (0..15) on one digit,
#   with every other digit off. dp = 1 lights the decimal point.
#   Remember: everything is active low, so "on" = 0 and "off" = 1.
# -----------------------------------------------------------------------------
proc bs_bcd_pairs {digit v dp} {
    global BS_7SEG
    set pattern [lindex $BS_7SEG $v]   ;# which segments value v needs
    set pairs {}
    # Anodes: only the chosen digit is pulled low (enabled).
    for {set a 0} {$a < 4} {incr a} {
        lappend pairs AN$a [expr {$a == $digit ? 0 : 1}]
    }
    # Segments: bit s of the pattern set -> drive SEGs low (lit), else high.
    for {set s 0} {$s < 7} {incr s} {
        lappend pairs SEG$s [expr {($pattern >> $s) & 1 ? 0 : 1}]
    }
    # Decimal point: low = lit.
    lappend pairs DP [expr {$dp ? 0 : 1}]
    return $pairs
}

# -----------------------------------------------------------------------------
# bs_hexval c   (helper)
#   Convert one character 0-9 / A-F (either case) to its number 0..15.
#   Anything else is an error, so typos don't light random segments.
# -----------------------------------------------------------------------------
proc bs_hexval {c} {
    if {![regexp {^[0-9A-Fa-f]$} $c]} { error "value must be 0-9 (or A-F), got '$c'" }
    scan $c %x v   ;# read the character as a hexadecimal number
    return $v
}

# -----------------------------------------------------------------------------
# bs_bcd digit value ?dp?
#   Show one character on one digit (the other digits go dark).
#     digit  0-3, 0 = rightmost
#     value  0-9 or A-F
#     dp     optional, 1 = light the decimal point (default 0)
#   Examples:  bs_bcd 0 7      bs_bcd 3 5 1      bs_bcd 2 E
# -----------------------------------------------------------------------------
proc bs_bcd {digit value {dp 0}} {
    bs_check_bit $dp
    if {![string is integer -strict $digit] || $digit < 0 || $digit > 3} {
        error "digit must be 0-3 (0 = rightmost)"
    }
    bs_drive [bs_bcd_pairs $digit [bs_hexval $value] $dp]
}

# -----------------------------------------------------------------------------
# bs_bcd_show text seconds
#   Show up to 4 DIFFERENT characters at once for the given number of
#   seconds, by multiplexing: light digit 0, then digit 1, and so on,
#   over and over. Fast enough, and your eye sees them all lit together.
#     bs_bcd_show 1234 5     "1234" for 5 seconds
#     bs_bcd_show 42 3       right-aligned: "  42" (blank digits stay dark)
#     bs_bcd_show 12.34 5    a '.' lights the decimal point of the digit before it
#     bs_bcd_show "1 3" 5    a space leaves that digit dark
#   Prints the refresh rate it achieved, then blanks the display.
#   Each scan goes through Vivado's hw_server, so expect this to be slower
#   (more flicker) than the OpenOCD version. The console is busy until it
#   finishes.
# -----------------------------------------------------------------------------
proc bs_bcd_show {text seconds} {
    global bs_vec BS_LEN

    # --- Step 1: parse the text -------------------------------------------
    # Build chars: one entry per digit, left to right, each a pair
    # "value dp". value "" means a blank digit.
    set chars {}
    foreach c [split $text ""] {
        if {$c eq "."} {
            # A dot belongs to the character before it. A leading dot
            # gets its own blank digit to sit on.
            if {[llength $chars] == 0} { lappend chars [list "" 0] }
            lset chars [expr {[llength $chars] - 1}] 1 1   ;# set dp of last entry
        } elseif {$c eq " "} {
            lappend chars [list "" 0]                      ;# blank digit
        } else {
            lappend chars [list [bs_hexval $c] 0]          ;# 0-9 / A-F
        }
    }
    # Check the input before touching any pins.
    if {[llength $chars] == 0 || [llength $chars] > 4} {
        error "need 1 to 4 characters (plus optional decimal points)"
    }
    if {![string is double -strict $seconds] || !($seconds > 0 && $seconds <= 3600)} {
        error "seconds must be positive and at most 3600"
    }
    bs_check_connected

    # --- Step 2: precompute one ready-to-send hex string per digit -------
    set base $bs_vec   ;# keep the current vector so other pins stay as they are
    set frames {}
    set n [llength $chars]
    for {set i 0} {$i < $n} {incr i} {
        # Digit i takes the i-th character counted from the RIGHT,
        # which right-aligns the text (digit 0 = rightmost).
        lassign [lindex $chars [expr {$n - 1 - $i}]] v dp
        # Fully blank digit: no frame at all (faster, brighter refresh).
        if {$v eq "" && !$dp} { continue }
        if {$v eq ""} { set v -1 }   ;# -1 marks "decimal point only"
        set bs_vec $base
        set pairs [bs_bcd_pairs $i [expr {$v < 0 ? 8 : $v}] $dp]
        if {$v < 0} {
            # In the pairs list, SEG0's value is at index 9, SEG1's at 11,
            # and so on (AN0..AN3 take indexes 0-7). Set them all to 1 (off).
            for {set s 0} {$s < 7} {incr s} { lset pairs [expr {9 + 2*$s}] 1 }
        }
        # Write the pin values into the vector (same as bs_drive, minus the scan).
        foreach {name val} $pairs {
            lassign [bs_cells $name] ctl out in
            lset bs_vec $ctl 0
            lset bs_vec $out $val
        }
        lappend frames [bs_bits2hex $bs_vec]   ;# save the hex string for this digit
    }
    set bs_vec $base   ;# restore the vector we started with
    if {[llength $frames] == 0} { bs_bcd_off; return }

    # --- Step 3: refresh loop ---------------------------------------------
    bs_enter_extest
    set start [clock milliseconds]
    set stop  [expr {$start + int($seconds * 1000)}]
    set cycles 0
    while {[clock milliseconds] < $stop} {
        # One cycle = one scan per lit digit; each scan lights only that digit.
        foreach f $frames { scan_dr_hw_jtag $BS_LEN -tdi $f }
        incr cycles
    }

    # --- Step 4: report and clean up ---------------------------------------
    set elapsed [expr {[clock milliseconds] - $start}]
    if {$elapsed < 1} { set elapsed 1 }   ;# avoid dividing by zero
    puts [format "refresh: %.1f Hz (%d digits lit, %d cycles)" \
        [expr {$cycles * 1000.0 / $elapsed}] [llength $frames] $cycles]
    bs_bcd_off
}

# -----------------------------------------------------------------------------
# bs_bcd_off
#   Blank the whole display: all anodes high (digits off) and all segments
#   and the decimal point high (unlit). Pins stay driven, in EXTEST.
# -----------------------------------------------------------------------------
proc bs_bcd_off {} {
    set pairs {}
    for {set a 0} {$a < 4} {incr a} { lappend pairs AN$a 1 }    ;# digits off
    for {set s 0} {$s < 7} {incr s} { lappend pairs SEG$s 1 }   ;# segments off
    lappend pairs DP 1                                          ;# point off
    bs_drive $pairs
}


# =============================================================================
# 7. Leaving boundary-scan mode
# =============================================================================

# -----------------------------------------------------------------------------
# bs_exit
#   Release every pin and give the pins back to the FPGA:
#     1. reset bs_vec to all ones (every output Hi-Z) and send it,
#     2. load the IDCODE instruction, which ends EXTEST.
#   The target stays open in JTAG mode; use bs_disconnect to close it.
# -----------------------------------------------------------------------------
proc bs_exit {} {
    global bs_mode BS_IDCODE
    bs_check_connected
    bs_init_vec                            ;# all pins back to Hi-Z...
    if {$bs_mode eq "extest"} { bs_shift } ;# ...and send that to the chip
    bs_ir $BS_IDCODE                       ;# leave EXTEST
    set bs_mode sample
    return
}

puts "basys3_vivado.tcl loaded - run bs_connect to start"


# -----------------------------------------------------------------------------
# Direction validation and lifecycle integration
# -----------------------------------------------------------------------------
proc bs_check_bit {value} {
    if {$value ni {0 1}} { error "Pin values must be exactly 0 or 1" }
}
proc bs_check_output {name} {
    bs_cells $name
    if {![regexp {^(LD([0-9]|1[0-5])|SEG[0-6]|DP|AN[0-3]|(JA|JB|JC|JXADC)(1|2|3|4|7|8|9|10))$} $name]} {
        error "Pin $name is read-only; only LEDs, display outputs, and mapped Pmod pins may be driven"
    }
}

# Returns cleanup errors rather than hiding them. Reset leaves EXTEST and
# hands control back to the loaded design; this does NOT guarantee Hi-Z after
# reset, since the design may immediately drive its configured outputs.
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
proc bs_shutdown {} { bs_disconnect }

# Own the complete test lifecycle. Successful calls also release the target.
proc bs_with_connection {script {target ""}} {
    bs_connect $target
    try {
        uplevel 1 $script
    } finally {
        bs_disconnect
    }
}
proc bs_status {} {
    global bs_connected bs_mode bs_target
    return [dict create connected $bs_connected mode $bs_mode target $bs_target]
}

# Low-level scan faults trigger best-effort reset/close without recursive scans.
# Wrap the script's procedures, not Vivado's scan primitives.
foreach name {bs_ir bs_shift bs_bcd_show} {
    if {[llength [info commands ${name}_impl]]} { rename ${name}_impl {} }
    rename $name ${name}_impl
    proc $name {args} [format {
        try {
            %s {*}$args
        } on error {message options} {
            set cleanup [bs_cleanup]
            if {$cleanup ne ""} { append message "; cleanup: $cleanup" }
            return -options $options $message
        }
    } ${name}_impl]
}

# Block ordinary programming while this script owns raw JTAG. This guard is
# interpreter-local; another Vivado process can still contend for the cable.
if {[llength [info commands program_hw_devices]] &&
    ![llength [info commands bs_original_program_hw_devices]]} {
    rename program_hw_devices bs_original_program_hw_devices
    proc program_hw_devices {args} {
        global bs_target
        if {$bs_target ne ""} { error "Run bs_disconnect successfully before programming" }
        uplevel 1 [list bs_original_program_hw_devices {*}$args]
    }
}


set BS_FLASH_LEDS {LD0 LD1 LD2 LD3 LD4 LD5 LD6 LD7 LD8 LD9 LD10 LD11 LD12 LD13 LD14 LD15}
set BS_FLASH_RGB_COUNT 0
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
# Basys 3 helper: call this after opening the board in Vivado Hardware Manager.
# Usage: bs_program {C:/path/to/design.bit}
proc bs_program {bitfile} {
    set bitfile [file normalize $bitfile]
    if {![file isfile $bitfile]} {
        error "Bitstream file not found: $bitfile"
    }

    set devices [get_hw_devices]
    if {[llength $devices] == 0} {
        set targets [get_hw_targets]
        if {[llength $targets] == 0} {
            catch {connect_hw_server -url localhost:3121}
            set targets [get_hw_targets]
        }
        if {[llength $targets] == 0} {
            error "No hardware targets found. Check that the Basys 3 is powered on and connected to the PROG USB port."
        }

        open_hw_target [lindex $targets 0]
        set devices [get_hw_devices]
    }

    if {[llength $devices] == 0} {
        error "No hardware devices found on the open target."
    }

    set dev [lindex $devices 0]
    puts "Programming $dev with $bitfile"
    set_property PROGRAM.FILE $bitfile $dev
    program_hw_devices $dev
}