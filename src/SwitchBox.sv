`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: SwitchBox
// Project Name: eFPGA
//
// What it is
//   One switch box of a unidirectional, length-1 routing fabric. It connects
//   routing wires to routing wires only (no block pins: those belong to the
//   connection box). Every wire that LEAVES the box on a side is driven by
//   a latch that stores a code and a mux that picks one candidate by that code.
//   The candidates are wires that ARRIVE at the box on the other sides.
//   Code 0 gives z (an empty wire): the wire stays free, so a connection box
//   upper site may write onto it. There is no tristate driver and no enable port.
//   Reset = load select all 0 with a cfg_flag pulse: every output is z.
//
// Ports
//   X_fabric_in  [W-1:0]  wires arriving on side X (X = N, E, S, W), index = rank j
//   X_fabric_out [W-1:0]  wires leaving on side X, index = rank j (z where the code is 0,
//                         where the chosen candidate side is missing, and on a missing side)
//   cfg_flag              1 = the latches load (transparent), 0 = the latches hold
//   select                configuration bits (layout below)
//   sel_state             readback of the stored bits, same layout as select
//
// APP: which sides exist (an edge or corner box has no wires on a missing side)
//   APP  name                        missing side(s)
//    0   APP_INTERIOR                none
//    1   APP_EDGE_NO_NORTH           N
//    2   APP_EDGE_NO_EAST            E
//    3   APP_EDGE_NO_SOUTH           S
//    4   APP_EDGE_NO_WEST            W
//    5   APP_CORNER_NO_NORTH_EAST    N, E
//    6   APP_CORNER_NO_SOUTH_EAST    S, E
//    7   APP_CORNER_NO_SOUTH_WEST    S, W
//    8   APP_CORNER_NO_NORTH_WEST    N, W
//   Any other APP stops elaboration (module name tells the reason).
//
// Turn table: the candidate inputs of every output j
//   (straight = cand0, right = cand1, left = cand2).
//   Ranks wrap around: j-6 means (j - 6 + W) % W, j+2 means (j + 2) % W.
//   output          straight           right             left
//   N_fabric_out[j] S_fabric_in[j]     E_fabric_in[j-6]  W_fabric_in[j+2]
//   E_fabric_out[j] W_fabric_in[j]     S_fabric_in[j-4]  N_fabric_in[j+6]
//   S_fabric_out[j] N_fabric_in[j]     W_fabric_in[j-8]  E_fabric_in[j+4]
//   W_fabric_out[j] E_fabric_in[j]     N_fabric_in[j-2]  S_fabric_in[j+8]
//   (right comes from the side clockwise of the output side, left from the
//   side counter-clockwise of it)
//
// Codes (the same meaning in every box)
//   code  meaning
//    0    z (the output is an empty wire)
//    1    left     (cand2)
//    2    straight (cand0)
//    3    right    (cand1)
//   A candidate whose input side is missing is 1'bz at the mux input (edge boxes),
//   so choosing it gives z.
//   Corner box: one bit, 0 = z, 1 = the one candidate that exists.
//
// Hardware per output j on a present side
//   - interior (APP 0):    DLatch (2 bits, d = select, enable = cfg_flag, q = stored code),
//                          mux_4 (I0 = z, I1 = left, I2 = straight, I3 = right, S = q) -> output.
//   - edge (APP 1..4):     the same, a missing candidate side gives 1'bz on its mux input.
//   - corner (APP 5..8):   DLatch (1 bit), mux_2 (I0 = z, I1 = the one present candidate, S = q).
//   - output on a missing side: no hardware, the output is z.
//
// Select layout
//   BITS per present output = 2 (APP 0..4), 1 (APP 5..8).
//   Present sides are taken in the order N, E, S, W (missing ones skipped).
//   base(side) = (number of present sides before it) * W * BITS.
//   Output j of a side uses select[base + BITS*j +: BITS].
//   With 2 bits, code = {upper bit, lower bit} (lower bit = mux S[0]).
//   SEL_W = 8*W (APP 0), 6*W (APP 1..4), 2*W (APP 5..8). Every bit is a real latch bit.
//   SEL_W is derived, do not override; a wrong value stops elaboration.
//
// Guards (each stops elaboration with a module that does not exist)
//   W < 1, APP outside 0..8, SEL_W not equal to the derived value.
//
// Requires W >= 1.
//////////////////////////////////////////////////////////////////////////////////

module SwitchBox #(
    parameter int W   = 103,   // wires per direction per side
    parameter int APP = 0,     // which box: table above
    // derived from APP and W, do not override (it is a parameter only so the port list can use it)
    parameter int SEL_W = (APP == 0)               ? (8 * W) :
                          (APP >= 1 && APP <= 4)   ? (6 * W) : (2 * W)
)(
    input  wire [W-1:0]      N_fabric_in,
    input  wire [W-1:0]      E_fabric_in,
    input  wire [W-1:0]      S_fabric_in,
    input  wire [W-1:0]      W_fabric_in,
    output wire [W-1:0]      N_fabric_out,
    output wire [W-1:0]      E_fabric_out,
    output wire [W-1:0]      S_fabric_out,
    output wire [W-1:0]      W_fabric_out,
    input  wire              cfg_flag,
    input  wire [SEL_W-1:0]  select,
    output wire [SEL_W-1:0]  sel_state
);

    // ---- APP names ----
    localparam int APP_INTERIOR              = 0;
    localparam int APP_EDGE_NO_NORTH         = 1;
    localparam int APP_EDGE_NO_EAST          = 2;
    localparam int APP_EDGE_NO_SOUTH         = 3;
    localparam int APP_EDGE_NO_WEST          = 4;
    localparam int APP_CORNER_NO_NORTH_EAST  = 5;
    localparam int APP_CORNER_NO_SOUTH_EAST  = 6;
    localparam int APP_CORNER_NO_SOUTH_WEST  = 7;
    localparam int APP_CORNER_NO_NORTH_WEST  = 8;

    // ---- which sides are missing (1 = missing) ----
    localparam int MISS_N = (APP == APP_EDGE_NO_NORTH || APP == APP_CORNER_NO_NORTH_EAST ||
                             APP == APP_CORNER_NO_NORTH_WEST) ? 1 : 0;
    localparam int MISS_E = (APP == APP_EDGE_NO_EAST  || APP == APP_CORNER_NO_NORTH_EAST ||
                             APP == APP_CORNER_NO_SOUTH_EAST) ? 1 : 0;
    localparam int MISS_S = (APP == APP_EDGE_NO_SOUTH || APP == APP_CORNER_NO_SOUTH_EAST ||
                             APP == APP_CORNER_NO_SOUTH_WEST) ? 1 : 0;
    localparam int MISS_W = (APP == APP_EDGE_NO_WEST  || APP == APP_CORNER_NO_SOUTH_WEST ||
                             APP == APP_CORNER_NO_NORTH_WEST) ? 1 : 0;

    // present sides as a vector: bit 0 = N, 1 = E, 2 = S, 3 = W (1 = present)
    localparam [3:0] PRESENT = {(MISS_W == 0), (MISS_S == 0), (MISS_E == 0), (MISS_N == 0)};

    // stored bits per present output
    localparam int BITS = (APP >= APP_CORNER_NO_NORTH_EAST && APP <= APP_CORNER_NO_NORTH_WEST) ? 1 : 2;

    // the value SEL_W must have (same rule as its default above); a different value stops elaboration
    localparam int SEL_W_DERIVED = (APP == APP_INTERIOR) ? (8 * W) :
                                   (APP >= APP_EDGE_NO_NORTH && APP <= APP_EDGE_NO_WEST) ? (6 * W) : (2 * W);

    // ---- all sides in one vector: side k (N=0, E=1, S=2, W=3) is bits [k*W +: W] ----
    wire [4*W-1:0] in_all;
    wire [4*W-1:0] out_all;

    assign in_all = {W_fabric_in, S_fabric_in, E_fabric_in, N_fabric_in};

    assign N_fabric_out = out_all[0*W +: W];
    assign E_fabric_out = out_all[1*W +: W];
    assign S_fabric_out = out_all[2*W +: W];
    assign W_fabric_out = out_all[3*W +: W];

    genvar o, j;
    generate
        if (W < 1) begin : illegal_w
            // W must be at least 1: this module does not exist, so elaboration stops here
            SwitchBox_W_must_be_at_least_1 stop_here ();
        end else if (APP < 0 || APP > 8) begin : illegal_app
            // APP must be 0..8: this module does not exist, so elaboration stops here
            SwitchBox_ILLEGAL_APP_must_be_0_to_8 stop_here ();
        end else if (SEL_W != SEL_W_DERIVED) begin : bad_sel_w
            // SEL_W must be the derived value: this module does not exist, so elaboration stops here
            SwitchBox_SEL_W_must_not_be_overridden stop_here ();
        end else begin : legal_app

            // one block per output side: o = 0 N, 1 E, 2 S, 3 W
            for (o = 0; o < 4; o = o + 1) begin : side

                if (PRESENT[o] == 1'b0) begin : missing_side
                    // no wires on this side: the output is z
                    assign out_all[o*W +: W]   = {W{1'bz}};
                end else begin : present_side

                    // input side of straight (opposite), right (clockwise), left (counter-clockwise)
                    localparam int SIDE0 = (o + 2) % 4;
                    localparam int SIDE1 = (o + 1) % 4;
                    localparam int SIDE2 = (o + 3) % 4;

                    // is that input side present (1) or missing (0)
                    localparam int P0 = PRESENT[SIDE0] ? 1 : 0;
                    localparam int P1 = PRESENT[SIDE1] ? 1 : 0;
                    localparam int P2 = PRESENT[SIDE2] ? 1 : 0;

                    // rank shift of right (minus) and left (plus), from the turn table
                    localparam int SHIFT1 = (o == 0) ? 6 : (o == 1) ? 4 : (o == 2) ? 8 : 2;
                    localparam int SHIFT2 = (o == 0) ? 2 : (o == 1) ? 6 : (o == 2) ? 4 : 8;

                    // number of present sides before this one (for the select layout)
                    localparam int BEFORE = ((o > 0 && PRESENT[0]) ? 1 : 0) +
                                            ((o > 1 && PRESENT[1]) ? 1 : 0) +
                                            ((o > 2 && PRESENT[2]) ? 1 : 0);
                    localparam int BASE = BEFORE * W * BITS;

                    for (j = 0; j < W; j = j + 1) begin : rank

                        // the three candidates (wires of a missing side are removed below)
                        localparam int J1 = (j + 8 * W - SHIFT1) % W;
                        localparam int J2 = (j + SHIFT2) % W;
                        wire cand0 = in_all[SIDE0*W + j];    // straight
                        wire cand1 = in_all[SIDE1*W + J1];   // right
                        wire cand2 = in_all[SIDE2*W + J2];   // left

                        localparam int SEL_AT = BASE + BITS * j;

                        if (APP == APP_INTERIOR || (APP >= APP_EDGE_NO_NORTH && APP <= APP_EDGE_NO_WEST)) begin : mux4_case
                            // interior and edge: code 0 = z, 1 = left, 2 = straight, 3 = right.
                            // A candidate whose input side is missing is z.
                            wire [1:0] d = select[SEL_AT +: 2];
                            wire [1:0] q;
                            DLatch #(.WIDTH(2)) latch (
                                .d      (d),
                                .enable (cfg_flag),
                                .q      (q)
                            );
                            assign sel_state[SEL_AT +: 2] = q;
                            mux_4 mux (
                                .I0 (1'bz),
                                .I1 ((P2 == 1) ? cand2 : 1'bz),
                                .I2 ((P0 == 1) ? cand0 : 1'bz),
                                .I3 ((P1 == 1) ? cand1 : 1'bz),
                                .S  (q),
                                .O  (out_all[o*W + j])
                            );
                        end else begin : mux2_case
                            // corner: one candidate left. code 0 = z, code 1 = the candidate
                            wire d = select[SEL_AT];
                            wire q;
                            DLatch #(.WIDTH(1)) latch (
                                .d      (d),
                                .enable (cfg_flag),
                                .q      (q)
                            );
                            assign sel_state[SEL_AT] = q;
                            mux_2 mux (
                                .I0 (1'bz),
                                .I1 ((P0 == 1) ? cand0 : (P1 == 1) ? cand1 : cand2),
                                .S  (q),
                                .O  (out_all[o*W + j])
                            );
                        end

                    end // rank
                end // present_side
            end // side
        end // legal_app
    endgenerate

endmodule
