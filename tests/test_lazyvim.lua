-- Spec contract test without a running LazyVim; preserves existing Lualine opts.
package.path="./lua/?.lua;./lua/?/init.lua;"..package.path
_G.vim={fn={expand=function(s)return s end},o={columns=120},bo={filetype="lua"}}
local specs=dofile("examples/lazyvim.lua")
assert(specs[1].main=="claude-usage" and specs[1].event=="VeryLazy")
assert(table.concat(specs[1].cmd,","):find("ClaudeUsageRoom",1,true))
assert(table.concat(specs[1].cmd,","):find("ClaudeUsageReindex",1,true))
assert(specs[1].keys==nil,"must not impose global keys")
local opts={sections={lualine_x={"filetype","encoding"},lualine_a={"mode"}},options={globalstatus=true}}
specs[2].opts(nil,opts)
assert(#opts.sections.lualine_x==3)
assert(opts.sections.lualine_x[2]=="filetype" and opts.sections.lualine_x[3]=="encoding")
assert(opts.sections.lualine_a[1]=="mode" and opts.options.globalstatus)
specs[2].opts(nil,opts)
assert(#opts.sections.lualine_x==3,"duplicate component")
local component=opts.sections.lualine_x[1]
package.loaded["claude-usage"]={statusline=function()return "Claude 5h 42% | 7d 68% | CTX 31% | Today 2M" end}
assert(component[1]()=="Claude 5h 42%% | 7d 68%%")
assert(component.cond())
vim.o.columns=80;assert(not component.cond())
print("PASS LazyVim spec contract: non-destructive Lualine config, duplicate prevention, compact width, percent escaping")
