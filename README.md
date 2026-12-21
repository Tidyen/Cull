# <p align="center" style="display: flex; align-items: center; justify-content: center; gap: 12px; font-size: 32px; font-weight: bold;">

# &#x20; <img src="assets/logo.png" alt="Cull" width="50">

# &#x20; Cull

# </p>

# 

# <p align="center">

# &#x20; 🧹 Roblox cleanup library.⚡ Ultra fast and safer Janitor/Trove/Maid alternative.

# </p>

# 

# \# Detail

# Inspiration from Broon, Trove

# 

# \[Broom](https://github.com/breadboardengineer1234/Broom) is great for performance, but not so great when it comes to safety, so I decided to make my own that fix many bugs.

# 

# \# Install

# Roblox Creator Store : \[Get it here!](https://create.roblox.com/store/asset/133217707761038)

# 

# Put `Cull.rbxm` in `ReplicatedStorage/Packages/Cull`, then require it.

# 

# ```luau

# local Cull = require(game.ReplicatedStorage.Packages.Cull)

# ```

# 

# For Wally:

# 

# ```toml

# \[dependencies]

# Cull = "yoheiyayoi/cull@^1.1.0"

# ```

# 

# For Ember:

# ```toml

# \[dependencies]

# Cull = { name = "yoheiyayoi/cull", version = "^1.1.0", index = "wally" }

# 

# \[indices]

# wally = "https://github.com/UpliftGames/wally-index"

# ```

# 

# \# Using It

# ```luau

# local cleaner = Cull.new()

# 

# local part = Instance.new("Part")

# cleaner:Add(part)

# 

# cleaner:Clean() -- Cleans up all registered objects

# cleaner:Destroy() -- Cleans up and destroys the Cull instance

# 

# \-- Each function in the module also includes comments explaining how to use it

# ```

# 

# \# Benchmark

# Benchmark code : \[Here](https://github.com/yoheiyayoi/Cull/blob/master/benchmarks/test.luau)

# 

# tested on low-end laptop (ASUS TUF FX505DT with Ryzen 7 3750H)

# 

# \### Add Test

# | Cleanup Tool | Time Taken (ms) 

# |--------------|--------------

# | Broom | 10.32

# | \*\*Cull\*\* | 27.06

# | Maid | 29.54

# | Janitor | 54.69

# | Trove | 59.69

# | Scythe | 65.77

# 

# \### Cleanup Test

# 

# | Cleanup Tool | Time Taken (ms) 

# |--------------|--------------

# | \*\*Cull\*\* | 8.15

# | Broom | 9.17

# | Scythe | 17.27

# | Trove | 21.65

# | Maid | 3,604.50

# | Janitor | 7,902.75

# 

# \### Total Time (Add + Cleanup)

# 

# | Rank | Cleanup Tool | Time (ms)

# |----|---------|------

# | 1 | Broom | 19.49

# | 2 | \*\*Cull\*\* | 35.21

# | 3 | Trove | 81.34

# | 4 | Scythe | 83.04

# | 5 | Maid | 3,634.04

# | 6 | Janitor | 7,957.44

# 

# \### GC (Gabage Collector) Test

# 

# | Cleanup Tool | Average FPS

# |--------------|--------------

# | Broom | 48.02

# | \*\*Cull\*\* | 24.12

# | Trove | 16.41

# | Scythe | 12.62

# | Maid | 2.54

# | Janitor | 1.23



