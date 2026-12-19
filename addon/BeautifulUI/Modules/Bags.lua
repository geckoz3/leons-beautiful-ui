-- Leon's Beautiful UI: bags (1.7). The game's bags as one bag in the Soft Slate look: the game's own combined bag
-- window (its "one bag" setting) on a card, every slot a slate square edged in its item's quality colour, grey junk
-- faded, a strip under it with your free slots and a Sort button, and the window at a spot of its own that moves in
-- move-frames mode. The bank gets the same card and its own Sort button.
-- The item buttons stay the game's (never copied), so using, moving and selling items work as before, and other
-- addons' marks on them stay (Leon's Academy's bag marks among them). Art is faded with NS.hideBit (prefix "bag:");
-- the game's windows get their card through the game windows code (NS.skins.dress), which works whether or not that
-- part is on.
local _, NS = ...
NS = NS or {}
local L = NS.L
local B = {on = false, slots = {}, how = false, combined = false}
NS.bags = B
B.SPOT = {360, 440}
B.COMBINED = "ContainerFrameCombinedBags"
B.NUM_BAGS = 4
local WHITE = "Interface\\Buttons\\WHITE8X8"

-- ---------------------------------------------------------------- one slot
-- a slate square behind the game's item button, edged in the item's quality colour (green and up)
function B.slot(btn)
  local s = B.slots[btn]
  if s then return s end
  local K = NS.kit
  s = {}
  local nt = btn.GetNormalTexture and btn:GetNormalTexture()
  if nt then NS.hideBit(nt, "bag:normal:" .. tostring(btn)) end
  s.bg = btn:CreateTexture(nil, "BACKGROUND", nil, -7)
  s.bg:SetPoint("TOPLEFT", -1, 1); s.bg:SetPoint("BOTTOMRIGHT", 1, -1)
  s.bg:SetColorTexture(K.C.card[1], K.C.card[2], K.C.card[3], 1)
  s.edge = btn:CreateTexture(nil, "BACKGROUND", nil, -8)
  s.edge:SetPoint("TOPLEFT", -2, 2); s.edge:SetPoint("BOTTOMRIGHT", 2, -2)
  s.edge:SetTexture(WHITE)
  s.edge:SetColorTexture(K.C.edge[1], K.C.edge[2], K.C.edge[3], 1)
  s.icon = rawget(btn, "icon") or rawget(btn, "Icon") or (btn.GetName and btn:GetName() and rawget(_G, btn:GetName() .. "IconTexture"))
  if s.icon and s.icon.SetTexCoord then s.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
  B.slots[btn] = s
  return s
end
-- what's in the slot: its quality (nil when empty or hidden)
function B.quality(btn)
  local bag = btn.GetBagID and btn:GetBagID() or (btn.GetParent and btn:GetParent() and btn:GetParent():GetID())
  local slot = btn.GetID and btn:GetID()
  if type(bag) ~= "number" or type(slot) ~= "number" then return nil end
  local get = NS.api("Container", "GetContainerItemInfo")
  local info = get and NS.V(get, bag, slot)
  if type(info) == "table" then return info.quality end
  return nil
end
function B.paint(btn)
  local s = B.slot(btn)
  local K = NS.kit
  local q = B.quality(btn)
  local r, g, b = K.C.edge[1], K.C.edge[2], K.C.edge[3]
  if NS.get("bags", "quality") and type(q) == "number" and q >= 2 then
    local c = rawget(_G, "ITEM_QUALITY_COLORS") and ITEM_QUALITY_COLORS[q]
    if c then r, g, b = c.r, c.g, c.b end
  end
  s.edge:SetColorTexture(r, g, b, 1)
  local junk = NS.get("bags", "junk") and q == 0
  if s.icon then
    if s.icon.SetDesaturated then s.icon:SetDesaturated(junk) end
    s.icon:SetAlpha(junk and 0.45 or 1)
  end
  s.junk = junk
end

-- ---------------------------------------------------------------- the game's bag windows and their buttons
-- the item buttons of one of the game's bag windows: the modern way (EnumerateValidItems), else by name
function B.buttons(f)
  local out = {}
  if f.EnumerateValidItems then
    local ok = pcall(function() for _, btn in f:EnumerateValidItems() do table.insert(out, btn) end end)
    if ok and #out > 0 then return out end
  end
  local name = f.GetName and f:GetName()
  if name then
    for i = 1, 40 do
      local btn = rawget(_G, name .. "Item" .. i)
      if not btn then break end
      table.insert(out, btn)
    end
  end
  return out
end
function B.windows()
  local out = {}
  local c = rawget(_G, B.COMBINED)
  if type(c) == "table" then table.insert(out, c) end
  for i = 1, 13 do
    local f = rawget(_G, "ContainerFrame" .. i)
    if type(f) == "table" then table.insert(out, f) end
  end
  return out
end
-- dress a bag window (once) and paint its slots (each time the game fills it)
function B.update(f)
  if not B.on then return end
  local name = f.GetName and f:GetName() or tostring(f)
  if NS.skins and NS.skins.dress then NS.skins.dress({key = "bags"}, name, f) end
  for _, btn in ipairs(B.buttons(f)) do B.paint(btn) end
  if f == rawget(_G, B.COMBINED) or f == rawget(_G, "ContainerFrame1") then B.footer(f) end
end
function B.updateAll() for _, f in ipairs(B.windows()) do if f.IsShown and f:IsShown() then B.update(f) end end end
-- how the game tells us a bag window was filled: a method of the window (modern) or the older global function
function B.hook()
  local hooked = false
  for _, f in ipairs(B.windows()) do
    if f.UpdateItems then hooksecurefunc(f, "UpdateItems", function(self) B.update(self) end); hooked = true end
    if f.HookScript then f:HookScript("OnShow", function(self) B.update(self) end) end
  end
  if rawget(_G, "ContainerFrame_Update") then hooksecurefunc("ContainerFrame_Update", function(self) B.update(self) end); hooked = true end
  B.how = hooked and (rawget(_G, "ContainerFrame_Update") and "ContainerFrame_Update" or "UpdateItems") or "on show only"
end

-- ---------------------------------------------------------------- the strip under the bags: free slots and Sort
function B.freeSlots()
  local free, total = 0, 0
  local nf = NS.api("Container", "GetContainerNumFreeSlots")
  local ns = NS.api("Container", "GetContainerNumSlots")
  for bag = 0, B.NUM_BAGS do
    local f = nf and NS.V(nf, bag)
    local t = ns and NS.V(ns, bag)
    if type(f) == "number" then free = free + f end
    if type(t) == "number" then total = total + t end
  end
  return free, total
end
-- a slim strip under the bag window: your free slots, and Sort
function B.footer(f)
  local K = NS.kit
  if not B.foot then
    local ft = CreateFrame("Frame", nil, UIParent)
    ft:SetHeight(26)
    K.dress(ft, K.C.card, 0.96, K.C.edge, 4)
    ft.free = NS.unitText(ft, 11)
    ft.free:SetPoint("LEFT", 8, 0)
    ft.sort = K.button(ft, L["Sort"], 56, 20)
    ft.sort:SetPoint("RIGHT", -3, 0)
    ft.sort.tip = L["Tidy your bags: the game sorts them by kind and quality."]
    ft.sort:SetScript("OnClick", function() B.sort() end)
    B.foot = ft
  end
  local ft = B.foot
  ft:SetParent(f)
  ft:ClearAllPoints()
  ft:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -3)
  ft:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -3)
  local free, total = B.freeSlots()
  ft.free:SetText(NS.get("bags", "free") and string.format(L["%d of %d free"], free, total) or "")
  ft:Show()
end
function B.sort()
  if NS.LK.inCombat() then NS.say(L["Bags can't be sorted in a fight."]); return end
  local s = NS.api("Container", "SortBags") or rawget(_G, "SortBags")
  if s then pcall(s) end
  B.sorted = (B.sorted or 0) + 1
end
function B.sortBank()
  if NS.LK.inCombat() then return end
  local s = NS.api("Container", "SortBankBags") or rawget(_G, "SortBankBags")
  if s then pcall(s) end
  B.bankSorted = (B.bankSorted or 0) + 1
end

-- ---------------------------------------------------------------- one bag, and where it sits
-- the game's own one-bag setting (its combined bag window); nil when this client hasn't got it
function B.cvar(v)
  local C = rawget(_G, "C_CVar")
  local get, set = C and C.GetCVar or rawget(_G, "GetCVar"), C and C.SetCVar or rawget(_G, "SetCVar")
  if not get or NS.V(get, "combinedBags") == nil then return nil end
  if v ~= nil and set then pcall(set, "combinedBags", v and "1" or "0") end
  return NS.V(get, "combinedBags") == "1"
end
-- the one-bag window at Beautiful UI's spot (moved in move-frames mode), after the game places its bag windows
function B.place()
  if not B.on or NS.get("bags", "place") ~= "spot" then return end
  local f = rawget(_G, B.COMBINED)
  if type(f) ~= "table" or not (f.IsShown and f:IsShown()) then return end
  f:ClearAllPoints()
  f:SetPoint("BOTTOMRIGHT", B.spot, "BOTTOMRIGHT", 0, 0)
  B.fit(f)
end
-- the spot takes the bag window's real size once it's been open, so its box in move-frames mode matches it
function B.fit(f)
  local w, h = f.GetWidth and f:GetWidth(), f.GetHeight and f:GetHeight()
  if type(w) == "number" and type(h) == "number" and w > 40 and h > 40 then B.spot:SetSize(w, h) end
end

-- ---------------------------------------------------------------- the bank
function B.bank()
  local f = rawget(_G, "BankFrame")
  if not (B.on and NS.get("bags", "bank") and type(f) == "table") then return end
  if NS.skins and NS.skins.dress then NS.skins.dress({key = "bank"}, "BankFrame", f) end
  for i = 1, 28 do
    local btn = rawget(_G, "BankFrameItem" .. i)
    if not btn then break end
    B.paint(btn)
  end
  if not B.bankSort then
    local K = NS.kit
    B.bankSort = K.button(f, L["Sort"], 56, 20)
    B.bankSort.tip = L["Tidy your bank: the game sorts it by kind and quality."]
    B.bankSort:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -3)
    B.bankSort:SetScript("OnClick", function() B.sortBank() end)
  end
  B.bankSort:Show()
  B.bankDone = true
end

NS.module("bags", {name = "Bags", order = 11, other = {"Bag", "Inventory"},
  enable = function()
    B.on = true
    if NS.get("bags", "oneBag") then B.combined = B.cvar(true) else B.combined = B.cvar(false) end
    B.spot = CreateFrame("Frame", "BeautifulUI_BagSpot", UIParent)
    B.spot:SetSize(B.SPOT[1], B.SPOT[2])
    NS.mover.add(B.spot, "bags", L["Bags"], "bags", {shown = function() return NS.get("bags", "place") == "spot" end})
    B.hook()
    if rawget(_G, "UpdateContainerFrameAnchors") then hooksecurefunc("UpdateContainerFrameAnchors", B.place) end
    local c = rawget(_G, B.COMBINED)
    if type(c) == "table" and c.HookScript then c:HookScript("OnShow", B.place) end
    NS.on("BAG_UPDATE_DELAYED", B.updateAll)
    NS.on("BANKFRAME_OPENED", B.bank)
    NS.on("PLAYERBANKSLOTS_CHANGED", B.bank)
    B.updateAll()
  end,
  disable = function() NS.showBits("bag:") end,
})
NS.on("BUI_SET", function(mod, key)
  if mod ~= "bags" or not B.on then return end
  if key == "oneBag" then B.combined = B.cvar(NS.get("bags", "oneBag")) end
  if key == "place" then if NS.mover and NS.mover.on then NS.mover.syncBoxes() end; B.place() end
  if key == "bank" and B.bankSort and not NS.get("bags", "bank") then B.bankSort:Hide() end
  B.updateAll()
end)
