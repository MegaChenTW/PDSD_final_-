# V1 架構與時序
- D0 為上升緣前 shift_data，D1～D258 為歷史暫存器。
- taps: 258,257,256,130,129,128,2,1,0。
- FSM: IDLE / FILL / STREAM / FLUSH / DONE；bubble 暫停 shift 與計數，flush 計入 step 而非 input。
- Window output 72 bits + registered valid。
- 無 bubble 時 E0 接收 P0，E129 保存第一組，E130 下游取樣；E16512 保存最後一組，E16513 下游取樣。
- 每 frame 前 reset；兩個 instance 各自保有資料與控制。
- 此檔為設計預期，不是量測結果。
