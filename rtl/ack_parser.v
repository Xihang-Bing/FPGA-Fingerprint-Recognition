module ack_parser(
    input clk,
    input rst_n,
    input [7:0] as_rx_data,
    input as_rx_done_p,

    output reg [15:0] rx_page_id,
    output reg [7:0] confirm_code,
    output reg packet_valid,
    output reg packet_error
);

reg [1:0] valid_state;
reg [3:0] recv_cnt;
reg [15:0] packet_len;
reg [15:0] checksum_calc;
reg [15:0] checksum_recv;

localparam ST_IDLE  = 2'd0;
localparam ST_HEAD  = 2'd1;
localparam ST_RECV  = 2'd2; 

always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        valid_state <= ST_IDLE;
        recv_cnt <= 0;
        packet_len <= 0;
        checksum_calc <= 0;
        checksum_recv <= 0;
        confirm_code <= 0;
        rx_page_id <= 0;
        packet_valid <= 0;
        packet_error <= 0;
    end
    else begin
        packet_valid <= 1'b0;
        packet_error <= 1'b0;
        if(as_rx_done_p) begin
            case(valid_state)
                ST_IDLE:begin
                    if(as_rx_data == 8'hEF) begin
                        valid_state <= ST_HEAD;
                    end
                end
                ST_HEAD:begin
                    if(as_rx_data == 8'h01) begin
                        valid_state <= ST_RECV;
                        recv_cnt <= 0;
                        checksum_calc <= 0;
                        rx_page_id <= 0;
                    end
                    else if(as_rx_data !== 8'hEF) begin
                        valid_state <= ST_IDLE;
                    end
                end
                ST_RECV:begin
                    case(recv_cnt)
                        4'd0, 4'd1, 4'd2, 4'd3: begin
                            if(as_rx_data == 8'hFF) begin
                                recv_cnt <= recv_cnt + 1'b1;
                            end
                            else begin
                                valid_state <= ST_IDLE;
                                recv_cnt <= 0;
                                packet_error <= 1'b1;
                            end
                        end
                        4'd4: begin
                            if(as_rx_data == 8'h07) begin
                                recv_cnt <= recv_cnt + 1'b1;
                                checksum_calc <= checksum_calc + as_rx_data;
                            end
                            else begin
                                valid_state <= ST_IDLE;
                                recv_cnt <= 0;
                                packet_error <= 1'b1;
                            end
                        end
                        4'd5: begin
                            packet_len[15:8] <= as_rx_data;
                            checksum_calc <= checksum_calc + as_rx_data;
                            recv_cnt <= recv_cnt + 1'b1;
                        end
                        4'd6: begin
                            if ({packet_len[15:8], as_rx_data} == 3 || 
                                {packet_len[15:8], as_rx_data} == 5 ||
                                {packet_len[15:8], as_rx_data} == 7) begin
                                packet_len[7:0] <= as_rx_data;
                                checksum_calc <= checksum_calc + as_rx_data;
                                recv_cnt <= recv_cnt + 1'b1;
                            end
                            else begin
                                valid_state <= ST_IDLE;
                                recv_cnt <= 0;
                                packet_error <= 1'b1;
                            end

                        end
                        4'd7: begin
                            confirm_code <= as_rx_data;
                            checksum_calc <= checksum_calc + as_rx_data;
                            recv_cnt <= recv_cnt + 1'b1;
                        end
                        default: begin
                            if(recv_cnt == packet_len + 5) begin
                                checksum_recv[15:8] <= as_rx_data;
                                recv_cnt <= recv_cnt + 1'b1;
                            end
                            else if(recv_cnt == packet_len + 6) begin
                                checksum_recv[7:0] <= as_rx_data;
                                if(checksum_calc == {checksum_recv[15:8], as_rx_data}) begin
                                    valid_state <= ST_IDLE;
                                    recv_cnt <= 0;
                                    packet_valid <= 1'b1;
                                end
                                else begin
                                    valid_state <= ST_IDLE;
                                    recv_cnt <= 0;
                                    packet_error <= 1'b1;
                                end
                            end
                            else begin
                                checksum_calc <= checksum_calc + as_rx_data;
                                recv_cnt <= recv_cnt + 1'b1;
                                if(recv_cnt == 4'd8) begin
                                    rx_page_id[15:8] <= as_rx_data;
                                end
                                else if(recv_cnt == 4'd9)
                                    rx_page_id[7:0] <= as_rx_data;
                            end

                        end
                    endcase
                end
                default: begin
                    valid_state <= ST_IDLE;
                    recv_cnt <= 0;
                end
            endcase
        end
    end
end
    
endmodule