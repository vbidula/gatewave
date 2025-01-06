import numpy as np

def save_table(fname, table):
    with open(fname, "w") as f:
        for i, val in enumerate(table):
            f.write(f"{val}, ")
            if (i + 1) % 15 == 0:
                f.write(f"\n")

nsamples = 32
ampl = 127
t = np.linspace(0, 1 - 1/nsamples, nsamples)

sin_table = np.round(np.sin(2 * np.pi * t) * ampl).astype(np.int8)

save_table("sin_table.dat", sin_table)

