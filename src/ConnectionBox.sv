////////////////////////////////////////////////////////////////////////////////////
// ConnectionBox
//
// Two blocks of vertical tracks side by side, crossed by the SAME horizontal lines.
// Picture it as one grid: left half = north -> south, right half = south -> north.
//
//   left  block (u_n2s): tracks enter at N_routing_fabric_in, leave at S_routing_fabric_out
//   right block (u_s2n): tracks enter at S_routing_fabric_in, leave at N_routing_fabric_out
//
//   upper rows (W_input_logic)  : a mux_2 inserts a horizontal line onto a track
//   lower rows (E_output_logic) : a mux_2 reads a track onto a horizontal line
//   where place_mux() = 0       : the lines cross without touching
//   every mux has a DLatch holding its select bit; the latches load while cfg_flag = 1
//
// Where the muxes are (the same pattern in both blocks)
//   upper : every upper row has fc_in muxes one after another. Each row starts
//           (muxes per row - overlapping_factor) columns after the previous row, so
//           consecutive rows share overlapping_factor columns.
//   lower : the first lower mux is in the column after the last upper mux (+ lower_shift);
//           this start column is computed from the upper pattern, nothing is hard-coded.
//           A diagonal runs over all lower rows (one column further per row), then the next
//           diagonal continues, fc_out diagonals in total. Consecutive diagonals share
//           overlapping_factor columns, the same factor as the upper rows, so
//           lower pitch = clb_in_cb_out - overlapping_factor
//           (lower_spacing, the empty tracks between two muxes on a lower row, is pitch - 1).
//   blocks: the right block starts in the column right after the last mux of the left block,
//           so W has to equal (last mux column + 1). The module prints a $warning with the
//           number of empty tracks otherwise.
//
// Number of muxes per row = ceil(W * fc / fc_scale)
//   fc_scale = 100  : fc_in / fc_out are percentages
//   fc_scale = 1000 : fc_in / fc_out are tenths of a percent (needed for large pin counts, where
//                     W is fixed by the mux layout and whole percentages cannot hit it)
//
// Application presets (parameter APP of the top module). Every other parameter defaults to the value of the
// chosen preset and can still be overridden one by one.
//   APP = 0 : CLB  (a)  139 upper lines, 80 lower lines, W = 596 per block
//   APP = 1 : DSP  (b)   50 upper lines, 84 lower lines, W = 434 per block
//   APP = 2 : small reference pattern (the C picture): 8 upper lines, 4 lower lines, W = 30
//   APP = 3 : overlap test: overlapping_factor 2 for both parts (6 upper lines, 5 lower lines), W = 25
//
// Readback for testbenches (hierarchical net reads, bit row*W + col, z where there is no mux):
//   dut.u_n2s.site_map / dut.u_s2n.site_map   1 where the block has a mux
//   dut.u_n2s.sel_state / dut.u_s2n.sel_state the select bit stored in the latch of that mux; a latch that was
//                                             never given a value reads x
//
// Needs mux_2 (.I0 .I1 .S .O, O = S ? I1 : I0) and DLatch (.d .enable .q) from elements.sv
////////////////////////////////////////////////////////////////////////////////////


////////////////////////////////////////////////////////////////////////////////////
// APPLICATION SELECTION
//   The application is chosen with the parameter APP of the module ConnectionBox (first module below):
//       ConnectionBox #(.APP(0)) u_cb (...)   CLB   (application a)
//       ConnectionBox #(.APP(1)) u_cb (...)   DSP   (application b)
//   or by editing the default value of APP in that module. Every other parameter follows from the preset.
////////////////////////////////////////////////////////////////////////////////////


////////////////////////////////////////////////////////////////////////////////////
// Top level, application selection: two blocks of tracks (opposite directions) crossed by the same horizontal lines
////////////////////////////////////////////////////////////////////////////////////
module ConnectionBox #(
    // Application preset: 0 = CLB (a), 1 = DSP (b), 2 = small reference pattern, 3 = overlap test.
    // The parameters below default to the preset's values and can be overridden one by one.
    parameter int APP                = 0,
    parameter int W                  = (APP == 0) ? 596 : (APP == 1) ? 434 : (APP == 2) ? 30 : 25,
    parameter int fc_in              = (APP <= 1) ? 5 : (APP == 2) ? 7 : 14,
    parameter int fc_out             = (APP == 0) ? 6 : (APP == 1) ? 8 : (APP == 2) ? 12 : 10,
    parameter int fc_scale           = (APP <= 1) ? 1000 : 100,
    parameter int overlapping_factor = (APP == 3) ? 2 : 1,
    parameter int clb_output_cb_in   = (APP == 0) ? 139 : (APP == 1) ? 50 : (APP == 2) ? 8 : 6,
    parameter int lower_shift        = 0,
    parameter int clb_in_cb_out      = (APP == 0) ? 80 : (APP == 1) ? 84 : (APP == 2) ? 4 : 5,

    localparam int total_rows = clb_output_cb_in + clb_in_cb_out
)(
    input  logic                        cfg_flag,

    // left block: north -> south
    input  wire  [W-1:0]                N_routing_fabric_in,
    output wire  [W-1:0]                S_routing_fabric_out,
    input  logic [total_rows*W-1:0]     select_N2S,

    // right block: south -> north
    input  wire  [W-1:0]                S_routing_fabric_in,
    output wire  [W-1:0]                N_routing_fabric_out,
    input  logic [total_rows*W-1:0]     select_S2N,

    // the horizontal lines cross both blocks, so both blocks share them
    input  logic [clb_output_cb_in-1:0] W_input_logic,
    output wire  [clb_in_cb_out-1:0]    E_output_logic
);

    // lower-row chain: result of the left block, fed into the right block
    wire [clb_in_cb_out-1:0] e_mid;

    ConnectionBox_oneway #(
        .W(W), .fc_in(fc_in), .fc_out(fc_out), .fc_scale(fc_scale),
        .overlapping_factor(overlapping_factor), .clb_output_cb_in(clb_output_cb_in),
        .lower_shift(lower_shift), .clb_in_cb_out(clb_in_cb_out)
    ) u_n2s (
        .cfg_flag      (cfg_flag),
        .track_in      (N_routing_fabric_in),
        .track_out     (S_routing_fabric_out),
        .W_input_logic (W_input_logic),
        .E_chain_in    ({clb_in_cb_out{1'b0}}),   // first mux of every lower row gets 1'b0
        .E_output_logic(e_mid),                   // feeds the right block
        .select        (select_N2S)
    );

    ConnectionBox_oneway #(
        .W(W), .fc_in(fc_in), .fc_out(fc_out), .fc_scale(fc_scale),
        .overlapping_factor(overlapping_factor), .clb_output_cb_in(clb_output_cb_in),
        .lower_shift(lower_shift), .clb_in_cb_out(clb_in_cb_out)
    ) u_s2n (
        .cfg_flag      (cfg_flag),
        .track_in      (S_routing_fabric_in),
        .track_out     (N_routing_fabric_out),
        .W_input_logic (W_input_logic),
        .E_chain_in    (e_mid),                   // continues the left block's chain
        .E_output_logic(E_output_logic),          // end of the chain = the pin
        .select        (select_S2N)
    );

endmodule


////////////////////////////////////////////////////////////////////////////////////
// One-way fabric: one block of W vertical tracks with its upper and lower muxes
////////////////////////////////////////////////////////////////////////////////////
module ConnectionBox_oneway #(
    parameter int W                  = 30,  // vertical lines per block
    parameter int fc_in              = 7,   // muxes per upper row = ceil(W*fc_in/fc_scale)  (7  -> 3 at W=30)
    parameter int fc_out             = 12,  // muxes per lower row = ceil(W*fc_out/fc_scale) (12 -> 4 at W=30)
    parameter int fc_scale           = 100, // 100 = fc values are percentages, 1000 = tenths of a percent
    parameter int overlapping_factor = 1,   // columns shared by consecutive upper rows AND by consecutive lower diagonals
    parameter int clb_output_cb_in   = 8,   // upper (input) horizontal lines
    parameter int lower_shift        = 0,   // empty columns between the last upper mux and the first lower mux
    parameter int clb_in_cb_out      = 4,   // lower (output) horizontal lines

    localparam int W_selected_ceil_in  = (W*fc_in  + fc_scale - 1)/fc_scale,   // muxes per upper row
    localparam int W_selected_ceil_out = (W*fc_out + fc_scale - 1)/fc_scale,   // muxes per lower row
    localparam int total_rows          = clb_output_cb_in + clb_in_cb_out,
    localparam int upper_stride        = W_selected_ceil_in - overlapping_factor,   // upper rows advance by this
    localparam int lower_pitch         = clb_in_cb_out - overlapping_factor,        // lower diagonals advance by this
    localparam int lower_spacing       = lower_pitch - 1,                           // empty tracks between lower muxes on a row
    localparam int last_col_upper      = (clb_output_cb_in - 1)*upper_stride + W_selected_ceil_in - 1,
    localparam int start_col_lower     = last_col_upper + 1 + lower_shift,          // dynamic: follows the upper pattern
    localparam int last_col_lower      = start_col_lower + (clb_in_cb_out - 1)
                                         + (W_selected_ceil_out - 1)*lower_pitch,
    localparam int last_col_used       = (last_col_lower > last_col_upper) ? last_col_lower : last_col_upper
)(
    input  logic                        cfg_flag,         // 1 = latches follow select, 0 = latches hold
    input  wire  [W-1:0]                track_in,         // vertical lines entering the box
    output wire  [W-1:0]                track_out,        // vertical lines leaving the box
    input  logic [clb_output_cb_in-1:0] W_input_logic,    // upper horizontal lines
    input  wire  [clb_in_cb_out-1:0]    E_chain_in,       // start value of each lower-row chain
    output wire  [clb_in_cb_out-1:0]    E_output_logic,   // lower horizontal lines (end of this block's chain)
    input  logic [total_rows*W-1:0]     select            // select bit of the mux at (row, col) = select[row*W + col]
);

    // ------------------------------------------------------------------ sanity checks
    if (overlapping_factor >= W_selected_ceil_in) begin : chk_overlap_upper
        $error("overlapping_factor (%0d) must be < muxes per upper row (%0d)",
               overlapping_factor, W_selected_ceil_in);
    end
    if (overlapping_factor >= clb_in_cb_out) begin : chk_overlap_lower
        $error("overlapping_factor (%0d) must be < clb_in_cb_out (%0d), otherwise the lower diagonals do not advance",
               overlapping_factor, clb_in_cb_out);
    end
    if (start_col_lower < 0) begin : chk_start
        $error("lower_shift (%0d) puts the first lower mux in column %0d", lower_shift, start_col_lower);
    end
    if (last_col_upper >= W) begin : chk_upper
        $warning("upper rows reach column %0d but W = %0d; muxes past W are dropped",
                 last_col_upper, W);
    end
    if (last_col_lower >= W) begin : chk_lower
        $warning("lower rows reach column %0d but W = %0d; muxes past W are dropped",
                 last_col_lower, W);
    end
    // The right block starts in the column right after the left block's last track, so every
    // track after the last mux of a block is an empty gap between the two blocks.
    if (last_col_used < W - 1) begin : chk_gap
        $warning("last mux is at column %0d but W = %0d: %0d empty tracks between the blocks",
                 last_col_used, W, W - 1 - last_col_used);
    end

    // ------------------------------------------------------------------ where the muxes go
    // 1 if a mux belongs at (row i, column j). Rows 0..clb_output_cb_in-1 are upper rows,
    // the rest are lower rows.
    function automatic bit place_mux(input int i, input int j);
        int row, pos;
        if (i < clb_output_cb_in) begin
            return (j >= i*upper_stride) && (j < i*upper_stride + W_selected_ceil_in);
        end else begin
            row = i - clb_output_cb_in;
            for (int k = 0; k < W_selected_ceil_out; k++) begin
                pos = start_col_lower + row + k*lower_pitch;
                if (j == pos) return 1'b1;
            end
            return 1'b0;
        end
    endfunction

    // The four helpers below call no other function. Icarus Verilog rejects a constant
    // function that calls another function, so each one repeats the placement rule of
    // place_mux() inline. If you change the pattern in place_mux(), change it here too.

    // nearest upper row above row i that has a mux on column j, or -1 if none
    function automatic int prev_upper_row(input int i, input int j);
        for (int r = i - 1; r >= 0; r--) begin
            if ((j >= r*upper_stride) && (j < r*upper_stride + W_selected_ceil_in)) return r;
        end
        return -1;
    endfunction

    // last upper row with a mux on column j, or -1 if the column has no upper mux
    function automatic int last_upper_row(input int j);
        for (int r = clb_output_cb_in - 1; r >= 0; r--) begin
            if ((j >= r*upper_stride) && (j < r*upper_stride + W_selected_ceil_in)) return r;
        end
        return -1;
    endfunction

    // nearest column left of j that has a mux on lower row i, or -1 if none
    function automatic int prev_lower_col(input int i, input int j);
        int pos;
        for (int k = W_selected_ceil_out - 1; k >= 0; k--) begin
            pos = start_col_lower + (i - clb_output_cb_in) + k*lower_pitch;
            if (pos < j) return pos;
        end
        return -1;
    endfunction

    // last column (inside W) with a mux on lower row i, or -1 if the row has no mux
    function automatic int last_lower_col(input int i);
        int pos;
        for (int k = W_selected_ceil_out - 1; k >= 0; k--) begin
            pos = start_col_lower + (i - clb_output_cb_in) + k*lower_pitch;
            if (pos < W) return pos;
        end
        return -1;
    endfunction

    // ------------------------------------------------------------------ chain wires
    // tap[i*W + j]  = output of the upper mux at (i, j)
    wire [clb_output_cb_in*W-1:0] tap;
    // ltap[r*W + j] = output of the lower mux at lower row r, column j
    wire [clb_in_cb_out*W-1:0]    ltap;
    // sel_state[i*W + j] = the select bit stored in the latch of the mux at (i, j). It lets a testbench read
    // the real latch values by hierarchical name (dut.u_n2s.sel_state). Positions without a mux are not
    // driven and read z. Nothing in the design uses it, so synthesis removes it.
    wire [total_rows*W-1:0]       sel_state;
    // site_map[i*W + j] = 1 at every position where this block really has a mux (generated below), z elsewhere.
    // A testbench reads it by hierarchical name (dut.u_n2s.site_map) to learn where the muxes are, so the placement
    // it plots or lists is the placement of the generated hardware itself.
    wire [total_rows*W-1:0]       site_map;

    genvar i, j, lr;

    // ------------------------------------------------------------------ track ends (north <-> south)
    // No upper mux on column j -> the track simply passes through.
    // Otherwise the track leaves from the last upper mux on that column.
    generate
        for (j = 0; j < W; j++) begin : CB_track_ends
            localparam int LAST = last_upper_row(j);
            if (LAST < 0) begin : g_no_mux
                assign track_out[j] = track_in[j];
            end else begin : g_from_mux
                assign track_out[j] = tap[LAST*W + j];
            end
        end
    endgenerate

    // ------------------------------------------------------------------ lower row ends
    // The row output is the last mux of the chain; a row with no mux passes E_chain_in on.
    generate
        for (lr = 0; lr < clb_in_cb_out; lr++) begin : CB_row_ends
            localparam int LASTC = last_lower_col(clb_output_cb_in + lr);
            if (LASTC < 0) begin : g_no_mux
                assign E_output_logic[lr] = E_chain_in[lr];
            end else begin : g_from_mux
                assign E_output_logic[lr] = ltap[lr*W + LASTC];
            end
        end
    endgenerate

    // ------------------------------------------------------------------ the muxes
    generate
        for (i = 0; i < total_rows; i++) begin : CB_rows
            for (j = 0; j < W; j++) begin : CB_cols

                localparam bit PLACE_MUX = place_mux(i, j);

                if (PLACE_MUX) begin : g_mux
                    assign site_map[i*W + j] = 1'b1;                       // a mux is generated at this position
                    if (i < clb_output_cb_in) begin : g_drive

                        // Muxes on one column are chained mux to mux: the first takes the
                        // incoming track, the others take the mux above them.
                        localparam int PREV     = prev_upper_row(i, j);
                        localparam int PREV_BIT = (PREV < 0) ? 0 : PREV*W + j;   // keeps the index in range

                        logic In_ConnectionBox_sel_latch;
                        DLatch In_ConnectionBox_sel( .d(select[i*W + j]), .enable(cfg_flag), .q(In_ConnectionBox_sel_latch) );
                        assign sel_state[i*W + j] = In_ConnectionBox_sel_latch;     // readback of the stored select bit

                        // upper horizontal line i -> vertical line j
                        mux_2 u_mux (
                            .I0((PREV < 0) ? track_in[j] : tap[PREV_BIT]),
                            .I1(W_input_logic[i]),
                            .S(In_ConnectionBox_sel_latch),
                            .O(tap[i*W + j])
                        );
                    end else begin : g_sense
                        localparam int row = i - clb_output_cb_in;

                        // Muxes on one lower row are chained left to right: the first takes
                        // E_chain_in (1'b0 for the left block), the others take the mux before them.
                        localparam int PREVC     = prev_lower_col(i, j);
                        localparam int PREVC_BIT = (PREVC < 0) ? 0 : row*W + PREVC;   // keeps the index in range

                        logic out_ConnectionBox_sel_latch;
                        DLatch out_ConnectionBox_sel( .d(select[i*W + j]), .enable(cfg_flag), .q(out_ConnectionBox_sel_latch) );
                        assign sel_state[i*W + j] = out_ConnectionBox_sel_latch;    // readback of the stored select bit

                        // vertical line j -> lower horizontal line
                        mux_2 u_mux (
                            .I0((PREVC < 0) ? E_chain_in[row] : ltap[PREVC_BIT]),
                            .I1(track_in[j]),
                            .S(out_ConnectionBox_sel_latch),
                            .O(ltap[row*W + j])
                        );
                    end
                end
                // PLACE_MUX == 0: nothing placed here, the lines cross without touching
            end
        end
    endgenerate

endmodule
