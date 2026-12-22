# TPU-lab
A sized-down TPU for experiments: recreating the architecture at small scale and testing how its parameters and behavior change



### Skewing: delay registers vs control timing
 
Two ways to skew input and deskew output-
 
1. **Delay registers on the data** (what this repo does). `input_skew` and
   `output_deskew` are separate modules with a chain of registers per lane.
   1 flip flop introducing 1 cycle of delay.No control logic.
2. **Control timing.** The controller starts reading row r of the input
   buffer r cycles later, and writes result column c into its buffer or
   accumulator c cycles later, so the data is skewed by when it is moved and
   no delay registers are needed.
for small arrays like this one its fine to use extra flip flops for the delay registers method but if array is large, cost of flipflops increase hence the more complicated control method is used. 
### Latency
To find latency we follow the slowest path, which is the last element of a row, going to the last column:
- Input skew: it is on the last lane, so it is held N-1 cycles.
- Array: N-1 hops right to the last column, plus 1 cycle for the last PE to
  register its sum (N in total).
- Output de-skew: this is the last column, so it gets no extra delay.

