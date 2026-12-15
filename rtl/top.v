module top(
    input clk,
    input rst_n,

    input as_rx,
    output as_tx,

    input [3:0] key_row,
    output [3:0] key_col,

    output [6:0] seg,
    output [1:0] an,

    output [7:0] led_blue,
    output led_red
);

wire key1_raw, key2_raw, key3_raw, key4_raw;
wire key00_raw, key01_raw, key02_raw, key03_raw, key04_raw;
wire key05_raw, key06_raw, key07_raw, key08_raw, key09_raw;
wire key_confirm_raw, key_cancel_raw;

wire key1_pulse, key2_pulse, key3_pulse, key4_pulse;
wire key00_pulse, key01_pulse, key02_pulse, key03_pulse, key04_pulse;
wire key05_pulse, key06_pulse, key07_pulse, key08_pulse, key09_pulse;
wire key_confirm_pulse, key_cancel_pulse;

wire page_start;
wire page_confirm;
wire [15:0] page_id;
wire page_overflow;
wire wait_page_mode;

wire cmd_start;
wire [1:0] cmd_type;
wire [15:0] cmd_page_id;
wire cmd_done;

wire as_tx_start;
wire [7:0] as_tx_data;
wire as_tx_done;
wire as_tx_done_p;

wire as_rx_done_p;

wire [15:0] rx_page_id;
wire [7:0] confirm_code;
wire packet_valid;
wire packet_error;

wire [2:0] led_mode;
wire reset_anim_done;

wire [7:0] disp_value;

reg as_tx_done_d;
reg rx_done_d;


key_filter u_key_filter1(.clk(clk), .rst_n(rst_n), .key_in(key1_raw), .key_flag(key1_pulse));
key_filter u_key_filter2(.clk(clk), .rst_n(rst_n), .key_in(key2_raw), .key_flag(key2_pulse));
key_filter u_key_filter3(.clk(clk), .rst_n(rst_n), .key_in(key3_raw), .key_flag(key3_pulse));
key_filter u_key_filter4(.clk(clk), .rst_n(rst_n), .key_in(key4_raw), .key_flag(key4_pulse));

key_filter u_key_filter01(.clk(clk), .rst_n(rst_n), .key_in(key01_raw), .key_flag(key01_pulse));
key_filter u_key_filter02(.clk(clk), .rst_n(rst_n), .key_in(key02_raw), .key_flag(key02_pulse));
key_filter u_key_filter03(.clk(clk), .rst_n(rst_n), .key_in(key03_raw), .key_flag(key03_pulse));
key_filter u_key_filter04(.clk(clk), .rst_n(rst_n), .key_in(key04_raw), .key_flag(key04_pulse));
key_filter u_key_filter05(.clk(clk), .rst_n(rst_n), .key_in(key05_raw), .key_flag(key05_pulse));
key_filter u_key_filter06(.clk(clk), .rst_n(rst_n), .key_in(key06_raw), .key_flag(key06_pulse));
key_filter u_key_filter07(.clk(clk), .rst_n(rst_n), .key_in(key07_raw), .key_flag(key07_pulse));
key_filter u_key_filter08(.clk(clk), .rst_n(rst_n), .key_in(key08_raw), .key_flag(key08_pulse));
key_filter u_key_filter09(.clk(clk), .rst_n(rst_n), .key_in(key09_raw), .key_flag(key09_pulse));
key_filter u_key_filter00(.clk(clk), .rst_n(rst_n), .key_in(key00_raw), .key_flag(key00_pulse));
key_filter u_key_filter_confirm(.clk(clk),.rst_n(rst_n),.key_in(key_confirm_raw),.key_flag(key_confirm_pulse));
key_filter u_key_filter_cancel(.clk(clk),.rst_n(rst_n),.key_in(key_cancel_raw),.key_flag(key_cancel_pulse));

uart_tx #(
    .CLK_FREQ(50000000),
    .BAUD_RATE(57600)
) u_as_tx(
    .clk(clk),
    .rst_n(rst_n),
    .tx_start(as_tx_start),
    .tx_data(as_tx_data),
    .tx(as_tx),
    .tx_busy(),
    .tx_done(as_tx_done)
);

wire [7:0] rx_data;
wire rx_done;

uart_rx #(
    .CLK_FREQ(50000000),
    .BAUD_RATE(57600)
) u_as_rx(
    .clk(clk),
    .rst_n(rst_n),
    .rx(as_rx),
    .rx_data(rx_data),
    .rx_done(rx_done)
);


key_scan u_key_scan(
    .clk(clk),
    .rst_n(rst_n),
    .key_row(key_row),
    .key_col(key_col),

    .key1_raw(key1_raw),
    .key2_raw(key2_raw),
    .key3_raw(key3_raw),
    .key4_raw(key4_raw),

    .key00_raw(key00_raw),
    .key01_raw(key01_raw),
    .key02_raw(key02_raw),
    .key03_raw(key03_raw),
    .key04_raw(key04_raw),
    .key05_raw(key05_raw),
    .key06_raw(key06_raw),
    .key07_raw(key07_raw),
    .key08_raw(key08_raw),
    .key09_raw(key09_raw),

    .key_confirm_raw(key_confirm_raw),
    .key_cancel_raw(key_cancel_raw)
);


page_input u_page_input(
    .clk(clk),
    .rst_n(rst_n),
    .page_start(page_start),

    .key00_pulse(key00_pulse),
    .key01_pulse(key01_pulse),
    .key02_pulse(key02_pulse),
    .key03_pulse(key03_pulse),
    .key04_pulse(key04_pulse),
    .key05_pulse(key05_pulse),
    .key06_pulse(key06_pulse),
    .key07_pulse(key07_pulse),
    .key08_pulse(key08_pulse),
    .key09_pulse(key09_pulse),

    .key_confirm_pulse(key_confirm_pulse),
    .key_cancel_pulse(key_cancel_pulse),

    .page_confirm(page_confirm),
    .page_id(page_id),
    .wait_page_mode(wait_page_mode),
    .page_overflow(page_overflow)
);

seg_display u_seg_display(
    .clk(clk),
    .rst_n(rst_n),
    .disp_value(disp_value),
    .seg(seg),
    .an(an)
);

led_ctrl u_led_ctrl(
    .clk(clk),
    .rst_n(rst_n),
    .led_mode(led_mode),
    .led_blue(led_blue),
    .led_red(led_red),
    .reset_anim_done(reset_anim_done)
);

fp_cmd_tx u_fp_cmd_tx(
    .clk(clk),
    .rst_n(rst_n),

    .cmd_start(cmd_start),
    .cmd_type(cmd_type),
    .page_id(cmd_page_id),

    .as_tx_done_p(as_tx_done_p),
    .as_tx_start(as_tx_start),
    .as_tx_data(as_tx_data),

    .cmd_done(cmd_done)
);

ack_parser u_ack_parser(
    .clk(clk),
    .rst_n(rst_n),

    .as_rx_data(rx_data),
    .as_rx_done_p(as_rx_done_p),

    .rx_page_id(rx_page_id),
    .confirm_code(confirm_code),
    .packet_valid(packet_valid),
    .packet_error(packet_error)
);

fp_ctrl u_fp_ctrl(
    .clk(clk),
    .rst_n(rst_n),

    .key1_pulse(key1_pulse),
    .key2_pulse(key2_pulse),
    .key3_pulse(key3_pulse),
    .key4_pulse(key4_pulse),
    .key_cancel_pulse(key_cancel_pulse),

    .page_id(page_id),
    .page_confirm(page_confirm),
    .page_overflow(page_overflow),

    .cmd_done(cmd_done),

    .rx_page_id(rx_page_id),
    .confirm_code(confirm_code),
    .packet_valid(packet_valid),
    .packet_error(packet_error),

    .reset_anim_done(reset_anim_done),

    .page_start(page_start),

    .cmd_start(cmd_start),
    .cmd_type(cmd_type),
    .cmd_page_id(cmd_page_id),

    .led_mode(led_mode),
    .disp_value(disp_value)
);

always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        as_tx_done_d <= 1'b0;
        rx_done_d <= 1'b0;
    end
    else begin
        as_tx_done_d <= as_tx_done;
        rx_done_d <= rx_done;
    end
end

assign as_tx_done_p = as_tx_done & ~as_tx_done_d;
assign as_rx_done_p = rx_done & ~rx_done_d;

endmodule
