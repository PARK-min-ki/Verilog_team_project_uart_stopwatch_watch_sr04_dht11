`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////
// tb_stopwatch : stopwatch_control_unit + stopwatch_datapath
//
//  시뮬레이션 단축 : tick_gen 의 F_COUNT 를 10 으로 줄임 (10clk = 10ms 1 tick)
//  자동 검증 : 참조 모델(m_presc, m_cs)이 매 clk 기대값을 계산,
//              tick 후 출력이 안정되면 {hour,min,sec,msec} 와 비교
//
//  TC1 : reset 초기값
//  TC2 : STOP -> RUN (run_stop=1), 첫 tick 까지 F_COUNT clk
//  TC3 : RUN 중 clear / mode 버튼 무시
//  TC4 : RUN -> STOP, 값 유지
//  TC5 : 재시작 시 분주기(prescaler) 이어서 카운트
//  TC6 : STOP 에서 clear -> CLEAR(1clk) -> STOP, 전부 0
//  TC7 : STOP 에서 mode -> MODE(1clk) -> STOP, mode 토글 / down count
//  TC8 : up count 자리올림 (msec->sec->min->hour, 23:59:59.99 -> 0)
//  TC9 : down count 자리내림 (01:00:00.02 -> 00:59:59.xx)
//  TC10: STOP 에서 버튼 동시 입력 -> 우선순위 run > clear > mode
//  TC11: 버튼이 1clk 펄스가 아니고 길게 유지될 때 (RUN/STOP 연속 토글)
//  TC12: RUN 중 reset
//////////////////////////////////////////////////////////////////
module tb_stopwatch ();

    reg clk;
    reg reset;
    reg btn_run_stop;
    reg btn_clear;
    reg btn_mode;

    wire run_stop;
    wire clear;
    wire mode;
    wire [6:0] msec;
    wire [5:0] sec;
    wire [5:0] min;
    wire [4:0] hour;

    stopwatch_control_unit U_CU (
        .clk         (clk),
        .reset       (reset),
        .btn_run_stop(btn_run_stop),
        .btn_clear   (btn_clear),
        .btn_mode    (btn_mode),
        .run_stop    (run_stop),
        .clear       (clear),
        .mode        (mode)
    );

    stopwatch_datapath U_DP (
        .clk     (clk),
        .reset   (reset),
        .run_stop(run_stop),
        .clear   (clear),
        .mode    (mode),
        .msec    (msec),
        .sec     (sec),
        .min     (min),
        .hour    (hour)
    );

    // 100MHz 기준 1_000_000 clk -> 시뮬레이션용 10 clk
    localparam F = 10;
    defparam U_DP.U_TICK_GEN_100HZ_STOPWATCH.F_COUNT = F;

    localparam STOP = 2'b00, RUN = 2'b01, CLEAR = 2'b10, MODE = 2'b11;
    localparam DAY = 24 * 60 * 60 * 100;  // 하루 = 8_640_000 (1/100 s)

    always #5 clk = ~clk;

    // waveform 용 상태 이름 (Radix -> ASCII)
    reg [8*5-1:0] state_str;
    always @(*) begin
        case (U_CU.c_state)
            STOP:  state_str = "STOP";
            RUN:   state_str = "RUN";
            CLEAR: state_str = "CLEAR";
            MODE:  state_str = "MODE";
        endcase
    end

    // DUT 시간 -> 1/100 초 단위 정수
    wire [31:0] dut_cs = hour * 360000 + min * 6000 + sec * 100 + msec;

    // ---------------- 참조 모델 ----------------
    integer m_presc;  // 분주기 카운터 모델
    integer m_cs;  // 기대 시간 (1/100 s)
    integer since_tick;  // 마지막 tick 이후 clk 수 (자리올림 전파 대기)
    integer tick_cnt;  // 10ms tick 개수
    integer err_cnt;
    integer chk_cnt;

    always @(posedge clk, posedge reset) begin
        if (reset) begin
            m_presc    = 0;
            m_cs       = 0;
            since_tick = 99;
        end else begin
            if (clear) begin
                m_presc = 0;
                m_cs    = 0;
            end else if (run_stop) begin
                if (m_presc == F - 1) begin
                    m_presc    = 0;
                    m_cs       = mode ? (m_cs + DAY - 1) % DAY : (m_cs + 1) % DAY;
                    since_tick = 0;
                    tick_cnt   = tick_cnt + 1;
                end else begin
                    m_presc = m_presc + 1;
                end
            end
            if (since_tick < 99) since_tick = since_tick + 1;
        end
    end

    // tick -> msec -> sec -> min -> hour 로 1clk 씩 전파되므로 5clk 이후 비교
    always @(negedge clk) begin
        if (!reset && since_tick >= 5) begin
            chk_cnt = chk_cnt + 1;
            if (dut_cs != m_cs) begin
                err_cnt = err_cnt + 1;
                $display("  ** FAIL [%0t] model %0d != dut %02d:%02d:%02d.%02d", $time, m_cs, hour, min,
                         sec, msec);
            end
        end
    end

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

    task show;
        begin
            $display("  [%0t] %0s run_stop=%b mode=%b  %02d:%02d:%02d.%02d", $time, state_str, run_stop,
                     mode, hour, min, sec, msec);
        end
    endtask

    // 버튼 1clk 펄스 (debouncer 출력과 동일)
    task press_run;
        begin
            @(negedge clk) btn_run_stop = 1;
            @(negedge clk) btn_run_stop = 0;
        end
    endtask
    task press_clear;
        begin
            @(negedge clk) btn_clear = 1;
            @(negedge clk) btn_clear = 0;
        end
    endtask
    task press_mode;
        begin
            @(negedge clk) btn_mode = 1;
            @(negedge clk) btn_mode = 0;
        end
    endtask

    // 카운터 직접 로드 (STOP 상태에서만 사용, 모델도 같이 맞춤)
    task preload;
        input [4:0] h;
        input [5:0] m;
        input [5:0] s;
        input [6:0] ms;
        begin
            @(negedge clk);
            U_DP.U_HOUR_COUNTER.counter_reg = h;
            U_DP.U_MIN_COUNTER.counter_reg  = m;
            U_DP.U_SEC_COUNTER.counter_reg  = s;
            U_DP.U_MSEC_COUNTER.counter_reg = ms;
            m_cs = h * 360000 + m * 6000 + s * 100 + ms;
            since_tick = 0;  // assign 반영(delta) 전 비교 방지 : 5clk 후부터 비교
            @(negedge clk);
        end
    endtask

    reg [31:0] hold_cs;
    reg hold_mode;
    integer t0, i, hold_presc;

    initial begin
        clk = 0;
        reset = 1;
        btn_run_stop = 0;
        btn_clear = 0;
        btn_mode = 0;
        err_cnt = 0;
        chk_cnt = 0;
        tick_cnt = 0;

        // ---------------- TC1 reset ----------------
        $display("--- TC1 reset");
        repeat (3) @(negedge clk);
        chk(U_CU.c_state == STOP, "reset state STOP");
        chk(run_stop == 0 && clear == 0 && mode == 0, "reset outputs 0");
        chk(dut_cs == 0, "reset time 0");
        reset = 0;
        repeat (3) @(negedge clk);

        // ---------------- TC2 STOP -> RUN ----------------
        $display("--- TC2 STOP -> RUN");
        press_run;
        chk(U_CU.c_state == RUN, "STOP -> RUN");
        chk(run_stop == 1, "run_stop=1 in RUN");
        // 첫 10ms tick 이 정확히 F clk 째에 나오는지
        t0 = 0;
        while (U_DP.w_tick_10ms == 0 && t0 < 3 * F) begin
            @(negedge clk);
            t0 = t0 + 1;
        end
        chk(t0 == F, "first tick after F clk in RUN");
        repeat (F * 25) @(negedge clk);
        show;
        chk(dut_cs > 0, "counting up");

        // ---------------- TC3 RUN 중 clear / mode 무시 ----------------
        $display("--- TC3 clear/mode ignored in RUN");
        press_clear;
        chk(U_CU.c_state == RUN, "clear ignored in RUN");
        chk(clear == 0, "no clear pulse in RUN");
        press_mode;
        chk(U_CU.c_state == RUN, "mode ignored in RUN");
        chk(mode == 0, "mode unchanged in RUN");
        repeat (F * 3) @(negedge clk);
        chk(dut_cs > 0, "value not cleared");

        // ---------------- TC4 RUN -> STOP, 값 유지 ----------------
        $display("--- TC4 RUN -> STOP hold");
        // 분주기 중간에서 정지시켜 TC5 에서 이어서 세는지 확인
        while (m_presc != 4) @(negedge clk);
        press_run;
        chk(U_CU.c_state == STOP, "RUN -> STOP");
        chk(run_stop == 0, "run_stop=0 in STOP");
        repeat (6) @(negedge clk);
        hold_cs = dut_cs;
        repeat (F * 10) @(negedge clk);
        chk(dut_cs == hold_cs, "value hold in STOP");
        hold_presc = U_DP.U_TICK_GEN_100HZ_STOPWATCH.counter_reg;
        chk(hold_presc == m_presc && hold_presc != 0, "prescaler hold in STOP");
        show;

        // ---------------- TC5 재시작 : prescaler 이어서 ----------------
        $display("--- TC5 resume");
        press_run;
        t0 = 0;
        while (U_DP.w_tick_10ms == 0 && t0 < 3 * F) begin
            @(negedge clk);
            t0 = t0 + 1;
        end
        chk(t0 == F - hold_presc, "tick resumes from paused prescaler");
        repeat (F * 5) @(negedge clk);
        press_run;
        show;

        // ---------------- TC6 clear ----------------
        $display("--- TC6 clear in STOP");
        @(negedge clk) btn_clear = 1;
        @(negedge clk) btn_clear = 0;
        chk(U_CU.c_state == CLEAR, "STOP -> CLEAR");
        chk(clear == 1, "clear=1 in CLEAR");
        @(negedge clk);
        chk(U_CU.c_state == STOP, "CLEAR -> STOP");
        chk(clear == 0, "clear is 1clk pulse");
        chk(dut_cs == 0, "all counters cleared");
        chk(U_DP.U_TICK_GEN_100HZ_STOPWATCH.counter_reg == 0, "prescaler cleared");
        show;

        // ---------------- TC7 mode 토글 / down count ----------------
        $display("--- TC7 mode toggle");
        hold_mode = mode;
        @(negedge clk) btn_mode = 1;
        @(negedge clk) btn_mode = 0;
        chk(U_CU.c_state == MODE, "STOP -> MODE");
        @(negedge clk);
        chk(U_CU.c_state == STOP, "MODE -> STOP");
        chk(mode == ~hold_mode, "mode toggled");
        chk(run_stop == 0, "still stopped after mode");
        // 00:00:00.00 에서 down -> 23:59:59.99
        press_run;
        repeat (F + 6) @(negedge clk);
        show;
        chk(dut_cs == DAY - 1, "down wrap 0 -> 23:59:59.99");
        repeat (F * 3) @(negedge clk);
        press_run;
        show;
        press_mode;
        @(negedge clk);
        chk(mode == hold_mode, "mode toggled back");

        // ---------------- TC8 up count 자리올림 ----------------
        $display("--- TC8 carry chain (up)");
        preload(0, 0, 0, 97);  // msec -> sec
        press_run;
        repeat (F * 5) @(negedge clk);
        press_run;
        show;
        chk(sec == 1, "msec 99 -> sec carry");

        preload(0, 0, 59, 98);  // sec -> min
        press_run;
        repeat (F * 4) @(negedge clk);
        press_run;
        show;
        chk(min == 1 && sec == 0, "sec 59 -> min carry");

        preload(0, 59, 59, 98);  // min -> hour
        press_run;
        repeat (F * 4) @(negedge clk);
        press_run;
        show;
        chk(hour == 1 && min == 0, "min 59 -> hour carry");

        preload(23, 59, 59, 98);  // hour 23 -> 0
        press_run;
        repeat (F * 4) @(negedge clk);
        press_run;
        show;
        chk(hour == 0 && min == 0 && sec == 0, "23:59:59.99 -> 00:00:00");

        // ---------------- TC9 down count 자리내림 ----------------
        $display("--- TC9 borrow chain (down)");
        press_mode;
        @(negedge clk);
        chk(mode == 1, "down mode");
        preload(1, 0, 0, 2);
        press_run;
        repeat (F * 5) @(negedge clk);
        press_run;
        show;
        chk(hour == 0 && min == 59 && sec == 59, "01:00:00 -> 00:59:59 borrow");
        press_mode;
        @(negedge clk);
        chk(mode == 0, "up mode again");

        // ---------------- TC10 동시 입력 우선순위 ----------------
        $display("--- TC10 simultaneous buttons in STOP");
        press_clear;
        @(negedge clk);
        @(negedge clk) begin
            btn_run_stop = 1;
            btn_clear = 1;
            btn_mode = 1;
        end
        @(negedge clk) begin
            btn_run_stop = 0;
            btn_clear = 0;
            btn_mode = 0;
        end
        chk(U_CU.c_state == RUN, "run has priority");
        chk(mode == 0, "mode not toggled");
        @(negedge clk) btn_clear = 1;
        btn_mode = 1;
        @(negedge clk) btn_clear = 0;
        btn_mode = 0;
        chk(U_CU.c_state == RUN, "clear+mode ignored in RUN");
        press_run;
        @(negedge clk) btn_clear = 1;
        btn_mode = 1;
        @(negedge clk) btn_clear = 0;
        btn_mode = 0;
        chk(U_CU.c_state == CLEAR, "clear > mode priority");
        @(negedge clk);
        chk(mode == 0, "mode not toggled with clear");

        // ---------------- TC11 버튼 길게 유지 ----------------
        $display("--- TC11 run button held 3clk (not a pulse)");
        @(negedge clk) btn_run_stop = 1;
        for (i = 0; i < 3; i = i + 1) begin
            @(negedge clk);
            $display("  hold clk%0d : %0s", i + 1, state_str);
        end
        btn_run_stop = 0;
        chk(U_CU.c_state == RUN, "held 3clk -> RUN,STOP,RUN toggles");
        $display("  NOTE: 버튼은 반드시 1clk 펄스여야 함 (debouncer edge 출력 필요)");
        press_run;

        // ---------------- TC12 RUN 중 reset ----------------
        $display("--- TC12 reset during RUN");
        press_mode;
        press_run;
        repeat (F * 7) @(negedge clk);
        reset = 1;
        #1;
        chk(U_CU.c_state == STOP, "async reset -> STOP");
        chk(run_stop == 0 && mode == 0, "async reset outputs");
        chk(dut_cs == 0, "async reset counters");
        @(negedge clk);
        reset = 0;
        repeat (F * 3) @(negedge clk);
        chk(dut_cs == 0, "no count after reset");

        $display("checks: %0d continuous compares, %0d ticks", chk_cnt, tick_cnt);
        if (err_cnt == 0) $display("===== ALL TEST PASSED =====");
        else $display("===== TEST FAILED : %0d errors =====", err_cnt);
        #20 $finish;
    end

endmodule
