local _, ns = ...

-- The Deposit tab: materials into the bank in one press. Left: what to put
-- in, as kinds to turn on and off, or a quick choice (what the bank already
-- has some of; what a crafting plan wants out). Right: just what will move,
-- and what stays and why.

local H = ns.H
H.AddView("deposit", nil)
local view = H.View("deposit")

local left, right, head, note, goButton
local mode = "kinds"         -- "kinds", "same" or "plan"
local skip = {}              -- "bag:slot:id" left out this time
local dirty = false
local shown                  -- what the button would do now: { steps, to }

local function Mark(item) return item.bag .. ":" .. item.slot .. ":" .. item.id end

function H.RefreshDeposit()
    if not left then return end
    dirty = false
    local moving = ns.Moving()
    if moving then
        goButton:SetLabel(("Moving %d of %d. Stop"):format(math.min(moving.at, #moving.steps), #moving.steps))
        goButton:Allow(true)
        return
    end
    local plan = ns.PlanOffer()
    if mode == "plan" and not plan then mode = "kinds" end
    local list, kept, counts, unread, same = ns.DepositPlan(mode)
    local on, anyOn = ns.KindsOn(), false
    local rows = { { head = "Quick choices" },
        { same = true, name = "What the bank already has", count = same } }
    if plan then rows[#rows + 1] = { plan = true, name = "Your crafting plan", note = plan.mine and "take out" or ("for " .. plan.who:match("^%S+")), count = #plan.items } end
    rows[#rows + 1] = { head = "Materials, by kind" }
    for _, kind in ipairs(ns.KINDS) do
        if on[kind.key] then anyOn = true end
        rows[#rows + 1] = { kind = kind, name = kind.label, on = on[kind.key], count = counts[kind.key] or 0 }
    end
    left:SetItems(rows, "", true)

    local preview, steps = {}, {}
    if mode == "plan" then
        for _, want in ipairs(plan.items) do
            local out = skip[Mark(want.item)]
            preview[#preview + 1] = { item = want.item, amount = want.amount, skipped = out }
            if not out then steps[#steps + 1] = { item = want.item, amount = want.amount < want.item.count and want.amount or nil } end
        end
    else
        for _, item in ipairs(list) do
            local out = skip[Mark(item)]
            preview[#preview + 1] = { item = item, amount = item.count, skipped = out }
            if not out then steps[#steps + 1] = { item = item } end
        end
        if #kept > 0 then
            preview[#preview + 1] = { head = "Stays in your bags" }
            for _, each in ipairs(kept) do preview[#preview + 1] = { item = each.item, amount = each.item.count, kept = each.why } end
        end
    end
    shown = { steps = steps, to = mode == "plan" and "bags" or "bank" }
    right:SetItems(preview, (mode == "kinds" and same > 0 and anyOn) and ("None of those kinds are in your bags.\n\nPress \"What the bank already has\" to add to what is there: %s."):format(ns.Plural(same, "stack"))
        or mode == "same" and "Nothing in your bags is also in the bank."
        or (anyOn and "None of those kinds are in your bags." or "Turn on a kind of material on the left."), true)
    local used, all = ns.Room(shown.to)
    head:SetText((mode == "plan" and ("What comes out of the bank for %s"):format(plan.who) or "What goes in the bank")
        .. ("  |cffbbbbbb%s: %d free|r"):format(mode == "plan" and "bags" or "bank", all - used))
    note:SetText(#unread > 0 and mode ~= "plan" and "A quest goal couldn't be read, so nothing is kept for it." or (#preview > 0 and "Press a line to leave it out this time." or ""))
    goButton:SetLabel(#steps == 0 and (mode == "plan" and "Take out" or "Put in the bank")
        or (mode == "plan" and "Take out %s" or "Put %s in the bank"):format(ns.Plural(#steps, "stack")))
    goButton:Allow(#steps > 0)
end

function H.PressDeposit()
    if ns.Moving() then ns.StopMoving(); return end
    if not (shown and #shown.steps > 0) then return end
    local ok, why = ns.Move(shown.steps, nil, shown.to)
    if not ok then H.Say(why or "That can't be moved right now.", true) end
    H.RefreshDeposit()
end

function H.DepositDone()
    skip = {}
    H.RefreshDeposit()
    H.PadRefresh(not goButton.allowed and H.View("deposit").target() or nil)
end

local function PickLeft(thing)
    if ns.Moving() then return end
    skip = {}
    if thing.same then
        mode = mode ~= "same" and "same" or "kinds"
    elseif thing.plan then
        mode = mode ~= "plan" and "plan" or "kinds"
    elseif mode ~= "kinds" then
        -- A kind while a quick choice shows: back to the kinds first.
        mode = "kinds"
    else
        local on = ns.KindsOn()
        on[thing.kind.key] = not on[thing.kind.key]
    end
    H.RefreshDeposit()
end

function view.build(_, parent)
    left = H.List(parent, {
        noHead = true,
        columns = { { key = "count", width = 40 }, { key = "state", width = 40 } },
        fill = function(row, thing)
            row.name:SetText(thing.note and (thing.name .. "  |cffbbbbbb" .. thing.note .. "|r") or thing.name)
            row.count:SetText(thing.count > 0 and tostring(thing.count) or "")
            if thing.kind then
                row.state:SetText(thing.on and "|cff50d050on|r" or "|cff777777off|r")
                if not thing.on then row.name:SetTextColor(0.65, 0.65, 0.65) end
            end
        end,
        chosen = function(thing) return (thing.same and mode == "same") or (thing.plan and mode == "plan") or false end,
        click = PickLeft,
    })
    local panel = H.Panel(parent)
    head = H.Text(panel, "GameFontNormal")
    note = H.Text(panel, "GameFontHighlightSmall")
    note:SetTextColor(0.7, 0.7, 0.7)
    right = H.List(panel, {
        icon = true, noHead = true,
        columns = { { key = "state", width = 200 } },
        fill = function(row, thing)
            row.icon:SetTexture(thing.item.icon)
            row.icon:SetDesaturated((thing.skipped or thing.kept) and true or false)
            row.name:SetText(thing.item.name .. (thing.amount > 1 and (" x" .. thing.amount) or ""))
            if thing.skipped or thing.kept then row.name:SetTextColor(0.55, 0.55, 0.55) else row.name:SetTextColor(H.QualityColor(thing.item.quality)) end
            H.MarkUpgrade(row, thing.item.link)
            row.state:SetText(thing.kept and ("|cffbbbbbb" .. thing.kept .. "|r") or (thing.skipped and "|cffffb040left out|r" or ""))
        end,
        click = function(thing)
            if thing.kept or ns.Moving() then return end
            local mark = Mark(thing.item)
            skip[mark] = not skip[mark] or nil
            H.RefreshDeposit()
        end,
        tip = function(thing, row) H.Tip(row, function(tip) tip:SetBagItem(thing.item.bag, thing.item.slot) end, left.frame) end,
    })
    goButton = H.Button(panel, "Put in the bank", 220, function() H.PressDeposit() end, "go")
    goButton.tall = true
    view.go = goButton
    H.PadGlyph(goButton)
    goButton:SetPoint("BOTTOMRIGHT", -12, 12)
    H.OnLayout(function(M)
        local width = H.IsRoomy() and 360 or 340
        left.frame:ClearAllPoints()
        left.frame:SetPoint("TOPLEFT", 0, 0)
        left.frame:SetPoint("BOTTOMLEFT", 0, 0)
        left.frame:SetWidth(width)
        panel:ClearAllPoints()
        panel:SetPoint("TOPLEFT", width + 8, 0)
        panel:SetPoint("BOTTOMRIGHT", 0, 0)
        head:ClearAllPoints()
        head:SetPoint("TOPLEFT", 12, -12)
        right.frame:ClearAllPoints()
        right.frame:SetPoint("TOPLEFT", 12, -36)
        right.frame:SetPoint("BOTTOMRIGHT", -12, 12 + M.button + 20)
        note:ClearAllPoints()
        note:SetPoint("LEFT", panel, "BOTTOMLEFT", 12, 12 + (M.button + 10) / 2)
        note:SetPoint("RIGHT", goButton, "LEFT", -10, 0)
    end)
end

-- For a new player (PadHints.lua).
H.AddTips("deposit", {
    { id = "deposit-kinds", text = "Turn kinds of things on or off here. What goes in the bank shows on the right.", at = function() return left.frame end },
    { id = "deposit-go", text = "{Y} puts it all in the bank. To keep something, choose it in the list first.",
        mouse = "This puts it all in the bank. To keep something, choose it in the list first.", at = function() return goButton end },
})

function view.show()
    skip, mode = {}, "kinds"
    H.RefreshDeposit()
end
function view.target() return goButton.allowed and goButton or left.rows[2] end
function view.back()
    if mode ~= "kinds" then mode = "kinds"; skip = {}; H.RefreshDeposit(); return true end
end
function view.tick()
    if dirty and not ns.Moving() then H.RefreshDeposit(); H.PadRefresh() end
end
function H.DepositDirty() dirty = true end
