`timescale 1ns / 1ps

module ascii_decoder (
    input            clk,
    input            reset,
    input            enable,
    input      [7:0] ascii,
    output           pop,
    output reg       key_d,   // R
    output reg       key_a,   // L
    output reg       key_w,   // U
    output reg       key_s,   // D 
    output reg       key_q    //status

);

    assign pop = enable;

    always @(posedge clk, posedge reset) begin
        if (reset) begin
            key_d <= 1'b0;
            key_a <= 1'b0;
            key_w <= 1'b0;
            key_s <= 1'b0;
            key_q <= 1'b0;
        end else begin
            key_d <= 1'b0;
            key_a <= 1'b0;
            key_w <= 1'b0;
            key_s <= 1'b0;
            key_q <= 1'b0;
            if (enable) begin
                case (ascii)
                    8'h64: key_d <= 1'b1;  // d: run_stop(toggle)
                    8'h61: key_a <= 1'b1;  // a: clear
                    8'h77: key_w <= 1'b1;  // w: mode up/down
                    8'h73: key_s <= 1'b1;
                    8'h71: key_q <= 1'b1;  // q: status
                endcase
            end
        end
    end
endmodule


