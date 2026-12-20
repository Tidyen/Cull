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
	_cleaning: boolean,
}

export type Cull = typeof(setmetatable({} :: CullObject, Cull))

function Cull.new(): Cull
	local self = setmetatable({}, Cull)
	self._n = 0
	self._objects = {}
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

function Cull.Add<T>(self: Cull, object: T, cleanupMethod: string?): T
	if self._cleaning then
		error("Cannot call Cull:Add() while cleaning", 2)
	end

	local method = if cleanupMethod then cleanupMethod else getObjectCleanupMethod(object)

	local objects, n = self._objects, self._n
	objects[n + 1] = object
	objects[n + 2] = method
	self._n = n + 2
	
	return object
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

	return self:Add(Cull.new())
end

local function runCleanup(self: any, objects: { [any]: any }, n: number)
	local i = self._i

	while i <= n do
		local object, method = objects[i], objects[i + 1]
		i += 2
		self._i = i

		if method == "Destroy" then
			object:Destroy()
		elseif method == "Disconnect" then
			object:Disconnect()
		elseif method == FN_MARKER then
			object()
		elseif method == THREAD_MARKER then
			task.cancel(object)
		else
			object[method](object)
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
	self._n = 0
	self._cleaning = false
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
