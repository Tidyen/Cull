--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local packages = ReplicatedStorage.Packages

local Broom = require(packages.Broom)
local Brooming = require(packages.Brooming)
local Signal = require(packages.UsefulSignal)
local Janitor = require(packages.Janitor)
local Maid = require(packages.Maid)
local Trove = require(packages.Trove)
local Cull = require(packages.Cull)
local Scythe = require(packages.Scythe)

--:: TYPES

type CleanerInfo = {
	new: () -> any,

	add: string?,
	cleanup: string?,
	destroy: string?,

	addMethod: ((any, any) -> ())?,
	cleanupMethod: ((any) -> ())?,
	destroyMethod: ((any) -> ())?,
}

type Result = {
	Name: string,

	Add: number,
	Clean: number,
	Total: number,
	FPS: number,

	AddRank: number,
	CleanRank: number,
	TotalRank: number,
	FPSRank: number,

	Wins: number,
}

type Metric = "Add" | "Clean" | "Total" | "FPS"
type Rank = "AddRank" | "CleanRank" | "TotalRank" | "FPSRank"

--:: MODULES

local modules: {[string]: CleanerInfo} = {
	Janitor = {
		new = Janitor.new,

		addMethod = function(cleanObj: Janitor.Janitor, object: any)
			cleanObj:Add(object, "Disconnect")
		end,

		cleanup = "Cleanup",
		destroy = "Destroy",
	},

	Trove = {
		new = Trove.new,
		add = "Add",
		cleanup = "Clean",
		destroy = "Destroy",
	},

	Broom = {
		new = Broom.new,
		add = "add",
		cleanup = "cleanup",
		destroy = "destroy",
	},

	Maid = {
		new = Maid.new,		
		add = "GiveTask",	
		cleanup = "DoCleaning",		
		destroy = "Destroy",
	},

	Cull = {
		new = Cull.new,
		add = "Add",
		cleanup = "Clean",
		destroy = "Destroy",
	},

	Scythe = {
		new = Scythe.scope,

		addMethod = function(cleanObj: Scythe.Scope, object: any)
			Scythe.add(cleanObj, object)
		end,

		cleanupMethod = function(cleanObj: Scythe.Scope)
			Scythe.clean(cleanObj)
		end,

		destroyMethod = function(cleanObj: Scythe.Scope)
			Scythe.destroy(cleanObj)
		end,
	},
}

--:: ORIGINAL FIXTURES

local a = Cull.new()
local part = Instance.new("Part")

--:: METHOD RESOLUTION

local function getMethod(
	name: string,
	cleanObj: any,
	methodName: string,
	fallbackName: string
): any

	local info: any = modules[name]
	local method = info[methodName]

	if method then
		method = cleanObj[method]
	else
		method = info[fallbackName]
	end

	return method
end

--:: BENCHMARK TESTS

local function add(name: string, amount: number): number
	local info = modules[name]
	local cleanObj = info.new()

	local add = getMethod(name, cleanObj, "add", "addMethod")
	local destroy = getMethod(name, cleanObj, "destroy", "destroyMethod")

	local total = 0

	for i = 1, amount do
		local signal = Signal.new()

		local conn = signal:Connect(function()

		end)

		local t0 = os.clock()

		add(cleanObj, conn)

		total += os.clock() - t0
	end

	destroy(cleanObj)

	return total
end

local function cleanup(name: string, amount: number): number
	local info = modules[name]
	local cleanObj = info.new()

	local add = getMethod(name, cleanObj, "add", "addMethod")
	local cleanup = getMethod(name, cleanObj, "cleanup", "cleanupMethod")

	for i = 1, amount do
		local item = {
			Disconnect = function() end,
		}

		add(cleanObj, item)
	end

	local t0 = os.clock()

	cleanup(cleanObj)

	return os.clock() - t0
end

local function gcTest(
	name: string,
	count: number,
	iterations: number,
	duration: number
): number

	local objects = table.create(count)

	for i = 1, count do
		objects[i] = {
			Disconnect = function() end,
		}
	end

	local info = modules[name]
	local new = info.new

	local numFrames = 0
	local elapsed = 0

	local conn = RunService.Heartbeat:Connect(function(dt)
		for i = 1, iterations do
			local cleanObj = new()

			local add = getMethod(name, cleanObj, "add", "addMethod")
			local destroy = getMethod(name, cleanObj, "destroy", "destroyMethod")

			for _, obj in objects do
				add(cleanObj, obj)
			end

			destroy(cleanObj)
		end

		numFrames += 1
		elapsed += dt
	end)

	task.wait(duration)

	conn:Disconnect()

	return numFrames / elapsed
end

--:: OUTPUT

local WIDTH = 64
local LINE = string.rep("-", WIDTH)

local function section(name: string)
	local title = " " .. name .. " "
	local remaining = math.max(0, WIDTH - #title)

	local left = math.floor(remaining / 2)
	local right = remaining - left

	print(
		"\n"
			.. string.rep("—", left)
			.. title
			.. string.rep("—", right)
	)
end

local function formatNumber(value: number): string
	local formatted = tostring(value)

	while true do
		local count: number

		formatted, count = string.gsub(
			formatted,
			"^(-?%d+)(%d%d%d)",
			"%1,%2"
		)

		if count == 0 then
			break
		end
	end

	return formatted
end

--:: RANKING

local function sortResults(
	results: {Result},
	metric: Metric,
	descending: boolean?
): {Result}

	local sorted = table.clone(results)

	table.sort(sorted, function(a, b)
		local first = a[metric]
		local second = b[metric]

		if first == second then
			return a.Name < b.Name
		end

		if descending then
			return first > second
		end

		return first < second
	end)

	return sorted
end

local function assignRanks(
	results: {Result},
	metric: Metric,
	rank: Rank,
	descending: boolean?
)
	local sorted = sortResults(results, metric, descending)

	for index, result in sorted do
		result[rank] = index

		if index == 1 then
			result.Wins += 1
		end
	end
end

local function printMetric(results: {Result}, metric: Metric, descending: boolean?)
	local sorted = sortResults(results, metric, descending)
	local isFPS = metric == "FPS"
	local lines = {
		string.format("%-6s %-14s %14s", "Rank", "Module", if isFPS then "FPS" else "Time (ms)"),
		LINE,
	}

	for index, result in sorted do
		local value = result[metric]
		table.insert(lines, string.format(
			"#%-5d %-14s %14.4f",
			index,
			result.Name,
			if isFPS then value else value * 1000
			))
	end

	print(table.concat(lines, "\n"))
end

local function printPerformance(results: {Result})
	local sorted = sortResults(results, "Total")

	section("PERFORMANCE")

	print(string.format(
		"%-5s %-12s %13s %13s %13s",
		"Rank",
		"Module",
		"Add (ms)",
		"Clean (ms)",
		"Total (ms)"
		))

	print(LINE)

	for index, result in sorted do
		print(string.format(
			"#%-4d %-12s %13.4f %13.4f %13.4f",
			index,
			result.Name,
			result.Add * 1000,
			result.Clean * 1000,
			result.Total * 1000
			))
	end
end

local function printGC(results: {Result})
	local sorted = sortResults(results, "FPS", true)

	section("GC PERFORMANCE")

	print(string.format(
		"%-5s %-16s %12s %15s",
		"Rank",
		"Module",
		"FPS",
		"Frame (ms)"
		))

	print(LINE)

	for index, result in sorted do
		local frameTime = if result.FPS > 0
			then 1000 / result.FPS
			else math.huge

		print(string.format(
			"#%-4d %-16s %12.3f %15.4f",
			index,
			result.Name,
			result.FPS,
			frameTime
			))
	end
end

local function formatRank(rank: number): string
	if rank == 0 then
		return "-"
	end

	return "#" .. tostring(rank)
end

local function printLeaderboard(
	results: {Result},
	metricCount: number
)
	local sorted = table.clone(results)

	table.sort(sorted, function(a, b)
		if a.Wins ~= b.Wins then
			return a.Wins > b.Wins
		end

		if a.Total ~= b.Total then
			return a.Total < b.Total
		end

		if a.FPS ~= b.FPS then
			return a.FPS > b.FPS
		end

		return a.Name < b.Name
	end)

	section("LEADERBOARD")

	print(string.format(
		"%-14s %7s %7s %7s %7s %9s",
		"Module",
		"Add",
		"Clean",
		"Total",
		"GC",
		"Wins"
		))

	print(LINE)

	for _, result in sorted do
		print(string.format(
			"%-14s %7s %7s %7s %7s %9s",
			result.Name,
			formatRank(result.AddRank),
			formatRank(result.CleanRank),
			formatRank(result.TotalRank),
			formatRank(result.FPSRank),
			string.format("%d/%d", result.Wins, metricCount)
			))
	end

	return sorted[1]
end

local function printWinner(
	results: {Result},
	label: string,
	metric: Metric,
	descending: boolean?
)
	local winner = sortResults(results, metric, descending)[1]

	local value = winner[metric]
	local unit = "ms"

	if metric == "FPS" then
		unit = "FPS"
	else
		value *= 1000
	end

	print(string.format(
		"%-16s %-14s %12.4f %s",
		label,
		winner.Name,
		value,
		unit
		))
end

--:: BENCHMARK

local function bench(
	count: number,
	runAddCleanupTest: boolean?,
	runGCTest: boolean?
)
	local results: {Result} = {}
	local metricCount = 0

	local runPerformance = runAddCleanupTest ~= false
	local runGC = runGCTest ~= false

	for name in modules do
		table.insert(results, {
			Name = name,

			Add = 0,
			Clean = 0,
			Total = 0,
			FPS = 0,

			AddRank = 0,
			CleanRank = 0,
			TotalRank = 0,
			FPSRank = 0,

			Wins = 0,
		})
	end

	local moduleCount = #results

	section("BENCHMARK")

	print(string.format("Modules       : %d", moduleCount))
	print(string.format("Tasks         : %s", formatNumber(count)))
	print(string.format("Performance   : %s", tostring(runPerformance)))
	print(string.format("GC Test       : %s", tostring(runGC)))

	if runGC then
		print("GC Tasks      : 10,000")
		print("GC Iterations : 10")
		print("GC Duration   : 10 seconds / module")
	end

	if runPerformance then
		metricCount += 3

		section("ADD TEST")

		for _, result in results do
			task.wait(1)

			result.Add = add(result.Name, count)

		end

		printMetric(results, "Add")

		section("CLEANUP TEST")

		task.wait(2)

		for _, result in results do
			task.wait(1)

			result.Clean = cleanup(result.Name, count)
			result.Total = result.Add + result.Clean

		end

		printMetric(results, "Clean")

		assignRanks(results, "Add", "AddRank")
		assignRanks(results, "Clean", "CleanRank")
		assignRanks(results, "Total", "TotalRank")
	end

	if runGC then
		metricCount += 1

		section("GC TEST")

		for _, result in results do
			task.wait(3)

			result.FPS = gcTest(result.Name, 10_000, 10, 10)

		end

		printMetric(results, "FPS", true)

		assignRanks(results, "FPS", "FPSRank", true)
	end

	--:: FINAL REPORT

	if runPerformance then
		printPerformance(results)
	end

	if runGC then
		printGC(results)
	end

	if metricCount > 0 then
		local winner = printLeaderboard(results, metricCount)

		section("WINNERS")

		if runPerformance then
			printWinner(results, "Add", "Add")
			printWinner(results, "Cleanup", "Clean")
			printWinner(results, "Total", "Total")
		end

		if runGC then
			printWinner(results, "GC FPS", "FPS", true)
		end

		print(LINE)

		print(string.format(
			"%-16s %-14s %12s",
			"Overall",
			winner.Name,
			string.format("%d/%d Wins", winner.Wins, metricCount)
			))
	end

	section("BENCHMARK COMPLETE")
end

--:: START

task.wait(3)

bench(100_000, true, true)
