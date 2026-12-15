
`timescale 1ns/1ps

module tb_fp_ctrl;

reg clk;
reg rst_n;

reg key1_pulse;
reg key2_pulse;
reg key3_pulse;
reg key4_pulse;
reg key_cancel_pulse;

reg [15:0] page_id;
reg page_confirm;
reg page_overflow;

reg cmd_done;

reg [15:0] rx_page_id;
reg [7:0] confirm_code;
reg packet_valid;
reg packet_error;

reg reset_anim_done;

wire page_start;
wire cmd_start;
wire [1:0] cmd_type;
wire [15:0] cmd_page_id;
wire [2:0] led_mode;
wire [7:0] disp_value;

localparam TIMEOUT_MAX = 9;
localparam FEEDBACK_MAX = 4;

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

integer error_count;
integer prev_errors;

fp_ctrl #(
    .TIMEOUT_MAX(TIMEOUT_MAX),
    .FEEDBACK_MAX(FEEDBACK_MAX)
) dut(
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

initial clk = 0;
always #10 clk = ~clk;

task tick;
    begin
        @(posedge clk);
        #1;
    end
endtask

task verify;
    input condition;
    input [8*100-1:0] message;

    begin
        if(condition !== 1'b1) begin
            error_count = error_count + 1;

            $display("[FAIL] %0s", message);

            $display(
                "Time=%0t State=%0d LED=%0d Display=%02h Counter=%0d",
                $time, dut.state, led_mode,
                disp_value, dut.time_cnt
            );

            $display(
                "CmdStart=%b PageStart=%b CmdType=%b CmdPage=%04h",
                cmd_start, page_start,
                cmd_type, cmd_page_id
            );
        end
    end
endtask

task clear_inputs;
    begin
        key1_pulse = 0;
        key2_pulse = 0;
        key3_pulse = 0;
        key4_pulse = 0;
        key_cancel_pulse = 0;

        page_id = 0;
        page_confirm = 0;
        page_overflow = 0;

        cmd_done = 0;

        rx_page_id = 0;
        confirm_code = 0;
        packet_valid = 0;
        packet_error = 0;

        reset_anim_done = 0;
    end
endtask

task reset_dut;
    begin
        clear_inputs;
        rst_n = 0;

        repeat(2) tick;

        verify(dut.state == ST_RESET,
               "Reset state");

        verify(led_mode == LED_RESET,
               "Reset LED");

        verify(disp_value == 8'h00,
               "Reset display");

        verify(dut.time_cnt == 0,
               "Reset counter");

        verify(cmd_start == 0 && page_start == 0,
               "Reset start signals");

        verify(cmd_type == 0 && cmd_page_id == 0,
               "Reset command data");

        rst_n = 1;
        tick;
    end
endtask

task boot_complete;
    begin
        reset_anim_done = 1;
        tick;
        reset_anim_done = 0;

        verify(dut.state == ST_IDLE,
               "Boot to idle");

        verify(led_mode == LED_IDLE,
               "Idle LED");

        verify(disp_value == 8'h00,
               "Idle display");

        verify(cmd_start == 0 && page_start == 0,
               "Idle start signals");
    end
endtask

task start_direct_cmd;
    input [3:0] keys;
    input [1:0] expected_type;

    begin
        {key4_pulse, key3_pulse,
         key2_pulse, key1_pulse} = keys;

        tick;

        key1_pulse = 0;
        key2_pulse = 0;
        key3_pulse = 0;
        key4_pulse = 0;

        verify(dut.state == ST_SEND,
               "Enter send state");

        verify(cmd_start == 1,
               "Command start pulse");

        verify(cmd_type == expected_type,
               "Command type");

        verify(page_start == 0,
               "Unexpected page start");

        verify(led_mode == LED_WAIT,
               "Send LED");

        tick;

        verify(cmd_start == 0,
               "Command start pulse cleared");

        verify(dut.state == ST_SEND,
               "Wait for cmd_done");
    end
endtask

task start_page_input;
    begin
        key4_pulse = 1;
        tick;
        key4_pulse = 0;

        verify(dut.state == ST_INPUT,
               "Enter page input");

        verify(page_start == 1,
               "Page start pulse");

        verify(cmd_start == 0,
               "No command before page confirmation");

        verify(led_mode == LED_WAIT,
               "Page input LED");

        tick;

        verify(page_start == 0,
               "Page start pulse cleared");
    end
endtask

task enter_wait_ack;
    begin
        cmd_done = 1;
        tick;
        cmd_done = 0;

        verify(dut.state == ST_WAIT_ACK,
               "Enter wait ACK");

        verify(dut.time_cnt == 0,
               "ACK counter cleared");

        verify(cmd_start == 0,
               "No repeated command start");

        verify(led_mode == LED_WAIT,
               "Wait ACK LED");
    end
endtask

task send_ack;
    input [7:0] code;
    input [15:0] pid;

    begin
        confirm_code = code;
        rx_page_id = pid;
        packet_valid = 1;

        tick;

        packet_valid = 0;

        verify(dut.time_cnt == 0,
               "Feedback counter cleared");
    end
endtask

task check_success;
    input [7:0] expected_disp;

    begin
        verify(dut.state == ST_SUCCESS,
               "Success state");

        verify(led_mode == LED_SUCCESS,
               "Success LED");

        verify(disp_value == expected_disp,
               "Success display");
    end
endtask

task check_fail;
    input [7:0] expected_disp;

    begin
        verify(dut.state == ST_FAIL,
               "Failure state");

        verify(led_mode == LED_FAIL,
               "Failure LED");

        verify(disp_value == expected_disp,
               "Failure display");
    end
endtask

task check_error;
    input [7:0] expected_disp;

    begin
        verify(dut.state == ST_ERROR,
               "Error state");

        verify(led_mode == LED_ERROR,
               "Error LED");

        verify(disp_value == expected_disp,
               "Error display");
    end
endtask

task finish_feedback;
    input [2:0] expected_state;
    input [2:0] expected_led;
    input [7:0] expected_disp;

    begin
        repeat(FEEDBACK_MAX) begin
            tick;

            verify(dut.state == expected_state,
                   "Feedback ended too early");

            verify(led_mode == expected_led,
                   "Feedback LED hold");

            verify(disp_value == expected_disp,
                   "Feedback display hold");

            verify(cmd_start == 0 && page_start == 0,
                   "Unexpected start during feedback");
        end

        tick;

        verify(dut.state == ST_IDLE,
               "Feedback return to idle");

        verify(led_mode == LED_IDLE,
               "Feedback LED cleared");

        verify(disp_value == 8'h00,
               "Feedback display cleared");

        verify(dut.time_cnt == 0,
               "Feedback counter reset");
    end
endtask

task begin_test;
    input [8*100-1:0] message;

    begin
        prev_errors = error_count;
        $display("%0s", message);
    end
endtask

task end_test;
    begin
        if(error_count == prev_errors)
            $display("[PASS]");
        else
            $display("[FAIL] %0d errors",
                     error_count - prev_errors);
    end
endtask

initial begin
    error_count = 0;
    rst_n = 0;
    clear_inputs;

    $display("============================");

    begin_test("TEST 1: Reset and boot");

    reset_dut;

    key1_pulse = 1;
    tick;
    key1_pulse = 0;

    verify(dut.state == ST_RESET,
           "Ignore keys during reset animation");

    verify(cmd_start == 0,
           "No command during reset animation");

    boot_complete;
    end_test;

    begin_test("TEST 2: Enroll success");

    start_direct_cmd(4'b0001, 2'b00);
    enter_wait_ack;

    send_ack(8'h00, 16'h007B);

    check_success(8'h7B);
    finish_feedback(ST_SUCCESS, LED_SUCCESS, 8'h7B);

    end_test;

    begin_test("TEST 3: Match success");

    start_direct_cmd(4'b0010, 2'b01);
    enter_wait_ack;

    send_ack(8'h00, 16'h0025);

    check_success(8'h25);
    finish_feedback(ST_SUCCESS, LED_SUCCESS, 8'h25);

    end_test;

    begin_test("TEST 4: Clear success");

    start_direct_cmd(4'b0100, 2'b10);
    enter_wait_ack;

    send_ack(8'h00, 16'h0000);

    check_success(8'h00);
    finish_feedback(ST_SUCCESS, LED_SUCCESS, 8'h00);

    end_test;

    begin_test("TEST 5: Delete success");

    page_id = 0;
    start_page_input;

    page_id = 16'd1;
    tick;

    verify(disp_value == 8'h01,
           "Display page 1");

    page_id = 16'd12;
    tick;

    verify(disp_value == 8'h0C,
           "Display page 12");

    page_id = 16'd123;
    tick;

    verify(disp_value == 8'h7B,
           "Display page 123");

    page_confirm = 1;
    tick;
    page_confirm = 0;

    verify(dut.state == ST_SEND,
           "Delete send state");

    verify(cmd_type == 2'b11,
           "Delete command type");

    verify(cmd_page_id == 16'd123,
           "Delete page ID");

    verify(cmd_start == 1,
           "Delete command start");

    page_id = 16'd200;
    tick;

    verify(cmd_page_id == 16'd123,
           "Delete page ID locked");

    verify(cmd_start == 0,
           "Delete command pulse cleared");

    enter_wait_ack;

    send_ack(8'h00, 16'h0000);

    check_success(8'h00);
    finish_feedback(ST_SUCCESS, LED_SUCCESS, 8'h00);

    end_test;

    begin_test("TEST 6: Cancel page input");

    page_id = 0;
    start_page_input;

    page_id = 16'd88;
    tick;

    verify(disp_value == 8'h58,
           "Display before cancellation");

    key_cancel_pulse = 1;
    tick;
    key_cancel_pulse = 0;

    verify(dut.state == ST_IDLE,
           "Cancel to idle");

    verify(led_mode == LED_IDLE,
           "Cancel LED");

    verify(disp_value == 0,
           "Cancel display");

    verify(cmd_start == 0,
           "No delete after cancellation");

    end_test;

    begin_test("TEST 7: Page overflow");

    page_id = 0;
    start_page_input;

    page_id = 16'd255;
    tick;

    verify(disp_value == 8'hFF,
           "Maximum page ID");

    page_overflow = 1;
    tick;

    verify(dut.state == ST_INPUT,
           "Overflow remains in input state");

    verify(led_mode == LED_OVERFLOW,
           "Overflow LED");

    verify(disp_value == 8'hFF,
           "Overflow preserves display");

    verify(cmd_start == 0,
           "No command on overflow");

    key_cancel_pulse = 1;
    tick;

    key_cancel_pulse = 0;
    page_overflow = 0;

    verify(dut.state == ST_IDLE,
           "Cancel overflow");

    verify(led_mode == LED_IDLE,
           "Overflow LED cleared");

    verify(disp_value == 0,
           "Overflow display cleared");

    end_test;

    begin_test("TEST 8: Cancel priority");

    page_id = 0;
    start_page_input;

    page_id = 16'd50;
    tick;

    page_confirm = 1;
    key_cancel_pulse = 1;

    tick;

    page_confirm = 0;
    key_cancel_pulse = 0;

    verify(dut.state == ST_IDLE,
           "Cancel has priority");

    verify(cmd_start == 0,
           "Cancel prevents command");

    end_test;

    begin_test("TEST 9: Key priority");

    start_direct_cmd(4'b1111, 2'b00);
    enter_wait_ack;

    send_ack(8'h00, 16'h0011);

    check_success(8'h11);
    finish_feedback(ST_SUCCESS, LED_SUCCESS, 8'h11);

    start_direct_cmd(4'b1110, 2'b01);
    enter_wait_ack;

    send_ack(8'h00, 16'h0022);

    check_success(8'h22);
    finish_feedback(ST_SUCCESS, LED_SUCCESS, 8'h22);

    start_direct_cmd(4'b1100, 2'b10);
    enter_wait_ack;

    send_ack(8'h00, 16'h0000);

    check_success(8'h00);
    finish_feedback(ST_SUCCESS, LED_SUCCESS, 8'h00);

    end_test;

    begin_test("TEST 10: Operation failure");

    start_direct_cmd(4'b0010, 2'b01);
    enter_wait_ack;

    send_ack(8'h09, 16'h0000);

    check_fail(8'h09);
    finish_feedback(ST_FAIL, LED_FAIL, 8'h09);

    end_test;

    begin_test("TEST 11: Ignore keys while busy");

    start_direct_cmd(4'b0001, 2'b00);

    key2_pulse = 1;
    tick;
    key2_pulse = 0;

    verify(dut.state == ST_SEND,
           "Ignore key during sending");

    verify(cmd_type == 2'b00,
           "Command type remains locked");

    verify(cmd_start == 0,
           "No repeated send");

    enter_wait_ack;

    key3_pulse = 1;
    tick;
    key3_pulse = 0;

    verify(dut.state == ST_WAIT_ACK,
           "Ignore key during ACK wait");

    verify(cmd_start == 0,
           "No new command during ACK wait");

    send_ack(8'h00, 16'h0066);
    check_success(8'h66);

    key4_pulse = 1;

    finish_feedback(ST_SUCCESS, LED_SUCCESS, 8'h66);

    key4_pulse = 0;

    verify(page_start == 0,
           "Ignore key during feedback");

    end_test;

    begin_test("TEST 12: Packet parsing error");

    start_direct_cmd(4'b0001, 2'b00);
    enter_wait_ack;

    packet_error = 1;
    tick;
    packet_error = 0;

    check_error(8'hE1);

    end_test;

    begin_test("TEST 13: Error state lock");

    key1_pulse = 1;
    key2_pulse = 1;
    key3_pulse = 1;
    key4_pulse = 1;
    key_cancel_pulse = 1;
    packet_valid = 1;

    repeat(15) begin
        tick;

        check_error(8'hE1);

        verify(cmd_start == 0 && page_start == 0,
               "No new operation in error state");
    end

    clear_inputs;

    end_test;

    begin_test("TEST 14: Reset recovery");

    reset_dut;
    boot_complete;

    end_test;

    begin_test("TEST 15: ACK timeout");

    start_direct_cmd(4'b0010, 2'b01);
    enter_wait_ack;

    repeat(TIMEOUT_MAX) begin
        tick;

        verify(dut.state == ST_WAIT_ACK,
               "Timeout triggered too early");
    end

    verify(dut.time_cnt == TIMEOUT_MAX,
           "Timeout counter boundary");

    tick;

    check_error(8'hE2);

    verify(dut.time_cnt == 0,
           "Timeout counter cleared");

    end_test;

    begin_test("TEST 16: ACK at timeout boundary");

    reset_dut;
    boot_complete;

    start_direct_cmd(4'b0001, 2'b00);
    enter_wait_ack;

    repeat(TIMEOUT_MAX) tick;

    verify(dut.time_cnt == TIMEOUT_MAX,
           "Reached timeout boundary");

    send_ack(8'h00, 16'h0099);

    check_success(8'h99);
    finish_feedback(ST_SUCCESS, LED_SUCCESS, 8'h99);

    end_test;

    begin_test("TEST 17: Packet error priority");

    start_direct_cmd(4'b0001, 2'b00);
    enter_wait_ack;

    packet_error = 1;
    packet_valid = 1;

    tick;

    packet_error = 0;
    packet_valid = 0;

    check_error(8'hE1);

    end_test;

    begin_test("TEST 18: Reset during operation");

    reset_dut;
    boot_complete;

    start_direct_cmd(4'b0001, 2'b00);

    reset_dut;
    boot_complete;

    start_direct_cmd(4'b0010, 2'b01);
    enter_wait_ack;

    repeat(3) tick;

    reset_dut;
    boot_complete;

    start_direct_cmd(4'b0100, 2'b10);
    enter_wait_ack;

    send_ack(8'h00, 16'h0000);

    check_success(8'h00);
    finish_feedback(ST_SUCCESS, LED_SUCCESS, 8'h00);

    end_test;

    $display("============================");

    if(error_count == 0)
        $display("ALL TESTS PASSED");
    else
        $display("TEST FAILED: %0d errors", error_count);

    $display("============================");

    $finish;
end

endmodule
