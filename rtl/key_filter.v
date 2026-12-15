module key_filter #(
    parameter DEBOUNCE_MAX = 20'd999999
)(
    input clk,
    input rst_n,
    input key_in,
    output reg key_flag
);

reg [19:0] cnt;
reg key_d0, key_d1;
reg key_stable;
reg key_stable_d;

// 消抖计时
always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        cnt <= 0;
        key_stable <= 1;
        key_d0 <= 1;
        key_d1 <= 1;
        key_stable_d <= 1;
    end 
    else begin
        key_d0 <= key_in;
        key_d1 <= key_d0;
        key_stable_d <= key_stable;
        if(key_d1 != key_stable) begin
            if(cnt < DEBOUNCE_MAX)
                cnt <= cnt + 1;
            else begin
                key_stable <= key_d1;
                cnt <= 0;
            end
        end
        else begin
            cnt <= 0;
        end
    end
end

always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        key_flag <= 0; 
    end else begin
        key_flag <= 0;       
        if((~key_stable) & key_stable_d) begin  
            key_flag <= 1;       // 脉冲
        end
    end
end

endmodule