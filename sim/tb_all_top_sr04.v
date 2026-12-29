`timescale 1ns / 1ps

// Plain Verilog-2001 testbench (.v), not SystemVerilog.
// Simulation top: tb_all_top_sr04. Design DUT: the ORIGINAL all_top.
// No force, stubs, or RTL changes. 100 MHz, UART 9600 baud / 8N1.
module tb_all_top_sr04;
    localparam integer BIT_NS = 104160; // (100_000_000/(9600*16))*16*10 ns
    reg clk = 0;
    always #5 clk = ~clk;
    reg reset = 1;
    reg [2:0] sw = 3'b100; // sw[2:1]=10: SR04, sw[0]=0
    reg btnR=0, btnL=0, btnU=0, btnD=0;
    reg rx=1, echo=0;
    wire tx, trigger;
    tri1 dht11_io;
    wire [3:0] fnd_com;
    wire [7:0] fnd_font;

    all_top DUT (
        .clk(clk), .reset(reset), .sw(sw),
        .btnR(btnR), .btnL(btnL), .btnU(btnU), .btnD(btnD),
        .rx(rx), .tx(tx), .echo(echo), .trigger(trigger),
        .dht11_io(dht11_io), .fnd_com(fnd_com), .fnd_font(fnd_font)
    );

    // Waveform aliases only. They DO NOT drive DUT internals.
    wire [8:0] distance = DUT.w_distance;
    wire [2:0] sr04_state = DUT.U_FUNCTION_4IN1.U_SYSTEM.U_SENSOR_FND.U_SR04.U_SRO4_CNTL.c_state;
    wire us_tick = DUT.U_FUNCTION_4IN1.U_SYSTEM.U_SENSOR_FND.U_SR04.w_us_tick;
    wire key_d = DUT.w_key_d;
    wire key_q = DUT.U_UART_FIFO_ASCII.w_key_q;
    integer errors=0, trigger_count=0, completed=0;
    time trigger_rise;
    time trigger_width;

    task check(input condition, input [2047:0] message);
        if (condition === 1'b1) $display("[PASS] %0s", message);
        else begin errors=errors+1; $display("[FAIL] %0s (t=%0t)",message,$time); end
    endtask

    // Independently check every trigger pulse.
    always @(posedge trigger) begin
        trigger_rise=$time;
        trigger_count=trigger_count+1;
    end
    always @(negedge trigger) if (!reset && trigger_count>0) begin
        trigger_width=$time-trigger_rise;
        check(trigger_width>=11990 && trigger_width<=12020,
              "C1 Trigger width is about 12 us");
    end

    task uart_send(input [7:0] data);
        integer i;
        begin
        @(negedge clk); rx=0; #(BIT_NS);
        for(i=0;i<8;i=i+1) begin rx=data[i]; #(BIT_NS); end
        rx=1; #(BIT_NS);
        end
    endtask

    // PC-side independent UART receiver: decode the physical TX pin.
    reg [7:0] received [0:63];
    integer received_count=0;
    reg [7:0] rx_byte;
    integer b;
    initial forever begin
        @(negedge tx);
        if (!reset) begin
            #(BIT_NS/2);
            check(tx===1'b0,"UART TX start bit");
            for(b=0;b<8;b=b+1) begin #(BIT_NS); rx_byte[b]=tx; end
            #(BIT_NS);
            check(tx===1'b1,"UART TX stop bit");
            if(received_count<64) received[received_count]=rx_byte;
            else check(0,"UART receive buffer overflow");
            received_count=received_count+1;
            $display("[UART] byte[%0d] = 0x%02h",received_count-1,rx_byte);
        end
    end

    // Decode active-low {dp,g,f,e,d,c,b,a}; expected digits are independent
    // decimal divisions of the test's expected distance, not DUT digit signals.
    function automatic integer decode_digit(input [7:0] font);
        case(font)
            8'hc0:decode_digit=0; 8'hf9:decode_digit=1;
            8'ha4:decode_digit=2; 8'hb0:decode_digit=3;
            8'h99:decode_digit=4; 8'h92:decode_digit=5;
            8'h82:decode_digit=6; 8'hf8:decode_digit=7;
            8'h80:decode_digit=8; 8'h90:decode_digit=9;
            default:decode_digit=-1;
        endcase
    endfunction

    task check_fnd(input integer expected);
        integer i, pos, digit, expected_digit;
        reg [3:0] seen;
        reg bad;
        begin
            seen=0; bad=0;
            // One scan is 4 ms. Sample > one complete scan, after NBA settles.
            for(i=0;i<5000;i=i+1) begin
                #1000; @(negedge clk);
                case(fnd_com)
                    4'b1110:pos=0; 4'b1101:pos=1;
                    4'b1011:pos=2; 4'b0111:pos=3;
                    default:pos=-1;
                endcase
                if(pos<0) bad=1;
                else begin
                    seen[pos]=1;
                    digit=decode_digit(fnd_font);
                    expected_digit=(expected/(10**pos))%10;
                    if(digit!=expected_digit) bad=1;
                end
            end
            check(seen===4'b1111 && !bad,
                  "C4 all four FND digits match the expected distance");
        end
    endtask

    task check_uart(input integer expected);
        reg [63:0] expected_message;
        reg [7:0] hundreds_ascii, tens_ascii, ones_ascii;
        integer i, old_count;
        reg matched;
        begin
            hundreds_ascii = 8'd48 + (expected/100)%10;
            tens_ascii = 8'd48 + (expected/10)%10;
            ones_ascii = 8'd48 + expected%10;
            expected_message={8'h44,8'h20,hundreds_ascii,tens_ascii,
                              ones_ascii,8'h63,8'h6d,8'h0a};
            old_count=received_count;
            uart_send("q");
            // Allows q reception plus all 8 response bytes, no unbounded wait.
            #12_000_000;
            matched=(received_count==old_count+8);
            for(i=0;i<8;i=i+1)
                if(received[old_count+i] !== expected_message[63-i*8 -: 8]) matched=0;
            check(matched,"C5 UART response matches D xxxcm + LF");
        end
    endtask

    task measure(input integer expected, input via_uart);
        integer old_trigger_count;
        time stop_time;
        begin
            wait(sr04_state===3'd0);
            old_trigger_count=trigger_count;
            $display("[CASE] expected=%0d cm, via_uart=%0d",expected,via_uart);
            // Arm the echo model BEFORE sending the command: d is decoded
            // before the uart_send task has finished its stop-bit delay.
            fork
                begin
                    if(via_uart) uart_send("d");
                    else begin
                        @(negedge clk); btnR=1;
                        #20_000; @(negedge clk); btnR=0;
                    end
                end
                begin
                    @(posedge trigger); @(negedge trigger);
                    #200_000; // simulated sensor response delay
                    check(sr04_state===3'd2,"C2 WAIT before Echo input");
                    @(negedge clk); echo=1;
                    #2000;
                    check(sr04_state===3'd3,"C2 Echo HIGH enters DISTANCE");
                    // Total HIGH duration = expected*58 us + 14 us.
                    // Margin avoids the 1 us sampling boundary.
                    #((expected*58+14)*1000-2000);
                    @(negedge clk); echo=0;
                    wait(sr04_state===3'd4); #1;
                    stop_time=$time;
                    $display("[DISTANCE] expected=%0d actual=%0d cm",expected,distance);
                    check(distance===expected,
                          "C2 stored distance matches expected distance");
                    wait(sr04_state===3'd0); #1;
                    check(($time-stop_time)>=10_000_000 && ($time-stop_time)<=10_002_000,
                          "C3 STOP waits about 10 ms then returns IDLE");
                end
            join
            if(via_uart)
                check(trigger_count==old_trigger_count+1,"C1 UART d starts exactly one measurement");
            else
                check(trigger_count==old_trigger_count+1,"C3 button starts exactly one new measurement");
            check_fnd(expected);
            check_uart(expected);
            completed=completed+1;
        end
    endtask

    initial begin
        $timeformat(-6,3," us",12);
        #100; @(negedge clk); reset=0;
        #20_000; // selection and input synchronizers settle
        $display("=== all_top SR04 integration test: sw=100 ===");
        measure(10,1);   // UART d, then FND=0010 and TX="D 010cm\n"
        measure(100,0);  // actual raw btnR/debouncer path, repeated measurement
        check(completed==2 && trigger_count==2,"C3 two measurements completed without extra Trigger");
        if(errors==0) $display("=== ALL PASS: C1/C2/C3/C4/C5, 10 cm and 100 cm ===");
        else $display("TEST FAILED: %0d errors",errors);
        $finish;
    end

    // Catch absent Trigger, stuck WAIT/STOP, and missing UART replies.
    initial begin
        #120_000_000;
        $display("TEST FAILED: TIMEOUT state=%0d distance=%0d trigger_count=%0d completed=%0d",
                 sr04_state,distance,trigger_count,completed);
        $finish;
    end
endmodule


