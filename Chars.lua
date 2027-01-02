local _, ns = ...

-- Your characters: what each one keeps in the bank, as last seen.
--
-- Nothing crosses realms or factions: every list here is this realm's (the
-- server number in the character's GUID) and this faction's only. Characters
-- and their banks come from BagMate's own records and, when it is installed,
-- AltGlance's, whichever is the newer.
--
-- Saved: db.chars[guid] = { fullName, faction, classFile, bank = { seen,
-- items = { [id] = n }, slots, used } }, db.links[id] = link.

local Usable = ns.Usable

function ns.MyKey()
    local guid = UnitGUID and UnitGUID("player")
    return Usable(guid) and type(guid) == "string" and guid or nil
end

local function Server(key)
    return type(key) == "string" and key:match("^Player%-(%d+)%-") or nil
end

function ns.MyFaction()
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    return Usable(faction) and faction or nil
end

-- This realm and faction, as one key.
function ns.Side()
    return (Server(ns.MyKey()) or "?") .. "|" .. (ns.MyFaction() or "?")
end

local function FullName()
    if GetUnitName then
        local ok, text = pcall(GetUnitName, "player", true)
        if ok and Usable(text) and type(text) == "string" and text ~= "" then return text end
    end
    local first, second = UnitName and UnitName("player")
    if Usable(first) and Usable(second) and type(second) == "string" and second ~= "" then return first .. " " .. second end
    return Usable(first) and first or nil
end

function ns.RecordMe()
    local key = ns.MyKey()
    if not (key and ns.db) then return end
    ns.db.chars = type(ns.db.chars) == "table" and ns.db.chars or {}
    local record = ns.db.chars[key] or {}
    ns.db.chars[key] = record
    -- Being played, so not deleted: never taken off by itself again.
    if type(ns.db.absent) == "table" and ns.db.absent[key] then ns.db.absent[key], record.keep = nil, true end
    local _, class = nil, nil
    if UnitClass then _, class = UnitClass("player") end
    record.fullName = FullName() or record.fullName
    record.faction = ns.MyFaction() or record.faction
    record.classFile = Usable(class) and class or record.classFile
    record.seen = time()
    return record
end

local function Glance()
    local chars = type(AltGlanceDB) == "table" and AltGlanceDB.chars
    return type(chars) == "table" and chars or {}
end

-- Whether a character was removed, here or in another of these addons
-- (AltGlance's x, JunkMate's forget) or by ns.CheckAccount, and hasn't been
-- played since.
local function Gone(key, record)
    if key == ns.MyKey() then return false end
    local seen = math.max(tonumber(record.seen) or 0, tonumber(type(record.bank) == "table" and record.bank.seen) or 0,
        tonumber(type(Glance()[key]) == "table" and Glance()[key].seen) or 0)
    for _, db in ipairs({ ns.db, type(AltGlanceDB) == "table" and AltGlanceDB or {}, type(JunkMateDB) == "table" and JunkMateDB or {},
        type(MailMateDB) == "table" and MailMateDB or {} }) do
        for _, field in ipairs({ "forgotten", "absent" }) do
            local when = type(db[field]) == "table" and tonumber(db[field][key])
            if when and seen <= when then return true end
        end
    end
    return false
end

-- What a character keeps in the bank, as last known: { items, seen }.
function ns.BankOf(key)
    local own = ns.db.chars and ns.db.chars[key] and ns.db.chars[key].bank
    local other = Glance()[key]
    local items = type(other) == "table" and type(other.bankItems) == "table" and other.bankItems
    if items and (not own or (tonumber(other.bankSeen) or 0) > (tonumber(own.seen) or 0) + 5) then
        return { items = items, seen = other.bankSeen }
    end
    return own
end
-- What a character carries, from AltGlance (or nil).
function ns.BagsOf(key)
    local other = Glance()[key]
    return type(other) == "table" and type(other.bagItems) == "table" and other.bagItems or nil
end

-- Your other characters here, by name.
function ns.Characters()
    local me, faction, server = ns.MyKey(), ns.MyFaction(), Server(ns.MyKey())
    local found, list = {}, {}
    if not (me and faction and server and ns.db) then return list end
    local mine = (ns.db.chars and ns.db.chars[me] or {}).fullName or FullName()
    local function Take(key, record)
        if found[key] or key == me or type(record) ~= "table" or Gone(key, record) then return end
        if Server(key) ~= server or record.faction ~= faction then return end
        local full = record.fullName
        if type(full) ~= "string" or full == "" or full == mine then return end
        found[key] = true
        list[#list + 1] = { key = key, fullName = full, classFile = record.classFile, level = record.level }
    end
    for key, record in pairs(ns.db.chars or {}) do Take(key, record) end
    for key, record in pairs(Glance()) do Take(key, record) end
    table.sort(list, function(a, b) return a.fullName < b.fullName end)
    return list
end

-- Compares your characters with the ones the game says are on the account
-- (Roster.lua): deleted ones leave every list, and ones it knows again come
-- back. True when something changed.
function ns.CheckAccount()
    local me = ns.MyKey()
    if not (ns.db and me and ns.MyFaction() and ns.SweepAccount) then return false end
    ns.db.absent = type(ns.db.absent) == "table" and ns.db.absent or {}
    ns.db.known = type(ns.db.known) == "table" and ns.db.known or {}
    local people = {}
    for _, entry in ipairs(ns.Characters()) do
        local own, other = (ns.db.chars or {})[entry.key] or {}, Glance()[entry.key] or {}
        people[#people + 1] = { key = entry.key, fullName = entry.fullName, keep = own.keep or other.keep,
            seen = math.max(tonumber(own.seen) or 0, tonumber(other.seen) or 0) }
    end
    for key in pairs(ns.db.absent) do
        local record = (ns.db.chars or {})[key]
        if type(record) == "table" and type(record.fullName) == "string" and Server(key) == Server(me) and record.faction == ns.MyFaction() then
            people[#people + 1] = { key = key, fullName = record.fullName, aside = true }
        end
    end
    local changed
    changed, ns.db.accountCheck = ns.SweepAccount(((ns.db.chars or {})[me] or {}).fullName or FullName(), people, ns.db.absent, ns.db.known)
    if #ns.EraseGone(ns.db, { "chars" }) > 0 then changed = true end
    return changed
end
function ns.CheckAccountSoon()
    if not ns.AskAccount then return end
    ns.AskAccount(function()
        local ok, changed = ns.Try("CheckAccount", ns.CheckAccount)
        if ok and changed and ns.H and ns.H.RefreshAlts then ns.Try("RefreshAlts", ns.H.RefreshAlts) end
    end)
end

-- What is known of one of your characters, for a tooltip or the strip along
-- the bottom of the window: AltGlance's notes, else the little kept here.
function ns.AboutCharacter(tip, key, name)
    local own, noted = (ns.db.chars or {})[key], Glance()[key]
    own, noted = type(own) == "table" and own or {}, type(noted) == "table" and noted or {}
    local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[noted.classFile or own.classFile or ""] or {}
    tip:SetText(name or noted.fullName or own.fullName or "?", color.r or 1, color.g or 1, color.b or 1)
    local level = tonumber(noted.level) or tonumber(own.level)
    if level then
        local xp, most = tonumber(noted.xp), tonumber(noted.xpMax)
        tip:AddLine(("Level %d%s%s"):format(level, type(noted.class) == "string" and (" " .. noted.class) or "",
            xp and most and most > 0 and (", %d%% of the way to %d"):format(xp / most * 100, level + 1) or ""), 1, 1, 1)
    end
    if tonumber(noted.money) then tip:AddLine("Has " .. ns.MoneyText(noted.money), 1, 1, 1) end
    local seen = tonumber(noted.seen)
    if type(noted.zone) == "string" and noted.zone ~= "" then
        tip:AddLine("Last in " .. noted.zone .. (seen and (", " .. ns.Ago(seen)) or ""), 0.8, 0.8, 0.8)
    elseif seen then
        tip:AddLine("Last played " .. ns.Ago(seen), 0.8, 0.8, 0.8)
    end
    if tonumber(noted.bagFree) and tonumber(noted.bagTotal) then
        tip:AddLine(("Bags: %d of %d free"):format(noted.bagFree, noted.bagTotal), 0.8, 0.8, 0.8)
    end
    for _, profession in ipairs(type(noted.professions) == "table" and noted.professions or {}) do
        if type(profession) == "table" and type(profession.name) == "string" and tonumber(profession.level) then
            tip:AddLine(profession.name .. " " .. profession.level .. (tonumber(profession.max) and (" / " .. profession.max) or ""), 1, 0.82, 0)
        end
    end
    if next(noted) == nil then tip:AddLine("With the AltGlance addon you'd see their gold, professions and more here.", 0.6, 0.6, 0.6, true) end
end

function ns.KeepLink(id, link)
    if type(link) ~= "string" then return end
    ns.db.links = type(ns.db.links) == "table" and ns.db.links or {}
    ns.db.links[id] = link
end

-- An item's name, icon and quality, from the game or the links noted.
function ns.ItemFacts(id)
    local name, icon, quality
    if C_Item and C_Item.GetItemInfo then
        local ok, itemName, _, itemQuality = pcall(C_Item.GetItemInfo, id)
        if ok and Usable(itemName) and itemName ~= "" then name, quality = itemName, itemQuality end
    end
    if C_Item and C_Item.GetItemIconByID then
        local ok, texture = pcall(C_Item.GetItemIconByID, id)
        if ok then icon = texture end
    end
    local link = (type(ns.db.links) == "table" and ns.db.links[id])
        or (type(AltGlanceDB) == "table" and type(AltGlanceDB.itemLinks) == "table" and AltGlanceDB.itemLinks[id])
    if not name and type(link) == "string" then name = link:match("%[(.+)%]") end
    return name or ("item " .. tostring(id)), icon, quality
end


local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "PLAYER_LOGIN")
pcall(events.RegisterEvent, events, "BANKFRAME_OPENED")
events:SetScript("OnEvent", function(_, event)
    if not ns.db then return end
    if event == "BANKFRAME_OPENED" then ns.CheckAccountSoon() return end
    ns.Try("RecordMe", ns.RecordMe)
    -- The names on the account come a little after login.
    if C_Timer and C_Timer.After then C_Timer.After(10, ns.CheckAccountSoon) end
end)
