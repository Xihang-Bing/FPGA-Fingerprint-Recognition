`timescale 1ns/1ps

module tb_top;

reg clk;
reg rst_n;
reg as_rx;

wire as_tx;
reg [3:0] key_row;
wire [3:0] key_col;

wire [6:0] seg;
wire [1:0] an;
wire [6:0] led_blue;
wire led_red;

reg [15:0] pressed;

reg [7:0] tx_buffer [0:255];
reg [7:0] uart_data;

integer tx_count;
integer test_count;
integer start_index;
integer bit_index;
integer r;
integer c;

localparam BIT_NS = 17360;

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

top dut(
    .clk(clk),
    .rst_n(rst_n),

    .as_rx(as_rx),
    .as_tx(as_tx),

    .key_row(key_row),
    .key_col(key_col),

    .seg(seg),
    .an(an),

    .led_blue(led_blue),
    .led_red(led_red)
);

defparam dut.u_key_scan.SCAN_MAX = 31;
defparam dut.u_key_scan.SAMPLE_POINT = 15;

defparam dut.u_seg_display.SCAN_MAX = 31;

defparam dut.u_key_filter1.DEBOUNCE_MAX = 15;
defparam dut.u_key_filter2.DEBOUNCE_MAX = 15;
defparam dut.u_key_filter3.DEBOUNCE_MAX = 15;
defparam dut.u_key_filter4.DEBOUNCE_MAX = 15;

defparam dut.u_key_filter00.DEBOUNCE_MAX = 15;
defparam dut.u_key_filter01.DEBOUNCE_MAX = 15;
defparam dut.u_key_filter02.DEBOUNCE_MAX = 15;
defparam dut.u_key_filter03.DEBOUNCE_MAX = 15;
defparam dut.u_key_filter04.DEBOUNCE_MAX = 15;
defparam dut.u_key_filter05.DEBOUNCE_MAX = 15;
defparam dut.u_key_filter06.DEBOUNCE_MAX = 15;
defparam dut.u_key_filter07.DEBOUNCE_MAX = 15;
defparam dut.u_key_filter08.DEBOUNCE_MAX = 15;
defparam dut.u_key_filter09.DEBOUNCE_MAX = 15;

defparam dut.u_key_filter_confirm.DEBOUNCE_MAX = 15;
defparam dut.u_key_filter_cancel.DEBOUNCE_MAX = 15;

defparam dut.u_led_ctrl.FLOW_MAX = 31;
defparam dut.u_led_ctrl.BLINK_MAX = 127;

defparam dut.u_fp_ctrl.TIMEOUT_MAX = 299999;
defparam dut.u_fp_ctrl.FEEDBACK_MAX = 4999;

initial clk = 0;
always #10 clk = ~clk;

always @(*) begin
    key_row = 4'b1111;

    for(c = 0; c < 4; c = c + 1) begin
        for(r = 0; r < 4; r = r + 1) begin
            if(!key_col[c] && pressed[c * 4 + r])
                key_row[r] = 1'b0;
        end
    end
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
            $display("");
            $display("[FAIL] %0s", message);
            $display("Time=%0t", $time);

            $display(
                "State=%0d Mode=%0d Display=%02h",
                dut.u_fp_ctrl.state,
                dut.led_mode,
                dut.disp_value
            );

            $display(
                "Blue=%07b Red=%b Seg=%07b An=%02b",
                led_blue, led_red, seg, an
            );

            $display(
                "TXCount=%0d Page=%04h CmdPage=%04h",
                tx_count,
                dut.page_id,
                dut.cmd_page_id
            );

            $display(
                "PacketValid=%b PacketError=%b",
                dut.packet_valid,
                dut.packet_error
            );

            $finish;
        end
    end
endtask

task wait_state;
    input [2:0] expected_state;

    integer n;

    begin
        n = 0;

        while(dut.u_fp_ctrl.state !== expected_state &&
              n < 400000) begin
            tick;
            n = n + 1;
        end

        verify(
            dut.u_fp_ctrl.state === expected_state,
            "State transition timeout"
        );
    end
endtask

task pass_test;
    begin
        test_count = test_count + 1;
        $display("[PASS] Test %0d", test_count);
        $display("");
    end
endtask

initial begin
    tx_count = 0;
    uart_data = 0;

    forever begin
        @(negedge as_tx);

        if(rst_n === 1'b1) begin
            #(BIT_NS / 2);

            verify(as_tx === 1'b0,
                   "UART TX invalid start bit");

            for(bit_index = 0;
                bit_index < 8;
                bit_index = bit_index + 1) begin

                #BIT_NS;
                uart_data[bit_index] = as_tx;
            end

            #BIT_NS;

            verify(as_tx === 1'b1,
                   "UART TX invalid stop bit");

            verify(tx_count < 256,
                   "TX buffer overflow");

            tx_buffer[tx_count] = uart_data;
            $display("[UART RX] Index=%0d Data=%02h Time=%0t",
            tx_count, uart_data, $time);
            tx_count = tx_count + 1;
        end
    end
end

task send_uart_byte;
    input [7:0] data;

    integer n;

    begin
        @(negedge clk);

        as_rx = 1'b0;
        #BIT_NS;

        for(n = 0; n < 8; n = n + 1) begin
            as_rx = data[n];
            #BIT_NS;
        end

        as_rx = 1'b1;

        #(BIT_NS * 2);
    end
endtask

task press_key;
    input integer col;
    input integer row;

    begin
        pressed = 16'h0001 << (col * 4 + row);

        repeat(300) tick;

        pressed = 0;

        repeat(300) tick;
    end
endtask

task press_digit;
    input [3:0] digit;

    begin
        case(digit)
            0: press_key(3, 1);
            1: press_key(0, 1);
            2: press_key(1, 1);
            3: press_key(2, 1);
            4: press_key(0, 2);
            5: press_key(1, 2);
            6: press_key(2, 2);
            7: press_key(0, 3);
            8: press_key(1, 3);
            9: press_key(2, 3);

            default:
                verify(1'b0, "Invalid digit");
        endcase
    end
endtask

task press_confirm;
    begin
        press_key(3, 2);
    end
endtask

task press_cancel;
    begin
        press_key(3, 3);
    end
endtask

function [6:0] seg_code;
    input [3:0] digit;

    begin
        case(digit)
            4'h0: seg_code = 7'b1000000;
            4'h1: seg_code = 7'b1111001;
            4'h2: seg_code = 7'b0100100;
            4'h3: seg_code = 7'b0110000;
            4'h4: seg_code = 7'b0011001;
            4'h5: seg_code = 7'b0010010;
            4'h6: seg_code = 7'b0000010;
            4'h7: seg_code = 7'b1111000;
            4'h8: seg_code = 7'b0000000;
            4'h9: seg_code = 7'b0010000;
            4'hA: seg_code = 7'b0001000;
            4'hB: seg_code = 7'b0000011;
            4'hC: seg_code = 7'b1000110;
            4'hD: seg_code = 7'b0100001;
            4'hE: seg_code = 7'b0000110;
            4'hF: seg_code = 7'b0001110;

            default:
                seg_code = 7'b1111111;
        endcase
    end
endfunction

task check_display;
    input [7:0] value;

    reg high_seen;
    reg low_seen;

    integer n;

    begin
        high_seen = 0;
        low_seen = 0;

        verify(dut.disp_value === value,
               "Display data mismatch");

        for(n = 0; n < 100; n = n + 1) begin
            tick;

            if(an === 2'b10 &&
               seg === seg_code(value[7:4]))
                high_seen = 1;

            if(an === 2'b01 &&
               seg === seg_code(value[3:0]))
                low_seen = 1;
        end

        verify(high_seen && low_seen,
               "Seven-segment output mismatch");
    end
endtask

task check_red_blink;

    reg high_seen;
    reg low_seen;

    integer n;

    begin
        high_seen = 0;
        low_seen = 0;

        for(n = 0; n < 300; n = n + 1) begin
            tick;

            if(led_red === 1'b1)
                high_seen = 1;

            if(led_red === 1'b0)
                low_seen = 1;
        end

        verify(high_seen && low_seen,
               "Red LED did not blink");

        verify(led_blue === 7'b1111111,
               "Blue LEDs should be off");
    end
endtask

task check_idle;
    begin
        verify(dut.u_fp_ctrl.state == ST_IDLE,
               "Idle state");

        tick;

        verify(dut.led_mode == LED_IDLE,
               "Idle LED mode");

        verify(led_blue === 7'b1111111,
               "Idle blue LEDs");

        verify(led_red === 1'b0,
               "Idle red LED");

        verify(as_tx === 1'b1,
               "UART idle level");

        check_display(8'h00);
    end
endtask

task reset_system;

    integer n;
    reg flow_seen;

    begin
        rst_n = 0;
        as_rx = 1;
        pressed = 0;

        repeat(5) tick;

        verify(dut.u_fp_ctrl.state == ST_RESET,
               "Reset state");

        rst_n = 1;

        flow_seen = 0;
        n = 0;

        while(dut.u_fp_ctrl.state == ST_RESET &&
              n < 1000) begin

            tick;

            if(led_blue !== 7'b1111111 &&
               led_blue !== 7'b0000000)
                flow_seen = 1;

            n = n + 1;
        end

        verify(flow_seen,
               "Reset running light not detected");

        check_idle;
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

                    default:
                        expected_tx_byte = 8'hXX;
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

                    default:
                        expected_tx_byte = 8'hXX;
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

task check_command;
    input [1:0] typ;
    input [15:0] pid;
    input integer first_index;

    integer length;
    integer n;

    reg [7:0] expected_byte;

    begin
        wait_state(ST_WAIT_ACK);

        if(typ == 2'b11)
            length = 16;
        else
            length = 12;

        verify(tx_count - first_index == length,
               "Incorrect UART command length");

        $write("TX: ");

        for(n = 0; n < length; n = n + 1) begin
            expected_byte =
                expected_tx_byte(typ, pid, n);

            $write("%02h ", tx_buffer[first_index + n]);

            if(tx_buffer[first_index + n]
               !== expected_byte) begin

                $display("");
                $display("Byte index=%0d", n);

                $display(
                    "Expected=%02h Actual=%02h",
                    expected_byte,
                    tx_buffer[first_index + n]
                );

                verify(1'b0,
                       "UART command byte mismatch");
            end
        end

        $display("");

        verify(dut.led_mode == LED_WAIT,
               "Wait ACK LED mode");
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

        send_uart_byte(8'hEF);
        send_uart_byte(8'h01);

        send_uart_byte(8'hFF);
        send_uart_byte(8'hFF);
        send_uart_byte(8'hFF);
        send_uart_byte(8'hFF);

        send_uart_byte(8'h07);

        send_uart_byte(len[15:8]);
        send_uart_byte(len[7:0]);

        send_uart_byte(code);

        if(len == 16'd5 || len == 16'd7) begin
            send_uart_byte(pid[15:8]);
            send_uart_byte(pid[7:0]);
        end

        if(len == 16'd7) begin
            send_uart_byte(score[15:8]);
            send_uart_byte(score[7:0]);
        end

        send_uart_byte(checksum[15:8]);
        send_uart_byte(checksum[7:0]);
    end
endtask

task check_success;
    input [7:0] value;

    begin
        wait_state(ST_SUCCESS);

        tick;

        verify(dut.led_mode == LED_SUCCESS,
               "Success LED mode");

        verify(led_blue === 7'b0000000,
               "Success blue LEDs");

        verify(led_red === 1'b0,
               "Success red LED");

        check_display(value);

        wait_state(ST_IDLE);

        check_idle;
    end
endtask

task check_failure;
    input [7:0] value;

    begin
        wait_state(ST_FAIL);

        verify(dut.led_mode == LED_FAIL,
               "Failure LED mode");

        check_display(value);

        check_red_blink;

        wait_state(ST_IDLE);

        check_idle;
    end
endtask

task check_error;
    input [7:0] value;

    begin
        wait_state(ST_ERROR);

        tick;

        verify(dut.led_mode == LED_ERROR,
               "Error LED mode");

        verify(led_blue === 7'b1111111,
               "Error blue LEDs");

        verify(led_red === 1'b1,
               "Error red LED");

        check_display(value);
    end
endtask

task begin_delete;
    begin
        press_key(3, 0);

        verify(dut.u_fp_ctrl.state == ST_INPUT,
               "Delete input state");

        verify(dut.wait_page_mode == 1,
               "Page input activated");

        check_display(8'h00);
    end
endtask

initial begin
    rst_n = 0;
    as_rx = 1;
    pressed = 0;
    test_count = 0;

    $display("============================");
    $display("TOP LEVEL INTEGRATION TEST");
    $display("============================");

    $display("TEST 1: Reset and boot");

    reset_system;

    pass_test;

    $display("TEST 2: Enroll success");

    start_index = tx_count;

    press_key(0, 0);

    check_command(2'b00, 16'h0000, start_index);

    send_ack(
        16'd5,
        8'h00,
        16'h007B,
        16'h0000,
        0
    );

    check_success(8'h7B);

    pass_test;

    $display("TEST 3: Match success");

    start_index = tx_count;

    press_key(1, 0);

    check_command(2'b01, 16'h0000, start_index);

    send_ack(
        16'd7,
        8'h00,
        16'h0025,
        16'h0064,
        0
    );

    check_success(8'h25);

    pass_test;

    $display("TEST 4: Clear success");

    start_index = tx_count;

    press_key(2, 0);

    check_command(2'b10, 16'h0000, start_index);

    send_ack(
        16'd3,
        8'h00,
        16'h0000,
        16'h0000,
        0
    );

    check_success(8'h00);

    pass_test;

    $display("TEST 5: Delete page 123");

    start_index = tx_count;

    begin_delete;

    press_digit(1);
    check_display(8'h01);

    press_digit(2);
    check_display(8'h0C);

    press_digit(3);
    check_display(8'h7B);

    verify(dut.page_id == 16'd123,
           "Delete page input mismatch");

    press_confirm;

    check_command(2'b11, 16'd123, start_index);

    send_ack(
        16'd3,
        8'h00,
        16'h0000,
        16'h0000,
        0
    );

    check_success(8'h00);

    pass_test;

    $display("TEST 6: Delete page zero");

    start_index = tx_count;

    begin_delete;

    press_digit(0);

    press_confirm;

    check_command(2'b11, 16'd0, start_index);

    send_ack(
        16'd3,
        8'h00,
        16'h0000,
        16'h0000,
        0
    );

    check_success(8'h00);

    pass_test;

    $display("TEST 7: Empty input and cancellation");

    start_index = tx_count;

    begin_delete;

    press_confirm;

    verify(dut.u_fp_ctrl.state == ST_INPUT,
           "Empty input must not send command");

    press_digit(8);
    press_digit(8);

    check_display(8'h58);

    press_cancel;

    check_idle;

    verify(tx_count == start_index,
           "Unexpected UART transmission");

    pass_test;

    $display("TEST 8: Page overflow");

    start_index = tx_count;

    begin_delete;

    press_digit(2);
    press_digit(5);
    press_digit(5);

    check_display(8'hFF);

    press_digit(6);

    verify(dut.page_overflow == 1,
           "Overflow flag");

    verify(dut.page_id == 16'd255,
           "Overflow page preservation");

    verify(dut.led_mode == LED_OVERFLOW,
           "Overflow LED mode");

    check_display(8'hFF);

    check_red_blink;

    press_confirm;

    verify(dut.u_fp_ctrl.state == ST_INPUT,
           "Overflow confirmation blocked");

    press_cancel;

    check_idle;

    verify(tx_count == start_index,
           "Overflow transmitted command");

    pass_test;

    $display("TEST 9: Delete maximum page");

    start_index = tx_count;

    begin_delete;

    press_digit(2);
    press_digit(5);
    press_digit(5);

    press_confirm;

    check_command(2'b11, 16'd255, start_index);

    send_ack(
        16'd3,
        8'h00,
        16'h0000,
        16'h0000,
        0
    );

    check_success(8'h00);

    pass_test;

    $display("TEST 10: Match failure");

    start_index = tx_count;

    press_key(1, 0);

    check_command(2'b01, 16'h0000, start_index);

    send_ack(
        16'd3,
        8'h09,
        16'h0000,
        16'h0000,
        0
    );

    check_failure(8'h09);

    pass_test;

    $display("TEST 11: Checksum error");

    start_index = tx_count;

    press_key(0, 0);

    check_command(2'b00, 16'h0000, start_index);

    send_ack(
        16'd5,
        8'h00,
        16'h0012,
        16'h0000,
        1
    );

    check_error(8'hE1);

    pass_test;

    $display("TEST 12: Error lock");

    start_index = tx_count;

    press_key(0, 0);
    press_key(1, 0);
    press_key(2, 0);
    press_key(3, 0);

    check_error(8'hE1);

    verify(tx_count == start_index,
           "Unexpected command in error state");

    pass_test;

    $display("TEST 13: ACK timeout");

    reset_system;

    start_index = tx_count;

    press_key(1, 0);

    check_command(2'b01, 16'h0000, start_index);

    check_error(8'hE2);

    pass_test;

    $display("TEST 14: Incomplete ACK");

    reset_system;

    start_index = tx_count;

    press_key(0, 0);

    check_command(2'b00, 16'h0000, start_index);

    send_uart_byte(8'hEF);
    send_uart_byte(8'h01);
    send_uart_byte(8'hFF);

    check_error(8'hE2);

    pass_test;

    $display("TEST 15: Reset recovery");

    reset_system;

    start_index = tx_count;

    press_key(0, 0);

    check_command(2'b00, 16'h0000, start_index);

    send_ack(
        16'd5,
        8'h00,
        16'h0055,
        16'h0000,
        0
    );

    check_success(8'h55);

    pass_test;

    $display("============================");
    $display("ALL %0d TOP LEVEL TESTS PASSED", test_count);
    $display("============================");

    $finish;
end

initial begin
    #200000000;

    $display("[FAIL] Global simulation timeout");

    $finish;
end

always @(posedge clk) begin
    if(rst_n && dut.as_tx_start)
        $display("[UART START] Data=%02h Time=%0t",
                 dut.as_tx_data, $time);

    if(rst_n && dut.as_tx_done_p)
        $display("[UART DONE] Time=%0t", $time);
end

endmodule