module ahb_slave (
    input  wire        HCLK,
    input  wire        HRESET,
    input  wire [31:0] HADDR,
    input  wire        HWRITE,
    input  wire [2:0]  HSIZE,
    input  wire [2:0]  HBURST,
    input  wire [1:0]  HTRANS,
    input  wire [31:0] HWDATA,
    output reg         HREADY,
    output reg  [1:0]  HRESP,
    output reg  [31:0] HRDATA
);
    parameter IDLE        = 2'b00;
    parameter SAMPLE_ST   = 2'b01;
    parameter WRITE_ST    = 2'b10;
    parameter WRITE_READY = 2'b11;

    reg [1:0]  PS, NS;
    reg [1:0]  htrans_internal;
    reg        hwrite_internal;
    reg [31:0] addr_internal;

    always @(posedge HCLK) begin
        if (HRESET)
            PS <= IDLE;
        else
            PS <= NS;
    end

    always @(*) begin
        NS              = IDLE;
        HREADY          = 1'b1;
        HRESP           = 2'b00;
        htrans_internal = HTRANS;
        hwrite_internal = HWRITE;
        addr_internal   = HADDR;

        case (PS)
            IDLE: begin
                HREADY = 1'b1;
                NS     = SAMPLE_ST;
            end

            SAMPLE_ST: begin
                htrans_internal = HTRANS;
                hwrite_internal = HWRITE;
                addr_internal   = HADDR;
                if ((htrans_internal == 2'b10 || htrans_internal == 2'b11) && (hwrite_internal == 1'b1))
                    NS = WRITE_ST;
                else
                    NS = IDLE;
            end

            WRITE_ST: begin
                HREADY = 1'b1;
                HRDATA = HWDATA; // Loopback as shown in video 2
                if (htrans_internal == 2'b00)
                    NS = IDLE;
                else
                    NS = WRITE_ST;
            end

            default: NS = IDLE;
        endcase
    end
endmodule
