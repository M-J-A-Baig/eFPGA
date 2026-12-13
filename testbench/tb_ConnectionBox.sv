`timescale 1ps/1ps

// =====================================================================================================
// Testbench for ConnectionBox.sv
//
//   Simulation top : tb_connection_box   (runs the CLB, then the DSP, then the two small test layouts)
//   Files needed   : elements.sv (mux_2, DLatch), ConnectionBox.sv, this file
//
// TEST 3 (active): three sets of random muxes, CLB only. Per set, 2 upper and 2 lower muxes are chosen at random in EACH block
//   (n2s and s2n), so 8 route muxes per set (seed T3_SEED, so a run can be repeated). "No overlap" means: no W_input_logic
//   line, no E_output_logic line and (in one block) no vertical line is used by two routes of a set, so every route has its
//   own source and the expected value of a route is just its source. The muxes are set to 1 (all others 0), then 4 random
//   0/1 data vectors are sent and every route is checked.
//   Files written: mux_state_set1_clb / set2 / set3 (.txt/.svg) and mux_test3_routes_clb.csv in out_dir.
// TEST 2 (commented out in the main sequence): connection test, CLB only. Sets 4 muxes to 1 and sends two input patterns through the four routes:
//   A: W_input_logic[2] -> n2s mux(2,4) -> S_routing_fabric_out[4]
//   B: W_input_logic[5] -> s2n mux(5,10) -> N_routing_fabric_out[10]
//   C: N_routing_fabric_in[279] -> n2s mux(139,279) -> E_output_logic[0]
//   D: S_routing_fabric_in[280] -> s2n mux(140,280) -> E_output_logic[1]
//   Files written: mux_state_initial_clb.txt/.svg and mux_state_final_clb.txt/.svg in out_dir
//   (with sim\run_vivado.bat that is sim\out\).
// TEST 1 (steps 1-6 described below) is commented out in the main sequence.
//
// FOR EACH APPLICATION (clb = APP 0, dsp = APP 1, ref = APP 2, ovl = APP 3) IT DOES, IN THIS ORDER
//   1. reads from the design where its muxes really are            (dut.u_xxx.site_map)
//   2. checks the layout   : the number of muxes, no gap between the two blocks, no empty W line,
//                            every position equals the placement rule
//   3. writes the layout   : mux_map_<app>.txt / .svg       picture of where the muxes are
//                            mux_locations_<app>.csv        every mux, e.g.  "mux(2,3) => n2s, clb in"
//                            mux_init_<app>.csv             template for YOUR values (only if it does not exist yet)
//   4. tests every mux     : one mux at a time is set to 1, and the outputs are compared with what that mux must do
//   5. applies YOUR values : from mux_init_<app>.csv (a mux without a value keeps x)
//   6. at the END writes   : mux_values_<app>.txt / .svg    the value in every mux's latch at the end of the simulation,
//                            read from the design. green = 1, grey = 0, RED = no value given
//
// WHAT A MUX DOES (value 1 connects, value 0 carries the previous value on)
//   upper mux (side "in") : 1 = the horizontal line W_input_logic[line] drives the vertical line (W line) of its column
//                           0 = the vertical line keeps the value it already has (from the mux above it, or from the input)
//   lower mux (side "out"): 1 = the vertical line of its column drives the horizontal output E_output_logic[line]
//                           0 = the horizontal output keeps the value it already has (from the mux to its left, or 0)
//   Muxes of one chain are in series: if two are 1, the later one wins. No value (x) on a mux gives x where its inputs differ.
//
// THE FILES
//   mux_map_<app>.txt/.svg   both blocks side by side: left half = n2s (north to south), right half = s2n (south to north).
//                            Upper rows on top (blue), lower rows under the grey line (orange). txt: * = mux, . = no mux.
//   mux_locations_<app>.csv  label,block,app,side,row,col,line,select_index
//                              label        mux(row,col) => block, app side        e.g. mux(2,3) => n2s, clb in
//                              block        n2s or s2n          side  in = upper row, out = lower row
//                              row, col     position in the picture (row 0 = top). Lower rows continue after the upper rows.
//                              line         the horizontal line of this mux: W_input_logic[line] for in, E_output_logic[line] for out
//                                           (line = row for in, line = row - number of upper rows for out)
//                              select_index the bit of select_n2s / select_s2n that holds this mux's value (= row * W + col)
//   mux_init_<app>.csv       block,row,col,value    one mux per line, value 0, 1 or x. Copy rows from mux_locations_<app>.csv.
//                            Commas, spaces and tabs all separate the fields. A mux that is not listed, or has x, has no value.
//                            The first run writes a template with every mux at x: edit it, then run again.
//   mux_values_<app>.txt/.svg  txt: 1 / 0 / x / .     svg: green / grey / RED / empty
//
// WHERE THE FILES GO: the folder out_dir below ("" = the simulator's working folder; in Vivado that is
//   <project>.sim/sim_1/behav/xsim/). The init file is read from the same folder.
//
// VALID POSITIONS (the same in the left block n2s and in the right block s2n; row r, column c)
//   clb : columns 0..595.  Upper rows 0..138, row r has muxes in columns 2r..2r+2.
//         Lower rows 139..218 (line = row - 139 = k), row 139+k has muxes in columns 279+k, 358+k, 437+k, 516+k.
//   dsp : columns 0..433.  Upper rows 0..49,  row r has muxes in columns 2r..2r+2.
//         Lower rows 50..133 (line = row - 50 = k), row 50+k has muxes in columns 101+k, 184+k, 267+k, 350+k.
//   ref : columns 0..29.   Upper rows 0..7,   row r has muxes in columns 2r..2r+2.
//         Lower rows 8..11 (line = row - 8 = k), row 8+k has muxes in columns 17+k, 20+k, 23+k, 26+k.
//   ovl : columns 0..24.   Upper rows 0..5,   row r has muxes in columns 2r..2r+3.
//         Lower rows 6..10 (line = row - 6 = k), row 6+k has muxes in columns 14+k, 17+k, 20+k.
// =====================================================================================================

module tb_app #(
    parameter int APP = 0
)(
    input  logic        start,      // the top level raises this to start the run
    output logic        done,       // goes high when the run is finished
    output logic [31:0] n_errors
);

    // ---------------------------------------------------------------- SETTINGS
    localparam bit RUN_TEST_EACH_MUX = 1'b1;    // 1 = step 4, test every mux
    localparam bit RUN_INIT_FILE     = 1'b1;    // 1 = steps 3 (template) and 5 (apply mux_init_<app>.csv)
    // Folder for ALL files written and read. It must exist and end with /  (use / also on Windows).
    // Example: "C:/Users/me/eFPGA/testbench/out/"      "" = the simulator's working folder
    string out_dir = "";

    // ---------------------------------------------------------------- geometry of the chosen application
    // It sizes the testbench vectors and the expected values and must equal the preset inside ConnectionBox.sv.
    // The design itself is given only the number APP.
    localparam int W                  = (APP == 0) ? 596 : (APP == 1) ? 434 : (APP == 2) ? 30 : 25;
    localparam int FC_SCALE           = (APP <= 1) ? 1000 : 100;
    localparam int FC_IN              = (APP <= 1) ? 5 : (APP == 2) ? 7 : 14;
    localparam int FC_OUT             = (APP == 0) ? 6 : (APP == 1) ? 8 : (APP == 2) ? 12 : 10;
    localparam int OVERLAPPING_FACTOR = (APP == 3) ? 2 : 1;
    localparam int CLB_OUTPUT_CB_IN   = (APP == 0) ? 139 : (APP == 1) ? 50 : (APP == 2) ? 8 : 6;    // upper rows
    localparam int LOWER_SHIFT        = 0;
    localparam int CLB_IN_CB_OUT      = (APP == 0) ? 80 : (APP == 1) ? 84 : (APP == 2) ? 4 : 5;     // lower rows

    localparam int TOTAL_ROWS  = CLB_OUTPUT_CB_IN + CLB_IN_CB_OUT;
    localparam int MUX_PER_UP  = (W*FC_IN  + FC_SCALE - 1)/FC_SCALE;
    localparam int MUX_PER_LOW = (W*FC_OUT + FC_SCALE - 1)/FC_SCALE;
    localparam int EXPECTED    = 2*(CLB_OUTPUT_CB_IN*MUX_PER_UP + CLB_IN_CB_OUT*MUX_PER_LOW);   // both blocks

    // The placement rule, derived here from the testbench's own constants (not from the design's code).
    localparam int RULE_STRIDE = MUX_PER_UP - OVERLAPPING_FACTOR;                                // upper rows advance by this
    localparam int RULE_PITCH  = CLB_IN_CB_OUT - OVERLAPPING_FACTOR;                             // lower diagonals advance by this
    localparam int RULE_START  = (CLB_OUTPUT_CB_IN - 1)*RULE_STRIDE + MUX_PER_UP + LOWER_SHIFT;  // first lower mux

    localparam int N2S = 0;     // left block : north -> south
    localparam int S2N = 1;     // right block: south -> north

    localparam int CELL = (2*W <= 120) ? 14 : (W <= 300) ? 6 : 4;     // pixels per mux in the pictures

    // ---------------------------------------------------------------- DUT connections
    logic                        cfg_flag      = 1'b0;
    logic [W-1:0]                N_in          = '0;    // drives the left block's tracks
    logic [W-1:0]                S_in          = '0;    // drives the right block's tracks
    wire  [W-1:0]                S_out;                 // left block result
    wire  [W-1:0]                N_out;                 // right block result
    logic [CLB_OUTPUT_CB_IN-1:0] W_input_logic = '0;
    wire  [CLB_IN_CB_OUT-1:0]    E_output_logic;
    // The value of every mux. No value = x: only the muxes you give a value get one.
    logic [TOTAL_ROWS*W-1:0]     select_N2S    = 'x;
    logic [TOTAL_ROWS*W-1:0]     select_S2N    = 'x;

    ConnectionBox #(
        .APP(APP)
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
    string app_name;                                  // clb, dsp, ref or ovl, set at the start of the run
    int    errors = 0;
    int    n_probe_fail = 0;
    int    draw_set = 0;                              // TEST 3: the set number draw(4) writes into the file name (set by the caller)
    logic [TOTAL_ROWS*W-1:0] site_n2s = '0;           // 1 where the left block has a mux
    logic [TOTAL_ROWS*W-1:0] site_s2n = '0;           // 1 where the right block has a mux

    // ---------------------------------------------------------------- small helpers
    // Load every mux value into its latch: raise cfg_flag for one time step, then lower it.
    task automatic pulse();
        cfg_flag = 1'b1;
        #1;
        cfg_flag = 1'b0;
        #1;
    endtask

    // Give every mux the same value v (0, or x = no value) and load it.
    task automatic set_all(input logic v);
        select_N2S = {TOTAL_ROWS*W{v}};
        select_S2N = {TOTAL_ROWS*W{v}};
        pulse();
    endtask

    // Print PASS or FAIL for one check and count the failures.
    task automatic report(input string what, input bit ok);
        if (ok) begin
            $display("[%s] PASS: %s", app_name, what);
        end else begin
            $display("[%s] FAIL: %s", app_name, what);
            errors++;
        end
    endtask

    // ---------------------------------------------------------------- step 1 and 2: where the muxes are
    // Where the muxes are, read from the design: site_map is 1 at every position where the design really generated a mux.
    task automatic fill_layout();
        for (int r = 0; r < TOTAL_ROWS; r++) begin
            for (int c = 0; c < W; c++) begin
                site_n2s[r*W + c] = (dut.u_n2s.site_map[r*W + c] === 1'b1);
                site_s2n[r*W + c] = (dut.u_s2n.site_map[r*W + c] === 1'b1);
            end
        end
    endtask

    // 1 where the placement rule puts a mux
    function automatic bit rule_site(input int row, input int col);
        int r, k;
        bit hit;
        hit = 1'b0;
        if (row < CLB_OUTPUT_CB_IN) begin
            hit = (col >= row*RULE_STRIDE) && (col < row*RULE_STRIDE + MUX_PER_UP);
        end else begin
            r = row - CLB_OUTPUT_CB_IN;
            for (k = 0; k < MUX_PER_LOW; k++)
                if (col == RULE_START + r + k*RULE_PITCH) hit = 1'b1;
        end
        return hit;
    endfunction

    // The four layout checks.
    task automatic check_layout();
        int count, bad, empty, first_empty;
        bit has, last_col, first_col;
        count       = 0;
        bad         = 0;
        empty       = 0;
        first_empty = -1;
        last_col    = 1'b0;
        first_col   = 1'b0;
        for (int r = 0; r < TOTAL_ROWS; r++) begin
            for (int c = 0; c < W; c++) begin
                if (site_n2s[r*W + c]) count++;
                if (site_s2n[r*W + c]) count++;
                if (site_n2s[r*W + c] !== rule_site(r, c)) bad++;
                if (site_s2n[r*W + c] !== rule_site(r, c)) bad++;
            end
            if (site_n2s[r*W + (W-1)]) last_col  = 1'b1;
            if (site_s2n[r*W + 0])     first_col = 1'b1;
        end
        for (int c = 0; c < W; c++) begin
            has = 1'b0;
            for (int r = 0; r < TOTAL_ROWS; r++) begin
                if (site_n2s[r*W + c]) has = 1'b1;
            end
            if (!has) begin
                if (empty == 0) first_empty = c;
                empty++;
            end
        end
        $display("[%s] muxes found in the design: %0d (expected %0d)", app_name, count, EXPECTED);
        report("layout: the number of muxes is as expected and all lie inside W", count == EXPECTED);
        report("layout: no gap between the blocks (block 1 ends with a mux in column W-1, block 2 starts in column W)", last_col && first_col);
        report("layout: no empty W line (every column has at least one mux)", empty == 0);
        report("layout: every position of both blocks equals the placement rule", bad == 0);
        if (empty != 0) $display("[%s]   %0d empty W lines, the first at column %0d", app_name, empty, first_empty);
        if (bad != 0)   $display("[%s]   %0d positions differ from the placement rule", app_name, bad);
    endtask

    // The valid positions, from the constants above.
    task automatic print_info();
        $display("[%s] valid positions (the same in both blocks: n2s = left block, s2n = right block)", app_name);
        $display("[%s]   columns    : 0 .. %0d", app_name, W - 1);
        $display("[%s]   upper rows : 0 .. %0d  (line = row), %0d muxes per row, row r has columns r*%0d .. r*%0d+%0d",
                 app_name, CLB_OUTPUT_CB_IN - 1, MUX_PER_UP, RULE_STRIDE, RULE_STRIDE, MUX_PER_UP - 1);
        $display("[%s]   lower rows : %0d .. %0d  (line = row - %0d), %0d muxes per row, row %0d+k has its first mux in column %0d+k, then every %0d columns",
                 app_name, CLB_OUTPUT_CB_IN, TOTAL_ROWS - 1, CLB_OUTPUT_CB_IN, MUX_PER_LOW, CLB_OUTPUT_CB_IN, RULE_START, RULE_PITCH);
    endtask

    // ---------------------------------------------------------------- step 3: the files that describe the layout
    // Every mux of both blocks, one line each:  "mux(row,col) => block, app side",block,app,side,row,col,line,select_index
    task automatic write_locations();
        int fdp, idx, n, ln;
        string bname, side;
        reg [8*256-1:0] name_p;
        $sformat(name_p, "%smux_locations_%s.csv", out_dir, app_name);
        fdp = $fopen(name_p, "w");
        if (fdp == 0) begin
            $display("[%s] cannot write mux_locations_%s.csv (does the folder out_dir exist?)", app_name, app_name);
        end else begin
            $fwrite(fdp, "label,block,app,side,row,col,line,select_index\n");
            n = 0;
            for (int blk = 0; blk < 2; blk++) begin
                if (blk == 0) bname = "n2s";
                else          bname = "s2n";
                for (int r = 0; r < TOTAL_ROWS; r++) begin
                    for (int c = 0; c < W; c++) begin
                        idx = r*W + c;
                        if ((blk == 0) ? site_n2s[idx] : site_s2n[idx]) begin
                            if (r < CLB_OUTPUT_CB_IN) begin
                                side = "in";
                                ln   = r;
                            end else begin
                                side = "out";
                                ln   = r - CLB_OUTPUT_CB_IN;
                            end
                            $fwrite(fdp, "\"mux(%0d,%0d) => %s, %s %s\",%s,%s,%s,%0d,%0d,%0d,%0d\n",
                                    r, c, bname, app_name, side, bname, app_name, side, r, c, ln, idx);
                            n++;
                        end
                    end
                end
            end
            $fclose(fdp);
            $display("[%s] written: mux_locations_%s.csv (%0d muxes)", app_name, app_name, n);
        end
    endtask

    // Draws both blocks side by side as text and as a picture, one cell per position, at the exact position.
    //   mode 0 : where the muxes are         -> mux_map_<app>.txt / .svg      (blue = upper mux, orange = lower mux)
    //   mode 1 : the value in every latch    -> mux_values_<app>.txt / .svg   (green = 1, grey = 0, RED = no value)
    //   mode 2 : like mode 1, initial state  -> mux_state_initial_<app>.txt / .svg  (TEST 2, before any value is loaded)
    //   mode 3 : like mode 1, final state    -> mux_state_final_<app>.txt / .svg    (TEST 2, after setting the 4 route muxes)
    //   mode 4 : like mode 1, TEST 3 set N   -> mux_state_set<N>_<app>.txt / .svg      (N = draw_set, set by the caller)
    // The values are read from the latches inside the design (dut.u_xxx.sel_state), not from the testbench.
    task automatic draw(input int mode);
        int fdt, fds, px, py, idx, wpx, hpx, n_red;
        string fillc, textc;
        reg [8*256-1:0] name_t, name_s;
        logic v;
        logic [7:0] ch;
        bit site;

        if (mode == 0) begin
            $sformat(name_t, "%smux_map_%s.txt", out_dir, app_name);
            $sformat(name_s, "%smux_map_%s.svg", out_dir, app_name);
        end else if (mode == 2) begin
            $sformat(name_t, "%smux_state_initial_%s.txt", out_dir, app_name);
            $sformat(name_s, "%smux_state_initial_%s.svg", out_dir, app_name);
        end else if (mode == 3) begin
            $sformat(name_t, "%smux_state_final_%s.txt", out_dir, app_name);
            $sformat(name_s, "%smux_state_final_%s.svg", out_dir, app_name);
        end else if (mode == 4) begin
            $sformat(name_t, "%smux_state_set%0d_%s.txt", out_dir, draw_set, app_name);
            $sformat(name_s, "%smux_state_set%0d_%s.svg", out_dir, draw_set, app_name);
        end else begin
            $sformat(name_t, "%smux_values_%s.txt", out_dir, app_name);
            $sformat(name_s, "%smux_values_%s.svg", out_dir, app_name);
        end
        fdt   = $fopen(name_t, "w");
        fds   = $fopen(name_s, "w");
        n_red = 0;
        if (fdt == 0 || fds == 0) begin
            $display("[%s] cannot write the picture files (does the folder out_dir exist?)", app_name);
        end else begin
            wpx = 2*W*CELL + 20;
            hpx = TOTAL_ROWS*CELL + 50;
            $fwrite(fds, "<svg xmlns='http://www.w3.org/2000/svg' width='%0d' height='%0d' viewBox='0 0 %0d %0d'>\n", wpx, hpx, wpx, hpx);
            $fwrite(fds, "<rect x='0' y='0' width='%0d' height='%0d' fill='white'/>\n", wpx, hpx);
            if (mode == 0)
                $fwrite(fds, "<text x='10' y='16' font-family='monospace' font-size='12'>%s APP %0d W=%0d: where the muxes are    blue = upper (in) mux, orange = lower (out) mux</text>\n", app_name, APP, W);
            else if (mode == 2)
                $fwrite(fds, "<text x='10' y='16' font-family='monospace' font-size='12'>%s APP %0d W=%0d: mux values, initial state (before any value is loaded)    green 1, grey 0, RED no value</text>\n", app_name, APP, W);
            else if (mode == 3)
                $fwrite(fds, "<text x='10' y='16' font-family='monospace' font-size='12'>%s APP %0d W=%0d: mux values after setting the 4 route muxes    green 1, grey 0, RED no value</text>\n", app_name, APP, W);
            else if (mode == 4)
                $fwrite(fds, "<text x='10' y='16' font-family='monospace' font-size='12'>%s APP %0d W=%0d: mux values, TEST 3 set %0d: the random route muxes are 1    green 1, grey 0, RED no value</text>\n", app_name, APP, W, draw_set);
            else
                $fwrite(fds, "<text x='10' y='16' font-family='monospace' font-size='12'>%s APP %0d W=%0d: mux values at the end of the simulation    green 1, grey 0, RED no value</text>\n", app_name, APP, W);
            $fwrite(fds, "<text x='10' y='32' font-family='monospace' font-size='12'>block 1 (n2s): north to south</text>\n");
            $fwrite(fds, "<text x='%0d' y='32' font-family='monospace' font-size='12'>block 2 (s2n): south to north</text>\n", 10 + W*CELL);

            for (int r = 0; r < TOTAL_ROWS; r++) begin
                for (int blk = 0; blk < 2; blk++) begin
                    for (int c = 0; c < W; c++) begin
                        idx = r*W + c;
                        if (blk == 0) begin
                            site = site_n2s[idx];
                            v    = dut.u_n2s.sel_state[idx];
                        end else begin
                            site = site_s2n[idx];
                            v    = dut.u_s2n.sel_state[idx];
                        end
                        if (!site)           ch = ".";
                        else if (mode == 0)  ch = "*";
                        else if (v === 1'b1) ch = "1";
                        else if (v === 1'b0) ch = "0";
                        else                 ch = "x";
                        $fwrite(fdt, "%c", ch);
                        if (site) begin
                            if (mode == 0) begin
                                if (r < CLB_OUTPUT_CB_IN) fillc = "#1f5fbf";
                                else                      fillc = "#e07b00";
                                textc = "white";
                            end else if (ch == "1") begin
                                fillc = "#2e9d4a";
                                textc = "white";
                            end else if (ch == "0") begin
                                fillc = "#b8bcc4";
                                textc = "#222222";
                            end else begin
                                fillc = "#d62728";
                                textc = "white";
                                n_red++;
                            end
                            px = 10 + (blk*W + c)*CELL;
                            py = 40 + r*CELL;
                            $fwrite(fds, "<rect x='%0d' y='%0d' width='%0d' height='%0d' fill='%s'/>\n", px, py, CELL-1, CELL-1, fillc);
                            if (mode != 0 && CELL >= 12)
                                $fwrite(fds, "<text x='%0d' y='%0d' font-family='monospace' font-size='10' text-anchor='middle' fill='%s'>%c</text>\n",
                                        px + CELL/2, py + CELL - 4, textc, ch);
                        end
                    end
                end
                $fwrite(fdt, "\n");
            end

            $fwrite(fds, "<line x1='%0d' y1='36' x2='%0d' y2='%0d' stroke='#222222' stroke-width='1'/>\n", 10 + W*CELL, 10 + W*CELL, 40 + TOTAL_ROWS*CELL);
            $fwrite(fds, "<line x1='10' y1='%0d' x2='%0d' y2='%0d' stroke='gray' stroke-width='1'/>\n", 40 + CLB_OUTPUT_CB_IN*CELL, 10 + 2*W*CELL, 40 + CLB_OUTPUT_CB_IN*CELL);
            $fwrite(fds, "</svg>\n");
            $fclose(fdt);
            $fclose(fds);
            if (mode == 0)
                $display("[%s] written: mux_map_%s.txt and .svg", app_name, app_name);
            else if (mode == 2)
                $display("[%s] written: mux_state_initial_%s.txt and .svg (%0d muxes without a value are red)", app_name, app_name, n_red);
            else if (mode == 3)
                $display("[%s] written: mux_state_final_%s.txt and .svg (%0d muxes without a value are red)", app_name, app_name, n_red);
            else if (mode == 4)
                $display("[%s] written: mux_state_set%0d_%s.txt and .svg (%0d muxes without a value are red)", app_name, draw_set, app_name, n_red);
            else
                $display("[%s] written: mux_values_%s.txt and .svg (the values at the end of the simulation; %0d muxes without a value are red)", app_name, app_name, n_red);
        end
    endtask

    // ---------------------------------------------------------------- step 4: test every mux
    // One mux is 1, all others are 0. Inputs are chosen so that the right outputs can only be produced by the right wiring.
    //   upper mux, pattern 0: only horizontal line "line" is 1      -> only the vertical line of its column becomes 1
    //   upper mux, pattern 1: every other horizontal line is 1       -> its vertical line stays 0 (it carries its own line, which is 0)
    //   lower mux           : only the vertical line of its column is 1 -> only E_output_logic[line] becomes 1
    // Everything else must pass through unchanged (vertical lines) or stay 0 (lower outputs).
    task automatic probe(input int blk, input int row, input int col, input int pattern);
        logic [W-1:0] exp_n, exp_s;
        logic [CLB_IN_CB_OUT-1:0] exp_e;
        int w_s, w_n, w_e;
        N_in          = '0;
        S_in          = '0;
        W_input_logic = '0;
        if (row < CLB_OUTPUT_CB_IN) begin
            if (pattern == 0) begin
                W_input_logic[row] = 1'b1;
            end else begin
                W_input_logic      = '1;
                W_input_logic[row] = 1'b0;
            end
        end else begin
            if (blk == N2S) N_in[col] = 1'b1;
            else            S_in[col] = 1'b1;
        end
        #1;
        exp_n = N_in;                                   // vertical lines pass through ...
        exp_s = S_in;
        exp_e = '0;                                     // ... lower outputs stay 0 ...
        if (row < CLB_OUTPUT_CB_IN) begin               // ... except what this one mux does
            if (blk == N2S) exp_n[col] = W_input_logic[row];
            else            exp_s[col] = W_input_logic[row];
        end else begin
            if (blk == N2S) exp_e[row - CLB_OUTPUT_CB_IN] = N_in[col];
            else            exp_e[row - CLB_OUTPUT_CB_IN] = S_in[col];
        end
        w_s = (S_out !== exp_n);
        w_n = (N_out !== exp_s);
        w_e = (E_output_logic !== exp_e);
        if (w_s != 0 || w_n != 0 || w_e != 0) begin
            if (n_probe_fail < 10)
                $display("[%s] FAIL: mux(%0d,%0d) in block %0d, pattern %0d: S_out wrong=%0d, N_out wrong=%0d, E_output_logic wrong=%0d",
                         app_name, row, col, blk, pattern, w_s, w_n, w_e);
            n_probe_fail++;
        end
    endtask

    task automatic test_each_mux();
        int n_tested, idx;
        n_probe_fail = 0;
        n_tested     = 0;
        set_all(1'b0);                                  // every mux = 0
        for (int blk = 0; blk < 2; blk++) begin
            for (int r = 0; r < TOTAL_ROWS; r++) begin
                for (int c = 0; c < W; c++) begin
                    idx = r*W + c;
                    if ((blk == 0) ? site_n2s[idx] : site_s2n[idx]) begin
                        if (blk == 0) select_N2S[idx] = 1'b1;
                        else          select_S2N[idx] = 1'b1;
                        pulse();                        // this mux = 1
                        probe(blk, r, c, 0);
                        if (r < CLB_OUTPUT_CB_IN) probe(blk, r, c, 1);
                        if (blk == 0) select_N2S[idx] = 1'b0;
                        else          select_S2N[idx] = 1'b0;
                        n_tested++;
                    end
                end
            end
        end
        set_all(1'b0);
        $display("[%s] tested %0d muxes one by one, %0d wrong results", app_name, n_tested, n_probe_fail);
        report("every mux connects the right horizontal and vertical line when it is 1 and carries the previous value when it is 0", n_probe_fail == 0);
    endtask

    // ---------------------------------------------------------------- TEST 2: connection test (CLB)
    // Four routes, to check in the pictures (CLB numbers, W = 596). In the pictures the left half is n2s, the right half
    // is s2n (its columns are drawn at W + col). Row 0 is the top; rows 0..138 are upper, rows 139..218 are lower.
    //   Route A (n2s, upper): W_input_logic[2] -> n2s mux(2,4), row 2, col 4 -> vertical line 4 of n2s
    //                         -> S_routing_fabric_out[4]  (testbench net S_out[4]).
    //                         Column 4 also has n2s mux(1,4) above it, which stays 0; mux(2,4) is later in the chain, so it decides.
    //   Route B (s2n, upper): W_input_logic[5] -> s2n mux(5,10), row 5, col 10 -> vertical line 10 of s2n
    //                         -> N_routing_fabric_out[10]  (testbench net N_out[10]).
    //                         Column 10 also has s2n mux(4,10), which stays 0.
    //   Route C (n2s, lower): N_routing_fabric_in[279] (vertical line 279 of n2s, testbench net N_in[279])
    //                         -> n2s mux(139,279), row 139, col 279 -> E_output_logic[0].
    //                         The value then passes the s2n muxes of row 139 (all 0) to the pin.
    //   Route D (s2n, lower): S_routing_fabric_in[280] (vertical line 280 of s2n, testbench net S_in[280])
    //                         -> s2n mux(140,280), row 140, col 280 -> E_output_logic[1].
    // Columns 279 and 280 have no upper mux, so N_in[279] also passes straight to S_routing_fabric_out[279] and
    // S_in[280] to N_routing_fabric_out[280]; the check expects that.
    // The numbers are only valid for APP 0; for any other APP the task does nothing but print a line.
    localparam int RT_A_LINE = 2;
    localparam int RT_A_COL  = 4;
    localparam int RT_B_LINE = 5;
    localparam int RT_B_COL  = 10;
    localparam int RT_C_ROW  = 139;
    localparam int RT_C_COL  = 279;
    localparam int RT_D_ROW  = 140;
    localparam int RT_D_COL  = 280;
    localparam int RT_C_E    = 0;
    localparam int RT_D_E    = 1;

    // Set the inputs for one pattern.  pat 1 = "send 1": everything 0, the four route inputs 1.
    //                                  pat 2 = "send 0 on the routes, 1 everywhere else".
    // (The route numbers are copied to int variables so that no constant index can lie outside a vector of another APP.)
    task automatic connection_set_inputs(input int pat);
        int a_l, a_c, b_l, b_c, c_c, d_c;
        a_l = RT_A_LINE;
        a_c = RT_A_COL;
        b_l = RT_B_LINE;
        b_c = RT_B_COL;
        c_c = RT_C_COL;
        d_c = RT_D_COL;
        if (pat == 1) begin
            N_in          = '0;
            S_in          = '0;
            W_input_logic = '0;
            W_input_logic[a_l] = 1'b1;
            W_input_logic[b_l] = 1'b1;
            N_in[c_c]          = 1'b1;
            S_in[d_c]          = 1'b1;
        end else begin
            N_in          = '1;
            S_in          = '1;
            W_input_logic = '1;
            W_input_logic[a_l] = 1'b0;
            W_input_logic[b_l] = 1'b0;
            N_in[c_c]          = 1'b0;
            S_in[d_c]          = 1'b0;
        end
        #1;
    endtask

    // Send one pattern, print what was sent and received on each route, and check it.
    task automatic connection_pattern(input int pat);
        int a_l, a_c, b_l, b_c, c_c, d_c, c_e, d_e;
        logic [W-1:0] exp_s, exp_n;
        logic [CLB_IN_CB_OUT-1:0] exp_e;
        a_l = RT_A_LINE;
        a_c = RT_A_COL;
        b_l = RT_B_LINE;
        b_c = RT_B_COL;
        c_c = RT_C_COL;
        d_c = RT_D_COL;
        c_e = RT_C_E;
        d_e = RT_D_E;
        connection_set_inputs(pat);
        exp_s = N_in;
        exp_s[a_c] = W_input_logic[a_l];
        exp_n = S_in;
        exp_n[b_c] = W_input_logic[b_l];
        exp_e = '0;
        exp_e[c_e] = N_in[c_c];
        exp_e[d_e] = S_in[d_c];
        $display("[%s] pattern %0d: sent W_input_logic[%0d] = %b -> S_routing_fabric_out[%0d] = %b (expected %b)",
                 app_name, pat, a_l, W_input_logic[a_l], a_c, S_out[a_c], exp_s[a_c]);
        $display("[%s] pattern %0d: sent W_input_logic[%0d] = %b -> N_routing_fabric_out[%0d] = %b (expected %b)",
                 app_name, pat, b_l, W_input_logic[b_l], b_c, N_out[b_c], exp_n[b_c]);
        $display("[%s] pattern %0d: sent N_routing_fabric_in[%0d] = %b -> E_output_logic[%0d] = %b (expected %b)",
                 app_name, pat, c_c, N_in[c_c], c_e, E_output_logic[c_e], exp_e[c_e]);
        $display("[%s] pattern %0d: sent S_routing_fabric_in[%0d] = %b -> E_output_logic[%0d] = %b (expected %b)",
                 app_name, pat, d_c, S_in[d_c], d_e, E_output_logic[d_e], exp_e[d_e]);
        if (pat == 1) begin
            report("pattern 1, route A: S_routing_fabric_out[4] follows W_input_logic[2]", S_out[a_c] === exp_s[a_c]);
            report("pattern 1, route B: N_routing_fabric_out[10] follows W_input_logic[5]", N_out[b_c] === exp_n[b_c]);
            report("pattern 1, route C: E_output_logic[0] follows N_routing_fabric_in[279]", E_output_logic[c_e] === exp_e[c_e]);
            report("pattern 1, route D: E_output_logic[1] follows S_routing_fabric_in[280]", E_output_logic[d_e] === exp_e[d_e]);
            report("pattern 1: every other output is unchanged (S_routing_fabric_out, N_routing_fabric_out, E_output_logic)",
                   (S_out === exp_s) && (N_out === exp_n) && (E_output_logic === exp_e));
        end else begin
            report("pattern 2, route A: S_routing_fabric_out[4] follows W_input_logic[2]", S_out[a_c] === exp_s[a_c]);
            report("pattern 2, route B: N_routing_fabric_out[10] follows W_input_logic[5]", N_out[b_c] === exp_n[b_c]);
            report("pattern 2, route C: E_output_logic[0] follows N_routing_fabric_in[279]", E_output_logic[c_e] === exp_e[c_e]);
            report("pattern 2, route D: E_output_logic[1] follows S_routing_fabric_in[280]", E_output_logic[d_e] === exp_e[d_e]);
            report("pattern 2: every other output is unchanged (S_routing_fabric_out, N_routing_fabric_out, E_output_logic)",
                   (S_out === exp_s) && (N_out === exp_n) && (E_output_logic === exp_e));
        end
    endtask

    task automatic connection_test();
        int a_l, a_c, b_l, b_c, c_r, c_c, d_r, d_c, c_e, d_e;
        int idx_a, idx_b, idx_c, idx_d, bad;
        bit want;
        if (APP != 0) begin
            $display("[%s] connection test skipped (CLB only)", app_name);
        end else begin
            a_l = RT_A_LINE;
            a_c = RT_A_COL;
            b_l = RT_B_LINE;
            b_c = RT_B_COL;
            c_r = RT_C_ROW;
            c_c = RT_C_COL;
            d_r = RT_D_ROW;
            d_c = RT_D_COL;
            c_e = RT_C_E;
            d_e = RT_D_E;
            idx_a = a_l*W + a_c;
            idx_b = b_l*W + b_c;
            idx_c = c_r*W + c_c;
            idx_d = d_r*W + d_c;

            // step 1: the four routes
            $display("[%s] TEST 2 step 1: the four routes", app_name);
            $display("[%s] route A: W_input_logic[%0d] -> n2s mux(%0d,%0d) -> vertical line %0d -> S_routing_fabric_out[%0d]",
                     app_name, a_l, a_l, a_c, a_c, a_c);
            $display("[%s] route B: W_input_logic[%0d] -> s2n mux(%0d,%0d) -> vertical line %0d -> N_routing_fabric_out[%0d]",
                     app_name, b_l, b_l, b_c, b_c, b_c);
            $display("[%s] route C: N_routing_fabric_in[%0d] -> n2s mux(%0d,%0d) -> E_output_logic[%0d]",
                     app_name, c_c, c_r, c_c, c_e);
            $display("[%s] route D: S_routing_fabric_in[%0d] -> s2n mux(%0d,%0d) -> E_output_logic[%0d]",
                     app_name, d_c, d_r, d_c, d_e);

            // step 2: picture of the initial state (nothing loaded yet: every latch is x, all red)
            $display("[%s] TEST 2 step 2: picture of the initial state", app_name);
            draw(2);

            // step 3: nascent state, every mux 0
            $display("[%s] TEST 2 step 3: every mux set to 0", app_name);
            set_all(1'b0);

            // step 4: the four route muxes to 1, then check the latches
            $display("[%s] TEST 2 step 4: set the four route muxes to 1", app_name);
            select_N2S[idx_a] = 1'b1;
            select_S2N[idx_b] = 1'b1;
            select_N2S[idx_c] = 1'b1;
            select_S2N[idx_d] = 1'b1;
            pulse();
            bad = 0;
            for (int i = 0; i < TOTAL_ROWS*W; i++) begin
                if (site_n2s[i]) begin
                    want = (i == idx_a) || (i == idx_c);
                    if (dut.u_n2s.sel_state[i] !== want) bad++;
                end
                if (site_s2n[i]) begin
                    want = (i == idx_b) || (i == idx_d);
                    if (dut.u_s2n.sel_state[i] !== want) bad++;
                end
            end
            report("exactly the four route muxes read 1, every other mux latch reads 0", bad == 0);

            // step 5: picture after setting the muxes
            $display("[%s] TEST 2 step 5: picture after setting the four route muxes", app_name);
            draw(3);

            // step 6: the two input patterns
            $display("[%s] TEST 2 step 6: pattern 1 (send 1 on the routes)", app_name);
            connection_pattern(1);
            $display("[%s] TEST 2 step 6: pattern 2 (send 0 on the routes, 1 everywhere else)", app_name);
            connection_pattern(2);

            // step 7: leave the inputs at the pattern 1 values
            $display("[%s] TEST 2 step 7: inputs left at the pattern 1 values", app_name);
            connection_set_inputs(1);
        end
    endtask

    // ---------------------------------------------------------------- TEST 3: random mux sets (CLB)
    // Per set, T3_UP_PER_BLOCK = 2 upper muxes and T3_LOW_PER_BLOCK = 2 lower muxes are chosen at random in EACH block
    // (n2s and s2n), so 8 route muxes per set. The random numbers start from the seed T3_SEED, so a run can be repeated.
    // There are T3_SETS = 3 sets, and every set is tested with T3_DATA = 4 random data vectors.
    // "No overlap" means:
    //   - every chosen upper mux uses its own W_input_logic line (no line is used twice in a set, over both blocks)
    //   - every chosen lower mux uses its own E_output_logic line (no line is used twice in a set, over both blocks)
    //   - in one block no vertical line (column) is used twice
    // So every route has its own source and its own destination, and the expected value of a route is just its source.
    // The four kinds of route:
    //   upper n2s: W_input_logic[row] -> n2s mux(row,col) -> S_routing_fabric_out[col]
    //   upper s2n: W_input_logic[row] -> s2n mux(row,col) -> N_routing_fabric_out[col]
    //   lower n2s: N_routing_fabric_in[col] -> n2s mux(row,col) -> E_output_logic[row-139]
    //   lower s2n: S_routing_fabric_in[col] -> s2n mux(row,col) -> E_output_logic[row-139]
    // Files written in out_dir: mux_state_set1_clb / set2 / set3 (.txt/.svg) and mux_test3_routes_clb.csv.
    // The routes are only valid for the CLB vector sizes; for any other APP the test does nothing but print a line.
    localparam int T3_SEED          = 7;
    localparam int T3_SETS          = 3;
    localparam int T3_DATA          = 4;
    localparam int T3_UP_PER_BLOCK  = 2;
    localparam int T3_LOW_PER_BLOCK = 2;
    localparam int T3_N             = 2*(T3_UP_PER_BLOCK + T3_LOW_PER_BLOCK);

    // The chosen routes. Order: n2s upper, n2s upper, s2n upper, s2n upper, n2s lower, n2s lower, s2n lower, s2n lower.
    int t3_blk[T3_N];      // N2S or S2N
    int t3_up[T3_N];       // 1 = upper mux, 0 = lower mux
    int t3_row[T3_N];
    int t3_col[T3_N];
    int t3_line[T3_N];     // upper: W_input_logic index (= row); lower: E_output_logic index (= row - CLB_OUTPUT_CB_IN)
    int seed_dummy;
    int t3_seed;           // $urandom needs a variable seed (Icarus rejects a constant)
    bit t3_fail = 1'b0;    // 1 if t3_pick found no free mux

    // Pick the T3_N routes of one set.
    task automatic t3_pick();
        int n, m, tries, row, col, r, blk, up;
        bit ok_pick, site;
        t3_fail = 1'b0;
        for (n = 0; n < T3_N; n++) begin
            if (n < 2*T3_UP_PER_BLOCK) begin
                up = 1;
                if (n < T3_UP_PER_BLOCK) blk = N2S;
                else                     blk = S2N;
            end else begin
                up = 0;
                m  = n - 2*T3_UP_PER_BLOCK;
                if (m < T3_LOW_PER_BLOCK) blk = N2S;
                else                      blk = S2N;
            end
            ok_pick = 1'b0;
            tries   = 0;
            row     = 0;
            col     = 0;
            while (!ok_pick && tries < 10000) begin
                tries++;
                if (up == 1) begin
                    row = $urandom_range(CLB_OUTPUT_CB_IN - 1, 0);
                    col = row*RULE_STRIDE + $urandom_range(MUX_PER_UP - 1, 0);
                end else begin
                    r   = $urandom_range(CLB_IN_CB_OUT - 1, 0);
                    row = CLB_OUTPUT_CB_IN + r;
                    col = RULE_START + r + RULE_PITCH*$urandom_range(MUX_PER_LOW - 1, 0);
                end
                ok_pick = 1'b1;
                if (col >= W) begin
                    ok_pick = 1'b0;
                end else begin
                    if (blk == N2S) site = site_n2s[row*W + col];
                    else            site = site_s2n[row*W + col];
                    if (!site) ok_pick = 1'b0;
                end
                for (int j = 0; j < n; j++) begin
                    if (t3_up[j] == up && t3_row[j] == row)    ok_pick = 1'b0;   // this horizontal line is already used (both blocks)
                    if (t3_blk[j] == blk && t3_col[j] == col)  ok_pick = 1'b0;   // this vertical line is already used in this block
                end
            end
            if (!ok_pick) begin
                t3_fail = 1'b1;
                col     = 0;                                                      // keep the later indexing inside the vectors
                report("TEST 3: could not pick a free mux", 1'b0);
            end
            t3_blk[n] = blk;
            t3_up[n]  = up;
            t3_row[n] = row;
            t3_col[n] = col;
            if (up == 1) t3_line[n] = row;
            else         t3_line[n] = row - CLB_OUTPUT_CB_IN;
        end
    endtask

    // Print the routes of one set and append them to mux_test3_routes_<app>.csv.
    task automatic t3_print_routes(input int set_no);
        int fdc, n, rw, cl, ln;
        reg [8*256-1:0] name_c;
        $sformat(name_c, "%smux_test3_routes_%s.csv", out_dir, app_name);
        fdc = $fopen(name_c, "a");
        if (fdc == 0) $display("[%s] cannot append to mux_test3_routes_%s.csv (does the folder out_dir exist?)", app_name, app_name);
        for (n = 0; n < T3_N; n++) begin
            rw = t3_row[n];
            cl = t3_col[n];
            ln = t3_line[n];
            if (t3_up[n] == 1 && t3_blk[n] == N2S) begin
                $display("[%s] set %0d route %0d: W_input_logic[%0d] -> n2s mux(%0d,%0d) -> vertical line %0d -> S_routing_fabric_out[%0d]",
                         app_name, set_no, n + 1, ln, rw, cl, cl, cl);
                if (fdc != 0) $fwrite(fdc, "%0d,%0d,n2s,in,%0d,%0d,%0d,W_input_logic[%0d],S_routing_fabric_out[%0d]\n",
                                      set_no, n + 1, rw, cl, ln, ln, cl);
            end else if (t3_up[n] == 1) begin
                $display("[%s] set %0d route %0d: W_input_logic[%0d] -> s2n mux(%0d,%0d) -> vertical line %0d -> N_routing_fabric_out[%0d]",
                         app_name, set_no, n + 1, ln, rw, cl, cl, cl);
                if (fdc != 0) $fwrite(fdc, "%0d,%0d,s2n,in,%0d,%0d,%0d,W_input_logic[%0d],N_routing_fabric_out[%0d]\n",
                                      set_no, n + 1, rw, cl, ln, ln, cl);
            end else if (t3_blk[n] == N2S) begin
                $display("[%s] set %0d route %0d: N_routing_fabric_in[%0d] -> n2s mux(%0d,%0d) -> E_output_logic[%0d]",
                         app_name, set_no, n + 1, cl, rw, cl, ln);
                if (fdc != 0) $fwrite(fdc, "%0d,%0d,n2s,out,%0d,%0d,%0d,N_routing_fabric_in[%0d],E_output_logic[%0d]\n",
                                      set_no, n + 1, rw, cl, ln, cl, ln);
            end else begin
                $display("[%s] set %0d route %0d: S_routing_fabric_in[%0d] -> s2n mux(%0d,%0d) -> E_output_logic[%0d]",
                         app_name, set_no, n + 1, cl, rw, cl, ln);
                if (fdc != 0) $fwrite(fdc, "%0d,%0d,s2n,out,%0d,%0d,%0d,S_routing_fabric_in[%0d],E_output_logic[%0d]\n",
                                      set_no, n + 1, rw, cl, ln, cl, ln);
            end
        end
        if (fdc != 0) $fclose(fdc);
    endtask

    // Send one random data vector through the current set and check every route.
    task automatic t3_data(input int set_no, input int vec);
        logic [W-1:0] exp_s, exp_n;
        logic [CLB_IN_CB_OUT-1:0] exp_e;
        logic v_sent, v_rcv, v_exp;
        int n, ln, cl, bad;
        for (int i = 0; i < W; i++) begin
            N_in[i] = ($urandom_range(1, 0) == 1);
            S_in[i] = ($urandom_range(1, 0) == 1);
        end
        for (int i = 0; i < CLB_OUTPUT_CB_IN; i++) W_input_logic[i] = ($urandom_range(1, 0) == 1);
        #1;
        exp_s = N_in;
        exp_n = S_in;
        exp_e = '0;
        for (n = 0; n < T3_N; n++) begin
            ln = t3_line[n];
            cl = t3_col[n];
            if (t3_up[n] == 1) begin
                if (t3_blk[n] == N2S) exp_s[cl] = W_input_logic[ln];
                else                  exp_n[cl] = W_input_logic[ln];
            end else begin
                if (t3_blk[n] == N2S) exp_e[ln] = N_in[cl];
                else                  exp_e[ln] = S_in[cl];
            end
        end
        bad = 0;
        for (n = 0; n < T3_N; n++) begin
            ln = t3_line[n];
            cl = t3_col[n];
            if (t3_up[n] == 1 && t3_blk[n] == N2S) begin
                v_sent = W_input_logic[ln];
                v_rcv  = S_out[cl];
                v_exp  = exp_s[cl];
                $display("[%s] set %0d data %0d route %0d: sent W_input_logic[%0d] = %b -> S_routing_fabric_out[%0d] = %b (expected %b)",
                         app_name, set_no, vec, n + 1, ln, v_sent, cl, v_rcv, v_exp);
            end else if (t3_up[n] == 1) begin
                v_sent = W_input_logic[ln];
                v_rcv  = N_out[cl];
                v_exp  = exp_n[cl];
                $display("[%s] set %0d data %0d route %0d: sent W_input_logic[%0d] = %b -> N_routing_fabric_out[%0d] = %b (expected %b)",
                         app_name, set_no, vec, n + 1, ln, v_sent, cl, v_rcv, v_exp);
            end else if (t3_blk[n] == N2S) begin
                v_sent = N_in[cl];
                v_rcv  = E_output_logic[ln];
                v_exp  = exp_e[ln];
                $display("[%s] set %0d data %0d route %0d: sent N_routing_fabric_in[%0d] = %b -> E_output_logic[%0d] = %b (expected %b)",
                         app_name, set_no, vec, n + 1, cl, v_sent, ln, v_rcv, v_exp);
            end else begin
                v_sent = S_in[cl];
                v_rcv  = E_output_logic[ln];
                v_exp  = exp_e[ln];
                $display("[%s] set %0d data %0d route %0d: sent S_routing_fabric_in[%0d] = %b -> E_output_logic[%0d] = %b (expected %b)",
                         app_name, set_no, vec, n + 1, cl, v_sent, ln, v_rcv, v_exp);
            end
            if (v_rcv !== v_exp) bad++;
        end
        $display("[%s] TEST 3 set %0d data %0d: %0d of %0d routes wrong", app_name, set_no, vec, bad, T3_N);
        report("TEST 3: all 8 routes of this data vector carry their source", bad == 0);
        report("TEST 3: every other output is unchanged (S_routing_fabric_out, N_routing_fabric_out, E_output_logic)",
               (S_out === exp_s) && (N_out === exp_n) && (E_output_logic === exp_e));
    endtask

    task automatic random_mux_test();
        int fdc, bad, idx, n, s, v;
        bit want_n, want_s;
        reg [8*256-1:0] name_c;
        if (APP != 0) begin
            $display("[%s] random mux test skipped (CLB only)", app_name);
        end else begin
            $display("[%s] TEST 3: seed %0d, %0d sets, %0d route muxes per set, %0d random data vectors per set",
                     app_name, T3_SEED, T3_SETS, T3_N, T3_DATA);
            t3_seed    = T3_SEED;
            seed_dummy = $urandom(t3_seed);

            // the csv file: header now, the routes are appended per set
            $sformat(name_c, "%smux_test3_routes_%s.csv", out_dir, app_name);
            fdc = $fopen(name_c, "w");
            if (fdc == 0) begin
                $display("[%s] cannot write mux_test3_routes_%s.csv (does the folder out_dir exist?)", app_name, app_name);
            end else begin
                $fwrite(fdc, "set,route,block,side,row,col,line,source,destination\n");
                $fclose(fdc);
            end

            $display("[%s] TEST 3 initial picture", app_name);
            draw(2);                                        // nothing loaded yet: every latch is x, all red

            for (s = 1; s <= T3_SETS; s++) begin
                $display("[%s] TEST 3 set %0d step 1: every mux set to 0", app_name, s);
                set_all(1'b0);

                $display("[%s] TEST 3 set %0d step 2: pick 8 random muxes (no overlap)", app_name, s);
                t3_pick();
                t3_print_routes(s);

                $display("[%s] TEST 3 set %0d step 3: set the 8 route muxes to 1", app_name, s);
                for (n = 0; n < T3_N; n++) begin
                    idx = t3_row[n]*W + t3_col[n];
                    if (t3_blk[n] == N2S) select_N2S[idx] = 1'b1;
                    else                  select_S2N[idx] = 1'b1;
                end
                pulse();
                bad = 0;
                for (int i = 0; i < TOTAL_ROWS*W; i++) begin
                    want_n = 1'b0;
                    want_s = 1'b0;
                    for (int j = 0; j < T3_N; j++) begin
                        if (t3_row[j]*W + t3_col[j] == i) begin
                            if (t3_blk[j] == N2S) want_n = 1'b1;
                            else                  want_s = 1'b1;
                        end
                    end
                    if (site_n2s[i] && (dut.u_n2s.sel_state[i] !== want_n)) bad++;
                    if (site_s2n[i] && (dut.u_s2n.sel_state[i] !== want_s)) bad++;
                end
                report("TEST 3: exactly the 8 route muxes read 1, every other mux latch reads 0", bad == 0);

                $display("[%s] TEST 3 set %0d step 4: picture", app_name, s);
                draw_set = s;
                draw(4);

                $display("[%s] TEST 3 set %0d step 5: %0d random data vectors", app_name, s, T3_DATA);
                for (v = 1; v <= T3_DATA; v++) t3_data(s, v);
            end
        end
    endtask

    // ---------------------------------------------------------------- step 5: YOUR values from mux_init_<app>.csv
    // One mux per line:  block,row,col,value      block = n2s or s2n (N2S / S2N also works), value = 0, 1 or x.
    // Commas, tabs and spaces all separate the fields. Lines that cannot be read (the header, lines starting with #,
    // blank lines) are skipped. A mux that is not listed, or has x, keeps no value (red box).
    // If the file does not exist a template with every mux at x is written; edit it and run again.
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
                    for (int r = 0; r < TOTAL_ROWS; r++) begin
                        for (int c = 0; c < W; c++) begin
                            idx = r*W + c;
                            if ((blk == 0) ? site_n2s[idx] : site_s2n[idx]) $fwrite(fdi, "%s,%0d,%0d,x\n", bname, r, c);
                        end
                    end
                end
                $fclose(fdi);
                $display("[%s] written: template mux_init_%s.csv (every mux has value x). Set values 0 or 1 and run again", app_name, app_name);
            end
        end
    endtask

    task automatic load_init_file();
        int fdi, nread, n_ok, row_i, col_i, dir_i, idx, n_set, n_none, n_skip, bad;
        reg [8*256-1:0] name_i, line;
        reg [8*8-1:0]   blk_s, val_s;
        $sformat(name_i, "%smux_init_%s.csv", out_dir, app_name);
        fdi = $fopen(name_i, "r");
        if (fdi == 0) begin
            $display("[%s] mux_init_%s.csv not found: no values applied", app_name, app_name);
        end else begin
            set_all(1'bx);                                  // every mux starts without a value
            n_set  = 0;
            n_none = 0;
            n_skip = 0;
            while (!$feof(fdi)) begin
                nread = $fgets(line, fdi);
                if (nread > 0) begin
                    for (int b = 0; b < 256; b++) begin
                        if (line[8*b +: 8] == 8'h2C || line[8*b +: 8] == 8'h0D || line[8*b +: 8] == 8'h09)
                            line[8*b +: 8] = 8'h20;         // comma, carriage return, tab -> space
                    end
                    n_ok = $sscanf(line, "%s %d %d %s", blk_s, row_i, col_i, val_s);
                    if (n_ok == 4) begin
                        if (blk_s == "n2s" || blk_s == "N2S")      dir_i = N2S;
                        else if (blk_s == "s2n" || blk_s == "S2N") dir_i = S2N;
                        else                                       dir_i = -1;
                        idx = row_i*W + col_i;
                        if (dir_i < 0 || row_i < 0 || row_i >= TOTAL_ROWS || col_i < 0 || col_i >= W) begin
                            n_skip++;
                        end else if (!((dir_i == N2S) ? site_n2s[idx] : site_s2n[idx])) begin
                            $display("[%s] mux_init: no mux at (%0d,%0d) in this block, line ignored", app_name, row_i, col_i);
                            n_skip++;
                        end else if (val_s == "1" || val_s == "0") begin
                            if (dir_i == N2S) select_N2S[idx] = (val_s == "1");
                            else              select_S2N[idx] = (val_s == "1");
                            n_set++;
                        end else begin
                            n_none++;
                        end
                    end
                end
            end
            $fclose(fdi);
            pulse();                                        // load the values into the latches
            $display("[%s] mux_init_%s.csv applied: %0d muxes got a value, %0d listed with x, %0d lines ignored (not a mux or unknown block)",
                     app_name, app_name, n_set, n_none, n_skip);
            // the latches inside the design must now hold exactly what was loaded
            bad = 0;
            for (int i = 0; i < TOTAL_ROWS*W; i++) begin
                if (site_n2s[i] && (dut.u_n2s.sel_state[i] !== select_N2S[i])) bad++;
                if (site_s2n[i] && (dut.u_s2n.sel_state[i] !== select_S2N[i])) bad++;
            end
            report("the latches hold the values that were loaded", bad == 0);
        end
    endtask

    // ---------------------------------------------------------------- main sequence
    initial done = 1'b0;

    initial begin
        @(posedge start);
        if (APP == 0)      app_name = "clb";
        else if (APP == 1) app_name = "dsp";
        else if (APP == 2) app_name = "ref";
        else               app_name = "ovl";
        $display("[%s] ---- application %0d: W=%0d, %0d upper lines, %0d lower lines, %0d / %0d muxes per row, overlap=%0d, lower_shift=%0d",
                 app_name, APP, W, CLB_OUTPUT_CB_IN, CLB_IN_CB_OUT, MUX_PER_UP, MUX_PER_LOW, OVERLAPPING_FACTOR, LOWER_SHIFT);

        fill_layout();                                      // 1. where the muxes are (needed by draw)

        // =====================================================================
        // TEST 1: layout checks, files, every mux one by one, your mux_init values
        //         (commented out while TEST 2 runs; remove the // to run it again)
        // =====================================================================
        // print_info();
        // check_layout();                                     // 2. is it what we wanted
        // draw(0);                                            // 3. the layout files
        // write_locations();
        // if (RUN_INIT_FILE) write_init_template();
        // if (RUN_TEST_EACH_MUX) test_each_mux();             // 4. does every mux do its job
        // if (RUN_INIT_FILE) load_init_file();                // 5. your values
        // draw(1);                                            // 6. the values at the END of the simulation








        // =====================================================================
        // TEST 2: connection test (CLB), four fixed routes
        //         (commented out while TEST 3 runs; remove the // to run it again)
        // =====================================================================
        // connection_test();








        // =====================================================================
        // TEST 3: three sets of random muxes (no overlap) over both blocks, random 0/1 data
        // =====================================================================
        random_mux_test();

        if (errors == 0) $display("[%s] ALL CHECKS PASSED", app_name);
        else             $display("[%s] %0d CHECKS FAILED", app_name, errors);
        n_errors = errors;
        done     = 1'b1;
    end

endmodule


// =====================================================================================================
// Top level: runs the selected applications one after the other.
//   Compile with the design, elements.sv (mux_2, DLatch) and this file; the simulation top is tb_connection_box.
// =====================================================================================================
module tb_connection_box;

    localparam bit RUN_CLB = 1'b1;   // APP 0
    // TEST 2 runs on the CLB only
    localparam bit RUN_DSP = 1'b0;   // APP 1
    localparam bit RUN_REF = 1'b0;   // APP 2, the small reference pattern
    localparam bit RUN_OVL = 1'b0;   // APP 3, the overlap test

    logic [3:0]  start = 4'b0000;
    wire  [3:0]  done;
    wire  [31:0] errs0, errs1, errs2, errs3;
    int          total;

    generate
        if (RUN_CLB) begin : g_clb
            tb_app #(.APP(0)) t (.start(start[0]), .done(done[0]), .n_errors(errs0));
        end else begin : g_clb_off
            assign done[0] = 1'b1;
            assign errs0   = 32'd0;
        end
        if (RUN_DSP) begin : g_dsp
            tb_app #(.APP(1)) t (.start(start[1]), .done(done[1]), .n_errors(errs1));
        end else begin : g_dsp_off
            assign done[1] = 1'b1;
            assign errs1   = 32'd0;
        end
        if (RUN_REF) begin : g_ref
            tb_app #(.APP(2)) t (.start(start[2]), .done(done[2]), .n_errors(errs2));
        end else begin : g_ref_off
            assign done[2] = 1'b1;
            assign errs2   = 32'd0;
        end
        if (RUN_OVL) begin : g_ovl
            tb_app #(.APP(3)) t (.start(start[3]), .done(done[3]), .n_errors(errs3));
        end else begin : g_ovl_off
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
