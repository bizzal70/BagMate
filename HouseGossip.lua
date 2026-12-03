local _, ns = ...

-- The banker's chat ("I would like to check my deposit box"): never seen when
-- the bank is all the banker offers. The game's chat window is hidden before
-- it is drawn and its one choice is made. With a quest or another choice, or
-- with Shift held, the chat shows as usual.

local H = ns.H
local TINY = 0.001
local BANK_ICON = 132050    -- the game's banker chat icon
local WAIT = 2              -- how long the bank may take before the chat is shown after all
local hidden, savedScale, visit = false, nil, 0

local function IsBankOption(option)
    if type(option) ~= "table" then return false end
    if ns.Usable(option.icon) and option.icon == BANK_ICON then return true end
    local text = ns.Usable(option.name) and type(option.name) == "string" and option.name:lower() or ""
    return text:find("deposit box", 1, true) ~= nil or text:find("check my bank", 1, true) ~= nil
end

local function Count(fn)
    local ok, list = pcall(fn)
    return ok and type(list) == "table" and #list or 0
end

-- The banker's one choice, or nil when there is more to the chat.
local function Choice()
    local gossip = C_GossipInfo
    if not (gossip and gossip.GetOptions and gossip.SelectOption) then return nil end
    local ok, options = pcall(gossip.GetOptions)
    if not ok or type(options) ~= "table" or #options ~= 1 or not IsBankOption(options[1]) then return nil end
    if Count(gossip.GetAvailableQuests) > 0 or Count(gossip.GetActiveQuests) > 0 then return nil end
    return options[1].gossipOptionID and options[1] or nil
end

local function PadManager()
    return H.PadUI() and type(GamepadMode) == "table" and not (InCombatLockdown and InCombatLockdown()) and GamepadMode.FrameControlsManager or nil
end

local function Restore()
    if not hidden then return end
    hidden = false
    GossipFrame:SetScale(savedScale or 1)
    GossipFrame:SetAlpha(1)
end

local function Hide()
    if hidden then return end
    hidden = true
    savedScale = GossipFrame:GetScale()
    GossipFrame:SetScale(TINY)
    GossipFrame:SetAlpha(0)
    -- The controller's pointer would show beside the hidden chat.
    local manager = PadManager()
    if manager and manager.FrameHidden then pcall(manager.FrameHidden, manager, GossipFrame) end
end

function H.BankerChat()
    Restore()
    if not (H.Wanted() and ns.db.skipBanker ~= false) or (IsShiftKeyDown and IsShiftKeyDown()) then return end
    -- Not showing: the game made the choice itself.
    if not (GossipFrame and GossipFrame:IsShown()) then return end
    local option = Choice()
    if not option then return end
    visit = visit + 1
    local mine = visit
    Hide()
    -- JunkMate makes the choice too, where its own setting is on.
    local junk = type(JunkMateDB) == "table" and C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("JunkMate") and JunkMateDB.skipBanker ~= false
    if not junk then pcall(C_GossipInfo.SelectOption, option.gossipOptionID) end
    C_Timer.After(WAIT, function()
        if mine ~= visit or not hidden then return end
        local stuck = GossipFrame:IsShown() and not ns.bankOpen
        Restore()
        local manager = PadManager()
        if stuck and manager and manager.FrameShown then pcall(manager.FrameShown, manager, GossipFrame) end
    end)
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "GOSSIP_SHOW", "GOSSIP_CLOSED", "BANKFRAME_CLOSED" }) do pcall(events.RegisterEvent, events, event) end
events:SetScript("OnEvent", function(_, event)
    if not ns.db then return end
    if event == "GOSSIP_SHOW" then ns.Try("BankerChat", H.BankerChat); return end
    -- Put back as it was, only once it is gone from the screen.
    if not hidden then return end
    C_Timer.After(0, function()
        if hidden and not GossipFrame:IsShown() then Restore() end
    end)
end)
