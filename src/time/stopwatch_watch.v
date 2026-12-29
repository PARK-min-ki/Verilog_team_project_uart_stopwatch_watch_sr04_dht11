`timescale 1ns / 1ps

module stopwatch_watch #(parameter 
    MSEC_BIT_WIDTH = 7,
    SEC_BIT_WIDTH = 6,
    MIN_BIT_WIDTH = 6,
    HOUR_BIT_WIDTH = 5
    ) (
    input        clk,
    input        reset,
    input        stopwatch_btnL,
    input        stopwatch_btnR,
    input        stopwatch_btnU,
    input        stopwatch_btnD,
    input        watch_btnL,
    input        watch_btnR,
    input        watch_btnU,
    input        watch_btnD,
    input        sw_display_mode,     //sw[0]
    input        sw_stopwatch_watch,  //sw[1] 0:stopwatch, 1:watch
    //sw[2]
    // output [3:0] fnd_com,
    // output [7:0] fnd_font,
    output [MSEC_BIT_WIDTH-1:0] w_stopwatch_msec,
    output [ SEC_BIT_WIDTH-1:0] w_stopwatch_sec,
    output [ MIN_BIT_WIDTH-1:0] w_stopwatch_min,
    output [HOUR_BIT_WIDTH-1:0] w_stopwatch_hour,
    output [MSEC_BIT_WIDTH-1:0] w_watch_msec,
    output [ SEC_BIT_WIDTH-1:0] w_watch_sec,
    output [ MIN_BIT_WIDTH-1:0] w_watch_min,
    output [HOUR_BIT_WIDTH-1:0] w_watch_hour
);

    wire [MSEC_BIT_WIDTH-1:0] w_msec;
    wire [ SEC_BIT_WIDTH-1:0] w_sec;
    wire [ MIN_BIT_WIDTH-1:0] w_min;
    wire [HOUR_BIT_WIDTH-1:0] w_hour;

    wire w_run_stop, w_clear, w_mode;
    wire w_count_up, w_count_down;
    wire [1:0] w_ds_sel;


    wire w_stopwatch_btnR, w_stopwatch_btnL, w_stopwatch_btnU, w_stopwatch_btnD;
    wire w_watch_btnR, w_watch_btnL, w_watch_btnU, w_watch_btnD;

    assign w_stopwatch_btnL = stopwatch_btnL & ~sw_stopwatch_watch;
    assign w_stopwatch_btnU = stopwatch_btnU & ~sw_stopwatch_watch;
    assign w_stopwatch_btnR = stopwatch_btnR & ~sw_stopwatch_watch;
    //assign w_stopwatch_btnD = w_btnD & ~sw_stopwatch_watch;

    assign w_watch_btnR = watch_btnR & sw_stopwatch_watch;
    assign w_watch_btnL = watch_btnL & sw_stopwatch_watch;
    assign w_watch_btnU = watch_btnU & sw_stopwatch_watch;
    assign w_watch_btnD = watch_btnD & sw_stopwatch_watch;


    watch_control_unit U_WATCH_CONTROL_UNIT (
        .clk            (clk),
        .reset          (reset),
        .btn_L          (w_watch_btnL),
        .btn_R          (w_watch_btnR),
        .btn_U          (w_watch_btnU),
        .btn_D          (w_watch_btnD),
        .sw_display_mode(sw_display_mode),
        .btn_move_left  (),
        .btn_move_right (),
        .btn_up         (w_count_up),
        .btn_down       (w_count_down),
        .ds_sel         (w_ds_sel)
    );

    watch_datapath U_WATCH_DATAPATH (
        .clk            (clk),
        .reset          (reset),
        .ds_sel         (w_ds_sel),
        .count_up       (w_count_up),
        .count_down     (w_count_down),
        .sw_display_mode(sw_display_mode),
        .msec           (w_watch_msec),
        .sec            (w_watch_sec),
        .min            (w_watch_min),
        .hour           (w_watch_hour)
    );

    stopwatch_control_unit U_STOPWATCH_CONTROL_UNIT (
        .clk         (clk),
        .reset       (reset),
        .btn_run_stop(w_stopwatch_btnR),  //run_stop
        .btn_clear   (w_stopwatch_btnL),  //clear
        .btn_mode    (w_stopwatch_btnU),  //mode
        .run_stop    (w_run_stop),
        .clear       (w_clear),
        .mode        (w_mode)
    );

    stopwatch_datapath U_STOPWATCH_DATAPATH (
        .clk     (clk),
        .reset   (reset),
        .run_stop(w_run_stop),
        .clear   (w_clear),
        .mode    (w_mode),
        .msec    (w_stopwatch_msec),
        .sec     (w_stopwatch_sec),
        .min     (w_stopwatch_min),
        .hour    (w_stopwatch_hour)
    );

    // mux_2x1_stopwatch_watch #(
    //     .BIT_WIDTH(MSEC_BIT_WIDTH)
    // ) U_MUX_STOPWATCH_WATCH_MSEC (
    //     .sel    (sw_stopwatch_watch),
    //     .in0    (w_stopwatch_msec),
    //     .in1    (w_watch_msec),
    //     .mux_out(w_msec)
    // );

    // mux_2x1_stopwatch_watch #(
    //     .BIT_WIDTH(SEC_BIT_WIDTH)
    // ) U_MUX_STOPWATCH_WATCH_SEC (
    //     .sel    (sw_stopwatch_watch),
    //     .in0    (w_stopwatch_sec),
    //     .in1    (w_watch_sec),
    //     .mux_out(w_sec)
    // );

    // mux_2x1_stopwatch_watch #(
    //     .BIT_WIDTH(MIN_BIT_WIDTH)
    // ) U_MUX_STOPWATCH_WATCH_MIN (
    //     .sel    (sw_stopwatch_watch),
    //     .in0    (w_stopwatch_min),
    //     .in1    (w_watch_min),
    //     .mux_out(w_min)
    // );

    // mux_2x1_stopwatch_watch #(
    //     .BIT_WIDTH(HOUR_BIT_WIDTH)
    // ) U_MUX_STOPWATCH_WATCH_HOUR (
    //     .sel    (sw_stopwatch_watch),
    //     .in0    (w_stopwatch_hour),
    //     .in1    (w_watch_hour),
    //     .mux_out(w_hour)
    // );

    // fnd_controller U_FND_CNTL (
    //     .clk            (clk),
    //     .reset          (reset),
    //     .sw_display_mode(sw_display_mode),
    //     .msec           (w_msec),
    //     .sec            (w_sec),
    //     .min            (w_min),
    //     .hour           (w_hour),
    //     .fnd_com        (fnd_com),
    //     .fnd_font       (fnd_font)
    // );

endmodule

// module mux_2x1_stopwatch_watch #(
//     parameter BIT_WIDTH = 7
// ) (
//     input sel,
//     input [BIT_WIDTH-1:0] in0,
//     input [BIT_WIDTH-1:0] in1,
//     output [BIT_WIDTH-1:0] mux_out
// );

//     assign mux_out = (sel) ? in1 : in0;

// endmodule

// module watch (
//     input        clk,
//     input        reset,
//     input        btnR,
//     input        btnL,
//     input        btnU,
//     input        btnD,
//     input        sw_display_mode,  //sw[1]
//     //sw[0]
//     output [3:0] fnd_com,
//     output [7:0] fnd_font
// );
//     parameter MSEC_BIT_WIDTH = 7;
//     parameter SEC_BIT_WIDTH = 6;
//     parameter MIN_BIT_WIDTH = 6;
//     parameter HOUR_BIT_WIDTH = 5;

//     wire [MSEC_BIT_WIDTH-1:0] w_msec;
//     wire [ SEC_BIT_WIDTH-1:0] w_sec;
//     wire [ MIN_BIT_WIDTH-1:0] w_min;
//     wire [HOUR_BIT_WIDTH-1:0] w_hour;

//     wire w_btn_move_left, w_btn_move_right, w_btn_count_up, w_btn_count_down;//from debouncer to control unit
//     wire w_count_up, w_count_down;
//     wire [1:0] w_ds_sel;

//     btn_debouncer U_BD_btnR (
//         .clk  (clk),
//         .reset(reset),
//         .i_btn(btnR),
//         .o_btn(w_btn_move_right)
//     );

//     btn_debouncer U_BD_btnL (
//         .clk  (clk),
//         .reset(reset),
//         .i_btn(btnL),
//         .o_btn(w_btn_move_left)
//     );

//     btn_debouncer U_BD_btnU (
//         .clk  (clk),
//         .reset(reset),
//         .i_btn(btnU),
//         .o_btn(w_btn_count_up)
//     );

//     btn_debouncer U_BD_btnD (
//         .clk  (clk),
//         .reset(reset),
//         .i_btn(btnD),
//         .o_btn(w_btn_count_down)
//     );

//     watch_control_unit U_WATCH_CONTROL_UNIT (
//         .clk            (clk),
//         .reset          (reset),
//         .btn_L          (w_btn_move_left),
//         .btn_R          (w_btn_move_right),
//         .btn_U          (w_btn_count_up),
//         .btn_D          (w_btn_count_down),
//         .sw_display_mode(sw_display_mode),
//         .btn_move_left  (),
//         .btn_move_right (),
//         .btn_up         (w_count_up),
//         .btn_down       (w_count_down),
//         .ds_sel         (w_ds_sel)
//     );

//     watch_datapath U_WATCH_DATAPATH (
//         .clk            (clk),
//         .reset          (reset),
//         .ds_sel         (w_ds_sel),
//         .count_up       (w_count_up),
//         .count_down     (w_count_down),
//         .sw_display_mode(sw_display_mode),
//         .msec           (w_msec),
//         .sec            (w_sec),
//         .min            (w_min),
//         .hour           (w_hour)
//     );

//     fnd_controller U_FND_CNTL (
//         .clk            (clk),
//         .reset          (reset),
//         .sw_display_mode(sw_display_mode),
//         .msec           (w_msec),
//         .sec            (w_sec),
//         .min            (w_min),
//         .hour           (w_hour),
//         .fnd_com        (fnd_com),
//         .fnd_font       (fnd_font)
//     );

// endmodule
