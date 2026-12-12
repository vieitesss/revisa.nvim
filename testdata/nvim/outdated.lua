local api = vim.api
local buf = H.open()
vim.cmd("Revisa refresh")

-- An outdated comment has no current lines, so it draws no sign and no
-- virtual line of its own.
H.equal({ { line = 2, text = ">", group = "RevisaSign" } }, H.signs(buf))

H.equal({
    {
        row = 2,
        above = true,
        lines = { { { "Kept", "RevisaComment" } } },
    },
}, H.virtual(buf))

H.equal({ { "revisa: 1 outdated", "RevisaOutdated" } }, H.text(buf))

-- With the cursor on no comment, :Revisa edit still offers the outdated one.
local offered
vim.ui.select = function(items, options, choose)
    offered = {}
    for _, item in ipairs(items) do
        offered[#offered + 1] = options.format_item(item)
    end
    choose(items[1])
end
api.nvim_win_set_cursor(0, { 1, 0 })
vim.cmd("Revisa edit")
H.equal({ "outdated: This text is gone", "line 2: Kept" }, offered)
H.equal({ "This text is gone" },
    api.nvim_buf_get_lines(H.float(), 0, -1, false))
vim.cmd("normal q")

vim.o.lines = 20
vim.o.columns = 80
local rows = H.screen()
H.equal(1, H.row(rows, "revisa: 1 outdated"))
assert(#rows[1] > vim.o.columns - 3,
    "summary not right-aligned: " .. vim.inspect(rows[1]))
H.equal(nil, H.row(rows, "This text is gone"))
H.equal(nil, H.row(rows, "was: end"))
