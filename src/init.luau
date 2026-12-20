--!optimize 2
--!strict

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
	_cleaning: boolean,
}

export type Cull = typeof(setmetatable({} :: CullObject, Cull))

function Cull.new(): Cull
	local self = setmetatable({}, Cull)
	self._n = 0
	self._objects = {}
	self._keys = {}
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

function Cull.Add<T>(self: Cull, object: T, cleanupMethod: string?, key: any?): T
	if self._cleaning then
		error("Cannot call Cull:Add() while cleaning", 2)
	end

	local method = if cleanupMethod then cleanupMethod else getObjectCleanupMethod(object)

	-- adding with an existing key replaces (and cleans) the old object
	if key ~= nil and self._keys[key] then
		self:Remove(key)
	end

	local objects, n = self._objects, self._n
	objects[n + 1] = object
	objects[n + 2] = method
	self._n = n + 2

	if key ~= nil then
		self._keys[key] = n + 1
	end

	return object
end

function Cull.Get(self: Cull, key: any): any?
	local index = self._keys[key]
	return index and self._objects[index]
end


function Cull.Clone<T>(self: Cull, object: T): T
	if self._cleaning then
		error("Cannot call Cull:Clone() while cleaning", 2)
	end

	return self:Add((object :: Instance):Clone())
end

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

function Cull.Connect(self: Cull, signal: any, fn: (...any) -> ())
	if self._cleaning then
		error("Cannot call Cull:Connect() while cleaning", 2)
	end

	return self:Add(signal:Connect(fn))
end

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

-- remove by key AND run its cleanup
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

-- remove by key WITHOUT cleanup, returns the object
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

function Cull.Destroy(self: Cull)
	if self._cleaning then
		return
	end

	self:Clean()
	table.clear(self)
	setmetatable(self, nil)
end

return Cull :: Cull
