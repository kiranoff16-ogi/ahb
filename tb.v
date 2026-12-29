`timescale 1ns/1ps

module tb_ahb;
    reg         clk = 0;
    reg         reset = 1;
    reg  [31:0] data_top = 0;
    reg         write_top = 0;
    reg  [3:0]  beat_length = 0;
    reg         enable = 0;
    reg  [31:0] addr_top = 0;
    reg         wrap_enable = 0;

    wire [31:0] HADDR, HWDATA, HRDATA;
    wire        HWRITE, HREADY, fifo_empty, fifo_full;
    wire [2:0]  HSIZE, HBURST;
    wire [1:0]  HTRANS, HRESP;

    always #5 clk = ~clk;

    ahb_master dut_m (
        .clock_m(clk), .reset_master(reset), .HREADY(HREADY), .HRDATA(HRDATA),
        .data_top(data_top), .write_top(write_top), .beat_length(beat_length),
        .enable(enable), .addr_top(addr_top), .wrap_enable(wrap_enable),
        .HADDR(HADDR), .HWRITE(HWRITE), .HSIZE(HSIZE), .HBURST(HBURST),
        .HTRANS(HTRANS), .HWDATA(HWDATA), .fifo_empty(fifo_empty), .fifo_full(fifo_full)
    );

    ahb_slave dut_s (
        .HCLK(clk), .HRESET(reset), .HADDR(HADDR), .HWRITE(HWRITE),
        .HSIZE(HSIZE), .HBURST(HBURST), .HTRANS(HTRANS), .HWDATA(HWDATA),
        .HREADY(HREADY), .HRESP(HRESP), .HRDATA(HRDATA)
    );

    initial begin
        reset = 1;
        #20 reset = 0;

        if (!fifo_full) begin
            write_top   = 1;
            addr_top    = 32'h0000_0000;
            beat_length = 4'd4;
            wrap_enable = 0; // Set to 1 and addr_top = 32'h14 for WRAP4 waveform
            data_top    = 32'h0000_0001; #10;
            data_top    = 32'h0000_1234; #10;
            data_top    = 32'h0000_0002; #10;
            data_top    = 32'h0000_0003; #10;
            enable      = 1;
            #10 enable  = 0;
        end

        #150 $finish;
    end
endmodule
