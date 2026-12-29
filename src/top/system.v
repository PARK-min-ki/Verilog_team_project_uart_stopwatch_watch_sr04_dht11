`timescale 1ns / 1ps

module system (
    input        clk,
    input        reset,
    input  [2:0] i_stopwatch,
    input  [3:0] i_watch,
    input        i_sr04,
    input        i_dht11,
    input  [2:0] sw,
    input        echo,
    output       trigger,
    inout        dht11_io,
    output [3:0] fnd_com,
    output [7:0] fnd_font,
    output [6:0] w_msec,
    output [5:0] w_sec,
    output [5:0] w_min,
    output [4:0] w_hour,
    output [8:0]  w_distance,
    output [15:0] w_humidity, w_temperature
    
);

    wire sensor_mode = sw[2];

    wire [3:0] w_time_fnd_com, w_sensor_fnd_com;
    wire [7:0] w_time_fnd_font, w_sensor_fnd_font;

    assign fnd_com  = sensor_mode ? w_sensor_fnd_com : w_time_fnd_com;
    assign fnd_font = sensor_mode ? w_sensor_fnd_font : w_time_fnd_font;

    stopwatch_watch_fnd U_STOPWATCH_WATCH_FND (
        .clk           (clk),
        .reset         (reset),
        // .btnL    (btnL & time_mode),
        // .btnR    (btnR & time_mode),
        // .btnU    (btnU & time_mode),
        // .btnD    (btnD & time_mode),
        .stopwatch_btnR(i_stopwatch[2]),
        .stopwatch_btnL(i_stopwatch[1]),
        .stopwatch_btnU(i_stopwatch[0]),
        .watch_btnR    (i_watch[3]),
        .watch_btnL    (i_watch[2]),
        .watch_btnU    (i_watch[1]),
        .watch_btnD    (i_watch[0]),
        .sw            (sw[1:0]),
        .w_msec        (w_msec),
        .w_sec         (w_sec),
        .w_min         (w_min),
        .w_hour        (w_hour),
        .fnd_com       (w_time_fnd_com),
        .fnd_font      (w_time_fnd_font)
    );

    dht11_sr04_fnd U_SENSOR_FND (
        .clk          (clk),
        .reset        (reset),
        .sr04_btnR    (i_sr04),
        .dht11_btnR   (i_dht11),
        .sw           (sw[1:0]),
        .echo         (echo),
        .trigger      (trigger),
        .dht11_io     (dht11_io),
        .w_distance   (w_distance)   ,
        .w_humidity   (w_humidity   ),
        .w_temperature(w_temperature),
        .fnd_com      (w_sensor_fnd_com),
        .fnd_font     (w_sensor_fnd_font)
    );


endmodule
