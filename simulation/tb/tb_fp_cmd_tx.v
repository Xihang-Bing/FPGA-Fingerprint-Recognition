
`timescale 1ns/1ps

module tb_fp_cmd_tx;

reg clk;
reg rst_n;
reg cmd_start;
reg [1:0] cmd_type;
reg [15:0] page_id;
reg as_tx_done_p;

wire as_tx_start;
wire [7:0] as_tx_data;
wire cmd_done;

reg [2:0] uart_delay;

reg [7:0] tx_bytes [0:31];
reg [7:0] expected_data [0:15];

integer byte_count;
integer expected_len;
integer errors;

reg [15:0] checksum;

fp_cmd_tx dut (
    .clk(clk),
    .rst_n(rst_n),
    .cmd_start(cmd_start),
    .cmd_type(cmd_type),
    .page_id(page_id),
    .as_tx_done_p(as_tx_done_p),
    .as_tx_start(as_tx_start),
    .as_tx_data(as_tx_data),
    .cmd_done(cmd_done)
);

initial begin
    clk = 0;
    forever #10 clk = ~clk;
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        as_tx_done_p <= 0;
        uart_delay <= 0;
    end
    else begin
        as_tx_done_p <= 0;

        if (as_tx_start && uart_delay == 0) begin
            uart_delay <= 3'd5;
        end
        else if (uart_delay > 0) begin
            if (uart_delay == 1) begin
                uart_delay <= 0;
                as_tx_done_p <= 1;
            end
            else begin
                uart_delay <= uart_delay - 1'b1;
            end
        end
    end
end

always @(posedge clk) begin
    if (rst_n && as_tx_start) begin
        tx_bytes[byte_count] = as_tx_data;
        byte_count = byte_count + 1;
    end
end

task run_command;
    input [1:0] op;
    input [15:0] pid;

    integer j;
    integer local_errors;

    begin
        byte_count = 0;
        local_errors = 0;

        case(op)

            2'b00: begin
                expected_len = 12;

                expected_data[0]  = 8'hEF;
                expected_data[1]  = 8'h01;
                expected_data[2]  = 8'hFF;
                expected_data[3]  = 8'hFF;
                expected_data[4]  = 8'hFF;
                expected_data[5]  = 8'hFF;
                expected_data[6]  = 8'h01;
                expected_data[7]  = 8'h00;
                expected_data[8]  = 8'h03;
                expected_data[9]  = 8'h10;
                expected_data[10] = 8'h00;
                expected_data[11] = 8'h14;
            end

            2'b01: begin
                expected_len = 12;

                expected_data[0]  = 8'hEF;
                expected_data[1]  = 8'h01;
                expected_data[2]  = 8'hFF;
                expected_data[3]  = 8'hFF;
                expected_data[4]  = 8'hFF;
                expected_data[5]  = 8'hFF;
                expected_data[6]  = 8'h01;
                expected_data[7]  = 8'h00;
                expected_data[8]  = 8'h03;
                expected_data[9]  = 8'h11;
                expected_data[10] = 8'h00;
                expected_data[11] = 8'h15;
            end

            2'b10: begin
                expected_len = 12;

                expected_data[0]  = 8'hEF;
                expected_data[1]  = 8'h01;
                expected_data[2]  = 8'hFF;
                expected_data[3]  = 8'hFF;
                expected_data[4]  = 8'hFF;
                expected_data[5]  = 8'hFF;
                expected_data[6]  = 8'h01;
                expected_data[7]  = 8'h00;
                expected_data[8]  = 8'h03;
                expected_data[9]  = 8'h0D;
                expected_data[10] = 8'h00;
                expected_data[11] = 8'h11;
            end

            2'b11: begin
                expected_len = 16;

                checksum = 16'h0015 +
                           {8'h00, pid[15:8]} +
                           {8'h00, pid[7:0]};

                expected_data[0]  = 8'hEF;
                expected_data[1]  = 8'h01;
                expected_data[2]  = 8'hFF;
                expected_data[3]  = 8'hFF;
                expected_data[4]  = 8'hFF;
                expected_data[5]  = 8'hFF;
                expected_data[6]  = 8'h01;
                expected_data[7]  = 8'h00;
                expected_data[8]  = 8'h07;
                expected_data[9]  = 8'h0C;
                expected_data[10] = pid[15:8];
                expected_data[11] = pid[7:0];
                expected_data[12] = 8'h00;
                expected_data[13] = 8'h01;
                expected_data[14] = checksum[15:8];
                expected_data[15] = checksum[7:0];
            end

        endcase

        @(negedge clk);
        cmd_type = op;
        page_id = pid;
        cmd_start = 1;

        @(negedge clk);
        cmd_start = 0;
        cmd_type = ~op;
        page_id = 16'hFFFF;

        wait(cmd_done === 1'b1);

        @(negedge clk);

        if (byte_count != expected_len) begin
            $display("[FAIL] Type=%b Byte count=%0d Expected=%0d",
                     op, byte_count, expected_len);
            local_errors = local_errors + 1;
        end

        for (j = 0; j < expected_len; j = j + 1) begin
            if (tx_bytes[j] !== expected_data[j]) begin
                $display("[FAIL] Type=%b Index=%0d Expected=%02h Actual=%02h",
                         op, j, expected_data[j], tx_bytes[j]);
                local_errors = local_errors + 1;
            end
        end

        if (cmd_done !== 1'b1) begin
            $display("[FAIL] cmd_done not asserted");
            local_errors = local_errors + 1;
        end

        if (local_errors == 0) begin
            $display("[PASS] Type=%b Length=%0d Checksum=%04h",
                     op, expected_len, checksum);
        end
        else begin
            errors = errors + local_errors;
        end

        @(negedge clk);
    end
endtask

initial begin
    rst_n = 0;
    cmd_start = 0;
    cmd_type = 0;
    page_id = 0;
    byte_count = 0;
    expected_len = 0;
    errors = 0;

    repeat(5) @(negedge clk);
    rst_n = 1;

    $display("============================");
    $display("TEST 1: Enroll");
    run_command(2'b00, 16'h0000);

    $display("TEST 2: Match");
    run_command(2'b01, 16'h0000);

    $display("TEST 3: Clear");
    run_command(2'b10, 16'h0000);

    $display("TEST 4: Delete");
    run_command(2'b11, 16'h007B);

    $display("TEST 5: Delete dynamic high byte");
    run_command(2'b11, 16'h0123);

    $display("============================");

    if (errors == 0)
        $display("ALL TESTS PASSED");
    else
        $display("TEST FAILED: %0d errors", errors);

    $display("============================");

    #100;
    $finish;
end

endmodule
