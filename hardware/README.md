# 板卡接线与操作 / Wiring and operation

以 [design.qsf](../design.qsf) 中的 FPGA 封装脚号为准。下表行列按信号下标排列，旋转键盘时以电气连接为准。
Use package pins from the QSF. The matrix follows electrical indices, independent of keypad orientation.

| Row ∖ Col | 0 · PIN_49 | 1 · PIN_46 | 2 · PIN_44 | 3 · PIN_43 |
|---|---|---|---|---|
| 0 · PIN_50 | 录入 Enroll | 匹配 Match | **清库 Clear all** | 指定删除 Delete by ID |
| 1 · PIN_51 | 1 | 2 | 3 | 0 |
| 2 · PIN_52 | 4 | 5 | 6 | 确认 Confirm |
| 3 · PIN_53 | 7 | 8 | 9 | 取消 Cancel |

**清库键在空闲时直接发出 0x0D，无二次确认。** 只在可清空的测试库上尝试。指定删除使用 0x0C，数量为 1。
**Clear all sends 0x0D immediately while idle.** Use a disposable database for this test. Delete by ID uses 0x0C with a count of one.

1. 断电接线。PIN_54 接模块 RX，PIN_55 接模块 TX，共地。核对模块型号对应的供电与逻辑电平，避免其他发送端同时驱动 RX。<br>
   Power down before wiring. Connect PIN_54 to module RX and PIN_55 to module TX with common ground. Check supply and logic levels for your module. Use one driver per RX line.
2. 下载后复位，等待蓝灯流水结束。先用测试手指录入，再匹配，记下十六进制编号。<br>
   Reset after programming. Wait for the startup animation, enroll a test finger, then match it and record the hexadecimal ID.
3. 指定删除时输入十进制编号。例如显示 7B 对应十进制 123，依次输入 1、2、3，确认前核对显示。空输入无法确认，超过 255 需取消后重输。<br>
   Enter a decimal ID for deletion. For 7B, type 1, 2, 3 and verify before confirming. Empty input is ignored. Cancel and restart after overflow.
4. 蓝灯呼吸表示等待，蓝灯全亮表示成功，红灯闪烁表示失败或溢出。红灯常亮且显示 E1 表示解析报错，E2 表示超时。检查连接与应答后按复位恢复。<br>
   Breathing blue means waiting, solid blue means success, flashing red means failure or overflow. Solid red with E1 indicates a parser error, E2 a timeout. Check wiring and responses, then reset.

## 时序复核 / Timing check

保留原 QSF 的编译条件。仅在单独副本中，完成布局布线后将 clock_50mhz.sdc 复制到工程根目录命名为 design.sdc，再运行 `quartus_sta design`。<br>
The baseline QSF is unchanged for timing. In a separate fitted copy, copy clock_50mhz.sdc to the project root as design.sdc and run `quartus_sta design`.

| Model | Setup (ns) | Hold (ns) | Minimum pulse width (ns) |
|---|---:|---:|---:|
| Slow 1.2 V 85 °C | 11.010 | 0.434 | 9.735 |
| Slow 1.2 V 0 °C | 11.805 | 0.382 | 9.749 |
| Fast 1.2 V 0 °C | 16.117 | 0.178 | 9.235 |

数值来自已上板工程的原始布局布线数据库副本，使用 20 ns 时钟及推导的时钟不确定度。外部接口时序需依据板级参数另行分析。<br>
These values come from a copy of the original fitted database using a 20 ns clock and derived clock uncertainty. External interfaces still require board-specific timing analysis.
