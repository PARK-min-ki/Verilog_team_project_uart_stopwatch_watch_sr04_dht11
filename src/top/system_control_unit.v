`timescale 1ns / 1ps

module system_control_unit(
    input        clk,
    input        reset,
    input  [1:0] sw,
    //UART
    input        key_d,  
    input        key_a,
    input        key_w, 
    input        key_s,
    //BUTTON
    input        i_btnR,       //run_stop
    input        i_btnL,       //clear
    input        i_btnU,       //mode
    input        i_btnD,       //down for watch
    //each {R,L,U,D}
    output [3:0] o_stopwatch,
    output [3:0] o_watch,
    output [3:0] o_sr04,
    output [3:0] o_dht11
);

    localparam STOPWATCH = 2'b00, WATCH = 2'b01, SR04 = 2'b10, DHT11 = 2'b11;

    reg [1:0] c_state, n_state;
    reg [3:0] stopwatch_reg, stopwatch_next;
    reg [3:0] watch_reg, watch_next;
    reg [3:0] sr04_reg, sr04_next;
    reg [3:0] dht11_reg, dht11_next;

    assign o_stopwatch = stopwatch_reg;
    assign o_watch     = watch_reg;
    assign o_sr04      = sr04_reg;
    assign o_dht11     = dht11_reg;

    //output -> [3]: btnR, [2]: btnL, [1]: btnU, [0]: btnD
    wire [3:0] cmd = {key_d | i_btnR, key_a | i_btnL, key_w | i_btnU, key_s |i_btnD};

    //SL
    always @(posedge clk, posedge reset) begin
        if (reset) begin
            c_state       <= STOPWATCH;
            stopwatch_reg <= 1'b0;
            watch_reg     <= 1'b0;
            sr04_reg      <= 1'b0;
            dht11_reg     <= 1'b0;
        end else begin
            c_state       <= n_state;
            stopwatch_reg <= stopwatch_next;
            watch_reg     <= watch_next;
            sr04_reg      <= sr04_next;
            dht11_reg     <= dht11_next;
        end
    end

    //CL
    always @(*) begin
        n_state        = sw;
        stopwatch_next = 4'b0;
        watch_next     = 4'b0;
        sr04_next      = 4'b0;
        dht11_next     = 4'b0;
        case (c_state)
            STOPWATCH: begin
                stopwatch_next = cmd;
            end
            WATCH: begin
                watch_next = cmd;
            end
            SR04: begin
                sr04_next = cmd;
            end
            DHT11: begin
                dht11_next = cmd;
            end
        endcase
    end

endmodule
