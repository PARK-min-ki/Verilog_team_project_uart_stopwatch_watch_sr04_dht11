`timescale 1ns / 1ps

module all_top (
    input        clk,
    input        reset,
    input  [2:0] sw,
    // BUTTON (raw input, debounced inside function_4in1)
    input        btnR,
    input        btnL,
    input        btnU,
    input        btnD,
    // UART
    input        rx,
    output       tx,
    // sensors
    input        echo,
    output       trigger,
    inout        dht11_io,
    // FND
    output [3:0] fnd_com,
    output [7:0] fnd_font
);

    // UART command -> function_4in1 (1-clock pulse)
    wire w_key_d, w_key_a, w_key_w, w_key_s;

    // function_4in1 -> UART sender
    wire [ 6:0] w_msec;
    wire [ 5:0] w_sec;
    wire [ 5:0] w_min;
    wire [ 4:0] w_hour;
    wire [ 8:0] w_distance;
    wire [15:0] w_humidity;
    wire [15:0] w_temperature;

    // time data of the currently selected function (stopwatch or watch by sw[1])
    // {msec[6:0], sec[5:0], min[5:0], hour[4:0]} = 24bit
    wire [23:0] w_time_data = {w_msec, w_sec, w_min, w_hour};

    // {tem_int, tem_dec, hum_int, hum_dec} = 32bit
    wire [31:0] w_dht11_data = {w_temperature, w_humidity};

    function_4in1 U_FUNCTION_4IN1 (
        .clk          (clk),
        .reset        (reset),
        .sw           (sw),
        .key_d        (w_key_d),
        .key_a        (w_key_a),
        .key_w        (w_key_w),
        .key_s        (w_key_s),
        .btnR         (btnR),
        .btnL         (btnL),
        .btnU         (btnU),
        .btnD         (btnD),
        .echo         (echo),
        .trigger      (trigger),
        .dht11_io     (dht11_io),
        .fnd_com      (fnd_com),
        .fnd_font     (fnd_font),
        .w_msec       (w_msec),
        .w_sec        (w_sec),
        .w_min        (w_min),
        .w_hour       (w_hour),
        .w_distance   (w_distance),
        .w_humidity   (w_humidity),
        .w_temperature(w_temperature)
    );

    uart_fifo_ascii U_UART_FIFO_ASCII (
        .clk            (clk),
        .reset          (reset),
        .rx             (rx),
        .sw             (sw),
        .stop_watch_data(w_time_data),   // same data: sender sends only the selected function
        .watch_data     (w_time_data),
        .sr04_data      (w_distance),
        .dht11_data     (w_dht11_data),
        .tx             (tx),
        .key_d          (w_key_d),
        .key_a          (w_key_a),
        .key_w          (w_key_w),
        .key_s          (w_key_s)
    );

endmodule