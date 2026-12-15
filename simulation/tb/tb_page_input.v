`timescale 1ns/1ps

module tb_page_input;

reg clk;
reg rst_n;
reg page_start;

reg [9:0] key_pulse;
reg key_confirm_pulse;
reg key_cancel_pulse;

wire page_confirm;
wire [15:0] page_id;
wire wait_page_mode;
wire page_overflow;

integer error_count;
integer i;

// DUT
page_input #(
    .MAX_PAGE_ID(16'd255)
) dut (
    .clk(clk),
    .rst_n(rst_n),
    .page_start(page_start),

    .key00_pulse(key_pulse[0]),
    .key01_pulse(key_pulse[1]),
    .key02_pulse(key_pulse[2]),
    .key03_pulse(key_pulse[3]),
    .key04_pulse(key_pulse[4]),
    .key05_pulse(key_pulse[5]),
    .key06_pulse(key_pulse[6]),
    .key07_pulse(key_pulse[7]),
    .key08_pulse(key_pulse[8]),
    .key09_pulse(key_pulse[9]),

    .key_confirm_pulse(key_confirm_pulse),
    .key_cancel_pulse(key_cancel_pulse),

    .page_confirm(page_confirm),
    .page_id(page_id),
    .wait_page_mode(wait_page_mode),
    .page_overflow(page_overflow)
);

// 50MHz时钟
initial clk = 0;
always #10 clk = ~clk;

// 产生一个时钟周期的输入信号
task drive;
    input start;
    input [9:0] keys;
    input confirm;
    input cancel;

    begin
        page_start = start;
        key_pulse = keys;
        key_confirm_pulse = confirm;
        key_cancel_pulse = cancel;

        @(negedge clk);

        page_start = 0;
        key_pulse = 0;
        key_confirm_pulse = 0;
        key_cancel_pulse = 0;
    end
endtask

// 开始输入编号
task start_input;
    begin
        drive(1, 10'b0, 0, 0);
    end
endtask

// 输入一个数字
task press_digit;
    input [3:0] digit;
    begin
        drive(0, 10'b1 << digit, 0, 0);
    end
endtask

// 按下确认键
task press_confirm;
    begin
        drive(0, 10'b0, 1, 0);
    end
endtask

// 按下取消键
task press_cancel;
    begin
        drive(0, 10'b0, 0, 1);
    end
endtask

// 自动检查输出
task check_result;
    input [15:0] expected_id;
    input expected_mode;
    input expected_overflow;
    input expected_confirm;

    begin
        if(page_id !== expected_id ||
           wait_page_mode !== expected_mode ||
           page_overflow !== expected_overflow ||
           page_confirm !== expected_confirm) begin

            error_count = error_count + 1;

            $display(
                "[FAIL] Time=%0t", $time
            );

            $display(
                "Expected: ID=%0d Mode=%b Overflow=%b Confirm=%b",
                expected_id,
                expected_mode,
                expected_overflow,
                expected_confirm
            );

            $display(
                "Actual:   ID=%0d Mode=%b Overflow=%b Confirm=%b",
                page_id,
                wait_page_mode,
                page_overflow,
                page_confirm
            );
        end
        else begin
            $display(
                "[PASS] Time=%0t ID=%0d Mode=%b Overflow=%b Confirm=%b",
                $time,
                page_id,
                wait_page_mode,
                page_overflow,
                page_confirm
            );
        end
    end
endtask

initial begin
    rst_n = 0;
    page_start = 0;
    key_pulse = 0;
    key_confirm_pulse = 0;
    key_cancel_pulse = 0;
    error_count = 0;

    repeat(3) @(negedge clk);

    // TEST 1：复位
    $display("TEST 1: Reset");

    check_result(0, 0, 0, 0);

    rst_n = 1;

    // TEST 2：未进入输入模式
    $display("TEST 2: Ignore keys outside input mode");

    press_digit(5);
    check_result(0, 0, 0, 0);

    press_confirm;
    check_result(0, 0, 0, 0);

    // TEST 3：空输入不能确认
    $display("TEST 3: Empty input");

    start_input;
    check_result(0, 1, 0, 0);

    press_confirm;
    check_result(0, 1, 0, 0);

    // TEST 4：输入数字0
    $display("TEST 4: Page ID zero");

    press_digit(0);
    check_result(0, 1, 0, 0);

    press_confirm;
    check_result(0, 0, 0, 1);

    @(negedge clk);
    check_result(0, 0, 0, 0);

    // TEST 5：全部数字键译码
    $display("TEST 5: All decimal digits");

    for(i = 0; i < 10; i = i + 1) begin
        start_input;

        press_digit(i[3:0]);
        check_result(i, 1, 0, 0);

        press_confirm;
        check_result(i, 0, 0, 1);

        @(negedge clk);
        check_result(i, 0, 0, 0);
    end

    // TEST 6：多位编号累加
    $display("TEST 6: Decimal accumulation");

    start_input;

    press_digit(1);
    check_result(1, 1, 0, 0);

    press_digit(2);
    check_result(12, 1, 0, 0);

    press_digit(3);
    check_result(123, 1, 0, 0);

    press_confirm;
    check_result(123, 0, 0, 1);

    // 确认后编号保持
    repeat(10) @(negedge clk);
    check_result(123, 0, 0, 0);

    // TEST 7：最大合法编号255
    $display("TEST 7: Maximum valid page ID");

    start_input;

    press_digit(2);
    press_digit(5);
    press_digit(5);

    check_result(255, 1, 0, 0);

    press_confirm;
    check_result(255, 0, 0, 1);

    @(negedge clk);
    check_result(255, 0, 0, 0);

    // TEST 8：编号256溢出
    $display("TEST 8: Overflow");

    start_input;

    press_digit(2);
    press_digit(5);
    press_digit(6);

    check_result(25, 1, 1, 0);

    // 溢出后继续输入
    press_digit(9);
    check_result(25, 1, 1, 0);

    // 溢出后拒绝确认
    press_confirm;
    check_result(25, 1, 1, 0);

    // TEST 9：取消及溢出恢复
    $display("TEST 9: Cancel and recovery");

    press_cancel;
    check_result(0, 0, 0, 0);

    start_input;
    check_result(0, 1, 0, 0);

    press_digit(8);
    check_result(8, 1, 0, 0);

    press_confirm;
    check_result(8, 0, 0, 1);

    // TEST 10：重新输入时清除历史状态
    $display("TEST 10: New input session");

    start_input;
    check_result(0, 1, 0, 0);

    press_confirm;
    check_result(0, 1, 0, 0);

    press_digit(7);
    check_result(7, 1, 0, 0);

    press_cancel;
    check_result(0, 0, 0, 0);

    // TEST 11：多个数字键同时按下
    $display("TEST 11: Digit priority");

    start_input;

    // 数字2和数字8同时触发
    drive(0, 10'b0100000100, 0, 0);
    check_result(2, 1, 0, 0);

    // 数字0和数字3同时触发
    drive(0, 10'b0000001001, 0, 0);
    check_result(23, 1, 0, 0);

    press_cancel;

    // TEST 12：操作优先级
    $display("TEST 12: Operation priority");

    start_input;

    press_digit(1);

    // 数字输入和确认同时触发
    drive(0, 10'b0000000100, 1, 0);
    check_result(12, 1, 0, 0);

    // 取消、确认和数字输入同时触发
    drive(0, 10'b0000001000, 1, 1);
    check_result(0, 0, 0, 0);

    // TEST 13：输入过程中再次收到启动信号
    $display("TEST 13: Repeated start");

    start_input;

    press_digit(6);
    check_result(6, 1, 0, 0);

    start_input;
    check_result(6, 1, 0, 0);

    press_cancel;

    // TEST 14：输入过程中复位
    $display("TEST 14: Reset during input");

    start_input;

    press_digit(9);
    press_digit(9);
    press_digit(9);

    check_result(99, 1, 1, 0);

    rst_n = 0;

    repeat(3) @(negedge clk);

    check_result(0, 0, 0, 0);

    rst_n = 1;

    start_input;
    press_digit(4);
    press_confirm;

    check_result(4, 0, 0, 1);

    @(negedge clk);
    check_result(4, 0, 0, 0);

    // 最终测试结果
    $display("============================");

    if(error_count == 0)
        $display("ALL TESTS PASSED");
    else
        $display("TEST FAILED: %0d errors", error_count);

    $display("============================");

    $finish;
end

endmodule