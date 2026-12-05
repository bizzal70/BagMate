local _, ns = ...

-- A record for finding a rare fault: now and then, after talking to someone,
-- the controller stayed in pointer mode (no X prompt, the buttons did nothing
-- in the game) until the screen was tapped or the game reloaded. This keeps
-- the last things that happened (chats, the bank, BagMate's own steps) and,
-- if the controller looks stuck with nothing open, a snapshot of what the
-- game thinks is still open, in BagMateDB.padStuck. It only reads: nothing
-- of the game's is called or changed.

local H = ns.H
local TRAIL, KEEP = 30, 10
local trail = {}

local function Manager()
    return type(GamepadMode) == "table" and type(GamepadMode.FrameControlsManager) == "table" and GamepadMode.FrameControlsManager or nil
end

local function Name(frame)
    if type(frame) ~= "table" then return tostring(frame) end
    local ok, name = pcall(frame.GetName, frame)
    name = ok and name or "unnamed"
    local okShown, shown = pcall(frame.IsShown, frame)
    return name .. ((okShown and shown) and "" or " (hidden)")
end

-- What the game's controller manager holds right now.
function ns.PadState()
    local manager = Manager()
    local state = { frames = {}, open = 0 }
    if not manager then state.none = true; return state end
    state.focused = manager.isUIFocused and true or false
    if type(manager.shownFrames) == "table" then
        for _, frame in ipairs(manager.shownFrames) do
            state.frames[#state.frames + 1] = Name(frame)
            local ok, shown = pcall(frame.IsShown, frame)
            if ok and shown then state.open = state.open + 1 end
        end
    end
    if manager.focusedFrame then state.active = Name(manager.focusedFrame) end
    local nav = SmartNavigation
    if type(nav) == "table" and nav.IsCursorHidden then
        local ok, hidden = pcall(nav.IsCursorHidden, nav)
        if ok then state.pointer = not hidden end
    end
    return state
end

-- Stuck: the manager still holds frames (or keeps the UI focused, or shows
-- its pointer) while none of them is on screen.
function ns.PadStuck(state)
    if state.none or state.open > 0 then return false end
    return #state.frames > 0 or state.focused or state.pointer or false
end

function ns.PadNote(what)
    local state = ns.PadState()
    trail[#trail + 1] = ("%s %s: %d held, %d open%s%s"):format(date and date("%H:%M:%S") or "", what,
        #state.frames, state.open, state.focused and ", focused" or "", state.pointer and ", pointer" or "")
    while #trail > TRAIL do table.remove(trail, 1) end
end

local stuckSince, noted = nil, false
local function Check()
    if not (ns.db and H.PadUI and H.PadUI()) then return end
    if InCombatLockdown and InCombatLockdown() then return end
    local state = ns.PadState()
    if not ns.PadStuck(state) then stuckSince, noted = nil, false; return end
    local now = GetTime and GetTime() or 0
    stuckSince = stuckSince or now
    if noted or now - stuckSince < 2 then return end
    noted = true
    ns.db.padStuck = type(ns.db.padStuck) == "table" and ns.db.padStuck or {}
    local copy = {}
    for index, line in ipairs(trail) do copy[index] = line end
    table.insert(ns.db.padStuck, 1, {
        when = date and date("%Y-%m-%d %H:%M:%S") or "",
        held = state.frames, active = state.active, focused = state.focused, pointer = state.pointer,
        trail = copy,
    })
    while #ns.db.padStuck > KEEP do table.remove(ns.db.padStuck) end
    ns.Print("the controller looks stuck in pointer mode. Noted for a fix: tap the screen or type /reload to carry on.")
end

local EVENTS = {
    "GOSSIP_SHOW", "GOSSIP_CLOSED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "MERCHANT_SHOW", "MERCHANT_CLOSED",
    "MAIL_SHOW", "MAIL_CLOSED", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_FINISHED",
    "TRAINER_SHOW", "TRAINER_CLOSED", "LOOT_OPENED", "LOOT_CLOSED",
}
local watch = CreateFrame("Frame")
for _, event in ipairs(EVENTS) do pcall(watch.RegisterEvent, watch, event) end
watch:SetScript("OnEvent", function(_, event)
    if ns.db then pcall(ns.PadNote, event) end
end)
local since = 0
watch:SetScript("OnUpdate", function(_, elapsed)
    since = since + (elapsed or 0)
    if since < 1 then return end
    since = 0
    pcall(Check)
end)
