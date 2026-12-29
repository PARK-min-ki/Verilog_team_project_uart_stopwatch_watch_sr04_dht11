`timescale 1ns / 1ps

module tb_sr04_controller ();

    reg  clk;
    reg  reset;
    reg  echo;
    reg  sr04_start;
    wire trig;
    // wire sr04_busy;
    // wire sr04_done;
    wire [9:0] distance;

    top_sr04 DUT (
        .clk       (clk),
        .reset     (reset),
        .echo      (echo),
        .btnR      (sr04_start),
        .trig      (trig)
        // .sr04_busy (),
        // .sr04_done (),
        // .distance  (distance)
    );

    always #5 clk = ~clk;

    initial begin
        clk = 0;
        reset = 1;
        sr04_start = 0;
        echo = 0;

        #10 reset = 0;

        #10;
        //sr04 start btn
        @(negedge clk);
        sr04_start = 1;
        @(negedge clk);

        //monitor, sr04 trig
        @(posedge trig);
        @(negedge trig);

        #(2000);

        echo = 1;

        #(600 * 1_000);  // 10cm: 600*1usec

        echo = 0;

        #(10_000_000);  // wait 10ms(stop -> idle)
        #(2000);
        $finish;
    end

    //     task sr04(input integer expected_distance);
    //         begin
    //             @(posedge trig); //wait until podedge trig
    //             #(10_000); // wait 10us

    //             @(negedge trig)
    //             #(100_000);  // wait state

    //             // distance
    //             echo = 1'b1;
    //             #((expected_distance * 58 + 29) * 1000); 
    //             echo = 1'b0;

    //             @(posedge sr04_done);
    //             #1;
    //             if (distance == expected_distance)
    //                 $display("[%0t] PASS: expected = %0d, distance = %0d",
    //                          $time, expected_distance, distance);
    //             else
    //                 $display("[%0t] FAIL: expected = %0d, distance = %0d",
    //                          $time, expected_distance, distance);
    //         end
    //     endtask

    //     task start_pulse;
    //         begin
    //             @(negedge clk) sr04_start = 1'b1;
    //             @(negedge clk) sr04_start = 1'b0;
    //         end
    //     endtask

    //  initial begin
    //         clk        = 1'b0;
    //         reset      = 1'b1;
    //         echo       = 1'b0;
    //         sr04_start = 1'b0;
    //         #20 reset  = 1'b0;
    //         #20;

    //         fork
    //             start_pulse;
    //             sr04(10);
    //         join
    //         wait (sr04_busy == 1'b0);

    //         fork
    //             start_pulse;
    //             sr04(100);
    //         join
    //         wait (sr04_busy == 1'b0);

    //         fork
    //             start_pulse;
    //             sr04(400);
    //         join
    //         wait (sr04_busy == 1'b0);

    //         #1000;
    //         $finish;
    //     end

endmodule
