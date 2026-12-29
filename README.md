# UART 통신 및 센서·시간 제어 통합 시스템 (Basys3 FPGA)

> **UART · FIFO · Stopwatch/Watch · HC-SR04 · DHT11 · FND**를 하나의 FPGA 보드에 통합한 Verilog 팀 프로젝트
> (4인 팀 프로젝트 · 2026.10 ~ 2026.11 · 6조)

| 항목 | 내용 |
|---|---|
| 보드 | Digilent **Basys3** (Xilinx Artix-7) |
| 센서 | HC-SR04 초음파 거리 센서, DHT11 온습도 센서 |
| 언어 / 툴 | Verilog HDL, Vivado 2020.2 (xsim) |
| 통신 | UART 9600bps 8N1 (PC: ComPortMaster) |
| 팀 구성 | 4명 (박민기, 김동욱, 김동민, 서동진) |

---

## 🎬 시연 영상

[![시연 영상](docs/images/board_demo.png)](demo/demo.mp4)

> 이미지를 클릭하면 시연 영상(`demo/demo.mp4`)으로 이동합니다.
> 스톱워치 → 시계 → SR04 거리 → DHT11 온습도가 한 보드에서 스위치로 전환되며, PC에서 `q` 입력 시 현재 값이 UART로 출력됩니다.

---

## 🙋 My Role — 박민기

> 팀 발표자료의 **팀원 역할표** 기준으로, 제가 담당한 부분만 정리했습니다.

| 담당 | 내용 | 관련 파일 |
|---|---|---|
| **ASCII Sender 설계 / 검증** | 측정값을 8 byte ASCII 메시지로 만들어 UART TX FIFO로 보내는 FSM 설계, 자동 비교 테스트벤치 작성 | [`src/uart/sender.v`](src/uart/sender.v), [`sim/tb_ascii_sender.v`](sim/tb_ascii_sender.v) |
| **Top Control Unit 설계** | UART 명령(`w/a/s/d`)과 버튼(U/L/D/R)을 합쳐 스위치로 선택된 기능(스톱워치/시계/SR04/DHT11)에만 제어 신호를 분배 | [`src/top/system_control_unit.v`](src/top/system_control_unit.v) |
| **Stopwatch 검증** | 스톱워치 Control Unit + Datapath 참조 모델 기반 자동 검증 테스트벤치 (12 TC) | [`sim/tb_stopwatch.v`](sim/tb_stopwatch.v) |
| 발표자료 | 발표자료 p.13 ~ 20 (ASCII Sender 기술, 체크리스트, Sender/Stopwatch 파형 분석) 제작 및 발표 | — |

### 팀원 역할 (참고)

| 팀원 | 담당 |
|---|---|
| **박민기 (본인)** | ASCII Sender 설계/검증, Top Control Unit 설계, Stopwatch 검증 |
| 김동욱 | SR04 Controller 설계/검증, Top module 설계 |
| 서동진 | DHT11 Controller 설계/검증, Top module 설계, 트러블슈팅(타이밍) |
| 김동민 | 센서 FND Controller 설계, Watch 검증 |

> UART RX/TX, FIFO, Stopwatch/Watch Datapath 등 `imports` 계열 모듈은 이전 수업 실습에서 만든 공통 모듈을 가져와 재사용했습니다.

---

## 1. 시스템 개요

![System Block Diagram](docs/images/system_block_diagram.png)

- **입력**: PC UART 명령(`w`,`a`,`s`,`d`,`q`) + Basys3 버튼(U/L/D/R/C) + 스위치 `sw[2:0]`
- **제어**: `system_control_unit`이 `sw[2:1]`로 선택된 기능 블록에만 명령을 전달
- **출력**: FND 4자리 표시 + `q` 요청 시 UART로 측정값 문자열 송신

**모듈 계층 구조** (Top: `all_top`)

```
all_top
 ├─ uart_fifo_ascii      : uart_rx → FIFO_RX → ascii_decoder  /  ascii_sender → FIFO_TX → uart_tx
 └─ function_4in1        : btn_debouncer ×4 → system_control_unit → system
                            └─ system : stopwatch_watch_fnd + dht11_sr04_fnd (sw[2]로 FND MUX)
```

### 스위치 / 버튼 / UART 매핑

| sw[2] | sw[1] | sw[0] | 기능 | FND 표시 | UART 응답 (`q`) |
|:-:|:-:|:-:|---|---|---|
| 0 | 0 | 0 | 스톱워치 | 초.1/100초 | `S ss.ms` |
| 0 | 0 | 1 | 스톱워치 | 시:분 | `S hh:mm` |
| 0 | 1 | 0 | 시계 | 초.1/100초 | `W ss.ms` |
| 0 | 1 | 1 | 시계 | 시:분 | `W hh:mm` |
| 1 | 0 | X | 초음파 센서 | 거리(cm) | `D dddcm` |
| 1 | 1 | 0 | 온습도 센서 | 온도(℃) | `T tt.tC` |
| 1 | 1 | 1 | 온습도 센서 | 습도(%) | `H hh.h%` |

| 버튼 / UART 키 | 스톱워치 | 시계 | SR04 / DHT11 |
|---|---|---|---|
| R / `d` | 시작·정지 | 설정 자리 이동 | 측정 시작 |
| L / `a` | 정지 후 초기화 | 설정 자리 이동 | — |
| U / `w` | 카운트 방향 전환 | 선택 자리 증가 | — |
| D / `s` | — | 선택 자리 감소 | — |
| `q` | 현재 선택된 값 UART 송신 | | |
| C | 리셋 | | |

---

## 2. 담당 설계 상세

### 2-1. ASCII Sender ([`sender.v`](src/uart/sender.v))

`q` 키 입력(1clk 펄스) → 현재 값 스냅샷 → BIN→ASCII 8글자 변환 → **TX FIFO에 1clk당 1글자 push** (FIFO full이면 대기)

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> CAPTURE : start = 1
    CAPTURE --> SEND : 1 clk (msg_reg ← msg_next)
    SEND --> SEND : full=1 → pop=0 대기\n!full → pop=1, msg_reg <<= 8
    SEND --> DONE : !full & text_cnt == 7
    DONE --> IDLE : done 1clk 펄스
```

**메시지 출력 구조 (예: `sw=000`, 12.34초)**

```
msg_reg[63:0] = | 'S' | ' ' | '1' | '2' | '.' | '3' | '4' | '\n' |
                  ↑ [63:56] = pop_data  (pop 할 때마다 msg_reg <<= 8)
```

**설계 포인트**

| # | 기법 | 내용 | 효과 |
|:-:|---|---|---|
| 1 | 스위치 2-FF 동기화 | `sw → sw_sync1 → sw_sync2` | 비동기 스위치 입력의 메타스테빌리티 위험 감소 |
| 2 | CAPTURE 스냅샷 | start 후 1회만 `msg_next → msg_reg(64bit)` 저장 | 전송 중 값·스위치가 바뀌어도 메시지가 섞이지 않음 |
| 3 | BIN → 10진 → ASCII | `/10`, `%10`으로 자리 분리 후 `hex2ascii`(+0x30) | 예: 12 → `'1'(0x31)` `'2'(0x32)` |
| 4 | MSB 시프트 출력 | `pop_data`는 `[63:56]` 고정 배선, 보낼 때마다 `<< 8` | 글자 선택용 8:1 MUX 불필요 |
| 5 | full 백프레셔 (Mealy pop) | SEND에서 `pop = !full` | 4칸짜리 TX FIFO보다 긴 8글자도 유실 없이 전송 |

### 2-2. Top Control Unit ([`system_control_unit.v`](src/top/system_control_unit.v))

- UART 디코더의 키 펄스와 디바운싱된 버튼을 OR로 합쳐 `cmd = {R, L, U, D}` 생성
- `sw[2:1]`을 상태로 삼아 **STOPWATCH / WATCH / SR04 / DHT11** 중 현재 선택된 블록에만 `cmd`를 레지스터 출력으로 전달
- 선택되지 않은 블록은 0이 들어가므로, 예를 들어 시계 화면에서 누른 버튼이 스톱워치에 영향을 주지 않음

---

## 3. 검증 (Simulation)

**Sender 10 TC · Stopwatch 12 TC 모두 PASS — 참조 모델 비교 605회, 오류 0**

```
tb_ascii_sender : ===== ALL TEST PASSED =====
tb_stopwatch    : ===== ALL TEST PASSED =====
```

### 3-1. Check List (담당 항목)

| ID | 체크 항목 | 확인 신호 | 예상 결과 | 측정 결과 | 판정 |
|---|---|---|---|---|:-:|
| S1 | start → CAPTURE | start, state | start 다음 clk↑에 CAPTURE | 100ns → 105ns CAPTURE | ✅ |
| S2 | 메시지 고정 | msg_next, msg_reg | CAPTURE 1clk 뒤 msg_reg = msg_next | 115ns `"S 12.34\n"` | ✅ |
| S3 | 1clk 1글자 출력 | pop, pop_data, text_cnt | SEND 매 clk pop=1 | 8clk 연속 8글자, cnt 0→7 | ✅ |
| S4 | full 대기 | full, pop, text_cnt | full=1 동안 pop=0, 값 유지 | 4clk 정지 후 이어서 전송 | ✅ |
| S5 | 스냅샷 유지 | data, sw, msg_reg | 전송 중 입력 변경 무시 | 변경 후에도 `"S 07.08\n"` | ✅ |
| S6 | sw 전 경우 메시지 | sw, msg_reg, pop_data | sw별 8byte 포맷 | 13회 전송 모두 일치 | ✅ |
| S7 | done · 연속 start | done, start, state | done 1clk, SEND 중 start 무시 | done 10ns, 재시작 정상 | ✅ |
| SW1 | RUN 카운트 | run_stop, msec | RUN에서 10clk마다 msec+1 | 100ns 간격 증가 | ✅ |
| SW2 | RUN 중 clear/mode | clear, mode | 무시 | RUN 유지, mode 0 | ✅ |
| SW3 | STOP 값 유지 | run_stop, msec | STOP 동안 고정, 재시작 시 이어서 | 00:00:00.29 유지 | ✅ |
| SW4 | CLEAR / MODE | state, 시간값, mode | 1clk 후 STOP, 0 / mode 반전 | 각 10ns | ✅ |
| SW5 | down count | mode, 시간값 | 00:00:00.00 −1 → 23:59:59.99 | 정상 | ✅ |
| SW6 | up 자리올림 | msec~hour | 23:59:59.99 +1 → 00:00:00.00 | msec→sec→min→hour 전파 | ✅ |

> 시뮬레이션 단축을 위해 스톱워치 tick 분주값을 줄여 **10 clk = 1 tick**으로 검증했습니다.

### 3-2. ASCII Sender 파형

**① 전체 — sw 8가지 모두 기대 메시지 전송 (8 byte × 13회 일치)**
![sender all](docs/images/sender_wave_all.png)

**② TC1: 1clk에 1글자 전송 / TC2: full 백프레셔**

| TC1 (`S 12.34`) | TC2 full 대기 (`S 59.99`) |
|---|---|
| ![](docs/images/sender_tc1.png) | ![](docs/images/sender_tc2_full.png) |

**③ TC4: SEND 중 입력·start 무시 / TC6: watch 메시지**

| TC4 스냅샷 (`S 07.08`) | TC6 (`W 30.50`, `W 13:45`) |
|---|---|
| ![](docs/images/sender_tc4.png) | ![](docs/images/sender_tc6_watch.png) |

**④ SR04 / DHT11 메시지 변환**

| TC7 (`D 007cm`, `D 400cm`) | TC8 (`T 25.3C`, `H 60.5%`) |
|---|---|
| ![](docs/images/sender_tc7_sr04.png) | ![](docs/images/sender_tc8_dht11.png) |

### 3-3. Stopwatch 파형

| ① RUN → 10clk마다 msec+1 | ② RUN 중 clear/mode 무시 |
|---|---|
| ![](docs/images/sw_wave_1_run.png) | ![](docs/images/sw_wave_2_ignore.png) |
| **③ CLEAR → MODE → down count** | **④ 23:59:59.99 → 00:00:00.00** |
| ![](docs/images/sw_wave_3_clear_mode_down.png) | ![](docs/images/sw_wave_4_carry.png) |

---

## 4. 팀 트러블슈팅 (참고)

SR04 거리 계산의 `/58` 상수 나눗셈이 조합 회로로 펼쳐져 **WNS 0.142ns**(여유 1.4%)였던 문제를,
측정 중 58µs마다 cm 카운터를 증가시키는 방식으로 바꿔 **WNS 2.856ns (약 20배)** 로 개선했습니다. *(본인 담당 아님 — 팀원 파트)*

---

## 5. 디렉터리 구조

```
github_portfolio/
├─ README.md
├─ src/
│  ├─ top/      all_top.v, function_4in1.v, system.v, system_control_unit.v ★
│  ├─ uart/     sender.v ★, uart_fifo_ascii.v, uart_rx.v, uart_tx.v, uart_fifo.v, fifo.v, ascii_decoder.v
│  ├─ time/     stopwatch_*.v, watch_*.v, fnd_controller.v
│  ├─ sensor/   sr04_controller.v, top_dht11.v, test_dht11_sr04_fnd.v, fnd_controller_sensor.v
│  └─ common/   btn_debouncer.v
├─ sim/         tb_ascii_sender.v ★, tb_stopwatch.v ★, tb_watch_final.v, tb_sr04_controller.v, tb_dht11.v, ...
├─ constrs/     Basys-3-Master.xdc
├─ docs/images/ 블록 다이어그램, 시뮬레이션 파형
└─ demo/        demo.mp4 (시연 영상)
```
★ = 본인 설계/검증 파일 · Top 모듈: `all_top`

## 6. 배운 점

- **FIFO 백프레셔 설계**: Mealy 출력(`pop = !full`)으로 full 신호에 같은 클럭에 반응하게 만들어, FIFO 깊이보다 긴 메시지도 손실 없이 전송할 수 있었습니다.
- **스냅샷 + 시프트 레지스터**: 전송 시작 시 값을 고정하고 MSB에서 한 글자씩 밀어내는 구조로 데이터 일관성과 회로 단순화를 동시에 얻었습니다.
- **자동 비교 테스트벤치**: 파형을 눈으로 보는 대신 참조 모델과 기대 문자열을 자동 비교하도록 만들어, 경계값(23:59:59.99, 00.00, full 타이밍 등)을 빠짐없이 검증할 수 있었습니다.
