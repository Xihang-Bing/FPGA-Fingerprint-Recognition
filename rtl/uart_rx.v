module uart_rx #(
    parameter CLK_FREQ = 50000000,
    parameter BAUD_RATE = 57600
)(
    input clk,
    input rst_n,
    input rx,

    output reg [7:0] rx_data,
    output reg rx_done
);

localparam BAUD_DIV = CLK_FREQ / BAUD_RATE;

reg [15:0] cnt;
reg [3:0] bit_cnt;
reg [7:0] shift;
reg busy;

reg r1, r2, r3;
wire start_edge = (r3 == 1 && r2 == 0);

always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        cnt <= 0;
        bit_cnt <= 0;
        busy <= 0;
        rx_done <= 0;
    end else begin

        rx_done <= 0;

	if(!busy) begin
		if(start_edge) begin    
        busy <= 1;
        cnt <= BAUD_DIV + (BAUD_DIV >> 1) - 1;  
        bit_cnt <= 0;
    end
end

        else begin
            if(cnt > 0)
                cnt <= cnt - 1;
            else begin
                cnt <= BAUD_DIV - 1;

                if(bit_cnt < 8) begin
                    shift[bit_cnt] <= r2;
                    bit_cnt <= bit_cnt + 1;
                end else begin
                    rx_data <= shift;
                    rx_done <= 1;
                    busy <= 0;
                end
            end
        end
    end
end

always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        r1 <= 1'b1;
        r2 <= 1'b1;
        r3 <= 1'b1;
    end
    else begin
        r1 <= rx;
        r2 <= r1;
        r3 <= r2;
    end
end

endmodule