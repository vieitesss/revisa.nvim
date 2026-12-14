local M = {}
local api = vim.api
local cli = require("revisa.cli")
local display = require("revisa.display")
local target = require("revisa.target")

local function refused(buf, what)
    if not vim.bo[buf].modified then
        return false
    end
    cli.error("save the buffer before " .. what)
    return true
end

local function addArgs(found, lines)
    local args = { "--path", found.absolute, "--lines", lines }
    if found.side == "old" then
        vim.list_extend(args, { "--side", "old",
            "--branch", found.branch, "--commit", found.commit })
    elseif found.branch ~= nil and found.branch ~= "" then
        vim.list_extend(args, { "--branch", found.branch })
    end
    return args
end

function M.refresh(buf)
    display.refresh(buf)
end

-- toggle_resolved shows or hides resolved comments in every loaded buffer
-- that has revisa marks.
function M.toggle_resolved()
    display.toggle_resolved()
end

function M.comment(first, last)
    local buf = api.nvim_get_current_buf()
    local found, err = target.file(target.of(buf))
    if not found then
        cli.error(err)
        return
    end
    if refused(buf, "commenting") then
        return
    end
    require("revisa.float").open(buf, last, function(body)
        if refused(buf, "commenting") then
            return false
        end
        if vim.trim(body) == "" then
            return true
        end
        local args = { "add" }
        vim.list_extend(args, addArgs(found, first .. "-" .. last))
        vim.list_extend(args, { "--body", body })
        local result = cli.run({ cwd = found.cwd }, args)
        if result == nil then
            return false
        end
        M.refresh(buf)
        return true
    end)
end

-- whereText names the lines item covers, or its condition when it covers
-- none.
local function whereText(item)
    if not item.first then
        return item.comment.condition
    end
    if item.last == item.first then
        return "line " .. item.first
    end
    return "lines " .. item.first .. "-" .. item.last
end

local function label(item)
    return whereText(item) .. ": " .. vim.split(item.comment.body, "\n")[1]
end

-- pick runs chosen on the drawn comment on the cursor line, else on one the
-- user picks from every comment drawn in the buffer, the outdated ones
-- included. Canceling the picker runs nothing.
local function pick(buf, verb, chosen)
    local line = api.nvim_win_get_cursor(0)[1]
    local items = display.at(buf, line)
    if #items == 0 then
        cli.error("revisa: no comment to " .. verb .. " in this buffer")
    elseif #items == 1 then
        chosen(items[1])
    else
        vim.ui.select(items, {
            prompt = verb:sub(1, 1):upper() .. verb:sub(2) .. " comment",
            format_item = label,
        }, function(picked)
            if picked then
                chosen(picked)
            end
        end)
    end
end

-- answeredYes reads the answer to a [Y/n] question: Enter alone, or y or
-- yes, means yes.
local function answeredYes(answer)
    if answer == nil then
        return false
    end
    local yes = vim.trim(answer:lower())
    return yes == "" or yes == "y" or yes == "yes"
end

-- deleteQuestion asks whether to delete item, naming its lines, or its
-- condition when it has none, as the picker's label names it.
local function deleteQuestion(item)
    if not item.first then
        return "Delete " .. whereText(item) .. " comment? [Y/n] "
    end
    return "Delete comment on " .. whereText(item) .. "? [Y/n] "
end

-- askDelete deletes item from the store when the answer is yes, then
-- redraws buf.
local function askDelete(buf, found, item)
    vim.ui.input({ prompt = deleteQuestion(item), default = "y" },
        function(answer)
            if not answeredYes(answer) then
                return
            end
            local result = cli.run({ cwd = found.cwd },
                { "delete", item.comment.id })
            if result == nil then
                return
            end
            display.refresh(buf)
        end)
end

-- edit changes the body of a drawn comment: the one on the cursor line,
-- else one picked from the file's comments. Saving an empty body asks
-- whether to delete the comment instead.
function M.edit()
    local buf = api.nvim_get_current_buf()
    if refused(buf, "editing") then
        return
    end
    local found = display.refresh(buf)
    if not found then
        return
    end
    pick(buf, "edit", function(item)
        require("revisa.float").open(buf, item.last, function(body)
            if refused(buf, "editing") then
                return false
            end
            if vim.trim(body) == "" then
                askDelete(buf, found, item)
                return true
            end
            local result = cli.run({ cwd = found.cwd },
                { "edit", item.comment.id, "--body", body })
            if result == nil then
                return false
            end
            display.refresh(buf)
            return true
        end, item.comment.body)
    end)
end

-- delete removes a drawn comment: the one on the cursor line, else one
-- picked from the file's comments. It asks first, and takes a modified
-- buffer, unlike edit.
function M.delete()
    local buf = api.nvim_get_current_buf()
    local found = display.refresh(buf)
    if not found then
        return
    end
    pick(buf, "delete", function(item)
        askDelete(buf, found, item)
    end)
end

function M.review(worktree)
    require("revisa.review").review(worktree)
end

function M.send(worktree)
    require("revisa.notify").send(worktree)
end

function M.setup(options)
    require("revisa.notify").setup(options or {})
end

return M
