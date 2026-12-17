local filename = assert(arg[1], "standalone test path required")
local real_vim = vim
local searchers = assert(package.loaders or package.searchers)

local original = {}

for i, searcher in ipairs(searchers) do
	original[i] = searcher
end

local function clear_searchers()
	for i = #searchers, 1, -1 do
		searchers[i] = nil
	end
end

clear_searchers()

searchers[1] = function(name)
	return package.preload[name] or ("\n\tno preload for " .. name)
end

searchers[2] = function(name)
	local stem = name:gsub("%.", "/")

	for template in package.path:gmatch("[^;]+") do
		local path = template:gsub("%?", function()
			return stem
		end)

		local file = io.open(path, "rb")

		if file then
			file:close()

			local loader, err = loadfile(path)

			if not loader then
				error(err, 0)
			end

			return loader, path
		end
	end

	return "\n\tno Lua file found for " .. name
end

local ok, err = xpcall(function()
	dofile(filename)
end, debug.traceback)

_G.vim = real_vim

clear_searchers()

for i, searcher in ipairs(original) do
	searchers[i] = searcher
end

if not ok then
	error(err, 0)
end
