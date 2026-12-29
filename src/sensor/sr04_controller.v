`timescale 1ns / 1ps

// module top_sr04 (
//     input clk,
//     input reset,
//     input btnR,
//     input echo,
//     output trig,
//     output [3:0] fnd_com,
//     output [7:0] fnd_font
//     // output sr04_busy,
//     // output sr04_done,
//     // output [9:0] distance
// );

//     wire w_tick, w_enable, w_clear, w_echo;
//     wire w_sr04_start;
//     wire [9:0] w_distance;


//     btn_debouncer U_BD (
//         .clk  (clk),
//         .reset(reset),
//         .i_btn(btnR),
//         .o_btn(w_sr04_start)
//     );

//     sr04_controller U_SR04_CONTROLLER (
//         .clk       (clk),
//         .reset     (reset),
//         .tick      (w_tick),
//         .echo      (w_echo),
//         .sr04_start(w_sr04_start),
//         .trig      (trig),
//         // .sr04_busy (sr04_busy),
//         // .sr04_done (sr04_done),
//         .enable    (w_enable),
//         .clear     (w_clear),
//         .distance  (w_distance)
//     );

//     fnd_controller U_FND_CONTROLLER (
//         .clk     (clk),
//         .reset   (reset),
//         .fnd_data({4'b0000, w_distance}),
//         .fnd_com (fnd_com),
//         .fnd_font(fnd_font)
//     );

//     tick_gen_us U_TICK_GEN_US (
//         .clk   (clk),
//         .reset (reset),
//         .enable(w_enable),
//         .clear (w_clear),
//         .tick  (w_tick)
//     );

//     two_FF_sync U_TWO_FF_SYNC (
//         .clk  (clk),
//         .reset(reset),
//         .d    (echo),
//         .q    (w_echo)
//     );

// endmodule

// module sr04_controller (
//     input clk,
//     input reset,
//     input tick,
//     input echo,
//     input sr04_start,
//     output trig,
//     output enable,
//     output clear,
//     // output sr04_busy,
//     // output sr04_done,
//     output [9:0] distance
// );

//     localparam [2:0] IDLE = 3'b000, START = 3'b001, WAIT = 3'b010,
//                      DISTANCE = 3'b011, STOP = 3'b100;

//     reg [2:0] c_state, n_state;
//     reg sr04_busy_reg, sr04_busy_next;
//     reg sr04_done_reg, sr04_done_next;
//     reg trig_reg, trig_next;
//     reg [5:0] sub_cnt, sub_cnt_next;
//     reg [15:0] tick_cnt, tick_cnt_next;
//     reg [9:0] dist_reg, dist_next;

//     //intergrated logic analyzer
//     //probing trig, echo, fsm c_state
//     ila_1 U_ILA (
//         .clk   (clk),
//         .probe0(trig),
//         .probe1(echo),
//         .probe2(c_state)
//     );

//     assign sr04_busy = sr04_busy_reg;
//     assign sr04_done = sr04_done_reg;
//     assign trig = trig_reg;
//     assign distance = dist_reg;

//     assign enable = (c_state != IDLE);
//     assign clear  = (c_state == IDLE);

//     //state register
//     always @(posedge clk, posedge reset) begin
//         if (reset) begin
//             c_state <= IDLE;
//             sr04_busy_reg <= 1'b0;
//             sr04_done_reg <= 1'b0;
//             trig_reg <= 1'b0;
//             sub_cnt <= 0;
//             tick_cnt <= 0;
//             dist_reg <= 0;
//         end else begin
//             c_state <= n_state;
//             sr04_busy_reg <= sr04_busy_next;
//             sr04_done_reg <= sr04_done_next;
//             trig_reg <= trig_next;
//             sub_cnt <= sub_cnt_next;
//             tick_cnt <= tick_cnt_next;
//             dist_reg <= dist_next;
//         end
//     end

//     //next, output
//     always @(*) begin
//         n_state = c_state;
//         sr04_busy_next = sr04_busy_reg;
//         sr04_done_next = 1'b0;
//         trig_next = trig_reg;
//         sub_cnt_next = sub_cnt;
//         tick_cnt_next = tick_cnt;
//         dist_next = dist_reg;

//         case (c_state)
//             IDLE: begin
//                 trig_next = 1'b0;
//                 if (sr04_start) begin
//                     tick_cnt_next = 0;
//                     //dist_next = 0;
//                     sr04_busy_next = 1'b1;
//                     n_state = START;
//                 end
//             end
//             START: begin
//                 trig_next = 1'b1;
//                 if (tick) begin
//                     if (tick_cnt == 10) begin
//                         tick_cnt_next = 0;
//                         n_state = WAIT;
//                     end else begin
//                         tick_cnt_next = tick_cnt + 1;
//                     end
//                 end
//             end
//             WAIT: begin
//                 trig_next = 0;
//                 if (echo & tick) begin
//                     sub_cnt_next = 0;
//                     tick_cnt_next = 0;
//                     n_state = DISTANCE;
//                 end
//             end
//             DISTANCE: begin
//                 if (tick) begin
//                     if (!echo) begin
//                         dist_next = tick_cnt[9:0];
//                         tick_cnt_next = 0;
//                         sr04_done_next = 1'b1;
//                         n_state = STOP;
//                     end else if (sub_cnt == 57) begin  // us tick * 58
//                         sub_cnt_next = 0;
//                         if (tick_cnt >= 620) begin  // >36ms echo
//                             dist_next      = 400;
//                             tick_cnt_next  = 0;
//                             sr04_done_next = 1'b1;
//                             n_state        = STOP;
//                         end else begin
//                             tick_cnt_next = tick_cnt + 1;
//                         end
//                     end else begin
//                         sub_cnt_next = sub_cnt + 1;
//                     end
//                 end
//             end
//             STOP: begin
//                 if (tick) begin
//                     if (tick_cnt >= 10_000) begin
//                         sr04_busy_next = 1'b0;
//                         n_state = IDLE;
//                     end else begin
//                         tick_cnt_next = tick_cnt + 1;
//                     end
//                 end
//             end
//         endcase
//     end
// endmodule

module top_sr04 (
    input        clk,
    input        reset,
    input        echo,
    input        btnR,
    output       trigger,
    // output [7:0] fnd_font,
    // output [3:0] fnd_com
    output [8:0] distance
);
    wire w_us_tick, w_clear;
    // wire w_enable;
    // wire [8:0] w_distance;


    sro4_controller U_SRO4_CNTL (
        .clk     (clk),
        .reset   (reset),
        .echo    (echo),
        .start   (btnR),
        .us_tick (w_us_tick),
        .trigger (trigger),
        .distance(distance),
        // .enable   (w_enable),
        .clear   (w_clear)
    );

    tick_gen_us U_TICK_GEN_US (
        .clk    (clk),
        .reset  (reset),
        // .enable (w_enable),
        .clear  (w_clear),
        .us_tick(w_us_tick)
    );

endmodule


module sro4_controller (
    input clk,
    input reset,
    input echo,
    input start,
    input us_tick,
    output trigger,
    output [8:0] distance,
    // output reg enable,   
    output reg clear
);
    localparam IDLE = 0, START = 1, WAIT = 2, DISTANCE = 3, STOP = 4;
    reg [2:0] c_state, n_state;
    reg [15:0] us_tick_cnt_reg, us_tick_cnt_next;
    reg [8:0] distance_reg, distance_next;
    reg trigger_reg, trigger_next;

    reg [5:0] sub_cnt_reg, sub_cnt_next;  // 0~57
    reg [9:0] cm_cnt_reg, cm_cnt_next;

    //Integrated Logic Analyer
    //probing trig, echo, fsm c_state
    // ila_0 U_ILA (
    //     .clk(clk),
    //     .probe0(trigger),
    //     .probe1(echo),
    //     .probe2(c_state)
    // );


    assign distance = distance_reg;
    assign trigger  = trigger_reg;

    always @(posedge clk, posedge reset) begin
        if (reset) begin
            c_state         <= IDLE;
            us_tick_cnt_reg <= 0;
            distance_reg    <= 0;
            trigger_reg     <= 0;
            sub_cnt_reg     <= 0;
            cm_cnt_reg      <= 0;
        end else begin
            c_state         <= n_state;
            us_tick_cnt_reg <= us_tick_cnt_next;
            distance_reg    <= distance_next;
            trigger_reg     <= trigger_next;
            sub_cnt_reg     <= sub_cnt_next;
            cm_cnt_reg      <= cm_cnt_next;
        end
    end

    reg echo_meta;
    reg echo_sync;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            echo_meta <= 1'b0;
            echo_sync <= 1'b0;
        end else begin
            echo_meta <= echo;
            echo_sync <= echo_meta;
        end
    end

    always @(*) begin
        n_state          = c_state;
        us_tick_cnt_next = us_tick_cnt_reg;
        distance_next    = distance_reg;
        trigger_next     = trigger_reg;
        clear            = 0;
        sub_cnt_next     = sub_cnt_reg;
        cm_cnt_next      = cm_cnt_reg;
        case (c_state)
            IDLE: begin
                clear = 1'b1;
                // enable = 0;
                trigger_next = 0;
                if (start) begin
                    us_tick_cnt_next = 0;
                    distance_next = 0;
                    n_state = START;
                end
            end

            START: begin
                clear = 0;
                // enable = 1'b1;
                trigger_next = 1'b1;
                if (us_tick) begin
                    if (us_tick_cnt_reg == 11) begin
                        n_state = WAIT;
                        trigger_next = 0;
                    end else begin
                        us_tick_cnt_next = us_tick_cnt_reg + 1;
                    end
                end
            end

            WAIT: begin
                if (echo_sync & us_tick) begin
                    us_tick_cnt_next = 0;
                    sub_cnt_next     = 0;
                    cm_cnt_next      = 0;
                    n_state          = DISTANCE;
                end
            end

            DISTANCE: begin
                if (us_tick) begin
                    if (!echo_sync) begin
                        distance_next    = (cm_cnt_reg >= 400) ? 400 : cm_cnt_reg[8:0];
                        us_tick_cnt_next = 0;
                        n_state = STOP;
                    end else if (us_tick_cnt_reg >= 36000 - 1) begin
                        distance_next    = 400;
                        us_tick_cnt_next = 0;
                        n_state          = STOP;
                    end else begin
                        us_tick_cnt_next = us_tick_cnt_reg + 1;
                        if (sub_cnt_reg == 58 - 1) begin 
                            sub_cnt_next = 0;
                            cm_cnt_next  = cm_cnt_reg + 1;
                        end else begin
                            sub_cnt_next = sub_cnt_reg + 1;
                        end
                    end
                end
            end

            STOP: begin
                if (us_tick) begin
                    if (us_tick_cnt_reg >= 10_000) begin
                        n_state = IDLE;
                    end else begin
                        us_tick_cnt_next = us_tick_cnt_reg + 1;
                    end
                end
            end
            default: begin
                n_state = IDLE;
            end
        endcase
    end

endmodule

module tick_gen_us (
    input clk,
    input reset,
    // input enable,
    input clear,
    output reg us_tick
);

    //100Mhz -> 1us
    parameter F_COUNT = 100;  // 1us / 10ns = 100
    reg [$clog2(F_COUNT)-1:0] counter_reg;

    always @(posedge clk, posedge reset) begin
        if (reset) begin
            counter_reg <= 0;
            us_tick     <= 1'b0;
        end else if (clear) begin
            counter_reg <= 0;
            us_tick     <= 1'b0;
        end else if (counter_reg == F_COUNT - 1) begin
            counter_reg <= 0;
            us_tick     <= 1'b1;
        end else begin
            counter_reg <= counter_reg + 1;
            us_tick     <= 1'b0;
        end
    end
endmodule
