`timescale 1ns / 1ps

module watch_datapath #(
    parameter MSEC_BIT_WIDTH = 7,
    parameter SEC_BIT_WIDTH  = 6,
    parameter MIN_BIT_WIDTH  = 6,
    parameter HOUR_BIT_WIDTH = 5
) (
    input clk,
    input reset,
    input [1:0] ds_sel,
    input count_up,
    input count_down,
    input sw_display_mode,
    output [MSEC_BIT_WIDTH-1:0] msec,
    output [SEC_BIT_WIDTH-1:0] sec,
    output [MIN_BIT_WIDTH-1:0] min,
    output [HOUR_BIT_WIDTH-1:0] hour
);

    wire w_tick_10msec, w_tick_sec, w_tick_min, w_tick_hour;

    tick_counter_watch #(
        .CURRENT_DIGIT_LOW(2'b10),
        .CURRENT_DIGIT_HIGH(2'b11),
        .TIMES(24),
        .BIT_WIDTH(HOUR_BIT_WIDTH),
        .EDIT_DISPLAY_MODE(1'b1),
        .DEFAULT(12)// time defalut-> 12:00:00.00
    ) U_HOUR_COUNTER_WATCH (
        .clk            (clk),
        .reset          (reset),
        .i_tick         (w_tick_hour),
        .ds_sel         (ds_sel),
        .count_up       (count_up),
        .count_down     (count_down),
        .sw_display_mode(sw_display_mode),
        .time_count     (hour),
        .o_tick         ()
    );

    tick_counter_watch #(
        .CURRENT_DIGIT_LOW(2'b00),
        .CURRENT_DIGIT_HIGH(2'b01),
        .TIMES(60),
        .BIT_WIDTH(MIN_BIT_WIDTH),
        .EDIT_DISPLAY_MODE(1'b1)
    ) U_MIN_COUNTER_WATCH (
        .clk            (clk),
        .reset          (reset),
        .i_tick         (w_tick_min),
        .ds_sel         (ds_sel),
        .count_up       (count_up),
        .count_down     (count_down),
        .sw_display_mode(sw_display_mode),
        .time_count     (min),
        .o_tick         (w_tick_hour)
    );

    tick_counter_watch #(
        .CURRENT_DIGIT_LOW(2'b10),
        .CURRENT_DIGIT_HIGH(2'b11),
        .TIMES(60),
        .BIT_WIDTH(SEC_BIT_WIDTH),
        .EDIT_DISPLAY_MODE(1'b0)
    ) U_SEC_COUNTER_WATCH (
        .clk            (clk),
        .reset          (reset),
        .i_tick         (w_tick_sec),
        .ds_sel         (ds_sel),
        .count_up       (count_up),
        .count_down     (count_down),
        .sw_display_mode(sw_display_mode),
        .time_count     (sec),
        .o_tick         (w_tick_min)
    );

    tick_counter_watch #(
        .CURRENT_DIGIT_LOW(2'b00),
        .CURRENT_DIGIT_HIGH(2'b01),
        .TIMES(100),
        .BIT_WIDTH(MSEC_BIT_WIDTH),
        .EDIT_DISPLAY_MODE(1'b0)
    ) U_MSEC_COUNTER_WATCH (
        .clk            (clk),
        .reset          (reset),
        .i_tick         (w_tick_10msec),
        .ds_sel         (ds_sel),
        .count_up       (count_up),
        .count_down     (count_down),
        .sw_display_mode(sw_display_mode),
        .time_count     (msec),
        .o_tick         (w_tick_sec)
    );

    tick_gen_100hz_watch U_TICK_GEN_100HZ_WATCH (
        .clk   (clk),
        .reset (reset),
        .o_tick(w_tick_10msec)
    );


endmodule


module tick_counter_watch #(
    parameter CURRENT_DIGIT_LOW = 2'b00,
    parameter CURRENT_DIGIT_HIGH = 2'b01,
    parameter TIMES = 100,
    parameter BIT_WIDTH = 7,
    parameter EDIT_DISPLAY_MODE = 1'b0,
    parameter DEFAULT = 0
) (
    input                      clk,
    input                      reset,
    input                      i_tick,
    input      [          1:0] ds_sel,
    input                      count_up,
    input                      count_down,
    input                      sw_display_mode,
    output     [BIT_WIDTH-1:0] time_count,
    output reg                 o_tick
);

    reg [$clog2(TIMES)-1:0] counter_reg;
    assign time_count = counter_reg;

    wire edit_enable;
    assign edit_enable = (sw_display_mode == EDIT_DISPLAY_MODE);

    always @(posedge clk, posedge reset) begin
        if (reset) begin
            counter_reg <= DEFAULT;
            o_tick      <= 1'b0;
        end else begin
            o_tick <= 1'b0;

            //+1
            if (edit_enable && count_up && (ds_sel == CURRENT_DIGIT_LOW)) begin
                if (counter_reg == TIMES - 1) begin
                    counter_reg <= 0;
                end else begin
                    counter_reg <= counter_reg + 1;
                end
            // +10
            end else if (edit_enable && count_up && (ds_sel == CURRENT_DIGIT_HIGH)) begin
                if (TIMES == 24) begin
                    if (counter_reg >= 14) begin// 증가했을 때 24 이상이라면
                        counter_reg <= counter_reg % 10;
                    end else begin
                        counter_reg <= counter_reg + 10;
                    end
                end else begin
                    if (counter_reg >= TIMES - 10) begin
                        counter_reg <= counter_reg + 10 - TIMES;
                    end else begin
                        counter_reg <= counter_reg + 10;
                    end
                end
            // -1
            end else if (edit_enable && count_down && (ds_sel == CURRENT_DIGIT_LOW)) begin
                if (counter_reg == 0) begin
                    counter_reg <= TIMES - 1;
                end else begin
                    counter_reg <= counter_reg - 1;
                end
            // -10
            end else if (edit_enable && count_down && (ds_sel == CURRENT_DIGIT_HIGH)) begin
                if (TIMES == 24) begin
                    if (counter_reg < 10) begin
                        if (counter_reg <= 3) begin
                            counter_reg <= counter_reg + 20;
                        end else begin
                            counter_reg <= counter_reg + 10;
                        end
                    end else begin
                        counter_reg <= counter_reg - 10;
                    end
                end else begin
                    if (counter_reg < 10) begin
                        counter_reg <= counter_reg + TIMES - 10;
                    end else begin
                        counter_reg <= counter_reg - 10;
                    end
                end
                //no button: time flow
            end else if (i_tick) begin
                if (counter_reg == TIMES - 1) begin
                    counter_reg <= 0;
                    o_tick      <= 1'b1;
                end else begin
                    counter_reg <= counter_reg + 1;
                end
            end
        end
    end

endmodule

module tick_gen_100hz_watch (
    input      clk,
    input      reset,
    output reg o_tick
);

    parameter F_COUNT = 100_000_000 / 100;
    reg [$clog2(F_COUNT)-1:0] counter_reg;

    always @(posedge clk, posedge reset) begin
        if (reset) begin
            counter_reg <= 0;
            o_tick      <= 1'b0;
        end else begin
            counter_reg <= counter_reg + 1;
            if (counter_reg == F_COUNT - 1) begin
                counter_reg <= 0;
                o_tick      <= 1'b1;
            end else begin
                o_tick <= 1'b0;
            end
        end
    end
endmodule

