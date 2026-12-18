// ============================================================
// Small sequential design (4 flip-flops) with a MUXED-SCAN chain
//
//   scan_en = 0 : normal operation  (flop D = functional logic)
//   scan_en = 1 : scan shift        (scan_in -> q0 -> q1 -> q2 -> q3 -> scan_out)
//
// fault_sel is a SIMULATION-ONLY hook that forces a net to a constant
// (stuck-at fault) so we can show the scan test detects it.
//   0 = no fault
//   1/2  : d0 stuck-at-0 / stuck-at-1      7/8  : d3 stuck-at-0 / stuck-at-1
//   3/4  : d1 stuck-at-0 / stuck-at-1      9/10 : dout stuck-at-0 / stuck-at-1
//   5/6  : d2 stuck-at-0 / stuck-at-1
// ============================================================
module seq_scan (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       din,
    input  wire       scan_en,
    input  wire       scan_in,
    input  wire [3:0] fault_sel,
    output wire       dout,
    output wire       scan_out
);
    reg [3:0] q;

    // functional next-state logic  {d3,d2,d1,d0}
    wire [3:0] d_good = { q[2] | (q[1] & din),   // d3
                          q[1] ^ q[0],           // d2
                          q[0] & din,            // d1
                          din  ^ q[3] };         // d0

    // simulation-only fault injection on the D nets
    reg [3:0] d_func;
    always @(*) begin
        d_func = d_good;
        case (fault_sel)
            4'd1: d_func[0] = 1'b0;
            4'd2: d_func[0] = 1'b1;
            4'd3: d_func[1] = 1'b0;
            4'd4: d_func[1] = 1'b1;
            4'd5: d_func[2] = 1'b0;
            4'd6: d_func[2] = 1'b1;
            4'd7: d_func[3] = 1'b0;
            4'd8: d_func[3] = 1'b1;
            default: ;
        endcase
    end

    // scan path: scan_in -> q0 -> q1 -> q2 -> q3
    wire [3:0] d_scan = { q[2], q[1], q[0], scan_in };

    // every flop has a 2:1 mux in front of D  =>  "scan flip-flop"
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) q <= 4'd0;
        else        q <= scan_en ? d_scan : d_func;
    end

    wire dout_good = q[3] ^ q[1];
    assign dout     = (fault_sel == 4'd9)  ? 1'b0 :
                      (fault_sel == 4'd10) ? 1'b1 : dout_good;
    assign scan_out = q[3];
endmodule
