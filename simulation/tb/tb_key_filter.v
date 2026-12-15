`timescale 1ns/1ps

module tb_key_filter;

reg clk;
reg rst_n;
reg key_in;

wire key_flag;

integer error_count;
integer pulse_count;
integer i;

reg last_flag;

// DUT
key_filter #(
    .DEBOUNCE_MAX(20'd9)
) dut (
    .clk(clk),
    .rst_n(rst_n),
    .key_in(key_in),
    .key_flag(key_flag)
);

// 50MHz时钟
initial clk = 0;
always #10 clk = ~clk;

// 统计有效脉冲，并检查脉冲宽度
always @(posedge clk) begin
    #1;

    if(!rst_n) begin
        last_flag = 0;

        if(key_flag !== 1'b0) begin
            error_count = error_count + 1;
            $display("[FAIL] Reset output error");
        end
    end
    else begin
        if(key_flag === 1'b1)
            pulse_count = pulse_count + 1;

        if(key_flag && last_flag) begin
            error_count = error_count + 1;
            $display("[FAIL] Pulse exceeds one clock cycle");
        end

        last_flag = key_flag;
    end
end

// 自动检查脉冲数量及当前输出
task check_result;
    input integer expected_count;
    input expected_flag;
    begin
        if(pulse_count !== expected_count ||
           key_flag !== expected_flag) begin

            error_count = error_count + 1;

            $display(
                "[FAIL] Time=%0t Expected count=%0d flag=%b Actual count=%0d flag=%b",
                $time,
                expected_count, expected_flag,
                pulse_count, key_flag
            );
        end
        else begin
            $display(
                "[PASS] Time=%0t Pulse count=%0d Flag=%b",
                $time, pulse_count, key_flag
            );
        end
    end
endtask

initial begin
    rst_n = 0;
    key_in = 1;
    error_count = 0;
    pulse_count = 0;
    last_flag = 0;

    repeat(3) @(negedge clk);

    // TEST 1：复位
    $display("TEST 1: Reset");

    check_result(0, 0);

    rst_n = 1;

    // TEST 2：不足消抖时间的按下
    $display("TEST 2: Short press");

    key_in = 0;
    repeat(9) @(negedge clk);

    key_in = 1;
    repeat(15) @(negedge clk);

    check_result(0, 0);

    // TEST 3：多次不连续抖动
    $display("TEST 3: Repeated bouncing");

    for(i = 0; i < 6; i = i + 1) begin
        key_in = 0;
        repeat(4) @(negedge clk);

        key_in = 1;
        repeat(4) @(negedge clk);
    end

    repeat(15) @(negedge clk);

    check_result(0, 0);

    // TEST 4：消抖临界条件
    $display("TEST 4: Exact debounce threshold");

    key_in = 0;
    repeat(10) @(negedge clk);

    key_in = 1;

    // 两级输入同步延迟
    repeat(2) @(negedge clk);
    check_result(0, 0);

    // 下降沿检测输出脉冲
    @(negedge clk);
    check_result(1, 1);

    // 下一周期脉冲消失
    @(negedge clk);
    check_result(1, 0);

    // 等待释放消抖完成
    repeat(15) @(negedge clk);

    // TEST 5：长按
    $display("TEST 5: Long press");

    key_in = 0;

    repeat(12) @(negedge clk);
    check_result(1, 0);

    @(negedge clk);
    check_result(2, 1);

    repeat(25) @(negedge clk);
    check_result(2, 0);

    // TEST 6：释放时发生抖动
    $display("TEST 6: Release bouncing");

    key_in = 1;
    repeat(9) @(negedge clk);

    key_in = 0;
    repeat(20) @(negedge clk);

    // 不应产生第二次按下脉冲
    check_result(2, 0);

    // TEST 7：完整释放后再次按下
    $display("TEST 7: Release and press again");

    key_in = 1;
    repeat(15) @(negedge clk);

    key_in = 0;
    repeat(13) @(negedge clk);

    check_result(3, 1);

    @(negedge clk);
    check_result(3, 0);

    key_in = 1;
    repeat(15) @(negedge clk);

    // TEST 8：消抖临界点连续反转
    $display("TEST 8: Consecutive transitions");

    key_in = 0;
    repeat(10) @(negedge clk);

    key_in = 1;
    repeat(10) @(negedge clk);

    key_in = 0;
    repeat(13) @(negedge clk);

    check_result(5, 1);

    @(negedge clk);
    check_result(5, 0);

    key_in = 1;
    repeat(15) @(negedge clk);

    // TEST 9：消抖过程中复位
    $display("TEST 9: Reset during debounce");

    key_in = 0;
    repeat(7) @(negedge clk);

    rst_n = 0;
    key_in = 1;

    repeat(3) @(negedge clk);

    check_result(5, 0);

    rst_n = 1;
    repeat(15) @(negedge clk);

    check_result(5, 0);

    // 复位后再次正常按下
    key_in = 0;
    repeat(13) @(negedge clk);

    check_result(6, 1);

    repeat(5) @(negedge clk);
    check_result(6, 0);

    // 最终测试结果
    $display("============================");

    $display("Total pulses: %0d", pulse_count);

    if(error_count == 0)
        $display("ALL TESTS PASSED");
    else
        $display("TEST FAILED: %0d errors", error_count);

    $display("============================");

    $finish;
end

endmodule