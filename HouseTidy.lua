local _, ns = ...

-- The Tidy up tab: JunkMate's plan for the bank and bags, in this window.
-- JunkMate decides and does the moving; this shows it, a line to a press.
-- Only there with a JunkMate that can tell its plan (JunkMate_BankTidy).

local H = ns.H
H.AddView("tidy", nil)
local view = H.View("tidy")

local list, todo, space, note, goButton
local plan                   -- { rows, todo, space, spaceWarn }
local dirty, running = false, false

local function Plan()
    local ok, got = pcall(JunkMate_BankTidy)
    plan = ok and type(got) == "table" and got or nil
    return plan
end

-- How many lines there are, on the tab itself.
function H.CountTidy()
    if not (ns.JunkMate() and ns.bankOpen) or running then return end
    Plan()
    local n = plan and #plan.rows or 0
    H.TabLabel("tidy", n > 0 and ("Tidy up (%d)"):format(n) or "Tidy up")
end

function H.RefreshTidy()
    if not list then return end
    dirty = false
    if running then return end
    H.CountTidy()
    local rows, last, moves, marks = {}, nil, 0, 0
    for _, row in ipairs(plan and plan.rows or {}) do
        if row.title ~= last then last = row.title; rows[#rows + 1] = { head = last } end
        rows[#rows + 1] = { row = row, name = row.item.facts and row.item.facts.name or ("item " .. row.item.itemID) }
        if row.on then if row.move then moves = moves + 1 elseif row.mark then marks = marks + 1 end end
    end
    list:SetItems(rows, plan and "Nothing to move: everything is where it should be." or "JunkMate couldn't make its plan.", true)
    -- JunkMate's lines name its own panels; here they'd only send you astray.
    local lines = {}
    for _, line in ipairs(plan and plan.todo or {}) do
        local words = line[1]:gsub("%s*There, press Sell on JunkMate's panel%.", ""):gsub("%s*At a mailbox, press Send on JunkMate's panel%.", "")
        lines[#lines + 1] = line[2] and ("|cff%02x%02x%02x%s|r"):format(line[2] * 255, (line[3] or 1) * 255, (line[4] or 1) * 255, words) or words
    end
    todo.text:SetText(table.concat(lines, "\n\n"))
    space:SetText(plan and plan.space or "")
    space:SetTextColor(1, (plan and plan.spaceWarn) and 0.7 or 0.9, (plan and plan.spaceWarn) and 0.25 or 0.9)
    local busy = ns.Busy()
    goButton:SetLabel(busy and "JunkMate is moving things" or (moves + marks == 0 and "Tidy now"
        or (moves > 0 and ("Tidy now: %s"):format(ns.Plural(moves, "move")) or ("Mark %d to sell"):format(marks))))
    goButton:Allow(moves + marks > 0 and not busy and not ns.Moving())
    note:SetText(#rows > 0 and "Press a line to leave it out. Nothing moves until Tidy now." or "")
end

function H.PressTidy()
    if running or not plan then return end
    local ok, why = ns.CanMove()
    if not ok then H.Say(why, true); return end
    running = true
    local went, started = pcall(JunkMate_RunBankTidy, plan.rows, function(text)
        running = false
        H.Say(type(text) == "string" and text or "Tidied.")
        if H.Current() == "tidy" then H.RefreshTidy(); H.PadRefresh(view.target()) else H.CountTidy() end
    end)
    if not (went and started) then
        running = false
        H.Say("JunkMate couldn't start. Try again in a moment.", true)
        return
    end
    H.Say("Tidying...")
    goButton:SetLabel("Tidying...")
    goButton:Allow(false)
end

local GROUP_COLOR = { alt = { 0.30, 0.62, 1 }, auction = { 0.15, 0.9, 0.9 }, vendor = { 1, 0.4, 0.38 }, disenchant = { 0.75, 0.45, 1 }, bank = { 0.35, 0.9, 0.45 } }

function view.build(_, parent)
    list = H.List(parent, {
        icon = true, noHead = true,
        columns = { { key = "worth", width = 110 }, { key = "state", width = 70 } },
        fill = function(line, thing)
            local row = thing.row
            line.icon:SetTexture(row.item.icon)
            line.icon:SetDesaturated(not row.on)
            local n = row.item.count or 1
            line.name:SetText(thing.name .. (n > 1 and (" x" .. n) or ""))
            if row.on then line.name:SetTextColor(H.QualityColor(row.item.quality)) else line.name:SetTextColor(0.55, 0.55, 0.55) end
            line.worth:SetText(row.worth and row.worth > 0 and ns.MoneyText(row.worth) or "")
            line.state:SetText(not row.on and "|cffffb040left out|r" or (row.move == "toBank" and "to bank" or (row.move == "toBags" and "to bags" or "mark")))
            local color = GROUP_COLOR[row.group]
            if row.on and color then line.state:SetTextColor(color[1], color[2], color[3]) else line.state:SetTextColor(1, 1, 1) end
        end,
        click = function(thing)
            if running then return end
            thing.row.on = not thing.row.on
            local moves, marks = 0, 0
            for _, row in ipairs(plan.rows) do if row.on then if row.move then moves = moves + 1 elseif row.mark then marks = marks + 1 end end end
            list:Refresh()
            goButton:SetLabel(moves > 0 and ("Tidy now: %s"):format(ns.Plural(moves, "move")) or (marks > 0 and ("Mark %d to sell"):format(marks) or "Tidy now"))
            goButton:Allow(moves + marks > 0)
        end,
        tip = function(thing, line) H.Tip(line, function(tip)
            local item = thing.row.item
            tip:SetBagItem(item.bag, item.slot)
            if type(thing.row.why) == "string" then tip:AddLine("JunkMate: " .. thing.row.why, 1, 0.82, 0.2, true) end
        end, todo.frame) end,
    })
    space = H.Text(parent, "GameFontNormal")
    todo = { frame = H.Panel(parent) }
    todo.text = H.Text(todo.frame, "GameFontHighlight")
    todo.text:SetPoint("TOPLEFT", 12, -12)
    todo.text:SetPoint("BOTTOMRIGHT", -12, 12)
    todo.text:SetJustifyH("LEFT")
    todo.text:SetJustifyV("TOP")
    todo.text:SetWordWrap(true)
    note = H.Text(parent, "GameFontHighlightSmall")
    note:SetTextColor(0.7, 0.7, 0.7)
    goButton = H.Button(parent, "Tidy now", 220, function() H.PressTidy() end, "go")
    goButton.tall = true
    view.go = goButton
    H.PadGlyph(goButton)
    goButton:SetPoint("BOTTOMRIGHT", 0, 0)
    H.OnLayout(function(M)
        local width = 520
        local bottom = M.button + 18
        list.frame:ClearAllPoints()
        list.frame:SetPoint("TOPLEFT", 0, 0)
        list.frame:SetPoint("BOTTOMLEFT", 0, bottom)
        list.frame:SetWidth(width)
        space:ClearAllPoints()
        space:SetPoint("TOPLEFT", width + 12, -4)
        todo.frame:ClearAllPoints()
        todo.frame:SetPoint("TOPLEFT", width + 8, -24)
        todo.frame:SetPoint("BOTTOMRIGHT", 0, bottom)
        note:ClearAllPoints()
        note:SetPoint("LEFT", parent, "BOTTOMLEFT", 6, (M.button + 10) / 2)
        note:SetPoint("RIGHT", goButton, "LEFT", -10, 0)
    end)
end

-- For a new player (PadHints.lua).
H.AddTips("tidy", {
    { id = "tidy-list", text = "What JunkMate would move to or from the bank. Choose something to leave it where it is.", at = function() return list.frame end },
    { id = "tidy-go", text = "{Y} moves the rest. Nothing moves before that.",
        mouse = "This moves the rest. Nothing moves before that.", at = function() return goButton end },
})

function view.show() H.RefreshTidy() end
function view.target()
    if goButton.allowed then return goButton end
    for _, row in ipairs(list.rows) do if row.item and not row.item.head then return row end end
    return H.closeButton
end
local since = 0
function view.tick()
    if not dirty or running then return end
    -- The plan is a good deal of work: not while things are still moving.
    since = since + 1
    if ns.Moving() or (ns.Busy() and since < 30) then return end
    since = 0
    H.RefreshTidy()
    H.PadRefresh()
end
function H.TidyDirty() dirty = true end
