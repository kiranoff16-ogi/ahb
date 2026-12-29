module ahb_master (
    input  wire        clock_m,
    input  wire        reset_master,
    input  wire        HREADY,
    input  wire [31:0] HRDATA,
    input  wire [31:0] data_top,
    input  wire        write_top,
    input  wire [3:0]  beat_length,
    input  wire        enable,
    input  wire [31:0] addr_top,
    input  wire        wrap_enable,

    output reg  [31:0] HADDR,
    output reg         HWRITE,
    output reg  [2:0]  HSIZE,
    output reg  [2:0]  HBURST,
    output reg  [1:0]  HTRANS,
    output reg  [31:0] HWDATA,
    output wire        fifo_empty,
    output wire        fifo_full
);
    parameter IDLE_STATE       = 3'b000;
    parameter WRITE_STATE_ADDR = 3'b001;
    parameter READ_STATE_ADDR  = 3'b010;
    parameter READ_STATE_DATA  = 3'b011;
    parameter WRITE_STATE_DATA = 3'b100;

    reg  [2:0]  present_state, next_state;
    reg  [31:0] addr_internal;
    reg  [31:0] mem [0:15];
    reg  [3:0]  write_pointer, read_pointer;
    reg  [2:0]  count;
    reg  [2:0]  hburst_internal;
    reg  [31:0] internal_data;
    reg  [31:0] wrap_base, wrap_boundary, previous_address;
    integer     i;

    assign fifo_empty = (write_pointer == read_pointer);
    assign fifo_full  = ((write_pointer + 4'd1) == read_pointer);

    // FIFO reset & write logic
    always @(posedge clock_m) begin
        if (reset_master) begin
            for (i = 0; i < 15; i = i + 1)
                mem[i] <= 32'd0;
            write_pointer <= 4'd0;
            read_pointer  <= 4'd0;
        end else if (write_top) begin
            mem[write_pointer] <= data_top;
            write_pointer      <= write_pointer + 4'd1;
        end
    end

    // Present state + count / INCR4 / WRAP4 sequential updates (from videos 2 & 3)
    always @(posedge clock_m) begin
        if (reset_master) begin
            present_state  <= IDLE_STATE;
            count          <= 3'd0;
            read_pointer   <= 4'd0;
            addr_internal  <= 32'h0000_0000;
            wrap_boundary  <= 32'h0000_0010;
            wrap_base      <= 32'h0000_0000;
        end else begin
            present_state <= next_state;

            if (wrap_enable && (beat_length == 4'd4)) begin
                wrap_boundary <= 32'h0000_0010; // 16 bytes
                wrap_base     <= addr_internal & ~(32'h0000_0010 - 32'd1);
            end

            if ((present_state == WRITE_STATE_DATA) && (beat_length == 4'd4) && HREADY) begin
                count        <= count + 3'd1;
                read_pointer <= read_pointer + 4'd1;

                if (!wrap_enable) begin
                    // INCR4 word increment
                    addr_internal <= addr_internal + 32'h4;
                end else begin
                    // WRAP4 boundary check (video 3)
                    if (((addr_internal + 32'h4) % 32'd16 == 0) && ((addr_internal + 32'h4) != wrap_base))
                        addr_internal <= wrap_base;
                    else
                        addr_internal <= addr_internal + 32'h4;
                end
            end else if (present_state == IDLE_STATE) begin
                count         <= 3'd0;
                addr_internal <= addr_top;
            end
        end
    end

    // Next state & output logic (SINGLE + INCR4 + WRAP4)
    always @(*) begin
        next_state = IDLE_STATE;
        HSIZE      = 3'bxxx;
        HBURST     = 3'bxxx;
        HTRANS     = 2'b00;
        HWDATA     = 32'hxxxx_xxxx;
        HWRITE     = 1'b0;

        case (present_state)
            IDLE_STATE: begin
                HSIZE  = 3'bxxx;
                HBURST = 3'bxxx;
                HTRANS = 2'b00;
                HWDATA = 32'hxxxx_xxxx;

                if (write_top && HREADY && (beat_length == 4'd1) && enable && !wrap_enable) begin
                    next_state = WRITE_STATE_ADDR;
                    HBURST     = 3'b000; // SINGLE / INCR
                    HWRITE     = 1'b1;
                end else if (write_top && HREADY && (beat_length == 4'd4) && enable && !wrap_enable) begin
                    next_state = WRITE_STATE_ADDR;
                    HBURST     = 3'b011; // INCR4
                    HWRITE     = 1'b1;
                end else if (write_top && HREADY && (beat_length == 4'd4) && enable && wrap_enable) begin
                    next_state = WRITE_STATE_ADDR;
                    HBURST     = 3'b010; // WRAP4
                    HWRITE     = 1'b1;
                end
            end

            WRITE_STATE_ADDR: begin
                HSIZE  = 3'b010; // 32-bit
                HWRITE = 1'b1;
                if ((HBURST == 3'b000) || (HBURST == 3'b011) || (HBURST == 3'b010)) begin
                    HTRANS     = 2'b10; // NONSEQ
                    next_state = WRITE_STATE_DATA;
                end
            end

            WRITE_STATE_DATA: begin
                if (HBURST == 3'b000) begin
                    if (HREADY) begin
                        HWDATA     = data_top;
                        HTRANS     = 2'b00;
                        next_state = IDLE_STATE;
                    end
                end else if ((HBURST == 3'b011) || (HBURST == 3'b010)) begin
                    HWDATA = mem[read_pointer];
                    HTRANS = 2'b11; // SEQ
                    if (count == (beat_length - 4'd1))
                        next_state = IDLE_STATE;
                    else
                        next_state = WRITE_STATE_DATA;
                end
            end

            default: next_state = IDLE_STATE;
        endcase

        HADDR = addr_internal;
    end
endmodule
