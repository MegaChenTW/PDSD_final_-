# RTL 命名規範

## 檔案命名

| 類型 | 命名 | 範例 |
|---|---|---|
| 選定／drop-in 版本 | `<module>.v` | `rgb_to_gray.v`、`sobel.v`、`window_generator.v`（C 的語意版本 v4.5） |
| 其他版本 | `<module>_v<number>.v` | `rgb_to_gray_v2.v`、`sobel_v4.v`、`window_generator_v7_5.v` |

- 檔名要用 **module name**，不要用 `windows_generator`、`_pipe3` 這類額外字串。
- `<module>.v` 是團隊目前選定的版本；其他版本保留作面積／timing 比較。
選定檔的 `Version` 可以是 `v1` 或該模組的語意版本（例如 C 的 `v4.5`）。
- 版本號只遞增，不要重複使用；C 的既有 `v7_5` / `v7_6` / `v8_8` 保留原編號。

## 檔案開頭必填欄位

每個 RTL 檔第一段註解至少要有：

```verilog
// Module : <module name>
// Version: v<number>
// Approach: <combinational / N-stage pipeline / shared terms / ...>
// Selected: <yes/no + 原因>
// Latency: <cycles>
// Owner  : Member <A/B/C>
```

### 範例

```verilog
// Module : rgb_to_gray
// Version: v1
// Approach: combinational reduced 77*(R+2G)-4G+29B
// Selected: yes (smallest area: 2415 @10 ns, 8.37 ns)
// Latency: 0
// Owner  : Member A
```

## 目前選定

- A：`rgb_to_gray.v` v1、`sobel.v` v1（面積最小）
- B：`mean_filter.v`、`median_filter.v`（尚未有 variant）
- C：`window_generator.v` v4.5 目前是 base；`window_generator_v7_5/7_6/8_8.v` 是待選版本

## 注意

- module name 不一定跟檔名一起加版本號；為了讓 top 可以直接替換，版本檔內的
  module name 仍維持 `<module>`。
- 同一個 compile 只能選一個版本，不能同時把 `rgb_to_gray.v` 和
  `rgb_to_gray_v2.v` 放進去，因為兩者都宣告 `rgb_to_gray`。
