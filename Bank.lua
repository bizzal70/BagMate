local _, ns = ...

-- The engine: what is in the bank and the bags, and moving it, one step at a
-- time, each waited for before the next.
--
-- Whole stacks go with UseContainerItem, which puts a thing in the bank or
-- back in the bags while the bank is open. With the bank closed it would USE
-- the thing (eat it, put it on), so CanMove is asked right before every one.
-- Part of a stack is split off and put down.

local Usable = ns.Usable
local STEP, GIVE_UP, SETTLE = 0.12, 2.5, 0.1

ns.bankOpen = false
local account = false        -- the account's bank rather than the character's
local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if ok and Usable(a) then return a, b, c end
end

local function Types() return Enum and Enum.BankType or {} end
function ns.BankType() return account and Types().Account or Types().Character or 0 end
function ns.Account() return account end

-- Whether a bank can be seen here (nil: the character's when the game can't say).
function ns.CanView(which)
    if not (C_Bank and C_Bank.CanViewBank) then return which == "character" end
    local kind = which == "account" and Types().Account or Types().Character
    return kind ~= nil and Call(C_Bank.CanViewBank, kind) and true or false
end

function ns.SetAccount(yes)
    if ns.Moving() then return end
    account = yes and true or false
end

-- The containers of the bank that is showing.
function ns.Containers(which)
    local ids = {}
    local wanted = which == nil and account or which == "account"
    local kind = wanted and Types().Account or Types().Character
    local bought = C_Bank and kind ~= nil and Call(C_Bank.FetchPurchasedBankTabIDs, kind)
    if type(bought) == "table" and #bought > 0 then
        for _, id in ipairs(bought) do if type(id) == "number" then ids[#ids + 1] = id end end
    else
        local index = Enum and Enum.BagIndex or {}
        for n = 1, 9 do
            local id = index[(wanted and "AccountBankTab_" or "CharacterBankTab_") .. n]
            if type(id) == "number" and (tonumber((Call(C_Container.GetContainerNumSlots, id))) or 0) > 0 then ids[#ids + 1] = id end
        end
    end
    table.sort(ids)
    return ids
end

local function Bags()
    local bags = { 0, 1, 2, 3, 4 }
    local index = Enum and Enum.BagIndex
    if index and type(index.ReagentBag) == "number" then bags[#bags + 1] = index.ReagentBag end
    return bags
end

local QUEST = Enum and Enum.ItemClass and Enum.ItemClass.Questitem or 12

-- Lower-case names of what the quests in your log ask for, done or not:
-- you hand them in, so they are quest items even when the game says
-- "Crafting Reagent".
local function QuestNames()
    local names = {}
    local ok, needs = pcall(ns.QuestNeeds)
    if ok and type(needs) == "table" then
        for name in pairs(needs) do if type(name) == "string" then names[name:lower()] = true end end
    end
    return names
end

local function Read(containers, where)
    local list = {}
    if not C_Container then return list end
    local questNames = ns.QuestNeeds and QuestNames() or {}
    for _, bag in ipairs(containers) do
        local slots = tonumber((Call(C_Container.GetContainerNumSlots, bag))) or 0
        for slot = 1, slots do
            local info = Call(C_Container.GetContainerItemInfo, bag, slot)
            local id = type(info) == "table" and info.itemID
            if Usable(id) and type(id) == "number" then
                local okClass, _, _, _, _, _, classID, subclassID = pcall(C_Item.GetItemInfoInstant, id)
                local maxStack = C_Item.GetItemMaxStackSizeByID and Call(C_Item.GetItemMaxStackSizeByID, id)
                if not maxStack and C_Item.GetItemInfo then
                    local okInfo, _, _, _, _, _, _, _, stack = pcall(C_Item.GetItemInfo, id)
                    maxStack = okInfo and stack or nil
                end
                local link = info.hyperlink
                list[#list + 1] = { where = where, bag = bag, slot = slot, id = id, count = tonumber(info.stackCount) or 1, icon = info.iconFileID,
                    quality = info.quality, classID = okClass and classID or nil, subclassID = okClass and subclassID or nil,
                    locked = info.isLocked and true or false, bound = info.isBound and true or false, quest = okClass and classID == QUEST,
                    maxStack = tonumber(maxStack) or 1, link = link,
                    name = (type(link) == "string" and Usable(link) and link:match("%[(.-)%]")) or (ns.ItemFacts(id)) }
                if list[#list].name == "" then list[#list].name = (ns.ItemFacts(id)) end
                local name = list[#list].name
                list[#list].questNeed = type(name) == "string" and questNames[name:lower()] or nil
            end
        end
    end
    return list
end

function ns.BagItems() return Read(Bags(), "bags") end
function ns.BankItems() return Read(ns.Containers(), "bank") end

-- Used and all slots of some containers.
function ns.Room(where)
    local used, all = 0, 0
    for _, bag in ipairs(where == "bank" and ns.Containers() or Bags()) do
        local slots = tonumber((Call(C_Container.GetContainerNumSlots, bag))) or 0
        local free = tonumber((Call(C_Container.GetContainerNumFreeSlots, bag))) or 0
        all, used = all + slots, used + slots - free
    end
    return used, all
end

-- Headings for a list, in order.
local GROUPS = {
    { "Quest items", function(item) return item.quest or item.questNeed end },
    { "Materials", function(item) return ns.KindOf(item) ~= nil and ns.KindOf(item).key ~= "disenchant" and item.classID ~= 9 end },
    { "Recipes", function(item) return item.classID == 9 end },
    { "Weapons and armor", function(item) return item.classID == 2 or item.classID == 4 end },
    { "Food, potions and such", function(item) return item.classID == 0 end },
    { "Bags", function(item) return item.classID == 1 or item.classID == 11 end },
    { "Ammo", function(item) return item.classID == 6 end },
}
-- Stacks of one thing as one row, in groups, by name; `words` narrows it.
function ns.Merge(items, words)
    words = type(words) == "string" and words:lower():match("^%s*(.-)%s*$") or ""
    local rows, byKey = {}, {}
    for _, item in ipairs(items) do
        if words == "" or item.name:lower():find(words, 1, true) then
            local key = item.id .. "|" .. item.name
            local row = byKey[key]
            if not row then
                row = { key = key, id = item.id, name = item.name, icon = item.icon, quality = item.quality, total = 0, stacks = {}, where = item.where,
                    group = #GROUPS + 1 }
                for index, group in ipairs(GROUPS) do if group[2](item) then row.group = index; break end end
                byKey[key] = row
                rows[#rows + 1] = row
            end
            row.total = row.total + item.count
            row.stacks[#row.stacks + 1] = item
            if item.locked then row.locked = true end
        end
    end
    table.sort(rows, function(a, b)
        if a.group ~= b.group then return a.group < b.group end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    local list, last = {}, nil
    for _, row in ipairs(rows) do
        if row.group ~= last then
            last = row.group
            list[#list + 1] = { head = GROUPS[last] and GROUPS[last][1] or "Everything else" }
        end
        list[#list + 1] = row
    end
    return list, rows
end

-- Whether a thing in the bags may go in the bank that is showing.
function ns.Allowed(item)
    if not account then return true end
    if not (ItemLocation and C_Bank and C_Bank.IsItemAllowedInBankType) then return true end
    local ok, at = pcall(ItemLocation.CreateFromBagAndSlot, ItemLocation, item.bag, item.slot)
    if not ok then return true end
    -- Putting it there gives up its refund: left for the game's own window.
    if C_Item.CanBeRefunded and Call(C_Item.CanBeRefunded, at) then return false end
    return Call(C_Bank.IsItemAllowedInBankType, ns.BankType(), at) ~= false
end

-- The thing in a slot now: id, count, locked.
local function At(bag, slot)
    local info = Call(C_Container.GetContainerItemInfo, bag, slot)
    if type(info) ~= "table" then return nil, 0, false end
    return info.itemID, tonumber(info.stackCount) or 0, info.isLocked and true or false
end

function ns.CanMove()
    if not (ns.bankOpen and BankFrame and BankFrame.IsShown and BankFrame:IsShown()) then return false, "The bank is closed." end
    if InCombatLockdown and InCombatLockdown() then return false, "Not in a fight. Try again after it." end
    if C_Bank and C_Bank.CanUseBank and Call(C_Bank.CanUseBank, ns.BankType()) == false then return false, "The game won't let you use this bank right now." end
    if CursorHasItem and Call(CursorHasItem) then return false, "You're holding something. Put it down first." end
    if SpellIsTargeting and Call(SpellIsTargeting) then return false, "You're choosing a target for a spell. Finish that first." end
    return true
end

-- JunkMate, where it can tell us its plan.
function ns.JunkMate() return type(JunkMate_BankTidy) == "function" end
function ns.Busy() return type(JunkMate_BankBusy) == "function" and Call(JunkMate_BankBusy) and true or false end

----------------------------------------------------------------------------
-- Moving
----------------------------------------------------------------------------

local run
function ns.Moving() return run end

local driver = CreateFrame("Frame")
driver.wait = 0
driver:Hide()

local function Finish(why)
    local done = run
    run = nil
    driver:Hide()
    if not done then return end
    done.why = why
    ns.BankChanged("moved", done)
end
function ns.StopMoving() if run then Finish("asked") end end

-- Where part of a stack can go: a stack of the same with room, or an empty
-- slot of a plain bag.
local function Place(id, amount, where, maxStack)
    local empty
    for _, bag in ipairs(where == "bank" and ns.Containers() or Bags()) do
        local slots = tonumber((Call(C_Container.GetContainerNumSlots, bag))) or 0
        local _, family = Call(C_Container.GetContainerNumFreeSlots, bag)
        for slot = 1, slots do
            local there, count, locked = At(bag, slot)
            if there == id and not locked and count + amount <= maxStack then return bag, slot end
            if not there and not empty and (tonumber(family) or 0) == 0 then empty = { bag, slot } end
        end
    end
    if empty then return empty[1], empty[2] end
end

-- Whether a whole stack fits: a free slot, or room on stacks of the same.
local function Fits(step)
    local where = step.item.where == "bank" and "bags" or "bank"
    local used, all = ns.Room(where)
    if used < all then return true end
    local room = 0
    for _, item in ipairs(where == "bank" and ns.BankItems() or ns.BagItems()) do
        if item.id == step.item.id then room = room + math.max(0, item.maxStack - item.count) end
    end
    return room > 0
end

local function Begin(step)
    local item = step.item
    local id, count, locked = At(item.bag, item.slot)
    if id ~= item.id then return "gone" end
    if locked then return "wait" end
    local ok, why = ns.CanMove()
    if not ok then return "stop", why end
    local toBank = item.where == "bags"
    if not Fits(step) then return "stop", toBank and "The bank is full." or "Your bags are full." end
    step.before = count
    if step.amount and step.amount < count then
        local bag, slot = Place(item.id, step.amount, toBank and "bank" or "bags", item.maxStack)
        if not bag then return "stop", toBank and "No free slot in the bank." or "No free slot in your bags." end
        C_Container.SplitContainerItem(item.bag, item.slot, step.amount)
        C_Container.PickupContainerItem(bag, slot)
        -- Anything left in hand goes back where it came from.
        if CursorHasItem and Call(CursorHasItem) and ClearCursor then ClearCursor() end
        step.goal = count - step.amount
    elseif toBank then
        C_Container.UseContainerItem(item.bag, item.slot, nil, ns.BankType(), false)
        step.goal = 0
    else
        C_Container.UseContainerItem(item.bag, item.slot)
        step.goal = 0
    end
    step.began = GetTime()
    return "began"
end

local function Step()
    local step = run.steps[run.at]
    if not step then return Finish(nil) end
    if not ns.bankOpen then return Finish("The bank closed before everything was moved.") end
    if step.began then
        local id, count, locked = At(step.item.bag, step.item.slot)
        if id ~= step.item.id then count = 0 end
        if count < step.before and not locked then
            -- What the bag had room for may be only part of it.
            run.items, run.done = run.items + step.before - count, run.done + 1
            run.at = run.at + 1
            run.hold = GetTime() + SETTLE
            ns.BankChanged("moving", run)
        elseif GetTime() - step.began > GIVE_UP then
            run.refused = run.refused + 1
            if count < step.before then run.items = run.items + step.before - count end
            run.at = run.at + 1
            ns.BankChanged("moving", run)
        end
        return
    end
    if run.hold and GetTime() < run.hold then return end
    if ns.Busy() then
        -- JunkMate is putting stacks together.
        step.waited = step.waited or GetTime()
        if GetTime() - step.waited > 30 then Finish("JunkMate is still moving things. Try again in a moment.") end
        return
    end
    local how, why = Begin(step)
    if how == "stop" then return Finish(why) end
    if how == "gone" then
        run.refused = run.refused + 1
        run.at = run.at + 1
    elseif how == "wait" then
        step.waited = step.waited or GetTime()
        if GetTime() - step.waited > GIVE_UP then run.refused = run.refused + 1; run.at = run.at + 1 end
    end
end

driver:SetScript("OnUpdate", function(self, elapsed)
    if not run then self:Hide(); return end
    self.wait = self.wait + elapsed
    if self.wait < STEP then return end
    self.wait = 0
    local ok, why = ns.Try("move", Step)
    if not ok and run then Finish("Something went wrong: " .. tostring(why)) end
end)

-- Moves steps { item, amount (nil: all of the stack) }, each across to the
-- other side. label names it for what is said after.
function ns.Move(steps, label, to)
    if run or #steps == 0 then return false end
    local ok, why = ns.CanMove()
    if not ok then return false, why end
    run = { steps = steps, at = 1, done = 0, items = 0, refused = 0, label = label, to = to, id = steps[1].item and steps[1].item.id }
    driver.wait = STEP
    driver:Show()
    ns.BankChanged("moving", run)
    return true
end

-- All of a row, its smallest stacks first; one stack (its biggest); or a number.
function ns.StepsFor(row, how, amount)
    local stacks = {}
    for _, item in ipairs(row.stacks) do if not item.locked then stacks[#stacks + 1] = item end end
    table.sort(stacks, function(a, b) return a.count < b.count end)
    local steps = {}
    if how == "stack" then
        if stacks[1] then steps[1] = { item = stacks[#stacks] } end
    elseif how == "amount" then
        local left = math.max(1, math.floor(tonumber(amount) or 1))
        for _, item in ipairs(stacks) do
            if left <= 0 then break end
            local take = math.min(left, item.count)
            steps[#steps + 1] = { item = item, amount = take < item.count and take or nil }
            left = left - take
        end
    else
        for _, item in ipairs(stacks) do steps[#steps + 1] = { item = item } end
    end
    return steps
end

-- What a finished run says, and whether it is bad news.
function ns.MovedText(done)
    local parts = {}
    -- A name the game hadn't loaded when the move began: it has by now.
    local label = done.label
    if done.id and type(label) == "string" and (label == "" or label:find("^item %d+$")) then label = ns.ItemFacts(done.id) end
    if done.items > 0 then
        parts[1] = ("%s %s."):format(done.to == "bank" and "Put in the bank:" or "Into your bags:",
            label and ("%s%s"):format(label, done.items > 1 and (" x" .. done.items) or "") or ns.Plural(done.done, "stack"))
    end
    if done.refused > 0 then parts[#parts + 1] = ("The game wouldn't move %s."):format(ns.Plural(done.refused, "stack")) end
    if done.why == "asked" then parts[#parts + 1] = "Stopped."
    elseif done.why then parts[#parts + 1] = done.why end
    if #parts == 0 then parts[1] = "Nothing was moved." end
    return table.concat(parts, " "), done.refused > 0 or (done.why ~= nil and done.why ~= "asked")
end

----------------------------------------------------------------------------
-- The bank's own note, and its news
----------------------------------------------------------------------------

function ns.RecordBank()
    if not (ns.bankOpen and ns.db) then return end
    local record = ns.RecordMe()
    if not record then return end
    local items, slots, used = {}, 0, 0
    for _, bag in ipairs(ns.Containers("character")) do slots = slots + (tonumber((Call(C_Container.GetContainerNumSlots, bag))) or 0) end
    -- Nothing readable: keep the last copy.
    if slots == 0 then return end
    for _, item in ipairs(Read(ns.Containers("character"), "bank")) do
        items[item.id] = (items[item.id] or 0) + item.count
        used = used + 1
        if Usable(item.link) then ns.KeepLink(item.id, item.link) end
    end
    record.bank = { seen = time(), items = items, slots = slots, used = used }
end

function ns.BankOpened()
    account = not ns.CanView("character") and ns.CanView("account")
    ns.RecordBank()
end
function ns.BankClosed()
    if run then Finish("The bank closed before everything was moved.") end
end

local due = false
local events = CreateFrame("Frame")
for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED", "PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED", "BANK_TABS_CHANGED",
        "BAG_CONTAINER_UPDATE", "ITEM_LOCK_CHANGED" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event)
    if not (ns.db and ns.bankOpen) then return end
    ns.BankChanged("changed")
    if event == "ITEM_LOCK_CHANGED" or due or not (C_Timer and C_Timer.After) then return end
    due = true
    C_Timer.After(0.5, function() due = false; ns.Try("RecordBank", ns.RecordBank) end)
end)
