`timescale 1ns/1ps

module tb_led_ctrl;

reg clk;
reg rst_n;
reg [2:0] led_mode;

wire [6:0] led_blue;
wire led_red;
wire reset_anim_done;

localparam LED_IDLE     = 3'd0;
localparam LED_RESET    = 3'd1;
localparam LED_WAIT     = 3'd2;
localparam LED_SUCCESS  = 3'd3;
localparam LED_FAIL     = 3'd4;
localparam LED_OVERFLOW = 3'd5;
localparam LED_ERROR    = 3'd6;

localparam PWM_MAX    = 49999;
localparam UPDATE_MAX = 49999;
localparam FLOW_MAX   = 9;
localparam BLINK_MAX  = 9;

integer error_count;
integer i;
integer j;
integer on_count;
integer expected_duty;

reg [6:0] expected_blue;
reg expected_done;

// DUT
led_ctrl #(
    .PWM_MAX(PWM_MAX),
    .UPDATE_MAX(UPDATE_MAX),
    .FLOW_MAX(FLOW_MAX),
    .BLINK_MAX(BLINK_MAX)
) dut (
    .clk(clk),
    .rst_n(rst_n),
    .led_mode(led_mode),
    .led_blue(led_blue),
    .led_red(led_red),
    .reset_anim_done(reset_anim_done)
);

// 50MHz时钟
initial clk = 0;
always #10 clk = ~clk;

// 等待指定数量的时钟周期
task tick;
    input integer cycles;
    begin
        repeat(cycles) @(negedge clk);
        #1;
    end
endtask

// 切换模式
task set_mode;
    input [2:0] mode;
    begin
        led_mode = mode;
        #1;
    end
endtask

// 检查LED输出及流水完成信号
task check_led;
    input [6:0] exp_blue;
    input exp_red;
    input exp_done;

    begin
        if(led_blue !== exp_blue ||
           led_red !== exp_red ||
           reset_anim_done !== exp_done) begin

            error_count = error_count + 1;

            $display("[FAIL] Time=%0t Mode=%d",
                     $time, led_mode);

            $display("Expected: Blue=%b Red=%b Done=%b",
                     exp_blue, exp_red, exp_done);

            $display("Actual:   Blue=%b Red=%b Done=%b",
                     led_blue, led_red, reset_anim_done);
        end
        else begin
            $display("[PASS] Time=%0t Blue=%b Red=%b Done=%b",
                     $time, led_blue, led_red, reset_anim_done);
        end
    end
endtask

// 检查内部亮度阈值
task check_duty;
    input integer exp_duty;
    begin
        if(dut.duty !== exp_duty) begin
            error_count = error_count + 1;

            $display("[FAIL] Expected duty=%d Actual=%d",
                     exp_duty, dut.duty);
        end
    end
endtask

initial begin
    rst_n = 0;
    led_mode = LED_IDLE;
    error_count = 0;

    tick(3);

    // TEST 1：复位
    $display("TEST 1: Reset");

    check_led(7'b1111111, 0, 0);

    rst_n = 1;

    // TEST 2：空闲、成功、错误模式
    $display("TEST 2: Static modes");

    set_mode(LED_IDLE);
    check_led(7'b1111111, 0, 0);

    set_mode(LED_SUCCESS);
    check_led(7'b0000000, 0, 0);

    set_mode(LED_ERROR);
    check_led(7'b1111111, 1, 0);

    set_mode(3'd7);
    check_led(7'b1111111, 0, 0);

    // TEST 3：复位流水灯
    $display("TEST 3: Reset animation");

    set_mode(LED_IDLE);
    tick(1);

    set_mode(LED_RESET);
    tick(1);

    for(i = 0; i < 7; i = i + 1) begin

        expected_blue = ~(7'b0000001 << i);

        // 检查当前点亮位置
        check_led(expected_blue, 0, 0);

        // 当前LED应持续点亮
        tick(FLOW_MAX);

        // 最后一个LED结束时产生完成脉冲
        expected_done = (i == 6);

        check_led(expected_blue, 0, expected_done);

        // 切换至下一盏LED
        tick(1);
    end

    // 流水结束，全部熄灭
    check_led(7'b1111111, 0, 0);

    // 保持RESET模式，不允许重新播放
    tick(30);
    check_led(7'b1111111, 0, 0);

    // TEST 4：失败快闪
    $display("TEST 4: Failure blinking");

    set_mode(LED_IDLE);
    tick(1);

    set_mode(LED_FAIL);

    // 进入模式立即点亮
    check_led(7'b1111111, 1, 0);

    tick(BLINK_MAX);
    check_led(7'b1111111, 1, 0);

    tick(1);
    check_led(7'b1111111, 0, 0);

    tick(BLINK_MAX + 1);
    check_led(7'b1111111, 1, 0);

    // TEST 5：溢出快闪
    $display("TEST 5: Overflow blinking");

    set_mode(LED_IDLE);
    tick(1);

    set_mode(LED_OVERFLOW);
    check_led(7'b1111111, 1, 0);

    tick(BLINK_MAX + 1);
    check_led(7'b1111111, 0, 0);

    tick(BLINK_MAX + 1);
    check_led(7'b1111111, 1, 0);

    // TEST 6：完整呼吸周期
    $display("TEST 6: Complete breathing cycle");

    set_mode(LED_IDLE);
    tick(1);

    set_mode(LED_WAIT);

    check_duty(0);

    // 共200个亮度等级变化阶段
    for(i = 0; i < 200; i = i + 1) begin

        if(i <= 100)
            expected_duty = i * 500;
        else
            expected_duty = (200 - i) * 500;

        check_duty(expected_duty);

        on_count = 0;

        // 统计一个完整PWM周期中的点亮次数
        for(j = 0; j <= PWM_MAX; j = j + 1) begin

            if(j < expected_duty)
                expected_blue = 7'b0000000;
            else
                expected_blue = 7'b1111111;

            if(led_blue !== expected_blue ||
               led_red !== 1'b0) begin

                error_count = error_count + 1;

                if(error_count <= 20)
                    $display(
                        "[FAIL] PWM step=%d cnt=%d Blue=%b",
                        i, j, led_blue
                    );
            end

            if(led_blue == 7'b0000000)
                on_count = on_count + 1;

            tick(1);
        end

        // 实际点亮周期数必须等于duty
        if(on_count != expected_duty) begin
            error_count = error_count + 1;

            $display(
                "[FAIL] Duty=%d Expected ON=%d Actual ON=%d",
                expected_duty, expected_duty, on_count
            );
        end
        else if(i % 25 == 0 || i == 199) begin
            $display(
                "[PASS] Step=%d Duty=%d ON cycles=%d",
                i, expected_duty, on_count
            );
        end
    end

    // 完整呼吸结束
    check_duty(0);
    check_led(7'b1111111, 0, 0);

    if(dut.duty_cnt !== 8'd0) begin
        error_count = error_count + 1;
        $display("[FAIL] Breathing counter did not restart");
    end

    // TEST 7：退出呼吸模式并重新进入
    $display("TEST 7: Breathing restart");

    tick(UPDATE_MAX + 1);
    check_duty(500);

    set_mode(LED_SUCCESS);
    tick(1);

    check_led(7'b0000000, 0, 0);
    check_duty(0);

    set_mode(LED_WAIT);
    check_duty(0);
    check_led(7'b1111111, 0, 0);

    // TEST 8：重新进入流水模式
    $display("TEST 8: Animation restart");

    set_mode(LED_IDLE);
    tick(1);

    set_mode(LED_RESET);
    tick(1);

    check_led(7'b1111110, 0, 0);

    // TEST 9：运行期间复位
    $display("TEST 9: Reset during operation");

    set_mode(LED_SUCCESS);
    check_led(7'b0000000, 0, 0);

    rst_n = 0;
    #1;

    check_led(7'b1111111, 0, 0);

    tick(3);

    check_duty(0);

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