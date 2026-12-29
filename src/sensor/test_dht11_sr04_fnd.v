`timescale 1ns / 1ps

module dht11_sr04_fnd(
    input        clk,
    input        reset,
    input        sr04_btnR,
    input        dht11_btnR,
    input  [1:0] sw, // sw[2?1?], sw[0]
    input        echo,
    output       trigger,
    inout        dht11_io,
    output [3:0] fnd_com,
    output [7:0] fnd_font,
    output [8:0]  w_distance,
    output [15:0] w_humidity, w_temperature
    );

    wire        w_dht_valid;

    top_sr04 U_SR04 (
        .clk(clk),
        .reset(reset),
        .echo(echo),
        .btnR(sr04_btnR),
        .trigger(trigger),
        .distance(w_distance)
    );

    top_dht11 U_DHT11 (
        .clk(clk),
        .reset(reset),
        .btnR(dht11_btnR),
        .valid(w_dht_valid),
        .humidity(w_humidity),
        .temperature(w_temperature),
        .dht11_io(dht11_io)
    );

    fnd_controller_sensor U_FND (
        .clk(clk),
        .reset(reset),
        .mode(sw),
        .distance(w_distance),
        .temperature(w_temperature),
        .humidity(w_humidity),
        .dht_valid(w_dht_valid),
        .fnd_com(fnd_com),
        .fnd_font(fnd_font)
    );



endmodule


