module page_input(
    input clk,
    input rst_n,
    input page_start,
    input key00_pulse, key01_pulse, key02_pulse,
    input key03_pulse, key04_pulse, key05_pulse,
    input key06_pulse, key07_pulse, key08_pulse,
    input key09_pulse,
    output reg page_confirm,
    output reg [15:0] page_id,
    output reg wait_page_mode,
    output reg page_overflow,
    input wire key_confirm_pulse, key_cancel_pulse
    );


wire digit_valid;
wire [19:0] next_page_id;

parameter MAX_PAGE_ID = 16'd255;

reg page_id_valid;
reg [3:0] digit;



always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        page_confirm <= 0;
        page_id <= 0;
        wait_page_mode <= 0;
        page_overflow <= 0;
        page_id_valid <= 0;
    end
    else begin
        page_confirm <= 0;

        if(wait_page_mode) begin
            if(key_cancel_pulse) begin
                page_id_valid <= 0;
                page_confirm <= 0;
                page_id <= 0;
                wait_page_mode <= 0;
                page_overflow <= 0;
            end
            else if(digit_valid && !page_overflow) begin
                if(next_page_id <= MAX_PAGE_ID) begin
                    page_id <= next_page_id[15:0];
                    page_id_valid <= 1;
                end

                else begin
                    page_overflow <= 1;
                end
            end
            else if(key_confirm_pulse) begin
                if (page_id_valid && !page_overflow) begin
                    wait_page_mode <= 0;
                    page_confirm <= 1;
                end
            end
        end
        else if(page_start) begin
            page_id <= 0;
            wait_page_mode <= 1;
            page_id_valid <= 0;
            page_overflow <= 0;
        end
    end
end

assign next_page_id = {4'b0000, page_id} * 20'd10 + digit;

assign digit_valid = key00_pulse || key01_pulse || key02_pulse ||
		key03_pulse || key04_pulse || key05_pulse ||
		key06_pulse || key07_pulse || key08_pulse ||
		key09_pulse;

always @(*) begin
    digit = 4'd0;

    if(key01_pulse) begin
        digit = 4'h01;
    end
    else if(key02_pulse) begin
        digit = 4'h02;
    end
    else if(key03_pulse) begin
        digit = 4'h03;
    end
    else if(key04_pulse) begin
        digit = 4'h04;
    end
    else if(key05_pulse) begin
        digit = 4'h05;
    end
    else if(key06_pulse) begin
        digit = 4'h06;
    end
    else if(key07_pulse) begin
        digit = 4'h07;
    end
    else if(key08_pulse) begin
        digit = 4'h08;
    end
    else if(key09_pulse) begin
        digit = 4'h09;
    end
    else if(key00_pulse) begin
        digit = 4'h00;
    end
end
endmodule