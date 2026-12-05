# Unit verification
目前 TB：4×4 與 128×128（編譯選擇）、raster ramp、random、全 255、全 0、插入兩拍 bubble（含最後一筆前）、逐窗九像素比對、連續性、首筆延遲、數量、尾端額外輸出、frame 間 reset。
待增補：frame 中途 reset、精確分離 FILL/STREAM bubble、長 bubble、單獨 corner waveform、非正方形參數測試、SDF annotation 檢查。
V3 及後續不支援 bubble 版本使用 continuous 模式。比較各版本時採相同連續測資。
