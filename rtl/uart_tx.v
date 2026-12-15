module uart_tx #(
    parameter CLK_FREQ = 50000000,
    parameter BAUD_RATE = 57600
)(
    input clk,
    input rst_n,
    input tx_start,
    input [7:0] tx_data,

    output reg tx,
    output reg tx_busy,
    output reg tx_done
);

localparam BAUD_DIV = CLK_FREQ / BAUD_RATE;

reg [15:0] cnt;
reg [3:0] bit_cnt;
reg [8:0] shift;

always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        tx <= 1;
        tx_busy <= 0;
        tx_done <= 0;
        cnt <= 0;
        bit_cnt <= 0;
    end else begin

        tx_done <= 0;

        // ------------------ 启动发送 ------------------
        if(tx_start && !tx_busy) begin
            tx_busy <= 1;
            cnt <= 0;
            bit_cnt <= 0;
            tx <= 1'b0;
            shift <= {1'b1, tx_data};
        end

        // ------------------ 发送过程 ------------------
        else if(tx_busy) begin
            if(cnt == BAUD_DIV - 1) begin
                cnt <= 0;
        
                if(bit_cnt == 9) begin
                    tx_busy <= 0;
                    tx_done <= 1;
                    tx <= 1;
                end
                else begin
                    tx <= shift[0];
                    shift <= shift >> 1;
                    bit_cnt <= bit_cnt + 1'b1;
                end
            end
            else begin
                cnt <= cnt + 1'b1;
            end
        end
    end
end

endmodule