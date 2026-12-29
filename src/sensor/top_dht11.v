`timescale 1ns / 1ps

module top_dht11 (
    input         clk,
    input         reset,
    input         btnR,
    // output [3:0] fnd_com,
    // output [7:0] fnd_font,
    output        valid,
    output [15:0] humidity,
    output [15:0] temperature,
    inout         dht11_io
);

    wire w_us_tick;

    tick_gen_us U_TICK_US (
        .clk    (clk),
        .reset  (reset),
        // .enable (1'b1),
        .clear  (1'b0),
        .us_tick(w_us_tick)
    );


    dht11_controller U_DHT11_CNTL (
        .clk        (clk),
        .reset      (reset),
        .dht11_start(btnR),         // start trigger
        .us_tick    (w_us_tick),
        .valid      (valid),        // checksum ok
        .humidity   (humidity),
        .temperature(temperature),
        .dht11_io   (dht11_io)      // sensor communication
    );



endmodule


module dht11_controller (
    input         clk,
    input         reset,
    input         dht11_start,  // start trigger
    input         us_tick,
    output        valid,        // checksum ok
    output [15:0] humidity,
    output [15:0] temperature,
    inout         dht11_io      // sensor communication
);

    localparam IDLE = 0, START = 1, WAIT = 2, SYNC_L = 3, SYNC_H = 4,
               DATA_SYNC = 5, BIT = 6, BIT_DEC = 7, STOP = 8;

    reg [3:0] c_state, n_state;
    reg dht11_io_control_reg, dht11_io_control_next;
    reg dht11_io_reg, dht11_io_next;
    reg [$clog2(19_000)-1:0] tick_cnt_reg, tick_cnt_next;
    reg [$clog2(40)-1:0] bit_cnt_reg, bit_cnt_next;
    reg [39:0] data_reg, data_next;

    //syncronizer(2-FF)
    reg [1:0] dht11_sync;
    wire dht11_in = dht11_sync[1];

    //checksum
    wire [7:0] checksum = data_reg[39:32] + data_reg[31:24] + data_reg[23:16] + data_reg[15:8];

    reg [15:0] humidity_reg, humidity_next;
    reg [15:0] temperature_reg, temperature_next;
    reg valid_reg, valid_next;

    assign humidity    = humidity_reg;
    assign temperature = temperature_reg;
    assign valid       = valid_reg;

    assign dht11_io    = (dht11_io_control_reg) ? dht11_io_reg : 1'bz;

    always @(posedge clk, posedge reset) begin
        if (reset) begin
            c_state              <= IDLE;
            dht11_io_control_reg <= 1'b1;
            dht11_io_reg         <= 1'b1;
            tick_cnt_reg         <= 1'b0;
            dht11_sync           <= 2'b11;
            bit_cnt_reg          <= 0;
            data_reg             <= 0;
            humidity_reg         <= 0;
            temperature_reg      <= 0;
            valid_reg            <= 1'b0;
        end else begin
            c_state              <= n_state;
            dht11_io_control_reg <= dht11_io_control_next;
            dht11_io_reg         <= dht11_io_next;
            tick_cnt_reg         <= tick_cnt_next;
            dht11_sync           <= {dht11_sync[0], dht11_io};
            bit_cnt_reg          <= bit_cnt_next;
            data_reg             <= data_next;
            humidity_reg         <= humidity_next;
            temperature_reg      <= temperature_next;
            valid_reg            <= valid_next;
        end
    end

    always @(*) begin
        n_state               = c_state;
        dht11_io_control_next = dht11_io_control_reg;
        dht11_io_next         = dht11_io_reg;
        tick_cnt_next         = tick_cnt_reg;
        bit_cnt_next          = bit_cnt_reg;
        data_next             = data_reg;
        humidity_next         = humidity_reg;
        temperature_next      = temperature_reg;
        valid_next            = valid_reg;

        case (c_state)
            IDLE: begin
                dht11_io_next         = 1'b1;
                dht11_io_control_next = 1'b1;
                if (dht11_start) begin
                    tick_cnt_next = 0;
                    bit_cnt_next  = 0;
                    data_next     = 0;
                    valid_next    = 1'b0;
                    n_state       = START;
                end
            end
            START: begin
                dht11_io_next         = 1'b0;
                dht11_io_control_next = 1'b1;
                if (us_tick) begin
                    if (tick_cnt_reg == 19_000 - 1) begin  // 19ms
                        tick_cnt_next = 0;
                        n_state = WAIT;
                    end else begin
                        tick_cnt_next = tick_cnt_reg + 1;
                    end
                end
            end
            // WAIT: begin
            //     dht11_io_next = 1'b1;
            //     if (us_tick) begin
            //         if (tick_cnt_reg == 30 - 1) begin  // 30us
            //             tick_cnt_next = 0;
            //             //change io output to high impedence
            //             dht11_io_control_next = 1'b0;
            //             n_state = SYNC_L;
            //         end else begin
            //             tick_cnt_next = tick_cnt_reg + 1;
            //         end
            //     end
            // end
            WAIT: begin
                dht11_io_control_next = 1'b0;  // fpga -> sensor: 1'bz
                if (us_tick) begin
                    tick_cnt_next = tick_cnt_reg + 1;
                    // low detect
                    if ((tick_cnt_reg >= 10) && (dht11_in == 1'b0)) begin
                        tick_cnt_next = 0;
                        n_state       = SYNC_L;
                    end else if (tick_cnt_reg == 100 - 1) begin  //timeout
                        tick_cnt_next = 0;
                        n_state       = IDLE;
                    end
                end
            end
            SYNC_L: begin
                dht11_io_control_next = 1'b0;  // fpga -> sensor: 1'bz
                if (us_tick) begin
                    tick_cnt_next = tick_cnt_reg + 1;
                    if (dht11_in == 1'b1) begin  // 80us
                        tick_cnt_next = 0;
                        n_state       = SYNC_H;
                    end else if (tick_cnt_reg == 100 - 1) begin  //timeout
                        tick_cnt_next = 0;
                        n_state       = IDLE;
                    end
                end
            end
            SYNC_H: begin
                dht11_io_control_next = 1'b0;  // fpga -> sensor: 1'bz
                if (us_tick) begin
                    tick_cnt_next = tick_cnt_reg + 1;
                    if (dht11_in == 1'b0) begin  //80us
                        tick_cnt_next = 0;
                        n_state       = DATA_SYNC;
                    end else if (tick_cnt_reg == 100 - 1) begin  //timeout
                        tick_cnt_next = 0;
                        n_state       = IDLE;
                    end
                end
            end
            DATA_SYNC: begin
                dht11_io_control_next = 1'b0;  // fpga -> sensor: 1'bz
                if (us_tick) begin
                    tick_cnt_next = tick_cnt_reg + 1;
                    if (dht11_in == 1'b1) begin  // 50us
                        tick_cnt_next = 0;
                        n_state       = BIT;
                    end else if (tick_cnt_reg == 100 - 1) begin  //timeout
                        tick_cnt_next = 0;
                        n_state       = IDLE;
                    end
                end
            end
            BIT: begin
                dht11_io_control_next = 1'b0;  // fpga -> sensor: 1'bz
                if (us_tick) begin
                    tick_cnt_next = tick_cnt_reg + 1;  // High length count
                    if (dht11_in == 1'b0) begin  // High complete
                        n_state = BIT_DEC;  // tick_cnt save
                    end else if (tick_cnt_reg == 100 - 1) begin  //timeout
                        tick_cnt_next = 0;
                        n_state       = IDLE;
                    end
                end
            end
            BIT_DEC: begin
                dht11_io_control_next = 1'b0;  // fpga -> sensor: 1'bz
                tick_cnt_next = 0;

                // 0/1 decision (MSB first)
                if (tick_cnt_reg > 50) data_next = {data_reg[38:0], 1'b1};
                else data_next = {data_reg[38:0], 1'b0};

                // 40bit complete check
                if (bit_cnt_reg == 40 - 1) begin
                    n_state = STOP;
                end else begin
                    bit_cnt_next = bit_cnt_reg + 1;
                    n_state      = DATA_SYNC;
                end
            end
            // STOP: begin
            //     if (us_tick) begin
            //         if (tick_cnt_reg == 60 - 1) begin  // 60us
            //             tick_cnt_next = 0;
            //             //change io output to enable
            //             dht11_io_control_next = 1'b1;
            //             n_state = IDLE;
            //         end else begin
            //             tick_cnt_next = tick_cnt_reg + 1;
            //         end
            //     end
            // end
            STOP: begin
                dht11_io_control_next = 1'b0;  // fpga -> sensor: 1'bz
                if (us_tick) begin
                    tick_cnt_next = tick_cnt_reg + 1;
                    if (dht11_in == 1'b1) begin  // sensor -> fpga : none(data receive complete)
                        tick_cnt_next = 0;
                        valid_next    = (checksum == data_reg[7:0]);
                        if (checksum == data_reg[7:0]) begin    // checksum complete
                            humidity_next    = data_reg[39:24];
                            temperature_next = data_reg[23:8];
                        end
                        n_state = IDLE;
                    end else if (tick_cnt_reg == 100 - 1) begin  //timeout
                        tick_cnt_next = 0;
                        n_state       = IDLE;
                    end
                end
            end
        endcase
    end


endmodule

