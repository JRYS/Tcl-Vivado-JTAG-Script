From JTAG to Automated Board Testing

In this article, we’ll turn on an LED on the Digilent Basys 3 board without creating an FPGA project, writing HDL code, or loading a bitstream. All it takes is Vivado’s Tcl commands and the board’s built-in USB-JTAG interface. Along the way, we’ll look at where JTAG came from, how boundary scan works, and how it can be used for automated board testing.

1.Where did JTAG come from?

JTAG History

JTAG gets its name from the Joint Test Action Group, a group of electronics industry engineers who began developing a method for testing printed circuit boards in the mid-1980s. As integrated circuits became more complex and their pins increasingly difficult to access with conventional test equipment, a new approach to testing was needed. Their efforts resulted in the IEEE 1149.1 standard, introduced in 1990.

The standard defines a Test Access Port (TAP) and a boundary-scan architecture that provides access to a device’s digital inputs and outputs independently of its internal application logic. Turning on LD0 on the Digilent Basys 3 board without first loading the bitstream file is a simple example of this capability. But it is also possible to control LD0 after the bitstream has been loaded, although the running design loses control of its I/O pins during the test. Avoid boundary-scan testing while loading the bitstream.

For boundary scan testing, the minimum connections require 5 pins when a ground is included. Often, there is no physical connector—only solder pads—because automated testing machines use a probe to establish a temporary connection.

TAP signals

Signal	Description	Required
TDI	Test Data Input	Yes
TDO	Test Data Output	Yes
TMS	Test Mode Select	Yes
TCK	Test Clock	Yes
GND	Common ground	Yes
TRST	Test Reset	Optional
VREF	Target voltage reference	Interface-dependent


Image 1: JTAG connection points: solder pads (left) and a JTAG header (right)

When not in an automated tester, the device used to ‘communicate’ with the TAP—called a JTAG interface—also needs power and ground connections, and designers can include additional pins to provide power.

Digilent USB JTAG interfaces use specialized chips from Future Technology Devices International (FTDI) and the Digilent Adept driver to work seamlessly with Vivado and Vitis development software.

Many Digilent FPGA boards include a USB JTAG interface, so you don't need to purchase one. Customers designing an FPGA board often purchase JTAG interfaces in order to be able to program the FPGA and perform boundary-scan testing.

2.How boundary scan works

TAP controller and registers


Image 2: TAP controller, registers, and boundary-scan cells inside a device

Image 2 provides an outline of what’s involved. The TAP controller is a 16-state machine controlled by the Test Mode Select (TMS) data. The Instruction Register selects which data register is active: the Boundary Scan Register, the Programming Register, or the Debug/Emulation Register. The Programming Register is used for in-system programming (ISP) of non-volatile memory, internal flash, CPLDs, or FPGAs. The Debug / Emulation Register is used with microprocessors to halt, run, or single-step a processor core and report core halt/breakpoint status. 

The boundary-scan register (BSR) is those boundary-scan cells connected into a long shift chain so JTAG can load and read their bits. These and other registers are often simplified into Data Register and Instruction Register.

During a scan operation, TDI and TDO provide the serial data paths through the selected JTAG register, with data shifted one bit per TCK clock cycle.

The most common boundary-scan instructions are:

Instruction	Function
BYPASS	Selects a single-bit register to shorten the scan path through a device.
IDCODE	Provides access to the device's identification register.
EXTEST	Allows boundary-scan cells to control and observe external digital connections.
SAMPLE/PRELOAD	Samples the I/O states during normal operation or preloads test data before entering EXTEST.
INTEST	Where supported, provides a mechanism for testing internal logic through boundary-scan circuitry. INTEST is unsupported on Basys 3 7-series FPGA.

Suppose you have programmed your FPGA but question whether an input or output is functioning correctly. There may be a defective solder connection, a damaged component, or a problem with the FPGA design itself. Boundary-scan testing provides a way to investigate the physical connections independently of the FPGA application.

Using the EXTEST instruction, boundary-scan cells can drive physical output pins and capture the logic levels present at input pins. This allows engineers to investigate board-level connectivity without modifying the FPGA application. Keep in mind that EXTEST takes over all of the I/O pins, not just the one being tested. The running design loses control of its I/O, and with the Tcl script used in section 4, any pin you have not set floats.

The Basys 3 FPGA board is shown in Image 3. It has 16 switches, 16 LEDs, 5 push buttons, and a four-digit, seven-segment LED display, all of which we can test using a boundary scan input or output. Pmod ports can be tested too, but it is worth noting that the IEEE 1149.1 boundary-scan standard does not provide direct protocol-level support for communication buses such as SPI. Controlling and sensing SCLK, MOSI, MISO, and the CS lines can be done, but there is no native SPI port for reading samples from an analog-to-digital converter, for example. Engineers use other methods to test SPI, such as routing a copy of the SPI signals to a dedicated SPI controller to verify proper analog-to-digital converter conversions, while also applying a known voltage to its input. It is possible to bit-bang an SPI transaction using successive boundary-scan operations, but this can be considerably slower than using a dedicated SPI controller.



Image 3: Boundary scan on the Basys 3 board

3.Multiple devices and BSDL files

Boundary scan is not limited to a single IC. Multiple ICs can be looped together with the TDI and TDO lines. Image 4 shows how multiple ICs are connected together. To test the second IC, chips 1 and 3 are placed into BYPASS mode to speed up testing. If you have several boundary scan ICs that must be controlled simultaneously, clocking the bit streams through them can be time-consuming. To speed up testing, chips 2 and 3 could have separate boundary scan ports, and the automated test set would use multiple JTAG interfaces. 



Image 4: Multiple devices connected in a JTAG chain

Information about the boundary scan layer is found in an FPGA’s BSDL file. In Vivado 2025.1, you can find the BSDL files buried in your Xilinx folders. 

For example: C:\Xilinx\2025.1\data\parts\xilinx\artix7\public\bsdl. 

They have a BSD extension, which can be confusing. For the Basys 3 board, find xc7a35t_cpg236.bsd. Inside it, you’ll find a vector with 812 locations. Open the Basys 3 XDC file and locate LD0 and its pin reference, which is U16. Then, in the BSDL file, search for U16 and about 2/3 of the way down, you’ll find:
…
	" 364 (BC_2, *, controlr, 1)," &
	" 365 (BC_2, IO_U16, output3, X, 364, 1, Z)," & --  PAD147
	" 366 (BC_2, IO_U16, input, X)," & --  PAD147
…

This means LED LD0 maps to {364 365 366}. In order to take control of LD0, change the values to:

Cell	Type	Value	Function
364	Control	0	Enables the output driver
365	Output	1	Drives U16 logic high
366	Input	X	Captures the physical pin's logic level

Select Sample/Preload, load the 812-bit vector into the boundary-scan register and set the instruction register to EXTEST.

To read switch SW0, use {388 389 390}. The SAMPLE/PRELOAD instruction is all you need: it captures the pin levels without taking control of the pins, and SW0’s level appears in cell 390. If you are already in EXTEST, use these values so the FPGA does not drive the pin:

Cell	Function	Value	Effect
388	Output enable control	1	Disables output driver - high impedance state
389	Output data	X	Irrelevant when output is disabled
390	Input data	1	Irrelevant when shifting in test data

Note that the BSDL file describes the FPGA before it is configured. AMD advises that the file may need to be modified to reflect the behavior of a configured device, so keep this in mind when testing with a bitstream loaded.


If you would like to experiment with JTAG, there is software available to purchase that includes a menu-driven GUI interface and drivers that support various JTAG interfaces and a variety of devices. If you’re using Vivado, you can use Tcl commands for low-level JTAG operations. 

Vivado Tcl command	Purpose
open_hw_manager	Opens the Hardware Manager.
connect_hw_server	Connects to the hardware server.
open_hw_target -jtag_mode on	Opens the target in JTAG test mode.
scan_ir_hw_jtag	Loads a JTAG instruction.
scan_dr_hw_jtag	Shifts data into and reads data from the selected data register.
run_state_hw_jtag	Controls the state of the TAP controller.
close_hw_target	Closes the hardware target connection.

One particularly interesting feature of scan_dr_hw_jtag is its ability to compare captured data against expected data using a bit mask. This opens the door to automated pass/fail testing, which is particularly useful in manufacturing.

Illustrating the test sequence


Image 5: Boundary-scan test sequence using Vivado Tcl commands

Preloading the boundary-scan register before issuing EXTEST is particularly important to ensure that the intended output values and output-enable states have been established. AMD also cautions against executing boundary-scan instructions during FPGA configuration.

Inputs are captured at the start of each scan, before the newly shifted output values take effect. To see the result of changing an output, perform a second scan.


4.Putting JTAG to Work Using Tcl

Now that we know which boundary-scan cells control LD0 on the Basys 3, how do we access them? Fortunately, Vivado provides a collection of Tcl commands that allow us to communicate directly with the FPGA's JTAG instruction and data registers using the board's built-in USB-JTAG interface.

Manually constructing and manipulating an 812-bit boundary-scan vector would be a tedious and error-prone process. However, using Tcl, we can automate much of this work and develop a reusable set of functions for controlling outputs and reading inputs. 

# Pin name -> {control_cell, output_cell, input_cell}; cell numbers from the
# XC7A35T CPG236 BSDL used by the Basys 3.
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
    LD10 {139 140 141} \
    LD11 {124 125 126} \
    LD12 {253 254 255} \
    LD13 {256 257 258} \
    LD14 {211 212 213} \
    LD15 {289 290 291} \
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
    SW10 {169 170 171} \
    SW11 {166 167 168} \
    SW12 {145 146 147} \
    SW13 {157 158 159} \
    SW14 {160 161 162} \
    SW15 {172 173 174} \
]
Think of the dictionary as an address book and the vector as a row of 812 numbered slots.

The address book says which slots belong to each board pin. 

For LD0:
LD0 -> {364 365 366}

Those numbers are slot addresses, not bit values. The script labels them:
lassign [bs_cells LD0] ctl out in
# ctl = 364, out = 365, in = 366

To turn on LD0, it puts the needed values into those slots in the big vector:
lset next $ctl 0   ;# slot 364: enable output
lset next $out 1   ;# slot 365: drive high

Then, a procedure called bs_shift sends the whole 812-slot vector to the FPGA. The dictionary helped the script find the right slots; it was never added to the vector itself.

The process involves connecting to the FPGA in JTAG mode, constructing a boundary-scan vector, preloading the vector using the SAMPLE/PRELOAD instruction, and issuing the EXTEST instruction to transfer control of the physical I/O pins to the boundary-scan circuitry.

We can begin with something as simple as turning on an LED and then expand the application to test multiple inputs and outputs. With a little additional Tcl programming, we can compare captured input states against expected values and report the results, forming the basis of an automated board-level test application.

Here are a few snippets from the Tcl board script file showing LED control. Procedures defined in the Tcl script begin with bs_ such as bs_drive, bs_check_bit, bs_enter_extest, and bs_shift. 

For the sake of full disclosure, Codex did the heavy lifting in creating the Basys 3 board script file, which is linked under Reference material. 

# Drive one pin; the first write enters EXTEST automatically.
proc bs_set {name val} {
    bs_drive [list $name $val]
}

# Set multiple LEDs in one boundary-register scan.
# pairs is a list: PIN value PIN value ...; e.g. bs_drive {LD0 1 LD1 0}
proc bs_drive {pairs} {
    global bs_vec
    bs_check_connected
    if {[llength $pairs] == 0 || [llength $pairs] % 2} {
        error "Expected a nonempty list of PIN value pairs"
    }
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

What's particularly interesting about this demonstration is that we can perform these operations without creating an FPGA project, writing Verilog or VHDL code, generating a bitstream, or configuring the FPGA. 

Once your Tcl script is written, control can be done using the Vivado Tcl console. Use the source command to load the script into Vivado’s Tcl console, making it aware of the defined procedures. After successfully loading the script, the function can be easily executed on the command line. 

Type CMD into your Windows Search box to begin a new console window. 

# Enter the following command to start the Vivado Tcl console
vivado -mode tcl

#Tcl prompt
Vivado% 

# Use the source command to load Tcl script
Vivado% source -notrace C:/Xilinx_Projects/Basys3_Boundary_Scan.tcl

# Connect the FPGA board
Vivado% bs_connect

# flash all the LEDs one at a time right-to-left
Vivado% bs_flash_leds 50 forward

# Disconnect the FPGA board
Vivado% bs_disconnect

# Program the FPGA board using a bit file
Vivado% bs_program {C:/Xilinx_Projects/2025.1/timer_top.bit}

Although most FPGA developers are familiar with JTAG as a means of programming and debugging their designs, its original purpose was board-level testing. The combination of Vivado's Tcl commands and Digilent's JTAG interfaces provides engineers with a convenient platform for exploring this often-overlooked capability.


