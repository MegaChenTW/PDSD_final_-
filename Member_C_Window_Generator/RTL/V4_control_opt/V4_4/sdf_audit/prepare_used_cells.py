from pathlib import Path
import re

library = Path('tsmc13.v').read_text()
sdf = Path('v4_4_window_generator_syn.sdf').read_text()
used = set(re.findall(r'\(CELLTYPE "([^"]+)"\)', sdf))
models = dict(re.findall(r'^module (\w+)\b(.*?^endmodule[^\n]*)', library, re.S | re.M))
parts = ['`timescale 1ns/1ps']
parts.extend(re.findall(r'^primitive \w+\b.*?^endprimitive[^\n]*', library, re.S | re.M))
for cell in sorted(used & models.keys()):
    parts.extend(('`celldefine', 'module ' + cell + models[cell], '`endcelldefine'))
Path('sdf_audit/used_cells.v').write_text('\n'.join(parts) + '\n')
print('Library cell types:', len(used & models.keys()))
print('Non-library types:', ', '.join(sorted(used - models.keys())))
tb = Path('tb_window_generator128x128.v').read_text()
tb = tb.replace('./tsmc13.v', './sdf_audit/used_cells.v')
tb = tb.replace('v4_4_sdf_annotation.log', 'sdf_audit/used_cells_annotation.log')
Path('sdf_audit/tb_used_cells.v').write_text(tb)
