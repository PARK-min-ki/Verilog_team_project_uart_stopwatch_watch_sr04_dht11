`timescale 1ns / 1ps

module watch_control_unit (
    input clk,
    input reset,
    input btn_L,
    input btn_R,
    input btn_U,
    input btn_D,
    input sw_display_mode,
    output reg btn_move_left,
    output reg btn_move_right,
    output reg btn_up,
    output reg btn_down,
    output [1:0] ds_sel
);

    parameter MIN_MSEC_ds1  = 2'b00, MIN_MSEC_ds10 = 2'b01, HOUR_SEC_ds1  = 2'b10, HOUR_SEC_ds10 = 2'b11;


    reg [1:0] c_ds_state, n_ds_state;
    assign ds_sel = c_ds_state;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            c_ds_state <= MIN_MSEC_ds1;
        end
        else begin
            c_ds_state <= n_ds_state;
        end
    end

    // Next State / Output Logic
    always @(*) begin
        n_ds_state = c_ds_state;
        btn_move_left  = 1'b0;
        btn_move_right = 1'b0;
        btn_up         = 1'b0;
        btn_down       = 1'b0;

        case (c_ds_state)

            MIN_MSEC_ds1: begin
                if (btn_L) begin
                    n_ds_state = MIN_MSEC_ds10;
                    btn_move_left = 1'b1;
                end
                else if (btn_R) begin
                    n_ds_state = HOUR_SEC_ds10;
                    btn_move_right = 1'b1;
                end
                else if (btn_U) begin
                    btn_up = 1'b1;
                end
                else if (btn_D) begin
                    btn_down = 1'b1;
                end
            end

            MIN_MSEC_ds10: begin
                if (btn_L) begin
                    n_ds_state = HOUR_SEC_ds1;
                    btn_move_left = 1'b1;
                end
                else if (btn_R) begin
                    n_ds_state = MIN_MSEC_ds1;
                    btn_move_right = 1'b1;
                end
                else if (btn_U) begin
                    btn_up = 1'b1;
                end
                else if (btn_D) begin
                    btn_down = 1'b1;
                end
            end

            HOUR_SEC_ds1: begin
                if (btn_L) begin
                    n_ds_state = HOUR_SEC_ds10;
                    btn_move_left = 1'b1;
                end
                else if (btn_R) begin
                    n_ds_state = MIN_MSEC_ds10;
                    btn_move_right = 1'b1;
                end
                else if (btn_U) begin
                    btn_up = 1'b1;
                end
                else if (btn_D) begin
                    btn_down = 1'b1;
                end
            end

            HOUR_SEC_ds10: begin
                if (btn_L) begin
                    n_ds_state = MIN_MSEC_ds1;
                    btn_move_left = 1'b1;
                end
                else if (btn_R) begin
                    n_ds_state = HOUR_SEC_ds1;
                    btn_move_right = 1'b1;
                end
                else if (btn_U) begin
                    btn_up = 1'b1;
                end
                else if (btn_D) begin
                    btn_down = 1'b1;
                end
            end

            default: begin
                n_ds_state = MIN_MSEC_ds1;
            end

        endcase
    end

endmodule 