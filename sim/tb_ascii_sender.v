`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////
// tb_ascii_sender
//  TC1 : 기본 동작 (stopwatch sec.msec)  IDLE->CAPTURE->SEND->DONE->IDLE
//  TC2 : full 백프레셔 (전송 중간에 full=1 4clk)
//  TC3 : SEND 진입 순간부터 full=1 + 경계값 00.00
//  TC4 : 스냅샷 유지 (SEND 중 입력 데이터 변경 + start 재입력 무시)
//  TC5 : stopwatch hour:min (sw=001)
//  TC6 : watch sec.msec / hour:min (sw=010, 011)
//  TC7 : sr04 (sw=100, 101) 앞자리 0 / 3자리
//  TC8 : dht11 온도 / 습도 (sw=110, 111)
//  TC9 : back-to-back start (DONE 직후 바로 다음 전송)
//  TC10: SEND 도중 reset
//////////////////////////////////////////////////////////////////
module tb_ascii_sender ();

    reg clk;
    reg reset;
    reg start;
    reg [2:0] sw;
    reg full;
    reg [23:0] stop_watch_data;
    reg [23:0] watch_data;
    reg [8:0] sr04_data;
    reg [31:0] dht11_data;
    wire pop;
    wire [7:0] pop_data;
    wire done;

    ascii_sender DUT (
        .clk            (clk),
        .reset          (reset),
        .start          (start),
        .sw             (sw),
        .full           (full),
        .stop_watch_data(stop_watch_data),
        .watch_data     (watch_data),
        .sr04_data      (sr04_data),
        .dht11_data     (dht11_data),
        .pop            (pop),
        .pop_data       (pop_data),
        .done           (done)
    );

    localparam IDLE = 2'd0, CAPTURE = 2'd1, SEND = 2'd2, DONE = 2'd3;

    always #5 clk = ~clk;

    // waveform 에서 상태 이름을 ASCII 로 보기 위한 신호 (Radix -> ASCII)
    reg [8*7-1:0] state_str;
    always @(*) begin
        case (DUT.c_state)
            IDLE:    state_str = "IDLE";
            CAPTURE: state_str = "CAPTURE";
            SEND:    state_str = "SEND";
            DONE:    state_str = "DONE";
            default: state_str = "???";
        endcase
    end

    // 모니터 : pop=1 인 clk 마다 FIFO 에 들어가는 글자 수집 (FIFO_Tx 역할)
    reg [63:0] rx_msg;
    integer rx_cnt;
    integer done_cnt;
    integer err_cnt;

    always @(posedge clk) begin
        if (pop) begin
            rx_msg <= {rx_msg[55:0], pop_data};
            rx_cnt <= rx_cnt + 1;
            if (pop_data == 8'h0A) $display("  [%0t] pop_data = 0x0A (\\n)", $time);
            else $display("  [%0t] pop_data = 0x%h ('%c')", $time, pop_data, pop_data);
        end
        if (done) done_cnt <= done_cnt + 1;
    end

    // {msec[6:0], sec[5:0], min[5:0], hour[4:0]}
    function [23:0] pack_time;
        input [6:0] ms;
        input [5:0] s;
        input [5:0] m;
        input [4:0] h;
        begin
            pack_time = {ms, s, m, h};
        end
    endfunction

    task chk;
        input cond;
        input [8*40-1:0] what;
        begin
            if (!cond) begin
                err_cnt = err_cnt + 1;
                $display("  ** FAIL [%0t] %0s", $time, what);
            end
        end
    endtask

    // sw 변경 후 2단 동기화(sw_sync2)에 반영될 때까지 대기
    task set_sw;
        input [2:0] v;
        begin
            @(negedge clk);
            sw = v;
            repeat (3) @(negedge clk);
        end
    endtask

    // 한 번의 전송 검증
    //  stall_at  : rx_cnt 가 이 값일 때 full=1 (-1 이면 사용 안 함)
    //  stall_len : full=1 유지 clk 수
    //  mutate    : 1 이면 SEND 중 입력 데이터 변경 + start 재입력
    task run_case;
        input [8*24-1:0] name;
        input [63:0] exp_msg;
        input integer stall_at;
        input integer stall_len;
        input mutate;
        reg [63:0] hold_msg;
        reg [2:0] hold_cnt;
        integer guard;
        integer i;
        begin
            $display("--- %0s : expect \"%0s\"", name, exp_msg[63:8]);
            @(negedge clk);
            rx_msg   = 64'd0;
            rx_cnt   = 0;
            done_cnt = 0;
            chk(DUT.c_state == IDLE, "start before IDLE");

            // start 1clk 펄스
            start = 1'b1;
            @(negedge clk);
            start = 1'b0;
            chk(DUT.c_state == CAPTURE, "IDLE -> CAPTURE");
            chk(pop == 1'b0, "no pop in CAPTURE");

            @(negedge clk);
            chk(DUT.c_state == SEND, "CAPTURE -> SEND");
            chk(DUT.msg_reg == exp_msg, "msg_reg captured");
            chk(DUT.text_cnt == 3'd0, "text_cnt cleared");

            guard = 0;
            while (DUT.c_state == SEND && guard < 100) begin
                guard = guard + 1;
                start = 1'b0;

                // full 백프레셔 : pop=0, msg_reg/text_cnt 유지
                if (rx_cnt == stall_at && stall_len > 0) begin
                    full = 1'b1;
                    for (i = 0; i < stall_len; i = i + 1) begin
                        hold_msg = DUT.msg_reg;
                        hold_cnt = DUT.text_cnt;
                        #1;
                        chk(pop == 1'b0, "pop=0 while full");
                        @(negedge clk);
                        chk(DUT.c_state == SEND, "stay SEND while full");
                        chk(DUT.msg_reg == hold_msg, "msg_reg hold while full");
                        chk(DUT.text_cnt == hold_cnt, "text_cnt hold while full");
                    end
                    full = 1'b0;
                end

                // 스냅샷 검증 : 전송 중 입력이 바뀌어도 메시지는 그대로
                if (mutate && rx_cnt == 2) begin
                    stop_watch_data = pack_time(7'd99, 6'd59, 6'd59, 5'd23);
                    sw = 3'b100;
                end
                if (mutate && rx_cnt == 4) start = 1'b1;

                // full=0 -> 이번 clk 에 pop=1, MSB 8bit 가 기대 글자
                #1;
                chk(pop == 1'b1, "pop=1 when !full");
                chk(pop_data == DUT.msg_reg[63:56], "pop_data == msg_reg MSB");
                chk(pop_data == exp_msg[63-8*rx_cnt-:8], "pop_data char order");
                chk(DUT.text_cnt == rx_cnt, "text_cnt == sent count");
                @(negedge clk);
            end
            start = 1'b0;

            chk(guard < 100, "SEND timeout");
            chk(DUT.c_state == DONE, "SEND -> DONE");
            chk(done == 1'b1, "done=1 in DONE");
            chk(pop == 1'b0, "no pop in DONE");
            chk(rx_cnt == 8, "exactly 8 chars");
            chk(rx_msg == exp_msg, "received message");

            @(negedge clk);
            chk(DUT.c_state == IDLE, "DONE -> IDLE");
            chk(done == 1'b0, "done is 1clk pulse");
            chk(done_cnt == 1, "done count == 1");

            if (mutate) begin
                // 전송 중 들어온 start 는 무시되어야 함
                repeat (3) @(negedge clk);
                chk(DUT.c_state == IDLE, "start in SEND ignored");
            end
        end
    endtask

    initial begin
        clk = 0;
        reset = 1;
        start = 0;
        sw = 3'b000;
        full = 0;
        stop_watch_data = 24'd0;
        watch_data = 24'd0;
        sr04_data = 9'd0;
        dht11_data = 32'd0;
        rx_msg = 0;
        rx_cnt = 0;
        done_cnt = 0;
        err_cnt = 0;

        repeat (3) @(negedge clk);
        chk(DUT.c_state == IDLE, "reset -> IDLE");
        chk(pop == 1'b0 && done == 1'b0, "reset outputs 0");
        reset = 0;
        repeat (2) @(negedge clk);

        // TC1 : stopwatch 12.34
        stop_watch_data = pack_time(7'd34, 6'd12, 6'd5, 5'd1);
        set_sw(3'b000);
        run_case("TC1 basic stopwatch", "S 12.34\n", -1, 0, 0);

        // TC2 : 3글자 보낸 뒤 full 4clk
        stop_watch_data = pack_time(7'd99, 6'd59, 6'd0, 5'd0);
        run_case("TC2 full stall mid", "S 59.99\n", 3, 4, 0);

        // TC3 : SEND 진입 즉시 full 3clk, 경계값 0
        stop_watch_data = pack_time(7'd0, 6'd0, 6'd0, 5'd0);
        run_case("TC3 full at first", "S 00.00\n", 0, 3, 0);

        // TC4 : 스냅샷 + start 재입력 무시
        stop_watch_data = pack_time(7'd8, 6'd7, 6'd0, 5'd0);
        run_case("TC4 snapshot", "S 07.08\n", -1, 0, 1);

        // TC5 : stopwatch hour:min
        stop_watch_data = pack_time(7'd0, 6'd0, 6'd59, 5'd23);
        set_sw(3'b001);
        run_case("TC5 stopwatch h:m", "S 23:59\n", -1, 0, 0);

        // TC6 : watch
        watch_data = pack_time(7'd50, 6'd30, 6'd45, 5'd13);
        set_sw(3'b010);
        run_case("TC6a watch s.ms", "W 30.50\n", -1, 0, 0);
        set_sw(3'b011);
        run_case("TC6b watch h:m", "W 13:45\n", -1, 0, 0);

        // TC7 : sr04 (sw[0] 무관)
        sr04_data = 9'd7;
        set_sw(3'b100);
        run_case("TC7a sr04 7cm", "D 007cm\n", -1, 0, 0);
        sr04_data = 9'd400;
        set_sw(3'b101);
        run_case("TC7b sr04 400cm", "D 400cm\n", -1, 0, 0);

        // TC8 : dht11 {tem_int, tem_dec, hum_int, hum_dec}
        dht11_data = {8'd25, 8'd3, 8'd60, 8'd5};
        set_sw(3'b110);
        run_case("TC8a dht11 temp", "T 25.3C\n", -1, 0, 0);
        set_sw(3'b111);
        run_case("TC8b dht11 hum", "H 60.5%\n", -1, 0, 0);

        // TC9 : DONE->IDLE 직후 바로 start
        dht11_data = {8'd31, 8'd0, 8'd45, 8'd9};
        run_case("TC9 back-to-back 1", "H 45.9%\n", -1, 0, 0);
        run_case("TC9 back-to-back 2", "H 45.9%\n", -1, 0, 0);

        // TC10 : SEND 도중 reset
        $display("--- TC10 reset during SEND");
        @(negedge clk);
        start = 1;
        @(negedge clk);
        start = 0;
        repeat (4) @(negedge clk);
        chk(DUT.c_state == SEND, "in SEND before reset");
        reset = 1;
        #1;
        chk(DUT.c_state == IDLE, "async reset -> IDLE");
        chk(DUT.msg_reg == 64'd0, "async reset msg_reg");
        chk(pop == 1'b0, "async reset pop=0");
        @(negedge clk);
        reset = 0;
        repeat (3) @(negedge clk);
        chk(DUT.c_state == IDLE, "stay IDLE after reset");

        if (err_cnt == 0) $display("===== ALL TEST PASSED =====");
        else $display("===== TEST FAILED : %0d errors =====", err_cnt);
        #20 $finish;
    end

endmodule
