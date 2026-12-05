from collections import Counter
from pathlib import Path
import re

def inspect(path):
    net = path.read_text()
    gates = {}
    for cell, name, ports in re.findall(r'^\s*(\w+)\s+(\S+)\s+\(\s*(\.[^;]+)\);', net, re.M):
        pins = dict(re.findall(r'\.(\w+)\(\s*([^()]*?)\s*\)', ports))
        gates[name] = (cell, pins)

    group = Counter()
    for name, (cell, pins) in gates.items():
        if cell == 'DFFTRX1' or re.fullmatch(r'\\(?:delay_line_reg\[1\]|w8_reg)\[\d+\]', name):
            group[cell, name.split('[')[0]] += 1
            assert pins['CK'] == 'clk'
            print(cell, name, pins)
    print('Groups:', sorted(group.items()))
    drivers = {pins['Y']: (cell,pins) for cell,pins in gates.values() if 'Y' in pins}
    rns = sorted({p['RN'] for c,p in gates.values() if c == 'DFFTRX1'})
    for node in rns:
        print('RN driver', node, drivers[node])
    return gates, drivers

print('V4.4')
inspect(Path('../V4_4/v4_4_window_generator_syn.v'))
print('\nV4.5')
gates, drivers = inspect(Path('v4_5_window_generator_syn.v'))
connections = {}
for name, (kind, pins) in gates.items():
    match = re.fullmatch(r'\\delay_line_reg\[1\]\[(\d+)\]', name)
    if match:
        bit = match[1]
        assert kind == 'DFFQX1' and pins['D'] == 'pixel_in[' + bit + ']' and 'RN' not in pins
    if kind == 'DFFTRX1':
        match = re.fullmatch(r'\\w([0-8])_reg\[(\d+)\]', name)
        assert match and 'QN' not in pins
        index, bit = map(int, match.groups())
        if index == 8:
            assert pins['D'] == 'pixel_in[%d]' % bit
        connections[index,bit] = pins['RN']
assert set(connections) == {(i,b) for i in (0,1,2,3,5,6,7,8) for b in range(8)}
assert sum(c == 'DFFQX1' and re.fullmatch(r'\\delay_line_reg\[1\]\[\d+\]', n) is not None for n,(c,p) in gates.items()) == 8

complements = {p['QN']: p['Q'] for c,p in gates.values()
               if 'QN' in p and 'Q' in p}

def value(net, row, col):
    if net in complements:
        return not value(complements[net], row, col)
    match = re.fullmatch(r'(row|col)\[(\d+)\]', net)
    if match:
        return bool((row if match[1] == 'row' else col) & (1 << int(match[2])))
    cell, pins = drivers[net]
    args = [value(n,row,col) for p,n in pins.items() if p != 'Y']
    if cell.startswith(('CLKINV','INV')):
        return not args[0]
    if cell.startswith('NAND'):
        return not all(args)
    if cell.startswith('NOR'):
        return not any(args)
    if cell.startswith('AND'):
        return all(args)
    if cell.startswith('OR'):
        return any(args)
    raise ValueError((net, cell, pins))

for y in range(128):
    for x in range(128):
        for tap in (0,1,2,3,5,6,7,8):
            dy, dx = tap // 3 - 1, tap % 3 - 1
            expected = 0 <= y+dy < 128 and 0 <= x+dx < 128
            for rn in {connections[tap,bit] for bit in range(8)}:
                assert value(rn,y,x) == expected, (y,x,tap,rn)
print('PASS: all 64 RN pins match expected boundary masks at all 16384 coordinates.')
