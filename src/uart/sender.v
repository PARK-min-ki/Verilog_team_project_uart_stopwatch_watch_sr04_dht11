`timescale 1ns / 1ps

module ascii_sender (
    input clk,
    input reset,
    input start,  // Decoder status (1clk 펄스)
    input [2:0] sw,  // sw[2:1] 소스 선택, sw[0] 세부 선택
    input full,  // FIFO_Tx full
    input [23:0] stop_watch_data,  // {msec[6:0], sec[5:0], min[5:0], hour[4:0]}
    input [23:0] watch_data,
    input [8:0] sr04_data,  // distance (cm)
    input [31:0] dht11_data,  // {tem_int, tem_dec, hum_int, hum_dec}
    output reg pop,  // FIFO_Tx push 로 연결
    output [7:0] pop_data,  // ASCII 1글자
    output reg done  // 8글자 전송 완료 (1clk)
);

    localparam IDLE = 2'd0, CAPTURE = 2'd1, SEND = 2'd2, DONE = 2'd3;

    reg [2:0] sw_sync1, sw_sync2;

    wire [ 1:0] src = sw_sync2[2:1];
    wire        sub = sw_sync2[0];
    // stopwatch watch 중 하나 선택
    wire [23:0] t_data = (src == 2'b00) ? stop_watch_data : watch_data;
    wire [ 6:0] msec = t_data[23:17];
    wire [ 5:0] sec = t_data[16:11];
    wire [ 5:0] min = t_data[10:5];
    wire [ 4:0] hour = t_data[4:0];
    wire [ 7:0] s_w = (src == 2'b00) ? "S" : "W";
    // dht11
    wire [ 7:0] tem_i = dht11_data[31:24];
    wire [ 7:0] tem_d = dht11_data[23:16];
    wire [ 7:0] hum_i = dht11_data[15:8];
    wire [ 7:0] hum_d = dht11_data[7:0];

    wire [ 3:0] msec_10 = msec / 10, msec_1 = msec % 10;
    wire [ 3:0] sec_10 = sec / 10, sec_1 = sec % 10;
    wire [ 3:0] min_10 = min / 10, min_1 = min % 10;
    wire [ 3:0] hour_10 = hour / 10, hour_1 = hour % 10;

    wire [ 3:0] dist_100 = sr04_data / 100;
    wire [ 3:0] dist_10 = (sr04_data / 10) % 10;
    wire [ 3:0] dist_1 = sr04_data % 10;

    wire [ 3:0] tem_10 = tem_i / 10, tem_1 = tem_i % 10;
    wire [ 3:0] tem_dd = tem_d % 10;
    wire [ 3:0] hum_10 = hum_i / 10, hum_1 = hum_i % 10;
    wire [ 3:0] hum_dd = hum_d % 10;

    reg [1:0] c_state, n_state;
    reg [2:0] text_cnt;
    reg [63:0] msg_reg, msg_next;

    assign pop_data = msg_reg[63:56];

    // hex(4bit) -> ASCII 변환 : 0~9 -> '0'~'9', A~F -> 'A'~'F'
    function [7:0] hex2ascii;
        input [3:0] hex;
        begin
            if (hex < 4'd10) hex2ascii = 8'h30 + hex;  // '0' = 0x30
            else hex2ascii = 8'h37 + hex;  // 'A' = 0x41 = 0x37 + 10
        end
    endfunction

    //sw <-> fpga clk와 동기화
    always @(posedge clk, posedge reset) begin
        if (reset) begin
            sw_sync1 <= 3'd0;
            sw_sync2 <= 3'd0;
        end else begin
            sw_sync1 <= sw;
            sw_sync2 <= sw_sync1;
        end
    end

    // FSM : 상태 레지스터
    always @(posedge clk, posedge reset) begin
        if (reset) c_state <= IDLE;
        else c_state <= n_state;
    end

    // 데이터패스 : 메시지 스냅샷 / 시프트, 글자 카운터
    always @(posedge clk, posedge reset) begin
        if (reset) begin
            msg_reg  <= 64'd0;
            text_cnt <= 3'd0;
        end else if (c_state == CAPTURE) begin
            msg_reg  <= msg_next;  // 이 순간의 값으로 메시지 고정
            text_cnt <= 3'd0;
        end else if (pop) begin
            msg_reg <= {
                msg_reg[55:0], 8'h00
            };  // 다음 글자를 맨 앞으로
            text_cnt <= text_cnt + 3'd1;
        end
    end

    // FSM : 다음 상태 + 출력 (조합)
    always @(*) begin
        n_state = c_state;
        pop     = 1'b0;
        done    = 1'b0;
        case (c_state)
            IDLE: begin
                if (start) begin
                    n_state = CAPTURE;
                end
            end
            CAPTURE: begin
                n_state = SEND;
            end
            SEND: begin
                if (!full) begin
                    pop = 1'b1;  // 조건부 출력 (Mealy)
                    if (text_cnt == 3'd7) n_state = DONE;
                end
            end
            DONE: begin
                done    = 1'b1;
                n_state = IDLE;
            end
            default: n_state = IDLE;
        endcase
    end
    // 메시지 조립 (조합 회로)
    always @(*) begin
        msg_next = {8{8'h20}};  // 기본값 : 공백 8개 (래치 방지)
        case (src)
            2'b00, 2'b01: begin  // stopwatch / watch
                if (!sub)
                    msg_next = {
                        s_w,
                        " ",
                        hex2ascii(sec_10),
                        hex2ascii(sec_1),
                        ".",
                        hex2ascii(msec_10),
                        hex2ascii(msec_1),
                        8'h0A
                    };
                else
                    msg_next = {
                        s_w,
                        " ",
                        hex2ascii(hour_10),
                        hex2ascii(hour_1),
                        ":",
                        hex2ascii(min_10),
                        hex2ascii(min_1),
                        8'h0A
                    };
            end
            2'b10: begin  // sr04
                msg_next = {
                    "D",
                    " ",
                    hex2ascii(dist_100),
                    hex2ascii(dist_10),
                    hex2ascii(dist_1),
                    "c",
                    "m",
                    8'h0A
                };
            end
            2'b11: begin  // dht11
                if (!sub)
                    msg_next = {
                        "T",
                        " ",
                        hex2ascii(tem_10),
                        hex2ascii(tem_1),
                        ".",
                        hex2ascii(tem_dd),
                        "C",
                        8'h0A
                    };
                else
                    msg_next = {
                        "H",
                        " ",
                        hex2ascii(hum_10),
                        hex2ascii(hum_1),
                        ".",
                        hex2ascii(hum_dd),
                        "%",
                        8'h0A
                    };
            end
            default: msg_next = {8{8'h20}};
        endcase
    end

endmodule


//////////////////////////////////////////////////////////////////
//    always @(posedge clk, posedge reset) begin
//        if(reset)begin
//            pop_reg <= 1'b0;
//            data_reg <= 8'b0;
//        end else begin
//            pop_reg <= pop_next;
//            data_reg <= pop_next;
//        end
//    end