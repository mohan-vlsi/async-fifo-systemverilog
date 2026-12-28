Project: Asynchronous FIFO
Simulator: Cadence Xcelium 20.09-s012
Data width: 8 bits
FIFO depth: 16
Write clock period: 10 ns
Read clock period: 14 ns

Test cases:
1. Reset verification       - PASS
2. FIFO fill                - PASS
3. Full flag detection      - PASS
4. Overflow protection      - PASS
5. FIFO drain               - PASS
6. Data ordering            - 16/16 PASS
7. Empty flag detection     - PASS
8. Underflow protection     - PASS

Reported errors: 0
Simulation finish time: 630 ns
Overall status: PASS

RANDOMIZED CONCURRENT VERIFICATION :

Simulator: Cadence Xcelium 20.09-s012
FIFO width: 8 bits
FIFO depth: 16
Write clock: 10 ns
Read clock: 14 ns (phase shifted)

Randomized traffic duration: 1000 write-clock cycles
Accepted writes: 437
Accepted reads: 437
Data comparisons passed: 437
Maximum reference queue occupancy: 16
Remaining queue: 0
Errors: 0

Result: PASS
