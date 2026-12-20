# Cull
🧹 Roblox cleanup library.⚡ Ultra fast and safer Janitor/Trove/Maid alternative.

Inspiration from Broon, Trove
[Broom](https://github.com/breadboardengineer1234/Broom) is great for performance, but not so great when it comes to safety, so I decided to make my own that fix many bugs.

# Benchmark
Benchmark code at :
tested on low-end laptop (ASUS TUF FX505DT with Ryzen 7 3750H)

### Add Test
| Cleanup Tool | Time Taken (ms) 
|--------------|--------------
| Broom | 10.32
| **Cull** | 27.06
| Maid | 29.54
| Janitor | 54.69
| Trove | 59.69
| Scythe | 65.77

### Cleanup Test

| Cleanup Tool | Time Taken (ms) 
|--------------|--------------
| **Cull** | 8.15
| Broom | 9.17
| Scythe | 17.27
| Trove | 21.65
| Maid | 3,604.50
| Janitor | 7,902.75

### Total Time (Add + Cleanup)

| Rank | Cleanup Tool | Time (ms)
|----|---------|------
| 1 | Broom | 19.49
| 2 | **Cull** | 35.21
| 3 | Trove | 81.34
| 4 | Scythe | 83.04
| 5 | Maid | 3,634.04
| 6 | Janitor | 7,957.44

### GC (Gabage Collector) Test

| Cleanup Tool | Average FPS
|--------------|--------------
| Broom | 48.02
| **Cull** | 24.12
| Trove | 16.41
| Scythe | 12.62
| Maid | 2.54
| Janitor | 1.23
