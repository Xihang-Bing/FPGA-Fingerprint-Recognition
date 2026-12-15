module seg_display #(
    parameter SCAN_MAX = 16'd49999
)(
    input clk,
    input rst_n,
    input [7:0] disp_value,
    output reg [6:0] seg,
    output reg [1:0] an
);
reg [15:0] disp_cnt;
reg disp_sel;

wire [3:0] hex_digit;

assign hex_digit = disp_sel ?
    disp_value[3:0] : disp_value[7:4];

always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        disp_cnt <= 0;
        disp_sel <= 0;
        seg <= 7'b1111111;
        an <= 2'b11;
    end
    else begin
        if(disp_cnt >= SCAN_MAX) begin
            disp_cnt <= 0;
            disp_sel <= ~disp_sel;
            an <= disp_sel ? 2'b01 : 2'b10;
            case(hex_digit)
                4'h0: seg <= 7'b1000000;
                4'h1: seg <= 7'b1111001;
                4'h2: seg <= 7'b0100100;
                4'h3: seg <= 7'b0110000;
                4'h4: seg <= 7'b0011001;
                4'h5: seg <= 7'b0010010;
                4'h6: seg <= 7'b0000010;
                4'h7: seg <= 7'b1111000;
                4'h8: seg <= 7'b0000000;
                4'h9: seg <= 7'b0010000;
                4'hA: seg <= 7'b0001000;
                4'hB: seg <= 7'b0000011;
                4'hC: seg <= 7'b1000110;
                4'hD: seg <= 7'b0100001;
                4'hE: seg <= 7'b0000110;
                4'hF: seg <= 7'b0001110;
                default: seg <= 7'b1111111;
            endcase

        end
        else begin
            disp_cnt <= disp_cnt + 1;
        end
    end
end
endmodule