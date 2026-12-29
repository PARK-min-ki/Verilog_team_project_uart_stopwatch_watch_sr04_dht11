`timescale 1ns / 1ps
 
module uart_fifo_ascii (
    input         clk,
    input         reset,
    input         rx,
    input  [ 2:0] sw,               // sw[2:1]: source select, sw[0]: detail
    input  [23:0] stop_watch_data,  // {msec[6:0], sec[5:0], min[5:0], hour[4:0]}
    input  [23:0] watch_data,
    input  [ 8:0] sr04_data,        // distance (cm)
    input  [31:0] dht11_data,       // {tem_int, tem_dec, hum_int, hum_dec}
    output        tx,
    output        key_d,            // R
    output        key_a,            // L
    output        key_w,            // U
    output        key_s             // D
);
 
    wire       w_b_tick;
 
    // RX path
    wire [7:0] w_rx_data;
    wire       w_rx_done;
    wire [7:0] w_fifo_rx_pop_data;
    wire       w_fifo_rx_empty;
    wire       w_rx_valid = ~w_fifo_rx_empty;  // 1: RX FIFO has data
    wire       w_rx_pop;
    wire       w_key_q;
 
    // TX path
    wire       w_tx_push;
    wire [7:0] w_tx_push_data;
    wire [7:0] w_fifo_tx_pop_data;
    wire       w_fifo_tx_empty;
    wire       w_tx_full;
    wire       w_tx_busy;
 
    // ---------------------------------------------
    // RX: uart_rx -> FIFO_RX -> ascii_decoder
    // ---------------------------------------------
    uart_rx U_UART_RX (
        .clk    (clk),
        .reset  (reset),
        .b_tick (w_b_tick),
        .rx     (rx),
        .rx_data(w_rx_data),
        .rx_done(w_rx_done)
    );
 
    fifo U_FIFO_RX (
        .clk      (clk),
        .reset    (reset),
        .push     (w_rx_done),
        .pop      (w_rx_pop),
        .push_data(w_rx_data),
        .pop_data (w_fifo_rx_pop_data),
        .full     (),
        .empty    (w_fifo_rx_empty)
    );
 
    ascii_decoder U_ASCII_DECODER (
        .clk   (clk),
        .reset (reset),
        .enable(w_rx_valid),          // decode when FIFO has data
        .ascii (w_fifo_rx_pop_data),
        .pop   (w_rx_pop),            // pop the byte just decoded
        .key_d (key_d),
        .key_a (key_a),
        .key_w (key_w),
        .key_s (key_s),
        .key_q (w_key_q)              // status request
    );
 
    // ---------------------------------------------
    // TX: ascii_sender -> FIFO_TX -> uart_tx
    // ---------------------------------------------
    ascii_sender U_ASCII_SENDER (
        .clk            (clk),
        .reset          (reset),
        .start          (w_key_q),
        .sw             (sw),
        .full           (w_tx_full),
        .stop_watch_data(stop_watch_data),
        .watch_data     (watch_data),
        .sr04_data      (sr04_data),
        .dht11_data     (dht11_data),
        .pop            (w_tx_push),      // FIFO_TX push
        .pop_data       (w_tx_push_data), // 1 ASCII character
        .done           ()
    );
 
    fifo U_FIFO_TX (
        .clk      (clk),
        .reset    (reset),
        .push     (w_tx_push),
        .pop      (~w_tx_busy),
        .push_data(w_tx_push_data),
        .pop_data (w_fifo_tx_pop_data),
        .full     (w_tx_full),
        .empty    (w_fifo_tx_empty)
    );
 
    uart_tx U_UART_TX (
        .clk     (clk),
        .reset   (reset),
        .tx_start(~w_fifo_tx_empty),
        .tx_data (w_fifo_tx_pop_data),
        .b_tick  (w_b_tick),
        .tx      (tx),
        .tx_busy (w_tx_busy)
    );
 
    baud_tick_gen U_BAUD_TICK_GEN (
        .clk   (clk),
        .reset (reset),
        .b_tick(w_b_tick)
    );
 
endmodule

// `timescale 1ns / 1ps

// module uart_fifo_ascii (
//     input clk,
//     input reset,
//     input rx,
//     input [1:0] sw,
//     input [23:0] stop_watch_data,
//     input [23:0] watch_data,     
//     input [8:0]  sr04_data,      
//     input [31:0] dht11_data,     
//     output tx,
//     output key_d,  // R
//     output key_a,  // L
//     output key_w,  // U
//     output key_s  // D

// );

//     wire [7:0] w_rx_pop_data;
//     wire w_rx_empty, w_full;
//     wire w_rx_pop;
//     wire w_run_stop, w_clear, w_mode, w_status;
//     wire w_tx_push;
//     wire [7:0] w_tx_push_data;
//     wire w_key_q;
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


//     ascii_decoder U_ASCII_DECODER (
//         .clk   (clk),
//         .reset (reset),
//         .enable(w_fifo_rx_empty),
//         .ascii (w_fifo_rx_pop_data),
//         .key_d (key_d),   // R
//         .key_a (key_a),   // L
//         .key_w (key_w),   // U
//         .key_s (key_s),   // D 
//         .key_q (w_key_q)    //status
//     );

//     ascii_sender U_ASCII_SENDER (
//         .clk            (clk),
//         .reset          (reset),
//         .start          (w_key_q),
//         .sw             (sw[1:0]),  // sw[2:1] 소스 선택, sw[0] 세부 선택
//         .full           (w_full),  // FIFO_Tx full
//         .stop_watch_data(stop_watch_data),  // {msec[6:0], sec[5:0], min[5:0], hour[4:0]}
//         .watch_data     (watch_data     ),
//         .sr04_data      (sr04_data      ),  // distance (cm)
//         .dht11_data     (dht11_data     ),  // {tem_int, tem_dec, hum_int, hum_dec}
//         .pop            (w_tx_push),  // FIFO_Tx push 로 연결
//         .pop_data       (tx_push_data),  // ASCII 1글자
//         .done           ()   // 8글자 전송 완료 (1clk)
//     );

//     fifo U_FIFO_TX (
//         .clk      (clk),
//         .reset    (reset),
//         .push     (w_tx_push),
//         .pop      (~w_tx_busy),
//         .push_data(tx_push_data),
//         .pop_data (w_fifo_tx_pop_data),
//         .full     (w_full),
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
