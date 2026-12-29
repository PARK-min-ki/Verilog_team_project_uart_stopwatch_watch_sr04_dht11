`timescale 1ns / 1ps

module tb_dht11;

    reg         clk;
    reg         reset;
    reg         btnR;
    wire        valid;
    wire [15:0] humidity;
    wire [15:0] temperature;
    wire        dht11_io;

    // sensor -> fpga: if 1 -> io: Low, if 0 -> io: z(pullup -> 1) 
    reg sensor_pull_low;
    assign dht11_io = sensor_pull_low ? 1'b0 : 1'bz;

    // 5k pullup resistor: if none, 1
    pullup (dht11_io);

    // humidity 50.0%, temperature 25.0℃
    localparam [7:0] HUM_INT  = 8'd50;
    localparam [7:0] HUM_DEC  = 8'd0;
    localparam [7:0] TEMP_INT = 8'd25;
    localparam [7:0] TEMP_DEC = 8'd0;
    localparam [7:0] CHECKSUM = HUM_INT + HUM_DEC + TEMP_INT + TEMP_DEC;  // 75 = 0x4B

    localparam [39:0] SENSOR_DATA = {HUM_INT, HUM_DEC, TEMP_INT, TEMP_DEC, CHECKSUM};

    // timing
    localparam RESP_DELAY = 30_000;  // wait: 20~40us
    localparam RESP_LOW   = 80_000;  // sync_l: sensor send Low 80us
    localparam RESP_HIGH  = 80_000;  // sync_h: sensor send High 80us
    localparam BIT_LOW    = 50_000;  // data_sync: first Low 50us
    localparam BIT0_HIGH  = 27_000;  // bit 0: High 26~28us
    localparam BIT1_HIGH  = 70_000;  // bit 1: High 70us
    localparam END_LOW    = 50_000;  // stop Low 50us

    reg sensor_done;

    // ---------------------------------------------
    // DUT
    // ---------------------------------------------
    top_dht11 dut (
        .clk        (clk),
        .reset      (reset),
        .btnR       (btnR),
        .valid      (valid),
        .humidity   (humidity),
        .temperature(temperature),
        .dht11_io   (dht11_io)
    );

    // 100MHz clk
    always #5 clk = ~clk;

    //dht11 sensor task
    task dht11_sensor;
        integer i;
        time    t_fall, t_rise;
        begin
            // 1. io start(>=18ms)
            @(negedge dht11_io);
            t_fall = $time;
            @(posedge dht11_io);
            t_rise = $time;
            $display("[%0t ns] SENSOR: start signal low = %0d us", $time, (t_rise - t_fall) / 1000);
            if ((t_rise - t_fall) < 18_000_000)
                $display("[%0t ns] ERROR : start signal shorter than 18ms", $time);

            // 2. wait: 20~40(30)us, sync_l: Low 80us, sync_h: High 80us
            #(RESP_DELAY);
            sensor_pull_low = 1'b1;
            #(RESP_LOW);
            sensor_pull_low = 1'b0;
            #(RESP_HIGH);

            // 3. data 40bit (MSB first)
            for (i = 39; i >= 0; i = i - 1) begin
                sensor_pull_low = 1'b1;
                #(BIT_LOW);
                sensor_pull_low = 1'b0;
                if (SENSOR_DATA[i]) #(BIT1_HIGH);
                else                #(BIT0_HIGH);
            end

            // 4. STOP: Low 50us
            sensor_pull_low = 1'b1;
            #(END_LOW);
            sensor_pull_low = 1'b0;
            $display("[%0t ns] SENSOR: 40-bit transmission done (0x%010h)", $time, SENSOR_DATA);

            sensor_done = 1'b1;
        end
    endtask

    initial begin
        dht11_sensor;
    end

    //result
    initial begin
        clk             = 0;
        reset           = 1;
        btnR            = 0;
        sensor_pull_low = 0;
        sensor_done     = 0;

        #100;
        reset = 0;
        #1000;

        // btnR input
        @(posedge clk);
        btnR = 1;
        @(posedge clk);
        btnR = 0;
        $display("[%0t ns] TB    : btnR pressed", $time);

        // after sensor_done, STOP -> IDLE time wait
        wait (sensor_done);
        #10_000;

        // result
        $display("------------------------------------------");
        $display("valid       = %b", valid);
        $display("humidity    = 0x%04h -> FND %0d.%0d%0d", humidity,
                 humidity[15:8], humidity[7:0] / 10, humidity[7:0] % 10);
        $display("temperature = 0x%04h -> FND %0d.%0d%0d", temperature,
                 temperature[15:8], temperature[7:0] / 10, temperature[7:0] % 10);
        $display("------------------------------------------");

        if (valid && humidity == {HUM_INT, HUM_DEC} && temperature == {TEMP_INT, TEMP_DEC})
            $display("RESULT: PASS");
        else
            $display("RESULT: FAIL");

        $finish;
    end

    // if infinite wait
    initial begin
        #50_000_000;  // 50ms
        $display("RESULT: FAIL (simulation timeout)");
        $finish;
    end

endmodule