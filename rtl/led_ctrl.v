module led_ctrl(
    input clk,
    input rst_n,
    input [2:0] led_mode,
    output reg [7:0] led_blue,
    output reg led_red,
    output reg reset_anim_done
);

localparam LED_IDLE     = 3'd0;
localparam LED_RESET    = 3'd1;
localparam LED_WAIT     = 3'd2;
localparam LED_SUCCESS  = 3'd3;
localparam LED_FAIL     = 3'd4;
localparam LED_OVERFLOW = 3'd5;
localparam LED_ERROR    = 3'd6;

//呼吸灯

parameter PWM_MAX = 16'd49999;
parameter UPDATE_MAX = 19'd499999;

reg [15:0] pwm_cnt;
reg [15:0] duty;
reg [7:0] duty_cnt = 0;
reg [18:0] update_cnt;

wire pwm_out;

assign pwm_out = (pwm_cnt < duty);

always @(posedge clk or negedge rst_n) begin
    if(!rst_n)
        pwm_cnt <= 0;
    else if(led_mode == LED_WAIT) begin
        if(pwm_cnt >= PWM_MAX)
            pwm_cnt <= 0;
        else
            pwm_cnt <= pwm_cnt + 1'b1;
    end
    else
        pwm_cnt <= 0;
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        duty <= 0;
        duty_cnt <= 0;
        update_cnt <= 0;
    end
    else if (led_mode == LED_WAIT) begin
        if (update_cnt == UPDATE_MAX) begin
            update_cnt <= 0;

            if(duty_cnt < 100) begin
                duty <= duty + 16'd500;
                duty_cnt <= duty_cnt + 1'd1;
            end
            else if (duty_cnt < 199) begin
                duty <= duty - 16'd500;
                duty_cnt <= duty_cnt + 1'd1;
            end
            else begin
                duty <= 0;
                duty_cnt <= 0;
            end
        end
        else if (update_cnt < UPDATE_MAX) begin
            update_cnt <= update_cnt + 1;
        end
        else begin
            update_cnt <= 0;
            duty <= 0;
            duty_cnt <= 0;
        end
    end
    else begin
        duty <= 0;
        duty_cnt <= 0;
        update_cnt <= 0;
    end
end


//流水灯

reg [3:0] i_flow = 0;
reg [22:0] water_cnt = 0;

reg [7:0] flow_blue = 8'b11111111;

parameter FLOW_MAX = 23'd4999999;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        flow_blue <= 8'b11111111;
        i_flow <= 0;
        water_cnt <= 0;
        reset_anim_done <= 0;
    end
    else if (led_mode == LED_RESET) begin

        reset_anim_done <= 0;

        if(i_flow < 8) begin

            flow_blue <= 8'b11111111;
            flow_blue[i_flow] <= 1'b0;

            if (water_cnt < FLOW_MAX) begin
                water_cnt <= water_cnt + 1;
            end
            else begin
                water_cnt <= 0;
                i_flow <= i_flow + 1'b1;
            end

            if (i_flow == 7 && water_cnt == FLOW_MAX) begin
                reset_anim_done <= 1;
            end

        end
        else if (i_flow == 8) begin
            flow_blue <= 8'b11111111;
            water_cnt <= 0;
        end
    end
    else begin
        flow_blue <= 8'b11111111;
        i_flow <= 0;
        water_cnt <= 0;
        reset_anim_done <= 0;
    end
end


//红灯快闪

reg [22:0] blink_cnt;
reg blink_red = 0;

parameter BLINK_MAX = 23'd4999999;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        blink_red <= 0;
        blink_cnt <= 0;
    end
    else if (led_mode == LED_FAIL || led_mode == LED_OVERFLOW) begin
        if (blink_cnt < BLINK_MAX) begin
            blink_cnt <= blink_cnt + 1;
        end
        else begin
            blink_cnt <= 0;
            blink_red <= ~blink_red;
        end
    end
    else begin
        blink_red <= 0;
        blink_cnt <= 0;
    end
end


always @(*) begin

    if (!rst_n) begin
        led_red = 0;
        led_blue = 8'b11111111;
    end
    else begin

        case(led_mode)

            LED_IDLE: begin
                led_red = 0;
                led_blue = 8'b11111111;
            end

            LED_RESET: begin
                led_red = 0;
                led_blue = flow_blue;
            end

            LED_WAIT: begin
                led_blue = {8{~pwm_out}};
                led_red = 1'b0;
            end

            LED_FAIL: begin
                led_red = ~blink_red;
                led_blue = 8'b11111111;
            end

            LED_OVERFLOW: begin
                led_red = ~blink_red;
                led_blue = 8'b11111111;
            end

            LED_SUCCESS: begin
                led_red = 0;
                led_blue = 8'b00000000;
            end

            LED_ERROR: begin
                led_red = 1;
                led_blue = 8'b11111111;
            end

            default: begin
                led_red = 0;
                led_blue = 8'b11111111;
            end

        endcase
    end
end

endmodule