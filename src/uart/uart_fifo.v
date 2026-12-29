`timescale 1ns / 1ps

// module uart_fifo (
//     input clk,
//     input reset,
//     input rx,
//     input fifo_rx_pop,
//     input tx_push, // from sender
//     input [7:0] tx_push_data, // from sender
//     output tx,
//     output [7:0] rx_pop_data,
//     output rx_empty
// );

//     wire w_b_tick;
//     wire w_rx_done, w_fifo_rx_empty, w_fifo_tx_empty, w_tx_busy;
//     wire [7:0] w_rx_data, w_fifo_tx_pop_data, w_fifo_rx_pop_data;

//     assign rx_empty = ~w_fifo_rx_empty;
//     assign rx_pop_data = w_fifo_rx_pop_data;

//     uart_rx U_UART_RX (
//         .clk    (clk),
//         .reset  (reset),
//         .b_tick (w_b_tick),
//         .rx     (rx),
//         .rx_data(w_rx_data),
//         .rx_done(w_rx_done)
//     );

//     fifo U_FIFO_RX (
//         .clk      (clk),
//         .reset    (reset),
//         .push     (w_rx_done),
//         .pop      (fifo_rx_pop),
//         .push_data(w_rx_data),
//         .pop_data (w_fifo_rx_pop_data),
//         .full     (),
//         .empty    (w_fifo_rx_empty)
//     );

//     fifo U_FIFO_TX (
//         .clk      (clk),
//         .reset    (reset),
//         .push     (tx_push),
//         .pop      (~w_tx_busy),
//         .push_data(tx_push_data),
//         .pop_data (w_fifo_tx_pop_data),
//         .full     (),
//         .empty    (w_fifo_tx_empty)
//     );

//     uart_tx U_UART_TX (
//         .clk     (clk),
//         .reset   (reset),
//         .tx_start(~w_fifo_tx_empty),
//         .tx_data (w_fifo_tx_pop_data),
//         .b_tick  (w_b_tick),
//         .tx      (tx),
//         .tx_busy (w_tx_busy)
//     );


//     baud_tick_gen U_BAUD_TICK_GEN (
//         .clk   (clk),
//         .reset (reset),
//         .b_tick(w_b_tick)
//     );

// endmodule

module baud_tick_gen (
    input clk,
    input reset,
    output reg b_tick
);

    //100Mhz -> 9600hz -> x16
    parameter F_COUNT = 100_000_000 / (9600 * 16);
    reg [$clog2(F_COUNT)-1:0] counter_reg;

    always @(posedge clk, posedge reset) begin
        if (reset) begin
            counter_reg <= 0;
            b_tick      <= 1'b0;
        end else begin
            counter_reg <= counter_reg + 1;
            if (counter_reg == F_COUNT - 1) begin
                counter_reg <= 0;
                b_tick      <= 1'b1;
            end else begin
                b_tick <= 1'b0;
            end
        end
    end
endmodule
