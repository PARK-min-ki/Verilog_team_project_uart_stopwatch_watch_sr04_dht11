`timescale 1ns / 1ps

module function_4in1 (
    input        clk,
    input        reset,
    input  [2:0] sw,
    // UART command (1-clock pulse)
    input        key_d,     // R
    input        key_a,     // L
    input        key_w,     // U
    input        key_s,     // D
    // BUTTON (undebounced)
    input        btnR,
    input        btnL,
    input        btnU,
    input        btnD,
    // sensors
    input        echo,
    output       trigger,
    inout        dht11_io,
    // FND
    output [3:0] fnd_com,
    output [7:0] fnd_font,

    output [6:0] w_msec,
    output [5:0] w_sec,
    output [5:0] w_min,
    output [4:0] w_hour,

    output [8:0]  w_distance,
    output [15:0] w_humidity, w_temperature
);

    // control signals, each {R, L, U, D}
    wire [3:0] w_stopwatch, w_watch, w_sr04, w_dht11;
    wire w_btnR, w_btnL, w_btnU, w_btnD;

    btn_debouncer U_BD_btnR (
        .clk  (clk),
        .reset(reset),
        .i_btn(btnR),
        .o_btn(w_btnR)
    );

    btn_debouncer U_BD_btnL (
        .clk  (clk),
        .reset(reset),
        .i_btn(btnL),
        .o_btn(w_btnL)
    );

    btn_debouncer U_BD_btnU (
        .clk  (clk),
        .reset(reset),
        .i_btn(btnU),
        .o_btn(w_btnU)
    );

    btn_debouncer U_BD_btnD (
        .clk  (clk),
        .reset(reset),
        .i_btn(btnD),
        .o_btn(w_btnD)
    );

    system_control_unit U_SYSTEM_CONTROL_UNIT (
        .clk        (clk),
        .reset      (reset),
        .sw         (sw[2:1]),
        .key_d      (key_d),
        .key_a      (key_a),
        .key_w      (key_w),
        .key_s      (key_s),
        .i_btnR     (w_btnR),       // run_stop / move right / sensor start
        .i_btnL     (w_btnL),       // clear / move left
        .i_btnU     (w_btnU),       // mode / up
        .i_btnD     (w_btnD),       // down for watch
        .o_stopwatch(w_stopwatch),
        .o_watch    (w_watch),
        .o_sr04     (w_sr04),
        .o_dht11    (w_dht11)
    );

    system U_SYSTEM (
        .clk          (clk),
        .reset        (reset),
        .i_stopwatch  (w_stopwatch[3:1]),  // {R, L, U} (D not used)
        .i_watch      (w_watch),           // {R, L, U, D}
        .i_sr04       (w_sr04[3]),         // R only
        .i_dht11      (w_dht11[3]),        // R only
        .sw           (sw),
        .echo         (echo),
        .trigger      (trigger),
        .dht11_io     (dht11_io),
        .w_msec       (w_msec),
        .w_sec        (w_sec),
        .w_min        (w_min),
        .w_hour       (w_hour),
        .fnd_com      (fnd_com),
        .fnd_font     (fnd_font),
        .w_distance   (w_distance),
        .w_humidity   (w_humidity),
        .w_temperature(w_temperature)
    );



endmodule
