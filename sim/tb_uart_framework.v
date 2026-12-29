`timescale 1ns / 1ps

// =====================================================================
//  tb_uart_framework_dht11_test
//  - DUT : all_top (UART + FIFO + stopwatch/watch + SR04 + DHT11)
//  - Scenario
//    1) sw = 3'b110 (sw[2:1]=11 : DHT11 mode, sw[0]=0 : show temperature)
//    2) Send 'd' from PC -> FPGA (rx)  => key_d => start DHT11 measurement
//       DHT11 sensor model responds with humidity 50.0%, temperature 25.0C
//    3) Check measurement result (temperature/humidity)
//    4) Send 'q' (sw[0]=0) => check "T 25.0C\n" output on FPGA tx
//    5) Set sw[0]=1, then send 'q' => check "H 50.0%\n" output on FPGA tx
//  * Buttons (btnR/L/U/D) are not used (always 0)
// =====================================================================
module tb_uart_framework_dht11_test ();

    // -----------------------------------------------------------------
    // UART 9600 bps : 1bit = 100_000_000 / 9600 * 10 ns = 104_160 ns
    // (baud_tick_gen : F_COUNT = 651, x16 => same as 104_160 ns)
    // -----------------------------------------------------------------
    parameter BAUD_BIT_PERIOD = 100_000_000 / 9600 * 10;

    // DHT11 sensor model data : humidity 50.0%, temperature 25.0C
    localparam [7:0] HUM_INT  = 8'd50;
    localparam [7:0] HUM_DEC  = 8'd0;
    localparam [7:0] TEMP_INT = 8'd25;
    localparam [7:0] TEMP_DEC = 8'd0;
    localparam [7:0] CHECKSUM = HUM_INT + HUM_DEC + TEMP_INT + TEMP_DEC;
    localparam [39:0] SENSOR_DATA = {HUM_INT, HUM_DEC, TEMP_INT, TEMP_DEC, CHECKSUM};

    // DHT11 timing (ns)
    localparam RESP_DELAY = 30_000;  // 20~40us
    localparam RESP_LOW   = 80_000;  // 80us
    localparam RESP_HIGH  = 80_000;  // 80us
    localparam BIT_LOW    = 50_000;  // 50us
    localparam BIT0_HIGH  = 27_000;  // 26~28us
    localparam BIT1_HIGH  = 70_000;  // 70us
    localparam END_LOW    = 50_000;  // 50us

    // -----------------------------------------------------------------
    // signals
    // -----------------------------------------------------------------
    reg        clk, reset;
    reg  [2:0] sw;
    reg        btnR, btnL, btnU, btnD;
    reg        rx;            // PC -> FPGA
    wire       tx;            // FPGA -> PC
    wire       echo = 1'b0;   // SR04 not used
    wire       trigger;
    wire       dht11_io;
    wire [3:0] fnd_com;
    wire [7:0] fnd_font;

    // DHT11 open-drain : sensor only drives Low, otherwise pulled High by pull-up
    reg sensor_pull_low;
    assign dht11_io = sensor_pull_low ? 1'b0 : 1'bz;
    pullup (dht11_io);

    reg        sensor_done;
    reg  [7:0] rx_byte;
    reg  [8*8-1:0] rx_msg;     // received string, 8 chars
    integer    err_cnt;

    // -----------------------------------------------------------------
    // DUT
    // -----------------------------------------------------------------
    all_top DUT (
        .clk     (clk),
        .reset   (reset),
        .sw      (sw),
        .btnR    (btnR),
        .btnL    (btnL),
        .btnU    (btnU),
        .btnD    (btnD),
        .rx      (rx),
        .tx      (tx),
        .echo    (echo),
        .trigger (trigger),
        .dht11_io(dht11_io),
        .fnd_com (fnd_com),
        .fnd_font(fnd_font)
    );

    // for observing internal signals (hierarchical reference)
    wire [15:0] w_temperature = DUT.w_temperature;
    wire [15:0] w_humidity    = DUT.w_humidity;
    wire        w_dht_valid   = DUT.U_FUNCTION_4IN1.U_SYSTEM.U_SENSOR_FND.w_dht_valid;
    wire        w_key_d       = DUT.w_key_d;
    wire        w_key_q       = DUT.U_UART_FIFO_ASCII.w_key_q;

    // 100MHz clock
    always #5 clk = ~clk;

    // -----------------------------------------------------------------
    // task : PC -> FPGA UART send 1 byte (drive rx line)
    // -----------------------------------------------------------------
    task send_uart(input [7:0] send_data);
        integer i;
        begin
            $display("[%t] PC  -> FPGA : '%c' (0x%02h)", $time, send_data, send_data);
            rx = 1'b0;                      // start bit
            #(BAUD_BIT_PERIOD);
            for (i = 0; i < 8; i = i + 1) begin
                rx = send_data[i];          // LSB first
                #(BAUD_BIT_PERIOD);
            end
            rx = 1'b1;                      // stop bit
            #(BAUD_BIT_PERIOD);
        end
    endtask

    // -----------------------------------------------------------------
    // task : FPGA -> PC UART receive 1 byte (sample tx line)
    // -----------------------------------------------------------------
    task receive_uart(output [7:0] data);
        integer i;
        begin
            @(negedge tx);                  // detect start bit
            #(BAUD_BIT_PERIOD / 2);         // middle of bit
            if (tx !== 1'b0) $display("[%t] ERROR : start bit", $time);
            for (i = 0; i < 8; i = i + 1) begin
                #(BAUD_BIT_PERIOD);
                data[i] = tx;
            end
            #(BAUD_BIT_PERIOD);
            if (tx !== 1'b1) $display("[%t] ERROR : stop bit", $time);
        end
    endtask

    // -----------------------------------------------------------------
    // task : receive 8-char message and compare with expected value
    // -----------------------------------------------------------------
    task receive_msg(input [8*8-1:0] expect_msg);
        integer k;
        begin
            rx_msg = 0;
            for (k = 0; k < 8; k = k + 1) begin
                receive_uart(rx_byte);
                rx_msg = {rx_msg[55:0], rx_byte};
                if (rx_byte == 8'h0A)
                    $display("[%t] FPGA -> PC  : '\\n' (0x0A)", $time);
                else
                    $display("[%t] FPGA -> PC  : '%c' (0x%02h)", $time, rx_byte, rx_byte);
            end
            if (rx_msg == expect_msg) begin
                $display("    => received string \"%s\" : PASS", rx_msg[63:8]);
            end else begin
                $display("    => received string \"%s\" (expect \"%s\") : FAIL",
                         rx_msg[63:8], expect_msg[63:8]);
                err_cnt = err_cnt + 1;
            end
        end
    endtask

    // -----------------------------------------------------------------
    // task : DHT11 sensor model (responds with 40 bits on start signal)
    // -----------------------------------------------------------------
    task dht11_sensor;
        integer i;
        time    t_fall, t_rise;
        begin
            @(negedge dht11_io);
            t_fall = $time;
            @(posedge dht11_io);
            t_rise = $time;
            $display("[%t] SENSOR : start low = %0d us", $time, (t_rise - t_fall) / 1000);
            if ((t_rise - t_fall) < 18_000_000)
                $display("[%t] ERROR  : start low < 18ms", $time);

            #(RESP_DELAY);
            sensor_pull_low = 1'b1;  #(RESP_LOW);
            sensor_pull_low = 1'b0;  #(RESP_HIGH);

            for (i = 39; i >= 0; i = i - 1) begin
                sensor_pull_low = 1'b1;
                #(BIT_LOW);
                sensor_pull_low = 1'b0;
                if (SENSOR_DATA[i]) #(BIT1_HIGH);
                else                #(BIT0_HIGH);
            end

            sensor_pull_low = 1'b1;  #(END_LOW);
            sensor_pull_low = 1'b0;
            $display("[%t] SENSOR : 40-bit transmission done (0x%010h)", $time, SENSOR_DATA);
            sensor_done = 1'b1;
        end
    endtask

    // key pulse monitor (check UART decoding result)
    always @(posedge clk) begin
        if (w_key_d) $display("[%t] DECODER: key_d pulse -> DHT11 start", $time);
        if (w_key_q) $display("[%t] DECODER: key_q pulse -> ascii_sender start", $time);
    end

    // -----------------------------------------------------------------
    // main scenario
    // -----------------------------------------------------------------
    initial dht11_sensor;

    initial begin
        $timeformat(-6, 1, " us", 10);  // display %t in us
        clk             = 0;
        reset           = 1;
        sw              = 3'b110;   // DHT11 mode, temperature
        btnR = 0; btnL = 0; btnU = 0; btnD = 0;  // buttons not used
        rx              = 1'b1;     // UART idle
        sensor_pull_low = 0;
        sensor_done     = 0;
        err_cnt         = 0;

        #100 reset = 0;
        #1000;

        // ---------------- 1. 'd' input -> DHT11 measurement ----------------
        $display("==================================================");
        $display(" STEP 1 : UART 'd' -> DHT11 measurement (sw = %b)", sw);
        $display("==================================================");
        send_uart("d");

        wait (sensor_done);
        #10_000;  // wait for STOP -> IDLE

        $display("--------------------------------------------------");
        $display(" valid       = %b", w_dht_valid);
        $display(" temperature = 0x%04h -> %0d.%0d C", w_temperature,
                 w_temperature[15:8], w_temperature[7:0]);
        $display(" humidity    = 0x%04h -> %0d.%0d %%", w_humidity,
                 w_humidity[15:8], w_humidity[7:0]);
        $display("--------------------------------------------------");
        if (w_dht_valid && w_temperature == {TEMP_INT, TEMP_DEC}
                        && w_humidity    == {HUM_INT, HUM_DEC})
            $display(" DHT11 measurement : PASS");
        else begin
            $display(" DHT11 measurement : FAIL");
            err_cnt = err_cnt + 1;
        end

        // ---------------- 2. 'q' input -> temperature string output ----------------
        $display("==================================================");
        $display(" STEP 2 : UART 'q' -> temperature output (sw = %b)", sw);
        $display("==================================================");
        fork
            send_uart("q");
            receive_msg({"T 25.0C", 8'h0A});
        join

        // ---------------- 3. sw[0]=1, 'q' input -> humidity string output ----------------
        sw[0] = 1'b1;
        #1000;
        $display("==================================================");
        $display(" STEP 3 : UART 'q' -> humidity output (sw = %b)", sw);
        $display("==================================================");
        fork
            send_uart("q");
            receive_msg({"H 50.0%", 8'h0A});
        join

        #(BAUD_BIT_PERIOD * 2);
        $display("==================================================");
        if (err_cnt == 0) $display(" RESULT : ALL PASS");
        else              $display(" RESULT : FAIL (%0d errors)", err_cnt);
        $display("==================================================");
        $finish;
    end

    // timeout
    initial begin
        #100_000_000;  // 100ms
        $display(" RESULT : FAIL (simulation timeout)");
        $finish;
    end

endmodule