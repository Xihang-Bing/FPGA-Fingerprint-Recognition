`timescale 1ns/1ps

module tb_system;

reg clk;
reg rst_n;

reg [3:0] keys;
reg [9:0] digits;
reg key_confirm_pulse;
reg key_cancel_pulse;
reg reset_anim_done;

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
reg as_tx_done_p;

reg [7:0] as_rx_data;
reg as_rx_done_p;

wire [15:0] rx_page_id;
wire [7:0] confirm_code;
wire packet_valid;
wire packet_error;

wire [2:0] led_mode;
wire [7:0] disp_value;

localparam ST_RESET    = 3'd0;
localparam ST_IDLE     = 3'd1;
localparam ST_INPUT    = 3'd2;
localparam ST_SEND     = 3'd3;
localparam ST_WAIT_ACK = 3'd4;
localparam ST_SUCCESS  = 3'd5;
localparam ST_FAIL     = 3'd6;
localparam ST_ERROR    = 3'd7;

localparam LED_IDLE     = 3'd0;
localparam LED_RESET    = 3'd1;
localparam LED_WAIT     = 3'd2;
localparam LED_SUCCESS  = 3'd3;
localparam LED_FAIL     = 3'd4;
localparam LED_OVERFLOW = 3'd5;
localparam LED_ERROR    = 3'd6;

localparam TIMEOUT_MAX  = 29'd127;
localparam FEEDBACK_MAX = 29'd4;

integer tx_count;
integer test_count;

page_input u_page_input(
    .clk(clk),
    .rst_n(rst_n),
    .page_start(page_start),

    .key00_pulse(digits[0]),
    .key01_pulse(digits[1]),
    .key02_pulse(digits[2]),
    .key03_pulse(digits[3]),
    .key04_pulse(digits[4]),
    .key05_pulse(digits[5]),
    .key06_pulse(digits[6]),
    .key07_pulse(digits[7]),
    .key08_pulse(digits[8]),
    .key09_pulse(digits[9]),

    .key_confirm_pulse(key_confirm_pulse),
    .key_cancel_pulse(key_cancel_pulse),

    .page_confirm(page_confirm),
    .page_id(page_id),
    .page_overflow(page_overflow),
    .wait_page_mode(wait_page_mode)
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

    .as_rx_data(as_rx_data),
    .as_rx_done_p(as_rx_done_p),

    .rx_page_id(rx_page_id),
    .confirm_code(confirm_code),
    .packet_valid(packet_valid),
    .packet_error(packet_error)
);

fp_ctrl #(
    .TIMEOUT_MAX(TIMEOUT_MAX),
    .FEEDBACK_MAX(FEEDBACK_MAX)
) u_fp_ctrl(
    .clk(clk),
    .rst_n(rst_n),

    .key1_pulse(keys[0]),
    .key2_pulse(keys[1]),
    .key3_pulse(keys[2]),
    .key4_pulse(keys[3]),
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

initial clk = 0;
always #10 clk = ~clk;

always @(posedge clk or negedge rst_n) begin
    if(!rst_n)
        tx_count <= 0;
    else if(as_tx_start)
        tx_count <= tx_count + 1;
end

task tick;
    begin
        @(posedge clk);
        #1;
    end
endtask

task verify;
    input condition;
    input [799:0] message;
    begin
        if(condition !== 1'b1) begin
            $display("[FAIL] %0s", message);
            $display("Time=%0t", $time);
            $display("State=%0d LED=%0d Display=%02h",
                     u_fp_ctrl.state, led_mode, disp_value);
            $display("Page=%04h CmdPage=%04h CmdType=%02b",
                     page_id, cmd_page_id, cmd_type);
            $display("TX=%02h TXCount=%0d",
                     as_tx_data, tx_count);
            $display("Valid=%b Error=%b Code=%02h",
                     packet_valid, packet_error, confirm_code);
            $finish;
        end
    end
endtask

task pass_test;
    begin
        test_count = test_count + 1;
        $display("[PASS] Test %0d", test_count);
    end
endtask

task wait_state;
    input [2:0] expected_state;
    integer n;
    begin
        n = 0;

        while(u_fp_ctrl.state !== expected_state &&
              n < 64) begin
            tick;
            n = n + 1;
        end

        verify(u_fp_ctrl.state === expected_state,
               "State transition timeout");
    end
endtask

task reset_system;
    begin
        rst_n = 0;
        keys = 0;
        digits = 0;
        key_confirm_pulse = 0;
        key_cancel_pulse = 0;
        reset_anim_done = 0;

        as_tx_done_p = 0;
        as_rx_data = 0;
        as_rx_done_p = 0;

        repeat(3) tick;

        verify(u_fp_ctrl.state == ST_RESET,
               "Reset state");

        verify(led_mode == LED_RESET,
               "Reset LED");

        verify(tx_count == 0,
               "Reset TX counter");

        rst_n = 1;
        tick;

        reset_anim_done = 1;
        tick;
        reset_anim_done = 0;

        verify(u_fp_ctrl.state == ST_IDLE,
               "Boot complete");

        verify(led_mode == LED_IDLE,
               "Boot idle LED");

        tick;
    end
endtask

task press_key;
    input [3:0] key_mask;
    begin
        keys = key_mask;
        tick;
        keys = 0;
    end
endtask

task press_digit;
    input [3:0] digit;
    begin
        digits = 10'b0000000001 << digit;
        tick;

        digits = 0;
        tick;
    end
endtask

task press_confirm;
    begin
        key_confirm_pulse = 1;
        tick;

        key_confirm_pulse = 0;
        tick;
    end
endtask

task press_cancel;
    begin
        key_cancel_pulse = 1;
        tick;

        key_cancel_pulse = 0;
        tick;
    end
endtask

task begin_page_input;
    begin
        press_key(4'b1000);

        verify(page_start == 1,
               "Page start handshake");

        verify(u_fp_ctrl.state == ST_INPUT,
               "Enter input state");

        tick;

        verify(wait_page_mode == 1,
               "Page input module activated");

        verify(page_start == 0,
               "Page start pulse cleared");

        tick;

        verify(page_id == 0,
               "Page ID initialized");
    end
endtask

function [7:0] expected_tx_byte;
    input [1:0] typ;
    input [15:0] pid;
    input integer index;

    reg [15:0] checksum;

    begin
        checksum = 16'h0015 +
                   {8'h00, pid[15:8]} +
                   {8'h00, pid[7:0]};

        case(index)
            0: expected_tx_byte = 8'hEF;
            1: expected_tx_byte = 8'h01;

            2,3,4,5:
                expected_tx_byte = 8'hFF;

            6: expected_tx_byte = 8'h01;
            7: expected_tx_byte = 8'h00;

            8: begin
                if(typ == 2'b11)
                    expected_tx_byte = 8'h07;
                else
                    expected_tx_byte = 8'h03;
            end

            9: begin
                case(typ)
                    2'b00: expected_tx_byte = 8'h10;
                    2'b01: expected_tx_byte = 8'h11;
                    2'b10: expected_tx_byte = 8'h0D;
                    2'b11: expected_tx_byte = 8'h0C;
                    default: expected_tx_byte = 8'hXX;
                endcase
            end

            10: begin
                if(typ == 2'b11)
                    expected_tx_byte = pid[15:8];
                else
                    expected_tx_byte = 8'h00;
            end

            11: begin
                case(typ)
                    2'b00: expected_tx_byte = 8'h14;
                    2'b01: expected_tx_byte = 8'h15;
                    2'b10: expected_tx_byte = 8'h11;
                    2'b11: expected_tx_byte = pid[7:0];
                    default: expected_tx_byte = 8'hXX;
                endcase
            end

            12: expected_tx_byte = 8'h00;
            13: expected_tx_byte = 8'h01;
            14: expected_tx_byte = checksum[15:8];
            15: expected_tx_byte = checksum[7:0];

            default:
                expected_tx_byte = 8'hXX;
        endcase
    end
endfunction

task receive_command;
    input [1:0] typ;
    input [15:0] pid;

    integer length;
    integer index;
    integer wait_cycles;
    integer initial_tx_count;

    reg [7:0] expected_byte;

    begin
        initial_tx_count = tx_count;

        if(typ == 2'b11)
            length = 16;
        else
            length = 12;

        verify(cmd_type == typ,
               "Command type mismatch");

        if(typ == 2'b11)
            verify(cmd_page_id == pid,
                   "Delete page ID mismatch");

        $write("TX: ");

        for(index = 0; index < length;
            index = index + 1) begin

            wait_cycles = 0;

            while(as_tx_start !== 1'b1 &&
                  wait_cycles < 32) begin
                tick;
                wait_cycles = wait_cycles + 1;
            end

            verify(as_tx_start === 1'b1,
                   "TX start timeout");

            expected_byte =
                expected_tx_byte(typ, pid, index);

            if(as_tx_data !== expected_byte) begin
                $display("");
                $display("Byte index=%0d", index);
                $display("Expected=%02h Actual=%02h",
                         expected_byte, as_tx_data);

                verify(1'b0, "Command byte mismatch");
            end

            $write("%02h ", as_tx_data);

            tick;

            verify(as_tx_start == 0,
                   "TX start must be a single pulse");

            tick;

            verify(as_tx_start == 0,
                   "TX started before UART done");

            as_tx_done_p = 1;
            tick;
            as_tx_done_p = 0;
        end

        $display("");

        wait_state(ST_WAIT_ACK);

        verify(tx_count - initial_tx_count == length,
               "Incorrect command byte count");

        verify(led_mode == LED_WAIT,
               "Wait ACK LED");

        verify(as_tx_start == 0,
               "Unexpected extra byte");
    end
endtask

task send_rx_byte;
    input [7:0] data;
    begin
        as_rx_data = data;
        as_rx_done_p = 1;

        tick;

        as_rx_done_p = 0;

        tick;
    end
endtask

task send_ack;
    input [15:0] len;
    input [7:0] code;
    input [15:0] pid;
    input [15:0] score;
    input bad_checksum;

    reg [15:0] checksum;

    begin
        checksum = 16'h0007 +
                   {8'h00, len[15:8]} +
                   {8'h00, len[7:0]} +
                   {8'h00, code};

        if(len == 16'd5 || len == 16'd7)
            checksum = checksum +
                       {8'h00, pid[15:8]} +
                       {8'h00, pid[7:0]};

        if(len == 16'd7)
            checksum = checksum +
                       {8'h00, score[15:8]} +
                       {8'h00, score[7:0]};

        if(bad_checksum)
            checksum = checksum ^ 16'h0001;

        $display(
            "RX: Length=%0d Code=%02h Page=%04h Checksum=%04h",
            len + 9, code, pid, checksum
        );

        send_rx_byte(8'hEF);
        send_rx_byte(8'h01);

        send_rx_byte(8'hFF);
        send_rx_byte(8'hFF);
        send_rx_byte(8'hFF);
        send_rx_byte(8'hFF);

        send_rx_byte(8'h07);

        send_rx_byte(len[15:8]);
        send_rx_byte(len[7:0]);

        send_rx_byte(code);

        if(len == 16'd5 || len == 16'd7) begin
            send_rx_byte(pid[15:8]);
            send_rx_byte(pid[7:0]);
        end

        if(len == 16'd7) begin
            send_rx_byte(score[15:8]);
            send_rx_byte(score[7:0]);
        end

        send_rx_byte(checksum[15:8]);
        send_rx_byte(checksum[7:0]);
    end
endtask

task check_feedback;
    input [2:0] expected_state;
    input [2:0] expected_led;
    input [7:0] expected_display;

    begin
        verify(u_fp_ctrl.state == expected_state,
               "Feedback state mismatch");

        verify(led_mode == expected_led,
               "Feedback LED mismatch");

        verify(disp_value == expected_display,
               "Feedback display mismatch");

        repeat(FEEDBACK_MAX) begin
            tick;

            verify(u_fp_ctrl.state == expected_state,
                   "Feedback ended early");

            verify(led_mode == expected_led,
                   "Feedback LED changed early");

            verify(disp_value == expected_display,
                   "Feedback display changed early");
        end

        tick;

        verify(u_fp_ctrl.state == ST_IDLE,
               "Feedback return to idle");

        verify(led_mode == LED_IDLE,
               "Idle LED");

        verify(disp_value == 0,
               "Idle display");
    end
endtask

task check_error;
    input [7:0] expected_display;
    begin
        verify(u_fp_ctrl.state == ST_ERROR,
               "Error state");

        verify(led_mode == LED_ERROR,
               "Error LED");

        verify(disp_value == expected_display,
               "Error display");
    end
endtask

initial begin
    test_count = 0;

    $display("============================");
    $display("SYSTEM INTEGRATION TEST");
    $display("============================");

    $display("TEST 1: Reset and boot");

    reset_system;

    pass_test;

    $display("TEST 2: Enroll success");

    press_key(4'b0001);

    receive_command(2'b00, 16'h0000);

    send_ack(
        16'd5,
        8'h00,
        16'h007B,
        16'h0000,
        0
    );

    check_feedback(
        ST_SUCCESS,
        LED_SUCCESS,
        8'h7B
    );

    pass_test;

    $display("TEST 3: Match success");

    press_key(4'b0010);

    receive_command(2'b01, 16'h0000);

    send_ack(
        16'd7,
        8'h00,
        16'h0025,
        16'h0064,
        0
    );

    check_feedback(
        ST_SUCCESS,
        LED_SUCCESS,
        8'h25
    );

    pass_test;

    $display("TEST 4: Clear success");

    press_key(4'b0100);

    receive_command(2'b10, 16'h0000);

    send_ack(
        16'd3,
        8'h00,
        16'h0000,
        16'h0000,
        0
    );

    check_feedback(
        ST_SUCCESS,
        LED_SUCCESS,
        8'h00
    );

    pass_test;

    $display("TEST 5: Delete page 123");

    begin_page_input;

    press_digit(1);

    verify(page_id == 16'd1,
           "Input digit 1");

    press_digit(2);

    verify(page_id == 16'd12,
           "Input digit 2");

    press_digit(3);

    verify(page_id == 16'd123,
           "Input digit 3");

    verify(disp_value == 8'h7B,
           "Page input display");

    press_confirm;

    receive_command(2'b11, 16'd123);

    send_ack(
        16'd3,
        8'h00,
        16'h0000,
        16'h0000,
        0
    );

    check_feedback(
        ST_SUCCESS,
        LED_SUCCESS,
        8'h00
    );

    pass_test;

    $display("TEST 6: Delete page zero");

    begin_page_input;

    press_digit(0);
    press_confirm;

    receive_command(2'b11, 16'd0);

    send_ack(
        16'd3,
        8'h00,
        16'h0000,
        16'h0000,
        0
    );

    check_feedback(
        ST_SUCCESS,
        LED_SUCCESS,
        8'h00
    );

    pass_test;

    $display("TEST 7: Empty page confirmation");

    begin_page_input;

    press_confirm;

    verify(u_fp_ctrl.state == ST_INPUT,
           "Empty input must not start delete");

    verify(cmd_start == 0,
           "Unexpected command");

    press_cancel;

    verify(u_fp_ctrl.state == ST_IDLE,
           "Cancel empty input");

    pass_test;

    $display("TEST 8: Cancel page input");

    begin_page_input;

    press_digit(8);
    press_digit(8);

    verify(page_id == 16'd88,
           "Page before cancel");

    press_cancel;

    verify(u_fp_ctrl.state == ST_IDLE,
           "Cancel return to idle");

    verify(wait_page_mode == 0,
           "Page input mode released");

    verify(disp_value == 0,
           "Cancel display cleared");

    verify(cmd_start == 0,
           "Cancel must not send command");

    pass_test;

    $display("TEST 9: Page overflow protection");

    begin_page_input;

    press_digit(2);
    press_digit(5);
    press_digit(5);

    verify(page_id == 16'd255,
           "Maximum page ID");

    press_digit(6);

    verify(page_id == 16'd255,
           "Overflow preserves legal page");

    verify(page_overflow == 1,
           "Overflow flag");

    verify(led_mode == LED_OVERFLOW,
           "Overflow LED");

    press_confirm;

    verify(u_fp_ctrl.state == ST_INPUT,
           "Overflow prevents confirmation");

    verify(cmd_start == 0,
           "Overflow prevents TX");

    press_cancel;

    verify(u_fp_ctrl.state == ST_IDLE,
           "Overflow cancel recovery");

    verify(page_overflow == 0,
           "Overflow flag cleared");

    pass_test;

    $display("TEST 10: Delete maximum page");

    begin_page_input;

    press_digit(2);
    press_digit(5);
    press_digit(5);

    press_confirm;

    receive_command(2'b11, 16'd255);

    send_ack(
        16'd3,
        8'h00,
        16'h0000,
        16'h0000,
        0
    );

    check_feedback(
        ST_SUCCESS,
        LED_SUCCESS,
        8'h00
    );

    pass_test;

    $display("TEST 11: Match failure");

    press_key(4'b0010);

    receive_command(2'b01, 16'h0000);

    send_ack(
        16'd3,
        8'h09,
        16'h0000,
        16'h0000,
        0
    );

    check_feedback(
        ST_FAIL,
        LED_FAIL,
        8'h09
    );

    pass_test;

    $display("TEST 12: Ignore keys while busy");

    press_key(4'b0001);

    receive_command(2'b00, 16'h0000);

    press_key(4'b1000);
    tick;

    verify(u_fp_ctrl.state == ST_WAIT_ACK,
           "Busy key ignored");

    verify(page_start == 0,
           "Unexpected page input");

    send_ack(
        16'd5,
        8'h00,
        16'h0066,
        16'h0000,
        0
    );

    check_feedback(
        ST_SUCCESS,
        LED_SUCCESS,
        8'h66
    );

    pass_test;

    $display("TEST 13: ACK checksum error");

    press_key(4'b0001);

    receive_command(2'b00, 16'h0000);

    send_ack(
        16'd5,
        8'h00,
        16'h0012,
        16'h0000,
        1
    );

    check_error(8'hE1);

    pass_test;

    $display("TEST 14: Error lock");

    press_key(4'b1111);

    repeat(10) begin
        tick;

        check_error(8'hE1);

        verify(cmd_start == 0 &&
               page_start == 0 &&
               as_tx_start == 0,
               "Error lock violated");
    end

    pass_test;

    $display("TEST 15: ACK timeout");

    reset_system;

    press_key(4'b0010);

    receive_command(2'b01, 16'h0000);

    repeat(TIMEOUT_MAX + 1) tick;

    check_error(8'hE2);

    pass_test;

    $display("TEST 16: Incomplete ACK timeout");

    reset_system;

    press_key(4'b0001);

    receive_command(2'b00, 16'h0000);

    send_rx_byte(8'hEF);
    send_rx_byte(8'h01);
    send_rx_byte(8'hFF);
    send_rx_byte(8'hFF);

    repeat(TIMEOUT_MAX + 1) tick;

    check_error(8'hE2);

    pass_test;

    $display("TEST 17: Reset recovery after incomplete ACK");

    reset_system;

    press_key(4'b0001);

    receive_command(2'b00, 16'h0000);

    send_ack(
        16'd5,
        8'h00,
        16'h0055,
        16'h0000,
        0
    );

    check_feedback(
        ST_SUCCESS,
        LED_SUCCESS,
        8'h55
    );

    pass_test;

    $display("============================");
    $display("ALL %0d SYSTEM TESTS PASSED", test_count);
    $display("============================");

    $finish;
end

initial begin
    #1000000;
    $display("[FAIL] Global simulation timeout");
    $finish;
end

endmodule