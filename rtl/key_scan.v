module key_scan #(
    parameter SCAN_MAX = 16'd49999,
    parameter SAMPLE_POINT = 16'd25000
)(
    input clk,
    input rst_n,
    input [3:0] key_row,
    output reg [3:0] key_col,
    output reg key1_raw, key2_raw, key3_raw, key4_raw,
    output reg key00_raw, key01_raw, key02_raw, key03_raw,
    output reg key04_raw, key05_raw, key06_raw, key07_raw,
    output reg key08_raw, key09_raw,
    output reg key_confirm_raw, key_cancel_raw
);

reg [15:0] scan_cnt;
reg [1:0] scan_col;
reg key_confirm_sample, key_cancel_sample;

reg key1_sample, key2_sample, key3_sample, key4_sample, key01_sample, key02_sample, key03_sample, key04_sample, key05_sample, key06_sample, key07_sample, key08_sample, key09_sample, key00_sample;

always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        scan_cnt <= 0;
        scan_col <= 0;
        key_col <= 4'b1110;
        key1_raw <= 1;
        key2_raw <= 1;
        key3_raw <= 1;
        key4_raw <= 1;
        key01_raw <= 1;
		key02_raw <= 1;
		key03_raw <= 1;
		key04_raw <= 1;
		key05_raw <= 1;
		key06_raw <= 1;
		key07_raw <= 1;
		key08_raw <= 1;
		key09_raw <= 1;
		key00_raw <= 1;
        key1_sample <= 1;
        key2_sample <= 1;
        key3_sample <= 1;
        key4_sample <= 1;
        key01_sample <= 1;
		key02_sample <= 1;
		key03_sample <= 1;
		key04_sample <= 1;
		key05_sample <= 1;
		key06_sample <= 1;
		key07_sample <= 1;
		key08_sample <= 1;
		key09_sample <= 1;
		key00_sample <= 1;
        key_confirm_raw <= 1;
        key_cancel_raw <= 1;
        key_confirm_sample <= 1;
        key_cancel_sample <= 1;
    end
    else begin
        if(scan_cnt >= SCAN_MAX) begin
            scan_cnt <= 0;
            case(scan_col)
                2'd0: begin scan_col <= 2'd1; key_col <= 4'b1101; end
                2'd1: begin scan_col <= 2'd2; key_col <= 4'b1011; end
                2'd2: begin scan_col <= 2'd3; key_col <= 4'b0111; end
                2'd3: begin scan_col <= 2'd0; key_col <= 4'b1110; end
            endcase
        end
        else begin
            scan_cnt <= scan_cnt + 1;
        end

        // 采样点
        if(scan_cnt == SAMPLE_POINT) begin
            
            if(key_col == 4'b1110) begin
                key1_sample <= key_row[0];
                key01_sample <= key_row[1];
					 key04_sample <= key_row[2];
					 key07_sample <= key_row[3];
            end

            if(key_col == 4'b1101) begin
                key2_sample <= key_row[0];
					 key02_sample <= key_row[1];
					 key05_sample <= key_row[2];
					 key08_sample <= key_row[3];
            end
         
            if(key_col == 4'b1011) begin
                key3_sample <= key_row[0];
					 key03_sample <= key_row[1];
					 key06_sample <= key_row[2];
					 key09_sample <= key_row[3];
            end
       
            if(key_col == 4'b0111) begin
                key4_sample <= key_row[0];
                key00_sample <= key_row[1];
                key_confirm_sample <= key_row[2];
                key_cancel_sample <= key_row[3];
            end
        end
        
        // 统一更新
        if(scan_cnt >= SCAN_MAX) begin
            key1_raw <= key1_sample;
            key2_raw <= key2_sample;
            key3_raw <= key3_sample;
            key4_raw <= key4_sample;
            key01_raw <= key01_sample;
			key02_raw <= key02_sample;
			key03_raw <= key03_sample;
			key04_raw <= key04_sample;
			key05_raw <= key05_sample;
			key06_raw <= key06_sample;
			key07_raw <= key07_sample;
			key08_raw <= key08_sample;
			key09_raw <= key09_sample;
            key00_raw <= key00_sample;
            key_confirm_raw <= key_confirm_sample;
            key_cancel_raw <= key_cancel_sample;
        end
    end
end
endmodule