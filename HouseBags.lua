local _, ns = ...

-- The bags: the game's own bag window (all bags in one), dressed to match and
-- with its slots grouped by kind. It stays the game's window and the game's
-- slots, so using, selling, splitting, dragging, other addons' marks and the
-- controller all work as ever, also in a fight. Nothing of it is hooked or
-- written to: pictures are made see-through, slots are moved.
--
-- The grouping is made as the bags open and kept while they are open: nothing
-- slides under the pointer as things are sold or used.

local H = ns.H
local STEP, SLOT = 42, 37            -- the game's own slot and spacing
local SIDE, TOP, HEADING = 8, 62, 17
local dress, title, free, heads, seeThrough = nil, nil, nil, {}, {}
local placed, placedItems, size = nil, nil, nil
local kept   -- the last grouping, to keep in a fight (see KeepBags)
local on = false

-- Gear that meets a gear goal of your SecondOpinion plan (0.10.0+): first,
-- so an upgrade you picked up is plain to see. SecondOpinion decides.
local function ForPlan(item)
    if type(SecondOpinion_PlanMatch) ~= "function" or type(item.link) ~= "string" then return false end
    local ok, lines = pcall(SecondOpinion_PlanMatch, item.link)
    return ok and type(lines) == "table" and #lines > 0
end

local GROUPS = {
    { "For your plan", ForPlan },
    { "Quest", function(item) return item.quest or item.questNeed end },
    { "Gear", function(item) return (item.classID == 2 or item.classID == 4) and (item.quality or 1) > 0 end },
    { "Consumables", function(item) return item.classID == 0 and not ns.KindOf(item) end },
    { "Materials", function(item) return ns.KindOf(item) ~= nil and ns.KindOf(item).key ~= "disenchant" and item.classID ~= 9 end },
    { "Recipes", function(item) return item.classID == 9 end },
    { "Bags", function(item) return item.classID == 1 or item.classID == 11 end },
    { "Ammo", function(item) return item.classID == 6 end },
    { "Junk", function(item) return item.quality == 0 end },
}
local OTHER, KEYS, FREE, WORN = #GROUPS + 1, #GROUPS + 2, #GROUPS + 3, #GROUPS + 4
local NAMES = { [OTHER] = "Other", [KEYS] = "Keys", [FREE] = "Free", [WORN] = "Your bags" }
for index, group in ipairs(GROUPS) do NAMES[index] = group[1] end

local function Game() return ContainerFrameCombinedBags end
function H.BagsOn() return ns.Active() and ns.db.bags ~= false and Game() ~= nil end

-- Where each group goes: side by side while there is room, in `columns`.
-- groups = { { name, n }, ... }; returns { { column, y } for each }, height.
function H.PackBags(groups, columns)
    local spots, y, column, bandRows = {}, 0, 0, 0
    for index, group in ipairs(groups) do
        local wide = math.max(2, math.min(group.n, columns))
        local rows = math.max(1, math.ceil(group.n / columns))
        if column > 0 and (rows > 1 or column + 1 + wide > columns) then
            y = y + HEADING + bandRows * STEP + 2
            column, bandRows = 0, 0
        end
        if column > 0 then column = column + 1 end
        spots[index] = { column = column, y = y, wide = wide }
        column, bandRows = column + wide, math.max(bandRows, rows)
        if rows > 1 then column = columns end
    end
    return spots, y + HEADING + bandRows * STEP
end

local function Key(button) return tostring(button.bagID) .. ":" .. tostring(button:GetID()) end

local function Hold(button)
    -- A slot the game left out (a folded-up bag) stays out.
    return button and button.GetNumPoints and button:GetNumPoints() > 0
end

local function Group(game)
    local known = {}
    for _, item in ipairs(ns.BagItems()) do known[item.bag .. ":" .. item.slot] = item end
    local groups, byID = {}, {}
    local function Add(id, button, item)
        local group = byID[id]
        if not group then group = { id = id, name = NAMES[id], buttons = {} }; byID[id] = group; groups[#groups + 1] = group end
        group.buttons[#group.buttons + 1] = { button = button, item = item, bag = button.bagID or 0, slot = button:GetID() or 0 }
    end
    for _, button in ipairs(game.Items) do
        if Hold(button) then
            local item = known[tostring(button.bagID) .. ":" .. tostring(button:GetID())]
            local id = OTHER
            if button.bagID == (KEYRING_CONTAINER or -2) then id = KEYS
            elseif not item then id = FREE
            else
                for index, group in ipairs(GROUPS) do if group[2](item) then id = index; break end end
            end
            Add(id, button, item)
        end
    end
    local bar = GamepadBagBar
    if type(bar) == "table" then
        for _, button in ipairs(type(bar.BagButtonArray) == "table" and bar.BagButtonArray or {}) do
            if button:IsVisible() and Hold(button) then Add(WORN, button) end
        end
    end
    table.sort(groups, function(a, b) return a.id < b.id end)
    for _, group in ipairs(groups) do
        table.sort(group.buttons, function(a, b)
            if a.item and b.item then
                if a.item.name ~= b.item.name then return a.item.name < b.item.name end
                if a.item.count ~= b.item.count then return a.item.count > b.item.count end
            end
            if a.bag ~= b.bag then return a.bag < b.bag end
            return a.slot < b.slot
        end)
        group.n = #group.buttons
    end
    return groups
end

-- Works out where everything goes (on opening).
local function Plan(game)
    local groups = Group(game)
    local room = math.max(600, tonumber((UIParent:GetHeight())) or 768) * 0.62
    local columns, spots, height = 10, nil, nil
    repeat
        spots, height = H.PackBags(groups, columns)
        columns = columns + 2
    until height <= room or columns > 18
    columns = columns - 2
    local bottom = 33
    local money = game.MoneyFrame
    local top, low = money and tonumber((money:GetTop())), tonumber((game:GetBottom()))
    if top and low and top - low > 10 and top - low < 120 then bottom = top - low + 6 end
    placed, placedItems = {}, game.Items
    size = { columns * STEP - (STEP - SLOT) + 2 * SIDE, TOP + height + bottom }
    for index, group in ipairs(groups) do
        local spot = spots[index]
        for number, entry in ipairs(group.buttons) do
            local column, row = (number - 1) % columns, math.floor((number - 1) / columns)
            placed[#placed + 1] = { entry.button, SIDE + (spot.column + column) * STEP, -(TOP + spot.y + HEADING + row * STEP) }
        end
        local head = heads[index] or H.Text(dress.over, "GameFontNormalSmall")
        heads[index] = head
        head:ClearAllPoints()
        head:SetPoint("TOPLEFT", SIDE + 1 + spot.column * STEP, -(TOP + spot.y + 3))
        head:SetWidth(spot.wide * STEP - 4)
        head:SetWordWrap(false)
        head:SetText(group.name)
        head:Show()
    end
    for index = #groups + 1, #heads do heads[index]:Hide() end
    local keys, count = {}, 0
    for _, spot in ipairs(placed) do keys[spot[1]] = Key(spot[1]) end
    for _, button in ipairs(game.Items) do if Hold(button) then count = count + 1 end end
    kept = { placed = placed, size = size, keys = keys, count = count }
end

-- Whether the game's slots are the same buttons for the same bag slots as
-- at the last grouping.
local function Same(game)
    if not kept then return false end
    local count = 0
    for _, button in ipairs(game.Items) do
        if Hold(button) then
            if kept.keys[button] ~= Key(button) then return false end
            count = count + 1
        end
    end
    return count == kept.count
end

-- The controller's D-pad: up, down, left and right go to the slot that is
-- there on screen (the game counts slots, which the grouping mixes up).
-- Worked out for every slot at once, so it holds in a fight too.
function H.PadBags(game)
    local Pad = H.Pad
    if not (Pad and placed and H.PadUI() and Pad.Allowed()) then return end
    local boxes = {}
    local function Add(frame)
        local box = type(frame) == "table" and frame.IsVisible and frame:IsVisible() and Pad.Box(frame)
        if box then boxes[#boxes + 1] = box end
    end
    for _, spot in ipairs(placed) do Add(spot[1]) end
    Add(game.PortraitButton)
    Add(BagItemSearchBox)
    Pad.Grid(boxes)
end

local function Unpad(game)
    local Pad = H.Pad
    if not (Pad and kept) then return end
    for button in pairs(kept.keys) do Pad.Clear(button) end
    if game then Pad.Clear(game.PortraitButton) end
    Pad.Clear(BagItemSearchBox)
end

local function Put(game)
    for _, spot in ipairs(placed) do
        spot[1]:ClearAllPoints()
        spot[1]:SetPoint("TOPLEFT", game, "TOPLEFT", spot[2], spot[3])
    end
    game:SetSize(size[1], size[2])
end

-- Whether the game has laid the slots out again since.
-- The first and last slots tell (nothing new made: this runs every frame).
local function Off(game, spot)
    if not spot then return false end
    local _, to, _, x, y = spot[1]:GetPoint(1)
    return to ~= game or math.abs((x or 0) - spot[2]) > 0.5 or math.abs((y or 0) - spot[3]) > 0.5
end
local function Moved(game)
    if Off(game, placed[1]) or Off(game, placed[#placed]) then return true end
    return math.abs((game:GetHeight() or 0) - size[2]) > 0.5 or math.abs((game:GetWidth() or 0) - size[1]) > 0.5
end

-- With the game's bank window open the game shrinks the bags to fit beside it;
-- hidden behind this one, there is nothing to fit beside.
local function FullSize(game)
    local house = H.Frame()
    local scale = game:GetScale()
    if not (house and house:IsShown()) or type(scale) ~= "number" or scale >= 0.99 then return end
    local point, to, on, x, y = game:GetPoint(1)
    if not point then return end
    game:SetScale(1)
    game:ClearAllPoints()
    game:SetPoint(point, to, on, (x or 0) * scale, (y or 0) * scale)
end

local function RefreshFree()
    if not title then return end
    local used, all = ns.Room("bags")
    title:SetText("Bags")
    free:SetText(("%d free"):format(all - used))
    if all - used <= 3 then free:SetTextColor(1, 0.45, 0.35) else free:SetTextColor(0.7, 0.7, 0.7) end
end

local function SeeThrough(yes)
    local game = Game()
    for _, piece in ipairs({ game.NineSlice or false, game.Bg or false, game.PortraitContainer or false, game.TitleContainer or false,
            game.CountContainer or false, game.TopTileStreaks or false, (game.MoneyFrame and game.MoneyFrame.Border) or false }) do
        if piece and piece.SetAlpha then piece:SetAlpha(yes and 0 or 1) end
    end
end

local function Create()
    local game = Game()
    dress = CreateFrame("Frame", "BagMateBags", game)
    dress:SetAllPoints()
    dress:SetFrameLevel(game:GetFrameLevel())
    ns.Fill(dress, 0.05, 0.045, 0.045, 0.96)
    ns.Outline(dress, 0.8)
    local band = dress:CreateTexture(nil, "BORDER")
    band:SetPoint("TOPLEFT", 1, -1)
    band:SetPoint("TOPRIGHT", -1, -1)
    band:SetHeight(30)
    band:SetColorTexture(0.12, 0.09, 0.06, 1)
    dress.over = CreateFrame("Frame", nil, dress)
    dress.over:SetAllPoints()
    local icon = dress.over:CreateTexture(nil, "ARTWORK")
    icon:SetSize(34, 34)
    icon:SetPoint("TOPLEFT", 10, -12)
    icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_08")
    title = H.Text(dress.over, "GameFontNormal")
    title:SetPoint("TOPLEFT", 54, -9)
    free = H.Text(dress.over, "GameFontHighlightSmall")
    free:SetPoint("LEFT", title, "RIGHT", 8, 0)
    -- Every frame, so the slots never show ungrouped; nothing new is made
    -- each time (a plain pcall, noted only if it fails).
    dress:SetScript("OnUpdate", function()
        local ok, problem = pcall(H.KeepBags)
        if not ok and ns.LogError then pcall(ns.LogError, "bags", problem, debugstack and debugstack(1) or "") end
    end)
    dress:SetScript("OnHide", function() placed, placedItems = nil, nil end)
end

-- Every frame the bags show: grouped before they are first drawn, and put
-- back when the game lays its slots out again.
function H.KeepBags()
    local game = Game()
    if not on or type(game.Items) ~= "table" or #game.Items == 0 then return end
    FullSize(game)
    if not placed or placedItems ~= game.Items then
        if InCombatLockdown and InCombatLockdown() and H.PadUI() and Same(game) then
            -- In a fight the D-pad's ways can't be worked out again: keep
            -- the last grouping they were worked out for. Regrouped next time.
            placed, placedItems, size = kept.placed, game.Items, kept.size
            RefreshFree()
            Put(game)
        else
            Plan(game)
            RefreshFree()
            Put(game)
            H.PadBags(game)
        end
    elseif Moved(game) then
        Put(game)
    end
end

-- On or off, as the setting says.
function H.ApplyBags()
    if not Game() then return end
    local want = H.BagsOn() and true or false
    if want == on then return end
    on = want
    if want and not dress then Create() end
    dress:SetShown(want)
    SeeThrough(want)
    if not want then
        Unpad(Game())
        placed, placedItems, kept = nil, nil, nil
        -- The game puts its own slots back the next time they open.
        if Game():IsShown() and CloseBackpack then pcall(CloseBackpack) end
    end
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "BAG_UPDATE_DELAYED" }) do pcall(events.RegisterEvent, events, event) end
events:SetScript("OnEvent", function(_, event)
    if not ns.db then return end
    if event == "PLAYER_LOGIN" then ns.Try("ApplyBags", H.ApplyBags)
    elseif on and Game():IsShown() then ns.Try("RefreshFree", RefreshFree) end
end)
