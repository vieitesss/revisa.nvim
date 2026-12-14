local api = vim.api
local buf = H.open()
vim.cmd("Revisa refresh")
H.equal({ { "revisa: 1 outdated", "RevisaOutdated" } }, H.text(buf))

local asked, offered
vim.ui.select = function(items, options, choose)
    offered = {}
    for _, item in ipairs(items) do
        offered[#offered + 1] = options.format_item(item)
    end
    choose(items[1])
end
vim.ui.input = function(options, answer)
    asked = options.prompt
    answer("")
end

-- The cursor is on no comment, so every drawn comment is offered, the
-- outdated one included, labelled as the edit picker labels it.
api.nvim_win_set_cursor(0, { 1, 0 })
vim.cmd("Revisa delete")
H.equal({ "outdated: This text is gone", "line 2: Kept" }, offered)
H.equal("Delete outdated comment? [Y/n] ", asked)
H.display(buf, 2, 2, { "Kept" })
H.equal(nil, H.text(buf))
