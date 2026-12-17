local real_vim=vim
local filename=assert(arg[1],"standalone test path required")
local ok,err=pcall(dofile,filename)
_G.vim=real_vim
if not ok then error(err) end
