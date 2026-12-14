local api = vim.api
local buf = H.open()
vim.cmd("Revisa refresh")

local offered, asked
vim.ui.select = function(items, options, choose)
    offered = #items
    choose(nil)
end
vim.ui.input = function(options, answer)
    asked = options.prompt
    answer("")
end

-- The cursor line holds two comments, so both commands offer a picker.
-- Canceling it changes nothing and asks nothing.
api.nvim_win_set_cursor(0, { 2, 0 })
vim.cmd("Revisa delete")
H.equal(2, offered)
H.equal(nil, asked)

offered = nil
api.nvim_win_set_cursor(0, { 2, 0 })
vim.cmd("Revisa edit")
H.equal(2, offered)
H.equal(nil, asked)
H.equal(2, #vim.json.decode(H.cli({ "list", "--json" })))
