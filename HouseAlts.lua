local _, ns = ...

-- The Your characters tab: what each of your characters here keeps in the
-- bank, as last seen, and finding a thing across all of them (bags too, where
-- AltGlance knows them).

local H = ns.H
H.AddView("alts", nil)
local view = H.View("alts")

local left, right, head, find, findLabel
local chosenKey

local function Rows()
    local rows = {}
    for _, entry in ipairs(ns.Characters()) do
        local bank, kinds = ns.BankOf(entry.key), 0
        for _ in pairs(bank and bank.items or {}) do kinds = kinds + 1 end
        rows[#rows + 1] = { key = entry.key, name = entry.fullName, classFile = entry.classFile, bank = bank, seen = bank and bank.seen,
            holds = bank and (kinds > 0 and ns.Plural(kinds, "kind") .. " of item" or "|cff777777empty|r") or "|cff777777not seen yet|r" }
    end
    return rows
end

local function ItemRows(items)
    local list = {}
    for id, count in pairs(items or {}) do
        local name, icon, quality = ns.ItemFacts(id)
        list[#list + 1] = { id = id, name = name, icon = icon, quality = quality, count = count }
    end
    table.sort(list, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.id < b.id end)
    return list
end

-- Who has things by that name, this character too.
local function Found(words)
    local list = {}
    local function Look(who, where, items)
        for id, count in pairs(items or {}) do
            local name, icon, quality = ns.ItemFacts(id)
            if name:lower():find(words, 1, true) then
                list[#list + 1] = { id = id, name = name, icon = icon, quality = quality, count = count, who = who, where = where }
            end
        end
    end
    local mine = { bank = {}, bags = {} }
    for _, item in ipairs(ns.BankItems()) do mine.bank[item.id] = (mine.bank[item.id] or 0) + item.count end
    for _, item in ipairs(ns.BagItems()) do mine.bags[item.id] = (mine.bags[item.id] or 0) + item.count end
    Look("You", "bank", mine.bank)
    Look("You", "bags", mine.bags)
    for _, entry in ipairs(ns.Characters()) do
        Look(entry.fullName, "bank", (ns.BankOf(entry.key) or {}).items)
        Look(entry.fullName, "bags", ns.BagsOf(entry.key))
    end
    table.sort(list, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        if a.who ~= b.who then return a.who < b.who end
        return a.where < b.where
    end)
    return list
end

function H.RefreshAlts()
    if not left then return end
    local words = (find:GetText() or ""):lower():match("^%s*(.-)%s*$")
    local rows = Rows()
    local chosen
    for _, row in ipairs(rows) do if row.key == chosenKey then chosen = row end end
    chosen = chosen or rows[1]
    chosenKey = chosen and chosen.key
    left:SetItems(rows, "Log in to your other characters on this realm and faction once, and open their bank, to see them here.", true)
    if #words >= 2 then
        local list = Found(words)
        head:SetText("Everyone who has it, as last seen")
        right:SetItems(list, "Nobody here has anything by that name, as far as was seen.", true)
        return
    end
    if not chosen then head:SetText(""); right:SetItems({}, "", true); return end
    head:SetText(chosen.seen and ("%s's bank, seen %s"):format(chosen.name, ns.Ago(chosen.seen)) or (chosen.bank and (chosen.name .. "'s bank") or "Bank not seen yet"))
    right:SetItems(ItemRows(chosen.bank and chosen.bank.items), chosen.bank and "Empty when last seen." or "Open the bank once on this character to see it here.", true)
end

function view.build(_, parent)
    findLabel = H.Text(parent, "GameFontNormal")
    findLabel:SetText("Find on everyone")
    find = H.Box(parent, 220, false, 40)
    find:SetScript("OnTextChanged", function() H.RefreshAlts() end)
    left = H.List(parent, {
        noHead = true,
        columns = { { key = "holds", width = 150 } },
        fill = function(row, thing)
            row.name:SetText(thing.name)
            local color = thing.classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[thing.classFile]
            if color then row.name:SetTextColor(color.r, color.g, color.b) end
            row.holds:SetText(thing.holds)
        end,
        chosen = function(thing) return thing.key == chosenKey end,
        click = function(thing)
            chosenKey = thing.key
            find:SetText("")
            right:ScrollTo(0)
            H.RefreshAlts()
        end,
        tip = function(thing, row) H.Tip(row, function(tip) ns.AboutCharacter(tip, thing.key, thing.name) end, right.frame) end,
    })
    head = H.Text(parent, "GameFontHighlight")
    right = H.List(parent, {
        icon = true, noHead = true,
        columns = { { key = "who", width = 190 }, { key = "count", width = 54 } },
        fill = function(row, thing)
            row.icon:SetTexture(thing.icon)
            row.name:SetText(thing.name)
            row.name:SetTextColor(H.QualityColor(thing.quality or 1))
            row.who:SetText(thing.who and ("|cffbbbbbb%s, %s|r"):format(thing.who, thing.where) or "")
            row.count:SetText(thing.count and thing.count > 1 and ("x" .. thing.count) or "")
        end,
        tip = function(thing, row) if thing.id then H.Tip(row, function(tip) tip:SetItemByID(thing.id) end, left.frame) end end,
    })
    H.OnLayout(function(M)
        local width = 390
        findLabel:ClearAllPoints()
        findLabel:SetPoint("LEFT", parent, "TOPLEFT", 4, -M.button / 2)
        find:ClearAllPoints()
        find:SetPoint("TOPLEFT", 130, 0)
        left.frame:ClearAllPoints()
        left.frame:SetPoint("TOPLEFT", 0, -M.button - 8)
        left.frame:SetPoint("BOTTOMLEFT", 0, 0)
        left.frame:SetWidth(width)
        head:ClearAllPoints()
        head:SetPoint("LEFT", parent, "TOPLEFT", width + 14, -M.button / 2)
        right.frame:ClearAllPoints()
        right.frame:SetPoint("TOPLEFT", width + 8, -M.button - 8)
        right.frame:SetPoint("BOTTOMRIGHT", 0, 0)
    end)
end
-- For a new player (PadHints.lua).
H.AddTips("alts", {
    { id = "alts-pick", text = "Choose a character to see what is in their bank. It is as they last left it.", at = function() return left.frame end },
    { id = "alts-find", text = "Looking for something? Type its name here to see who has it.", at = function() return find end },
})

function view.show() H.RefreshAlts() end
function view.target() return left.rows[1] end
function view.leave() if find then find:ClearFocus() end end
function view.hide() if find then find:ClearFocus(); find:SetText("") end end
function view.back()
    if find and (find:GetText() or "") ~= "" then find:SetText(""); find:ClearFocus(); H.RefreshAlts(); return true end
end

-- Once, as the bank opens: what JunkMate has to tidy, on its tab.
local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "BANKFRAME_OPENED")
events:SetScript("OnEvent", function()
    if not (ns.db and C_Timer and C_Timer.After) then return end
    C_Timer.After(1.2, function()
        local frame = H.Frame()
        if ns.bankOpen and frame and frame:IsShown() and ns.JunkMate() then ns.Try("CountTidy", H.CountTidy) end
        if ns.bankOpen and frame and frame:IsShown() and ns.AuctionMate and ns.AuctionMate() then ns.Try("CountRecipes", H.CountRecipes) end
    end)
end)
