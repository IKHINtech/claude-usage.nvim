-- Actual lazy.nvim and Lualine smoke test. See CI; dependencies must exist locally.
local root = vim.fn.getcwd()
local lazy = assert(vim.env.CLAUDE_USAGE_TEST_LAZY, "missing lazy.nvim path")
local lualine = assert(vim.env.CLAUDE_USAGE_TEST_LUALINE, "missing Lualine path")
vim.go.loadplugins = true
vim.opt.runtimepath:prepend(lazy)
local tmp = vim.fn.tempname()
vim.fn.mkdir(tmp .. "/claude/projects", "p")
local specs = dofile(root .. "/examples/lazyvim.lua")

specs[1].dir = root
specs[2].dir = lualine
specs[2].dependencies[1].dir = root
specs[1].opts.config_dir = tmp .. "/claude"
specs[1].opts.cache_dir = tmp .. "/cache"
specs[1].opts.refresh_interval = 3600
-- Merge the shipped optional integration with a real Lualine base spec.
require("lazy").setup({
	{
		dir = lualine,
		name = "lualine.nvim",
		lazy = true,
		opts = { sections = { lualine_x = { "encoding", "filetype" } } },
	},
	specs[1],
	specs[2],
}, {
	root = tmp .. "/plugins",
	lockfile = tmp .. "/lazy-lock.json",
	checker = { enabled = false },
	change_detection = { enabled = false },
	install = { missing = false },
	performance = { rtp = { reset = false } },
})
vim.o.columns = 120
vim.o.lines = 40
assert(vim.fn.exists(":Lazy") == 2, "lazy.nvim did not initialize")

assert(vim.fn.exists(":ClaudeUsageRoom") == 2, "lazy.nvim did not register ClaudeUsageRoom")

vim.cmd("ClaudeUsageRoom")
local core = require("claude-usage")
assert(core.version == "1.0.0")
assert(vim.wait(10000, function()
	return core.get().updated_at ~= nil and not core.get().running
end, 20))
assert(table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n"):find("ORBIT ROOM", 1, true))
vim.cmd("ClaudeUsageClose")
require("lazy").load({ plugins = { "lualine.nvim" } })
local cfg = require("lualine").get_config()
local count = 0
for _, component in ipairs(cfg.sections.lualine_x) do
	if type(component) == "table" and component[1] == require("claude-usage.statusline").compact_text then
		count = count + 1
	end
end
assert(count == 1, "shipped Lualine component missing or duplicated")
local names = {}
for _, v in ipairs(cfg.sections.lualine_x) do
	names[type(v) == "table" and v[1] or v] = true
end
assert(names.encoding and names.filetype)
core.stop()
vim.fn.delete(tmp, "rf")
print("PASS real lazy.nvim + Lualine integration")
