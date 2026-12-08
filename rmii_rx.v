// 100 Mb/s RMII. Output starts with destination MAC and includes the wire FCS.
module rmii_rx (
    input wire clk, reset, crs_dv, rxerr,
    input wire [1:0] rxd,
    output reg [7:0] rx_byte,
    output reg rx_byte_valid,
    output reg frame_start
);
    reg in_frame, previous_dv;
    reg [5:0] history;
    reg [1:0] phase;
    wire [7:0] assembled = {rxd, history};

    always @(posedge clk) begin
        rx_byte_valid <= 0;
        frame_start <= 0;
        previous_dv <= crs_dv;

        // At end of carrier the PHY can alternate CRS_DV while draining data.
        // Two consecutive low samples delimit idle at 100 Mb/s.
        if (reset || (!crs_dv && !previous_dv)) begin
            in_frame <= 0;
            phase <= 0;
            history <= 0;
        end else begin
            history <= assembled[7:2];
            if (!in_frame) begin
                // Sliding window handles leading idle dibits before preamble.
                if (crs_dv && assembled == 8'hD5 && !rxerr) begin
                    in_frame <= 1;
                    frame_start <= 1;
                    phase <= 0;
                end
            end else begin
                phase <= phase + 2'd1;
                if (phase == 3) begin
                    rx_byte <= assembled;
                    rx_byte_valid <= 1;
                end
            end
        end
    end
endmodule
