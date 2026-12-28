local _, ns = ...

-- The Bank slots tab: the bank's bag slots, what bag is in each, buying the
-- next one, and putting bags in or taking them out.
--
-- The bags in the bank's slots are items themselves, in a container of their
-- own (Characterbanktab, Accountbanktab), slot by slot.
-- Buying goes through the game's own button template, so the game asks and
-- the game buys: an addon may not.

local H = ns.H
H.AddView("slots", nil)
local view = H.View("slots")

local left, right, head, note, takeButton, buyButton, buyHint
local chosen = nil           -- the slot's number
local dirty = false
local pending                -- what was asked: { index, at, how }

local function Types() return Enum and Enum.BankType or {} end
local function Holder()
    local index = Enum and Enum.BagIndex or {}
    return ns.Account() and index.Accountbanktab or index.Characterbanktab
end
local function First()
    local index = Enum and Enum.BagIndex or {}
    return ns.Account() and index.AccountBankTab_1 or index.CharacterBankTab_1
end

-- Every slot: { index, state = "bank", "bag", "empty", "next" or "later",
-- name, icon, slots, free, cost }.
local function Slots()
    local list = {}
    local kind = ns.BankType()
    local bought = tonumber(H.Call(C_Bank and C_Bank.FetchNumPurchasedBankTabs, kind)) or 0
    local most = tonumber(H.Call(C_Bank and C_Bank.FetchMaxNumBankTabs, kind)) or bought
    local offer = H.Call(C_Bank and C_Bank.FetchNextPurchasableBankTabData, kind)
    local holder, first = Holder(), First()
    for index = 1, math.max(bought, most) do
        local slot = { index = index }
        local container = first and first + index - 1
        slot.slots = container and tonumber(H.Call(C_Container.GetContainerNumSlots, container)) or 0
        slot.free = container and tonumber((H.Call(C_Container.GetContainerNumFreeSlots, container))) or 0
        if index > bought then
            slot.state = index == bought + 1 and offer and "next" or "later"
            slot.cost = index == bought + 1 and type(offer) == "table" and tonumber(offer.tabCost) or nil
            slot.canAfford = type(offer) == "table" and offer.canAfford
            slot.name = "Not bought yet"
        elseif index == 1 then
            slot.state, slot.name, slot.icon = "bank", "The bank itself", 133633
        else
            local info = holder and H.Call(C_Container.GetContainerItemInfo, holder, index)
            if type(info) == "table" then
                slot.state, slot.icon, slot.quality, slot.id = "bag", info.iconFileID, info.quality, info.itemID
                slot.name = type(info.hyperlink) == "string" and ns.Usable(info.hyperlink) and info.hyperlink:match("%[(.-)%]") or (ns.ItemFacts(info.itemID))
            elseif slot.slots > 0 then
                slot.state, slot.name, slot.icon = "bag", "A bag", 133633
            else
                slot.state, slot.name = "empty", "Empty: put a bag here"
            end
        end
        list[#list + 1] = slot
    end
    return list
end

-- The bags in your bags that could go in, biggest first.
local function Spare()
    local list = {}
    for _, item in ipairs(ns.BagItems()) do
        if (item.classID == 1 or item.classID == 11) and not item.locked then list[#list + 1] = item end
    end
    table.sort(list, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.slot < b.slot end)
    return list
end

local function Chosen(slots)
    for _, slot in ipairs(slots) do if slot.index == chosen then return slot end end
end

function H.RefreshSlots()
    if not left then return end
    dirty = false
    local slots = Slots()
    if not Chosen(slots) then
        chosen = nil
        for _, slot in ipairs(slots) do if not chosen and (slot.state == "empty" or slot.state == "next") then chosen = slot.index end end
        chosen = chosen or 1
    end
    left:SetItems(slots, "The game hasn't said what slots this bank has.", true)
    local slot = Chosen(slots)
    local rows = {}
    takeButton:SetShown(slot ~= nil and slot.state == "bag")
    buyButton:SetShown(slot ~= nil and slot.state == "next" and ns.buyTemplate == true)
    buyHint:SetText("")
    note:SetText("")
    if not slot then head:SetText(""); right:SetItems({}, "", true); return end
    if slot.state == "bank" then
        head:SetText(("The bank itself: %d slots, %d free"):format(slot.slots, slot.free))
        right:SetItems({}, "This part is always yours. Add bags in the slots below it for more room.", true)
        return
    end
    if slot.state == "next" then
        head:SetText(("Buy slot %d for %s"):format(slot.index, slot.cost and ns.MoneyText(slot.cost) or "?"))
        local affordable = slot.canAfford ~= false
        buyButton:SetLabel("Buy this slot")
        buyButton:Allow(affordable)
        buyHint:SetText(not ns.buyTemplate and "Buy it in the game's window (the button at the top)."
            or (affordable and "The game asks before it buys." or "Not enough money yet."))
        right:SetItems({}, "A bought slot holds one bag, and everything in that bag is bank space.", true)
        return
    end
    if slot.state == "later" then
        head:SetText(("Slot %d"):format(slot.index))
        right:SetItems({}, "Buy the slot before it first.", true)
        return
    end
    if slot.state == "bag" then
        head:SetText(("%s: %d slots, %d free"):format(slot.name, slot.slots, slot.free))
        takeButton:SetLabel("Take this bag out")
        takeButton:Allow(slot.slots == slot.free)
        note:SetText(slot.slots == slot.free and "" or "Empty it to take it out.")
        rows[1] = { head = "Change it for" }
    else
        head:SetText(("Slot %d is empty"):format(slot.index))
    end
    local spare = Spare()
    if #spare == 0 then rows = {} end
    for _, item in ipairs(spare) do rows[#rows + 1] = { bagItem = item, name = item.name } end
    right:SetItems(rows, slot.state == "bag" and "No spare bag in your bags to change it for." or "No spare bag in your bags to put here.", true)
end

local function Cursor()
    return CursorHasItem and H.Call(CursorHasItem)
end

function H.PutBagIn(item)
    if ns.Moving() or ns.Busy() then H.Say("One moment: things are still moving.", true); return end
    local ok, why = ns.CanMove()
    if not ok then H.Say(why, true); return end
    local holder = Holder()
    if not (holder and chosen) then return end
    C_Container.PickupContainerItem(item.bag, item.slot)
    if not Cursor() then H.Say("The game wouldn't pick that bag up.", true); return end
    C_Container.PickupContainerItem(holder, chosen)
    -- The game answers on the cursor: the bag put back, or the old one in hand.
    if Cursor() then ClearCursor() end
    pending = { index = chosen, at = GetTime(), how = "in", id = item.id }
    H.Say("Putting the bag in...")
end

function H.TakeBagOut()
    if ns.Moving() or ns.Busy() then H.Say("One moment: things are still moving.", true); return end
    local ok, why = ns.CanMove()
    if not ok then H.Say(why, true); return end
    local holder = Holder()
    if not (holder and chosen) then return end
    local bag, slot
    for each = 0, 4 do
        local _, family = H.Call(C_Container.GetContainerNumFreeSlots, each)
        for at = 1, tonumber(H.Call(C_Container.GetContainerNumSlots, each)) or 0 do
            if not bag and (tonumber(family) or 0) == 0 and not H.Call(C_Container.GetContainerItemInfo, each, at) then bag, slot = each, at end
        end
    end
    if not bag then H.Say("Your bags are full.", true); return end
    C_Container.PickupContainerItem(holder, chosen)
    if not Cursor() then H.Say("The game wouldn't let go of that bag.", true); return end
    C_Container.PickupContainerItem(bag, slot)
    if Cursor() then ClearCursor() end
    pending = { index = chosen, at = GetTime(), how = "out" }
    H.Say("Taking the bag out...")
end

function H.PickSlot(thing)
    chosen = thing.index
    right:ScrollTo(0)
    H.RefreshSlots()
    H.PadRefresh()
end

function view.build(_, parent)
    left = H.List(parent, {
        icon = true, noHead = true,
        columns = { { key = "size", width = 130 } },
        fill = function(row, thing)
            row.icon:SetTexture(thing.icon or 134400)
            row.icon:SetDesaturated(thing.state == "later" or thing.state == "next" or thing.state == "empty")
            row.name:SetText(("%d.  %s"):format(thing.index, thing.name))
            if thing.state == "bag" then row.name:SetTextColor(H.QualityColor(thing.quality))
            elseif thing.state == "later" then row.name:SetTextColor(0.5, 0.5, 0.5) end
            row.size:SetText(thing.slots > 0 and ("%d slots, %d free"):format(thing.slots, thing.free)
                or (thing.cost and ns.MoneyText(thing.cost) or ""))
        end,
        chosen = function(thing) return thing.index == chosen end,
        click = function(thing) H.PickSlot(thing) end,
        tip = function(thing, row)
            if thing.state == "bag" and thing.id then H.Tip(row, function(tip) tip:SetBagItem(Holder(), thing.index) end, right.frame) end
        end,
    })
    head = H.Text(parent, "GameFontNormal")
    note = H.Text(parent, "GameFontHighlightSmall", "RIGHT")
    note:SetTextColor(0.8, 0.7, 0.4)
    right = H.List(parent, {
        icon = true, noHead = true,
        columns = { { key = "state", width = 60 } },
        fill = function(row, thing)
            row.icon:SetTexture(thing.bagItem.icon)
            row.name:SetText(thing.name)
            row.name:SetTextColor(H.QualityColor(thing.bagItem.quality))
            row.state:SetText("|cff50d050put in|r")
        end,
        click = function(thing) H.PutBagIn(thing.bagItem) end,
        tip = function(thing, row) H.Tip(row, function(tip) tip:SetBagItem(thing.bagItem.bag, thing.bagItem.slot) end, left.frame) end,
    })
    takeButton = H.Button(parent, "Take this bag out", 160, function() H.TakeBagOut() end)
    takeButton:SetPoint("BOTTOMRIGHT", 0, 0)
    takeButton:Hide()
    -- The game's own button, looking like the rest.
    local ok, made = pcall(CreateFrame, "Button", nil, parent, "BankPanelPurchaseButtonScriptTemplate")
    ns.buyTemplate = ok and made ~= nil
    buyButton = H.Button(parent, "Buy this slot", 180, function() end, "go")
    if ns.buyTemplate then
        -- Ours is only the look: the game's button lies over it and is pressed.
        made:SetAllPoints(buyButton)
        made:SetParent(buyButton)
        if made.SetFrameLevel then made:SetFrameLevel((tonumber(buyButton:GetFrameLevel()) or 1) + 5) end
        made:RegisterForClicks("LeftButtonUp")
        local glow = made:CreateTexture(nil, "HIGHLIGHT")
        glow:SetAllPoints()
        glow:SetColorTexture(1, 0.82, 0.3, 0.28)
        made.label = buyButton.label
        buyButton.game = made
        buyButton:EnableMouse(false)
        if SmartNavigation_MarkFrameIgnored then pcall(SmartNavigation_MarkFrameIgnored, buyButton) end
        local allow = buyButton.Allow
        function buyButton:Allow(yes)
            allow(self, yes)
            made:SetEnabled(yes and true or false)
            made:SetAttribute("overrideBankType", ns.BankType())
        end
    end
    buyButton.tall = true
    buyButton:SetPoint("BOTTOMRIGHT", 0, 0)
    buyButton:Hide()
    buyHint = H.Text(parent, "GameFontHighlight", "RIGHT")
    buyHint:SetTextColor(0.75, 0.75, 0.75)
    H.OnLayout(function(M)
        local width = 470
        left.frame:ClearAllPoints()
        left.frame:SetPoint("TOPLEFT", 0, 0)
        left.frame:SetPoint("BOTTOMLEFT", 0, 0)
        left.frame:SetWidth(width)
        head:ClearAllPoints()
        head:SetPoint("TOPLEFT", width + 14, -6)
        right.frame:ClearAllPoints()
        right.frame:SetPoint("TOPLEFT", width + 8, -28)
        right.frame:SetPoint("BOTTOMRIGHT", 0, M.button + 18)
        note:ClearAllPoints()
        note:SetPoint("RIGHT", takeButton, "LEFT", -10, 0)
        buyHint:ClearAllPoints()
        buyHint:SetPoint("RIGHT", buyButton, "LEFT", -10, 0)
    end)
end

-- For a new player (PadHints.lua).
H.AddTips("slots", {
    { id = "slots-pick", text = "Each slot holds one bag, for more room in the bank. Choose a slot to buy it, or to put a bag in it.", at = function() return left.frame end },
})

function view.show() pending = nil; H.RefreshSlots() end
function view.target()
    if buyButton:IsShown() and buyButton.allowed and buyButton.game then return buyButton.game end
    return left.rows[chosen or 1] or left.rows[1]
end
function view.tick()
    if pending and GetTime() - pending.at > 1.2 then
        -- What the game made of it.
        local slot
        for _, each in ipairs(Slots()) do if each.index == pending.index then slot = each end end
        local ok = slot and (pending.how == "out" and slot.state == "empty" or pending.how == "in" and slot.state == "bag" and slot.id == pending.id)
        H.Say(ok and (pending.how == "in" and (slot.name .. " is in slot " .. slot.index .. ".") or "The bag is back in your bags.")
            or "The game didn't take that. Is the bag empty, and the slot yours?", not ok)
        pending = nil
        dirty = true
    end
    if dirty then H.RefreshSlots(); H.PadRefresh() end
end
function H.SlotsDirty() dirty = true end
