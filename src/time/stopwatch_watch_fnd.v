`timescale 1ns / 1ps


module stopwatch_watch_fnd (
    input clk,
    input reset,
    input stopwatch_btnR,
    input stopwatch_btnL,
    input stopwatch_btnU,
    input watch_btnR,
    input watch_btnL,
    input watch_btnU,
    input watch_btnD,
    input  [1:0] sw,       // sw[1]: 0 stopwatch / 1 watch, sw[0]: 0 msec.sec / 1 hour.min
    output [6:0] w_msec, 
    output [5:0] w_sec,  
    output [5:0] w_min,  
    output [4:0] w_hour, 
    output [3:0] fnd_com,
    output [7:0] fnd_font
);



    wire [6:0] w_sw_msec, w_wt_msec;
    wire [5:0] w_sw_sec, w_wt_sec;
    wire [5:0] w_sw_min, w_wt_min;
    wire [4:0] w_sw_hour, w_wt_hour;

    assign w_msec = sw[1] ? w_wt_msec : w_sw_msec;
    assign w_sec  = sw[1] ? w_wt_sec  : w_sw_sec;
    assign w_min  = sw[1] ? w_wt_min  : w_sw_min;
    assign w_hour = sw[1] ? w_wt_hour : w_sw_hour;

    stopwatch_watch U_STOPWATCH_WATCH (
        .clk               (clk),
        .reset             (reset),
        .stopwatch_btnL    (stopwatch_btnL),   // clear
        .stopwatch_btnR    (stopwatch_btnR),   // run_stop
        .stopwatch_btnU    (stopwatch_btnU),   // mode
        .stopwatch_btnD    (1'b0),
        .watch_btnL        (watch_btnL),   // move left
        .watch_btnR        (watch_btnR),   // move right
        .watch_btnU        (watch_btnU),   // plus
        .watch_btnD        (watch_btnD),   // minus
        .sw_display_mode   (sw[0]),
        .sw_stopwatch_watch(sw[1]),
        .w_stopwatch_msec  (w_sw_msec),
        .w_stopwatch_sec   (w_sw_sec),
        .w_stopwatch_min   (w_sw_min),
        .w_stopwatch_hour  (w_sw_hour),
        .w_watch_msec      (w_wt_msec),
        .w_watch_sec       (w_wt_sec),
        .w_watch_min       (w_wt_min),
        .w_watch_hour      (w_wt_hour)
    );

    fnd_controller_time U_FND_CTRL_TIME (
        .clk            (clk),
        .reset          (reset),
        .sw_display_mode(sw[0]),
        .msec           (w_msec),
        .sec            (w_sec),
        .min            (w_min),
        .hour           (w_hour),
        .fnd_com        (fnd_com),
        .fnd_font       (fnd_font)
    );

endmodule
