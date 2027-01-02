local _, ns = ...

-- The Bank tab: the bank on the left, the bags on the right, every stack of a
-- thing as one row. A press on a row moves it across: all of it, one stack,
-- or an amount. Also where the engine's news (Bank.lua) reaches the tabs.

local H = ns.H
H.AddView("bank", nil)
local view = H.View("bank")

local left, right, leftHead, rightHead, search, searchLabel, modeButton, amountBox, sortButton, accountButton
local MODES = { "all", "stack", "amount" }
local MODE_LABEL = { all = "Moves: all of it", stack = "Moves: one stack", amount = "Moves: an amount" }
local dirty = false

function H.AmountMode() return ns.db.moveMode or "all" end

local function Head(where)
    local used, all = ns.Room(where)
    local name = where == "bags" and "Your bags" or (ns.Account() and "Your account's bank" or "Your bank")
    local free = all - used
    return ("%s  %s%d of %d used|r"):format(name, (all > 0 and free <= 2) and "|cffff9040" or "|cffbbbbbb", used, all)
end

function H.RefreshBank()
    if not left then return end
    dirty = false
    local words = search:GetText() or ""
    local mode, moving = H.AmountMode(), ns.Moving()
    local bank, bags = ns.BankItems(), ns.BagItems()
    leftHead:SetText(Head("bank"))
    rightHead:SetText(Head("bags"))
    local _, bankAll = ns.Room("bank")
    local none = words ~= "" and "Nothing here by that name."
    left:SetItems((ns.Merge(bank, words)), none or (bankAll == 0 and "The game hasn't shown what's in this bank yet." or "Nothing in the bank."), true)
    right:SetItems((ns.Merge(bags, words)), none or "Nothing in your bags.", true)
    modeButton:SetLabel(MODE_LABEL[mode] or MODE_LABEL.all)
    amountBox:SetShown(mode == "amount")
    sortButton:SetLabel(moving and "Stop" or "Clean up bank")
    sortButton:Allow(true)
    local both = ns.CanView("account") and ns.CanView("character")
    accountButton:SetShown(both and true or false)
    accountButton:SetLabel(ns.Account() and "Your bank" or "Account's bank")
    accountButton:Allow(not moving)
end

function H.PressThing(thing, where)
    if ns.Moving() then H.Say("One moment: still moving the last one."); return end
    local steps = ns.StepsFor(thing, H.AmountMode(), amountBox:GetText())
    if where == "bags" and steps[1] and not ns.Allowed(steps[1].item) then
        H.Say(thing.name .. " can't go in this bank.", true)
        return
    end
    if #steps == 0 then H.Say("The game is still busy with " .. thing.name .. ".", true); return end
    local ok, why = ns.Move(steps, thing.name, where == "bank" and "bags" or "bank")
    if not ok then H.Say(why or "That can't be moved right now.", true) end
end

-- The game's own sorting, which also puts part stacks together.
function H.PressSort()
    if ns.Moving() then ns.StopMoving(); return end
    local ok, why = ns.CanMove()
    if not ok then H.Say(why, true); return end
    if ns.Busy() then H.Say("JunkMate is moving things. Try again in a moment.", true); return end
    if not (C_Container and C_Container.SortBank) then H.Say("The game can't sort this bank.", true); return end
    local went = pcall(C_Container.SortBank, ns.BankType())
    H.Say(went and "The game is sorting your bank." or "The game wouldn't sort the bank.", not went)
end

local function Verb(where)
    local mode = H.AmountMode()
    local what = mode == "stack" and "one stack" or (mode == "amount" and ("up to " .. (tonumber(amountBox:GetText()) or 1)) or "all of it")
    return (where == "bank" and "Press to take out %s." or "Press to put in %s."):format(what)
end

local function MakeList(parent, where)
    return H.List(parent, {
        icon = true, noHead = true,
        columns = { { key = "count", width = 64 } },
        fill = function(row, thing)
            row.icon:SetTexture(thing.icon)
            row.icon:SetDesaturated(thing.locked and true or false)
            row.name:SetText((H.Kept(thing.id) and H.PADLOCK .. " " or "") .. thing.name)
            row.name:SetTextColor(H.QualityColor(thing.quality))
            H.MarkUpgrade(row, thing.stacks[1] and thing.stacks[1].link)
            row.count:SetText(thing.total > 1 and ("x" .. thing.total) or "")
        end,
        click = function(thing) H.PressThing(thing, where) end,
        tip = function(thing, row) H.Tip(row, function(tip)
            local first = thing.stacks[1]
            tip:SetBagItem(first.bag, first.slot)
            if #thing.stacks > 1 then tip:AddLine(("%d in %s"):format(thing.total, ns.Plural(#thing.stacks, "stack")), 0.8, 0.8, 0.8) end
            tip:AddLine(Verb(where), 0.5, 1, 0.5)
        end, where == "bank" and right.frame or left.frame) end,
    })
end

function view.build(_, parent)
    searchLabel = H.Text(parent, "GameFontNormal")
    searchLabel:SetText("Find")
    search = H.Box(parent, 190, false, 40)
    search:SetScript("OnTextChanged", function() H.RefreshBank() end)
    modeButton = H.Button(parent, MODE_LABEL.all, 150, function()
        local now = H.AmountMode()
        for index, mode in ipairs(MODES) do
            if mode == now then ns.db.moveMode = MODES[index % #MODES + 1]; break end
        end
        H.RefreshBank()
        H.PadRefresh()
    end)
    modeButton.fixed = true
    modeButton:SetScript("OnEnter", function(self) H.Tip(self, function(tip)
        tip:SetText("How much a press on a row moves")
        tip:AddLine("All of it, one stack, or the number you type beside this.", 0.8, 0.8, 0.8, true)
    end) end)
    modeButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    amountBox = H.Box(parent, 60, true, 4)
    amountBox:SetText("1")
    sortButton = H.Button(parent, "Clean up bank", 120, function() H.PressSort() end)
    sortButton:SetScript("OnEnter", function(self) H.Tip(self, function(tip)
        tip:SetText("The game's own sorting")
        tip:AddLine("Puts part stacks together and things of a kind side by side.", 0.8, 0.8, 0.8, true)
    end) end)
    sortButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    accountButton = H.Button(parent, "Account's bank", 120, function()
        ns.SetAccount(not ns.Account())
        left:ScrollTo(0)
        H.RefreshBank()
        H.PadRefresh()
    end)
    accountButton:Hide()
    leftHead = H.Text(parent, "GameFontNormal")
    rightHead = H.Text(parent, "GameFontNormal")
    left, right = MakeList(parent, "bank"), MakeList(parent, "bags")
    H.PadWide(modeButton, sortButton, accountButton)
    H.OnLayout(function(M)
        local half = (H.WIDTH - 2 * H.PAD - 8) / 2
        searchLabel:ClearAllPoints()
        searchLabel:SetPoint("LEFT", parent, "TOPLEFT", 4, -M.button / 2)
        search:ClearAllPoints()
        search:SetPoint("TOPLEFT", 44, 0)
        modeButton:ClearAllPoints()
        modeButton:SetPoint("TOPLEFT", 246, 0)
        amountBox:ClearAllPoints()
        amountBox:SetPoint("LEFT", modeButton, "RIGHT", 6, 0)
        sortButton:ClearAllPoints()
        sortButton:SetPoint("TOPRIGHT", 0, 0)
        accountButton:ClearAllPoints()
        accountButton:SetPoint("RIGHT", sortButton, "LEFT", -8, 0)
        local y = -M.button - 8
        leftHead:ClearAllPoints()
        leftHead:SetPoint("TOPLEFT", 4, y)
        rightHead:ClearAllPoints()
        rightHead:SetPoint("TOPLEFT", half + 12, y)
        left.frame:ClearAllPoints()
        left.frame:SetPoint("TOPLEFT", 0, y - 20)
        left.frame:SetPoint("BOTTOMLEFT", 0, 0)
        left.frame:SetWidth(half)
        right.frame:ClearAllPoints()
        right.frame:SetPoint("TOPLEFT", half + 8, y - 20)
        right.frame:SetPoint("BOTTOMRIGHT", 0, 0)
    end)
end

-- For a new player (PadHints.lua).
H.AddTips("bank", {
    { id = "bank-move", text = "Your bank is on the left, your bags on the right. Choose something to move it to the other side.", at = function() return left.frame end },
    { id = "bank-mode", text = "This says how much a press moves: all of it, one stack, or a number you type.", at = function() return modeButton end },
})

function view.show() H.RefreshBank() end
local function FirstRow(list)
    for _, row in ipairs(list.rows) do if row.item and not row.item.head then return row end end
end
function view.target() return FirstRow(left) or FirstRow(right) or H.closeButton end
function view.leave() if search then search:ClearFocus(); amountBox:ClearFocus() end end
function view.hide()
    if not search then return end
    search:ClearFocus()
    amountBox:ClearFocus()
    search:SetText("")
end
function view.back()
    if search and (search:GetText() or "") ~= "" then search:SetText(""); search:ClearFocus(); H.RefreshBank(); return true end
end
function view.tick()
    if not dirty or ns.Moving() then return end
    H.RefreshBank()
    H.PadRefresh()
end

----------------------------------------------------------------------------
-- The engine's news
----------------------------------------------------------------------------

function ns.BankChanged(what, about)
    local tab = H.Current()
    if what == "changed" then
        dirty = true
        H.DepositDirty()
        H.TidyDirty()
        H.SlotsDirty()
    elseif not tab then
        return
    elseif what == "moving" then
        if about.at == 1 and about.done == 0 and tab == "bank" then H.RefreshBank() end
        H.Say(#about.steps > 1 and ("Moving... %d of %d."):format(math.min(about.at, #about.steps), #about.steps) or "Moving...")
        if tab == "bank" then sortButton:SetLabel("Stop") elseif tab == "deposit" then H.RefreshDeposit() end
    elseif what == "moved" then
        local text, bad = ns.MovedText(about)
        H.Say(text, bad)
        dirty = true
        if tab == "bank" then H.RefreshBank(); H.PadRefresh() end
        if tab == "deposit" then H.DepositDone() end
    end
end
