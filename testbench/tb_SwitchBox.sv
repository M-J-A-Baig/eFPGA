`timescale 1ps/1ps
// Testbench for SwitchBox, APP 0..8, W = 103, one app after the other (start/done handshake).
// The model is written from the spec only (tables D2..D4), not from the design.
//   sides: 0 N, 1 E, 2 S, 3 W.  Missing sides: APP1 N, 2 E, 3 S, 4 W, 5 N+E, 6 S+E, 7 S+W, 8 N+W.
//   For output side o, wire rank j, codes: 0 = z, 1 = left, 2 = straight, 3 = right
//     straight = side (o+2)%4 rank j
//     right    = side (o+1)%4 rank (j - SHIFT1) mod W   SHIFT1 = 6,4,8,2 for o = N,E,S,W
//     left     = side (o+3)%4 rank (j + SHIFT2) mod W   SHIFT2 = 2,6,4,8 for o = N,E,S,W
//   A candidate on a missing side gives z. Outputs on a missing side are z.
//   Corner boxes (APP 5..8) have 1 select bit: 0 = z, 1 = the one present candidate.
//   Select layout: present sides in order N,E,S,W; base = (present sides before o)*W*BITS;
//   output j uses select[base + BITS*j +: BITS]; BITS = 2 for APP 0..4, 1 for APP 5..8.
//   T1 reset, T2 latch, T3 constrained random with coverage bins, T4 directed closure of the bins.
//   Bin = (output side, wire, code). z-result codes: covered when z was seen correctly;
//   driving codes: covered when both 0 and 1 were carried correctly.
//   FAIL lines are printed for the first 20 mismatches of an app only; every mismatch is counted.

module tb_sb_app #(
    parameter int APP = 0,
    parameter int W   = 103
)(
    input  wire        start,
    output reg         done,
    output reg [31:0]  errs
);
    // present sides, bit0 N, bit1 E, bit2 S, bit3 W
    localparam [3:0] PRES = (APP == 0) ? 4'b1111 :
                            (APP == 1) ? 4'b1110 :
                            (APP == 2) ? 4'b1101 :
                            (APP == 3) ? 4'b1011 :
                            (APP == 4) ? 4'b0111 :
                            (APP == 5) ? 4'b1100 :
                            (APP == 6) ? 4'b1001 :
                            (APP == 7) ? 4'b0011 : 4'b0110;
    localparam int NP    = (PRES[0] ? 1 : 0) + (PRES[1] ? 1 : 0) + (PRES[2] ? 1 : 0) + (PRES[3] ? 1 : 0);
    localparam int BITS  = (APP >= 5) ? 1 : 2;
    localparam int NC    = (APP >= 5) ? 2 : 4;          // codes per output
    localparam int SEL_W = NP * W * BITS;
    localparam int IW    = ((4 * W + 31) / 32) * 32;
    localparam int TOT   = NP * W * NC;                 // number of bins
    localparam int MAXMSG = 20;

    // ---------------- DUT ----------------
    reg  [IW-1:0]    in_all;
    reg              cfg;
    reg  [SEL_W-1:0] select;
    wire [SEL_W-1:0] sel_state;
    wire [W-1:0] N_o, E_o, S_o, W_o;
    wire [4*W-1:0] out_all = {W_o, S_o, E_o, N_o};

    SwitchBox #(.W(W), .APP(APP)) dut (
        .N_fabric_in (in_all[0*W +: W]), .E_fabric_in (in_all[1*W +: W]),
        .S_fabric_in (in_all[2*W +: W]), .W_fabric_in (in_all[3*W +: W]),
        .N_fabric_out(N_o), .E_fabric_out(E_o), .S_fabric_out(S_o), .W_fabric_out(W_o),
        .cfg_flag(cfg), .select(select), .sel_state(sel_state)
    );

    // ---------------- model state ----------------
    reg [1:0]        code  [0:4*W-1];   // code per output wire (index o*W+j), corner: 0/1
    reg [1:0]        ecode [0:4*W-1];   // effective code 0..3 (corner bit 1 -> its present candidate)
    reg [8*W-1:0]    selv;              // select value last loaded (low SEL_W bits used)
    reg [4*W*4-1:0]  c0, c1;            // bin flags: 0/z seen, 1 seen
    integer errors, shown, cov_n;

    // ---------------- helper functions (testbench's own) ----------------
    function pres(input integer s);
        pres = PRES[s];
    endfunction

    function integer cside(input integer o, input integer c);
        begin
            if (c == 1)      cside = (o + 3) % 4;
            else if (c == 2) cside = (o + 2) % 4;
            else             cside = (o + 1) % 4;
        end
    endfunction

    function integer sh1(input integer o);
        begin
            case (o)
                0: sh1 = 6;
                1: sh1 = 4;
                2: sh1 = 8;
                default: sh1 = 2;
            endcase
        end
    endfunction

    function integer sh2(input integer o);
        begin
            case (o)
                0: sh2 = 2;
                1: sh2 = 6;
                2: sh2 = 4;
                default: sh2 = 8;
            endcase
        end
    endfunction

    // index in in_all of the candidate with effective code c (1..3) of output (o, j)
    function integer cidx(input integer o, input integer j, input integer c);
        integer r;
        begin
            if (c == 2)      r = j;
            else if (c == 3) r = (j + W - sh1(o)) % W;
            else             r = (j + sh2(o)) % W;
            cidx = cside(o, c) * W + r;
        end
    endfunction

    // bin (o, code c) is a z-result bin
    function zbin(input integer o, input integer c);
        begin
            if (c == 0)         zbin = 1;
            else if (BITS == 1) zbin = 0;
            else                zbin = !pres(cside(o, c));
        end
    endfunction

    // ---------------- stimulus helpers ----------------
    task rand_inputs;
        integer k;
        begin
            for (k = 0; k < IW; k = k + 32) in_all[k +: 32] = $urandom;
        end
    endtask

    task clear_codes;
        integer i;
        begin
            for (i = 0; i < 4*W; i = i + 1) code[i] = 0;
        end
    endtask

    task rand_codes;
        integer o, j;
        begin
            clear_codes;
            for (o = 0; o < 4; o = o + 1)
                if (pres(o))
                    for (j = 0; j < W; j = j + 1) code[o*W+j] = $urandom % NC;
        end
    endtask

    // select vector from code[], effective codes, then cfg_flag pulse
    task load_codes;
        integer o, j, b, c, np, base, idx;
        reg [1:0] t;
        begin
            selv = 0;
            np = 0;
            for (o = 0; o < 4; o = o + 1) begin
                if (pres(o)) begin
                    base = np * W * BITS;
                    for (j = 0; j < W; j = j + 1) begin
                        idx = o*W + j;
                        t = code[idx];
                        for (b = 0; b < BITS; b = b + 1) selv[base + BITS*j + b] = t[b];
                        ecode[idx] = 0;
                        if (BITS == 2) ecode[idx] = t;
                        else if (t[0])
                            for (c = 1; c < 4; c = c + 1)
                                if (pres(cside(o, c))) ecode[idx] = c;
                    end
                    np = np + 1;
                end
            end
            select = selv[SEL_W-1:0];
            cfg = 1; #1;
            cfg = 0; #1;
        end
    endtask

    // ---------------- checks ----------------
    task check_sel(input integer ph);
        begin
            #1;
            if (sel_state === selv[SEL_W-1:0])
                $display("[APP%0d] PASS T%0d sel_state equals the loaded select", APP, ph);
            else begin
                errors = errors + 1;
                $display("[APP%0d] FAIL T%0d sel_state: expected %h got %h", APP, ph, selv[SEL_W-1:0], sel_state);
            end
        end
    endtask

    // compare all 4W outputs with the model; cov_en marks the bins of correct outputs
    task check_outputs(input integer ph, input integer cov_en);
        integer o, j, idx, c, bad, bin;
        reg expz, expv, e;
        begin
            #1;
            bad = 0;
            for (o = 0; o < 4; o = o + 1) begin
                for (j = 0; j < W; j = j + 1) begin
                    idx = o*W + j;
                    expz = 1; expv = 0;
                    if (pres(o)) begin
                        c = ecode[idx];
                        if (c != 0 && pres(cside(o, c))) begin
                            expz = 0;
                            expv = in_all[cidx(o, j, c)];
                        end
                    end
                    e = 1'bz;
                    if (!expz) e = expv;
                    if (out_all[idx] === e) begin
                        if (cov_en != 0 && pres(o)) begin
                            bin = idx*4 + code[idx];
                            if (expz || !expv) c0[bin] = 1'b1;
                            else               c1[bin] = 1'b1;
                        end
                    end else begin
                        bad = bad + 1;
                        errors = errors + 1;
                        shown = shown + 1;
                        if (shown <= MAXMSG)
                            $display("[APP%0d] FAIL T%0d side %0d wire %0d: expected %b got %b",
                                     APP, ph, o, j, e, out_all[idx]);
                        else if (shown == MAXMSG + 1)
                            $display("[APP%0d] further FAIL lines suppressed (all are counted)", APP);
                    end
                end
            end
            if (bad == 0)
                $display("[APP%0d] PASS T%0d all %0d outputs match the model", APP, ph, 4*W);
        end
    endtask

    // coverage: sets cov_n, returns percent in pct
    task count_cov(output integer pct);
        integer o, j, c, b;
        begin
            cov_n = 0;
            for (o = 0; o < 4; o = o + 1)
                if (pres(o))
                    for (j = 0; j < W; j = j + 1)
                        for (c = 0; c < NC; c = c + 1) begin
                            b = (o*W + j)*4 + c;
                            if (c0[b] && (zbin(o, c) || c1[b])) cov_n = cov_n + 1;
                        end
            pct = (100 * cov_n) / TOT;
        end
    endtask

    task print_cov(input integer ph);
        integer pct;
        begin
            count_cov(pct);
            $display("[APP%0d] coverage after T%0d: %0d/%0d bins (%0d%%)", APP, ph, cov_n, TOT, pct);
        end
    endtask

    // ---------------- the tests ----------------
    task t1_reset;
        begin
            clear_codes;
            load_codes;
            check_sel(1);
            rand_inputs;
            check_outputs(1, 0);
            in_all = ~in_all;
            check_outputs(1, 0);
        end
    endtask

    task t2_latch;
        reg [4*W-1:0] snap;
        integer k;
        begin
            rand_codes;
            load_codes;
            check_sel(2);
            rand_inputs;
            check_outputs(2, 0);
            snap = out_all;
            // cfg_flag stays 0: change select, nothing may move
            for (k = 0; k < SEL_W; k = k + 1) select[k] = $urandom;   // bit by bit: no write past the top
            select[0] = ~selv[0];
            #1;
            check_sel(2);
            if (out_all === snap)
                $display("[APP%0d] PASS T2 outputs unchanged while cfg_flag is 0", APP);
            else begin
                errors = errors + 1;
                $display("[APP%0d] FAIL T2 outputs changed while cfg_flag is 0: expected %h got %h", APP, snap, out_all);
            end
            check_outputs(2, 0);
        end
    endtask

    task t3_random;
        integer n, pct;
        begin
            n = 0;
            pct = 0;
            while (n < 40 && pct < 85) begin
                rand_codes;
                load_codes;
                rand_inputs;
                check_outputs(3, 1);
                in_all = ~in_all;
                check_outputs(3, 1);
                n = n + 1;
                count_cov(pct);
            end
            $display("[APP%0d] T3 used %0d configurations", APP, n);
            print_cov(3);
        end
    endtask

    task t4_closure;
        integer o, j, c, b, idx, ci, pct;
        begin
            for (o = 0; o < 4; o = o + 1)
                if (pres(o))
                    for (j = 0; j < W; j = j + 1)
                        for (c = 0; c < NC; c = c + 1) begin
                            b = (o*W + j)*4 + c;
                            idx = o*W + j;
                            if (!(c0[b] && (zbin(o, c) || c1[b]))) begin
                                clear_codes;
                                code[idx] = c;
                                load_codes;
                                rand_inputs;
                                if (zbin(o, c)) check_outputs(4, 1);
                                else begin
                                    ci = cidx(o, j, ecode[idx]);
                                    in_all[ci] = 1'b0;
                                    check_outputs(4, 1);
                                    in_all[ci] = 1'b1;
                                    check_outputs(4, 1);
                                end
                            end
                        end
            print_cov(4);
            count_cov(pct);
            if (cov_n == TOT)
                $display("[APP%0d] PASS T4 coverage 100%% (%0d bins)", APP, TOT);
            else begin
                errors = errors + 1;
                $display("[APP%0d] FAIL T4 coverage: expected %0d bins got %0d", APP, TOT, cov_n);
            end
        end
    endtask

    initial begin
        done = 0;
        errs = 0;
        errors = 0;
        shown = 0;
        c0 = 0;
        c1 = 0;
        cfg = 0;
        select = 0;
        selv = 0;
        in_all = 0;
        wait (start == 1'b1);
        $display("[APP%0d] start: W=%0d, %0d present sides, %0d bins", APP, W, NP, TOT);
        t1_reset;
        t2_latch;
        t3_random;
        t4_closure;
        errs = errors;
        done = 1;
    end
endmodule

module tb_SwitchBox;
    reg  [8:0]      start;
    wire [8:0]      done;
    wire [9*32-1:0] errs;
    integer a, total;

    genvar g;
    generate
        for (g = 0; g < 9; g = g + 1) begin : apps
            tb_sb_app #(.APP(g), .W(103)) u (
                .start(start[g]), .done(done[g]), .errs(errs[g*32 +: 32])
            );
        end
    endgenerate

    initial begin
        start = 0;
        total = 0;
        #1;
        for (a = 0; a < 9; a = a + 1) begin
            start[a] = 1'b1;
            wait (done[a] == 1'b1);
            total = total + errs[a*32 +: 32];
        end
        $display("all selected applications finished: %0d errors", total);
        $finish;
    end
endmodule
