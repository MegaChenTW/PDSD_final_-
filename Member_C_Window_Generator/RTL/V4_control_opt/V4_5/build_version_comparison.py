from pathlib import Path
from decimal import Decimal
import re

sources = [
    ('V1', 'Baseline，保留 reset 與 shift enable', 'baseline_v1/v1_replay', 'V4.5 期間在獨立目錄以原 V1 RTL 重跑 DC'),
    ('V2', '移除 Data Reset', '../../V2_no_data_reset/v2', '既有 DC 報告'),
    ('V3.1', '移除 Delay-Line Shift Enable', '../../V3_no_shift_enable/v3_1', '既有 DC 報告'),
    ('V3.2', '移除 Output Register Enable', '../../V3_no_shift_enable/v3_2', '既有 DC 報告'),
    ('V4.1', 'Saturating Step Counter', '../V4_1/v4_1', '既有 DC 報告'),
    ('V4.2', '移除 Window Counter', '../V4_2/v4_2', '既有 DC 報告'),
    ('V4.3', '移除 Input Counter', '../V4_3/v4_3', '既有 DC 報告'),
    ('V4.4', '簡化 Window Ready 與座標控制', '../V4_4/v4_4', '既有 DC 報告'),
    ('V4.5', '移除 Dummy Data MUX', 'v4_5', '本次 DC 報告'),
]

def get(pattern, text):
    return re.search(pattern, text, re.M).group(1)

rows = []
for version, change, prefix, source in sources:
    a = Path(prefix + '_area.rpt').read_text()
    p = Path(prefix + '_power.rpt').read_text()
    t = Path(prefix + '_timing.rpt').read_text()
    area = get(r'^Total cell area:\s+(\d+\.\d+)', a)
    comb = get(r'^Combinational area:\s+(\d+\.\d+)', a)
    seq = get(r'^Number of sequential cells:\s+(\d+)', a)
    arrival = get(r'^\s*data arrival time\s+(\d+\.\d+)', t)
    slack = get(r'^\s*slack \(\w+\)\s+(-?\d+\.\d+)', t)
    power = get(r'^Total\s+.*?\s(\d+\.\d+) mW\s*$', p)
    cost = Decimal(area) * Decimal(arrival) * Decimal(power)
    rows.append((version,change,area,comb,seq,arrival,slack,power,cost,source,prefix))

with Path('v1_to_v4_5_comparison.md').open('w') as f:
    f.write('''# Window Generator V1 至 V4.5 成果總表

以下為各版單元 DC 合成輸出。Area、cell 數與 timing 為報告原值，Power 為 DC 模型估算，未用實際切換活動量測。V1 的數據為本次在 V4_5/baseline_v1 隔離重跑原 V1 RTL。V2 至 V4.4 直接取歷史報告，未重新合成。不同版本的功能合約、歷史工具 session 設定可能不同，例如 V1 支援輸入 bubble，後續版本以連續輸入為前提。

未找到可核實的官方 top-level Cost 公式及完整 top-level 約束。因此推算欄使用明示的單元比較指標 **Total Cell Area × worst data arrival (ns) × DC Total Power (mW)**，並以重跑的 V1 正規化。此指標使用報告顯示精度，並非官方 Cost 或最佳可用時脈。

| 版本 | 主要修改 | Total Cell Area | Comb. Area | Seq. Cells | Arrival ns | Slack ns | DC Power mW | 推算 Cost | V1 = 100% |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
''')
    for version,change,area,comb,seq,arrival,slack,power,cost,source,prefix in rows:
        f.write(f'| {version} | {change} | {area} | {comb} | {seq} | {arrival} | {slack} | {power} | {cost:.2f} | {cost/rows[0][8]*100:.2f}% |\n')
    f.write('\n## 報告來源\n\n')
    for version,_,_,_,_,_,_,_,_,source,prefix in rows:
        f.write(f'- {version}：{source}。報告前綴 `{prefix}`，後綴為 `_area.rpt`、`_timing.rpt`、`_power.rpt`。\n')
