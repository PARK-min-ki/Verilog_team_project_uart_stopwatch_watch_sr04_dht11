`timescale 1ns / 1ps

module fnd_controller_sensor (
    input             clk,
    input             reset,
    input      [ 1:0] mode,         // sw[2], sw[0]
    input      [ 8:0] distance,
    input      [15:0] temperature,
    input      [15:0] humidity,
    input             dht_valid,
    output reg [ 3:0] fnd_com,
    output reg [ 7:0] fnd_font
);

    reg [13:0] value;
    reg [16:0] scan_cnt;
    reg [1:0] digit_sel;
    reg [3:0] digit;
    reg invalid;

    // Sensor Data Selection
    always @(*) begin
        invalid = 1'b0;

        case (mode)
            // SR04 Distance(sw1, sw0: low, don't care)
            2'b00, 2'b01: begin
                value = {5'b0, distance};
            end

            // DHT11 Temperature(sw1, sw0: high, low)
            2'b10: begin
                value   = {6'b0, temperature[15:8]};
                invalid = ~dht_valid;
            end

            // DHT11 Humidity(sw1, sw0: high, high)
            2'b11: begin
                value   = {6'b0, humidity[15:8]};
                invalid = ~dht_valid;
            end

        endcase
    end

    // FND Scan Counter
    // 100MHz -> 1ms per digit
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            scan_cnt  <= 17'd0;
            digit_sel <= 2'd0;
        end else if (scan_cnt == 17'd99_999) begin
            scan_cnt  <= 17'd0;
            digit_sel <= digit_sel + 1'b1;
        end else begin
            scan_cnt <= scan_cnt + 1'b1;
        end
    end

    // Digit Selection and BCD to 7-Segment
    always @(*) begin
        case (digit_sel)
            2'd0: begin
                fnd_com = 4'b1110;
                digit   = value % 10;
            end

            2'd1: begin
                fnd_com = 4'b1101;
                digit   = (value / 10) % 10;
            end

            2'd2: begin
                fnd_com = 4'b1011;
                digit   = (value / 100) % 10;
            end

            default: begin
                fnd_com = 4'b0111;
                digit   = (value / 1000) % 10;
            end
        endcase

        // Invalid DHT11 Data -> ----
        if (invalid) begin
            fnd_font = 8'b10111111;
        end else begin
            case (digit)
                4'd0: fnd_font = 8'b11000000;
                4'd1: fnd_font = 8'b11111001;
                4'd2: fnd_font = 8'b10100100;
                4'd3: fnd_font = 8'b10110000;
                4'd4: fnd_font = 8'b10011001;
                4'd5: fnd_font = 8'b10010010;
                4'd6: fnd_font = 8'b10000010;
                4'd7: fnd_font = 8'b11111000;
                4'd8: fnd_font = 8'b10000000;
                4'd9: fnd_font = 8'b10010000;
                default: fnd_font = 8'b11111111;
            endcase
        end
    end

endmodule
