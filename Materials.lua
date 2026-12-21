local _, ns = ...

-- What the Deposit tab offers: materials by kind (as AltGlance's Send
-- materials does), what the bank already has some of, and what AltGlance's
-- crafting plan wants out of the bank. Kept in the bags: what a quest in your
-- log asks for, and what JunkMate sets aside to mail, sell or disenchant.

local Usable = ns.Usable

local SUB = (Enum and Enum.ItemTradeGoodsSubclass) or {}
local CLASS = (Enum and Enum.ItemClass) or {}
local TRADE_GOODS = CLASS.Tradegoods or 7
local WEAPON, ARMOR, GEM, RECIPE, QUEST = CLASS.Weapon or 2, CLASS.Armor or 4, CLASS.Gem or 3, CLASS.Recipe or 9, CLASS.Questitem or 12
local JEWELCRAFTING = SUB.Jewelcrafting or 4

-- Gems and pearls by item ID: Forever files them under "Other" trade goods.
local GEM_IDS = {}
for _, id in ipairs({ 774, 818, 1210, 1206, 1705, 1529, 3864, 7909, 7910, 12799, 12361, 12364, 12800,
        11754, 5498, 5500, 7971, 13926, 12363 }) do
    GEM_IDS[id] = true
end
-- What fishing brings up besides "Raw ..." fish.
local FISH_NAMES = {}
for _, name in ipairs({ "Oily Blackmouth", "Firefin Snapper", "Stonescale Eel", "Deviate Fish",
        "Darkclaw Lobster", "Winter Squid", "Lightning Eel", "Large Raw Mightfish", "Spinefin Halibut",
        "Feltail", "Bloodfin Catfish", "Small Barnacled Clam", "Thick-shelled Clam", "Big-mouth Clam",
        "Soft-shelled Clam", "Clam Meat", "Tangy Clam Meat", "Zesty Clam Meat", "Golden Pearl",
        "Black Pearl", "Iridescent Pearl", "Small Lustrous Pearl" }) do
    FISH_NAMES[name] = true
end
local OWN_SUBCLASS = {
    [SUB.MetalAndStone or 7] = true, [SUB.Herb or 9] = true, [SUB.Leather or 6] = true, [SUB.Cloth or 5] = true,
}
local function Goods(subclass)
    return function(classID, subclassID) return classID == TRADE_GOODS and subclassID == subclass end
end

ns.KINDS = {
    { key = "ore", label = "Ore and stone", match = Goods(SUB.MetalAndStone or 7) },
    { key = "herb", label = "Herbs", match = Goods(SUB.Herb or 9) },
    { key = "leather", label = "Leather", match = Goods(SUB.Leather or 6) },
    { key = "cloth", label = "Cloth", match = Goods(SUB.Cloth or 5) },
    { key = "gems", label = "Gems", match = function(classID, subclassID, _, id)
        return GEM_IDS[id] or classID == GEM or (classID == TRADE_GOODS and subclassID == JEWELCRAFTING)
    end },
    { key = "recipes", label = "Recipes and patterns", match = function(classID) return classID == RECIPE end },
    { key = "fish", label = "Fishing catch", match = function(classID, _, _, _, name)
        if type(name) ~= "string" then return false end
        return FISH_NAMES[name] or (name:sub(1, 4) == "Raw " and (classID == TRADE_GOODS or classID == 0))
    end },
    { key = "other", label = "Other trade goods", match = function(classID, subclassID, _, id, name)
        if classID ~= TRADE_GOODS or OWN_SUBCLASS[subclassID] or GEM_IDS[id] or subclassID == JEWELCRAFTING then return false end
        return not (type(name) == "string" and (FISH_NAMES[name] or name:sub(1, 4) == "Raw "))
    end },
    { key = "disenchant", label = "Gear to disenchant", match = function(classID, _, quality)
        return (classID == WEAPON or classID == ARMOR) and Usable(quality) and quality >= 2 and quality <= 4
    end },
}

function ns.KindsOn()
    if type(ns.db.kinds) ~= "table" then
        ns.db.kinds = { ore = true, herb = true, leather = true, cloth = true }
        -- AltGlance's choice, if any is on there.
        local theirs = type(AltGlanceDB) == "table" and type(AltGlanceDB.mailKinds) == "table" and AltGlanceDB.mailKinds or {}
        for _, kind in ipairs(ns.KINDS) do
            if theirs[kind.key] then
                for _, each in ipairs(ns.KINDS) do ns.db.kinds[each.key] = theirs[each.key] and true or false end
                break
            end
        end
    end
    return ns.db.kinds
end

----------------------------------------------------------------------------
-- Kept in the bags
----------------------------------------------------------------------------

local NBSP = string.char(194, 160)
local function Trim(text)
    local before
    repeat
        before = text
        text = text:match("^[ \t\r\n]*(.-)[ \t\r\n]*$")
        if text:sub(1, 2) == NBSP then text = text:sub(3) end
        if text:sub(-2) == NBSP then text = text:sub(1, -3) end
    until text == before
    return text
end

-- "4/6 Linen Cloth" or "Linen Cloth: 4/6": the name and how many.
local function Objective(text, required)
    if type(text) ~= "string" then return end
    text = text:gsub("%s*%(.-%)%s*$", "")
    local name, _, need = text:match("^(.-):%s*(%d+)%s*/%s*(%d+)%s*$")
    if not name then _, need, name = text:match("^%s*(%d+)%s*/%s*(%d+)%s+(.-)%s*$") end
    if name then name = Trim(name) end
    if not name or name == "" then return end
    return name, tonumber(required) or tonumber(need)
end

-- What the quests in your log ask you to collect: name -> how many, and the
-- goals whose words could not be read.
function ns.QuestNeeds()
    local needs, unread = {}, {}
    local log = C_QuestLog
    if not (log and log.GetNumQuestLogEntries and log.GetInfo and log.GetQuestObjectives) then return needs, unread end
    local ok, entries = pcall(log.GetNumQuestLogEntries)
    for index = 1, ok and tonumber(entries) or 0 do
        local okInfo, info = pcall(log.GetInfo, index)
        if okInfo and type(info) == "table" and not info.isHeader and info.questID then
            local okGoals, goals = pcall(log.GetQuestObjectives, info.questID)
            for _, goal in ipairs(okGoals and type(goals) == "table" and goals or {}) do
                if goal.type == "item" then
                    local name, count = Objective(goal.text, goal.numRequired)
                    if name and count and count > 0 then needs[name] = (needs[name] or 0) + count
                    elseif type(goal.text) == "string" and goal.text ~= "" then unread[#unread + 1] = goal.text end
                end
            end
        end
    end
    return needs, unread
end

-- AltGlance's crafting plan: { [itemID] = how many }, and the crafter's key.
function ns.PlanNeeds()
    local db = type(AltGlanceDB) == "table" and AltGlanceDB
    local plan = db and type(db.plan) == "table" and db.plan
    if not (plan and plan.to and type(plan.items) == "table" and #plan.items > 0) then return end
    local needs = {}
    for _, item in ipairs(plan.items) do
        local reagents = item.reagents
        local books = type(db.recipes) == "table" and db.recipes[plan.to]
        local book = type(books) == "table" and books[item.profession]
        for _, recipe in ipairs(type(book) == "table" and type(book.list) == "table" and book.list or {}) do
            if recipe.name == item.name then reagents = recipe.reagents end
        end
        for _, reagent in ipairs(type(reagents) == "table" and reagents or {}) do
            if reagent.id and reagent.n then needs[reagent.id] = (needs[reagent.id] or 0) + reagent.n * (item.count or 1) end
        end
    end
    return needs, plan.to
end


-- Which kind of material a thing is, or nil.
function ns.KindOf(item)
    for _, kind in ipairs(ns.KINDS) do
        if kind.match(item.classID, item.subclassID, item.quality, item.id, item.name) then return kind end
    end
end

-- Gear your SecondOpinion plan wants you to wear: not for the bank, the mail
-- or the disenchanter.
function ns.PlanWants(item)
    if (item.classID ~= WEAPON and item.classID ~= ARMOR) or type(item.link) ~= "string" then return false end
    if type(SecondOpinion_PlanMatch) ~= "function" then return false end
    local ok, lines = pcall(SecondOpinion_PlanMatch, item.link)
    return ok and lines ~= nil
end

local function KeptWhy(item, needs, held)
    if ns.PlanWants(item) then return "your plan wants it worn" end
    if needs[item.name] and (held[item.name] or 0) < needs[item.name] then
        held[item.name] = (held[item.name] or 0) + item.count
        return ("a quest asks for %d"):format(needs[item.name])
    end
    if type(JunkMate_KeepInBags) == "function" then
        local ok, keep = pcall(JunkMate_KeepInBags, item.id)
        if ok and keep then return "JunkMate: to mail or sell" end
    end
end

-- What would go in the bank: the items, what is kept ({ item, why }), how
-- many stacks of each kind there are, and quest goals that can't be read.
-- mode: "kinds", or "same" for what the bank already has some of.
function ns.DepositPlan(mode)
    local on = ns.KindsOn()
    local list, kept, counts, same, held = {}, {}, {}, 0, {}
    local okNeeds, needs, unread = ns.Try("QuestNeeds", ns.QuestNeeds)
    if not okNeeds then needs, unread = {}, {} end
    local inBank = {}
    for _, item in ipairs(ns.BankItems()) do inBank[item.id] = true end
    for _, item in ipairs(ns.BagItems()) do
        if not item.locked and not item.quest then
            local kind = ns.KindOf(item)
            local match = inBank[item.id] and item.maxStack > 1
            if kind then counts[kind.key] = (counts[kind.key] or 0) + 1 end
            if match then same = same + 1 end
            if (mode == "same" and match) or (mode ~= "same" and kind and on[kind.key]) then
                local why = KeptWhy(item, needs, held)
                if not why and not ns.Allowed(item) then why = "can't go in this bank" end
                if why then kept[#kept + 1] = { item = item, why = why } else list[#list + 1] = item end
            end
        end
    end
    return list, kept, counts, unread, same
end

-- What AltGlance's crafting plan wants out of the bank: { who, items =
-- { item, amount } }, or nil. Yours: what you don't carry yet. Another of
-- your characters': what they don't have yet, for the mail.
function ns.PlanOffer()
    local needs, crafter = ns.PlanNeeds()
    if not needs then return nil end
    local me = ns.MyKey()
    local who
    if crafter ~= me then
        for _, entry in ipairs(ns.Characters()) do if entry.key == crafter then who = entry end end
        if not who then return nil end
    end
    local carried, theirs = {}, {}
    for _, item in ipairs(ns.BagItems()) do carried[item.id] = (carried[item.id] or 0) + item.count end
    if who then
        for _, source in ipairs({ ns.BagsOf(crafter) or {}, (ns.BankOf(crafter) or {}).items or {} }) do
            for id, n in pairs(source) do theirs[id] = (theirs[id] or 0) + n end
        end
    end
    local items = {}
    for id, need in pairs(needs) do needs[id] = need - (carried[id] or 0) - (theirs[id] or 0) end
    for _, item in ipairs(ns.BankItems()) do
        local need = needs[item.id] or 0
        if need > 0 and not item.locked then
            local amount = math.min(need, item.count)
            items[#items + 1] = { item = item, amount = amount }
            needs[item.id] = need - amount
        end
    end
    if #items == 0 then return nil end
    return { who = who and who.fullName or "you", mine = who == nil, items = items }
end
