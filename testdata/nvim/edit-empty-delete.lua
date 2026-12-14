local api = vim.api
local buf = H.open()
vim.cmd("Revisa refresh")

local asked, reply
vim.ui.input = function(options, answer)
    asked = options.prompt
    answer(reply)
end

-- Saving an empty body asks; no keeps the old body.
reply = "n"
api.nvim_win_set_cursor(0, { 2, 0 })
vim.cmd("Revisa edit")
local editor = H.float()
api.nvim_buf_set_lines(editor, 0, -1, false, { "  " })
vim.cmd("write")
H.equal("Delete comment on line 2? [Y/n] ", asked)
H.equal({ { line = 2, text = ">", group = "RevisaSign" } }, H.signs(buf))
H.equal("Original", vim.json.decode(H.cli({ "list", "--json" }))[1].body)

-- Yes deletes the comment it was editing.
reply = ""
api.nvim_win_set_cursor(0, { 2, 0 })
vim.cmd("Revisa edit")
editor = H.float()
api.nvim_buf_set_lines(editor, 0, -1, false, { "" })
vim.cmd("write")
H.equal({}, H.marks(buf))
H.equal({}, vim.json.decode(H.cli({ "list", "--json" })))
