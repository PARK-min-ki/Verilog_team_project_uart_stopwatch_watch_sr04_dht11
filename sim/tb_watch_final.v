`timescale 1ns / 1ps
// Compile with the supplied sources_1 RTL. Simulation top: tb_watch_uart.
module tb_watch_uart;
    reg clk = 0;
    always #5 clk = ~clk;
    reg reset = 1;
    reg [2:0] sw = 3'b011; // WATCH, hour:min
    reg rx = 1;
    wire tx;
    wire [3:0] fnd_com;
    wire [7:0] fnd_font;
    wire trigger;
    tri1 dht11_io;
    localparam integer BIT_NS = 104160; // RTL: 651 clocks * 16 * 10ns
    integer errors = 0;
    integer test_step = 0;
    reg [7:0] last_command = 0;
    reg [63:0] received_message = 0;
    reg [63:0] expected_message = 0;
    reg [7:0] received_byte;
    integer i;

    all_top dut (
        .clk(clk), .reset(reset), .sw(sw),
        .btnR(1'b0), .btnL(1'b0), .btnU(1'b0), .btnD(1'b0),
        .rx(rx), .tx(tx), .echo(1'b0), .trigger(trigger),
        .dht11_io(dht11_io), .fnd_com(fnd_com), .fnd_font(fnd_font)
    );

    // Convenient names for the waveform viewer (Watch signals only).
    wire key_a = dut.w_key_a;
    wire key_d = dut.w_key_d;
    wire key_w = dut.w_key_w;
    wire key_s = dut.w_key_s;
    wire key_q = dut.U_UART_FIFO_ASCII.w_key_q;
    wire [3:0] watch_command = dut.U_FUNCTION_4IN1.w_watch;
    wire [3:0] stopwatch_command = dut.U_FUNCTION_4IN1.w_stopwatch;
    wire [1:0] selected_digit = dut.U_FUNCTION_4IN1.U_SYSTEM.U_STOPWATCH_WATCH_FND.U_STOPWATCH_WATCH.w_ds_sel;
    wire count_up = dut.U_FUNCTION_4IN1.U_SYSTEM.U_STOPWATCH_WATCH_FND.U_STOPWATCH_WATCH.w_count_up;
    wire count_down = dut.U_FUNCTION_4IN1.U_SYSTEM.U_STOPWATCH_WATCH_FND.U_STOPWATCH_WATCH.w_count_down;
    wire [4:0] watch_hour = dut.w_hour;
    wire [5:0] watch_min = dut.w_min;
    wire [5:0] watch_sec = dut.w_sec;
    wire [6:0] watch_centisec = dut.w_msec;
    wire [1:0] sender_state = dut.U_UART_FIFO_ASCII.U_ASCII_SENDER.c_state;
    wire tx_busy = dut.U_UART_FIFO_ASCII.w_tx_busy;

    task send_uart;
        input [7:0] value;
        integer b;
        begin
            last_command = value;
            @(negedge clk); rx = 0;
            #(BIT_NS);
            for (b=0; b<8; b=b+1) begin
                rx = value[b]; #(BIT_NS);
            end
            rx = 1; #(BIT_NS);
            // Allow decoder -> system controller -> Watch datapath to settle.
            repeat (20) @(negedge clk);
        end
    endtask

    task check_watch;
        input integer hour_expected, min_expected, digit_expected;
        begin
            if (watch_hour !== hour_expected || watch_min !== min_expected ||
                selected_digit !== digit_expected) begin
                errors = errors + 1;
                $display("FAIL step %0d: hour=%0d min=%0d digit=%0d; expected %0d %0d %0d",
                    test_step,watch_hour,watch_min,selected_digit,
                    hour_expected,min_expected,digit_expected);
            end else $display("PASS step %0d: %0d:%0d digit=%0d",
                test_step,watch_hour,watch_min,selected_digit);
        end
    endtask

    task receive_uart;
        output [7:0] value;
        integer b;
        begin
            @(negedge tx);
            #(BIT_NS/2);
            if (tx !== 0) begin errors=errors+1; $display("FAIL UART start"); end
            for (b=0;b<8;b=b+1) begin
                #(BIT_NS); value[b]=tx;
            end
            #(BIT_NS);
            if (tx !== 1) begin errors=errors+1; $display("FAIL UART stop"); end
        end
    endtask

    // A Watch-mode command must never reach the Stopwatch controller.
    always @(negedge clk) begin
        if (!reset && stopwatch_command !== 4'b0000) begin
            $display("FAIL: command routed to Stopwatch");
            $fatal(1,"Unexpected Stopwatch command");
        end
    end

    initial begin
        // Vivado also writes a WDB; VCD is useful in other waveform viewers.
        $dumpfile("watch_uart.vcd");
        $dumpvars(1,tb_watch_uart);
        repeat (10) @(negedge clk);
        reset=0;
        repeat (20) @(negedge clk);
        test_step=1; check_watch(12,0,0);
        test_step=2; send_uart("w"); check_watch(12,1,0); // minute +1
        test_step=3; send_uart("a"); check_watch(12,1,1); // minute tens
        test_step=4; send_uart("w"); check_watch(12,11,1);
        test_step=5; send_uart("s"); check_watch(12,1,1);
        test_step=6; send_uart("d"); check_watch(12,1,0);
        test_step=7; send_uart("s"); check_watch(12,0,0);
        test_step=8; send_uart("d"); check_watch(12,0,3); // hour tens
        test_step=9; send_uart("w"); check_watch(22,0,3);
        test_step=10; send_uart("s"); check_watch(12,0,3);
        test_step=11; send_uart("d"); check_watch(12,0,2); // hour units
        test_step=12; send_uart("w"); check_watch(13,0,2);
        test_step=13; send_uart("s"); check_watch(12,0,2);
        test_step=14; send_uart("x"); check_watch(12,0,2); // ignored

        // Same selected digit now edits seconds, because sw[0]=0.
        test_step=15; @(negedge clk); sw=3'b010;
        send_uart("w");
        if (watch_sec !== 6'd1) begin errors=errors+1; $display("FAIL seconds +1"); end
        test_step=16; send_uart("s");
        if (watch_sec !== 6'd0) begin errors=errors+1; $display("FAIL seconds -1"); end
        check_watch(12,0,2);

        // Request hour:min; receive concurrently so the first byte is not missed.
        test_step=17; @(negedge clk); sw=3'b011;
        repeat (20) @(negedge clk);
        expected_message = "W 12:00\n";
        fork
            send_uart("q");
            begin
                for(i=0;i<8;i=i+1) begin
                    receive_uart(received_byte);
                    received_message={received_message[55:0],received_byte};
                end
            end
        join
        if (received_message !== expected_message) begin
            errors=errors+1;
            $display("FAIL response: got %h expected %h",received_message,expected_message);
        end else $display("PASS UART response: W 12:00 + LF");
        check_watch(12,0,2);
        if (errors==0) $display("RESULT: PASS - Watch UART tests completed");
        else $fatal(1,"RESULT: FAIL - %0d errors",errors);
        #1000; $finish;
    end
    initial begin
        #100_000_000;
        $fatal(1,"FAIL: 100ms simulation timeout");
    end
endmodule