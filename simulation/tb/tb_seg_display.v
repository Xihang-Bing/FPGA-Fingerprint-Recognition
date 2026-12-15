`timescale 1ns/1ps

module tb_seg_display;

reg clk;
reg rst_n;
reg [7:0] disp_value;

wire [6:0] seg;
wire [1:0] an;

integer error_count;
integer i;
integer j;

reg [6:0] expected_seg;
reg [1:0] expected_an;
reg [6:0] last_seg;
reg [1:0] last_an;

// DUT
seg_display #(
    .SCAN_MAX(16'd9)
) dut (
    .clk(clk),
    .rst_n(rst_n),
    .disp_value(disp_value),
    .seg(seg),
    .an(an)
);

// 50MHz时钟
initial clk = 0;
always #10 clk = ~clk;

// 标准段码表
function [6:0] hex_to_seg;
    input [3:0] digit;
    begin
        case(digit)
            4'h0: hex_to_seg = 7'b1000000;
            4'h1: hex_to_seg = 7'b1111001;
            4'h2: hex_to_seg = 7'b0100100;
            4'h3: hex_to_seg = 7'b0110000;
            4'h4: hex_to_seg = 7'b0011001;
            4'h5: hex_to_seg = 7'b0010010;
            4'h6: hex_to_seg = 7'b0000010;
            4'h7: hex_to_seg = 7'b1111000;
            4'h8: hex_to_seg = 7'b0000000;
            4'h9: hex_to_seg = 7'b0010000;
            4'hA: hex_to_seg = 7'b0001000;
            4'hB: hex_to_seg = 7'b0000011;
            4'hC: hex_to_seg = 7'b1000110;
            4'hD: hex_to_seg = 7'b0100001;
            4'hE: hex_to_seg = 7'b0000110;
            4'hF: hex_to_seg = 7'b0001110;
            default: hex_to_seg = 7'b1111111;
        endcase
    end
endfunction

// 自动检查段选和位选
task check_display;
    input [6:0] exp_seg;
    input [1:0] exp_an;
    begin
        if(seg !== exp_seg || an !== exp_an) begin
            error_count = error_count + 1;

            $display(
                "[FAIL] Time=%0t Value=%h Expected seg=%b an=%b Actual seg=%b an=%b",
                $time, disp_value,
                exp_seg, exp_an, seg, an
            );
        end
        else begin
            $display(
                "[PASS] Time=%0t Value=%h seg=%b an=%b",
                $time, disp_value, seg, an
            );
        end
    end
endtask

initial begin
    rst_n = 0;
    disp_value = 8'hA5;
    error_count = 0;

    repeat(3) @(negedge clk);

    // TEST 1：复位
    $display("TEST 1: Reset");

    check_display(7'b1111111, 2'b11);

    rst_n = 1;

    // TEST 2：高低位选择及扫描周期
    $display("TEST 2: Scan timing");

    for(i = 0; i < 4; i = i + 1) begin

        last_seg = seg;
        last_an = an;

        // 前9个时钟周期输出应保持不变
        for(j = 0; j < 9; j = j + 1) begin
            @(negedge clk);

            if(seg !== last_seg || an !== last_an) begin
                error_count = error_count + 1;
                $display("[FAIL] Unexpected display update");
            end
        end

        // 第10个时钟周期切换
        @(negedge clk);

        if(i % 2 == 0) begin
            expected_seg = hex_to_seg(4'hA);
            expected_an = 2'b10;
        end
        else begin
            expected_seg = hex_to_seg(4'h5);
            expected_an = 2'b01;
        end

        check_display(expected_seg, expected_an);
    end

    // TEST 3：全部16种段码
    $display("TEST 3: All hexadecimal digits");

    for(i = 0; i < 16; i = i + 1) begin

        // 高低位使用不同数值
        disp_value[7:4] = i[3:0];
        disp_value[3:0] = 4'hF - i[3:0];

        // 检查高位
        repeat(10) @(negedge clk);

        check_display(
            hex_to_seg(disp_value[7:4]),
            2'b10
        );

        // 检查低位
        repeat(10) @(negedge clk);

        check_display(
            hex_to_seg(disp_value[3:0]),
            2'b01
        );
    end

    // TEST 4：动态修改显示数据
    $display("TEST 4: Dynamic update");

    disp_value = 8'h12;

    repeat(10) @(negedge clk);
    check_display(hex_to_seg(4'h1), 2'b10);

    // 在扫描周期中途改变输入
    repeat(3) @(negedge clk);

    disp_value = 8'hBC;

    // 当前显示不能立即改变
    repeat(6) @(negedge clk);
    check_display(hex_to_seg(4'h1), 2'b10);

    // 到达低位扫描时刻
    @(negedge clk);
    check_display(hex_to_seg(4'hC), 2'b01);

    // 下一次高位扫描
    repeat(10) @(negedge clk);
    check_display(hex_to_seg(4'hB), 2'b10);

    $display("TEST 5: Reset during operation");

    rst_n = 0;

    repeat(2) @(negedge clk);

    check_display(7'b1111111, 2'b11);

    rst_n = 1;

    repeat(10) @(negedge clk);

    check_display(hex_to_seg(4'hB), 2'b10);

    $display("============================");

    if(error_count == 0)
        $display("ALL TESTS PASSED");
    else
        $display("TEST FAILED: %0d errors", error_count);

    $display("============================");

    $finish;
end

endmodule