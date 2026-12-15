
module fp_cmd_tx (
    input clk,
    input rst_n,
    input cmd_start,
    input [1:0] cmd_type,
    input [15:0] page_id,
    input as_tx_done_p,

    output reg as_tx_start,
    output reg [7:0] as_tx_data,
    output reg cmd_done
);

localparam ST_IDLE = 2'd0;
localparam ST_SEND = 2'd1;
localparam ST_WAIT = 2'd2;

reg [1:0] send_mode;
reg [4:0] send_cnt;
reg [1:0] cmd_type_reg;
reg [15:0] page_id_reg;
reg [4:0] cmd_len;

wire [15:0] delete_checksum;

assign delete_checksum =
    16'h0015 +
    {8'h00, page_id_reg[15:8]} +
    {8'h00, page_id_reg[7:0]};

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        send_mode <= ST_IDLE;
        send_cnt <= 0;
        cmd_type_reg <= 0;
        page_id_reg <= 0;
        cmd_len <= 0;
        as_tx_start <= 0;
        as_tx_data <= 0;
        cmd_done <= 0;
    end
    else begin
        as_tx_start <= 0;
        cmd_done <= 0;

        case(send_mode)

            ST_IDLE: begin
                send_cnt <= 0;

                if(cmd_start) begin
                    cmd_type_reg <= cmd_type;
                    page_id_reg <= page_id;

                    if(cmd_type == 2'b11)
                        cmd_len <= 5'd16;
                    else
                        cmd_len <= 5'd12;

                    send_mode <= ST_SEND;
                end
            end

            ST_SEND: begin
                case(cmd_type_reg)

                    2'b00: begin
                        case(send_cnt)
                            5'd0: as_tx_data <= 8'hEF;
                            5'd1: as_tx_data <= 8'h01;
                            5'd2: as_tx_data <= 8'hFF;
                            5'd3: as_tx_data <= 8'hFF;
                            5'd4: as_tx_data <= 8'hFF;
                            5'd5: as_tx_data <= 8'hFF;
                            5'd6: as_tx_data <= 8'h01;
                            5'd7: as_tx_data <= 8'h00;
                            5'd8: as_tx_data <= 8'h03;
                            5'd9: as_tx_data <= 8'h10;
                            5'd10: as_tx_data <= 8'h00;
                            5'd11: as_tx_data <= 8'h14;
                            default: as_tx_data <= 8'h00;
                        endcase
                    end

                    2'b01: begin
                        case(send_cnt)
                            5'd0: as_tx_data <= 8'hEF;
                            5'd1: as_tx_data <= 8'h01;
                            5'd2: as_tx_data <= 8'hFF;
                            5'd3: as_tx_data <= 8'hFF;
                            5'd4: as_tx_data <= 8'hFF;
                            5'd5: as_tx_data <= 8'hFF;
                            5'd6: as_tx_data <= 8'h01;
                            5'd7: as_tx_data <= 8'h00;
                            5'd8: as_tx_data <= 8'h03;
                            5'd9: as_tx_data <= 8'h11;
                            5'd10: as_tx_data <= 8'h00;
                            5'd11: as_tx_data <= 8'h15;
                            default: as_tx_data <= 8'h00;
                        endcase
                    end

                    2'b10: begin
                        case(send_cnt)
                            5'd0: as_tx_data <= 8'hEF;
                            5'd1: as_tx_data <= 8'h01;
                            5'd2: as_tx_data <= 8'hFF;
                            5'd3: as_tx_data <= 8'hFF;
                            5'd4: as_tx_data <= 8'hFF;
                            5'd5: as_tx_data <= 8'hFF;
                            5'd6: as_tx_data <= 8'h01;
                            5'd7: as_tx_data <= 8'h00;
                            5'd8: as_tx_data <= 8'h03;
                            5'd9: as_tx_data <= 8'h0D;
                            5'd10: as_tx_data <= 8'h00;
                            5'd11: as_tx_data <= 8'h11;
                            default: as_tx_data <= 8'h00;
                        endcase
                    end

                    2'b11: begin
                        case(send_cnt)
                            5'd0: as_tx_data <= 8'hEF;
                            5'd1: as_tx_data <= 8'h01;
                            5'd2: as_tx_data <= 8'hFF;
                            5'd3: as_tx_data <= 8'hFF;
                            5'd4: as_tx_data <= 8'hFF;
                            5'd5: as_tx_data <= 8'hFF;
                            5'd6: as_tx_data <= 8'h01;
                            5'd7: as_tx_data <= 8'h00;
                            5'd8: as_tx_data <= 8'h07;
                            5'd9: as_tx_data <= 8'h0C;
                            5'd10: as_tx_data <= page_id_reg[15:8];
                            5'd11: as_tx_data <= page_id_reg[7:0];
                            5'd12: as_tx_data <= 8'h00;
                            5'd13: as_tx_data <= 8'h01;
                            5'd14: as_tx_data <= delete_checksum[15:8];
                            5'd15: as_tx_data <= delete_checksum[7:0];
                            default: as_tx_data <= 8'h00;
                        endcase
                    end

                    default: begin
                        as_tx_data <= 8'h00;
                    end

                endcase

                as_tx_start <= 1'b1;
                send_mode <= ST_WAIT;
            end

            ST_WAIT: begin
                if(as_tx_done_p) begin
                    send_cnt <= send_cnt + 1'b1;

                    if(send_cnt < cmd_len - 1'b1) begin
                        send_mode <= ST_SEND;
                    end
                    else begin
                        send_mode <= ST_IDLE;
                        cmd_done <= 1'b1;
                    end
                end
            end

            default: begin
                send_mode <= ST_IDLE;
                send_cnt <= 0;
            end

        endcase
    end
end

endmodule
