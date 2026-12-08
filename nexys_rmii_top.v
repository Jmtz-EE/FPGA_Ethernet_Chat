module nexys_rmii_top (
    input wire CLK100MHZ,
    input wire ETH_CRSDV, ETH_RXERR,
    input wire [1:0] ETH_RXD,
    output wire ETH_REFCLK, ETH_RSTN, ETH_TXEN,
    output wire [1:0] ETH_TXD
);
    reg divide_by_two = 0;
    always @(posedge CLK100MHZ)
        divide_by_two <= ~divide_by_two;

    (* MARK_DEBUG = "TRUE" *) wire rmii_clk;
    BUFG rx_clock_buffer (.I(divide_by_two), .O(rmii_clk));
    ODDR forward_clock (.C(rmii_clk), .CE(1'b1), .D1(1'b1), .D2(1'b0),
                        .Q(ETH_REFCLK), .R(1'b0), .S(1'b0));

    // Start the reference clock first, then release PHY reset after ~1.31 ms.
    reg [16:0] startup = 0;
    assign ETH_RSTN = startup[16];
    always @(posedge rmii_clk)
        if (!ETH_RSTN) startup <= startup + 1'b1;

    assign ETH_TXEN = 0;
    assign ETH_TXD = 0;

    (* IOB = "TRUE" *) reg [1:0] sampled_rxd;
    (* IOB = "TRUE" *) reg sampled_dv, sampled_err;
    always @(posedge rmii_clk) begin
        sampled_rxd <= ETH_RXD;
        sampled_dv <= ETH_CRSDV;
        sampled_err <= ETH_RXERR;
    end

    (* MARK_DEBUG = "TRUE" *) wire [7:0] rx_byte;
    (* MARK_DEBUG = "TRUE" *) wire rx_byte_valid, frame_start;
    rmii_rx receiver (.clk(rmii_clk), .reset(!ETH_RSTN),
                      .crs_dv(sampled_dv), .rxerr(sampled_err), .rxd(sampled_rxd),
                      .rx_byte(rx_byte), .rx_byte_valid(rx_byte_valid),
                      .frame_start(frame_start));

    // A one-clock ILA trigger for untagged Ethernet frames of type 0x88B5.
    reg [4:0] byte_index = 0;
    reg type_high_matches = 0;
    (* MARK_DEBUG = "TRUE" *) reg test_frame = 0;
    always @(posedge rmii_clk) begin
        test_frame <= 0;
        if (frame_start) begin
            byte_index <= 0;
            type_high_matches <= 0;
        end else if (rx_byte_valid) begin
            if (byte_index != 31) byte_index <= byte_index + 1'b1;
            if (byte_index == 12) type_high_matches <= rx_byte == 8'h88;
            if (byte_index == 13) test_frame <= type_high_matches && rx_byte == 8'hB5;
        end
    end
    
    ila_0 rx_analyzer (
    .clk    (rmii_clk),
    .probe0 (rx_byte),
    .probe1 (rx_byte_valid),
    .probe2 (frame_start),
    .probe3 (test_frame)
);
endmodule
