local _, ns = ...

-- A record for finding a rare fault: now and then, after talking to someone,
-- the controller stayed in pointer mode (no X prompt, the buttons did nothing
-- in the game) until the screen was tapped or the game reloaded. This keeps
-- the last things that happened (chats, the bank, BagMate's own steps) and,
-- if the controller looks stuck with nothing open, a snapshot of what the
-- game thinks is still open, in BagMateDB.padStuck.
--
-- What stuck means: the game's controller keeps a stack of button layers
-- (GamepadSharedUtility.InputBindingManager); a window's layer takes A, B and
-- the D-pad, and while any such layer is on the stack the X prompt is gone
-- (IsOnlyCoreBindingSetActive). A window the game still holds after it has
-- gone keeps its layer there. Such a window is let go with the game's own
-- FrameHidden, the call every window here already makes on closing.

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
    state.sets = {}
    local bindings = GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
    if type(bindings) == "table" and type(bindings.bindingSetStack) == "table" then
        for _, set in ipairs(bindings.bindingSetStack) do
            if type(set) == "table" and not set.treatBindsAsCore then state.sets[#state.sets + 1] = tostring(set.name) end
        end
    end
    local nav = SmartNavigation
    -- The pointer is up only when shown and not faded out (the game's own
    -- IsCursorHidden looks at the fade alone, and the pointer starts hidden
    -- but unfaded after a reload).
    if type(nav) == "table" and nav.IsShown and nav.GetAlpha then
        local okShown, shown = pcall(nav.IsShown, nav)
        local okAlpha, alpha = pcall(nav.GetAlpha, nav)
        state.pointer = okShown and okAlpha and shown and type(alpha) == "number" and alpha > 0.5 or false
    end
    return state
end

-- Stuck: none of the windows the game holds is on screen, yet it still
-- holds one, or a window's button layer, or shows its pointer.
function ns.PadStuck(state)
    if state.none or state.open > 0 then return false end
    return #state.frames > 0 or #(state.sets or {}) > 0 or state.pointer or false
end

-- Lets go of the windows the game holds that are no longer on screen.
local function Release()
    local manager = Manager()
    if not (manager and manager.FrameHidden and type(manager.shownFrames) == "table") then return 0 end
    local gone = {}
    for _, frame in ipairs(manager.shownFrames) do
        local ok, shown = pcall(frame.IsShown, frame)
        if ok and not shown then gone[#gone + 1] = frame end
    end
    for _, frame in ipairs(gone) do pcall(manager.FrameHidden, manager, frame) end
    -- The game's yellow pointer left up with no window of its own open: put
    -- away with the game's own HideCursor, which gives back the stick and D-pad.
    local nav = SmartNavigation
    local okCount, count = pcall(manager.GetShownFrameCount, manager)
    if okCount and count == 0 and type(nav) == "table" and nav.HideCursor and ns.PadState().pointer then
        pcall(nav.HideCursor, nav)
        return #gone + 1
    end
    return #gone
end

function ns.PadNote(what)
    local state = ns.PadState()
    trail[#trail + 1] = ("%s %s: %d held, %d open, layers %s%s%s"):format(date and date("%H:%M:%S") or "", what,
        #state.frames, state.open, table.concat(state.sets or {}, "+"), state.focused and ", focused" or "", state.pointer and ", pointer" or "")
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
        held = state.frames, layers = state.sets, active = state.active, focused = state.focused, pointer = state.pointer,
        trail = copy,
    })
    while #ns.db.padStuck > KEEP do table.remove(ns.db.padStuck) end
    local released = Release()
    ns.db.padStuck[1].released = released
    local after = ns.PadState()
    ns.db.padStuck[1].fixed = not ns.PadStuck(after)
    if ns.db.padStuck[1].fixed then
        ns.Print("the controller was stuck after a window closed. Freed it; noted for a fix.")
    else
        ns.Print("the controller looks stuck (" .. table.concat(state.sets, ", ") .. "). Noted for a fix: tap the screen or type /reload to carry on.")
    end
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
