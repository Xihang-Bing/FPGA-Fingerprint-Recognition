module fp_ctrl(
    input clk,
    input rst_n,

    input key1_pulse,
    input key2_pulse,
    input key3_pulse,
    input key4_pulse,
    input key_cancel_pulse,

    input [15:0] page_id,
    input page_confirm,
    input page_overflow,

    input cmd_done,

    input [15:0] rx_page_id,
    input [7:0] confirm_code,
    input packet_valid,
    input packet_error,

    input reset_anim_done,

    output reg page_start,

    output reg cmd_start,
    output reg [1:0] cmd_type,
    output reg [15:0] cmd_page_id,

    output reg [2:0] led_mode,
    output reg [7:0] disp_value
);

reg [2:0] state;
reg [28:0] time_cnt;

localparam ST_RESET     = 3'd0;
localparam ST_IDLE      = 3'd1;
localparam ST_INPUT     = 3'd2;
localparam ST_SEND      = 3'd3;

localparam ST_WAIT_ACK  = 3'd4;
localparam ST_SUCCESS   = 3'd5;
localparam ST_FAIL      = 3'd6;
localparam ST_ERROR     = 3'd7;

localparam LED_IDLE     = 3'd0;
localparam LED_RESET    = 3'd1;
localparam LED_WAIT     = 3'd2;
localparam LED_SUCCESS  = 3'd3;

localparam LED_FAIL     = 3'd4;
localparam LED_OVERFLOW = 3'd5;
localparam LED_ERROR    = 3'd6;

parameter TIMEOUT_MAX  = 29'd499999999;
parameter FEEDBACK_MAX = 29'd149999999;

always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        time_cnt <= 0;
        state <= ST_RESET;
        page_start <= 0;
        cmd_start <= 0;
        cmd_type <= 0;
        cmd_page_id <= 0;
        led_mode <= LED_RESET;
        disp_value <= 0;
    end
    else begin
        page_start <= 1'b0;
        cmd_start <= 1'b0;

        case(state)
            ST_RESET:begin
                if(reset_anim_done) begin
                    state <= ST_IDLE;
                    led_mode <= LED_IDLE;
                end
            end

            ST_IDLE:begin
                if(key1_pulse || key2_pulse || key3_pulse) begin
                    state <= ST_SEND;
                    cmd_start <= 1'b1;
                    led_mode <= LED_WAIT;
                    if(key1_pulse) begin
                        cmd_type <= 2'b00;    
                    end
                    else if(key2_pulse) begin
                        cmd_type <= 2'b01;
                    end
                    else begin
                        cmd_type <= 2'b10;
                    end
                end
                else if(key4_pulse) begin
                    state <= ST_INPUT;
                    led_mode <= LED_WAIT;
                    page_start <= 1'b1;
                end
                else begin
                    state <= ST_IDLE;
                end
            end

            ST_INPUT:begin
                if(key_cancel_pulse) begin
                    state <= ST_IDLE;
                    led_mode <= LED_IDLE;
                    disp_value <= 0;
                end

                else if(page_confirm) begin
                    cmd_type <= 2'b11;
                    cmd_page_id <= page_id;
                    cmd_start <= 1'b1;
                    state <= ST_SEND;
                    led_mode <= LED_WAIT;
                    disp_value <= page_id[7:0];
                end

                else if(page_overflow) begin
                    led_mode <= LED_OVERFLOW;
                end

                else begin
                    led_mode <= LED_WAIT;
                    disp_value <= page_id[7:0];
                end
            end

            ST_SEND:begin
                if(cmd_done) begin
                    state <= ST_WAIT_ACK;
                    time_cnt <= 0;
                end
            end

            ST_WAIT_ACK: begin
                if(packet_error) begin
                    state <= ST_ERROR;
                    led_mode <= LED_ERROR;
                    disp_value <= 8'hE1;
                    time_cnt <= 0;
                end
                else if(packet_valid) begin
                    time_cnt <= 0;

                    if(confirm_code == 8'h00) begin
                        state <= ST_SUCCESS;
                        led_mode <= LED_SUCCESS;

                        if(cmd_type == 2'b00 || cmd_type == 2'b01)
                            disp_value <= rx_page_id[7:0];
                        else
                            disp_value <= 8'h00;
                    end
                    else begin
                        state <= ST_FAIL;
                        led_mode <= LED_FAIL;
                        disp_value <= confirm_code;
                    end
                end
                else if(time_cnt >= TIMEOUT_MAX) begin
                    state <= ST_ERROR;
                    led_mode <= LED_ERROR;
                    disp_value <= 8'hE2;
                    time_cnt <= 0;
                end
                else begin
                    time_cnt <= time_cnt + 1'b1;
                end
            end

            ST_SUCCESS,ST_FAIL: begin             
                if(time_cnt == FEEDBACK_MAX) begin
                    time_cnt <= 0;
                    led_mode <= LED_IDLE;
                    disp_value <= 8'h00;
                    state <= ST_IDLE;
                end
                else begin
                    time_cnt <= time_cnt + 1;
                end
            end

            ST_ERROR: begin
                state <= ST_ERROR;
            end

            default:begin
                time_cnt <= 0;
                state <= ST_RESET;
                page_start <= 0;
                cmd_start <= 0;
                cmd_type <= 0;
                cmd_page_id <= 0;
                led_mode <= LED_RESET;
                disp_value <= 0;
            end
        endcase
    end
end


            

endmodule