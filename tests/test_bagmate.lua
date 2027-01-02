-- BagMate's own logic against the fake API in wow_stub.lua.

local clock = 1800000000
time = function() return clock end
PLAYER_GUID = "Player-1-0001"
GetUnitName = function() return "Mine Wolf" end
UnitClass = function() return "Hunter", "HUNTER" end
UNITS.player = { name = "Mine" }
GetMoney = function() return 5000 end
local calls = {}
local function Last(name) for i = #calls, 1, -1 do if calls[i][1] == name then return calls[i] end end end
local function Count(name) local n = 0; for _, call in ipairs(calls) do if call[1] == name then n = n + 1 end end return n end

Enum.BankType = { Character = 0, Guild = 1, Account = 2 }
Enum.BagIndex = { Accountbanktab = -3, Characterbanktab = -2, Backpack = 0, ReagentBag = 5, CharacterBankTab_1 = 6, CharacterBankTab_2 = 7, CharacterBankTab_3 = 8, AccountBankTab_1 = 15 }

local INFO = { [2589] = { "Linen Cloth", 7, 5, 20 }, [2770] = { "Copper Ore", 7, 7, 20 }, [50] = { "Bread", 0, 0, 20 }, [60] = { "Quest Thing", 12, 0, 1 },
    [70] = { "Small Bag", 1, 0, 1 }, [80] = { "Sword", 2, 7, 1 } }
local SIZE, box = {}, {}
local function Put(bag, slot, id, count) box[bag][slot] = { itemID = id, stackCount = count, quality = 1, iconFileID = 1, hyperlink = "|h[" .. INFO[id][1] .. "]|h" } end
local function Reset()
    SIZE = { [0] = 16, [6] = 24, [7] = 6, [8] = 0, [-2] = 3, [1] = 0, [2] = 0, [3] = 0, [4] = 0, [5] = 0 }
    box = {}
    for bag in pairs(SIZE) do box[bag] = {} end
    Put(0, 1, 2589, 20) Put(0, 2, 2589, 7) Put(0, 3, 2770, 5) Put(0, 4, 50, 3) Put(0, 5, 60, 1) Put(0, 6, 70, 1) Put(0, 7, 80, 1)
    Put(6, 1, 2589, 15) Put(6, 2, 2770, 20) Put(7, 1, 2770, 10) Put(-2, 2, 70, 1)
end
Reset()
local cursor
local dead, slow = false, nil
local function Free(bag) local n = SIZE[bag] or 0; for _ in pairs(box[bag] or {}) do n = n - 1 end return n end
local function Store(bags, id, n)
    for _, bag in ipairs(bags) do for s = 1, SIZE[bag] do local i = box[bag][s]; if i and i.itemID == id and n > 0 then local add = math.min(n, INFO[id][4] - i.stackCount); i.stackCount, n = i.stackCount + add, n - add end end end
    for _, bag in ipairs(bags) do for s = 1, SIZE[bag] do if n > 0 and not box[bag][s] then Put(bag, s, id, n); n = 0 end end end
    return n
end
C_Container = {
    GetContainerNumSlots = function(b) return SIZE[b] or 0 end,
    GetContainerNumFreeSlots = function(b) return Free(b), 0 end,
    GetContainerItemInfo = function(b, s) return box[b] and box[b][s] or nil end,
    UseContainerItem = function(b, s, ...)
        calls[#calls + 1] = { "Use", b, s, ... }
        assert(BANK_IS_OPEN, "used a thing with the bank closed")
        if dead then return end
        local item = box[b][s]
        local left = Store(b >= 6 and { 0 } or { 6, 7 }, item.itemID, item.stackCount)
        if left == 0 then box[b][s] = nil else item.stackCount = left end
    end,
    SplitContainerItem = function(b, s, n) calls[#calls + 1] = { "Split", b, s, n }; cursor = { b, s, n } end,
    PickupContainerItem = function(b, s)
        calls[#calls + 1] = { "Pickup", b, s }
        if not cursor then if box[b][s] then cursor = { b, s } end return end
        local from = box[cursor[1]][cursor[2]]
        local n = cursor[3] or from.stackCount
        if box[b][s] and box[b][s].itemID == from.itemID then box[b][s].stackCount = box[b][s].stackCount + n elseif not box[b][s] then Put(b, s, from.itemID, n) else return end
        from.stackCount = from.stackCount - n
        if from.stackCount <= 0 then box[cursor[1]][cursor[2]] = nil end
        cursor = nil
    end,
    SortBank = function(kind) calls[#calls + 1] = { "Sort", kind } end,
}
C_Item = { GetItemInfoInstant = function(id) return id, "", "", "", 1, INFO[id][2], INFO[id][3] end, GetItemInfo = function(id) return INFO[id] and INFO[id][1], "", 1 end,
    GetItemMaxStackSizeByID = function(id) return INFO[id][4] end }
CursorHasItem = function() return cursor ~= nil end
ClearCursor = function() cursor = nil end
Screenshot, ReloadUI = function() end, function() end
local bought = 3
C_Bank = {
    CanViewBank = function(kind) return kind == 0 end, CanUseBank = function() return true end,
    FetchPurchasedBankTabIDs = function(kind) if kind ~= 0 then return {} end local t = {}; for i = 1, bought do t[i] = 5 + i end return t end,
    FetchNumPurchasedBankTabs = function() return bought end, FetchMaxNumBankTabs = function() return 5 end,
    FetchNextPurchasableBankTabData = function() return { tabCost = 1000, canAfford = true } end,
    CloseBankFrame = function() calls[#calls + 1] = { "Close" } end,
}
AltGlanceDB = { chars = {
    ["Player-1-0002"] = { fullName = "Bank Wolf", faction = "Alliance", classFile = "MAGE", bankItems = { [2770] = 33 }, bagItems = { [2589] = 4 }, bankSeen = clock - 100 },
    ["Player-1-0003"] = { fullName = "Horde Alt", faction = "Horde", bankItems = { [2770] = 99 } },
    ["Player-2-0004"] = { fullName = "Other Realm", faction = "Alliance", bankItems = { [2770] = 98 } },
} }

BankFrame = CreateFrame("Frame")
BankFrame:Hide()
local ns = LoadAddon(ADDON_DIR, "BagMate")
local function check(cond, what) if not cond then error("CHECK FAILED: " .. what, 2) end; io.write("pass  ", what, "\n") end
local function RunAfters() local list = AFTERS; AFTERS = {}; for _, fn in ipairs(list) do fn() end end
local H = ns.H
local function Frame(test) for _, f in ipairs(Frames()) do if f.__shown and test(f) then return f end end end
local function Words(f) local label = rawget(f, "label"); return label and type(label.__text) == "string" and label.__text or "" end
local function ByLabel(start) return Frame(function(f) return Words(f):sub(1, #start) == start and f.__scripts.OnClick end) or error("no button starting " .. start, 2) end
local function Click(button) assert(button.allowed ~= false, "pressed a grayed-out button: " .. Words(button)); button.__scripts.OnClick(button) end
local function Row(words, test)
    for _, f in ipairs(Frames()) do
        if rawget(f, "item") and rawget(f, "name") and f.name.__text and f.name.__text:find(words, 1, true) and f.__shown and (not test or test(f.item)) then return f end
    end
    error("no row says " .. words, 2)
end
local function In(where) return function(item) return item.where == where end end
local function Said(words) return Frame(function(f) return rawget(f, "__text") and f.__text:find(words, 1, true) end) ~= nil end
local function Pump(n) for _, f in ipairs(Frames()) do if f.__scripts.OnUpdate and rawget(f, "wait") then for _ = 1, n or 60 do NOW = NOW + 0.2; f.__scripts.OnUpdate(f, 0.2) end end end end
local function Total(bags, id) local n = 0; for _, b in ipairs(bags) do for _, i in pairs(box[b]) do if i.itemID == id then n = n + i.stackCount end end end return n end
local BAGS, BANK = { 0 }, { 6, 7 }

Fire("ADDON_LOADED", "BagMate")
Fire("PLAYER_LOGIN")
-- The bags.
do
    local spots, height = H.PackBags({ { n = 3 }, { n = 4 }, { n = 1 }, { n = 25 } }, 10)
    check(spots[1].column == 0 and spots[2].column == 4 and spots[1].y == spots[2].y, "small groups sit side by side")
    check(spots[3].column == 0 and spots[3].y > spots[2].y and spots[4].y > spots[3].y and height > spots[4].y + 3 * 42, "and the rest go below")
    local function Slot(bag, id)
        local b = CreateFrame("Button")
        b.bagID, b.id, b.point = bag, id, { "BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 0, 0 }
        function b:GetID() return self.id end
        function b:GetNumPoints() return self.point and 1 or 0 end
        function b:ClearAllPoints() self.point = nil end
        function b:SetPoint(...) self.point = { ... } end
        function b:GetPoint() return unpack(self.point) end
        return b
    end
    local game = CreateFrame("Frame")
    for _, k in ipairs({ "MoneyFrame", "NineSlice", "Bg", "PortraitContainer", "TitleContainer", "CountContainer", "TopTileStreaks" }) do game[k] = false end
    game.__shown = true
    game.w, game.h = 430, 300
    function game:SetSize(w, h) self.w, self.h = w, h end
    function game:GetWidth() return self.w end
    function game:GetHeight() return self.h end
    function game:GetFrameLevel() return 3 end
    game.Items = {}
    for slot = 1, 16 do game.Items[slot] = Slot(0, slot) end
    local folded = Slot(1, 1); folded.point = nil; game.Items[17] = folded
    ContainerFrameCombinedBags = game
    local planLink
    function SecondOpinion_PlanMatch(link)
        planLink = planLink or link
        if link == planLink then return { "Meets your SecondOpinion plan: Legs item level 18+ (you wear 13); this is 19." } end
    end
    H.ApplyBags()
    H.KeepBags()
    check(Said("For your plan"), "gear that meets your SecondOpinion plan gets a group of its own")
    SecondOpinion_PlanMatch = nil
    local there, spread = {}, true
    for slot = 1, 16 do
        local p = game.Items[slot].point
        local key = p and p[2] == game and p[4] .. ":" .. p[5]
        if not key or there[key] then spread = false else there[key] = true end
    end
    check(spread, "every slot gets a place of its own")
    check(folded.point == nil, "a folded-up bag stays folded up")
    check(game.w == 431 and game.h > 100, "as wide as the game's own")
    game.Items[1].point = { "BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 0, 0 }
    game.h = 10
    H.KeepBags()
    check(game.h > 100 and game.Items[1].point[2] == game, "and it is put back when the game lays them out again")
    game.Items[16].point = { "TOPLEFT", game, "TOPLEFT", 999, 999 }
    H.KeepBags()
    check(game.Items[16].point[4] ~= 999, "the last slot moved out of place is noticed too")
    ns.db.bags = false
    H.ApplyBags()
    check(not H.BagsOn(), "the setting leaves the game's bags alone")
    ns.db.bags = true
    ContainerFrameCombinedBags = nil
end

-- The banker's chat.
local picked, quests, choices = 0, {}, { { gossipOptionID = 7, icon = 132050, name = "I would like to check my deposit box." } }
C_GossipInfo = { GetOptions = function() return choices end, GetAvailableQuests = function() return quests end,
    GetActiveQuests = function() return {} end, SelectOption = function(id) assert(id == 7); picked = picked + 1 end }
GossipFrame = CreateFrame("Frame"); GossipFrame.s, GossipFrame.a = 1, 1; function GossipFrame:SetScale(v) self.s = v end; function GossipFrame:GetScale() return self.s end; function GossipFrame:SetAlpha(v) self.a = v end; function GossipFrame:GetAlpha() return self.a end
local function Chat() GossipFrame:Show(); Fire("GOSSIP_SHOW") end
local function Seen() return (GossipFrame:GetAlpha() or 1) > 0 and (GossipFrame:GetScale() or 1) > 0.01 end
local function ChatGone() GossipFrame:Hide(); Fire("GOSSIP_CLOSED"); RunAfters() end
Chat()
check(not Seen() and picked == 1, "the banker's chat is never seen, and its choice is made")
ChatGone()
check(not Seen() and GossipFrame:GetScale() == 1, "and stays out of sight, ready for the next")
NOW = NOW + 1
choices[2] = { gossipOptionID = 8, icon = 1, name = "Other" }
Chat()
check(not Seen() and picked == 2 and BagMate_BankerChat() and picked == 2, "with other choices too, and only once")
ChatGone()
choices[1].icon = 5
NOW = NOW + 1
Chat()
check(Seen() and picked == 2, "a guard's list of places shows")
ChatGone()
choices[2], choices[1].icon = nil, 132050
NOW = NOW + 1
quests = { 1 }
Chat()
check(Seen() and picked == 2, "a banker with a quest shows the chat")
NOW = NOW + 1
quests = {}
ChatGone()
ns.db.skipBanker = false
Chat()
check(Seen() and picked == 2, "the setting keeps the chat")
check(BagMate_SkipBanker() == false, "and JunkMate is told BagMate's choice: keep the chat")
NOW = NOW + 1
ns.db.skipBanker = true
check(BagMate_SkipBanker() == true, "or skip it")
ChatGone()
Chat()
RunAfters()
check(Seen() and picked == 3, "if the bank never opens, the chat comes back")
ChatGone()
-- 1.3.3: no check running all session; the chat window opening is watched.
do
    local gossipFrames, polling = 0, false
    for _, f in ipairs(Frames()) do
        -- HouseGossip.lua's frame (PadWatch.lua listens to these and more).
        if f.__events.GOSSIP_SHOW and f.__events.GOSSIP_CLOSED and not f.__events.MERCHANT_SHOW then
            gossipFrames = gossipFrames + 1
            if f.__scripts.OnUpdate then polling = true end
        end
    end
    check(gossipFrames == 1 and not polling, "the banker's chat isn't checked on every frame any more")
    check(not Seen(), "between chats the chat window is see-through")
    GossipFrame:Show()          -- up without GOSSIP_SHOW (another way in)
    GossipFrame.__scripts.OnShow(GossipFrame)
    RunAfters()
    check(Seen(), "a chat that comes up another way is shown as it opens")
    ChatGone()
    check(not Seen(), "and the window is see-through again after")
end
check(#ns.Characters() == 1, "only characters on this realm and faction")
BANK_IS_OPEN = true
BankFrame:Show()
Fire("BANKFRAME_OPENED")
RunAfters()
check(BagMateHouse and BagMateHouse:IsShown() and H.Current() == "bank", "the bank opens BagMate's window")
check(Said("3 of 30 used"), "it says how full the bank is")
check(Row("Copper Ore", In("bank")).item.total == 30 and #Row("Copper Ore", In("bank")).item.stacks == 2, "stacks of a thing are one row")
check(Row("Materials") and Row("Quest items"), "in groups")
check(not ns.JunkMate(), "no Tidy up tab without JunkMate")
H.ShowTab("tidy")
check(H.Current() == "bank", "and no way to it")
H.StepTab(1); H.StepTab(1)
check(H.Current() == "slots", "LB and RB go past it")
H.ShowTab("bank")

-- A padlock on the rows of what JunkMate keeps.
JunkMate_IsKept = function(id) return id == 2770 end
H.RefreshBank()
check(Row(H.PADLOCK .. " Copper Ore", In("bank")) and Row("Linen Cloth", In("bank")), "a kept thing has a padlock in the bank window, others don't")
JunkMate_IsKept = nil
H.RefreshBank()

-- Moving.
Click(Row("Copper Ore", In("bank")))
check(ns.Moving(), "a press starts moving")
Click(Row("Linen Cloth", In("bank")))
check(Said("still moving"), "a second press waits")
Pump()
check(not ns.Moving() and Total(BAGS, 2770) == 35 and Total(BANK, 2770) == 0, "all of it comes out")
check(Said("Into your bags: Copper Ore x30."), "and it says so")
Click(Row("Copper Ore", In("bags")))
Pump()
check(Total(BANK, 2770) == 35 and Last("Use")[5] == 0, "all of it goes in, to this bank")
Click(ByLabel("Moves: all of it"))
Click(Row("Copper Ore", In("bank")))
Pump()
check(Total(BAGS, 2770) == 20, "one stack: the biggest")
Click(ByLabel("Moves: one stack"))
local amount = Frame(function(f) return rawget(f, "__text") == "1" and f.__scripts.OnEnterPressed end)
amount:SetText("4")
Click(Row("Copper Ore", In("bank")))
Pump()
check(Total(BAGS, 2770) == 24 and Count("Split") == 1, "an amount is split off")
check(not cursor, "and nothing is left in hand")
amount:SetText("6")
Click(Row("Copper Ore", In("bags")))
Pump()
check(Total(BANK, 2770) == 17, "and goes back the same way")
Click(ByLabel("Moves: an amount"))
-- A game that won't, a full bank, a closed bank.
dead = true
Click(Row("Bread", In("bags")))
Pump(80)
check(not ns.Moving() and Said("wouldn't move 1 stack"), "what the game refuses is said, and it doesn't ask for ever")
dead = false
local was = SIZE[6]
SIZE[6], SIZE[7] = 0, 0
H.RefreshBank()
Click(Row("Bread", In("bags")))
Pump()
check(Said("The bank is full.") and Total(BAGS, 50) == 3, "a full bank is said")
SIZE[6], SIZE[7] = was, 6
IN_COMBAT = true
Click(Row("Bread", In("bags")))
check(not ns.Moving() and Said("Not in a fight"), "not in a fight")
IN_COMBAT = false
local uses = Count("Use")
Click(Row("Bread", In("bags")))
BankFrame:Hide()
BANK_IS_OPEN = false
Pump()
check(Count("Use") == uses and not ns.Moving(), "with the bank closed nothing is ever used")
BankFrame:Show()
BANK_IS_OPEN = true
-- JunkMate at work.
JunkMate_BankBusy = function() return true end
H.RefreshBank()
Click(Row("Bread", In("bags")))
Pump(5)
check(ns.Moving() and Count("Use") == uses, "it waits while JunkMate moves things")
JunkMate_BankBusy = function() return false end
Pump()
check(Total(BANK, 50) == 3, "then goes on")
Click(ByLabel("Clean up bank"))
check(Last("Sort")[2] == 0, "clean up is the game's own")

-- Deposit.
Reset()
C_QuestLog = { GetNumQuestLogEntries = function() return 1 end, GetInfo = function() return { questID = 1 } end,
    GetQuestObjectives = function() return { { type = "item", text = "0/5 Copper Ore", numRequired = 5 } } end }
H.ShowTab("deposit")
check(Said("Put 2 stacks in the bank") and Said("a quest asks for 5"), "materials go, what a quest wants stays")
local function QuestNeedOf(id)
    for _, item in ipairs(ns.BagItems()) do if item.id == id then return item.questNeed end end
end
check(QuestNeedOf(2770) and not QuestNeedOf(2589), "what a quest asks for is marked as a quest item, though the game calls it a material")
C_QuestLog.GetQuestObjectives = function() return { { type = "item", text = "5/5 Copper Ore (Complete)", numRequired = 5, finished = true } } end
check(QuestNeedOf(2770), "and still once the goal is done, until it's handed in")
C_QuestLog.GetQuestObjectives = function() return { { type = "item", text = "0/5 Copper Ore", numRequired = 5 } } end
JunkMate_KeepInBags = function(id) return id == 2589 end
H.RefreshDeposit()
check(Said("JunkMate: to mail or sell"), "and what JunkMate set aside")
JunkMate_KeepInBags = nil
-- Gear to disenchant, but not what your SecondOpinion plan wants worn.
ns.KindsOn().disenchant, box[0][7].quality = true, 2
check(#ns.DepositPlan("kinds") == 3, "a green sword goes with the gear to disenchant")
SecondOpinion_PlanMatch = function(link) return link:find("Sword", 1, true) and { "Meets your plan" } or nil end
H.RefreshDeposit()
check(#ns.DepositPlan("kinds") == 2 and Said("your plan wants it worn"), "unless your plan wants it worn")
SecondOpinion_PlanMatch = nil
ns.KindsOn().disenchant, box[0][7].quality = false, 1
H.RefreshDeposit()
local line = Row("Linen Cloth x7")
Click(line)
check(Said("Put 1 stack in the bank"), "a press leaves one out")
Click(Row("Linen Cloth x7"))
Click(ByLabel("Put 2 stacks"))
Pump()
check(Total(BANK, 2589) == 42 and Total(BAGS, 2770) == 5, "and the rest goes in")
check(Said("Put in the bank: 2 stacks."), "and it says so")
Put(0, 1, 2589, 3)
H.ShowTab("deposit")
Click(Row("What the bank already has"))
check(Said("Put 1 stack in the bank"), "what the bank already has some of")
AltGlanceDB.plan = { to = "Player-1-0001", items = { { name = "Bar", profession = "Mining", count = 4, reagents = { { id = 2770, n = 2 } } } } }
H.RefreshDeposit()
Click(Row("Your crafting plan"))
check(Said("Copper Ore x3"), "a crafting plan takes out just what is missing")
Click(ByLabel("Take out 1 stack"))
Pump()
check(Total(BAGS, 2770) == 8, "and no more")
AltGlanceDB.plan = nil

-- Tidy up.
local ran
local PLAN = { { item = { itemID = 2589, bag = 0, slot = 1, count = 3, facts = { name = "Linen Cloth" } }, group = "bank", title = "To the bank", move = "toBank", on = true, why = "Tailoring" } }
JunkMate_BankTidy = function() return { rows = PLAN, todo = { { "Sell 1 to a vendor", 1, 1, 1 } }, space = "Bank 5 / 30" } end
H.PlaceTabs()
JunkMate_RunBankTidy = function(rows, done) ran = { rows, done }; return true end
H.ShowTab("tidy")
check(H.Current() == "tidy" and Said("Tidy now: 1 move") and Said("Sell 1 to a vendor"), "JunkMate's plan and to-do list")
check(Words(ByLabel("Tidy up (1)")) ~= "", "the tab counts it")
Click(ByLabel("Tidy now"))
check(ran and ran[1] == PLAN, "JunkMate does it")
PLAN = {}
ran[2]("Tidy up: 1 to the bank.")
check(Said("Tidy up: 1 to the bank.") and Said("everything is where it should be"), "and says what it did")

-- Recipes (AuctionMate's reagents from the bank).
check(not ns.AuctionMate(), "no Recipes tab without AuctionMate")
local taken
local RECIPES = {
    { name = "Bolt of Linen Cloth", asked = true, enough = true, icon = "icon-linen", detail = "x",
      takes = { { id = 2589, name = "Linen Cloth", take = 2, bank = 9, icon = "icon-linen" } } },
    { name = "Roasted Boar Meat", asked = false, enough = false, detail = "y",
      takes = { { id = 769, name = "Chunk of Boar Meat", take = 1, bank = 1 } } },
}
AuctionMate_BankRecipes = function() return RECIPES end
AuctionMate_TakeBankRecipe = function(name) taken = name; return true end
AuctionMate_BankRecipesBusy = function() return taken ~= nil end
H.PlaceTabs()
H.ShowTab("recipes")
check(H.Current() == "recipes" and Row("Bolt of Linen Cloth") and Row("Roasted Boar Meat"), "AuctionMate's recipes are listed in the bank window")
check(Words(ByLabel("Recipes (2)")) ~= "", "the tab counts them")
check(Said("Linen Cloth x2") and Said("bank has 9") and Said("You asked for this"), "the first one is chosen, with what it takes")
Click(Row("Roasted Boar Meat"))
check(Said("Chunk of Boar Meat x1") and Said("Not enough in the bank for a whole craft"), "choosing another shows its own")
check(H.View("recipes").target() == ByLabel("Take for one craft"), "Y goes to the green button")
Click(ByLabel("Take for one craft"))
check(taken == "Roasted Boar Meat" and Said("Taking Roasted Boar Meat"), "the green button has AuctionMate take one craft's worth")
taken = nil
BagMate_RecipesDone("Took out of the bank: Chunk of Boar Meat x1.")
check(Said("Took out of the bank: Chunk of Boar Meat x1."), "and says what it took")
check(BagMate_ShowsRecipes() == true, "AuctionMate is told this window shows the recipes")

-- Bank slots.
H.ShowTab("slots")
check(Row("2.  Small Bag") and Row("3.  Empty") and Row("4.  Not bought") and Row("5.  Not bought"), "every slot and what is in it")
Click(Row("4.  Not bought"))
check(Said("Buy slot 4 for"), "what the next costs")
Click(Row("3.  Empty"))
Click(Row("Small Bag", function(item) return item.bagItem end))
check(box[-2][3] and box[-2][3].itemID == 70 and not cursor, "a bag goes in")
NOW = NOW + 2
H.View("slots").tick()
check(Said("Small Bag is in slot 3."), "and it says so")
Click(Row("2.  Small Bag"))
check(Said("Take this bag out"), "a bag can come out")

-- Your characters.
H.ShowTab("alts")
check(Row("Bank Wolf"), "your characters")
check(Row("Copper Ore", function(item) return item.count == 33 end), "and what they keep")
local find
for _, f in ipairs(Frames()) do if f.__scripts.OnTextChanged then find = f end end
find:SetText("linen")
find.__scripts.OnTextChanged(find)
check(Said("Bank Wolf, bags") and Said("You, bank"), "finding a thing on everyone")
check(H.Back() and BagMateHouse:IsShown(), "back clears the search first")

Fire("BAG_UPDATE_DELAYED")
RunAfters()
check(BagMateDB.chars["Player-1-0001"].bank.items[2589] == 42, "this character's bank is noted")
H.UseGame(true)
check(not BagMateHouse:IsShown(), "the game's window is one press away")
H.UseGame(false)
check(BagMateHouse:IsShown(), "and so is the way back")
-- The Options ticks switch windows now, with the bank open, as the slash
-- commands do.
do
    local optionRows = ns.OptionRows()
    optionRows[1].__scripts.OnClick(optionRows[1])
    check(not ns.db.enabled and not BagMateHouse:IsShown(), "unticking BagMate on in Options shows the game's window at once")
    optionRows[1].__scripts.OnClick(optionRows[1])
    check(ns.db.enabled and BagMateHouse:IsShown(), "and ticking it brings BagMate's back")
    optionRows[2].__scripts.OnClick(optionRows[2])
    check(ns.db.house == false and not BagMateHouse:IsShown(), "the own-window tick does the same")
    optionRows[2].__scripts.OnClick(optionRows[2])
    check(ns.db.house ~= false and BagMateHouse:IsShown(), "both ways")
end
-- The Size button's tooltip says what auto really is.
do
    local lines = {}
    local realTip = H.Tip
    H.Tip = function(_, fill) fill({ SetText = function() end, AddLine = function(_, text) lines[#lines + 1] = text end }) end
    H.sizeButton.__scripts.OnEnter(H.sizeButton)
    H.Tip = realTip
    check(lines[1] and lines[1]:find("Auto is medium with a controller", 1, true), "the Size tooltip says auto is medium with a controller: " .. tostring(lines[1]))
end
check(H.View("deposit").go and H.View("deposit").go.glyph and H.View("tidy").go.glyph, "the green buttons carry the controller's Y")
check(H.glyphFrom ~= nil, "and the Y is drawn one way or the other: " .. tostring(H.glyphFrom))
-- Y while the game's controller menus hold it: bound back to the green button.
do
    local bound = {}
    SetOverrideBindingClick = function(owner, _, key, name) bound[owner] = bound[owner] or {}; bound[owner][key] = name end
    ClearOverrideBindings = function(owner) bound[owner] = nil end
    GetBindingAction = function() return "CLICK SomeoneElse:LeftButton" end
    for _, f in ipairs(Frames()) do
        local s = f.__scripts
        if s.OnUpdate and s.OnEvent and s.OnHide and f ~= BagMateHouse then s.OnUpdate(f, 1) end
    end
    local y
    for _, keys in pairs(bound) do y = y or keys.PAD4 end
    check(y == "BagMateHouseGo", "when the game takes Y, it is bound back to the green button")
    check(rawget(BagMateHouse, "FocusGamepad") and rawget(BagMateHouse, "UnfocusGamepad") == nil, "and nothing of the game's own controller tables is touched")
    SetOverrideBindingClick, ClearOverrideBindings, GetBindingAction = nil, nil, nil
end
-- B after the mouse or keyboard: the game has let go, so B is borrowed.
do
    local bound = {}
    SetOverrideBindingClick = function(owner, _, key, name) bound[owner] = bound[owner] or {}; bound[owner][key] = name end
    ClearOverrideBindings = function(owner) bound[owner] = nil end
    local manager = { isUIFocused = true, FrameShown = function() return true end, FrameHidden = function() return true end }
    GamepadMode = { FrameControlsManager = manager }
    local function B()
        for _, keys in pairs(bound) do if keys.PAD2 then return keys.PAD2 end end
    end
    local function Tick()
        for _, f in ipairs(Frames()) do
            local s = f.__scripts
            if s.OnUpdate and s.OnEvent and s.OnHide and f ~= BagMateHouse then s.OnUpdate(f, 0.1) end
        end
    end
    Tick()
    check(B() == nil, "B is the game's while the controller is on the window")
    manager.isUIFocused = false
    Tick()
    check(B() == "BagMateHouseBack" and _G.BagMateHouseBack, "after the mouse or keyboard, B still closes the window")
    manager.isUIFocused = true
    Tick()
    check(B() == nil, "and B is handed back once the controller is on the window again")
    GamepadMode, SetOverrideBindingClick, ClearOverrideBindings = nil, nil, nil
end
Click(ByLabel("X"))
check(Last("Close"), "X leaves the bank")
Fire("BANKFRAME_CLOSED")
check(not BagMateHouse:IsShown(), "and the window goes")
check(BagMateDB.debugLog == nil, "no test notes are kept")
local noted = ns.ErrorText()
check(noted:find(": 0 errors", 1, true), "nothing went wrong on the way: " .. noted)

-- The controller record (PadWatch.lua): reads only, and calls it stuck only
-- when the game holds windows (or its pointer) with none on screen.
do
    check(ns.PadStuck({ frames = {}, open = 0 }) == false, "nothing held: not stuck")
    check(ns.PadStuck({ frames = { "GossipFrame" }, open = 1 }) == false, "a window open: not stuck")
    check(ns.PadStuck({ frames = { "GossipFrame (hidden)" }, open = 0 }) == true, "a window held but gone: stuck")
    check(ns.PadStuck({ frames = {}, open = 0, pointer = true }) == true, "the pointer up with nothing open: stuck")
    check(ns.PadStuck({ frames = {}, open = 0, sets = { "TalentMateFooter" } }) == true, "a window's button layer left with nothing open: stuck")
    check(ns.PadStuck({ frames = { "TalentMateHouse" }, open = 1, sets = { "TalentMateFooter" } }) == false, "a window's layer while it is open: not stuck")
    check(ns.PadStuck({ none = true, frames = {}, open = 0 }) == false, "no controller manager: never stuck")
    check(pcall(ns.PadNote, "test") , "a note is taken without the game's controller manager")
    GamepadMode = { FrameControlsManager = { shownFrames = {} } }
    SmartNavigation = { IsShown = function() return false end, GetAlpha = function() return 1 end }
    check(ns.PadState().pointer == false, "the pointer hidden but not faded: not up")
    SmartNavigation.IsShown = function() return true end
    check(ns.PadState().pointer == true, "the pointer shown and not faded: up")
    SmartNavigation.GetAlpha = function() return 0 end
    check(ns.PadState().pointer == false, "the pointer faded out: not up")
    SmartNavigation, GamepadMode = nil, nil
    local put = false
    GamepadMode = { FrameControlsManager = { shownFrames = {}, GetShownFrameCount = function() return 0 end, FrameHidden = function() end } }
    SmartNavigation = { IsShown = function() return true end, GetAlpha = function() return 1 end, HideCursor = function() put = true end }
    check(ns.PadStuck(ns.PadState()), "the pointer left up with nothing open: stuck")
    SmartNavigation, GamepadMode = nil, nil
    check(BagMateDB.padStuck == nil, "nothing recorded while nothing is stuck")

    -- The ring menu open holds its own layer: not stuck.
    GamepadMode = { FrameControlsManager = { shownFrames = {} } }
    GamepadRadial = { IsShown = function() return true end }
    local ringState = ns.PadState()
    ringState.sets = { "RadialBindings_67" }
    check(ns.PadStuck(ringState) == false, "the ring menu open: not stuck")
    GamepadRadial.IsShown = function() return false end
    ringState = ns.PadState()
    ringState.sets = { "RadialBindings_67" }
    check(ns.PadStuck(ringState) == true, "the ring's layer left with the ring gone: stuck")

    -- Who asked for a layer, from the game's call list.
    local stack = '[string "@Interface/AddOns/Blizzard_Gamepad/UI/Radials/GamepadRadial.lua"]:530: in function <x>\n'
        .. 'Interface\\AddOns\\TalentMate\\House.lua:917: in function <y>\n'
        .. '[string "@Interface/AddOns/Blizzard_Gamepad/UI/Radials/GamepadRadial.lua"]:530: again\n'
    local callers = ns.PadCallers(stack)
    check(callers[1] == "Blizzard_Gamepad/UI/Radials/GamepadRadial.lua:530", "the game's file and line: " .. tostring(callers[1]))
    check(callers[2] == "TalentMate/House.lua:917", "an addon's file and line: " .. tostring(callers[2]))
    check(#callers == 2, "each place once")
    check(ns.PadAddonCalled(callers) == true, "an addon on the list is flagged")
    check(ns.PadAddonCalled({ callers[1] }) == false, "the game alone is not")

    -- The layer hooks: the game's own calls still run, and are noted.
    local ran = 0
    GamepadSharedUtility = { InputBindingManager = {
        AddBindingSet = function() ran = ran + 1 end, RemoveSet = function() ran = ran + 1 end, ClearBindings = function() ran = ran + 1 end } }
    local shows = {}
    GamepadRadial = { IsShown = function() return false end, HookScript = function(_, script, fn) shows[script] = fn end }
    ns.PadHook()
    local manager = GamepadSharedUtility.InputBindingManager
    manager:AddBindingSet({ name = "RadialBindings_67" })
    manager:RemoveSet({ name = "RadialBindings_67" })
    manager:AddBindingSet({ name = "Core", treatBindsAsCore = true })
    manager:ClearBindings()
    check(ran == 4, "the game's own layer calls all ran")
    check(shows.OnShow and shows.OnHide, "the ring's opening and closing are watched")
    check(pcall(shows.OnShow) and pcall(shows.OnHide), "and noted without trouble")
    GamepadSharedUtility, GamepadRadial, GamepadMode = nil, nil, nil
end

-- Closed in a fight, the game still holds the window (it allows no changes to
-- the controller then): let go once the fight is over, and the game's yellow
-- pointer left up with nothing open is put away.
do
    local H = ns.H
    local window = H.Frame()
    if window then window:Hide() end
    local let, put = nil, false
    GamepadMode = { FrameControlsManager = { shownFrames = { window }, GetShownFrameCount = function() return 0 end,
        FrameHidden = function(_, f) let = f end } }
    SmartNavigation = { IsShown = function() return true end, GetAlpha = function() return 1 end, HideCursor = function() put = true end }
    Fire("PLAYER_REGEN_ENABLED")
    check(window == nil or let == window, "closed in a fight: the game is told once the fight is over")
    check(put, "the game's pointer left up with nothing open is put away")
    GamepadMode.FrameControlsManager.GetShownFrameCount = function() return 1 end
    put = false
    check(not H.PointerLeftOver() and not put, "while a game window is open the pointer is left alone")
    GamepadMode, SmartNavigation = nil, nil
end

-- 1.3.0: what the coloured borders mean.
do
    local H = ns.H
    local saved = C_Container
    C_Container = setmetatable({
        GetContainerItemQuestInfo = function(bag, slot) if slot == 1 then return { isQuestItem = true } end return {} end,
        GetContainerItemInfo = function(bag, slot) return { quality = slot == 3 and 0 or 1 } end,
    }, { __index = saved })
    JunkMate_TidyBorder = function(bag, slot)
        if slot == 2 then return "bank", 0.35, 0.9, 0.45, "Bank", "put it in the bank: your professions use it" end
    end
    local quest = H.BordersFor(0, 1)
    check(quest[1][1] == "quest" and quest[1][6] == "a quest item", "a quest item's border is named")
    local bank = H.BordersFor(0, 2)
    check(bank[#bank][1] == "bank" and bank[#bank].junkMate, "JunkMate's border is asked for and named")
    local function Slot(n) return { { bagID = 0, GetID = function() return n end } } end
    local text = H.BorderKeyText({ Slot(1), Slot(2), Slot(3) })
    check(text:find("Quest", 1, true) and text:find("Common", 1, true) and text:find("Junk", 1, true)
        and text:find("JunkMate:", 1, true) and text:find("Bank", 1, true) and not text:find("Epic", 1, true),
        "the key shows only the colors in the bags: " .. text)
    check(text:find("Quest", 1, true) < text:find("JunkMate:", 1, true), "the game's borders first, then JunkMate's")
    check(H.BorderKeyText({}) == "", "with nothing to say, no key")
    check(text:find("WHITE8X8:9:9:0:0:8:8:0:8:0:8:89:229:114|t Bank", 1, true), "an older JunkMate without pictures: a square of its color")
    local older = JunkMate_TidyBorder
    JunkMate_TidyBorder = function(bag, slot)
        local key, r, g, b, name, why = older(bag, slot)
        if key then return key, r, g, b, name, why, "Interface\\AddOns\\JunkMate\\art\\bank.tga" end
    end
    check(H.BorderKeyText({ Slot(2) }):find("|TInterface\\AddOns\\JunkMate\\art\\bank.tga:16:16|t Bank", 1, true), "JunkMate's picture is in the key")
    JunkMate_TidyBorder = older
    -- What JunkMate keeps: a padlock in the key and the bank window.
    check(not text:find("Kept", 1, true) and not H.Kept(2770), "no JunkMate that keeps things: no padlock")
    C_Container.GetContainerItemInfo = function(_, slot) return { quality = 1, itemID = slot } end
    JunkMate_IsKept = function(id) return id == 3 end
    text = H.BorderKeyText({ Slot(1), Slot(3) })
    check(text:find("JunkMate:|r   " .. H.PADLOCK .. " Kept", 1, true), "the key says what the padlock means: " .. text)
    check(text:find("Common\n|cff999999JunkMate:", 1, true), "JunkMate's part has a line of its own")
    check(not H.BorderKeyText({ Slot(1) }):find("Kept", 1, true), "only when your bags show one")
    JunkMate_IsKept = function() error("different") end
    check(not H.Kept(3), "JunkMate misbehaving is no trouble")
    JunkMate_IsKept = nil
    -- A name that wasn't loaded when the move began is looked up at the end.
    do
        local realFacts = ns.ItemFacts
        ns.ItemFacts = function() return "Medium Leather" end
        local done = { items = 20, done = 1, refused = 0, to = "bags", id = 2319, label = "" }
        check(ns.MovedText(done) == "Into your bags: Medium Leather x20.", "a name loaded late: " .. ns.MovedText(done))
        done.label = "item 2319"
        check(ns.MovedText(done) == "Into your bags: Medium Leather x20.", "also when only its number was known")
        ns.ItemFacts = function() return "something else" end
        done.label = "Light Leather"
        check(ns.MovedText(done) == "Into your bags: Light Leather x20.", "a name we had stays")
        ns.ItemFacts = realFacts
    end
    -- A green arrow on upgrades: SwiftQuest judges, JunkMate's option counts.
    check(not H.IsUpgrade("item:3"), "no SwiftQuest: no upgrades")
    SwiftQuest_IsUpgrade = function(link) return link == "item:3" end
    check(H.IsUpgrade("item:3") and not H.IsUpgrade("item:4") and not H.IsUpgrade(nil), "SwiftQuest says what's an upgrade")
    do
        local row = CreateFrame("Button"); row.icon = row:CreateTexture()
        H.MarkUpgrade(row, "item:4")
        check(not rawget(row, "upgrade"), "no arrow on other gear")
        H.MarkUpgrade(row, "item:3")
        check(rawget(row, "upgrade") and row.upgrade:IsShown(), "an arrow on a row's upgrade")
    end
    JunkMate_MarksUpgrades = function() return false end
    check(not H.IsUpgrade("item:3"), "JunkMate's marks turned off: none here either")
    JunkMate_MarksUpgrades = function() return true end
    local realInfo = C_Container.GetContainerItemInfo
    C_Container.GetContainerItemInfo = function(...)
        local info = realInfo(...)
        if type(info) == "table" then info = setmetatable({ hyperlink = "item:3" }, { __index = info }) end
        return info
    end
    local words = H.BorderKeyText({ Slot(1) })
    check(words:find(H.UPGRADE .. " Upgrade", 1, true), "the key says what the arrow means: " .. words)
    SwiftQuest_IsUpgrade = function() error("different") end
    check(not H.IsUpgrade("item:3") and not H.BorderKeyText({ Slot(1) }):find("Upgrade", 1, true), "SwiftQuest misbehaving is no trouble")
    C_Container.GetContainerItemInfo = realInfo
    SwiftQuest_IsUpgrade, JunkMate_MarksUpgrades = nil, nil
    C_Container, JunkMate_TidyBorder = saved, nil
end

-- 1.3.2: B closes the error-copy window (the shared ErrorLog.lua asks for
-- ns.CloseWithPadB, which BagMate didn't have).
do
    local bound = {}
    SetOverrideBindingClick = function(owner, _, key, name) bound[owner] = bound[owner] or {}; bound[owner][key] = name end
    ClearOverrideBindings = function(owner) bound[owner] = nil end
    local before = #ns.ErrorText()
    ns.ShowErrorCopy()
    local copy = BagMateErrorCopy
    copy.__scripts.OnShow(copy)
    check(bound[copy] and bound[copy].PAD2 == "BagMateErrorCopyPadClose" and _G.BagMateErrorCopyPadClose,
        "while the error-copy window is open, B is bound to closing it")
    _G.BagMateErrorCopyPadClose.__scripts.OnClick(_G.BagMateErrorCopyPadClose)
    copy.__scripts.OnHide(copy)
    check(not copy:IsShown() and bound[copy] == nil, "B closes it and is handed back")
    copy:Show(); copy.__scripts.OnShow(copy)
    Fire("PLAYER_REGEN_DISABLED")
    check(bound[copy] == nil, "a fight hands B back at once, with the window still open")
    Fire("PLAYER_REGEN_ENABLED")
    check(bound[copy] and bound[copy].PAD2 == "BagMateErrorCopyPadClose", "and borrows it again after the fight")
    copy:Hide(); copy.__scripts.OnHide(copy)
    check(#ns.ErrorText() == before, "and opening it noted no error")
    SetOverrideBindingClick, ClearOverrideBindings = nil, nil
end

-- 1.3.3: the slash help and replies say what off turns off and what window
-- switches.
do
    local function Last() return PRINTED[#PRINTED] or "" end
    local from = #PRINTED
    SlashCmdList.BAGMATE("help")
    local help = table.concat(PRINTED, "\n", from + 1, #PRINTED)
    check(help:find("/bagmate off - all of BagMate off", 1, true) and help:find("/bagmate on brings it back", 1, true),
        "the help says off is all of BagMate, and on brings it back")
    check(help:find("/bagmate window - only the bank window", 1, true), "and that window is only the bank window")
    local enabled, house = ns.db.enabled, ns.db.house
    SlashCmdList.BAGMATE("off")
    check(not ns.db.enabled and Last():find("all of BagMate is off", 1, true) and Last():find("banker's chat", 1, true),
        "/bagmate off says everything is off: " .. Last())
    SlashCmdList.BAGMATE("window")
    check(Last():find("BagMate is off, though: /bagmate on", 1, true), "window while off says BagMate is off: " .. Last())
    SlashCmdList.BAGMATE("on")
    check(ns.db.enabled and Last():find("Its bank window is off: /bagmate window turns it on", 1, true),
        "/bagmate on says the bank window is still off when it is: " .. Last())
    SlashCmdList.BAGMATE("window")
    check(ns.db.house ~= false and Last():find("BagMate's bank window opens at the bank", 1, true), "window switches it back: " .. Last())
    ns.db.enabled, ns.db.house = enabled, house
end

-- ns.Print takes anything (a number, nil), in the suite's chat colour.
do
    local ok = pcall(ns.Print, nil)
    check(ok and PRINTED[#PRINTED] == "|cffd9a066BagMate|r: nil", "ns.Print(nil) prints instead of erroring")
    ok = pcall(ns.Print, 5)
    check(ok and PRINTED[#PRINTED] == "|cffd9a066BagMate|r: 5", "ns.Print(5) prints the number")
end

-- Deleted characters: removed in another addon, or with Remove.
do
    local me = PLAYER_GUID
    local server = me:match("^Player%-(%d+)%-")
    local old, twin = "Player-" .. server .. "-0AAA", "Player-" .. server .. "-0BBB"
    local faction = ns.MyFaction()
    local function Listed(name) for _, e in ipairs(ns.Characters()) do if e.fullName == name then return e end end end
    ns.db.chars[old] = { fullName = "Gone Wolf", faction = faction, classFile = "WARRIOR", bank = { seen = 100, items = {} } }
    check(Listed("Gone Wolf"), "a character you have is listed")
    local savedForgotten = AltGlanceDB.forgotten
    AltGlanceDB.forgotten = { [old] = 200 }
    check(not Listed("Gone Wolf"), "removed in AltGlance: gone here too")
    ns.db.chars[old].seen = 300
    check(Listed("Gone Wolf"), "played again since: back")
    ns.db.chars[old].seen = nil
    AltGlanceDB.forgotten = savedForgotten
    JunkMateDB = { forgotten = { [old] = 200 } }
    check(not Listed("Gone Wolf"), "removed in JunkMate: gone here too")
    JunkMateDB = nil
    MailMateDB = { forgotten = { [old] = 200 } }
    check(not Listed("Gone Wolf"), "removed in MailMate: gone here too")
    MailMateDB, ns.db.chars[old] = nil, nil
end

-- Deleted characters go by themselves, with none of the other addons there:
-- the game's own names for the account.
do
    local savedChars, savedGlance, realTime = ns.db.chars, AltGlanceDB, GetTime
    local me = PLAYER_GUID
    local server = me:match("^Player%-(%d+)%-")
    local now, account, faction = 5000, {}, UnitFactionGroup("player")
    GetTime = function() return now end
    AltGlanceDB = nil
    local gone, kept = "Player-" .. server .. "-0EE1", "Player-" .. server .. "-0EE2"
    local function New(first) return { name = first, fullName = first .. " Wolf", faction = faction, server = server, professions = {}, profVersion = 2, seen = 100 } end
    ns.db.chars = { [me] = savedChars[me], [gone] = New("Gone") }
    local mine = "Mine Wolf"
    ns.db.chars[me] = ns.db.chars[me] or New("Mine")
    ns.db.chars[me].fullName = mine
    local function Has(key) for _, e in ipairs(ns.Characters()) do if e.key == key then return true end end return false end
    local function After(seconds) now = now + seconds; return ns.CheckAccount() end
    After(0); After(100)
    check(Has(gone), "alone: a client that can't say: nobody goes")
    Enum.AutoCompleteEntryFlag = { AccountCharacter = 128 }
    C_AutoComplete = { IsRecognizedName = function(name) return account[name] == true end, GetAutoCompleteResults = function() return {} end }
    After(0); After(100)
    check(Has(gone), "alone: the game knows nobody yet: nobody goes")
    -- One other character, and it was deleted: slower, but it goes.
    account["Gone Wolf"] = true
    After(0)
    account["Gone Wolf"] = nil
    After(1); After(61); After(61)
    check(Has(gone), "alone: your only other one isn't dropped on one day's word")
    ns.db.known[gone] = time() - 90000; After(1)
    check(After(61) == true and not Has(gone), "alone: the next day it is")
    account["Gone Wolf"] = true
    check(After(1) == true and Has(gone), "alone: known to the game again: back")
    -- More characters: two answers do.
    ns.db.chars[kept] = New("Kept")
    account = { ["Kept Wolf"] = true }
    After(0); After(6)
    check(not Has(gone) and Has(kept), "alone: a deleted one goes, the other stays")
    check(ns.db.accountCheck.known == 1 and ns.db.accountCheck.unknown == 1, "alone: what the game said is noted")
    After(61)
    check(ns.db.chars[gone] == nil and ns.db.chars[kept], "alone: and a minute later nothing is kept of them")
    -- Another realm or faction: the game's names don't reach there, so never judged.
    local far, foe = "Player-" .. (tonumber(server) + 1) .. "-0EE3", "Player-" .. server .. "-0EE4"
    ns.db.chars[far], ns.db.chars[foe] = New("Far"), New("Foe")
    ns.db.chars[far].server, ns.db.chars[foe].faction = tostring(tonumber(server) + 1), faction == "Horde" and "Alliance" or "Horde"
    After(1); After(100)
    check(not ns.db.absent[far] and not ns.db.absent[foe], "alone: other realms and factions are left alone")
    -- Nobody else at all.
    ns.db.chars = { [me] = ns.db.chars[me] }
    check(ns.CheckAccount() == false, "alone: one character only: nothing to do")
    C_AutoComplete, Enum.AutoCompleteEntryFlag, GetTime = nil, nil, realTime
    ns.db.chars, AltGlanceDB, ns.db.absent = savedChars, savedGlance, nil
end

-- Tips for a new player: one at a time, over the strip, each once.
do
    local hints, frame = ns.PadHints, H.Frame()
    local tips, kept, pad = frame.padTips, ns.db.firstTips, hints.PadUI
    check(type(kept) == "table" and kept.on == true, "tips: they start by themselves for someone new")
    local shown, realSize, height, tab = frame.IsVisible, frame.SetSize, nil, H.tab
    local current, bare = hints.Current, nil
    frame.IsVisible = function() return true end
    frame.SetSize = function(_, _, h) height = h end
    hints.PadUI = function() return false end
    ns.db.firstTips = { on = false, seen = {} }
    H.Layout(); bare = height
    check(not tips.band.__shown and H.stripHeight == 0, "tips: nobody who had the addon before sees one unasked")

    -- Every page has some, short enough, and what they point at is real.
    for _, key in ipairs({ "bank", "deposit", "tidy", "recipes", "slots", "alts" }) do
        local list = H.tipPages[key]
        check(type(list) == "table" and #list > 0 and #list <= 3, "tips: the " .. key .. " page has a few")
        local seen = {}
        for _, tip in ipairs(list or {}) do
            check(not seen[tip.id] and tip.id:find(key, 1, true) == 1, "tips: " .. tip.id .. " has a name of its own")
            seen[tip.id] = true
            check(#tip.text <= 130 and (not tip.text:find("{", 1, true) or tip.mouse or tip.padOnly) and not (tip.mouse or ""):find("{", 1, true),
                "tips: " .. tip.id .. " is short, and says it without a controller too")
            local ok, at = pcall(tip.at)
            check(ok and type(at) == "table" and at.SetPoint ~= nil, "tips: " .. tip.id .. " points at something")
            check(not tip.when or pcall(tip.when), "tips: " .. tip.id .. " can say if it's time")
        end
    end

    -- One at a time, on the page that is open.
    local page = "deposit"
    H.tab = page
    local list, whens = H.tipPages[page], {}
    for index, tip in ipairs(list) do whens[index] = tip.when; tip.when = nil end
    local count = 0
    for _, tip in ipairs(list) do if not tip.padOnly then count = count + 1 end end
    H.tipsButton.__scripts.OnClick(H.tipsButton)
    check(tips.now == list[1] and tips.band.__shown and height > bare, "tips: the Tips button brings the page's, and the window grows for it")
    check(tips.band.text.__text:find("Tip 1 of " .. count, 1, true) and not tips.band.text.__text:find("{", 1, true), "tips: it says which of how many")
    local steps = 0
    while tips.now and steps < 9 do
        local was = tips.now
        tips.band.got.__scripts.OnClick(tips.band.got)
        steps = steps + 1
        check(tips.now ~= was and ns.db.firstTips.seen[was.id], "tips: Got it, and it doesn't come back")
    end
    check(steps == count and not tips.band.__shown and not tips.mark.__shown and height == bare, "tips: after the last the window is as it was")

    -- With a controller X is Got it, unless the cursor is elsewhere.
    hints.PadUI = function() return true end
    hints.Current = function() return frame, true end
    ns.db.firstTips = { on = true, seen = {} }
    H.Layout()
    check(tips.now == list[1] and hints.DetailsWord(frame) == "Got it", "tips: with a controller X says Got it")
    hints.Details()
    check(ns.db.firstTips.seen[list[1].id] and tips.now ~= list[1], "tips: and X does it")
    ns.db.firstTips = { on = true, seen = {} }
    H.Layout()
    hints.Current = function() return UIParent, false end
    check(hints.DetailsWord(frame) ~= "Got it", "tips: X is left alone with the cursor in another window")
    hints.Current = function() return frame, true end
    -- Not in a fight.
    local fight = InCombatLockdown
    InCombatLockdown = function() return true end
    local was, before = tips.now, height
    ns.db.firstTips.seen[list[1].id] = true
    hints.TickTip(frame)
    check(tips.now == was and height == before and hints.DetailsWord(frame) ~= "Got it", "tips: nothing changes in a fight")
    InCombatLockdown = fight
    ns.db.firstTips.seen = {}
    H.Layout()
    -- The button again, with one up: no more of them.
    H.tipsButton.__scripts.OnClick(H.tipsButton)
    check(ns.db.firstTips.on == false and not tips.now and not tips.band.__shown, "tips: the button stops them")
    -- What it's about isn't on screen yet: it waits.
    ns.db.firstTips = { on = true, seen = {} }
    local ready = false
    list[1].when = function() return ready end
    H.Layout()
    check(not tips.now, "tips: one waits until what it's about is there")
    ready = true
    hints.TickTip(frame)
    check(tips.now == list[1], "tips: and then it comes")

    for index, tip in ipairs(list) do tip.when = whens[index] end
    ns.db.firstTips, tips.again = { on = false, seen = {} }, nil
    hints.PadUI, hints.Current, frame.IsVisible, frame.SetSize, H.tab = pad, current, shown, realSize, tab
    H.Layout()
end

-- The strip along the bottom of the real window: the controller in use and
-- no room beside it. The window grows, the pages keep their height.
do
    local hints, frame = ns.PadHints, H.Frame()
    local pad, realHeight, heights, bottoms = hints.PadUI, frame.SetSize, {}, {}
    local width, shown = UIParent.GetWidth, frame.IsVisible
    UIParent.GetWidth = function() return 1000 end
    hints.PadUI = function() return true end
    frame.IsVisible = function() return true end
    frame.GetRect = function() return 40, 0, 900, 600 end
    frame.SetSize = function(_, _, h) heights[#heights + 1] = h end
    H.Layout()
    check(#heights == 2 and heights[2] > heights[1] and H.stripHeight == heights[2] - heights[1], "strip: the window grows by just the strip")
    check(frame.padStrip.on and frame.padStrip.__shown, "strip: and it shows")
    local row = CreateFrame("Button", nil, frame)
    row.GetParent = function() return frame end
    row.IsVisible = function() return true end
    local owners, realOwner = 0, GameTooltip.SetOwner
    GameTooltip.SetOwner = function() owners = owners + 1 end
    H.Tip(row, function(tip) tip:SetText("Name"); tip:AddLine("What it does.") end)
    check(owners == 0 and (frame.padStrip.columns[1].__text or ""):find("What it does.", 1, true), "strip: a tooltip of this window is written there, not opened")
    hints.PadUI, heights = function() return false end, {}
    H.Layout()
    check(#heights == 1 and H.stripHeight == 0 and not frame.padStrip.__shown, "strip: without the controller the window is as it was")
    hints.PadUI, UIParent.GetWidth, frame.IsVisible, frame.SetSize, frame.GetRect, GameTooltip.SetOwner = pad, width, shown, realHeight, nil, realOwner
end

-- What is known of a character, for the strip and the tooltips.
do
    local savedGlance, savedChars, lines = AltGlanceDB, ns.db.chars, {}
    local tip = { SetText = function(_, t) lines = { t } end, AddLine = function(_, t) lines[#lines + 1] = t end }
    ns.db.chars = { k = { fullName = "Test Wolf", level = 9 } }
    AltGlanceDB = { chars = { k = { class = "Mage", classFile = "MAGE", level = 22, xp = 50, xpMax = 200, money = 12345, zone = "Stormwind City",
        seen = time() - 7200, bagFree = 8, bagTotal = 40, professions = { { name = "Tailoring", level = 122, max = 150 }, { name = "Fishing", level = 4 } } } } }
    ns.AboutCharacter(tip, "k", "Test Wolf")
    local all = table.concat(lines, "/")
    check(lines[1] == "Test Wolf" and all:find("Level 22 Mage, 25% of the way to 23", 1, true) and all:find("Last in Stormwind City, 2 h ago", 1, true)
        and all:find("Bags: 8 of 40 free", 1, true) and all:find("Tailoring 122 / 150", 1, true) and all:find("Fishing 4", 1, true) and all:find("Has ", 1, true),
        "about a character: level, gold, where, bags and professions")
    AltGlanceDB = nil
    ns.AboutCharacter(tip, "k", "Test Wolf")
    check(lines[2] == "Level 9" and lines[3]:find("AltGlance", 1, true), "about a character: without AltGlance, what is known, and where the rest comes from")
    AltGlanceDB, ns.db.chars = savedGlance, savedChars
end

-- What a controller can't do is said, with what to do instead.
do
    local was = ns.PadHints.PadUI
    local function Pad(on) ns.PadHints.PadUI = function() return on end end
    local function Banker()
        for _, row in ipairs(ns.OptionRows()) do
            row.Refresh()
            local text = row.label:GetText()
            if text:find("^Straight to the bank") then return text end
        end
    end
    Pad(true); check(Banker():find("untick to see it", 1, true), "controller: the banker's chat is an untick away, not Shift")
    Pad(false); check(Banker():find("hold Shift to see it", 1, true), "mouse: it's Shift")
    Pad(true); ns.ShowErrorCopy()
    local copy, focus = _G.BagMateErrorCopy, 0
    copy.box.SetFocus = function() focus = focus + 1 end
    ns.ShowErrorCopy()
    check(copy.how:GetText():find("takes a keyboard", 1, true) and copy.how:GetText():find("screenshot", 1, true) and focus == 0,
        "controller: the bug report page says copying takes a keyboard, and doesn't open one over itself")
    Pad(false); ns.ShowErrorCopy()
    check(copy.how:GetText():find("Press Ctrl+C", 1, true) and focus == 1, "mouse: the bug report page as before")
    copy:Hide()
    ns.PadHints.PadUI = was
end
