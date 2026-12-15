
`timescale 1ns/1ps

module tb_ack_parser;

reg clk;
reg rst_n;
reg [7:0] as_rx_data;
reg as_rx_done_p;

wire [15:0] rx_page_id;
wire [7:0] confirm_code;
wire packet_valid;
wire packet_error;

integer error_count;
integer i;
integer j;
integer prev_errors;

ack_parser dut(
    .clk(clk),
    .rst_n(rst_n),
    .as_rx_data(as_rx_data),
    .as_rx_done_p(as_rx_done_p),
    .rx_page_id(rx_page_id),
    .confirm_code(confirm_code),
    .packet_valid(packet_valid),
    .packet_error(packet_error)
);

initial clk = 0;
always #10 clk = ~clk;

task check_flags;
    input exp_valid;
    input exp_error;
    begin
        if(packet_valid !== exp_valid ||
           packet_error !== exp_error) begin

            error_count = error_count + 1;

            $display("[FAIL] Time=%0t Data=%02h", 
                     $time, as_rx_data);

            $display("Expected: Valid=%b Error=%b",
                     exp_valid, exp_error);

            $display("Actual:   Valid=%b Error=%b",
                     packet_valid, packet_error);
        end
    end
endtask

task check_data;
    input [7:0] exp_code;
    input [15:0] exp_page_id;
    begin
        if(confirm_code !== exp_code ||
           rx_page_id !== exp_page_id) begin

            error_count = error_count + 1;

            $display("[FAIL] Expected Code=%02h Page=%04h",
                     exp_code, exp_page_id);

            $display("Actual:          Code=%02h Page=%04h",
                     confirm_code, rx_page_id);
        end
    end
endtask

task send_byte;
    input [7:0] data;
    input exp_valid;
    input exp_error;

    begin
        @(negedge clk);
        as_rx_data = data;
        as_rx_done_p = 1;

        @(negedge clk);
        check_flags(exp_valid, exp_error);

        as_rx_done_p = 0;

        @(negedge clk);
        check_flags(0, 0);
    end
endtask

task reset_dut;
    begin
        @(negedge clk);

        rst_n = 0;
        as_rx_data = 0;
        as_rx_done_p = 0;

        repeat(3) @(negedge clk);

        check_flags(0, 0);
        check_data(8'h00, 16'h0000);

        rst_n = 1;
    end
endtask

task send_header;
    begin
        send_byte(8'hEF, 0, 0);
        send_byte(8'h01, 0, 0);

        send_byte(8'hFF, 0, 0);
        send_byte(8'hFF, 0, 0);
        send_byte(8'hFF, 0, 0);
        send_byte(8'hFF, 0, 0);

        send_byte(8'h07, 0, 0);
    end
endtask

task send_packet;
    input [15:0] len;
    input [7:0] code;
    input [15:0] pid;
    input [15:0] score;
    input bad_checksum;

    reg [15:0] checksum;
    integer local_errors;

    begin
        local_errors = error_count;

        checksum = 16'h0007 +
                   {8'h00, len[15:8]} +
                   {8'h00, len[7:0]} +
                   {8'h00, code};

        if(len == 16'd5 || len == 16'd7) begin
            checksum = checksum +
                       {8'h00, pid[15:8]} +
                       {8'h00, pid[7:0]};
        end

        if(len == 16'd7) begin
            checksum = checksum +
                       {8'h00, score[15:8]} +
                       {8'h00, score[7:0]};
        end

        send_header;

        send_byte(len[15:8], 0, 0);
        send_byte(len[7:0], 0, 0);

        send_byte(code, 0, 0);

        if(len == 16'd5 || len == 16'd7) begin
            send_byte(pid[15:8], 0, 0);
            send_byte(pid[7:0], 0, 0);
        end

        if(len == 16'd7) begin
            send_byte(score[15:8], 0, 0);
            send_byte(score[7:0], 0, 0);
        end

        send_byte(checksum[15:8], 0, 0);

        if(bad_checksum) begin
            send_byte(checksum[7:0] ^ 8'h01, 0, 1);
        end
        else begin
            send_byte(checksum[7:0], 1, 0);

            if(len == 16'd3)
                check_data(code, 16'h0000);
            else
                check_data(code, pid);
        end

        if(error_count == local_errors) begin
            $display(
                "[PASS] Time=%0t Length=%0d Code=%02h Page=%04h Checksum=%04h BadChecksum=%b",
                $time, len + 9, code, rx_page_id,
                checksum, bad_checksum
            );
        end
    end
endtask

task test_bad_length;
    input [15:0] len;
    integer local_errors;

    begin
        local_errors = error_count;

        send_header;

        send_byte(len[15:8], 0, 0);
        send_byte(len[7:0], 0, 1);

        if(error_count == local_errors)
            $display("[PASS] Invalid length=%0d rejected", len);
    end
endtask

initial begin
    rst_n = 0;
    as_rx_data = 0;
    as_rx_done_p = 0;
    error_count = 0;

    $display("============================");
    $display("TEST 1: Reset");

    prev_errors = error_count;

    reset_dut;

    if(error_count == prev_errors)
        $display("[PASS] Reset");

    $display("TEST 2: 12-byte ACK");

    send_packet(16'd3, 8'h00, 16'h0000, 16'h0000, 0);

    $display("TEST 3: 14-byte enroll ACK");

    send_packet(16'd5, 8'h00, 16'h007B, 16'h0000, 0);

    $display("TEST 4: 16-byte match ACK");

    send_packet(16'd7, 8'h00, 16'h0025, 16'h0064, 0);

    $display("TEST 5: Page ID boundaries");

    send_packet(16'd5, 8'h00, 16'h0000, 16'h0000, 0);
    send_packet(16'd5, 8'h00, 16'h00FF, 16'h0000, 0);
    send_packet(16'd7, 8'h00, 16'h0123, 16'h0064, 0);

    $display("TEST 6: Checksum carry");

    send_packet(16'd7, 8'h00, 16'h00FF, 16'hFFFF, 0);

    $display("TEST 7: Nonzero confirm code");

    send_packet(16'd3, 8'h01, 16'h0000, 16'h0000, 0);
    send_packet(16'd3, 8'h09, 16'h0000, 16'h0000, 0);

    $display("TEST 8: Noise before packet header");

    send_byte(8'h55, 0, 0);
    send_byte(8'hAA, 0, 0);
    send_byte(8'h01, 0, 0);
    send_byte(8'hFF, 0, 0);

    send_packet(16'd3, 8'h00, 16'h0000, 16'h0000, 0);

    $display("TEST 9: Invalid and repeated header");

    send_byte(8'hEF, 0, 0);
    send_byte(8'h02, 0, 0);
    send_byte(8'h01, 0, 0);

    send_byte(8'hEF, 0, 0);
    send_byte(8'hEF, 0, 0);

    send_packet(16'd5, 8'h00, 16'h0032, 16'h0000, 0);

    $display("TEST 10: Invalid address");

    for(i = 0; i < 4; i = i + 1) begin
        prev_errors = error_count;

        send_byte(8'hEF, 0, 0);
        send_byte(8'h01, 0, 0);

        for(j = 0; j < i; j = j + 1)
            send_byte(8'hFF, 0, 0);

        send_byte(8'hFE, 0, 1);

        if(error_count == prev_errors)
            $display("[PASS] Invalid address byte %0d rejected", i);
    end

    send_packet(16'd3, 8'h00, 16'h0000, 16'h0000, 0);

    $display("TEST 11: Invalid packet identifier");

    prev_errors = error_count;

    send_byte(8'hEF, 0, 0);
    send_byte(8'h01, 0, 0);
    send_byte(8'hFF, 0, 0);
    send_byte(8'hFF, 0, 0);
    send_byte(8'hFF, 0, 0);
    send_byte(8'hFF, 0, 0);
    send_byte(8'h01, 0, 1);

    if(error_count == prev_errors)
        $display("[PASS] Invalid packet identifier rejected");

    send_packet(16'd3, 8'h00, 16'h0000, 16'h0000, 0);

    $display("TEST 12: Invalid packet length");

    test_bad_length(16'd0);
    test_bad_length(16'd2);
    test_bad_length(16'd4);
    test_bad_length(16'd6);
    test_bad_length(16'd8);
    test_bad_length(16'h0103);
    test_bad_length(16'hFFFF);

    send_packet(16'd3, 8'h00, 16'h0000, 16'h0000, 0);

    $display("TEST 13: Checksum error");

    send_packet(16'd3, 8'h00, 16'h0000, 16'h0000, 1);
    send_packet(16'd5, 8'h00, 16'h007B, 16'h0000, 1);
    send_packet(16'd7, 8'h00, 16'h0042, 16'h00A0, 1);

    $display("TEST 14: Recovery after checksum error");

    send_packet(16'd7, 8'h00, 16'h0088, 16'h0030, 0);

    $display("TEST 15: Consecutive packets");

    send_packet(16'd5, 8'h00, 16'h0012, 16'h0000, 0);
    send_packet(16'd7, 8'h00, 16'h0056, 16'h0064, 0);
    send_packet(16'd3, 8'h00, 16'h0000, 16'h0000, 0);
    send_packet(16'd5, 8'h00, 16'h0099, 16'h0000, 0);

    $display("TEST 16: Reset during reception");

    send_header;

    send_byte(8'h00, 0, 0);
    send_byte(8'h07, 0, 0);
    send_byte(8'h00, 0, 0);
    send_byte(8'h12, 0, 0);

    reset_dut;

    send_packet(16'd5, 8'h00, 16'h0045, 16'h0000, 0);

    $display("TEST 17: Output pulse duration");

    repeat(20) begin
        @(negedge clk);
        check_flags(0, 0);
    end

    $display("============================");

    if(error_count == 0)
        $display("ALL TESTS PASSED");
    else
        $display("TEST FAILED: %0d errors", error_count);

    $display("============================");

    $finish;
end

endmodule
