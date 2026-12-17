// gb_cpld_fram_v2 firmware package v4.1.1
// MBC5-compatible mapper - "Gameboy Cart MBC5 Compatible CPLD 2MB ROM 32KB FRAM" v2 board
// (29F016 2MB or 29F032 4MB flash, FM1808 32KB FRAM, JP2 CLK-gating option).
//
// ONE source for every supported CPLD (all TQFP44, same pinout):
//   EPM3032A / EPM3064A (3.3V, regulator fitted)  -> Quartus, max3000\
//   EPM7032S / EPM7064S (5V, regulator removed)   -> Quartus, max7000\
//   ATF1502AS(V) / ATF1504AS(V)                   -> Yosys + fit1502/fit1504, atf\
//
// CLK gating flag - INTERNAL_CLK_GATE:
//   1 (default): RAM_CS = CLK | select. The FRAM gets a fresh /CE edge every bus cycle
//                (precharge) straight from the CPLD. Use with U5 removed and JP2 bridged.
//                Also safe with U5 fitted and JP2 open: U5 ORs CLK in a second time,
//                which changes nothing.
//   0          : RAM_CS = select only; U5 does the CLK gating (JP2 open). Same as the
//                hardware-tested v1 firmware.
//   NEVER bridge JP2 with U5 fitted - the CPLD and U5 outputs would fight.
//
// Behaviour:
//  * Registers clock on the rising edge of /WR (pin 37, GCLK1) and clear on /RST
//    (pin 39, GCLR). They also power up cleared, so with no /RST pulse:
//    FRAM disabled and ROM bank = 1 (bit 0 is stored inverted).
//  * ROM bank: 8 bits (2000-2FFF), 256 x 16KB = 4MB. With a 29F016 the top bit (RA21)
//    simply isn't used by the flash, so banks mirror. 3000-3FFF (bank bit 8) is ignored.
//  * RAM enable (0000-1FFF): only exactly $0A enables, like a real MBC5.
//  * RAM bank (4000-5FFF): 2 bits, 4 x 8KB.
//  * RRA14 is shared by flash A14 and FRAM A14: it carries RAM bank bit 1 when A15=1.
//  * RAM_CS is a single product term gated by the console's /CS and /RST, so address
//    skew can't make a runt /CE pulse (a cut-short FRAM access can corrupt a row).
//  * Scalar ports only: the Atmel fitter can mis-order EDIF buses.
//  * Pins 11, 30 and 38 are tied to GND on the PCB; 42 and 44 are unconnected.
//    None of them are used here. RD (pin 2) is routed but not needed.
module gb_mbc5_fram_v2 #(
    parameter INTERNAL_CLK_GATE = 1
) (
    input  wire wr_n,      // 37  GCLK1
    input  wire rst_n,     // 39  GCLR
    input  wire clk,       // 40  cart CLK (PHI)
    input  wire cs_n,      // 3   cart /CS (MREQ)
    input  wire a12,       // 5
    input  wire a13,       // 6
    input  wire a14,       // 8
    input  wire a15,       // 10
    input  wire d0,        // 12
    input  wire d1,        // 13
    input  wire d2,        // 14
    input  wire d3,        // 15
    input  wire d4,        // 18
    input  wire d5,        // 19
    input  wire d6,        // 20
    input  wire d7,        // 21

    output wire aa13,      // 22  FRAM A13
    output wire rra14,     // 23  flash A14 + FRAM A14
    output wire rra15,     // 25  flash A15
    output wire rra16,     // 27  flash A16
    output wire ra17,      // 28
    output wire ra18,      // 31
    output wire ra19,      // 33
    output wire ra20,      // 34
    output wire ra21,      // 35  (29F032 only)
    output wire ram_cs_n   // 43  to U5 input, or FRAM /CE via JP2
);

    wire [7:0] d = {d7, d6, d5, d4, d3, d2, d1, d0};

    reg [7:1] rom_hi_bits;  // ROM bank bits 7..1
    reg       rom_b0_n;     // ROM bank bit 0, inverted (0 = bit set)
    reg [1:0] ram_bank;
    reg       ram_en;

    wire [7:0] rom_bank = {rom_hi_bits, ~rom_b0_n};

    always @(posedge wr_n or negedge rst_n) begin
        if (!rst_n) begin
            rom_hi_bits <= 7'd0;
            rom_b0_n    <= 1'b0;   // bank 1
            ram_bank    <= 2'd0;
            ram_en      <= 1'b0;
        end else if (!a15) begin
            case ({a14, a13})
                2'b00: ram_en <= (d == 8'h0A);                    // 0000-1FFF
                2'b01: if (!a12) begin                            // 2000-2FFF
                           rom_hi_bits <= d[7:1];
                           rom_b0_n    <= ~d[0];
                       end                                        // 3000-3FFF ignored
                2'b10: ram_bank <= d[1:0];                        // 4000-5FFF
                default: ;                                        // 6000-7FFF unused
            endcase
        end
    end

    // 0000-3FFF -> bank 0, 4000-7FFF -> rom_bank (MBC5 allows bank 0 here too)
    wire [7:0] rom_hi = a14 ? rom_bank : 8'd0;

    assign rra14 = a15 ? ram_bank[1] : rom_hi[0];
    assign {ra21, ra20, ra19, ra18, ra17, rra16, rra15} = rom_hi[7:1];
    assign aa13  = ram_bank[0];

    // FRAM select: A000-BFFF, enabled, not in reset
    wire ram_sel = ram_en & rst_n & ~cs_n & a15 & ~a14 & a13;

    generate
        if (INTERNAL_CLK_GATE) begin : g_gate
            assign ram_cs_n = ~(ram_sel & ~clk);   // /CE high whenever CLK is high
        end else begin : g_nogate
            assign ram_cs_n = ~ram_sel;
        end
    endgenerate

endmodule
