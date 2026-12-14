local api = vim.api
local buf = H.open()

vim.cmd("Revisa refresh")
H.display(buf, 2, 2, { "Handle nil" })

local asked, given
local function answerWith(reply)
    vim.ui.input = function(options, answer)
        asked, given = options.prompt, options.default
        answer(reply)
    end
end

-- No keeps the comment, in the store and in the buffer.
answerWith("n")
api.nvim_win_set_cursor(0, { 2, 0 })
vim.cmd("Revisa delete")
H.equal("Delete comment on line 2? [Y/n] ", asked)
H.equal("y", given)
H.display(buf, 2, 2, { "Handle nil" })
H.equal("Handle nil", vim.json.decode(H.cli({ "list", "--json" }))[1].body)

-- Dismissing the question changes nothing either.
answerWith(nil)
vim.cmd("Revisa delete")
H.equal(1, #vim.json.decode(H.cli({ "list", "--json" })))

-- Enter means yes: the comment goes from the store and the buffer.
answerWith("")
vim.cmd("Revisa delete")
H.equal({}, H.marks(buf))
H.equal({}, vim.json.decode(H.cli({ "list", "--json" })))
