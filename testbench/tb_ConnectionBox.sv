`timescale 1ps/1ps

// =====================================================================================================
// Testbench for ConnectionBox.sv (redesigned: W = 103 per block, 206 "W numbers" t)
//
//   Simulation top : tb_connection_box   (runs clb_clb, clb_dsp, dsp_clb and clb_clb_ov1s3 one after the other)
//   Files needed   : elements.sv (mux_2, DLatch), ConnectionBox.sv, this file
//
// W numbers: even t = block u_s2n column t/2 (enters at S_routing_fabric_in, leaves at N_routing_fabric_out),
//            odd  t = block u_n2s column (t-1)/2 (enters at N_routing_fabric_in, leaves at S_routing_fabric_out).
// The testbench reads only nets of the design (site_map, sel_state); every expected value comes from golden constants
// written down here or from the testbench's own behaviour model "G" (see model_g).
//
// TESTS (per application; every check prints one line "[<app>] PASS Sx ..." or "[<app>] FAIL Sx ...: expected .. got ..")
//   S1 placement   : signatures of upper / lower tap tables, taps per row, total muxes, every W number has a mux,
//                    both blocks equal (0/0 apps) or different (clb_clb_ov1s3)
//   S2 latches     : load 0 -> all 0; load random bits -> read back; change select with cfg_flag = 0 -> unchanged
//   S3 pass-through: all selects 0, 4 random vectors: S_out = N_in, N_out = S_in, every E output = z
//   (S4 "every mux alone" was removed: the S7 directed closure uses every uncovered mux alone)
//   S5 directed    : through route (odd W), even W (lower reads the upper write), no contact, clash B (rule 3)
//   S6 check_legal : self-test of the activation-rule checker (legal set -> 0, one set per rule 1..4)
//   S7 random      : coverage-driven legal route sets (see T2) up to 85 % of the upper AND of the lower muxes (or 300 sets),
//                    then the directed closure (every uncovered mux alone on a route carrying 0 and 1, outputs = model G),
//                    final coverage per group, below 100 % = FAIL.
//   MODEL G (the testbench's own model, per W number t):
//     wire(t) = the common value of all writers: track_in(t) (unless it is z) and the pin W_input_logic[r] of every upper
//               mux r at 1 on t; no writer = z; writers with different values = x.
//               The stimulus drives track_in = z on every W number that has an upper mux at 1 (switch box off there).
//     every lower mux reads wire(t) (both blocks, even and odd t). Lower row k = value of the last lower mux at 1 in W order
//     W0..W205, z if none. Exit of W number t = wire(t).
//   CLASH CASES (one directed case per activation rule; the design prints a "CB FATAL rule <n>" line when the set is loaded,
//     the testbench prints a NOTE line after it saying that this is expected; the run goes on):
//     rule 1 T1i (two upper muxes in one upper row)   rule 2 T1f (two upper muxes on one W number: x or common value)
//     rule 3 T1d / S5d (two lower muxes in one row, later W wins)   rule 4 T1g (two lower muxes on one W number)
//   T1 directed    : (inside s5_directed, lines "T1a".."T1i", every line has sent / received / expected, one picture each, except T1i)
//                    T1a through route on an odd W number (0 and 1)          T1b even W: the lower mux reads the written line (the switch box is off)
//                    T1c three routes at once, no interference (0 and 1)     T1d clash: two lower muxes of one row, later W wins
//                    T1e upper muxes to north and south (even t -> N_routing_fabric_out, odd t -> S_routing_fabric_out),
//                        the entering line is z (switch box off), the other upper mux of the column stays 0 with the opposite pin, every other exit passes, E all z
//                    T1f two upper muxes on one W number (rule 2): pins differ = x, pins equal = the common value
//                    T1g two lower muxes on one W number (rule 4): both read the entering value
//                    T1h far-end routes (largest W numbers, last upper row, last lower row), 0 and 1
//                    T1i two upper muxes in one upper row (rule 1): both W numbers carry the pin
//                    T1j switch box (track_in driven on the port) and an upper mux on one W number: real short, x if the values differ,
//                    the common value if equal; odd and even W number, pin 0 and 1; no CB FATAL line expected
//                    pictures cb_directed_<a..h>_<app>.svg: zoom (+-2 W numbers), mux boxes green 1 / grey 0, arrows with arrowheads in the
//                    route colour, "R<n> in=v" / "R<n> out=v" in label bands above and below the grid, PASS/FAIL
//   T4 latch hold  : (after T1) legal set with >= 10 routes loaded, V1 applied; selects inverted with cfg_flag 0: outputs unchanged;
//                    V2 = ~V1: outputs equal model G of the stored configuration and every route delivers its V2 bit
//   T2 coverage    : (the legal sets of S7) sets are packed greedily (kinds upper / lower / through / fabric, muxes not
//                    covered yet first; on no W number may a lower mux at 1 read a line an upper mux writes), check_legal must
//                    accept every set, 4 vectors V1, ~V1, V3, V4; per vector (a) every route's output equals the value sent at
//                    its source, (b) every output bit equals model G. A mux is covered when it was at 1 on a route that delivered
//                    both 0 and 1. Random sets stop at COV_PCT (85 %) of the upper AND of the lower muxes or COV_MAX_SETS (300)
//                    sets. Then the closure: every still uncovered mux is used alone on a route with 0 and 1 (model G checked).
//                    Final line per group: 100 % = PASS, below = FAIL (plus a NOTE line with up to 20 uncovered muxes).
//                    Full route table for sets 1..3 only.
//                    picture cb_coverage_<app>.svg: green carried 0 and 1, yellow one value, red never on a route
//   S8 files       : see below
//   S9 top         : tb_connection_box runs the applications one after the other
//   Seed of the random tests: +seed=N on the command line (default 1), printed at the start of every application.
//
// ACTIVATION RULES (check_legal returns the first broken rule, 0 = legal)
//   (these are the design's CB FATAL rules; a set that breaks one is still loaded on purpose in the clash cases)
//   1 at most one upper 1 per upper row (both blocks)   2 at most one upper 1 per W number, and none on an "occupied" W number
//   3 at most one lower 1 per lower row                 4 at most one lower 1 per W number
//
// FILES (folder out_dir, names by application: clb_clb, clb_dsp, dsp_clb, clb_clb_ov1s3)
//   mux_locations_<app>.csv            row,group,index,block,col,wnum   (one line per mux)
//   mux_state_initial_<app>.txt/.svg   latch values after loading all 0
//   mux_state_final_<app>.txt/.svg     latch values at the end of the run
//   mux_state_set<N>_<app>.txt/.svg    latch values of random sets 1..3
//        one grid: rows top to bottom = upper rows U0.. then lower rows L0.., columns = W numbers 0..205, 6 px per cell;
//        grey 0, green 1, RED x/z, no rectangle where there is no mux. txt: '.' no mux, 0, 1, x per cell.
//   connectionbox_paths_set<N>_<app>.svg   sets 1..3: grid in light grey, every route as a dotted polyline, route table below
//   mux_test3_routes_<app>.csv         set,route,kind,wnum,row_in,row_out,sent,received,expected,result (first vector, sets 1..3)
//   cb_directed_<a..e>_<app>.svg       T1 zoom pictures;   cb_coverage_<app>.svg   T2 coverage picture
//   mux_init_<app>.csv                 block,row,col,value  template for YOUR values (written only if missing, never overwritten);
//                                      applied at the very end of the run (a value x = no value).
// =====================================================================================================

module tb_app #(
    parameter int VARIANT = 0     // 0 clb_clb, 1 clb_dsp, 2 dsp_clb, 3 clb_clb with overlapping_factor=1, lower_shift=3
)(
    input  logic        start,      // the top level raises this to start the run
    output logic        done,       // goes high when the run is finished
    output logic [31:0] n_errors
);

    // ---------------------------------------------------------------- SETTINGS
    localparam bit RUN_INIT_FILE  = 1'b1;     // apply mux_init_<app>.csv at the end
    // Folder for ALL files written and read. It must exist and end with /  (use / also on Windows). "" = working folder
    string out_dir = "";

    // ---------------------------------------------------------------- geometry (from the spec)
    localparam int APP = (VARIANT == 3) ? 0 : VARIANT;
    localparam int OVF = (VARIANT == 3) ? 1 : 0;      // overlapping_factor
    localparam int LSH = (VARIANT == 3) ? 3 : 0;      // lower_shift
    localparam int W   = 103;
    localparam int WT  = 206;
    localparam int U   = (APP == 2) ? 50 : 80;        // upper rows
    localparam int L   = (APP == 1) ? 67 : 132;       // lower rows
    localparam int TR  = U + L;

    // golden values
    localparam logic [31:0] G_UP   = (VARIANT == 2) ? 32'd1420432500 : 32'd2777890912;
    localparam logic [31:0] G_LOW  = (VARIANT == 1) ? 32'd2877270093 : 32'd1764852284;
    localparam int          G_MUX  = (VARIANT == 1) ? 4890 : (VARIANT == 2) ? 4960 : 6840;
    localparam int          TAPS_UP  = (APP == 2) ? 20 : 36;
    localparam int          TAPS_LOW = 30;

    // picture geometry
    localparam int CELL = 6;
    localparam int X0   = 44;
    localparam int Y0   = 28;
    localparam int XL   = X0 - 8;
    localparam int XR   = X0 + WT*CELL + 8;
    localparam int YT   = Y0 - 4;
    localparam int YB   = Y0 + TR*CELL + 4;

    localparam int MAXON = 256;       // a packed set has at most one mux at 1 per row (TR <= 212)
    localparam int MAXR  = 512;
    localparam int COV_MAX_SETS = 300;   // T2: most sets
    localparam int COV_PCT      = 85;    // S7: the random part stops at this coverage in percent (upper muxes AND lower muxes)
    localparam int MAXTAP       = 160;   // T2: tap table width per row
    localparam int MAXC         = 4;     // T1: cases kept for a picture
    localparam int MAXDR        = 8;     // T1: routes kept for a picture
    localparam int ZC           = 40;    // T1 picture: cell width (at least 40 px)
    localparam int ZRH          = 22;    // T1 picture: row height (at least 22 px)
    localparam int ZX0          = 130;   // T1 picture: left edge of the window
    localparam int ZY0          = 28;    // T1 picture: baseline of the first line of the upper label band
    localparam int ZXL          = 40;    // T1 picture: start of the W_input_logic arrows

    // ---------------------------------------------------------------- DUT connections
    logic                cfg_flag      = 1'b0;
    logic [W-1:0]        N_in          = '0;
    logic [W-1:0]        S_in          = '0;
    wire  [W-1:0]        S_out;
    wire  [W-1:0]        N_out;
    logic [U-1:0]        W_input_logic = '0;
    wire  [L-1:0]        E_output_logic;
    logic [TR*W-1:0]     select_N2S    = '0;
    logic [TR*W-1:0]     select_S2N    = '0;

    ConnectionBox #(
        .APP                (APP),
        .overlapping_factor (OVF),
        .lower_shift        (LSH)
    ) dut (
        .cfg_flag             (cfg_flag),
        .N_routing_fabric_in  (N_in),
        .S_routing_fabric_out (S_out),
        .select_N2S           (select_N2S),
        .S_routing_fabric_in  (S_in),
        .N_routing_fabric_out (N_out),
        .select_S2N           (select_S2N),
        .W_input_logic        (W_input_logic),
        .E_output_logic       (E_output_logic)
    );

    // ---------------------------------------------------------------- bookkeeping
    string app_name;
    int    errors = 0;
    int    seed_base = 1;
    int    seed_v    = 1;
    int    rv;
    string rcol;                                       // colour of the route being drawn

    logic [TR*W-1:0] sm_n, sm_s;                       // copies of site_map (1 = mux, z = none)
    logic [TR*W-1:0] st_n, st_s;                       // copies of sel_state
    logic            mt   [0:TR*WT-1];                 // 1 = a mux at (row, W number): index row*WT + t
    int              tap_n [0:TR-1];                   // number of muxes per row
    logic            tb_row [0:WT-1];                  // signature: one table row

    // the select set: list of the muxes at 1 (row, W number), with counters used by the generators
    int  on_row [0:MAXON-1];
    int  on_t   [0:MAXON-1];
    int  n_on = 0;
    logic occ   [0:WT-1];                              // occupied W numbers (fabric through lines)
    int  g_ur [0:U-1];
    int  g_ut [0:WT-1];
    int  g_lr [0:L-1];
    int  g_lt [0:WT-1];
    // check_legal's own counters
    int  c_ur [0:U-1];
    int  c_ut [0:WT-1];
    int  c_lr [0:L-1];
    int  c_lt [0:WT-1];
    int  viol_cnt [0:4];

    // routes of the current random set
    int   n_rt = 0;
    int   rt_kind [0:MAXR-1];    // 0 fabric through line, 1 upper, 2 lower, 3 through (upper + lower)
    int   rt_t    [0:MAXR-1];
    int   rt_ru   [0:MAXR-1];
    int   rt_rl   [0:MAXR-1];
    logic rt_sent [0:MAXR-1];
    logic rt_recv [0:MAXR-1];
    logic rt_exp  [0:MAXR-1];

    // behaviour model G results
    logic [W-1:0] exp_S, exp_N;
    logic [L-1:0] exp_E;
    int           mw_up [0:WT-1];                      // number of upper muxes at 1 on W number t
    int           mw_lt [0:L-1];                       // W number of the last lower mux at 1 of lower row k, -1 = none
    logic         mw_rd [0:WT-1];                      // wire(t)

    logic [L-1:0] zzL = {L{1'bz}};                     // all E outputs unconnected

    // T1 directed pictures
    int   dz_nc   = 0;                    // cases recorded
    int   dz_err0 = 0;                    // error counter at the start of the test
    int   dz_note = 0;                    // which note line the picture gets
    int   dz_nx   = 0;                    // extra mux boxes at 0
    int   dz_xr   [0:7];
    int   dz_xt   [0:7];
    int   dz_lost [0:MAXDR-1];            // 1 = this route is overwritten (drawn dashed)
    logic dz_s    [0:MAXC*MAXDR-1];       // per case and route: sent / received / expected / entering value / exit value
    logic dz_r    [0:MAXC*MAXDR-1];
    logic dz_e    [0:MAXC*MAXDR-1];
    logic dz_in   [0:MAXC*MAXDR-1];
    logic dz_ex   [0:MAXC*MAXDR-1];
    int   zy      [0:TR-1];
    bit   zshow   [0:TR-1];

    // T2 coverage
    logic [1:0] cov [0:TR*WT-1];          // bit 0: carried 0 on a route, bit 1: carried 1
    int   tap_tab [0:TR*MAXTAP-1];        // the W numbers of every row that have a mux
    int   tap_c   [0:TR-1];
    int   tot_up = 0;
    int   tot_lo = 0;
    int   cov_up = 0;
    int   cov_lo = 0;
    int   cov_sets = 0;
    int   kc_all [0:3];                   // routes per kind over all sets (0 fabric, 1 upper, 2 lower, 3 through)
    int   kc_set [0:3];

    // ---------------------------------------------------------------- small helpers
    task automatic pulse();
        cfg_flag = 1'b1;
        #1;
        cfg_flag = 1'b0;
        #1;
    endtask

    function automatic int rnd(input int n);
        rnd = $urandom % n;
    endfunction

    task automatic chk_int(input string what, input int exp_v, input int got_v);
        if (exp_v == got_v) begin
            $display("[%s] PASS %s", app_name, what);
        end else begin
            $display("[%s] FAIL %s: expected %0d got %0d", app_name, what, exp_v, got_v);
            errors++;
        end
    endtask

    task automatic chk_n(input string what, input int n, input int exp_v, input int got_v);
        if (exp_v == got_v) begin
            $display("[%s] PASS %s %0d", app_name, what, n);
        end else begin
            $display("[%s] FAIL %s %0d: expected %0d got %0d", app_name, what, n, exp_v, got_v);
            errors++;
        end
    endtask

    task automatic chk_n2(input string what, input int n, input int m, input int exp_v, input int got_v);
        if (exp_v == got_v) begin
            $display("[%s] PASS %s %0d.%0d", app_name, what, n, m);
        end else begin
            $display("[%s] FAIL %s %0d.%0d: expected %0d got %0d", app_name, what, n, m, exp_v, got_v);
            errors++;
        end
    endtask

    task automatic chk_u32(input string what, input logic [31:0] exp_v, input logic [31:0] got_v);
        if (exp_v === got_v) begin
            $display("[%s] PASS %s (%0d)", app_name, what, got_v);
        end else begin
            $display("[%s] FAIL %s: expected %0d got %0d", app_name, what, exp_v, got_v);
            errors++;
        end
    endtask

    // one bit check with indexes (upper row, lower row, W number); -1 = not used
    task automatic chk3(input string what, input int r, input int k, input int t, input logic exp_v, input logic got_v);
        if (exp_v === got_v) begin
            $display("[%s] PASS %s (upper row %0d, lower row %0d, W %0d)", app_name, what, r, k, t);
        end else begin
            $display("[%s] FAIL %s (upper row %0d, lower row %0d, W %0d): expected %b got %b", app_name, what, r, k, t, exp_v, got_v);
            errors++;
        end
    endtask

    function automatic logic exit_val(input int t);
        if (t % 2 == 1) exit_val = S_out[t/2];
        else            exit_val = N_out[t/2];
    endfunction

    function automatic logic ent_val(input int t);
        if (t % 2 == 1) ent_val = N_in[t/2];
        else            ent_val = S_in[t/2];
    endfunction

    // track_in is a writer of the shared wire: on a W number with an upper mux at 1 the switch box is off, so the value is z
    task automatic set_enter(input int t, input logic v);
        logic vv;
        vv = v;
        if (g_ut[t] > 0) vv = 1'bz;
        if (t % 2 == 1) N_in[t/2] = vv;
        else            S_in[t/2] = vv;
    endtask

    // track_in = z on every W number that has an upper mux at 1 in the loaded set (call after any change of N_in / S_in)
    task automatic free_wires();
        for (int i = 0; i < n_on; i++)
            if (on_row[i] < U) set_enter(on_t[i], 1'bz);
    endtask

    task automatic zero_inputs();
        N_in          = '0;
        S_in          = '0;
        W_input_logic = '0;
        free_wires();
    endtask

    // first W number >= from where the row has a mux, -1 if none
    function automatic int next_tap(input int row, input int from);
        int res;
        res = -1;
        for (int t = from; t < WT; t++)
            if (res < 0 && mt[row*WT + t]) res = t;
        next_tap = res;
    endfunction

    // random inputs (all of them)
    task automatic rand_inputs();
        logic [127:0] r128;
        r128[31:0]   = $urandom;
        r128[63:32]  = $urandom;
        r128[95:64]  = $urandom;
        r128[127:96] = $urandom;
        N_in = r128[W-1:0];
        r128[31:0]   = $urandom;
        r128[63:32]  = $urandom;
        r128[95:64]  = $urandom;
        r128[127:96] = $urandom;
        S_in = r128[W-1:0];
        r128[31:0]   = $urandom;
        r128[63:32]  = $urandom;
        r128[95:64]  = $urandom;
        r128[127:96] = $urandom;
        W_input_logic = r128[U-1:0];
        free_wires();
    endtask

    // ---------------------------------------------------------------- the select set (muxes at 1)
    task automatic add_on(input int row, input int t);
        on_row[n_on] = row;
        on_t[n_on]   = t;
        n_on++;
        if (row < U) begin
            g_ur[row]++;
            g_ut[t]++;
        end else begin
            g_lr[row - U]++;
            g_lt[t]++;
        end
    endtask

    task automatic clear_on();
        int row, t;
        for (int i = 0; i < n_on; i++) begin
            row = on_row[i];
            t   = on_t[i];
            if (row < U) begin
                g_ur[row] = 0;
                g_ut[t]   = 0;
            end else begin
                g_lr[row - U] = 0;
                g_lt[t]       = 0;
            end
        end
        n_on = 0;
        n_rt = 0;
        for (int t2 = 0; t2 < WT; t2++) occ[t2] = 1'b0;
    endtask

    // load the select set into the latches (everything else 0)
    task automatic apply_sel();
        int row, t, idx;
        select_N2S = '0;
        select_S2N = '0;
        for (int i = 0; i < n_on; i++) begin
            row = on_row[i];
            t   = on_t[i];
            idx = row*W + t/2;
            if (t % 2 == 1) select_N2S[idx] = 1'b1;
            else            select_S2N[idx] = 1'b1;
        end
        pulse();
    endtask

    // ---------------------------------------------------------------- check_legal (the testbench's own rule checker)
    // rule = first broken rule 1..4, 0 = legal. viol_cnt[n] = how many violations of rule n were found.
    task automatic check_legal(output int rule);
        int row, t, v1, v2, v3, v4;
        for (int i = 0; i < U; i++)  c_ur[i] = 0;
        for (int i = 0; i < L; i++)  c_lr[i] = 0;
        for (int i = 0; i < WT; i++) begin
            c_ut[i] = 0;
            c_lt[i] = 0;
        end
        for (int i = 0; i < n_on; i++) begin
            row = on_row[i];
            t   = on_t[i];
            if (row < U) begin
                c_ur[row]++;
                c_ut[t]++;
            end else begin
                c_lr[row - U]++;
                c_lt[t]++;
            end
        end
        v1 = 0; v2 = 0; v3 = 0; v4 = 0;
        for (int i = 0; i < U; i++)  if (c_ur[i] > 1) v1++;
        for (int i = 0; i < L; i++)  if (c_lr[i] > 1) v3++;
        for (int i = 0; i < WT; i++) begin
            if (c_ut[i] > 1) v2++;
            if (c_ut[i] > 0 && occ[i]) v2++;
            if (c_lt[i] > 1) v4++;
        end
        viol_cnt[1] = v1;
        viol_cnt[2] = v2;
        viol_cnt[3] = v3;
        viol_cnt[4] = v4;
        rule = 0;
        if (v4 > 0) rule = 4;
        if (v3 > 0) rule = 3;
        if (v2 > 0) rule = 2;
        if (v1 > 0) rule = 1;
    endtask

    // ---------------------------------------------------------------- behaviour model G
    // Uses only the select set (on_row/on_t) and the values driven on the inputs.
    //   wire(t) = the common value of all writers: track_in(t) (unless it is z) and the pin W_input_logic[r] of every upper
    //             mux r at 1 on t; no writer = z; writers with different values = x.
    //   every lower mux reads wire(t) (both blocks); lower row k = value of the last lower mux at 1 in W order, z if none.
    //   exit of W number t = wire(t).
    task automatic model_g();
        int row, t, k, c;
        logic pin;
        for (int i = 0; i < WT; i++) begin
            // writer 1: track_in (the switch box output), unless it is z
            if (i % 2 == 1) pin = N_in[i/2];
            else            pin = S_in[i/2];
            if (pin === 1'bz) begin
                mw_up[i] = 0;
                mw_rd[i] = 1'bz;
            end else begin
                mw_up[i] = 1;
                mw_rd[i] = pin;
            end
        end
        for (int i = 0; i < L; i++)  mw_lt[i] = -1;
        for (int i = 0; i < n_on; i++) begin
            row = on_row[i];
            t   = on_t[i];
            if (row < U) begin
                pin = W_input_logic[row];
                if (mw_up[t] == 0)       mw_rd[t] = pin;          // first upper mux at 1 on this W number
                else if (mw_rd[t] !== pin) mw_rd[t] = 1'bx;       // second one with another pin value
                mw_up[t]++;
            end else begin
                k = row - U;
                if (t > mw_lt[k]) mw_lt[k] = t;                   // later W number wins
            end
        end
        for (t = 0; t < WT; t++) begin
            c = t / 2;
            if (t % 2 == 1) exp_S[c] = mw_rd[t];
            else            exp_N[c] = mw_rd[t];
        end
        for (k = 0; k < L; k++) begin
            if (mw_lt[k] >= 0) exp_E[k] = mw_rd[mw_lt[k]];
            else               exp_E[k] = 1'bz;
        end
    endtask

    // compare ALL outputs with model G; nbad = number of wrong bits (up to 5 are listed)
    task automatic cmp_outputs(output int nbad);
        model_g();
        nbad = 0;
        for (int i = 0; i < W; i++) begin
            if (S_out[i] !== exp_S[i]) begin
                nbad++;
                if (nbad <= 5) $display("[%s]   mismatch S_routing_fabric_out[%0d]: expected %b got %b", app_name, i, exp_S[i], S_out[i]);
            end
        end
        for (int i = 0; i < W; i++) begin
            if (N_out[i] !== exp_N[i]) begin
                nbad++;
                if (nbad <= 5) $display("[%s]   mismatch N_routing_fabric_out[%0d]: expected %b got %b", app_name, i, exp_N[i], N_out[i]);
            end
        end
        for (int i = 0; i < L; i++) begin
            if (E_output_logic[i] !== exp_E[i]) begin
                nbad++;
                if (nbad <= 5) $display("[%s]   mismatch E_output_logic[%0d]: expected %b got %b", app_name, i, exp_E[i], E_output_logic[i]);
            end
        end
    endtask

    // ---------------------------------------------------------------- layout: copy the readback nets once
    task automatic build_layout();
        int cnt;
        sm_n = dut.u_n2s.site_map;
        sm_s = dut.u_s2n.site_map;
        for (int i = 0; i < TR*WT; i++) mt[i] = 1'b0;
        for (int row = 0; row < TR; row++) begin
            cnt = 0;
            for (int col = 0; col < W; col++) begin
                if (sm_s[row*W + col] === 1'b1) begin
                    mt[row*WT + 2*col] = 1'b1;
                    cnt++;
                end
                if (sm_n[row*W + col] === 1'b1) begin
                    mt[row*WT + 2*col + 1] = 1'b1;
                    cnt++;
                end
            end
            tap_n[row] = cnt;
        end
        for (int i = 0; i < U; i++)  g_ur[i] = 0;
        for (int i = 0; i < L; i++)  g_lr[i] = 0;
        for (int i = 0; i < WT; i++) begin
            g_ut[i] = 0;
            g_lt[i] = 0;
            occ[i]  = 1'b0;
        end
        n_on = 0;
        n_rt = 0;
    endtask

    // signature of a row group (0 = upper, 1 = lower), as defined in the spec
    task automatic signature(input int group, output logic [31:0] h);
        logic [31:0] term;
        int nrow, base, t0, shift;
        h = 32'd0;
        if (group == 0) begin
            nrow  = U;
            base  = 0;
            shift = 0;
        end else begin
            nrow  = L;
            base  = U;
            shift = LSH;
        end
        for (int k = 0; k < nrow; k++) begin
            for (int i = 0; i < WT; i++) tb_row[i] = 1'b0;
            for (int t = 0; t < WT; t++) begin
                if (mt[(base + k)*WT + t]) begin
                    t0 = ((t + OVF*k - shift) % WT + WT) % WT;
                    tb_row[t0] = 1'b1;
                end
            end
            for (int i = 0; i < WT; i++) begin
                if (tb_row[i]) begin
                    term = k*WT + i + 1;
                    h = h*31 + term;
                end
            end
        end
    endtask

    // ================================================================= S1 placement
    task automatic s1_placement();
        logic [31:0] hu, hl;
        int bad, tot, diffs, any_t;
        signature(0, hu);
        chk_u32("S1 upper tap-table signature equals golden", G_UP, hu);
        signature(1, hl);
        chk_u32("S1 lower tap-table signature equals golden", G_LOW, hl);

        bad = 0;
        for (int r = 0; r < U; r++) begin
            if (tap_n[r] != TAPS_UP) begin
                bad++;
                if (bad <= 10) begin
                    errors++;
                    $display("[%s] FAIL S1 detail upper row %0d: expected %0d taps got %0d", app_name, r, TAPS_UP, tap_n[r]);
                end
            end
        end
        chk_int("S1 every upper row has the golden number of taps (rows with a wrong count)", 0, bad);

        bad = 0;
        for (int k = 0; k < L; k++) begin
            if (tap_n[U + k] != TAPS_LOW) begin
                bad++;
                if (bad <= 10) begin
                    errors++;
                    $display("[%s] FAIL S1 detail lower row %0d: expected %0d taps got %0d", app_name, k, TAPS_LOW, tap_n[U + k]);
                end
            end
        end
        chk_int("S1 every lower row has the golden number of taps (rows with a wrong count)", 0, bad);

        tot = 0;
        for (int r = 0; r < TR; r++) tot = tot + tap_n[r];
        chk_int("S1 total number of muxes in both blocks", G_MUX, tot);

        bad = 0;
        for (int t = 0; t < WT; t++) begin
            any_t = 0;
            for (int r = 0; r < TR; r++) if (mt[r*WT + t]) any_t = 1;
            if (any_t == 0) begin
                bad++;
                if (bad <= 10) begin
                    errors++;
                    $display("[%s] FAIL S1 detail W number %0d has no mux", app_name, t);
                end
            end
        end
        chk_int("S1 every W number has at least one mux (W numbers without a mux)", 0, bad);

        diffs = 0;
        for (int i = 0; i < TR*W; i++)
            if ((sm_n[i] === 1'b1) != (sm_s[i] === 1'b1)) diffs++;
        if (VARIANT != 3) begin
            chk_int("S1 u_n2s and u_s2n site_map columns are equal (differing positions)", 0, diffs);
        end else begin
            if (diffs > 0) chk_int("S1 u_n2s and u_s2n site_map differ somewhere (1 = yes)", 1, 1);
            else           chk_int("S1 u_n2s and u_s2n site_map differ somewhere (1 = yes)", 1, 0);
        end
    endtask

    // ================================================================= S2 latches
    task automatic s2_latches();
        logic [TR*W-1:0] ld_n, ld_s;
        logic got, expv;
        int bad, idx;
        // all 0
        zero_inputs();
        clear_on();
        apply_sel();
        st_n = dut.u_n2s.sel_state;
        st_s = dut.u_s2n.sel_state;
        bad = 0;
        for (int row = 0; row < TR; row++) begin
            for (int t = 0; t < WT; t++) begin
                if (mt[row*WT + t]) begin
                    idx = row*W + t/2;
                    if (t % 2 == 1) got = st_n[idx];
                    else            got = st_s[idx];
                    if (got !== 1'b0) begin
                        bad++;
                        if (bad <= 10) begin
                            errors++;
                            $display("[%s] FAIL S2 detail mux (row %0d, W %0d) after loading 0: got %b", app_name, row, t, got);
                        end
                    end
                end
            end
        end
        chk_int("S2 load all 0: muxes whose latch is not 0", 0, bad);
        draw_state(0, 0);

        // random bits
        select_N2S = '0;
        select_S2N = '0;
        for (int row = 0; row < TR; row++) begin
            for (int t = 0; t < WT; t++) begin
                if (mt[row*WT + t]) begin
                    idx = row*W + t/2;
                    if (rnd(2) == 1) begin
                        if (t % 2 == 1) select_N2S[idx] = 1'b1;
                        else            select_S2N[idx] = 1'b1;
                    end
                end
            end
        end
        ld_n = select_N2S;
        ld_s = select_S2N;
        pulse();
        $display("[%s] NOTE S2: the CB FATAL lines above are expected (random latch bits, not a route set)", app_name);
        st_n = dut.u_n2s.sel_state;
        st_s = dut.u_s2n.sel_state;
        bad = 0;
        for (int row = 0; row < TR; row++) begin
            for (int t = 0; t < WT; t++) begin
                if (mt[row*WT + t]) begin
                    idx = row*W + t/2;
                    if (t % 2 == 1) begin
                        got  = st_n[idx];
                        expv = ld_n[idx];
                    end else begin
                        got  = st_s[idx];
                        expv = ld_s[idx];
                    end
                    if (got !== expv) begin
                        bad++;
                        if (bad <= 10) begin
                            errors++;
                            $display("[%s] FAIL S2 detail mux (row %0d, W %0d) random load: expected %b got %b", app_name, row, t, expv, got);
                        end
                    end
                end
            end
        end
        chk_int("S2 load random bits: muxes whose latch differs from the loaded bit", 0, bad);

        // change select with cfg_flag = 0: latches must hold
        select_N2S = ~select_N2S;
        select_S2N = ~select_S2N;
        #1;
        #1;
        st_n = dut.u_n2s.sel_state;
        st_s = dut.u_s2n.sel_state;
        bad = 0;
        for (int row = 0; row < TR; row++) begin
            for (int t = 0; t < WT; t++) begin
                if (mt[row*WT + t]) begin
                    idx = row*W + t/2;
                    if (t % 2 == 1) begin
                        got  = st_n[idx];
                        expv = ld_n[idx];
                    end else begin
                        got  = st_s[idx];
                        expv = ld_s[idx];
                    end
                    if (got !== expv) begin
                        bad++;
                        if (bad <= 10) begin
                            errors++;
                            $display("[%s] FAIL S2 detail mux (row %0d, W %0d) select inverted, cfg_flag 0: expected %b got %b", app_name, row, t, expv, got);
                        end
                    end
                end
            end
        end
        chk_int("S2 select inverted with cfg_flag 0: muxes whose latch changed", 0, bad);
        // leave the device in a known state
        clear_on();
        apply_sel();
    endtask

    // ================================================================= S3 pass-through
    task automatic s3_passthrough();
        int bad;
        clear_on();
        apply_sel();
        for (int v = 0; v < 4; v++) begin
            rand_inputs();
            #1;
            bad = 0;
            if (S_out !== N_in) bad++;
            if (N_out !== S_in) bad++;
            if (E_output_logic !== zzL) bad++;
            chk_n("S3 all selects 0, random vector: outputs wrong (S_out=N_in, N_out=S_in, E_out=z), vector", v, 0, bad);
        end
        zero_inputs();
    endtask

    // ================================================================= S5 directed
    // first W number of the given parity that has an upper and a lower mux; rr = first upper row, kk = first lower row
    task automatic find_through(input int par, output int tt, output int rr, output int kk);
        int r0, k0;
        tt = -1; rr = -1; kk = -1;
        for (int t = par; t < WT; t = t + 2) begin
            if (tt < 0) begin
                r0 = -1;
                k0 = -1;
                for (int i = 0; i < U; i++) if (r0 < 0 && mt[i*WT + t]) r0 = i;
                for (int i = 0; i < L; i++) if (k0 < 0 && mt[(U + i)*WT + t]) k0 = i;
                if (r0 >= 0 && k0 >= 0) begin
                    tt = t;
                    rr = r0;
                    kk = k0;
                end
            end
        end
    endtask

    task automatic s5_directed();
        int t, r, k, c, t1, t2, rule, nbad;
        logic dv;

        // ---- a. through route on an odd W number
        find_through(1, t, r, k);
        if (t < 0) begin
            chk_int("S5a an odd W number with an upper and a lower mux exists (1 = yes)", 1, 0);
        end else begin
            c = t / 2;
            clear_on();
            dz_start();
            add_on(r, t);
            add_on(U + k, t);
            rt_add(3, t, r, k);
            apply_sel();
            for (int d = 0; d < 2; d++) begin
                dv = (d == 1);
                zero_inputs();
                W_input_logic[r] = dv;
                #1;
                chk3("S5a through route (odd W): E_output_logic[k] equals W_input_logic[r]", r, k, t, dv, E_output_logic[k]);
                chk3("S5a through route (odd W): exit line equals W_input_logic[r]", r, k, t, dv, exit_val(t));
                cmp_outputs(nbad);
                chk_n("S5a through route, model G, all outputs, d =", d, 0, nbad);
                // T1a: sent / received / expected lines and the picture record (expected = the value written at W_input_logic[r])
                rt_sent[0] = dv;
                rt_recv[0] = E_output_logic[k];
                rt_exp[0]  = dv;
                t1_line("T1a through route (odd W): E_output_logic[k] equals W_input_logic[r]", r, k, t, dv, E_output_logic[k], dv);
                t1_line("T1a through route (odd W): exit line (S_routing_fabric_out) equals W_input_logic[r]", r, k, t, dv, exit_val(t), dv);
                dz_rec();
            end
            dz_draw(0, "T1a through route, odd W number: W_input_logic -> upper mux -> lower mux -> E_output_logic");
        end

        // ---- b. even W number: the lower mux reads the line after the upper write (model G)
        find_through(0, t, r, k);
        if (t < 0) begin
            chk_int("S5b an even W number with an upper and a lower mux exists (1 = yes)", 1, 0);
        end else begin
            c = t / 2;
            clear_on();
            dz_start();
            add_on(r, t);
            add_on(U + k, t);
            rt_add(3, t, r, k);
            rt_add(1, t, r, -1);
            apply_sel();
            zero_inputs();
            set_enter(t, 1'b1);                  // the switch box is off here: track_in stays z
            W_input_logic[r] = 1'b0;
            #1;
            chk3("S5b even W: E_output_logic[k] equals W_input_logic[r] (0)", r, k, t, 1'b0, E_output_logic[k]);
            chk3("S5b even W: N_routing_fabric_out equals W_input_logic[r] (0)", r, k, t, 1'b0, N_out[c]);
            cmp_outputs(nbad);
            chk_n("S5b even W, model G, all outputs, case", 1, 0, nbad);
            t1b_case(r, k, t, 1'b0);
            set_enter(t, 1'b0);
            W_input_logic[r] = 1'b1;
            #1;
            chk3("S5b even W: E_output_logic[k] equals W_input_logic[r] (1)", r, k, t, 1'b1, E_output_logic[k]);
            chk3("S5b even W: N_routing_fabric_out equals W_input_logic[r] (1)", r, k, t, 1'b1, N_out[c]);
            cmp_outputs(nbad);
            chk_n("S5b even W, model G, all outputs, case", 2, 0, nbad);
            t1b_case(r, k, t, 1'b1);
            dz_draw(1, "T1b even W number: the lower mux reads the written line (W_input_logic; the switch box is off)");
        end

        // ---- c. no contact: row k has no mux on W number t2
        k  = 0;
        t2 = -1;
        for (int i = 0; i < WT; i++) if (t2 < 0 && !mt[(U + k)*WT + i]) t2 = i;
        t1 = next_tap(U + k, 0);
        if (t2 < 0 || t1 < 0) begin
            chk_int("S5c a lower row with a mux and a W number without a mux exists (1 = yes)", 1, 0);
        end else begin
            clear_on();
            add_on(U + k, t1);
            apply_sel();
            zero_inputs();
            set_enter(t2, 1'b1);
            #1;
            chk3("S5c no contact: E_output_logic[k] stays 0 (1 driven on a W number where the row has no mux)", -1, k, t2, 1'b0, E_output_logic[k]);
            cmp_outputs(nbad);
            chk_n("S5c no contact, model G, all outputs, case", 1, 0, nbad);
        end

        // ---- T1c: three routes at once, no interference
        t1c_three_routes();

        // ---- d. clash B: two lower muxes of one row at 1, the later W number wins
        k  = 0;
        t1 = next_tap(U + k, 0);
        t2 = next_tap(U + k, t1 + 1);
        if (t1 < 0 || t2 < 0) begin
            chk_int("S5d a lower row with two muxes exists (1 = yes)", 1, 0);
        end else begin
            clear_on();
            dz_start();
            dz_note = 1;
            add_on(U + k, t1);
            add_on(U + k, t2);
            rt_add(2, t1, -1, k);
            rt_add(2, t2, -1, k);
            dz_lost[0] = 1;
            apply_sel();
            clash_note(3);
            zero_inputs();
            set_enter(t1, 1'b1);
            set_enter(t2, 1'b0);
            #1;
            chk3("S5d clash B: entering t1=1, t2=0 -> E_output_logic[k] = 0 (later wins), W = t1", -1, k, t1, 1'b0, E_output_logic[k]);
            cmp_outputs(nbad);
            chk_n("S5d clash B, model G, all outputs, case", 1, 0, nbad);
            t1d_case(k, t1, t2, 1'b0);
            set_enter(t1, 1'b0);
            set_enter(t2, 1'b1);
            #1;
            chk3("S5d clash B: entering t1=0, t2=1 -> E_output_logic[k] = 1 (later wins), W = t2", -1, k, t2, 1'b1, E_output_logic[k]);
            cmp_outputs(nbad);
            chk_n("S5d clash B, model G, all outputs, case", 2, 0, nbad);
            t1d_case(k, t1, t2, 1'b1);
            check_legal(rule);
            chk_int("S5d clash B: check_legal returns rule 3", 3, rule);
            chk_int("T1d clash: check_legal reports rule 3 (the picture shows the result)", 3, rule);
            dz_draw(3, "T1d clash: two lower muxes at 1 in one lower row, the later W number wins");
        end

        // ---- T1e: upper muxes to north and south
        t1e_upper_ns();
        // ---- one directed clash case per rule: rule 1 (t1i), rule 2 (T1f), rule 3 (S5d / T1d above), rule 4 (T1g); T1h far-end routes
        t1i_upper_row_clash();
        t1f_upper_clash();
        t1g_two_lower();
        t1h_far_end();
        t1j_switch_box_short();
        // ---- T4 latch hold with live data
        t4_latch_hold();
        zero_inputs();
        clear_on();
        apply_sel();
    endtask

    // ================================================================= generators for legal sets and violations
    // a small legal set: two upper rows, two lower rows, one occupied W number
    task automatic build_base();
        int t;
        clear_on();
        for (int r = 0; r < 2; r++) begin
            t = -1;
            for (int i = 0; i < WT; i++) if (t < 0 && mt[r*WT + i] && g_ut[i] == 0 && !occ[i]) t = i;
            if (t >= 0) add_on(r, t);
        end
        for (int k = 0; k < 2; k++) begin
            t = -1;
            for (int i = 0; i < WT; i++) if (t < 0 && mt[(U + k)*WT + i] && g_lt[i] == 0) t = i;
            if (t >= 0) add_on(U + k, t);
        end
        t = -1;
        for (int i = 0; i < WT; i++) if (t < 0 && g_ut[i] == 0) t = i;
        if (t >= 0) occ[t] = 1'b1;
    endtask

    // add entries that break exactly the given rule (the set stays otherwise legal); ok = 1 if it could be built
    task automatic add_violation(input int rule, output bit ok);
        int attempt, r, k, t, s, j, found, need, ra, rb, ta, tb, rs;
        ok = 1'b0;
        if (rule == 1) begin
            attempt = 0;
            while (!ok && attempt < 100) begin
                attempt++;
                r    = rnd(U);
                need = 2 - g_ur[r];
                found = 0; ta = -1; tb = -1;
                s = rnd(WT);
                for (j = 0; j < WT; j++) begin
                    t = (s + j) % WT;
                    if (mt[r*WT + t] && g_ut[t] == 0 && !occ[t]) begin
                        if (found == 0)      ta = t;
                        else if (found == 1) tb = t;
                        found++;
                    end
                end
                if (need >= 1 && found >= need) begin
                    add_on(r, ta);
                    if (need == 2) add_on(r, tb);
                    ok = 1'b1;
                end
            end
        end else if (rule == 2) begin
            s  = rnd(WT);
            rs = rnd(U);
            for (j = 0; j < WT; j++) begin
                if (!ok) begin
                    t  = (s + j) % WT;
                    ra = -1; rb = -1;
                    for (int i = 0; i < U; i++) begin
                        r = (rs + i) % U;
                        if (g_ur[r] == 0 && mt[r*WT + t]) begin
                            if (ra < 0)      ra = r;
                            else if (rb < 0) rb = r;
                        end
                    end
                    if (g_ut[t] > 0 || occ[t]) need = 1;
                    else                       need = 2;
                    if (ra >= 0 && (need == 1 || rb >= 0)) begin
                        add_on(ra, t);
                        if (need == 2) add_on(rb, t);
                        ok = 1'b1;
                    end
                end
            end
        end else if (rule == 3) begin
            attempt = 0;
            while (!ok && attempt < 100) begin
                attempt++;
                k    = rnd(L);
                need = 2 - g_lr[k];
                found = 0; ta = -1; tb = -1;
                s = rnd(WT);
                for (j = 0; j < WT; j++) begin
                    t = (s + j) % WT;
                    if (mt[(U + k)*WT + t] && g_lt[t] == 0) begin
                        if (found == 0)      ta = t;
                        else if (found == 1) tb = t;
                        found++;
                    end
                end
                if (need >= 1 && found >= need) begin
                    add_on(U + k, ta);
                    if (need == 2) add_on(U + k, tb);
                    ok = 1'b1;
                end
            end
        end else begin
            s  = rnd(WT);
            rs = rnd(L);
            for (j = 0; j < WT; j++) begin
                if (!ok) begin
                    t  = (s + j) % WT;
                    ra = -1; rb = -1;
                    for (int i = 0; i < L; i++) begin
                        k = (rs + i) % L;
                        if (g_lr[k] == 0 && mt[(U + k)*WT + t]) begin
                            if (ra < 0)      ra = k;
                            else if (rb < 0) rb = k;
                        end
                    end
                    if (g_lt[t] > 0) need = 1;
                    else             need = 2;
                    if (ra >= 0 && (need == 1 || rb >= 0)) begin
                        add_on(U + ra, t);
                        if (need == 2) add_on(U + rb, t);
                        ok = 1'b1;
                    end
                end
            end
        end
    endtask

    task automatic s6_selftest();
        int rule;
        bit ok;
        build_base();
        check_legal(rule);
        chk_int("S6 check_legal: legal set returns 0", 0, rule);
        for (int rl = 1; rl <= 4; rl++) begin
            build_base();
            add_violation(rl, ok);
            if (!ok) begin
                chk_n("S6 could build a set that breaks rule (1 = yes)", rl, 1, 0);
            end else begin
                check_legal(rule);
                chk_n("S6 check_legal: set that breaks only rule", rl, rl, rule);
            end
        end
        clear_on();
    endtask

    // ================================================================= S7 random constrained verification
    task automatic rt_add(input int kind, input int t, input int ru, input int rl);
        rt_kind[n_rt] = kind;
        rt_t[n_rt]    = t;
        rt_ru[n_rt]   = ru;
        rt_rl[n_rt]   = rl;
        n_rt++;
    endtask

    task automatic kname(input int fd, input int kind);
        if (kind == 0)      $fwrite(fd, "fabric");
        else if (kind == 1) $fwrite(fd, "upper");
        else if (kind == 2) $fwrite(fd, "lower");
        else                $fwrite(fd, "through");
    endtask

    task automatic path_text(input int fd, input int i);
        int t, c, kd;
        t  = rt_t[i];
        c  = t / 2;
        kd = rt_kind[i];
        if (kd == 0) begin
            if (t % 2 == 1) $fwrite(fd, "N_routing_fabric_in[%0d] -> W %0d -> S_routing_fabric_out[%0d]", c, t, c);
            else            $fwrite(fd, "S_routing_fabric_in[%0d] -> W %0d -> N_routing_fabric_out[%0d]", c, t, c);
        end else if (kd == 1) begin
            if (t % 2 == 1) $fwrite(fd, "W_input_logic[%0d] -> W %0d -> S_routing_fabric_out[%0d]", rt_ru[i], t, c);
            else            $fwrite(fd, "W_input_logic[%0d] -> W %0d -> N_routing_fabric_out[%0d]", rt_ru[i], t, c);
        end else if (kd == 2) begin
            if (t % 2 == 1) $fwrite(fd, "N_routing_fabric_in[%0d] -> W %0d -> E_output_logic[%0d]", c, t, rt_rl[i]);
            else            $fwrite(fd, "S_routing_fabric_in[%0d] -> W %0d -> E_output_logic[%0d]", c, t, rt_rl[i]);
        end else begin
            $fwrite(fd, "W_input_logic[%0d] -> W %0d -> E_output_logic[%0d]", rt_ru[i], t, rt_rl[i]);
        end
    endtask

    // sent / received / expected of every route, for the vector now on the inputs (model_g must have run)
    task automatic fill_routes();
        int t, c, kd;
        for (int i = 0; i < n_rt; i++) begin
            t  = rt_t[i];
            c  = t / 2;
            kd = rt_kind[i];
            if (kd == 0) begin
                rt_sent[i] = ent_val(t);
                rt_recv[i] = exit_val(t);
                if (t % 2 == 1) rt_exp[i] = exp_S[c];
                else            rt_exp[i] = exp_N[c];
            end else if (kd == 1) begin
                rt_sent[i] = W_input_logic[rt_ru[i]];
                rt_recv[i] = exit_val(t);
                if (t % 2 == 1) rt_exp[i] = exp_S[c];
                else            rt_exp[i] = exp_N[c];
            end else if (kd == 2) begin
                rt_sent[i] = ent_val(t);
                rt_recv[i] = E_output_logic[rt_rl[i]];
                rt_exp[i]  = exp_E[rt_rl[i]];
            end else begin
                rt_sent[i] = W_input_logic[rt_ru[i]];
                rt_recv[i] = E_output_logic[rt_rl[i]];
                rt_exp[i]  = exp_E[rt_rl[i]];
            end
        end
    endtask

    task automatic print_routes(input int setn);
        string res;
        $display("[%s] S7 route table of set %0d (first vector): route, kind, path, sent, received, expected", app_name, setn);
        for (int i = 0; i < n_rt; i++) begin
            if (rt_recv[i] === rt_exp[i]) res = "ok";
            else                          res = "bad";
            $fwrite(1, "[%s]   route %0d  ", app_name, i + 1);
            kname(1, rt_kind[i]);
            $fwrite(1, "  ");
            path_text(1, i);
            $fwrite(1, "  sent %b received %b expected %b %s\n", rt_sent[i], rt_recv[i], rt_exp[i], res);
        end
    endtask

    task automatic write_routes_csv(input int fdr, input int setn);
        string res;
        for (int i = 0; i < n_rt; i++) begin
            if (rt_recv[i] === rt_exp[i]) res = "PASS";
            else                          res = "FAIL";
            $fwrite(fdr, "%0d,%0d,", setn, i + 1);
            kname(fdr, rt_kind[i]);
            $fwrite(fdr, ",%0d,%0d,%0d,%b,%b,%b,%s\n", rt_t[i], rt_ru[i], rt_rl[i], rt_sent[i], rt_recv[i], rt_exp[i], res);
        end
    endtask

    // ================================================================= T2 coverage-driven legal sets
    // a mux has been covered when it was at 1 on a route that delivered both 0 and 1 correctly
    function automatic bit unc(input int row, input int t);
        unc = (cov[row*WT + t] != 2'b11);
    endfunction

    // may an upper route use the mux (r, t)?  (independent routes: on no W number may a lower mux at 1 read a line an upper mux writes)
    function automatic bit up_ok(input int r, input int t);
        up_ok = (mt[r*WT + t] && g_ur[r] == 0 && g_ut[t] == 0 && !occ[t] && g_lt[t] == 0);
    endfunction

    function automatic bit lo_ok(input int k, input int t);
        lo_ok = (mt[(U + k)*WT + t] && g_lr[k] == 0 && g_lt[t] == 0 && g_ut[t] == 0);
    endfunction

    task automatic t2_init();
        int n;
        tot_up = 0;
        tot_lo = 0;
        cov_up = 0;
        cov_lo = 0;
        cov_sets = 0;
        for (int i = 0; i < 4; i++) kc_all[i] = 0;
        for (int i = 0; i < TR*WT; i++) cov[i] = 2'b00;
        for (int row = 0; row < TR; row++) begin
            n = 0;
            for (int t = 0; t < WT; t++) begin
                if (mt[row*WT + t]) begin
                    if (n < MAXTAP) tap_tab[row*MAXTAP + n] = t;
                    n++;
                end
            end
            if (n < MAXTAP) tap_c[row] = n;
            else            tap_c[row] = MAXTAP;
            if (row < U) tot_up = tot_up + n;
            else         tot_lo = tot_lo + n;
        end
    endtask

    // upper routes: one per free upper row, a tap that is legal (and, if only_new, not covered yet)
    task automatic t2_upper(input bit only_new);
        int r0, p0, r, t;
        bit placed;
        r0 = rnd(U);
        for (int i = 0; i < U; i++) begin
            r = (r0 + i) % U;
            if (g_ur[r] == 0 && tap_c[r] > 0) begin
                p0     = rnd(tap_c[r]);
                placed = 1'b0;
                for (int j = 0; j < tap_c[r]; j++) begin
                    if (!placed) begin
                        t = tap_tab[r*MAXTAP + (p0 + j) % tap_c[r]];
                        if (up_ok(r, t) && (!only_new || unc(r, t))) begin
                            add_on(r, t);
                            rt_add(1, t, r, -1);
                            placed = 1'b1;
                        end
                    end
                end
            end
        end
    endtask

    task automatic t2_lower(input bit only_new);
        int k0, p0, k, t;
        bit placed;
        k0 = rnd(L);
        for (int i = 0; i < L; i++) begin
            k = (k0 + i) % L;
            if (g_lr[k] == 0 && tap_c[U + k] > 0) begin
                p0     = rnd(tap_c[U + k]);
                placed = 1'b0;
                for (int j = 0; j < tap_c[U + k]; j++) begin
                    if (!placed) begin
                        t = tap_tab[(U + k)*MAXTAP + (p0 + j) % tap_c[U + k]];
                        if (lo_ok(k, t) && (!only_new || unc(U + k, t))) begin
                            add_on(U + k, t);
                            rt_add(2, t, -1, k);
                            placed = 1'b1;
                        end
                    end
                end
            end
        end
    endtask

    // through routes on any W number (upper mux + lower mux of the same W number); at most maxn of them
    task automatic t2_through(input bit only_new, input int maxn);
        int t0, t, rs, ks, r, k, ra, ra_n, ka, ka_n, made;
        made = 0;
        t0   = rnd(WT);
        for (int i = 0; i < WT; i++) begin
            t = (t0 + i) % WT;
            if (made < maxn && g_ut[t] == 0 && g_lt[t] == 0 && !occ[t]) begin
                rs = rnd(U);
                ks = rnd(L);
                ra = -1; ra_n = -1; ka = -1; ka_n = -1;
                for (int j = 0; j < U; j++) begin
                    r = (rs + j) % U;
                    if (g_ur[r] == 0 && mt[r*WT + t]) begin
                        if (unc(r, t)) begin
                            if (ra_n < 0) ra_n = r;
                        end else begin
                            if (ra < 0) ra = r;
                        end
                    end
                end
                for (int j = 0; j < L; j++) begin
                    k = (ks + j) % L;
                    if (g_lr[k] == 0 && mt[(U + k)*WT + t]) begin
                        if (unc(U + k, t)) begin
                            if (ka_n < 0) ka_n = k;
                        end else begin
                            if (ka < 0) ka = k;
                        end
                    end
                end
                if (ra_n >= 0) ra = ra_n;
                if (ka_n >= 0) ka = ka_n;
                if (ra >= 0 && ka >= 0 && (!only_new || ra_n >= 0 || ka_n >= 0)) begin
                    add_on(ra, t);
                    add_on(U + ka, t);
                    rt_add(3, t, ra, ka);
                    made++;
                end
            end
        end
    endtask

    // fabric routes: lines that nothing touches
    task automatic t2_fabric(input int n);
        int t, made;
        made = 0;
        for (int i = 0; i < 80; i++) begin
            t = rnd(WT);
            if (made < n && g_ut[t] == 0 && g_lt[t] == 0 && !occ[t]) begin
                occ[t] = 1'b1;
                rt_add(0, t, -1, -1);
                made++;
            end
        end
    endtask

    // one set: new muxes first, then everything else that still fits
    task automatic t2_build_set();
        clear_on();
        t2_through(1'b1, 12);
        t2_upper(1'b1);
        t2_lower(1'b1);
        t2_through(1'b0, 6);
        t2_upper(1'b0);
        t2_lower(1'b0);
        t2_fabric(3 + rnd(4));
    endtask

    task automatic t2_bit(input int row, input int t, input logic v);
        int idx;
        logic [1:0] old, nv;
        idx = row*WT + t;
        old = cov[idx];
        nv  = old;
        if (v) nv[1] = 1'b1;
        else   nv[0] = 1'b1;
        cov[idx] = nv;
        if (old != 2'b11 && nv == 2'b11) begin
            if (row < U) cov_up++;
            else         cov_lo++;
        end
    endtask

    // after a vector: every route that delivered its value correctly marks its muxes with the value it carried
    task automatic t2_mark();
        for (int i = 0; i < n_rt; i++) begin
            if (rt_recv[i] === rt_sent[i] && (rt_sent[i] === 1'b0 || rt_sent[i] === 1'b1)) begin
                if (rt_kind[i] == 1 || rt_kind[i] == 3) t2_bit(rt_ru[i], rt_t[i], rt_sent[i]);
                if (rt_kind[i] == 2 || rt_kind[i] == 3) t2_bit(U + rt_rl[i], rt_t[i], rt_sent[i]);
            end
        end
    endtask

    // cb_coverage_<app>.svg: green = carried 0 and 1, yellow = only one value, red = never on a route
    task automatic draw_coverage();
        int fds, hpx, ly, pu, pl;
        reg [8*256-1:0] name_s;
        string fillc;
        logic [1:0] cv;
        $sformat(name_s, "%scb_coverage_%s.svg", out_dir, app_name);
        fds = $fopen(name_s, "w");
        if (fds == 0) begin
            $display("[%s] cannot write cb_coverage_%s.svg (does the folder out_dir exist?)", app_name, app_name);
        end else begin
            pu  = (cov_up*1000) / tot_up;
            pl  = (cov_lo*1000) / tot_lo;
            hpx = Y0 + TR*CELL + 44;
            ly  = Y0 + TR*CELL + 18;
            svg_head(fds, hpx);
            $fwrite(fds, "<text x='10' y='12' font-family='monospace' font-size='12'>%s: coverage after %0d sets: upper muxes %0d of %0d (%0d.%0d %%), lower muxes %0d of %0d (%0d.%0d %%)</text>\n",
                    app_name, cov_sets, cov_up, tot_up, pu/10, pu%10, cov_lo, tot_lo, pl/10, pl%10);
            svg_labels(fds);
            for (int r = 0; r < TR; r++) begin
                for (int t = 0; t < WT; t++) begin
                    if (mt[r*WT + t]) begin
                        cv = cov[r*WT + t];
                        if (cv == 2'b11)      fillc = "#2ca02c";
                        else if (cv == 2'b00) fillc = "#ff0000";
                        else                  fillc = "#ffd700";
                        $fwrite(fds, "<rect x='%0d' y='%0d' width='%0d' height='%0d' fill='%s'/>\n", X0 + t*CELL, Y0 + r*CELL, CELL - 1, CELL - 1, fillc);
                    end
                end
            end
            $fwrite(fds, "<rect x='10' y='%0d' width='10' height='10' fill='#2ca02c'/><text x='24' y='%0d' font-family='monospace' font-size='11'>carried 0 and 1 on a route (covered)</text>\n", ly, ly + 9);
            $fwrite(fds, "<rect x='300' y='%0d' width='10' height='10' fill='#ffd700'/><text x='314' y='%0d' font-family='monospace' font-size='11'>only one value (0 or 1)</text>\n", ly, ly + 9);
            $fwrite(fds, "<rect x='520' y='%0d' width='10' height='10' fill='#ff0000'/><text x='534' y='%0d' font-family='monospace' font-size='11'>never on a route</text>\n", ly, ly + 9);
            $fwrite(fds, "<text x='10' y='%0d' font-family='monospace' font-size='11'>rows: U = upper muxes (top), L = lower muxes; columns = W numbers 0..%0d</text>\n", ly + 24, WT - 1);
            $fwrite(fds, "</svg>\n");
            $fclose(fds);
        end
    endtask

    task automatic s7_cov_random();
        int fdr, rule, nbad, nrb, setbad, s, pu, pl, firstb;
        bit fin;
        reg [8*256-1:0] name_r;
        t2_init();
        $sformat(name_r, "%smux_test3_routes_%s.csv", out_dir, app_name);
        fdr = $fopen(name_r, "w");
        if (fdr != 0) $fwrite(fdr, "set,route,kind,wnum,row_in,row_out,sent,received,expected,result\n");
        else          $display("[%s] cannot write mux_test3_routes_%s.csv (does the folder out_dir exist?)", app_name, app_name);
        $display("[%s] S7 coverage-driven random sets: seed %0d, at most %0d sets, stop when %0d %% of the upper muxes (%0d) and of the lower muxes (%0d) are covered, then a directed closure up to 100 %%",
                 app_name, seed_base, COV_MAX_SETS, COV_PCT, tot_up, tot_lo);
        s   = 0;
        fin = 1'b0;
        while (!fin && s < COV_MAX_SETS) begin
            s++;
            t2_build_set();
            for (int i = 0; i < 4; i++) kc_set[i] = 0;
            for (int i = 0; i < n_rt; i++) kc_set[rt_kind[i]]++;
            for (int i = 0; i < 4; i++) kc_all[i] = kc_all[i] + kc_set[i];
            check_legal(rule);
            apply_sel();
            if (s <= 3) draw_state(2, s);
            setbad = 0;
            firstb = 1;
            if (rule != 0) begin
                setbad++;
                $display("[%s]   set %0d is not legal for check_legal: rule %0d", app_name, s, rule);
            end
            for (int v = 0; v < 4; v++) begin
                if (v == 1) begin
                    N_in          = ~N_in;       // V2 = ~V1: every route carries both 0 and 1
                    S_in          = ~S_in;
                    W_input_logic = ~W_input_logic;
                    free_wires();                // ~z would be x: track_in stays z where an upper mux writes
                end else begin
                    rand_inputs();
                end
                #1;
                cmp_outputs(nbad);               // (b) no leak: every output bit equals model G
                fill_routes();
                nrb = 0;
                for (int i = 0; i < n_rt; i++) begin
                    if (rt_recv[i] !== rt_sent[i]) begin       // (a) bit travel: output equals the value sent at the source
                        nrb++;
                        if (firstb == 1) begin
                            firstb = 0;
                            $fwrite(1, "[%s]   first bad route: set %0d vector %0d route %0d ", app_name, s, v + 1, i + 1);
                            kname(1, rt_kind[i]);
                            $fwrite(1, " ");
                            path_text(1, i);
                            $fwrite(1, ": sent %b expected %b got %b\n", rt_sent[i], rt_sent[i], rt_recv[i]);
                        end
                    end
                end
                setbad = setbad + nbad + nrb;
                if (v == 0 && s <= 3) begin
                    print_routes(s);
                    if (fdr != 0) write_routes_csv(fdr, s);
                    draw_paths(s);
                end
                t2_mark();
            end
            cov_sets = s;
            pu = (cov_up*1000) / tot_up;
            pl = (cov_lo*1000) / tot_lo;
            if (setbad == 0) begin
                $display("[%s] PASS S7 set %0d: %0d routes (upper %0d, lower %0d, through %0d, fabric %0d), legal, 4 vectors bit travel and model G ok; covered upper %0d.%0d %% lower %0d.%0d %%",
                         app_name, s, n_rt, kc_set[1], kc_set[2], kc_set[3], kc_set[0], pu/10, pu%10, pl/10, pl%10);
            end else begin
                $display("[%s] FAIL S7 set %0d: %0d routes (upper %0d, lower %0d, through %0d, fabric %0d): expected 0 problems got %0d (legal, bit travel, model G)",
                         app_name, s, n_rt, kc_set[1], kc_set[2], kc_set[3], kc_set[0], setbad);
                errors++;
            end
            fin = (cov_up*100 >= COV_PCT*tot_up) && (cov_lo*100 >= COV_PCT*tot_lo);
        end
        if (fdr != 0) $fclose(fdr);
        pu = (cov_up*1000) / tot_up;
        pl = (cov_lo*1000) / tot_lo;
        $display("[%s] S7 random part done after %0d sets: upper muxes %0d of %0d covered (%0d.%0d %%), lower muxes %0d of %0d covered (%0d.%0d %%)",
                 app_name, s, cov_up, tot_up, pu/10, pu%10, cov_lo, tot_lo, pl/10, pl%10);
        $display("[%s] S7 routes per kind over %0d sets: upper %0d, lower %0d, through %0d, fabric %0d",
                 app_name, s, kc_all[1], kc_all[2], kc_all[3], kc_all[0]);
    endtask

    // directed closure: every mux still uncovered is used alone on a route that carries 0 and 1; outputs checked with model G
    task automatic s7_closure();
        int nbad, nrb, nuse, bad_all, bad_one;
        nuse    = 0;
        bad_all = 0;
        for (int row = 0; row < TR; row++) begin
            for (int t = 0; t < WT; t++) begin
                if (mt[row*WT + t] && cov[row*WT + t] != 2'b11) begin
                    nuse++;
                    clear_on();
                    add_on(row, t);
                    if (row < U) rt_add(1, t, row, -1);
                    else         rt_add(2, t, -1, row - U);
                    apply_sel();
                    bad_one = 0;
                    for (int v = 0; v < 2; v++) begin
                        zero_inputs();
                        if (row < U) begin
                            W_input_logic[row] = (v == 1);
                            set_enter(t, (v == 0));
                        end else begin
                            set_enter(t, (v == 1));
                        end
                        #1;
                        cmp_outputs(nbad);                  // model G, every output bit
                        fill_routes();
                        nrb = 0;
                        if (rt_recv[0] !== rt_sent[0]) nrb++;   // bit travel
                        bad_one = bad_one + nbad + nrb;
                        t2_mark();
                    end
                    if (bad_one != 0) begin
                        bad_all++;
                        if (bad_all <= 10) begin
                            errors++;
                            $display("[%s] FAIL S7 closure detail mux (row %0d, W %0d) used alone, 0 and 1: expected 0 problems got %0d", app_name, row, t, bad_one);
                        end
                    end
                end
            end
        end
        clear_on();
        apply_sel();
        zero_inputs();
        $display("[%s] S7 closure: %0d muxes were still uncovered and were used alone", app_name, nuse);
        chk_int("S7 closure: muxes used alone on a route (0 and 1) with wrong result (model G, bit travel)", 0, bad_all);
    endtask

    // final coverage line per group: below 100 % = FAIL
    task automatic s7_final_cov();
        int pu, pl;
        pu = (cov_up*1000) / tot_up;
        pl = (cov_lo*1000) / tot_lo;
        if (cov_up == tot_up) begin
            $display("[%s] PASS S7 coverage of the upper muxes: 100 %% (%0d of %0d)", app_name, cov_up, tot_up);
        end else begin
            $display("[%s] FAIL S7 coverage of the upper muxes: expected 100 %% got %0d.%0d %% (%0d of %0d)", app_name, pu/10, pu%10, cov_up, tot_up);
            errors++;
            list_uncovered(1'b1);
        end
        if (cov_lo == tot_lo) begin
            $display("[%s] PASS S7 coverage of the lower muxes: 100 %% (%0d of %0d)", app_name, cov_lo, tot_lo);
        end else begin
            $display("[%s] FAIL S7 coverage of the lower muxes: expected 100 %% got %0d.%0d %% (%0d of %0d)", app_name, pl/10, pl%10, cov_lo, tot_lo);
            errors++;
            list_uncovered(1'b0);
        end
        draw_coverage();
    endtask

    // detail line for a FAIL: up to 20 muxes of one kind (upper or lower) that were not covered (row, W number)
    task automatic list_uncovered(input bit upper);
        int n, lo_r, hi_r;
        if (upper) begin
            lo_r = 0;
            hi_r = U;
        end else begin
            lo_r = U;
            hi_r = TR;
        end
        n = 0;
        if (upper) $fwrite(1, "[%s] NOTE S7 uncovered upper muxes (row, W), up to 20:", app_name);
        else       $fwrite(1, "[%s] NOTE S7 uncovered lower muxes (row, W), up to 20:", app_name);
        for (int r = lo_r; r < hi_r; r++)
            for (int t = 0; t < WT; t++)
                if (mt[r*WT + t] && cov[r*WT + t] != 2'b11) begin
                    if (n < 20) $fwrite(1, " (%0d, %0d)", r, t);
                    n++;
                end
        $fwrite(1, " ; %0d uncovered in total\n", n);
    endtask

    task automatic s7_random();
        s7_cov_random();
        s7_closure();
        s7_final_cov();
        zero_inputs();
        clear_on();
        apply_sel();
    endtask

    // ================================================================= S8 files
    task automatic svg_head(input int fds, input int hpx);
        int wpx;
        wpx = X0 + WT*CELL + 20;
        $fwrite(fds, "<svg xmlns='http://www.w3.org/2000/svg' width='%0d' height='%0d' viewBox='0 0 %0d %0d'>\n", wpx, hpx, wpx, hpx);
        $fwrite(fds, "<rect x='0' y='0' width='%0d' height='%0d' fill='white'/>\n", wpx, hpx);
    endtask

    task automatic svg_labels(input int fds);
        for (int r = 0; r < TR; r++) begin
            if (r < U) $fwrite(fds, "<text x='2' y='%0d' font-family='monospace' font-size='5'>U%0d</text>\n", Y0 + r*CELL + CELL - 1, r);
            else       $fwrite(fds, "<text x='2' y='%0d' font-family='monospace' font-size='5'>L%0d</text>\n", Y0 + r*CELL + CELL - 1, r - U);
        end
        for (int t = 0; t < WT; t = t + 10)
            $fwrite(fds, "<text x='%0d' y='%0d' font-family='monospace' font-size='6'>%0d</text>\n", X0 + t*CELL, Y0 - 8, t);
    endtask

    // which: 0 initial, 1 final, 2 random set setn
    task automatic draw_state(input int which, input int setn);
        int fdt, fds, hpx, idx;
        reg [8*256-1:0] name_t, name_s;
        logic v;
        logic [7:0] ch;
        string fillc;
        st_n = dut.u_n2s.sel_state;
        st_s = dut.u_s2n.sel_state;
        if (which == 0) begin
            $sformat(name_t, "%smux_state_initial_%s.txt", out_dir, app_name);
            $sformat(name_s, "%smux_state_initial_%s.svg", out_dir, app_name);
        end else if (which == 1) begin
            $sformat(name_t, "%smux_state_final_%s.txt", out_dir, app_name);
            $sformat(name_s, "%smux_state_final_%s.svg", out_dir, app_name);
        end else begin
            $sformat(name_t, "%smux_state_set%0d_%s.txt", out_dir, setn, app_name);
            $sformat(name_s, "%smux_state_set%0d_%s.svg", out_dir, setn, app_name);
        end
        fdt = $fopen(name_t, "w");
        fds = $fopen(name_s, "w");
        if (fdt == 0 || fds == 0) begin
            $display("[%s] cannot write the mux_state files (does the folder out_dir exist?)", app_name);
        end else begin
            hpx = Y0 + TR*CELL + 20;
            svg_head(fds, hpx);
            if (which == 0)
                $fwrite(fds, "<text x='10' y='12' font-family='monospace' font-size='12'>%s: mux values, initial state (all 0 loaded)   grey 0, green 1, RED x</text>\n", app_name);
            else if (which == 1)
                $fwrite(fds, "<text x='10' y='12' font-family='monospace' font-size='12'>%s: mux values, final state   grey 0, green 1, RED x</text>\n", app_name);
            else
                $fwrite(fds, "<text x='10' y='12' font-family='monospace' font-size='12'>%s: mux values, random set %0d   grey 0, green 1, RED x</text>\n", app_name, setn);
            svg_labels(fds);
            $fwrite(fdt, "# %s mux state. rows: U0.. (upper) then L0.. (lower); columns: W numbers 0..%0d; . no mux, 0, 1, x\n", app_name, WT - 1);
            for (int r = 0; r < TR; r++) begin
                if (r < U) $fwrite(fdt, "U%03d ", r);
                else       $fwrite(fdt, "L%03d ", r - U);
                for (int t = 0; t < WT; t++) begin
                    if (mt[r*WT + t]) begin
                        idx = r*W + t/2;
                        if (t % 2 == 1) v = st_n[idx];
                        else            v = st_s[idx];
                        if (v === 1'b0) begin
                            ch    = 8'h30;
                            fillc = "#aaaaaa";
                        end else if (v === 1'b1) begin
                            ch    = 8'h31;
                            fillc = "#2ca02c";
                        end else begin
                            ch    = 8'h78;
                            fillc = "#ff0000";
                        end
                        $fwrite(fds, "<rect x='%0d' y='%0d' width='%0d' height='%0d' fill='%s'/>\n", X0 + t*CELL, Y0 + r*CELL, CELL - 1, CELL - 1, fillc);
                    end else begin
                        ch = 8'h2E;
                    end
                    $fwrite(fdt, "%c", ch);
                end
                $fwrite(fdt, "\n");
            end
            $fwrite(fds, "</svg>\n");
            $fclose(fdt);
            $fclose(fds);
        end
    endtask

    task automatic set_col(input int i);
        int m;
        m = i % 8;
        if (m == 0)      rcol = "#d62728";
        else if (m == 1) rcol = "#1f77b4";
        else if (m == 2) rcol = "#ff7f0e";
        else if (m == 3) rcol = "#9467bd";
        else if (m == 4) rcol = "#8c564b";
        else if (m == 5) rcol = "#e377c2";
        else if (m == 6) rcol = "#17becf";
        else             rcol = "#bcbd22";
    endtask

    task automatic draw_paths(input int setn);
        int fds, hpx, t, xx, yu, yl, kd, yy;
        reg [8*256-1:0] name_s;
        $sformat(name_s, "%sconnectionbox_paths_set%0d_%s.svg", out_dir, setn, app_name);
        fds = $fopen(name_s, "w");
        if (fds == 0) begin
            $display("[%s] cannot write connectionbox_paths_set%0d_%s.svg (does the folder out_dir exist?)", app_name, setn, app_name);
        end else begin
            hpx = Y0 + TR*CELL + 30 + 14*(n_rt + 1);
            svg_head(fds, hpx);
            $fwrite(fds, "<text x='10' y='12' font-family='monospace' font-size='12'>%s: routes of random set %0d (grid: light grey = mux site)</text>\n", app_name, setn);
            svg_labels(fds);
            for (int r = 0; r < TR; r++)
                for (int tt = 0; tt < WT; tt++)
                    if (mt[r*WT + tt])
                        $fwrite(fds, "<rect x='%0d' y='%0d' width='%0d' height='%0d' fill='#dddddd'/>\n", X0 + tt*CELL, Y0 + r*CELL, CELL - 1, CELL - 1);
            for (int i = 0; i < n_rt; i++) begin
                set_col(i);
                kd = rt_kind[i];
                t  = rt_t[i];
                xx = X0 + t*CELL + CELL/2;
                yu = Y0 + rt_ru[i]*CELL + CELL/2;
                yl = Y0 + (U + rt_rl[i])*CELL + CELL/2;
                if (kd == 0) begin
                    $fwrite(fds, "<polyline points='%0d,%0d %0d,%0d' fill='none' stroke='%s' stroke-width='1.5' stroke-dasharray='2,2'/>\n", xx, YT, xx, YB, rcol);
                end else if (kd == 1) begin
                    if (t % 2 == 1) $fwrite(fds, "<polyline points='%0d,%0d %0d,%0d %0d,%0d' fill='none' stroke='%s' stroke-width='1.5' stroke-dasharray='2,2'/>\n", XL, yu, xx, yu, xx, YB, rcol);
                    else            $fwrite(fds, "<polyline points='%0d,%0d %0d,%0d %0d,%0d' fill='none' stroke='%s' stroke-width='1.5' stroke-dasharray='2,2'/>\n", XL, yu, xx, yu, xx, YT, rcol);
                end else if (kd == 2) begin
                    if (t % 2 == 1) $fwrite(fds, "<polyline points='%0d,%0d %0d,%0d %0d,%0d' fill='none' stroke='%s' stroke-width='1.5' stroke-dasharray='2,2'/>\n", xx, YT, xx, yl, XR, yl, rcol);
                    else            $fwrite(fds, "<polyline points='%0d,%0d %0d,%0d %0d,%0d' fill='none' stroke='%s' stroke-width='1.5' stroke-dasharray='2,2'/>\n", xx, YB, xx, yl, XR, yl, rcol);
                end else begin
                    $fwrite(fds, "<polyline points='%0d,%0d %0d,%0d %0d,%0d %0d,%0d' fill='none' stroke='%s' stroke-width='1.5' stroke-dasharray='2,2'/>\n", XL, yu, xx, yu, xx, yl, XR, yl, rcol);
                    $fwrite(fds, "<polyline points='%0d,%0d %0d,%0d' fill='none' stroke='%s' stroke-width='1.5' stroke-dasharray='2,2'/>\n", xx, yl, xx, YB, rcol);
                end
            end
            for (int i = 0; i < n_rt; i++) begin
                set_col(i);
                yy = Y0 + TR*CELL + 24 + 14*i;
                $fwrite(fds, "<text x='10' y='%0d' font-family='monospace' font-size='11' fill='%s'>route %0d ", yy, rcol, i + 1);
                kname(fds, rt_kind[i]);
                $fwrite(fds, " : ");
                path_text(fds, i);
                $fwrite(fds, "   sent %b received %b expected %b</text>\n", rt_sent[i], rt_recv[i], rt_exp[i]);
            end
            $fwrite(fds, "</svg>\n");
            $fclose(fds);
        end
    endtask

    // ================================================================= T1 directed tests: check lines and pictures
    // one check with sent / received / expected (ru = upper row, rl = lower row, -1 = not used)
    task automatic t1_line(input string what, input int ru, input int rl, input int t, input logic s, input logic r, input logic e);
        if (r === e) begin
            $display("[%s] PASS %s (upper row %0d, lower row %0d, W %0d): sent %b received %b expected %b", app_name, what, ru, rl, t, s, r, e);
        end else begin
            $display("[%s] FAIL %s (upper row %0d, lower row %0d, W %0d): sent %b expected %b got %b", app_name, what, ru, rl, t, s, e, r);
            errors++;
        end
    endtask

    // an illegal set was just loaded on purpose: the design prints "CB FATAL rule <n>" at the load (call after apply_sel)
    task automatic clash_note(input int rule);
        $display("[%s] NOTE the 'CB FATAL rule %0d' line above is expected here (illegal set loaded on purpose)", app_name, rule);
    endtask

    // T1i: two upper muxes at 1 in one upper row (rule 1), on two different W numbers, nothing else at 1.
    // Model G: both W numbers get the pin W_input_logic[r], nothing else changes, every E output is z.
    task automatic t1i_upper_row_clash();
        int r, t1, t2, rule, nb, nbad;
        logic v;
        r  = 0;
        t1 = next_tap(r, 0);
        t2 = -1;
        if (t1 >= 0) t2 = next_tap(r, t1 + 1);
        if (t1 < 0 || t2 < 0) begin
            chk_int("T1i an upper row with two muxes exists (1 = yes)", 1, 0);
        end else begin
            clear_on();
            add_on(r, t1);
            add_on(r, t2);
            check_legal(rule);
            chk_int("T1i check_legal reports rule 1 (two upper muxes in one upper row)", 1, rule);
            apply_sel();
            clash_note(1);
            for (int d = 0; d < 2; d++) begin
                v = (d == 1);
                zero_inputs();
                W_input_logic[r] = v;
                set_enter(t1, !v);
                set_enter(t2, !v);
                #1;
                t1_line("T1i rule 1 clash: first W number carries W_input_logic[r]", r, -1, t1, W_input_logic[r], exit_val(t1), v);
                t1_line("T1i rule 1 clash: second W number carries W_input_logic[r]", r, -1, t2, W_input_logic[r], exit_val(t2), v);
                nb = 0;
                for (int i = 0; i < L; i++) if (E_output_logic[i] !== 1'bz) nb++;
                chk_n("T1i rule 1 clash: every E_output_logic bit is z, wrong bits, case", d, 0, nb);
                cmp_outputs(nbad);
                chk_n("T1i rule 1 clash, model G, all outputs, case", d, 0, nbad);
            end
        end
    endtask

    // T1j: the switch box (track_in, driven by this test on the port, no switch box instance) and an upper mux write the same W number:
    // a real short. Only that upper latch (and one lower latch on the same W number, if there is one) is at 1.
    // track_in(t) = NOT pin: x on the exit and on E_output_logic[k]; track_in(t) = pin: that value.
    task automatic t1j_case(input int t, input string par);
        int r, k, nb, nbad;
        logic v, ti, wv;
        r = -1;
        for (int rr = U - 1; rr >= 0; rr--) if (mt[rr*WT + t]) r = rr;
        k = -1;
        for (int kk = L - 1; kk >= 0; kk--) if (mt[(U + kk)*WT + t]) k = kk;
        if (r < 0) begin
            chk_int("T1j a W number with an upper mux of this parity exists (1 = yes)", 1, 0);
        end else begin
            clear_on();
            add_on(r, t);
            if (k >= 0) add_on(U + k, t);
            apply_sel();
            for (int d = 0; d < 4; d++) begin
                v = (d >= 2);
                if (d % 2 == 0) begin
                    ti = !v;
                    wv = 1'bx;
                end else begin
                    ti = v;
                    wv = v;
                end
                zero_inputs();
                W_input_logic[r] = v;
                if (t % 2 == 1) N_in[t/2] = ti;
                else            S_in[t/2] = ti;
                #1;
                if (ti === !v)
                    t1_line("T1j switch box drives NOT the pin: the exit line is x (short)", r, k, t, ti, exit_val(t), wv);
                else
                    t1_line("T1j switch box drives the same value as the pin: the exit line carries that value", r, k, t, ti, exit_val(t), wv);
                if (k >= 0) begin
                    if (ti === !v)
                        t1_line("T1j switch box drives NOT the pin: E_output_logic[k] is x (short)", r, k, t, ti, E_output_logic[k], wv);
                    else
                        t1_line("T1j switch box drives the same value as the pin: E_output_logic[k] carries that value", r, k, t, ti, E_output_logic[k], wv);
                end
                nb = 0;
                for (int i = 0; i < L; i++) if (i != k && E_output_logic[i] !== 1'bz) nb++;
                chk_n("T1j every other E_output_logic bit is z, wrong bits, case", d, 0, nb);
                cmp_outputs(nbad);
                chk_n("T1j model G with track_in as a writer, all outputs, case", d, 0, nbad);
            end
        end
    endtask

    task automatic t1j_switch_box_short();
        int to, te;
        to = -1;
        te = -1;
        for (int tt = WT - 1; tt >= 0; tt--) begin
            if (tt % 2 == 1) begin
                for (int rr = 0; rr < U; rr++) if (mt[rr*WT + tt]) to = tt;
            end
        end
        // prefer a W number that also has a lower mux, first one found from the low end
        for (int tt = WT - 1; tt >= 0; tt--) begin
            for (int kk = 0; kk < L; kk++) begin
                if (mt[(U + kk)*WT + tt]) begin
                    for (int rr = 0; rr < U; rr++) begin
                        if (mt[rr*WT + tt]) begin
                            if (tt % 2 == 1) to = tt;
                            else             te = tt;
                        end
                    end
                end
            end
        end
        if (te < 0) begin
            for (int tt = WT - 1; tt >= 0; tt--) begin
                if (tt % 2 == 0) begin
                    for (int rr = 0; rr < U; rr++) if (mt[rr*WT + tt]) te = tt;
                end
            end
        end
        $display("[%s] NOTE T1j: switch box and upper mux on one W number is a real short (x); the design message cannot see it (it reads only latches), so no CB FATAL line is expected here", app_name);
        if (to < 0) chk_int("T1j an odd W number with an upper mux exists (1 = yes)", 1, 0);
        else        t1j_case(to, "odd");
        if (te < 0) chk_int("T1j an even W number with an upper mux exists (1 = yes)", 1, 0);
        else        t1j_case(te, "even");
    endtask

    // start a directed test (call after clear_on)
    task automatic dz_start();
        dz_nc   = 0;
        dz_nx   = 0;
        dz_note = 0;
        dz_err0 = errors;
        for (int i = 0; i < MAXDR; i++) dz_lost[i] = 0;
    endtask

    // an extra mux box (at 0) for the picture
    task automatic dz_x(input int row, input int t);
        if (dz_nx < 8) begin
            dz_xr[dz_nx] = row;
            dz_xt[dz_nx] = t;
            dz_nx++;
        end
    endtask

    // store the routes' rt_sent / rt_recv / rt_exp as one case of the picture
    task automatic dz_rec();
        if (dz_nc < MAXC) begin
            for (int i = 0; i < n_rt && i < MAXDR; i++) begin
                dz_s[dz_nc*MAXDR + i]  = rt_sent[i];
                dz_r[dz_nc*MAXDR + i]  = rt_recv[i];
                dz_e[dz_nc*MAXDR + i]  = rt_exp[i];
                dz_in[dz_nc*MAXDR + i] = ent_val(rt_t[i]);
                dz_ex[dz_nc*MAXDR + i] = exit_val(rt_t[i]);
            end
            dz_nc++;
        end
    endtask

    // T1b, one case: wv = golden value the upper mux writes; the lower mux reads the same value (the entering line is z, switch box off)
    task automatic t1b_case(input int r, input int k, input int t, input logic wv);
        rt_sent[0] = W_input_logic[r];
        rt_recv[0] = E_output_logic[k];
        rt_exp[0]  = wv;
        rt_sent[1] = W_input_logic[r];
        rt_recv[1] = exit_val(t);
        rt_exp[1]  = wv;
        t1_line("T1b even W: E_output_logic[k] equals W_input_logic[r] (the lower mux reads the written line)", r, k, t, rt_sent[0], rt_recv[0], wv);
        t1_line("T1b even W: N_routing_fabric_out equals W_input_logic[r] (the switch box is off)", r, k, t, rt_sent[1], rt_recv[1], wv);
        dz_rec();
    endtask

    // T1d, one case: win = golden value of the later mux's line, which must reach E_output_logic[k]
    task automatic t1d_case(input int k, input int t1, input int t2, input logic win);
        rt_sent[0] = ent_val(t1);
        rt_recv[0] = E_output_logic[k];
        rt_exp[0]  = E_output_logic[k];      // overwritten route: not checked
        rt_sent[1] = ent_val(t2);
        rt_recv[1] = E_output_logic[k];
        rt_exp[1]  = win;
        t1_line("T1d clash: E_output_logic[k] equals the entering value of the LATER W number", -1, k, t2, rt_sent[1], rt_recv[1], win);
        dz_rec();
    endtask

    // T1c: N_routing_fabric_in -> lower row k1 (odd W), S_routing_fabric_in -> lower row k2 (even W), one line with no mux at 1
    task automatic t1c_three_routes();
        int k1, t1, k2, t2, t3, best, dst, rule, nb, nbad;
        logic a, b;
        k1 = -1;
        t1 = -1;
        for (int k = 0; k < L; k++)
            for (int t = 1; t < WT; t = t + 2)
                if (t1 < 0 && mt[(U + k)*WT + t]) begin
                    k1 = k;
                    t1 = t;
                end
        k2   = -1;
        t2   = -1;
        best = WT + 1;
        if (t1 >= 0) begin
            for (int k = 0; k < L; k++) begin
                if (k != k1) begin
                    for (int t = 0; t < WT; t = t + 2) begin
                        if (mt[(U + k)*WT + t]) begin
                            if (t > t1) dst = t - t1;
                            else        dst = t1 - t;
                            if (dst < best) begin
                                best = dst;
                                k2   = k;
                                t2   = t;
                            end
                        end
                    end
                end
            end
        end
        if (t1 + 2 < WT) t3 = t1 + 2;
        else             t3 = t1 - 2;
        if (t1 < 0 || t2 < 0) begin
            chk_int("T1c a lower row with an odd W mux and another lower row with an even W mux exist (1 = yes)", 1, 0);
        end else begin
            clear_on();
            dz_start();
            dz_note = 3;
            occ[t3] = 1'b1;
            add_on(U + k1, t1);
            add_on(U + k2, t2);
            rt_add(2, t1, -1, k1);
            rt_add(2, t2, -1, k2);
            rt_add(0, t3, -1, -1);
            check_legal(rule);
            chk_int("T1c the three-route set is legal (check_legal returns 0)", 0, rule);
            apply_sel();
            for (int d = 0; d < 2; d++) begin
                a = (d == 0);
                b = !a;
                zero_inputs();
                set_enter(t1, a);
                set_enter(t2, b);
                set_enter(t3, a);
                #1;
                rt_sent[0] = ent_val(t1);
                rt_recv[0] = E_output_logic[k1];
                rt_exp[0]  = a;
                rt_sent[1] = ent_val(t2);
                rt_recv[1] = E_output_logic[k2];
                rt_exp[1]  = b;
                rt_sent[2] = ent_val(t3);
                rt_recv[2] = exit_val(t3);
                rt_exp[2]  = a;
                t1_line("T1c route 1 N_routing_fabric_in -> lower row k1 -> E_output_logic[k1]", -1, k1, t1, rt_sent[0], rt_recv[0], a);
                t1_line("T1c route 2 S_routing_fabric_in -> lower row k2 -> E_output_logic[k2]", -1, k2, t2, rt_sent[1], rt_recv[1], b);
                t1_line("T1c route 3 free line passes straight through", -1, -1, t3, rt_sent[2], rt_recv[2], a);
                t1_line("T1c exit of route 1's W number still carries the entering value", -1, k1, t1, a, exit_val(t1), a);
                t1_line("T1c exit of route 2's W number still carries the entering value", -1, k2, t2, b, exit_val(t2), b);
                nb = 0;
                for (int i = 0; i < L; i++) if (i != k1 && i != k2 && E_output_logic[i] !== 1'bz) nb++;
                chk_n("T1c every other E_output_logic bit is z, wrong bits, case", d, 0, nb);
                cmp_outputs(nbad);
                chk_n("T1c model G, all outputs, case", d, 0, nbad);
                dz_rec();
            end
            dz_draw(2, "T1c three routes at once: N_in -> lower row, S_in -> lower row, one free line");
        end
    endtask

    // T1e: upper muxes to north and south, with another upper mux of the same column left at 0 (drives nothing)
    task automatic t1e_upper_ns();
        int te, tq, i1, i1b, i2, i2b, lo, hi, best, dst, ce, cq, nb, nbad, rule;
        logic w1, w2;
        te = -1; i1 = -1; i1b = -1;
        for (int tt = 0; tt < WT; tt = tt + 2) begin
            if (te < 0) begin
                lo = -1;
                hi = -1;
                for (int rr = 0; rr < U; rr++) begin
                    if (mt[rr*WT + tt]) begin
                        if (lo < 0) lo = rr;
                        hi = rr;
                    end
                end
                if (lo >= 0 && hi > lo) begin
                    te  = tt;
                    i1  = hi;      // even W: the upper mux at 1 (one writer of the shared wire); the other row stays at 0
                    i1b = lo;
                end
            end
        end
        tq = -1; i2 = -1; i2b = -1;
        best = WT + 1;
        if (te >= 0) begin
            for (int tt = 1; tt < WT; tt = tt + 2) begin
                lo = -1;
                hi = -1;
                for (int rr = 0; rr < U; rr++) begin
                    if (mt[rr*WT + tt] && rr != i1 && rr != i1b) begin
                        if (lo < 0) lo = rr;
                        hi = rr;
                    end
                end
                if (lo >= 0 && hi > lo) begin
                    if (tt > te) dst = tt - te;
                    else         dst = te - tt;
                    if (dst < best) begin
                        best = dst;
                        tq   = tt;
                        i2   = lo;     // odd W: the upper mux at 1 (one writer of the shared wire); the other row stays at 0
                        i2b  = hi;
                    end
                end
            end
        end
        if (te < 0 || tq < 0) begin
            chk_int("T1e an even and an odd W number with two upper muxes each exist (1 = yes)", 1, 0);
        end else begin
            ce = te / 2;
            cq = tq / 2;
            clear_on();
            dz_start();
            dz_note = 2;
            add_on(i1, te);
            add_on(i2, tq);
            dz_x(i1b, te);
            dz_x(i2b, tq);
            rt_add(1, te, i1, -1);
            rt_add(1, tq, i2, -1);
            check_legal(rule);
            chk_int("T1e the two-route set is legal (check_legal returns 0)", 0, rule);
            apply_sel();
            for (int d = 0; d < 2; d++) begin
                rand_inputs();
                w1 = (d == 1);
                w2 = !w1;
                W_input_logic[i1]  = w1;
                W_input_logic[i2]  = w2;
                W_input_logic[i1b] = !w1;      // the muxes at 0 have the opposite pin; they drive nothing and must not disturb the wire
                W_input_logic[i2b] = !w2;
                set_enter(te, !w1);            // the entering line is z here (switch box off): the upper mux is the only writer
                set_enter(tq, !w2);
                #1;
                rt_sent[0] = W_input_logic[i1];
                rt_recv[0] = exit_val(te);
                rt_exp[0]  = w1;
                rt_sent[1] = W_input_logic[i2];
                rt_recv[1] = exit_val(tq);
                rt_exp[1]  = w2;
                t1_line("T1e even W: N_routing_fabric_out[t/2] equals W_input_logic[i1] (entering value not seen)", i1, -1, te, rt_sent[0], rt_recv[0], w1);
                t1_line("T1e odd W: S_routing_fabric_out[(t-1)/2] equals W_input_logic[i2] (entering value not seen)", i2, -1, tq, rt_sent[1], rt_recv[1], w2);
                nb = 0;
                for (int i = 0; i < W; i++) begin
                    if (i != ce && N_out[i] !== S_in[i]) nb++;
                    if (i != cq && S_out[i] !== N_in[i]) nb++;
                end
                chk_n("T1e every other N/S exit equals its entering value, wrong bits, case", d, 0, nb);
                nb = 0;
                for (int i = 0; i < L; i++) if (E_output_logic[i] !== 1'bz) nb++;
                chk_n("T1e E_output_logic is all z, wrong bits, case", d, 0, nb);
                cmp_outputs(nbad);
                chk_n("T1e model G, all outputs, case", d, 0, nbad);
                dz_rec();
            end
            dz_draw(4, "T1e upper muxes to north and south: one shared wire, the upper mux at 1 is the only writer, the upper mux at 0 drives nothing");
        end
    endtask

    // T1f: two upper muxes at 1 on one W number (rule 2), on an odd and on an even W number. Model G: both write their pin onto the
    // one shared wire: pins differ = x, pins equal = the common value; a lower mux at 1 on the same W number reads the same wire value.
    task automatic t1f_upper_clash();
        int to, te, ra, rb, ea, eb, ko, ke, rule, nb, lo, hi, i0, i1, i2, i3, i4;
        logic pa, pb, wv;
        to = -1; ra = -1; rb = -1;
        for (int tt = 1; tt < WT; tt = tt + 2) begin
            if (to < 0) begin
                lo = -1;
                hi = -1;
                for (int rr = 0; rr < U; rr++) begin
                    if (mt[rr*WT + tt]) begin
                        if (lo < 0) lo = rr;
                        hi = rr;
                    end
                end
                if (lo >= 0 && hi > lo) begin
                    to = tt;
                    ra = lo;
                    rb = hi;
                end
            end
        end
        te = -1; ea = -1; eb = -1;
        for (int tt = 0; tt < WT; tt = tt + 2) begin
            if (te < 0) begin
                lo = -1;
                hi = -1;
                for (int rr = 0; rr < U; rr++) begin
                    if (mt[rr*WT + tt] && rr != ra && rr != rb) begin
                        if (lo < 0) lo = rr;
                        hi = rr;
                    end
                end
                if (lo >= 0 && hi > lo) begin
                    te = tt;
                    ea = lo;
                    eb = hi;
                end
            end
        end
        if (to < 0 || te < 0) begin
            chk_int("T1f an odd and an even W number with two upper muxes each (other rows) exist (1 = yes)", 1, 0);
        end else begin
            ko = -1;
            for (int k = 0; k < L; k++) if (ko < 0 && mt[(U + k)*WT + to]) ko = k;
            ke = -1;
            for (int k = 0; k < L; k++) if (ke < 0 && k != ko && mt[(U + k)*WT + te]) ke = k;
            clear_on();
            dz_start();
            dz_note = 5;
            add_on(ra, to);
            add_on(rb, to);
            add_on(ea, te);
            add_on(eb, te);
            if (ko >= 0) add_on(U + ko, to);
            if (ke >= 0) add_on(U + ke, te);
            i0 = n_rt;
            if (ko >= 0) rt_add(3, to, rb, ko);
            else         rt_add(1, to, rb, -1);
            i1 = n_rt;
            rt_add(1, to, ra, -1);
            i2 = n_rt;
            rt_add(1, te, ea, -1);
            i3 = n_rt;
            rt_add(1, te, eb, -1);
            i4 = -1;
            if (ke >= 0) begin
                i4 = n_rt;
                rt_add(3, te, ea, ke);
            end
            check_legal(rule);
            chk_int("T1f check_legal reports rule 2 (two upper muxes on one W number)", 2, rule);
            apply_sel();
            clash_note(2);
            // 4 cases: pins differ (0/1 and 1/0): the wire is x; pins equal (0/0 and 1/1): the wire is the common value
            for (int d = 0; d < 4; d++) begin
                pa = (d == 1 || d == 3);
                if (d < 2) pb = !pa;
                else       pb = pa;
                if (d < 2) wv = 1'bx;
                else       wv = pa;
                zero_inputs();
                W_input_logic[ra] = pa;
                W_input_logic[rb] = pb;
                W_input_logic[ea] = pa;
                W_input_logic[eb] = pb;
                set_enter(to, !pa);
                set_enter(te, !pa);
                #1;
                rt_sent[i0] = W_input_logic[rb];
                if (ko >= 0) rt_recv[i0] = E_output_logic[ko];
                else         rt_recv[i0] = exit_val(to);
                rt_exp[i0]  = wv;
                rt_sent[i1] = W_input_logic[ra];
                rt_recv[i1] = exit_val(to);
                rt_exp[i1]  = wv;
                rt_sent[i2] = W_input_logic[ea];
                rt_recv[i2] = exit_val(te);
                rt_exp[i2]  = wv;
                rt_sent[i3] = W_input_logic[eb];
                rt_recv[i3] = exit_val(te);
                rt_exp[i3]  = wv;
                if (ke >= 0) begin
                    rt_sent[i4] = W_input_logic[ea];
                    rt_recv[i4] = E_output_logic[ke];
                    rt_exp[i4]  = wv;
                end
                t1_line("T1f odd W clash: S_routing_fabric_out[(t-1)/2] is x if the two pins differ, the common value if equal", rb, -1, to, W_input_logic[rb], exit_val(to), wv);
                if (ko >= 0)
                    t1_line("T1f odd W clash: E_output_logic[k] reads the same wire value", rb, ko, to, W_input_logic[rb], E_output_logic[ko], wv);
                t1_line("T1f even W clash: N_routing_fabric_out[t/2] is x if the two pins differ, the common value if equal", ea, -1, te, W_input_logic[ea], exit_val(te), wv);
                if (ke >= 0)
                    t1_line("T1f even W clash: E_output_logic[k] reads the same wire value", ea, ke, te, W_input_logic[ea], E_output_logic[ke], wv);
                nb = 0;
                for (int i = 0; i < W; i++) begin
                    if (i != te/2 && N_out[i] !== S_in[i]) nb++;
                    if (i != to/2 && S_out[i] !== N_in[i]) nb++;
                end
                for (int i = 0; i < L; i++) if (i != ko && i != ke && E_output_logic[i] !== 1'bz) nb++;
                chk_n("T1f every other output equals its entering value (E_output_logic = z), wrong bits, case", d, 0, nb);
                dz_rec();
            end
            dz_draw(5, "T1f clash: two upper muxes at 1 on one W number: pins differ = x, pins equal = the common value");
        end
    endtask

    // T1g: two lower muxes at 1 on one W number (rule 4), nothing else at 1; lower muxes only read the line
    task automatic t1g_two_lower();
        int tg, k1, k2, c1, c2, rule, nb;
        logic v;
        tg = -1; k1 = -1; k2 = -1;
        for (int tt = 0; tt < WT; tt++) begin
            if (tg < 0) begin
                c1 = -1;
                c2 = -1;
                for (int k = 0; k < L; k++) begin
                    if (mt[(U + k)*WT + tt]) begin
                        if (c1 < 0)      c1 = k;
                        else if (c2 < 0) c2 = k;
                    end
                end
                if (c2 >= 0) begin
                    tg = tt;
                    k1 = c1;
                    k2 = c2;
                end
            end
        end
        if (tg < 0) begin
            chk_int("T1g a W number with two lower muxes exists (1 = yes)", 1, 0);
        end else begin
            clear_on();
            dz_start();
            dz_note = 6;
            add_on(U + k1, tg);
            add_on(U + k2, tg);
            rt_add(2, tg, -1, k1);
            rt_add(2, tg, -1, k2);
            check_legal(rule);
            chk_int("T1g check_legal reports rule 4 (two lower muxes on one W number)", 4, rule);
            apply_sel();
            clash_note(4);
            for (int d = 0; d < 2; d++) begin
                v = (d == 1);
                zero_inputs();
                set_enter(tg, v);
                #1;
                rt_sent[0] = ent_val(tg);
                rt_recv[0] = E_output_logic[k1];
                rt_exp[0]  = v;
                rt_sent[1] = ent_val(tg);
                rt_recv[1] = E_output_logic[k2];
                rt_exp[1]  = v;
                t1_line("T1g first lower mux: E_output_logic[k1] equals the entering value", -1, k1, tg, ent_val(tg), E_output_logic[k1], v);
                t1_line("T1g second lower mux: E_output_logic[k2] equals the entering value", -1, k2, tg, ent_val(tg), E_output_logic[k2], v);
                t1_line("T1g exit of the W number equals the entering value (lower muxes only read)", -1, -1, tg, ent_val(tg), exit_val(tg), v);
                nb = 0;
                for (int i = 0; i < L; i++) if (i != k1 && i != k2 && E_output_logic[i] !== 1'bz) nb++;
                chk_n("T1g every other E_output_logic bit is z, wrong bits, case", d, 0, nb);
                dz_rec();
            end
            dz_draw(6, "T1g clash: two lower muxes at 1 on one W number, both read the entering value");
        end
    endtask

    // T1h: routes at the far end of the grid. (a) largest odd W with an upper and a lower mux: through route.
    // (b) largest even W with an upper mux: upper route. (c) last upper row at its largest W, last lower row at its largest W.
    // A (c) route that would clash with (a)/(b) by the rules is skipped (NOTE line).
    task automatic t1h_far_end();
        int ta, ra, ka, tb, rb, tcu, tcl, rule, nb, ia, ib, icu, icl, rmax, kmax;
        bit have_cu, have_cl;
        logic v;
        logic [W-1:0] eS, eN;
        logic [L-1:0] eE;
        ta = -1; ra = -1; ka = -1;
        for (int tt = WT - 1; tt >= 0; tt--) begin
            if (ta < 0 && tt % 2 == 1) begin
                rmax = -1;
                kmax = -1;
                for (int rr = 0; rr < U; rr++) if (mt[rr*WT + tt]) rmax = rr;
                for (int k = 0; k < L; k++)    if (mt[(U + k)*WT + tt]) kmax = k;
                if (rmax >= 0 && kmax >= 0) begin
                    ta = tt;
                    ra = rmax;
                    ka = kmax;
                end
            end
        end
        tb = -1; rb = -1;
        for (int tt = WT - 1; tt >= 0; tt--) begin
            if (tb < 0 && tt % 2 == 0) begin
                rmax = -1;
                for (int rr = 0; rr < U; rr++) if (mt[rr*WT + tt] && rr != ra) rmax = rr;
                if (rmax >= 0) begin
                    tb = tt;
                    rb = rmax;
                end
            end
        end
        tcu = -1;
        for (int tt = 0; tt < WT; tt++) if (mt[(U - 1)*WT + tt]) tcu = tt;
        tcl = -1;
        for (int tt = 0; tt < WT; tt++) if (mt[(U + L - 1)*WT + tt]) tcl = tt;
        if (ta < 0 || tb < 0 || tcu < 0 || tcl < 0) begin
            chk_int("T1h far-end sites (largest odd W with upper+lower mux, largest even W with upper mux, last upper row, last lower row) exist (1 = yes)", 1, 0);
        end else begin
            have_cu = 1'b1;
            if (U - 1 == ra || U - 1 == rb || tcu == ta || tcu == tb) begin
                have_cu = 1'b0;
                $display("[%s] NOTE T1h route (c) last upper row U%0d at W %0d skipped: it would clash with (a) or (b) by the rules", app_name, U - 1, tcu);
            end
            have_cl = 1'b1;
            if (L - 1 == ka || tcl == ta || tcl == tb || (have_cu && tcl == tcu)) begin
                have_cl = 1'b0;
                $display("[%s] NOTE T1h route (c) last lower row L%0d at W %0d skipped: it would clash with (a), (b) or (c) upper, or share their W number", app_name, L - 1, tcl);
            end
            clear_on();
            dz_start();
            dz_note = 7;
            add_on(ra, ta);
            add_on(U + ka, ta);
            add_on(rb, tb);
            ia = n_rt;
            rt_add(3, ta, ra, ka);
            ib = n_rt;
            rt_add(1, tb, rb, -1);
            icu = -1;
            if (have_cu) begin
                add_on(U - 1, tcu);
                icu = n_rt;
                rt_add(1, tcu, U - 1, -1);
            end
            icl = -1;
            if (have_cl) begin
                add_on(U + L - 1, tcl);
                icl = n_rt;
                rt_add(2, tcl, -1, L - 1);
            end
            check_legal(rule);
            chk_int("T1h the far-end set is legal (check_legal returns 0)", 0, rule);
            apply_sel();
            for (int d = 0; d < 2; d++) begin
                v = (d == 1);
                zero_inputs();
                W_input_logic[ra] = v;
                W_input_logic[rb] = v;
                if (have_cu) W_input_logic[U - 1] = v;
                set_enter(ta, !v);
                set_enter(tb, !v);
                if (have_cu) set_enter(tcu, !v);
                if (have_cl) set_enter(tcl, v);
                #1;
                // golden values: every route delivers its source value, every other output = entering value, other E = z
                eS = N_in;
                eN = S_in;
                eE = {L{1'bz}};
                eS[ta/2] = v;
                eE[ka]   = v;
                eN[tb/2] = v;
                if (have_cu) begin
                    if (tcu % 2 == 1) eS[tcu/2] = v;
                    else              eN[tcu/2] = v;
                end
                if (have_cl) eE[L - 1] = v;
                rt_sent[ia] = W_input_logic[ra];
                rt_recv[ia] = E_output_logic[ka];
                rt_exp[ia]  = v;
                rt_sent[ib] = W_input_logic[rb];
                rt_recv[ib] = exit_val(tb);
                rt_exp[ib]  = v;
                t1_line("T1h(a) far-end through route (largest odd W): E_output_logic[k] equals W_input_logic[r]", ra, ka, ta, W_input_logic[ra], E_output_logic[ka], v);
                t1_line("T1h(a) far-end through route (largest odd W): S_routing_fabric_out[(t-1)/2] equals W_input_logic[r]", ra, ka, ta, W_input_logic[ra], exit_val(ta), v);
                t1_line("T1h(b) far-end upper route (largest even W): N_routing_fabric_out[t/2] equals W_input_logic[r]", rb, -1, tb, W_input_logic[rb], exit_val(tb), v);
                if (have_cu) begin
                    rt_sent[icu] = W_input_logic[U - 1];
                    rt_recv[icu] = exit_val(tcu);
                    rt_exp[icu]  = v;
                    t1_line("T1h(c) last upper row at its largest W: exit line equals W_input_logic[U-1]", U - 1, -1, tcu, W_input_logic[U - 1], exit_val(tcu), v);
                end
                if (have_cl) begin
                    rt_sent[icl] = ent_val(tcl);
                    rt_recv[icl] = E_output_logic[L - 1];
                    rt_exp[icl]  = v;
                    t1_line("T1h(c) last lower row at its largest W: E_output_logic[L-1] equals the entering value", -1, L - 1, tcl, ent_val(tcl), E_output_logic[L - 1], v);
                end
                nb = 0;
                for (int i = 0; i < W; i++) begin
                    if (N_out[i] !== eN[i]) nb++;
                    if (S_out[i] !== eS[i]) nb++;
                end
                for (int i = 0; i < L; i++) if (E_output_logic[i] !== eE[i]) nb++;
                chk_n("T1h every output equals its golden value (route value, else entering value / z), wrong bits, case", d, 0, nb);
                dz_rec();
            end
            dz_draw(7, "T1h far-end routes: largest W numbers, last upper row, last lower row");
        end
    endtask

    // T4: latch hold with live data. A legal set (>= 10 routes) is loaded, then the select inputs are inverted with cfg_flag = 0:
    // the stored configuration must not change, also when the data inputs change to ~V1.
    task automatic t4_latch_hold();
        int tries, nbad, nrb, nb;
        logic [W-1:0] a1s, a1n;
        logic [L-1:0] a1e;
        t2_init();
        tries = 0;
        t2_build_set();
        while (n_rt < 10 && tries < 50) begin
            tries++;
            t2_build_set();
        end
        zero_inputs();
        apply_sel();                           // loads the set, cfg_flag pulse
        rand_inputs();                         // V1
        #1;
        a1s = S_out;
        a1n = N_out;
        a1e = E_output_logic;
        cmp_outputs(nbad);
        chk_int("T4 the loaded set has at least 10 routes (1 = yes)", 1, (n_rt >= 10) ? 1 : 0);
        chk_n("T4 loaded set with at least 10 routes, V1 applied: outputs A1 equal model G, wrong bits, routes", n_rt, 0, nbad);
        // inverse selects, cfg_flag stays 0
        select_N2S = ~select_N2S;
        select_S2N = ~select_S2N;
        #1;
        #1;
        nb = 0;
        for (int i = 0; i < W; i++) begin
            if (S_out[i] !== a1s[i]) nb++;
            if (N_out[i] !== a1n[i]) nb++;
        end
        for (int i = 0; i < L; i++) if (E_output_logic[i] !== a1e[i]) nb++;
        chk_int("T4 selects inverted with cfg_flag 0: outputs still equal A1, changed bits", 0, nb);
        // V2 = ~V1 with the inverted selects waiting: model G still uses the stored (old) configuration (on_row / on_t)
        N_in          = ~N_in;
        S_in          = ~S_in;
        W_input_logic = ~W_input_logic;
        free_wires();                          // ~z would be x: track_in stays z where an upper mux writes
        #1;
        cmp_outputs(nbad);
        fill_routes();
        nrb = 0;
        for (int i = 0; i < n_rt; i++) if (rt_recv[i] !== rt_sent[i]) nrb++;
        chk_int("T4 V2 = ~V1 with inverted selects waiting: outputs equal model G of the stored configuration and every route delivers its V2 bit, wrong bits + wrong routes", 0, nbad + nrb);
        // restore
        clear_on();
        apply_sel();
        zero_inputs();
    endtask

    // one value label of a directed picture: which 0 "R<idx+1> in=v", 1 "R<idx+1> out=v" (both in the route colour rcol,
    // idx = route index), 2 "W_in[idx]=v", 3 "E[idx]=v" (black)
    task automatic dz_val(input int fds, input int x, input int y, input int which, input int idx, input logic v);
        if (which < 2) $fwrite(fds, "<text x='%0d' y='%0d' font-family='monospace' font-size='10' fill='%s'>", x, y, rcol);
        else           $fwrite(fds, "<text x='%0d' y='%0d' font-family='monospace' font-size='10' fill='#000000'>", x, y);
        if (which == 0)      $fwrite(fds, "R%0d in=%b", idx + 1, v);
        else if (which == 1) $fwrite(fds, "R%0d out=%b", idx + 1, v);
        else if (which == 2) $fwrite(fds, "W_in[%0d]=%b", idx, v);
        else                 $fwrite(fds, "E[%0d]=%b", idx, v);
        $fwrite(fds, "</text>\n");
    endtask

    // the picture of a directed test: zoom on the W numbers involved (+-2) and the rows involved
    task automatic dz_draw(input int tag, input string title);
        int fds, tmn, tmx, tz0, tz1, nz, ncol, wpx, hpx, xx, yu, yl, yt, yb, xl, xr, kd, tv, idx, yy, nlines, ci, xb, nr, ycol, mm;
        bit okp;
        logic [7:0] lt;
        reg [8*256-1:0] name_s;
        string fc, res, sd, pc;
        okp  = (errors == dz_err0);
        lt   = 8'd97 + tag;
        $sformat(name_s, "%scb_directed_%c_%s.svg", out_dir, lt, app_name);
        fds = $fopen(name_s, "w");
        if (fds == 0) begin
            $display("[%s] cannot write cb_directed_%c_%s.svg (does the folder out_dir exist?)", app_name, lt, app_name);
        end else begin
            for (int ri = 0; ri < TR; ri++) zshow[ri] = 1'b0;
            tmn = WT;
            tmx = -1;
            for (int i = 0; i < n_on; i++) begin
                zshow[on_row[i]] = 1'b1;
                if (on_t[i] < tmn) tmn = on_t[i];
                if (on_t[i] > tmx) tmx = on_t[i];
            end
            for (int i = 0; i < dz_nx; i++) begin
                zshow[dz_xr[i]] = 1'b1;
                if (dz_xt[i] < tmn) tmn = dz_xt[i];
                if (dz_xt[i] > tmx) tmx = dz_xt[i];
            end
            for (int i = 0; i < n_rt; i++) begin
                if (rt_t[i] < tmn) tmn = rt_t[i];
                if (rt_t[i] > tmx) tmx = rt_t[i];
            end
            tz0 = tmn - 2;
            if (tz0 < 0) tz0 = 0;
            tz1 = tmx + 2;
            if (tz1 > WT - 1) tz1 = WT - 1;
            ncol = tz1 - tz0 + 1;
            // vertical layout: title, upper label band (one line per route), column header, grid, lower label band, table
            nr = n_rt;
            if (nr > MAXDR) nr = MAXDR;
            if (nr < 1) nr = 1;
            ycol = ZY0 + 13*nr + 4;                 // direction text of the column header
            yt   = ycol + 28;                       // top of the arrow region
            nz = 0;
            for (int ri = 0; ri < TR; ri++) begin
                if (zshow[ri]) begin
                    zy[ri] = yt + 6 + nz*ZRH;
                    nz++;
                end
            end
            yb = yt + 6 + nz*ZRH + 8;
            xl = ZXL;
            xr = ZX0 + ncol*ZC + 20;
            nlines = dz_nc*n_rt + 3;
            wpx = xr + 100;
            if (wpx < 1100) wpx = 1100;
            hpx = yb + 14 + 13*nr + 12 + 13*nlines + 10;
            $fwrite(fds, "<svg xmlns='http://www.w3.org/2000/svg' width='%0d' height='%0d' viewBox='0 0 %0d %0d'>\n", wpx, hpx, wpx, hpx);
            $fwrite(fds, "<rect x='0' y='0' width='%0d' height='%0d' fill='white'/>\n", wpx, hpx);
            // one arrowhead marker per route colour (ah0..ah7, same colours as set_col) and a grey one (ah8) for overwritten routes
            $fwrite(fds, "<defs>");
            for (int mi = 0; mi < 8; mi++) begin
                set_col(mi);
                $fwrite(fds, "<marker id='ah%0d' markerWidth='7' markerHeight='7' refX='6' refY='3.5' orient='auto'><path d='M0,0 L7,3.5 L0,7 z' fill='%s'/></marker>", mi, rcol);
            end
            $fwrite(fds, "<marker id='ah8' markerWidth='7' markerHeight='7' refX='6' refY='3.5' orient='auto'><path d='M0,0 L7,3.5 L0,7 z' fill='#999999'/></marker>");
            $fwrite(fds, "</defs>\n");
            if (okp) begin
                fc  = "#1a7f1a";
                res = "PASS";
            end else begin
                fc  = "#cc0000";
                res = "FAIL";
            end
            $fwrite(fds, "<text x='8' y='14' font-family='monospace' font-size='12' fill='%s'>%s  %s  [%s]</text>\n", fc, app_name, title, res);
            // column numbers and direction of each W number
            for (int ti = tz0; ti <= tz1; ti++) begin
                xx = ZX0 + (ti - tz0)*ZC;
                $fwrite(fds, "<text x='%0d' y='%0d' font-family='monospace' font-size='10'>%0d</text>\n", xx + 1, ycol + 22, ti);
                if (ti % 2 == 1) $fwrite(fds, "<text x='%0d' y='%0d' font-family='monospace' font-size='10' fill='#555555'>N&gt;S</text>\n", xx + 1, ycol + 10);
                else             $fwrite(fds, "<text x='%0d' y='%0d' font-family='monospace' font-size='10' fill='#555555'>S&gt;N</text>\n", xx + 1, ycol + 10);
            end
            // row labels and the mux sites of the shown rows
            for (int ri = 0; ri < TR; ri++) begin
                if (zshow[ri]) begin
                    if (ri < U) $fwrite(fds, "<text x='4' y='%0d' font-family='monospace' font-size='10'>U%0d</text>\n", zy[ri] + 14, ri);
                    else        $fwrite(fds, "<text x='4' y='%0d' font-family='monospace' font-size='10'>L%0d</text>\n", zy[ri] + 14, ri - U);
                    for (int ti = tz0; ti <= tz1; ti++)
                        if (mt[ri*WT + ti])
                            $fwrite(fds, "<rect x='%0d' y='%0d' width='%0d' height='%0d' fill='#eeeeee' stroke='#cccccc'/>\n", ZX0 + (ti - tz0)*ZC, zy[ri], ZC - 2, ZRH - 2);
                end
            end
            for (int i = 0; i < dz_nx; i++) begin
                $fwrite(fds, "<rect x='%0d' y='%0d' width='%0d' height='%0d' fill='#888888'/>\n", ZX0 + (dz_xt[i] - tz0)*ZC, zy[dz_xr[i]], ZC - 2, ZRH - 2);
                $fwrite(fds, "<text x='%0d' y='%0d' font-family='monospace' font-size='11' fill='white'>0</text>\n", ZX0 + (dz_xt[i] - tz0)*ZC + 3, zy[dz_xr[i]] + 14);
            end
            for (int i = 0; i < n_on; i++) begin
                $fwrite(fds, "<rect x='%0d' y='%0d' width='%0d' height='%0d' fill='#2ca02c'/>\n", ZX0 + (on_t[i] - tz0)*ZC, zy[on_row[i]], ZC - 2, ZRH - 2);
                $fwrite(fds, "<text x='%0d' y='%0d' font-family='monospace' font-size='11' fill='white'>1</text>\n", ZX0 + (on_t[i] - tz0)*ZC + 3, zy[on_row[i]] + 14);
            end
            // the routes, with arrows in the direction of travel, and the values of the last case
            ci = dz_nc - 1;
            for (int i = 0; i < n_rt && i < MAXDR; i++) begin
                set_col(i);
                if (dz_lost[i] == 1) begin
                    pc = "#999999";
                    sd = "stroke-dasharray='3,3'";
                    mm = 8;
                end else begin
                    pc = rcol;
                    sd = "";
                    mm = i % 8;
                end
                kd = rt_kind[i];
                tv = rt_t[i];
                xx = ZX0 + (tv - tz0)*ZC + ZC/2 + 5*(i % 3) - 5;
                if (kd == 1 || kd == 3) yu = zy[rt_ru[i]] + ZRH/2;
                else                    yu = 0;
                if (kd == 2 || kd == 3) yl = zy[U + rt_rl[i]] + ZRH/2;
                else                    yl = 0;
                if (kd == 0) begin
                    if (tv % 2 == 1) $fwrite(fds, "<polyline points='%0d,%0d %0d,%0d' fill='none' stroke='%s' stroke-width='2' %s marker-end='url(#ah%0d)'/>\n", xx, yt, xx, yb, pc, sd, mm);
                    else             $fwrite(fds, "<polyline points='%0d,%0d %0d,%0d' fill='none' stroke='%s' stroke-width='2' %s marker-end='url(#ah%0d)'/>\n", xx, yb, xx, yt, pc, sd, mm);
                end else if (kd == 1) begin
                    if (tv % 2 == 1) $fwrite(fds, "<polyline points='%0d,%0d %0d,%0d %0d,%0d' fill='none' stroke='%s' stroke-width='2' %s marker-end='url(#ah%0d)'/>\n", xl, yu, xx, yu, xx, yb, pc, sd, mm);
                    else             $fwrite(fds, "<polyline points='%0d,%0d %0d,%0d %0d,%0d' fill='none' stroke='%s' stroke-width='2' %s marker-end='url(#ah%0d)'/>\n", xl, yu, xx, yu, xx, yt, pc, sd, mm);
                end else if (kd == 2) begin
                    if (tv % 2 == 1) $fwrite(fds, "<polyline points='%0d,%0d %0d,%0d %0d,%0d' fill='none' stroke='%s' stroke-width='2' %s marker-end='url(#ah%0d)'/>\n", xx, yt, xx, yl, xr, yl, pc, sd, mm);
                    else             $fwrite(fds, "<polyline points='%0d,%0d %0d,%0d %0d,%0d' fill='none' stroke='%s' stroke-width='2' %s marker-end='url(#ah%0d)'/>\n", xx, yb, xx, yl, xr, yl, pc, sd, mm);
                end else begin
                    $fwrite(fds, "<polyline points='%0d,%0d %0d,%0d %0d,%0d %0d,%0d' fill='none' stroke='%s' stroke-width='2' %s marker-end='url(#ah%0d)'/>\n", xl, yu, xx, yu, xx, yl, xr, yl, pc, sd, mm);
                    if (tv % 2 == 1) $fwrite(fds, "<polyline points='%0d,%0d %0d,%0d' fill='none' stroke='%s' stroke-width='2' %s marker-end='url(#ah%0d)'/>\n", xx, yl, xx, yb, pc, sd, mm);
                end
                if (ci >= 0) begin
                    idx = ci*MAXDR + i;
                    // "R<n> in=v" at the entering end of the W number (label band above the grid for odd t, below for even t),
                    // "R<n> out=v" at the leaving end; one line per route (y staggered by the route index), at the route's column x
                    if (kd != 2 || dz_lost[i] == 0) begin
                        if (tv % 2 == 1) dz_val(fds, xx, ZY0 + 13*i, 0, i, dz_in[idx]);
                        else             dz_val(fds, xx, yb + 14 + 13*i, 0, i, dz_in[idx]);
                    end
                    if (kd == 0 || (kd == 1 && dz_lost[i] == 0) || (kd == 3 && tv % 2 == 1)) begin
                        if (tv % 2 == 1) dz_val(fds, xx, yb + 14 + 13*i, 1, i, dz_ex[idx]);
                        else             dz_val(fds, xx, ZY0 + 13*i, 1, i, dz_ex[idx]);
                    end
                    if (kd == 1 || kd == 3) dz_val(fds, xl + 2, yu - 3, 2, rt_ru[i], dz_s[idx]);
                    if ((kd == 2 || kd == 3) && dz_lost[i] == 0) dz_val(fds, xr + 3, yl + 3, 3, rt_rl[i], dz_r[idx]);
                end
            end
            // table of all cases
            yy = yb + 14 + 13*nr + 12;
            for (int c2 = 0; c2 < dz_nc; c2++) begin
                for (int i = 0; i < n_rt && i < MAXDR; i++) begin
                    idx = c2*MAXDR + i;
                    set_col(i);
                    $fwrite(fds, "<text x='8' y='%0d' font-family='monospace' font-size='11' fill='%s'>case %0d route %0d ", yy, rcol, c2 + 1, i + 1);
                    kname(fds, rt_kind[i]);
                    $fwrite(fds, " : ");
                    path_text(fds, i);
                    if (dz_lost[i] == 1) $fwrite(fds, "   sent %b, overwritten by the later W number</text>\n", dz_s[idx]);
                    else                 $fwrite(fds, "   sent %b received %b expected %b</text>\n", dz_s[idx], dz_r[idx], dz_e[idx]);
                    yy = yy + 13;
                end
            end
            xb = 8;
            if (dz_note == 1)      $fwrite(fds, "<text x='%0d' y='%0d' font-family='monospace' font-size='11'>note: two lower muxes at 1 in one lower row = clash, the later W number wins, check_legal reports rule 3</text>\n", xb, yy);
            else if (dz_note == 2) $fwrite(fds, "<text x='%0d' y='%0d' font-family='monospace' font-size='11'>note: the upper mux at 1 writes W_input_logic onto the line; the other upper mux of the column stays 0 (grey) and drives nothing (one shared wire, one writer)</text>\n", xb, yy);
            else if (dz_note == 3) $fwrite(fds, "<text x='%0d' y='%0d' font-family='monospace' font-size='11'>note: N_in to a lower row, S_in to another lower row and a free line work at the same time without touching each other</text>\n", xb, yy);
            else if (dz_note == 5) $fwrite(fds, "<text x='%0d' y='%0d' font-family='monospace' font-size='11'>note: two upper muxes at 1 on one W number = clash (rule 2, CB FATAL rule 2 expected); both write the one wire: pins differ = x, pins equal = the common value</text>\n", xb, yy);
            else if (dz_note == 6) $fwrite(fds, "<text x='%0d' y='%0d' font-family='monospace' font-size='11'>note: two lower muxes at 1 on one W number = clash (rule 4); both only read the line, so both E_output_logic bits equal the entering value</text>\n", xb, yy);
            else if (dz_note == 7) $fwrite(fds, "<text x='%0d' y='%0d' font-family='monospace' font-size='11'>note: routes at the far end of the grid (largest W numbers, last upper row, last lower row), each with 0 and with 1 on its source</text>\n", xb, yy);
            else                   $fwrite(fds, "<text x='%0d' y='%0d' font-family='monospace' font-size='11'>note: sent value at the source, received value at the destination</text>\n", xb, yy);
            yy = yy + 13;
            $fwrite(fds, "<text x='%0d' y='%0d' font-family='monospace' font-size='11'>boxes: green = mux at 1, grey = mux at 0, light = other mux site; arrows = direction of travel; labels show the values of the last case</text>\n", xb, yy);
            $fwrite(fds, "</svg>\n");
            $fclose(fds);
        end
    endtask

    // mux_locations_<app>.csv: row,group,index,block,col,wnum
    task automatic write_locations();
        int fdp, n, ix;
        string grp, bl;
        reg [8*256-1:0] name_p;
        $sformat(name_p, "%smux_locations_%s.csv", out_dir, app_name);
        fdp = $fopen(name_p, "w");
        if (fdp == 0) begin
            $display("[%s] cannot write mux_locations_%s.csv (does the folder out_dir exist?)", app_name, app_name);
        end else begin
            $fwrite(fdp, "row,group,index,block,col,wnum\n");
            n = 0;
            for (int r = 0; r < TR; r++) begin
                for (int t = 0; t < WT; t++) begin
                    if (mt[r*WT + t]) begin
                        if (r < U) begin
                            grp = "upper";
                            ix  = r;
                        end else begin
                            grp = "lower";
                            ix  = r - U;
                        end
                        if (t % 2 == 1) bl = "n2s";
                        else            bl = "s2n";
                        $fwrite(fdp, "%0d,%s,%0d,%s,%0d,%0d\n", r, grp, ix, bl, t/2, t);
                        n++;
                    end
                end
            end
            $fclose(fdp);
            $display("[%s] written: mux_locations_%s.csv (%0d muxes)", app_name, app_name, n);
            chk_int("S8 mux_locations file lists every mux", G_MUX, n);
        end
    endtask

    // Template for the user's own values: block,row,col,value. Written only if the file does not exist.
    task automatic write_init_template();
        int fdi, idx;
        string bname;
        reg [8*256-1:0] name_i;
        $sformat(name_i, "%smux_init_%s.csv", out_dir, app_name);
        fdi = $fopen(name_i, "r");
        if (fdi != 0) begin
            $fclose(fdi);
            $display("[%s] found mux_init_%s.csv, it will be applied at the end", app_name, app_name);
        end else begin
            fdi = $fopen(name_i, "w");
            if (fdi == 0) begin
                $display("[%s] cannot write mux_init_%s.csv (does the folder out_dir exist?)", app_name, app_name);
            end else begin
                $fwrite(fdi, "block,row,col,value\n");
                for (int blk = 0; blk < 2; blk++) begin
                    if (blk == 0) bname = "n2s";
                    else          bname = "s2n";
                    for (int r = 0; r < TR; r++) begin
                        for (int c = 0; c < W; c++) begin
                            idx = r*W + c;
                            if (blk == 0) begin
                                if (sm_n[idx] === 1'b1) $fwrite(fdi, "%s,%0d,%0d,x\n", bname, r, c);
                            end else begin
                                if (sm_s[idx] === 1'b1) $fwrite(fdi, "%s,%0d,%0d,x\n", bname, r, c);
                            end
                        end
                    end
                end
                $fclose(fdi);
                $display("[%s] written: template mux_init_%s.csv (every mux has value x). Set values 0 or 1 and run again", app_name, app_name);
            end
        end
    endtask

    // Applies mux_init_<app>.csv (block,row,col,value; commas, spaces and tabs separate the fields; x or unlisted = no value).
    task automatic load_init_file();
        int fdi, nread, n_ok, row_i, col_i, dir_i, idx, n_set, n_none, n_skip, bad;
        bit has_mux;
        reg [8*256-1:0] name_i, line;
        reg [8*8-1:0]   blk_s, val_s;
        $sformat(name_i, "%smux_init_%s.csv", out_dir, app_name);
        fdi = $fopen(name_i, "r");
        if (fdi == 0) begin
            $display("[%s] mux_init_%s.csv not found: no values applied", app_name, app_name);
        end else begin
            select_N2S = {TR*W{1'bx}};
            select_S2N = {TR*W{1'bx}};
            n_set  = 0;
            n_none = 0;
            n_skip = 0;
            while (!$feof(fdi)) begin
                nread = $fgets(line, fdi);
                if (nread > 0) begin
                    for (int b = 0; b < 256; b++) begin
                        if (line[8*b +: 8] == 8'h2C || line[8*b +: 8] == 8'h0D || line[8*b +: 8] == 8'h09)
                            line[8*b +: 8] = 8'h20;
                    end
                    n_ok = $sscanf(line, "%s %d %d %s", blk_s, row_i, col_i, val_s);
                    if (n_ok == 4) begin
                        if (blk_s == "n2s" || blk_s == "N2S")      dir_i = 0;
                        else if (blk_s == "s2n" || blk_s == "S2N") dir_i = 1;
                        else                                       dir_i = -1;
                        idx = row_i*W + col_i;
                        if (dir_i < 0 || row_i < 0 || row_i >= TR || col_i < 0 || col_i >= W) begin
                            n_skip++;
                        end else begin
                            if (dir_i == 0) has_mux = (sm_n[idx] === 1'b1);
                            else            has_mux = (sm_s[idx] === 1'b1);
                            if (!has_mux) begin
                                $display("[%s] mux_init: no mux at (%0d,%0d) in this block, line ignored", app_name, row_i, col_i);
                                n_skip++;
                            end else if (val_s == "1" || val_s == "0") begin
                                if (dir_i == 0) select_N2S[idx] = (val_s == "1");
                                else            select_S2N[idx] = (val_s == "1");
                                n_set++;
                            end else begin
                                n_none++;
                            end
                        end
                    end
                end
            end
            $fclose(fdi);
            pulse();
            $display("[%s] mux_init_%s.csv applied: %0d muxes got a value, %0d listed with x, %0d lines ignored (not a mux or unknown block)",
                     app_name, app_name, n_set, n_none, n_skip);
            st_n = dut.u_n2s.sel_state;
            st_s = dut.u_s2n.sel_state;
            bad = 0;
            for (int i = 0; i < TR*W; i++) begin
                if (sm_n[i] === 1'b1 && (st_n[i] !== select_N2S[i])) bad++;
                if (sm_s[i] === 1'b1 && (st_s[i] !== select_S2N[i])) bad++;
            end
            chk_int("S8 the latches hold the values loaded from mux_init (differences)", 0, bad);
        end
    endtask

    // ---------------------------------------------------------------- main sequence
    initial done = 1'b0;

    initial begin
        @(posedge start);
        if (VARIANT == 0)      app_name = "clb_clb";
        else if (VARIANT == 1) app_name = "clb_dsp";
        else if (VARIANT == 2) app_name = "dsp_clb";
        else                   app_name = "clb_clb_ov1s3";
        if (!$value$plusargs("seed=%d", seed_base)) seed_base = 1;
        seed_v = seed_base + VARIANT;
        rv = $urandom(seed_v);
        $display("[%s] ---- application %0d (overlapping_factor=%0d, lower_shift=%0d): W=%0d, %0d W numbers, %0d upper rows, %0d lower rows, random seed %0d",
                 app_name, APP, OVF, LSH, W, WT, U, L, seed_base);

        build_layout();

        s1_placement();
        s2_latches();
        s3_passthrough();
        write_locations();
        if (RUN_INIT_FILE) write_init_template();
        s5_directed();
        s6_selftest();
        s7_random();
        draw_state(1, 0);
        if (RUN_INIT_FILE) load_init_file();

        $display("[%s] finished: %0d errors", app_name, errors);
        n_errors = errors;
        done     = 1'b1;
    end

endmodule


// =====================================================================================================
// Top level: runs the selected applications one after the other.
//   Compile with the design, elements.sv (mux_2, DLatch) and this file; the simulation top is tb_connection_box.
// =====================================================================================================
module tb_connection_box;

    localparam bit RUN_CLB_CLB       = 1'b1;   // APP 0
    localparam bit RUN_CLB_DSP       = 1'b1;   // APP 1
    localparam bit RUN_DSP_CLB       = 1'b1;   // APP 2
    localparam bit RUN_CLB_CLB_SHIFT = 1'b1;   // APP 0 with overlapping_factor = 1, lower_shift = 3

    logic [3:0]  start = 4'b0000;
    wire  [3:0]  done;
    wire  [31:0] errs0, errs1, errs2, errs3;
    int          total;

    generate
        if (RUN_CLB_CLB) begin : g_clb_clb
            tb_app #(.VARIANT(0)) t (.start(start[0]), .done(done[0]), .n_errors(errs0));
        end else begin : g_clb_clb_off
            assign done[0] = 1'b1;
            assign errs0   = 32'd0;
        end
        if (RUN_CLB_DSP) begin : g_clb_dsp
            tb_app #(.VARIANT(1)) t (.start(start[1]), .done(done[1]), .n_errors(errs1));
        end else begin : g_clb_dsp_off
            assign done[1] = 1'b1;
            assign errs1   = 32'd0;
        end
        if (RUN_DSP_CLB) begin : g_dsp_clb
            tb_app #(.VARIANT(2)) t (.start(start[2]), .done(done[2]), .n_errors(errs2));
        end else begin : g_dsp_clb_off
            assign done[2] = 1'b1;
            assign errs2   = 32'd0;
        end
        if (RUN_CLB_CLB_SHIFT) begin : g_clb_clb_shift
            tb_app #(.VARIANT(3)) t (.start(start[3]), .done(done[3]), .n_errors(errs3));
        end else begin : g_clb_clb_shift_off
            assign done[3] = 1'b1;
            assign errs3   = 32'd0;
        end
    endgenerate

    initial begin
        #1;
        start[0] = 1'b1;
        wait (done[0] === 1'b1);
        start[1] = 1'b1;
        wait (done[1] === 1'b1);
        start[2] = 1'b1;
        wait (done[2] === 1'b1);
        start[3] = 1'b1;
        wait (done[3] === 1'b1);
        total = errs0 + errs1 + errs2 + errs3;
        $display("==== all selected applications finished: %0d errors ====", total);
        $finish;
    end

endmodule
