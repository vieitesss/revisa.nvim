local M = {}
local cli = require("revisa.cli")

-- M.confirm asks before typing: rex types into whatever runs in a pane.
M.confirm = true

-- unnamedWindow is the label rex makes up for a window nobody named.
local unnamedWindow = "^Window %x+$"

-- terminal is the creator of the blocks rex can type into. Other blocks,
-- such as port forwards, answer no program_status call.
local terminal = "com.superlogical.terminal"

-- unavailable is the one reason every rex feature reports: both the
-- block it runs in and the executable are required.
local unavailable = "revisa: rex needs REX_BLOCK set and rex on PATH"

-- blockID is the rex block the plugin runs in, empty outside rex.
local function blockID()
    return vim.env.REX_BLOCK or ""
end

-- run runs one rex command and returns its output, or nil and the
-- message to show. The command and its arguments are one word each.
local function run(args)
    local command = { "rex" }
    vim.list_extend(command, args)
    return cli.exec(command, {}, "rex")
end

-- decode runs one rex command and parses its JSON output.
local function decode(args)
    local output, why = run(args)
    if not output then
        return nil, why
    end
    return cli.decode(output, "rex")
end

-- M.available reports whether rex can open a pane or take a message
-- from here.
function M.available()
    if blockID() == "" or vim.fn.executable("rex") ~= 1 then
        return false, unavailable
    end
    return true
end

-- sessions lists every rex session, as id and label.
local function sessions()
    local data, why = decode({ "session", "ls", "--json" })
    if not data then
        return nil, why
    end
    local found = {}
    for _, entry in ipairs(data.sessions or {}) do
        if type(entry.session_id) == "string" then
            found[#found + 1] = {
                id = entry.session_id,
                label = entry.label or "",
            }
        end
    end
    return found
end

-- blocks lists the blocks of one session.
local function blocks(id)
    local data, why = decode({ "block", "ls", "-s", id, "--json" })
    if not data then
        return nil, why
    end
    return data.blocks or {}
end

-- named is the label a window was given, nil when rex made one up.
local function named(label)
    if type(label) ~= "string" or label == "" then
        return nil
    end
    if label:match(unnamedWindow) then
        return nil
    end
    return label
end

-- walk records where one layout node puts its block, and recurses into
-- the two sides of a split.
local function walk(node, floating, found)
    if type(node) ~= "table" then
        return
    end
    if node.block_id then
        found[node.block_id] = { floating = floating, rect = node.rect }
        return
    end
    local split = node.split
    if type(split) == "table" then
        walk(split.before, floating, found)
        walk(split.after, floating, found)
    end
end

-- sites maps every block of a window to where it sits: whether it floats
-- and the rect its layout node gives it. Only the layout tree is read;
-- whether a block belongs to the window comes from block ls.
local function sites(layers)
    local found = {}
    for _, layer in ipairs(layers or {}) do
        walk(layer.layout, layer.kind == "floating", found)
    end
    return found
end

-- windows lists the windows of one session in tab-bar order, with the
-- label each was given and where its blocks sit.
local function windows(id)
    local data, why = decode({ "window", "ls", "-s", id, "--json" })
    if not data then
        return nil, why
    end
    local found = {}
    for at, window in ipairs(data.windows or {}) do
        found[#found + 1] = {
            id = window.window_id,
            at = at,
            name = named(window.label),
            sites = sites(window.layers),
        }
    end
    return found
end

-- ownBlock is the plugin's block among the blocks of one session, nil
-- when this session does not hold it. The session that holds it is the
-- session the plugin runs in.
local function ownBlock(listedBlocks)
    local id = blockID()
    if id == "" then
        return nil
    end
    for _, listed in ipairs(listedBlocks) do
        if listed.block_id == id then
            return listed
        end
    end
    return nil
end

-- records is what the programs in one terminal block report about
-- themselves. A shell or an editor holds no program that reports itself
-- and answers with an empty list.
local function records(id, block)
    local data, why = decode({ "block", "call", "-s", id, "-b", block,
        "program_status" })
    if not data then
        return nil, why
    end
    return data.records or {}
end

-- state names what a program reports: busy while it works, idle when it
-- waits or finished, blank when it says something else.
local function state(record)
    if record.state == "working" then
        return "busy"
    end
    if record.state == "idle" or record.state == "done" then
        return "idle"
    end
    return nil
end

-- program is what runs in one block: the foreground program's name and
-- the directory it works in.
local function program(id, block)
    local data, why = decode({ "block", "call", "-s", id, "-b", block,
        "process" })
    if not data then
        return nil, why
    end
    local foreground = data.foreground or {}
    return { harness = foreground.argv0, cwd = foreground.cwd }
end

-- place names where one recipient sits: its session, then the window
-- when that window is worth naming. A window nobody named shows as its
-- tab when the session has more than one, or when the plugin runs in it.
-- The window the plugin runs in is marked here.
local function place(label, window, here, count)
    if label == "" or label == nil then
        return nil
    end
    if window == nil then
        return label
    end
    local name = window.name
    if name == nil then
        if count <= 1 and not here then
            return label
        end
        name = "tab " .. window.at
    end
    if here then
        name = name .. " (here)"
    end
    return label .. " › " .. name
end

-- middle is the centre of one rect, x first then y, nil when the rect
-- holds no numbers.
local function middle(rect)
    local x, y, width, height = rect[1], rect[2], rect[3], rect[4]
    if type(x) ~= "number" or type(y) ~= "number"
        or type(width) ~= "number" or type(height) ~= "number" then
        return nil
    end
    return x + width / 2, y + height / 2
end

-- half names the half of the window a value falls in: a pane's rect
-- runs 0..1 across the window, so its centre lies low below 0.5.
local function half(value, low, high)
    if value < 0.5 then
        return low
    end
    return high
end

-- apart reports whether every label differs from the other ones.
local function apart(labels)
    local seen = {}
    for _, label in ipairs(labels) do
        if seen[label] then
            return false
        end
        seen[label] = true
    end
    return true
end

-- sides names tiled panes against the whole window, not against each
-- other: the half each centres in across comes first, then the half
-- down, then both together as top-left. The first of these that tells
-- every pane apart wins. nil when a rect is missing or no halves tell
-- them apart.
local function sides(rects)
    local across, down, both = {}, {}, {}
    for at, rect in ipairs(rects) do
        local x, y = middle(rect)
        if x == nil then
            return nil
        end
        across[at] = half(x, "left", "right")
        down[at] = half(y, "top", "bottom")
        both[at] = down[at] .. "-" .. across[at]
    end
    for _, labels in ipairs({ across, down, both }) do
        if apart(labels) then
            return labels
        end
    end
    return nil
end

-- numbered labels panes no half tells apart by where the list puts them:
-- pane 1, pane 2, and so on.
local function numbered(group)
    for at, recipient in ipairs(group) do
        recipient.location = recipient.location .. " › pane " .. at
    end
end

-- suffixes tells apart the recipients that share one window: a tiled
-- pane names the half of the window it centres in, a floating one says
-- it floats, numbered when several float. When two of them still share
-- a name, the window numbers them in list order instead.
local function suffixes(group)
    local labels, tiled, rects, floats = {}, {}, {}, {}
    local placed = true
    for at, recipient in ipairs(group) do
        local site = recipient.site or {}
        if site.floating then
            floats[#floats + 1] = at
        else
            tiled[#tiled + 1] = at
            if type(site.rect) == "table" then
                rects[#rects + 1] = site.rect
            else
                placed = false
            end
        end
    end
    local named = nil
    if placed then
        named = sides(rects)
    end
    if named == nil then
        numbered(group)
        return
    end
    for at, index in ipairs(tiled) do
        labels[index] = named[at]
    end
    for at, index in ipairs(floats) do
        labels[index] = "floating"
        if #floats > 1 then
            labels[index] = labels[index] .. " " .. at
        end
    end
    if not apart(labels) then
        numbered(group)
        return
    end
    for at, recipient in ipairs(group) do
        recipient.location = recipient.location .. " › " .. labels[at]
    end
end

-- locate names where the recipients of one session sit, and tells apart
-- the ones that share a window.
local function locate(recipients, label, count)
    local groups = {}
    for _, recipient in ipairs(recipients) do
        recipient.location = place(label, recipient.window,
            recipient.here, count)
        if recipient.location and recipient.window then
            local group = groups[recipient.window.id]
            if group == nil then
                group = {}
                groups[recipient.window.id] = group
            end
            group[#group + 1] = recipient
        end
    end
    for _, group in pairs(groups) do
        if #group > 1 then
            suffixes(group)
        end
    end
end

-- closer orders the recipients of one session: the windows in tab-bar
-- order, and within a window the blocks left to right, then top to
-- bottom.
local function closer(recipients)
    local function key(recipient)
        local rect = (recipient.site or {}).rect or {}
        local window = math.huge
        if recipient.window then
            window = recipient.window.at
        end
        return { window, rect[1] or 0, rect[2] or 0, recipient.at }
    end
    table.sort(recipients, function(a, b)
        local left, right = key(a), key(b)
        for at = 1, #left do
            if left[at] ~= right[at] then
                return left[at] < right[at]
            end
        end
        return false
    end)
end

-- M.recipients lists the blocks that run a program reporting itself, in
-- every session. The pane the plugin runs in is left out: typing the
-- message there puts it in this editor, and a review there duplicates
-- this one. The recipients of the window the plugin runs in come first,
-- then every other recipient in session order, each session in window
-- and pane order, so a tie keeps the nearest window first.
function M.recipients()
    local found, why = sessions()
    if not found then
        cli.error(why)
        return nil
    end
    local own, others = {}, {}
    for _, entry in ipairs(found) do
        local listed, bad = windows(entry.id)
        if not listed then
            cli.error(bad)
            return nil
        end
        local listedBlocks, failed = blocks(entry.id)
        if not listedBlocks then
            cli.error(failed)
            return nil
        end
        local mine = ownBlock(listedBlocks)
        local byID = {}
        for _, window in ipairs(listed) do
            byID[window.id] = window
        end
        local sessionRecipients = {}
        for _, block in ipairs(listedBlocks) do
            if block.creator_name == terminal
                and block.block_id ~= vim.env.REX_BLOCK then
                local reports, gone = records(entry.id, block.block_id)
                if not reports then
                    cli.error(gone)
                    return nil
                end
                if #reports > 0 then
                    local running, stopped = program(entry.id,
                        block.block_id)
                    if not running then
                        cli.error(stopped)
                        return nil
                    end
                    local window = byID[block.window_id]
                    sessionRecipients[#sessionRecipients + 1] = {
                        id = block.block_id,
                        session = entry.id,
                        harness = running.harness,
                        cwd = running.cwd,
                        state = state(reports[1]),
                        window = window,
                        site = window and window.sites[block.block_id],
                        here = mine ~= nil and window ~= nil
                            and window.id == mine.window_id,
                        ownSession = mine ~= nil,
                        at = #sessionRecipients + 1,
                    }
                end
            end
        end
        closer(sessionRecipients)
        locate(sessionRecipients, entry.label, #listed)
        for _, recipient in ipairs(sessionRecipients) do
            if recipient.here then
                own[#own + 1] = recipient
            else
                others[#others + 1] = recipient
            end
        end
    end
    vim.list_extend(own, others)
    return own
end

-- M.deliver types the message into the block and presses Return, in the
-- session that block belongs to.
function M.deliver(recipient, message)
    local _, why = run({ "send", "-s", recipient.session, "-b",
        recipient.id, message })
    if why then
        return why
    end
    _, why = run({ "send-key", "-s", recipient.session, "-b",
        recipient.id, "enter" })
    if why then
        return why
    end
    return nil
end

return M
