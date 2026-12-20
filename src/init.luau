--!optimize 2
--!strict

-- Cull
-- yoheiyayoi
-- December 20, 2026 (v1.1.0)

--[=[
	@class Cull
	Tracks objects (instances, connections, functions, threads, tables)
	and cleans them all up at once.

	```lua
	local cull = Cull.new()

	cull:Add(Instance.new("Part")) -- destroyed on clean
	cull:Add(workspace.ChildAdded:Connect(print)) -- disconnected on clean
	cull:Connect(workspace.ChildAdded, print) -- disconnected on clean (short version of above)
	cull:Add(function() print("bye") end) -- called on clean
	cull:Add(task.spawn(longLoop)) -- cancelled on clean

	cull:Clean() -- cleans everything, Cull can be reused after
	cull:Destroy() -- cleans everything, Cull can NOT be reused
	```
]=]

local FN_MARKER = newproxy()
local THREAD_MARKER = newproxy()

local Cull = {}
Cull.ClassName = "Cull"
Cull.__index = Cull

--: Types
type CullObject = {
	_n: number,
	_i: number,
	_objects: { [any]: any },
	_keys: { [any]: number },
	_set: { [any]: true },
	_cleaning: boolean,
}

export type Cull = typeof(setmetatable({} :: CullObject, Cull))

--[=[
	@return Cull
	Constructs a new Cull.
]=]
function Cull.new(): Cull
	local self = setmetatable({}, Cull)
	self._n = 0
	self._objects = {}
	self._keys = {}
	self._set = {}
	self._cleaning = false

	return (self :: any)
end

-- Functions

--// helper

local function onError(err: any)
	warn(`Cull Cleanup failed: {debug.traceback(tostring(err), 2)}`)
end

local function getObjectCleanupMethod(object: any): string
	local objType = typeof(object)

	if objType == "Instance" then
		return "Destroy"
	elseif objType == "RBXScriptConnection" then
		return "Disconnect"
	elseif objType == "function" then
		return FN_MARKER
	elseif objType == "table" then
		if type(object.Disconnect) == "function" then
			return "Disconnect"
		elseif type(object.Destroy) == "function" then
			return "Destroy"
		elseif type(object.destroy) == "function" then
			return "destroy"
		end
		error(`Unable to cleanup {object}: missing cleanup method`, 3)
	elseif objType == "thread" then
		return THREAD_MARKER
	end

	error(`Failed to get cleanup function for object {objType}: {tostring(object)}`, 3)
end

--// main

local function detach(self: Cull, key: any, index: number)
	local objects = self._objects
	self._keys[key] = nil

	objects[index] = nil
	objects[index + 1] = false -- tombstone

	-- trim trailing tombstones so the array doesn't grow forever
	local n = self._n
	while n > 0 and objects[n] == false do
		objects[n] = nil
		objects[n - 1] = nil
		n -= 2
	end
	self._n = n
end

--[=[
	@param object any -- Object to track
	@param cleanupMethod string? -- Optional cleanup method name override
	@param key any? -- Optional key to find the object later
	@return object: any
	Adds an object to the Cull and returns it.

	| Type | Cleanup |
	| ---- | ------- |
	| `Instance` | `object:Destroy()` |
	| `RBXScriptConnection` | `object:Disconnect()` |
	| `function` | `object()` (run in its own thread) |
	| `thread` | `task.cancel(object)` |
	| `table` | `:Disconnect()`, `:Destroy()` or `:destroy()` |
	| any `cleanupMethod` | `object:<cleanupMethod>()` |

	If `key` is already in use, the old object is cleaned up and replaced.

	```lua
	local part = cull:Add(Instance.new("Part"))
	cull:Add(someTable, "DoSomething")      -- calls someTable:DoSomething()
	cull:Add(Instance.new("Sound"), nil, "Music") -- store under a key
	```
]=]
function Cull.Add<T>(self: Cull, object: T, cleanupMethod: string?, key: string?): T
	if self._cleaning then
		error("Cannot call Cull:Add() while cleaning", 2)
	end

	if object == nil then
		error("Cull:Add() failed because object is nil", 2)
	end

	if self._set[object] then
		error(`Cull:Add() failed because object {tostring(object)} is already added`, 2)
	end

	if key ~= nil then
		if typeof(key) ~= "string" then
			error(`Cull:Add() failed because key {tostring(key)} is not a string`, 2)
		elseif key == "" then
			error("Cull:Add() failed because key is an empty string", 2)
		elseif self._keys[key] then
			error(`Cull:Add() failed because key {key} is already in use`, 2)
		end
	end

	local method = if cleanupMethod then cleanupMethod else getObjectCleanupMethod(object)

	local objects, n = self._objects, self._n
	objects[n + 1] = object
	objects[n + 2] = method
	self._n = n + 2
	self._set[object] = true

	if key ~= nil then
		self._keys[key] = n + 1
	end

	return object :: T
end

--[=[
	@param key any
	@return any?
	Returns the object stored under `key`, or `nil`.

	```lua
	cull:Add(sound, nil, "Music")
	cull:Get("Music"):Play()
	```
]=]
function Cull.Get(self: Cull, key: any): any?
	local index = self._keys[key]
	return index and self._objects[index]
end

--[=[
	Clones the instance and adds the clone. Shorthand for
	`cull:Add(instance:Clone())`.
]=]
function Cull.Clone<T>(self: Cull, object: T): T
	if self._cleaning then
		error("Cannot call Cull:Clone() while cleaning", 2)
	end

	return self:Add((object :: Instance):Clone())
end

--[=[
	@return Cull
	Creates a new Cull and adds it to this one. Cleaning the parent
	cleans the child too. Does NOT copy any objects.

	```lua
	local sub = cull:Extend()
	cull:Clean() -- also cleans `sub`
	```
]=]
function Cull.Extend(self: Cull): Cull
	if self._cleaning then
		error("Cannot call Cull:Extend() while cleaning", 2)
	end

	return self:Add(Cull.new(), "Destroy")
end

local function clean(object: any, method: any)
	if method == "Destroy" then
		object:Destroy()
	elseif method == "Disconnect" then
		object:Disconnect()
	elseif method == FN_MARKER then
		task.spawn(xpcall, object, onError)
	elseif method == THREAD_MARKER then
		if coroutine.running() == object or not pcall(task.cancel, object) then
			task.defer(task.cancel, object)
		end
	else
		object[method](object)
	end
end

local function runCleanup(self: Cull, objects: { [any]: any }, n: number)
	local i = self._i

	while i <= n do
		local object, method = objects[i], objects[i + 1]
		i += 2
		self._i = i

		if method then
			clean(object, method)
		end
	end
end

--[=[
	Cleans up everything in the Cull, in the order it was added.
	Errors in one cleanup are warned, and the rest still run.
	The Cull can be used again afterwards.
]=]
function Cull.Clean(self: Cull)
	if self._cleaning then
		return
	end

	self._cleaning = true
	self._i = 1

	local objects, n = self._objects, self._n

	while self._i <= n do
		xpcall(runCleanup, onError, self, objects, n)
	end

	table.clear(objects)
	table.clear(self._keys)
	self._n = 0
	self._cleaning = false
end

--[=[
	@param signal RBXScriptSignal
	@param fn (...any) -> ()
	@return RBXScriptConnection
	Connects `fn` to `signal` and adds the connection.
	Shorthand for `cull:Add(signal:Connect(fn))`.

	```lua
	cull:Connect(workspace.ChildAdded, function(child)
		print(child.Name)
	end)
	```
]=]
function Cull.Connect(self: Cull, signal: any, fn: (...any) -> ())
	if self._cleaning then
		error("Cannot call Cull:Connect() while cleaning", 2)
	end

	return self:Add(signal:Connect(fn))
end

--[=[
	@param ins Instance
	Destroys the Cull automatically when `ins` is destroyed.
	Errors if `ins` is not a descendant of `game`.

	```lua
	cull:AttachToInstance(script.Parent)
	```
]=]
function Cull.AttachToInstance(self: Cull, ins: Instance)
	if self._cleaning then
		error("Cannot call Cull:AttachToInstance() while cleaning", 2)
	elseif not ins:IsDescendantOf(game) then
		error("Instance is not a descendant of the game hierarchy", 2)
	end

	return self:Connect(ins.Destroying, function()
		self:Destroy()
	end)
end

--[=[
	@param key any
	@return boolean
	Removes the object stored under `key` AND cleans it up.
	Returns `false` if the key doesn't exist.

	```lua
	cull:Add(sound, nil, "Music")
	cull:Remove("Music") -- sound is destroyed
	```
]=]
function Cull.Remove(self: Cull, key: any): boolean
	if self._cleaning then
		error("Cannot call Cull:Remove() while cleaning", 2)
	end

	local index = self._keys[key]
	if not index then
		return false
	end

	local objects = self._objects
	local object, method = objects[index], objects[index + 1]
	detach(self, key, index)

	local ok, err = pcall(clean, object, method)
	if not ok then
		onError(err)
	end

	return true
end

--[=[
	@param key any
	@return any?
	Removes the object stored under `key` WITHOUT cleaning it up, and
	returns it. Use this when you want to take ownership back.

	```lua
	cull:Add(part, nil, "Part")
	local part = cull:Pop("Part") -- part is still alive
	```
]=]
function Cull.Pop(self: Cull, key: any): any?
	if self._cleaning then
		error("Cannot call Cull:Pop() while cleaning", 2)
	end

	local index = self._keys[key]
	if not index then
		return nil
	end

	local object = self._objects[index]
	detach(self, key, index)

	return object
end

--[=[
	Cleans everything, then makes the Cull unusable.
	Use `Clean` instead if you want to reuse it.
]=]
function Cull.Destroy(self: Cull)
	if self._cleaning then
		warn("Cull:Destroy() called while cleaning. This will not destroy the Cull.")
		return
	end

	self:Clean()
	table.clear(self)
	setmetatable(self, nil)
end

return Cull :: Cull
