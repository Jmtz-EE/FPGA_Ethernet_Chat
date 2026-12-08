`timescale 1ns/1ps
module tb_rmii_rx;
    reg clk = 0, reset = 1, dv = 0, err = 0;
    reg [1:0] rxd = 0;
    wire [7:0] rx_byte;
    wire valid, start;
    always #10 clk = ~clk;
    rmii_rx dut (.clk(clk), .reset(reset), .crs_dv(dv), .rxerr(err), .rxd(rxd),
                 .rx_byte(rx_byte), .rx_byte_valid(valid), .frame_start(start));

    reg [7:0] expected [0:63];
    integer received = 0, starts = 0;
    integer i, frame, pair;
    always @(negedge clk) begin
        if (start) starts = starts + 1;
        if (valid) begin
            if (received >= 128 || rx_byte !== expected[received % 64])
                $fatal(1, "Mismatch at byte %0d: got %02x", received, rx_byte);
            received = received + 1;
        end
    end

    task dibit(input [1:0] bits, input carrier);
        begin
            @(negedge clk);
            dv = carrier;
            rxd = bits;
        end
    endtask
    task send_byte(input [7:0] value);
        integer j;
        begin
            for (j = 0; j < 4; j = j + 1) dibit(value[2*j +: 2], 1);
        end
    endtask

    initial begin
        for (i = 0; i < 6; i = i + 1) expected[i] = 8'hff;
        for (i = 6; i < 12; i = i + 1) expected[i] = i;
        expected[12] = 8'h88;
        expected[13] = 8'hb5;
        for (i = 0; i < 46; i = i + 1) expected[14+i] = i;
        // Synthetic FCS bytes exercise capture through the last dibit.
        {expected[60],expected[61],expected[62],expected[63]} = 32'h957c01ab;
        repeat (4) @(negedge clk);
        reset = 0;
        for (frame = 0; frame < 2; frame = frame + 1) begin
            repeat (3) dibit(0, 1);
            repeat (7) send_byte(8'h55);
            send_byte(8'hd5);
            for (i = 0; i < 63; i = i + 1) send_byte(expected[i]);
            for (pair = 0; pair < 4; pair = pair + 1)
                dibit(expected[63][2*pair +: 2], frame == 0 || pair % 2 == 1);
            repeat (48) dibit(0, 0);
        end
        if (starts != 2 || received != 128) $fatal(1, "Unexpected frame/byte count");
        $display("PASS: 2 frame starts and 128 correct bytes");
        $finish;
    end
endmodule
