local _, ns = ...

-- The Recipes tab: AuctionMate's recipes whose reagents your bank can give,
-- in this window, where the controller reaches them. AuctionMate decides
-- and does the taking; this shows it: choose a recipe, then the green
-- button (Y) takes what one more craft needs.
-- Only there with an AuctionMate that can tell its list (AuctionMate_BankRecipes).

local H = ns.H
H.AddView("recipes", nil)
local view = H.View("recipes")

local list, detail, note, goButton
local recipes = {}
local chosen                  -- the chosen recipe's name

function ns.AuctionMate() return type(AuctionMate_BankRecipes) == "function" end

local function Load()
    local ok, got = pcall(AuctionMate_BankRecipes)
    recipes = ok and type(got) == "table" and got or {}
    return recipes
end

local function Busy()
    if type(AuctionMate_BankRecipesBusy) ~= "function" then return false end
    local ok, busy = pcall(AuctionMate_BankRecipesBusy)
    return ok and busy == true
end

-- How many there are, on the tab itself.
function H.CountRecipes()
    if not (ns.AuctionMate() and ns.bankOpen) then return end
    Load()
    H.TabLabel("recipes", #recipes > 0 and ("Recipes (%d)"):format(#recipes) or "Recipes")
end

local function Chosen()
    for _, r in ipairs(recipes) do if r.name == chosen then return r end end
end

local function ShowDetail()
    local r = Chosen()
    if not r then
        detail.title:SetText("")
        detail.text:SetText(#recipes > 0 and "Choose a recipe to see what it takes from your bank." or "")
        goButton:SetLabel("Take for one craft")
        goButton:Allow(false)
        return
    end
    detail.title:SetText(r.name)
    local lines = {}
    if r.asked then lines[#lines + 1] = "|cff50d050You asked for this at the crafting window.|r" end
    if #r.takes > 0 then
        lines[#lines + 1] = "Takes from your bank, for one more craft:"
        for _, step in ipairs(r.takes) do
            lines[#lines + 1] = ("%s%s x%d  |cffaaaaaa(bank has %d)|r"):format(step.icon and ("|T" .. step.icon .. ":18|t ") or "- ", step.name or "?", step.take or 0, step.bank or 0)
        end
        if not r.enough then lines[#lines + 1] = "|cffffb040Not enough in the bank for a whole craft.|r" end
    else
        lines[#lines + 1] = "Your bank has none of what's missing."
    end
    detail.text:SetText(table.concat(lines, "\n"))
    local busy = Busy()
    goButton:SetLabel(busy and "Taking..." or "Take for one craft")
    goButton:Allow(#r.takes > 0 and not busy and ns.bankOpen and true or false)
end

function H.RefreshRecipes()
    if not list then return end
    H.CountRecipes()
    if not Chosen() then chosen = recipes[1] and recipes[1].name or nil end
    local rows = {}
    for _, r in ipairs(recipes) do rows[#rows + 1] = { recipe = r, name = r.name } end
    list:SetItems(rows, "No recipes to get from your bank. Look at a recipe at your crafting window (AuctionMate notes it), and its reagents show here at the bank.", true)
    ShowDetail()
    note:SetText(#rows > 0 and "Choose a recipe, then Take for one craft." or "")
end

function H.PressRecipe()
    local r = Chosen()
    if not r then return end
    local ok, started, why = pcall(AuctionMate_TakeBankRecipe, r.name)
    if not (ok and started) then
        H.Say(type(why) == "string" and why or "AuctionMate couldn't start. Try again in a moment.", true)
        return
    end
    H.Say("Taking " .. r.name .. "'s reagents out of the bank...")
    goButton:SetLabel("Taking...")
    goButton:Allow(false)
end

-- AuctionMate says when it's done (or why it stopped).
function BagMate_RecipesDone(text)
    if type(text) == "string" and text ~= "" then H.Say(text) end
    if H.Current() == "recipes" then
        H.RefreshRecipes()
        H.PadRefresh(view.target())
    else
        H.CountRecipes()
    end
end

-- AuctionMate asks: does this bank window show the recipes (so its own
-- list beside the bank stays away)?
function BagMate_ShowsRecipes()
    return H.Wanted() and true or false
end

function view.build(_, parent)
    list = H.List(parent, {
        icon = true, noHead = true,
        columns = { { key = "state", width = 120 } },
        chosen = function(thing) return thing.recipe and thing.recipe.name == chosen end,
        fill = function(line, thing)
            local r = thing.recipe
            line.icon:SetTexture(r.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            line.name:SetText(r.name)
            line.name:SetTextColor(1, 1, 1)
            local state = r.asked and "asked for" or (#r.takes == 0 and "none in bank" or (r.enough and "ready" or "part"))
            line.state:SetText(state)
            if state == "ready" or state == "asked for" then line.state:SetTextColor(0.35, 0.9, 0.45)
            elseif state == "part" then line.state:SetTextColor(1, 0.7, 0.25)
            else line.state:SetTextColor(0.6, 0.6, 0.6) end
        end,
        click = function(thing)
            -- Pressed again: take it.
            if chosen == thing.recipe.name and goButton.allowed then H.PressRecipe(); return end
            chosen = thing.recipe.name
            list:Refresh()
            ShowDetail()
            H.PadRefresh()
        end,
    })
    detail = { frame = H.Panel(parent) }
    detail.title = H.Text(detail.frame, "GameFontNormalLarge")
    detail.title:SetPoint("TOPLEFT", 12, -12)
    detail.title:SetPoint("TOPRIGHT", -12, -12)
    detail.title:SetJustifyH("LEFT")
    detail.text = H.Text(detail.frame, "GameFontHighlight")
    detail.text:SetPoint("TOPLEFT", 12, -42)
    detail.text:SetPoint("BOTTOMRIGHT", -12, 12)
    detail.text:SetJustifyH("LEFT")
    detail.text:SetJustifyV("TOP")
    detail.text:SetWordWrap(true)
    if detail.text.SetSpacing then detail.text:SetSpacing(4) end
    note = H.Text(parent, "GameFontHighlightSmall")
    note:SetTextColor(0.7, 0.7, 0.7)
    goButton = H.Button(parent, "Take for one craft", 220, function() H.PressRecipe() end, "go")
    goButton.tall = true
    view.go = goButton
    H.PadGlyph(goButton)
    goButton:SetPoint("BOTTOMRIGHT", 0, 0)
    H.OnLayout(function(M)
        local width = 460
        local bottom = M.button + 18
        list.frame:ClearAllPoints()
        list.frame:SetPoint("TOPLEFT", 0, 0)
        list.frame:SetPoint("BOTTOMLEFT", 0, bottom)
        list.frame:SetWidth(width)
        detail.frame:ClearAllPoints()
        detail.frame:SetPoint("TOPLEFT", width + 8, 0)
        detail.frame:SetPoint("BOTTOMRIGHT", 0, bottom)
        note:ClearAllPoints()
        note:SetPoint("LEFT", parent, "BOTTOMLEFT", 6, (M.button + 10) / 2)
        note:SetPoint("RIGHT", goButton, "LEFT", -10, 0)
    end)
end

-- For a new player (PadHints.lua).
H.AddTips("recipes", {
    { id = "recipes-pick", text = "Recipes you looked at lately, with what your bank has for them. Choose one to see what it needs.", at = function() return list.frame end },
    { id = "recipes-go", text = "{Y} takes what one craft needs out of the bank.",
        mouse = "This takes what one craft needs out of the bank.", at = function() return goButton end },
})

function view.show() H.RefreshRecipes() end
function view.target()
    if goButton and goButton.allowed then return goButton end
    for _, row in ipairs(list and list.rows or {}) do if row.item and not row.item.head then return row end end
    return H.closeButton
end
local since = 0
function view.tick()
    -- While AuctionMate takes things out, the button says so; then lists again.
    since = since + 1
    if since < 10 then return end
    since = 0
    if goButton and not goButton.allowed and not Busy() and Chosen() then ShowDetail() end
end
