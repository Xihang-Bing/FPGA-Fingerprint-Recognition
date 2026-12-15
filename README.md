# 基于 FPGA 的指纹模块控制与交互系统

**FPGA-Based Fingerprint Module Control and Interaction System**

Cyclone IV E · AS608 · Verilog HDL · 50 MHz · 57,600 baud · 8N1

[接线与键位 / Wiring & keypad](hardware/README.md) · [引脚约束 / Pin constraints](design.qsf) · [仿真 / Regression](simulation/run.do)

## 项目概览 / Project overview

本项目使用 FPGA 独立控制 AS608，用户可通过 4×4 矩阵键盘录入、匹配和删除指纹，并从 LED 与两位数码管读取状态和编号。适合外设协议教学、身份识别原型及板级联调。AS608 负责指纹采集、特征处理和模板存储，FPGA 负责交互、指令传输与应答检查。

This hardware-tested design controls an AS608 from a 4×4 keypad. LEDs and two seven-segment digits show operation status and IDs. The AS608 handles acquisition, matching and template storage. The FPGA handles user input, command sequencing and response validation. The design supports protocol labs and identification prototypes.

> **清库警告 / Data loss**<br>
> 空闲时按功能键 3 会直接清空模板库。指定删除请用功能键 4，按十进制输入编号，显示为十六进制。<br>
> Function key 3 immediately clears the database when idle. Use key 4 for a single ID. Input is decimal and the display is hexadecimal.

## 硬件与开发环境 / Hardware and development environment

| 项目 / Item | 配置 / Configuration |
|---|---|
| FPGA | Intel/Altera Cyclone IV E · EP4CE6E22C8 |
| 时钟与复位 / Clock and reset | 50 MHz · 20 ns · rst_n 低有效 / active low |
| 通信 / Interface | AS608 · UART 57600 baud · 8 data bits, no parity, 1 stop bit |
| 交互 / User interface | 4×4 keypad · 2 hex digits · 8 blue LEDs · 1 red LED |
| 工具 / Tools | Quartus II 13.1 · ModelSim 10.1d · USB-Blaster (JTAG) |
| 工程 / Project | Verilog HDL · revision design · top-level entity top |

## 编译与下载 / Build and program

1. 按[接线表](hardware/README.md)核对板卡，打开根目录的 `design.qpf`，确认器件与顶层。<br>
   Check the board against the [wiring guide](hardware/README.md), open `design.qpf`, and verify the device and top-level entity.
2. 在 Quartus 中执行 Start Compilation，或从工程根目录执行 `quartus_sh --flow compile design`。<br>
   Run Start Compilation or execute `quartus_sh --flow compile design` from the repository root.
3. 在 Programmer 选择 USB-Blaster 和 JTAG，打开 `design.cdf`。如未解析相对路径，手动添加 `output_files/design.sof`。勾选 Program/Configure 并启动，复位后等待流水灯结束。<br>
   Select USB-Blaster and JTAG in Programmer. Open `design.cdf` or add `output_files/design.sof` manually. Enable Program/Configure, start programming, reset and wait for the startup animation.

## 系统架构与关键技术 / Architecture and key technologies

矩阵键盘每 1 ms 切换一列，约 4 ms 完成一轮扫描。每个键独立消抖约 20 ms，输出单周期按键事件。主状态机在复位动画结束后进入空闲态，按操作直接发令或先收集编号。发送结束后等待应答，成功或普通失败反馈约 3 s，解析错误或约 10 s 超时则锁定至复位。

The scanner advances every millisecond and covers all four columns in 4 ms. Each key has a 20 ms debounce filter. After startup the controller accepts a command or collects a decimal ID, sends the packet and waits for an ACK. Success and normal failure return to idle after about 3 s. Parser errors and a 10 s timeout latch until reset.

| 功能 / Action | 指令 / Opcode | 长度 / Bytes | 行为 / Result |
|---|---|---:|---|
| 录入 / Enroll | 0x10 | 12 | 显示返回编号低字节 / Show low byte of returned ID |
| 匹配 / Match | 0x11 | 12 | 显示编号或失败码 / Show ID or failure code |
| 清库 / Clear all | 0x0D | 12 | 无确认 / No confirmation |
| 单条删除 / Delete one | 0x0C | 16 | 编号 0–255，数量 1 / ID 0–255, count 1 |

串口按每位 868 个时钟周期收发。命令包含 EF01 包头、FFFFFFFF 地址、包标识、长度、指令与参数及 16 位累加校验。应答解析器检查地址、07 标识、长度字段（3、5 或 7）与校验和。成功确认码为 00。<br>
UART uses 868 clock cycles per bit. Commands contain the EF01 header, FFFFFFFF address, packet type, length, opcode, parameters and a 16-bit additive checksum. The ACK parser checks address, type 07, length field (3, 5 or 7) and checksum. Confirmation code 00 indicates success.

### RTL 模块 / Functional modules

| 文件 / Source | 主要接口 / Main signals | 职责 / Responsibility |
|---|---|---|
| [top](rtl/top.v) | clk, rst_n, as_rx, as_tx, key_row, key_col, seg, an, led_blue, led_red | 连接子模块，提取收发完成脉冲 / Integrate modules and detect UART completion edges |
| [key_scan](rtl/key_scan.v) | key_row → key_col, key*_raw | 逐列驱动，按行采样 / Drive columns and sample rows |
| [key_filter](rtl/key_filter.v) | key_in → key_flag | 同步、消抖、捕获按下事件 / Synchronize, debounce and pulse on press |
| [page_input](rtl/page_input.v) | page_start, key*_pulse → page_id, page_confirm, page_overflow | 十进制累积、越界保护与取消 / Accumulate digits, reject overflow and handle cancellation |
| [fp_ctrl](rtl/fp_ctrl.v) | 按键与应答 / keys & ACK → cmd_start, cmd_type, cmd_page_id, led_mode, disp_value | 八状态控制、超时和反馈 / Eight-state controller with timeout and feedback |
| [fp_cmd_tx](rtl/fp_cmd_tx.v) | cmd_start, cmd_type, page_id, as_tx_done_p → as_tx_data, as_tx_start, cmd_done | 组包并逐字节握手 / Build and dispatch packets byte by byte |
| [uart_tx](rtl/uart_tx.v) | tx_start, tx_data → tx, tx_busy, tx_done | 串行发送 / Serialize 8N1 frames |
| [uart_rx](rtl/uart_rx.v) | rx → rx_data, rx_done | 起始沿检测与位采样 / Detect start edge and sample bits |
| [ack_parser](rtl/ack_parser.v) | as_rx_data, as_rx_done_p → confirm_code, rx_page_id, packet_valid, packet_error | 校验应答并提取结果 / Validate ACK and extract results |
| [seg_display](rtl/seg_display.v) | disp_value → seg, an | 两位十六进制动态扫描 / Multiplex hexadecimal digits |
| [led_ctrl](rtl/led_ctrl.v) | led_mode → led_blue, led_red, reset_anim_done | 流水、PWM 呼吸与状态提示 / Startup sequence, PWM breathing and status indications |

## 引脚分配 / Pin assignment

以下为最终 QSF 与原布线结果核对一致的 30 个封装脚号。总线按下标从 0 递增，全部为 3.3-V LVCMOS。<br>
All 30 package pins match the original fitter report. Bus indices increase from zero. All use 3.3-V LVCMOS.

| FPGA 信号 / Signal | 方向 / Direction | PIN numbers | 连接 / Connection |
|---|---|---|---|
| clk, rst_n | In | 25, 91 | 时钟、复位 / Clock, reset |
| as_tx | Out | 54 | AS608 RX |
| as_rx | In | 55 | AS608 TX |
| key_col[0…3] | Out | 49, 46, 44, 43 | 列驱动 / Column drive |
| key_row[0…3] | In | 50, 51, 52, 53 | 行输入，内部弱上拉 / Rows with weak pull-ups |
| seg[0…6] | Out | 34, 10, 11, 30, 28, 33, 39 | 段选 / Segments |
| an[0…1] | Out | 31, 32 | 位选 / Digit enables |
| led_blue[0…7] | Out | 77, 83, 85, 87, 99, 101, 104, 106 | 蓝灯 / Blue LEDs |
| led_red | Out | 42 | 红灯 / Red LED |

## 仿真与板级验证 / Simulation and hardware verification

从根目录运行 `vsim -c -do simulation/run.do`。脚本编译 RTL 和测试文件，检查每项测试的通过标记，日志位于 `simulation/tb_*.log`。<br>
Run `vsim -c -do simulation/run.do` at the root. The script compiles the design and checks the success markers in per-bench logs under `simulation/`.

| 层级 / Level | 覆盖内容 / Coverage |
|---|---|
| 8 个单元测试 / Unit benches | 扫描、消抖、编号、显示、LED、组包、应答、主控 / Scan, debounce, ID entry, display, LEDs, TX packets, ACK parser and controller |
| [tb_system](simulation/tb/tb_system.v) | 17 项，包括忙时输入、校验错误、残包与复位 / 17 cases including busy input, checksum errors, partial packets and reset |
| [tb_top](simulation/tb/tb_top.v) | 15 项，包括键盘、串口收发、编号边界与错误恢复 / 15 cases covering keypad, serial I/O, ID limits and recovery |
| 实板 / Hardware | USB-Blaster 下载、按键、AS608 通信、录入、匹配、删除、灯光与显示通过 / Programming, keypad, AS608 communication, enrollment, matching, deletion and indicators passed |

项目作者已完成模块、集成仿真与实板验证。原编译报告记录 1,419 / 6,272 个逻辑单元、844 个寄存器、30 个引脚。发布副本通过综合，复编时 Fitter 异常退出，ModelSim 因 DLL 加载问题未启动，新增脚本尚未完成实跑。<br>
The author verified simulation and physical hardware. The original fit used 1,419 of 6,272 logic elements, 844 registers and 30 pins. Release-copy synthesis passed. A fitter crash prevented a fresh full build and a DLL loading issue prevented rerunning ModelSim with the new script.

原工程没有 SDC，默认 1 ns 时钟导致时序告警。使用可选的 [50 MHz 约束](hardware/clock_50mhz.sdc) 离线复核原布局布线结果，内部路径最差建立/保持裕量为 +11.010/+0.178 ns。外部 I/O 仍未完全约束，详见[时序复核](hardware/README.md)。<br>
Without an SDC the original analysis assumed a 1 ns clock. Reanalysis of the original fit with the optional 50 MHz constraint gave worst internal setup/hold slack of +11.010/+0.178 ns. External I/O remains incompletely constrained.

## 工程目录 / Project structure

| 路径 / Path | 用途 / Purpose |
|---|---|
| design.qpf, design.qsf, design.cdf | 工程、约束、相对路径下载链 / Project, assignments and portable JTAG chain |
| rtl/ | 11 个可综合模块 / 11 synthesizable modules |
| simulation/tb/, simulation/run.do | 测试平台与回归脚本 / Testbenches and regression script |
| hardware/ | 接线、操作与可选时钟约束 / Wiring, operation and optional clock constraint |
| .gitignore, LICENSE | 排除生成文件，保留版权 / Generated-file exclusions and rights notice |

## 后续改进（未实现） / Future work (not implemented)

为清库增加二次确认，补充 OLED 提示与 UART 停止位检查，并完善板级时序约束。<br>
Add confirmation before clearing the database, OLED prompts, UART stop-bit validation and board-specific timing constraints.

公开展示，保留所有权利，未授予开源许可。Public portfolio repository. All rights reserved; no open-source license is granted. See [LICENSE](LICENSE).
