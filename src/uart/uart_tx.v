`timescale 1ns / 1ps

module uart_tx (
    input        clk,
    input        reset,
    input        tx_start,
    input  [7:0] tx_data,
    input        b_tick,
    output       tx,
    output       tx_busy
);

    localparam [1:0] IDLE = 0, START = 1, DATA = 2, STOP = 3;

    reg [1:0] c_state, n_state;
    reg [2:0] bit_cnt, bit_cnt_next;
    reg [3:0] b_tick_cnt, b_tick_cnt_next;
    reg [7:0] data_reg, data_next;
    reg tx_reg, tx_next;
    reg tx_busy_reg, tx_busy_next;

    assign tx = tx_reg;
    assign tx_busy = tx_busy_reg;

    //state register
    always @(posedge clk, posedge reset) begin
        if (reset) begin
            c_state     <= IDLE;
            bit_cnt     <= 3'b000;
            b_tick_cnt  <= 0;
            data_reg    <= 8'h0;
            tx_reg      <= 1'b1;
            tx_busy_reg <= 1'b0;
        end else begin
            c_state     <= n_state;
            bit_cnt     <= bit_cnt_next;
            b_tick_cnt  <= b_tick_cnt_next;
            data_reg    <= data_next;
            tx_reg      <= tx_next;
            tx_busy_reg <= tx_busy_next;
        end
    end

    //next, output
    always @(*) begin
        n_state         = c_state;
        bit_cnt_next    = bit_cnt;
        b_tick_cnt_next = b_tick_cnt;
        data_next       = data_reg;
        tx_next         = tx_reg;
        tx_busy_next    = tx_busy_reg;
        case (c_state)
            IDLE: begin
                tx_next = 1'b1;
                if (tx_start) begin
                    bit_cnt_next    = 3'b0;
                    b_tick_cnt_next = 0;
                    data_next       = tx_data;
                    tx_busy_next    = 1'b1;
                    n_state         = START;
                end
            end
            START: begin
                tx_next = 1'b0;
                if (b_tick) begin
                    if (b_tick_cnt == 15) begin
                        b_tick_cnt_next = 0;
                        n_state = DATA;
                    end else begin
                        b_tick_cnt_next = b_tick_cnt + 1;
                    end
                end
            end
            DATA: begin
                tx_next = data_reg[0];  //LSB check
                if (b_tick) begin
                    if (b_tick_cnt == 15) begin
                        b_tick_cnt_next = 0;
                        if (bit_cnt == 7) begin
                            n_state = STOP;
                        end else begin
                            data_next = {
                                1'b0, data_reg[7:1]
                            };  // right shift, LSB is moved to tx
                            bit_cnt_next = bit_cnt + 1;
                        end
                    end else begin
                        b_tick_cnt_next = b_tick_cnt + 1;
                    end
                end
            end
            STOP: begin
                tx_next = 1'b1;
                if (b_tick) begin
                    if (b_tick_cnt == 15) begin
                        tx_busy_next = 1'b0;
                        n_state = IDLE;
                    end else begin
                        b_tick_cnt_next = b_tick_cnt + 1;
                    end
                end
            end
        endcase
    end

endmodule
