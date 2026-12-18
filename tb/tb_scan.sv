// ============================================================
// Scan-test testbench.  For every fault (0 = fault-free) and every pattern:
//   1) SHIFT  4 bits in          (scan_en = 1)  -> loads the flop state
//   2) CAPTURE: apply din, observe dout, pulse 1 clock (scan_en = 0)
//   3) SHIFT  4 bits out         (scan_en = 1)  -> reads the captured state
// Patterns come from patterns.txt (written by scripts/scan_flow.py gen)
// Results go to results.txt:   fault  pattern  dout  captured_state(q3 q2 q1 q0)
// ============================================================
`timescale 1ns/1ps

module tb_scan;
    reg        clk = 1'b0;
    reg        rst_n = 1'b0;
    reg        din = 1'b0;
    reg        scan_en = 1'b0;
    reg        scan_in = 1'b0;
    reg  [3:0] fault_sel = 4'd0;
    wire       dout;
    wire       scan_out;

    seq_scan dut (
        .clk(clk), .rst_n(rst_n), .din(din), .scan_en(scan_en), .scan_in(scan_in),
        .fault_sel(fault_sel), .dout(dout), .scan_out(scan_out)
    );

    always #5 clk = ~clk;   // 10 ns period

    reg [4:0] pat_mem [0:63];   // each pattern = {din, q3, q2, q1, q0}
    integer   n_pat;
    integer   f, p, k, fd;
    reg [4:0] w;
    reg       po;
    reg [3:0] obs;

    initial begin
        $dumpfile("scan.vcd");
        $dumpvars(0, tb_scan);

        for (k = 0; k < 64; k = k + 1) pat_mem[k] = 5'bxxxxx;
        $readmemb("patterns.txt", pat_mem);
        n_pat = 0;
        while (n_pat < 64 && ((^pat_mem[n_pat]) !== 1'bx)) n_pat = n_pat + 1;
        $display("Loaded %0d patterns", n_pat);

        fd = $fopen("results.txt", "w");

        // reset
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);

        for (f = 0; f <= 10; f = f + 1) begin
            fault_sel = f;
            for (p = 0; p < n_pat; p = p + 1) begin
                w = pat_mem[p];

                // 1) shift in the state: first bit shifted ends up in q3
                scan_en = 1'b1;
                for (k = 3; k >= 0; k = k - 1) begin
                    scan_in = w[k];
                    @(negedge clk);
                end

                // 2) capture
                scan_en = 1'b0;
                din     = w[4];
                #1;
                po = dout;               // observe primary output before the capture edge
                @(negedge clk);          // one posedge happens here = capture

                // 3) shift out the captured state: q3 comes out first
                scan_en = 1'b1;
                scan_in = 1'b0;
                obs     = 4'd0;
                for (k = 0; k < 4; k = k + 1) begin
                    #1;
                    obs = {obs[2:0], scan_out};
                    @(negedge clk);
                end
                scan_en = 1'b0;

                $fdisplay(fd, "%0d %0d %b %b", f, p, po, obs);
            end
        end

        $fclose(fd);
        $display("Done. Wrote results.txt");
        $finish;
    end
endmodule
