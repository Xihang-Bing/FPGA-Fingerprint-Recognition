`timescale 1ns/1ps

module tb_key_scan;

reg clk;
reg rst_n;
reg [3:0] key_row;
wire [3:0] key_col;

wire key1_raw, key2_raw, key3_raw, key4_raw;
wire key00_raw, key01_raw, key02_raw, key03_raw;
wire key04_raw, key05_raw, key06_raw, key07_raw;
wire key08_raw, key09_raw;
wire key_confirm_raw, key_cancel_raw;

reg [15:0] pressed;
wire [15:0] raw_keys;

integer error_count;
integer i;

// DUT
key_scan #(
    .SCAN_MAX(16'd9),
    .SAMPLE_POINT(16'd4)
) dut (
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

// 50MHz时钟
initial clk = 0;
always #10 clk = ~clk;

// 模拟真实矩阵键盘
always @(*) begin
    case(key_col)
        4'b1110: key_row = ~pressed[3:0];
        4'b1101: key_row = ~pressed[7:4];
        4'b1011: key_row = ~pressed[11:8];
        4'b0111: key_row = ~pressed[15:12];
        default: key_row = 4'b1111;
    endcase
end

// 按照矩阵键盘位置统一排列输出
assign raw_keys = {
    key_cancel_raw,
    key_confirm_raw,
    key00_raw,
    key4_raw,

    key09_raw,
    key06_raw,
    key03_raw,
    key3_raw,

    key08_raw,
    key05_raw,
    key02_raw,
    key2_raw,

    key07_raw,
    key04_raw,
    key01_raw,
    key1_raw
};

// 自动检查按键状态
task check_raw;
    input [15:0] expected;
    begin
        if(raw_keys !== expected) begin
            error_count = error_count + 1;
            $display(
                "[FAIL] Time=%0t Expected=%h Actual=%h",
                $time, expected, raw_keys
            );
        end
        else begin
            $display(
                "[PASS] Time=%0t Raw=%h",
                $time, raw_keys
            );
        end
    end
endtask

initial begin
    rst_n = 0;
    pressed = 16'h0000;
    error_count = 0;

    repeat(3) @(negedge clk);

    // 测试1：复位
    $display("TEST 1: Reset");

    check_raw(16'hFFFF);

    rst_n = 1;

    // 测试2：列扫描顺序及周期
    $display("TEST 2: Column scan");

    for(i = 0; i < 40; i = i + 1) begin
        if(key_col !== ~(4'b0001 << (i / 10))) begin
            error_count = error_count + 1;

            $display(
                "[FAIL] Column scan, cycle=%0d col=%b",
                i, key_col
            );
        end

        @(negedge clk);
    end

    // 测试3：逐个测试16个按键
    $display("TEST 3: All keys");

    for(i = 0; i < 16; i = i + 1) begin

        // 按下按键
        pressed = 16'h0001 << i;

        repeat(40) @(negedge clk);

        $display("Press key index=%0d", i);
        check_raw(~pressed);

        // 释放按键
        pressed = 16'h0000;

        repeat(40) @(negedge clk);

        $display("Release key index=%0d", i);
        check_raw(16'hFFFF);
    end

    // 测试4：非采样时刻的短脉冲
    $display("TEST 4: Pulse outside sample point");

    // 等待第一列的新扫描周期
    while(key_col == 4'b1110)
        @(negedge clk);

    while(key_col != 4'b1110)
        @(negedge clk);

    // 等待采样点结束
    repeat(6) @(negedge clk);

    // 在非采样时刻产生短脉冲
    pressed[0] = 1'b1;

    repeat(2) @(negedge clk);

    pressed[0] = 1'b0;

    repeat(40) @(negedge clk);

    check_raw(16'hFFFF);

    // 输出最终结果
    $display("============================");

    if(error_count == 0)
        $display("ALL TESTS PASSED");
    else
        $display("TEST FAILED: %0d errors", error_count);

    $display("============================");

    $finish;
end

endmodule