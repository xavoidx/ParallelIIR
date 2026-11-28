from FilterSimulation import ParallelFilter

pf = ParallelFilter(6/8, 0, 0, 4)

inputs = [0xA, 0x2, 0x3, 0x4, 0x5, 0x6, 0x7, 0x8]

y = pf.serialPassEWMA_FP(inputs, 0x4)

for out in y:
    print(f"{hex(out)}, ", end="")