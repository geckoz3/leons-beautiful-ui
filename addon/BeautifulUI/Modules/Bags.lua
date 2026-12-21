-- Leon's Beautiful UI: bags (1.7, rebuilt in 1.12). Our own bag window in the Soft Slate look, in place of the
-- game's: items in sections (new items, gear, consumables, trade goods, quest items, junk, other; each folds) or one
-- big grid, item level on gear, an arrow on gear that beats what you wear, slots edged in their item's quality, and a
-- header with search, Sort, the view switch, your equipped bags, free slots, gold and the junk's worth (Sell junk at a
-- merchant). The bank opens in a window of the same kind. Every character's bags and bank are remembered, so any of
-- them can be looked at from any other, and item tooltips count what each character has.
-- The item buttons on your own bags are the game's own (made from its item button template, on a frame whose ID is
-- the bag, each button's ID its slot), so clicking, using, moving, selling and other addons' marks work as on the
-- game's bags (Leon's Academy's bag marks among them: the game's SetItemButtonDesaturated runs on every refresh).
-- Another character's items are pictures only (tooltip and chat link).
-- The game's bag windows and bank stay where they are, moved under a hidden frame (NS.hideGame): the game still opens
-- and closes them, and our windows follow. When this client can't make item buttons, the 1.7 way is kept: the game's
-- one-bag window restyled (B.mode = "restyle").
local _, NS = ...
NS = NS or {}
local L = NS.L
local B = {on = false, slots = {}, how = false, combined = false, mode = nil, btns = {}, holders = {}, win = {},
  eq = {}, counts = {}, known = nil, atBank = false, atMerchant = false}
NS.bags = B
B.SPOT = {360, 440}
B.COMBINED = "ContainerFrameCombinedBags"
B.NUM_BAGS = 4
B.SLOT, B.GAP, B.PAD, B.TOP, B.FOOT = 37, 4, 10, 98, 34
-- the sidebar: its width (with the gap to the slots) and one row's height
B.SIDE, B.ROW = 132, 22
-- the compact view: smaller slots, closer together, tighter sections, no sidebar (both windows)
B.SMALL_SLOT, B.SMALL_GAP, B.SMALL_TOP, B.SMALL_HEAD, B.SMALL_SEC = 26, 1, 60, 14, 0
-- resizing: how many slots across a window can be (the grip at its bottom right)
B.MIN_COLS, B.MAX_COLS = 6, 24
-- what each window shows from the sidebar this session: "all" or a section key
B.filter = {}
B.TEMPLATE = "ContainerFrameItemButtonTemplate"
B.BANK_TEMPLATE = "BankItemButtonGenericTemplate"
local WHITE = "Interface\\Buttons\\WHITE8X8"
B.SECTIONS = {{"new", "New items"}, {"gear", "Gear"}, {"consumable", "Consumables"}, {"trade", "Trade goods"},
  {"quest", "Quest items"}, {"junk", "Junk"}, {"other", "Other"}, {"key", "Keyring"}}
B.LABEL = {}
for _, s in ipairs(B.SECTIONS) do B.LABEL[s[1]] = s[2] end
-- where gear goes on you (inventory slot numbers), for the upgrade arrow
B.EQUIP = {INVTYPE_HEAD = {1}, INVTYPE_NECK = {2}, INVTYPE_SHOULDER = {3}, INVTYPE_CHEST = {5}, INVTYPE_ROBE = {5},
  INVTYPE_WAIST = {6}, INVTYPE_LEGS = {7}, INVTYPE_FEET = {8}, INVTYPE_WRIST = {9}, INVTYPE_HAND = {10},
  INVTYPE_FINGER = {11, 12}, INVTYPE_TRINKET = {13, 14}, INVTYPE_CLOAK = {15}, INVTYPE_WEAPON = {16},
  INVTYPE_2HWEAPON = {16}, INVTYPE_WEAPONMAINHAND = {16}, INVTYPE_WEAPONOFFHAND = {17}, INVTYPE_SHIELD = {17},
  INVTYPE_HOLDABLE = {17}, INVTYPE_RANGED = {18}, INVTYPE_RANGEDRIGHT = {18}, INVTYPE_THROWN = {18}, INVTYPE_RELIC = {18}}
-- the heaviest armour each class wears at 40 and up (1 cloth, 2 leather, 3 mail, 4 plate); mail and plate wearers
-- wear one kind lighter before 40
B.ARMOR = {WARRIOR = 4, PALADIN = 4, HUNTER = 3, SHAMAN = 3, ROGUE = 2, DRUID = 2, PRIEST = 1, MAGE = 1, WARLOCK = 1}
B.SHIELD = {WARRIOR = true, PALADIN = true, SHAMAN = true}

-- a call from a C_ table, else the old global of the same name
local function fn(sys, name) return NS.api(sys, name) or NS.LK.fn(name) end
B.fn = fn

-- ---------------------------------------------------------------- what's in a slot
function B.bagList()
  local n = tonumber(rawget(_G, "NUM_TOTAL_EQUIPPED_BAG_SLOTS")) or tonumber(rawget(_G, "NUM_BAG_SLOTS")) or B.NUM_BAGS
  local o = {}
  for b = 0, n do o[#o + 1] = b end
  return o
end
-- the reagent bag (bag 5 on Forever): it takes reagents only, so the free count keeps it apart, as the game's backpack
-- button does
function B.bagEnum()
  local E = rawget(_G, "Enum")
  local bi = type(E) == "table" and rawget(E, "BagIndex")
  return type(bi) == "table" and bi or nil
end
-- the keyring: its own bag id (Enum.BagIndex.Keyring, else the game's KEYRING_CONTAINER, else -2), shown in the bag
-- window as its own section; nil when this character has no keyring slots
function B.keyId()
  local bi = B.bagEnum()
  local k = bi and rawget(bi, "Keyring")
  if type(k) == "number" then return k end
  return tonumber(rawget(_G, "KEYRING_CONTAINER")) or -2
end
function B.keyring()
  local k = B.keyId()
  return B.numSlots(k) > 0 and k or nil
end
-- your bags and, after them, the keyring
function B.withKeys()
  local o = B.bagList()
  local k = B.keyring()
  if k then o[#o + 1] = k end
  return o
end
function B.reagentBag()
  local bi = B.bagEnum()
  local r = bi and rawget(bi, "ReagentBag")
  if type(r) == "number" then return r end
  local all, bags = tonumber(rawget(_G, "NUM_TOTAL_EQUIPPED_BAG_SLOTS")), tonumber(rawget(_G, "NUM_BAG_SLOTS"))
  if all and bags and all > bags then return bags + 1 end
  return nil
end
-- the bank and its bags: the bag ids that sit in the bank's own bag slots (asked of the game), else the game's list
-- of bank bags, else the old way (after your own bags); never the reagent bag
function B.bankList()
  local n = tonumber(rawget(_G, "NUM_BANKBAGSLOTS")) or 6
  local rb = B.reagentBag()
  local o = {-1}
  local toInv, slotOf = fn("Container", "ContainerIDToInventoryID"), rawget(_G, "BankButtonIDToInvSlotID")
  if toInv and slotOf then
    local want = {}
    for i = 1, n do
      local s = NS.V(slotOf, i, 1)
      if type(s) == "number" then want[s] = true end
    end
    if next(want) then
      for b = 1, 20 do
        local s = b ~= rb and b ~= B.keyId() and NS.V(toInv, b)
        if type(s) == "number" and want[s] then o[#o + 1] = b end
      end
      if #o > 1 then B.bankHow = "the bank's bag slots"; return o end
    end
  end
  local bi = B.bagEnum()
  if bi then
    for i = 1, n do
      local b = rawget(bi, "BankBag_" .. i)
      if type(b) == "number" and b ~= rb and b ~= B.keyId() then o[#o + 1] = b end
    end
    if #o > 1 then B.bankHow = "Enum.BagIndex"; return o end
  end
  local first = (tonumber(rawget(_G, "NUM_BAG_SLOTS")) or B.NUM_BAGS) + 1
  if first == rb then first = first + 1 end
  for b = first, first + n - 1 do o[#o + 1] = b end
  B.bankHow = "after your bags"
  return o
end
function B.numSlots(bag)
  local n = NS.V(fn("Container", "GetContainerNumSlots"), bag)
  return type(n) == "number" and n or 0
end
function B.itemID(link)
  if type(link) ~= "string" then return nil end
  return tonumber(link:match("item:(%d+)"))
end
-- name, kind, item level and price from an item link (or id); works for any character's items
function B.describe(it)
  local key = it.link or it.id
  if not it.id then it.id = B.itemID(it.link) end
  if key then
    local _, _, _, equipLoc, icon, classID, subID = NS.V(fn("Item", "GetItemInfoInstant"), key)
    it.equipLoc, it.class, it.sub = equipLoc, classID, subID
    it.icon = it.icon or icon
    local name, _, q, ilvl, minLvl, _, _, _, _, icon2, price = NS.V(fn("Item", "GetItemInfo"), key)
    it.name = name
    it.quality = it.quality or q
    it.minLevel = minLvl
    it.price = type(price) == "number" and price or 0
    it.icon = it.icon or icon2
    local dil = NS.V(fn("Item", "GetDetailedItemLevelInfo"), key)
    it.ilvl = type(dil) == "number" and dil or ilvl
    if it.class == nil and it.name then it.class = select(12, NS.V(fn("Item", "GetItemInfo"), key)) end
  end
  if not it.name and type(it.link) == "string" then it.name = it.link:match("%[(.-)%]") end
  it.name = it.name or ""
  return it
end
-- one slot of your own bags or bank, read live (nil when empty)
function B.read(bag, slot)
  local info = NS.V(fn("Container", "GetContainerItemInfo"), bag, slot)
  if type(info) ~= "table" then return nil end
  local it = {bag = bag, slot = slot, link = info.hyperlink, id = info.itemID, icon = info.iconFileID,
    count = info.stackCount or 1, quality = info.quality, locked = info.isLocked and true or false,
    noValue = info.hasNoValue and true or false}
  if not it.link and not it.id and not it.icon then return nil end
  B.describe(it)
  local qi = NS.V(fn("Container", "GetContainerItemQuestInfo"), bag, slot)
  it.quest = type(qi) == "table" and (qi.isQuestItem or qi.questID) and true or false
  -- starts a quest you haven't taken yet: the game's "!" mark
  it.starter = type(qi) == "table" and qi.questID and not qi.isActive and true or false
  it.new = B.isNew(bag, slot, it.link)
  return it
end
-- which section an item goes in
function B.kind(it)
  if it.keyring or it.class == 13 then return "key" end
  if it.new then return "new" end
  if it.quality == 0 and not it.quest then return "junk" end
  if it.quest or it.class == 12 then return "quest" end
  if (it.class == 2 or it.class == 4) and B.EQUIP[it.equipLoc or ""] then return "gear" end
  if it.class == 0 or it.class == 6 then return "consumable" end
  if it.class == 7 or it.class == 5 or it.class == 3 or it.class == 8 or it.class == 9 then return "trade" end
  return "other"
end
-- new since you last looked: the game's own new-item flags, else what wasn't in your bags when you last closed them
function B.isNew(bag, slot, link)
  local api = NS.api("NewItems", "IsNewItem")
  if api then return NS.V(api, bag, slot) and true or false end
  if not B.known or not link then return false end
  return not B.known[link]
end
function B.learn(clearGame)
  B.known = B.known or {}
  for _, bag in ipairs(B.bagList()) do
    for slot = 1, B.numSlots(bag) do
      local info = NS.V(fn("Container", "GetContainerItemInfo"), bag, slot)
      if type(info) == "table" and info.hyperlink then B.known[info.hyperlink] = true end
    end
  end
  local clear = clearGame and NS.api("NewItems", "ClearAll")
  if clear then pcall(clear) end
end

-- ---------------------------------------------------------------- upgrades
function B.equipped(slot)
  if B.eq[slot] ~= nil then return B.eq[slot] or nil end
  local link = NS.V(rawget(_G, "GetInventoryItemLink"), "player", slot)
  local v = 0
  if link then
    v = NS.V(fn("Item", "GetDetailedItemLevelInfo"), link)
    if type(v) ~= "number" then v = select(4, NS.V(fn("Item", "GetItemInfo"), link)) end
  end
  B.eq[slot] = type(v) == "number" and v or false
  return B.eq[slot] or nil
end
-- can this character wear it at all: armour kind, shields, weapons the game says you can't use, required level
function B.canWear(it)
  local _, cls = NS.V(UnitClass, "player")
  local lvl = NS.V(UnitLevel, "player") or 60
  if it.minLevel and type(it.minLevel) == "number" and lvl < it.minLevel then return false end
  if it.class == 4 then
    if it.equipLoc == "INVTYPE_SHIELD" and cls and not B.SHIELD[cls] then return false end
    if it.sub and it.sub >= 1 and it.sub <= 4 and it.equipLoc ~= "INVTYPE_CLOAK" then
      local best = B.ARMOR[cls or ""]
      if best then
        if lvl < 40 and best >= 3 then best = best - 1 end
        if it.sub ~= best then return false end
      end
    end
  end
  if it.class == 2 and it.id then
    local can = NS.api("PlayerInfo", "CanUseItem")
    if can and NS.V(can, it.id) == false then return false end
  end
  return true
end
function B.isUpgrade(it)
  local slots = B.EQUIP[it.equipLoc or ""]
  if not (slots and type(it.ilvl) == "number" and (it.class == 2 or it.class == 4)) then return false end
  if not B.canWear(it) then return false end
  local low
  for _, s in ipairs(slots) do
    local e = B.equipped(s)
    if e == nil then return false end
    if not low or e < low then low = e end
  end
  return low ~= nil and it.ilvl > low
end

-- ---------------------------------------------------------------- every character's bags, remembered
-- BeautifulUIDB.inv["Name - Realm"] = {name, realm, class, money, t, bags = {[bag] = {size, [slot] = {link, count}}},
-- bank = (the same), bankT}: for the whole account, beside the profiles
function B.inv()
  local d = NS.DB()
  if type(d.inv) ~= "table" then d.inv = {} end
  return d.inv
end
function B.me() return NS.charName() end
function B.store()
  local key = B.me()
  if not key then return nil end
  local inv = B.inv()
  local e = inv[key]
  if type(e) ~= "table" then e = {}; inv[key] = e end
  local _, cls = NS.V(UnitClass, "player")
  e.name = NS.V(UnitName, "player") or e.name
  e.realm = NS.V(GetRealmName) or e.realm
  e.class = cls or e.class
  return e, key
end
function B.snap(which)
  local e, key = B.store()
  if not e then return end
  local out = {}
  for _, bag in ipairs(which == "bank" and B.bankList() or B.withKeys()) do
    local n = B.numSlots(bag)
    local t = {size = n}
    for slot = 1, n do
      local info = NS.V(fn("Container", "GetContainerItemInfo"), bag, slot)
      if type(info) == "table" and info.hyperlink then t[slot] = {info.hyperlink, info.stackCount or 1} end
    end
    out[bag] = t
  end
  e[which] = out
  if which == "bank" then e.bankT = NS.now() end
  local m = NS.V(rawget(_G, "GetMoney"))
  if type(m) == "number" then e.money = m end
  e.t = NS.now()
  B.counts[key] = nil
end
-- how many of each item one character has: {[itemID] = {in bags, in the bank}}, kept until their bags change
function B.countsOf(key)
  local c = B.counts[key]
  if c then return c end
  c = {}
  local e = B.inv()[key]
  if type(e) == "table" then
    for i, which in ipairs({"bags", "bank"}) do
      for _, t in pairs(type(e[which]) == "table" and e[which] or {}) do
        if type(t) == "table" then
          for slot, v in pairs(t) do
            local id = type(slot) == "number" and type(v) == "table" and B.itemID(v[1])
            if id then
              c[id] = c[id] or {0, 0}
              c[id][i] = c[id][i] + (tonumber(v[2]) or 1)
            end
          end
        end
      end
    end
  end
  B.counts[key] = c
  return c
end
-- the characters for the window's menu: this one first, then the rest by name
function B.chars()
  local me = B.me()
  local out = {}
  for key, e in pairs(B.inv()) do
    if type(e) == "table" then
      local label = e.name or key
      if e.realm and e.realm ~= NS.V(GetRealmName) then label = key end
      table.insert(out, {key, label, key == me})
    end
  end
  table.sort(out, function(a, b) if a[3] ~= b[3] then return a[3] end return a[2] < b[2] end)
  if #out == 0 and me then out[1] = {me, NS.V(UnitName, "player") or me, true} end
  return out
end
function B.classColour(cls)
  local c = cls and rawget(_G, "RAID_CLASS_COLORS") and RAID_CLASS_COLORS[cls]
  if c then return c.r, c.g, c.b end
  return 1, 1, 1
end
function B.forget(key)
  if not key or key == B.me() then return end
  B.inv()[key] = nil
  B.counts[key] = nil
  for _, w in pairs(B.win) do if rawget(w, "char") == key then w.char = nil; if w:IsShown() then B.draw(w) end end end
end

-- ---------------------------------------------------------------- tooltips: what each character has
function B.tipLines(tt, id)
  if not (B.on and NS.get("bags", "counts") and type(id) == "number" and tt and tt.AddDoubleLine) then return 0 end
  local rows, total = {}, 0
  for _, ch in ipairs(B.chars()) do
    local c = B.countsOf(ch[1])[id]
    if c and c[1] + c[2] > 0 then
      table.insert(rows, {ch, c})
      total = total + c[1] + c[2]
    end
  end
  if #rows == 0 then return 0 end
  tt:AddLine(" ")
  for _, r in ipairs(rows) do
    local parts = {}
    if r[2][1] > 0 then table.insert(parts, string.format(L["bags %d"], r[2][1])) end
    if r[2][2] > 0 then table.insert(parts, string.format(L["bank %d"], r[2][2])) end
    local e = B.inv()[r[1][1]] or {}
    local cr, cg, cb = B.classColour(e.class)
    tt:AddDoubleLine(r[1][2], (r[2][1] + r[2][2]) .. " (" .. table.concat(parts, ", ") .. ")", cr, cg, cb, 1, 1, 1)
  end
  if #rows > 1 then tt:AddDoubleLine(L["Total"], tostring(total), 0.7, 0.7, 0.7, 1, 1, 1) end
  return #rows
end
-- ---------------------------------------------------------------- equipment sets (1.59.0)
-- the Equipment Manager's sets (C_EquipmentSet), each in its own colour: a strip along the bottom of every slot that
-- holds one of its pieces, and the set's name in the item's tooltip. Pieces are matched by item id, so two copies of
-- one ring both carry the mark. Colours go by the sets' order in the game and steer clear of the quest yellow.
B.SET_COLOURS = {{0.25, 0.72, 1}, {1, 0.42, 0.62}, {0.3, 0.9, 0.78}, {1, 0.52, 0.22}, {0.72, 0.56, 1},
  {0.62, 0.88, 0.28}, {1, 0.3, 0.3}, {0.92, 0.92, 0.92}}
B.SET_MAX = 3
B.setsOf = {}
B.setList = {}
function B.readSets()
  local of, list = {}, {}
  local E = rawget(_G, "C_EquipmentSet")
  local ids = E and E.GetEquipmentSetIDs and NS.V(E.GetEquipmentSetIDs)
  if type(ids) == "table" and E.GetEquipmentSetInfo and E.GetItemIDs then
    for i, sid in ipairs(ids) do
      local name = NS.V(E.GetEquipmentSetInfo, sid)
      if type(name) == "string" then
        local c = B.SET_COLOURS[(#list % #B.SET_COLOURS) + 1]
        local set = {name = name, id = sid, colour = c}
        table.insert(list, set)
        local items = NS.V(E.GetItemIDs, sid)
        if type(items) == "table" then
          local seen = {}
          for _, iid in pairs(items) do
            if type(iid) == "number" and iid > 1 and not seen[iid] then
              seen[iid] = true
              of[iid] = of[iid] or {}
              table.insert(of[iid], set)
            end
          end
        end
      end
    end
  end
  B.setsOf, B.setList = of, list
  return #list
end
function B.setsFor(it)
  if not (it and type(it.id) == "number") then return nil end
  return B.setsOf[it.id]
end
function B.setTip(tt, id)
  if not (B.on and NS.get("bags", "sets") and type(id) == "number" and tt and tt.AddLine) then return 0 end
  local sets = B.setsOf[id]
  if not sets then return 0 end
  local names = {}
  for _, set in ipairs(sets) do
    local c = set.colour
    table.insert(names, string.format("|cff%02x%02x%02x%s|r", c[1] * 255, c[2] * 255, c[3] * 255, set.name))
  end
  tt:AddLine(string.format(L["Equipment set: %s"], table.concat(names, ", ")), 0.7, 0.7, 0.7)
  return #sets
end
function B.onTip(tt, data)
  if B.inTip then return end
  local id = type(data) == "table" and data.id or nil
  if id ~= nil and NS.issecret(id) then return end
  if not id and tt and tt.GetItem then
    local ok, _, link = pcall(tt.GetItem, tt)
    if ok then id = B.itemID(link) end
  end
  B.inTip = true
  pcall(B.setTip, tt, id)
  pcall(B.tipLines, tt, id)
  B.inTip = false
end
function B.hookTips()
  local P = rawget(_G, "TooltipDataProcessor")
  local E = rawget(_G, "Enum") and Enum.TooltipDataType
  if P and P.AddTooltipPostCall and E and E.Item then
    P.AddTooltipPostCall(E.Item, function(tt, data) if tt == GameTooltip or tt == rawget(_G, "ItemRefTooltip") then B.onTip(tt, data) end end)
    B.tipHow = "data processor"
    return
  end
  for _, name in ipairs({"GameTooltip", "ItemRefTooltip"}) do
    local tt = rawget(_G, name)
    if type(tt) == "table" and tt.HookScript then pcall(tt.HookScript, tt, "OnTooltipSetItem", function(self) B.onTip(self) end) end
  end
  B.tipHow = "script hooks"
end

-- ---------------------------------------------------------------- the item buttons
-- a frame per bag, its ID the bag: the game's item buttons read their bag from it
function B.holder(bag, parent)
  local h = B.holders[bag]
  if not h then
    h = CreateFrame("Frame", nil, parent)
    h:SetID(bag)
    h:SetAllPoints(parent)
    h.bag = bag
    B.holders[bag] = h
  end
  return h
end
-- Keep the protected click independent of the movable bag window. Only plain
-- right clicks on carried consumables use it. The game handles other clicks.
function B.canUse(btn)
  local it = btn.item
  if not it or it.class ~= 0 or B.atMerchant or B.atBank or NS.LK.inCombat() then return false end
  if IsModifierKeyDown and IsModifierKeyDown() then return false end
  if CursorHasItem and CursorHasItem() or SpellIsTargeting and SpellIsTargeting() then return false end
  for _, key in ipairs({"MailFrame", "TradeFrame", "AuctionHouseFrame", "AuctionFrame", "GuildBankFrame", "SocketingFrame"}) do
    local f = rawget(_G, key)
    if f and f:IsShown() then return false end
  end
  return true
end

function B.useHover(btn)
  if B.noUseButton or not B.canUse(btn) then return end
  local x, y = btn:GetLeft(), btn:GetBottom()
  if not x or not y then return end
  local use = B.useButton
  if not use then
    use = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    use:Hide()
    if not use.SetPassThroughButtons or not use.SetMouseMotionEnabled then
      B.noUseButton = true
      return
    end
    use:SetFrameStrata("DIALOG")
    use:RegisterForClicks("RightButtonUp")
    use:SetAttribute("useOnKeyDown", false)
    use:SetAttribute("type2", "item")
    use:SetPassThroughButtons("LeftButton", "MiddleButton", "Button4", "Button5")
    use:SetMouseMotionEnabled(false)
    RegisterStateDriver(use, "visibility", "[combat] hide; null")
    use:SetScript("OnUpdate", function(self)
      if NS.LK.inCombat() then return end
      local owner = self.owner
      if not owner:IsVisible() or not owner:IsMouseOver() or not B.canUse(owner)
          or owner:GetLeft() ~= self.x or owner:GetBottom() ~= self.y then self:Hide() end
    end)
    B.useButton = use
  end
  use.owner, use.x, use.y = btn, x, y
  use:SetAttribute("item2", btn.buiBag .. " " .. btn.buiSlot)
  use:SetScale(btn:GetEffectiveScale() / UIParent:GetEffectiveScale())
  use:ClearAllPoints()
  use:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
  use:SetSize(btn:GetWidth(), btn:GetHeight())
  use:Show()
end

-- the game's own item button for one slot, made once (nil when this client can't make one)
function B.button(bag, slot, parent)
  B.btns[bag] = B.btns[bag] or {}
  local btn = B.btns[bag][slot]
  if btn then return btn end
  local h = B.holder(bag, parent)
  local name = "BeautifulUIBag" .. (bag < 0 and ("M" .. -bag) or tostring(bag)) .. "Slot" .. slot
  local tpls = bag == -1 and {B.BANK_TEMPLATE, B.TEMPLATE} or {B.TEMPLATE}
  for _, tpl in ipairs(tpls) do
    for _, kind in ipairs({"ItemButton", "Button"}) do
      if not btn then
        local ok, b = pcall(CreateFrame, kind, name, h, tpl)
        if ok and b then btn = b; B.made = B.made or {}; B.made[bag == -1 and "bank" or "bags"] = tpl end
      end
    end
  end
  if not btn then return nil end
  btn:SetID(slot)
  if btn.SetBagID then pcall(btn.SetBagID, btn, bag) end
  btn.buiBag, btn.buiSlot = bag, slot
  if bag >= 0 and bag <= 5 then
    btn:HookScript("OnEnter", B.useHover)
    local function leave(self)
      if B.useButton and B.useButton.owner == self and not NS.LK.inCombat() then B.useButton:Hide() end
    end
    btn:HookScript("OnLeave", leave)
    btn:HookScript("OnHide", leave)
  end
  B.decorate(btn, name)
  -- the bank's own slots: the game's bank tooltip, should this client's item button not know them
  if bag == -1 and btn.HookScript then
    btn:HookScript("OnEnter", function(self)
      if not (GameTooltip and GameTooltip.NumLines) or (NS.V(GameTooltip.NumLines, GameTooltip) or 0) > 0 then return end
      local inv = NS.V(rawget(_G, "BankButtonIDToInvSlotID"), self:GetID())
      if inv then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetInventoryItem("player", inv); GameTooltip:Show() end
    end)
  end
  B.btns[bag][slot] = btn
  return btn
end
-- a faint gold over new items (r, g, b, alpha)
B.GLOW = {1, 0.82, 0.35, 0.12}
-- quest items get a thicker yellow edge, like the game's quest border; quest starters also the game's "!"
B.QUEST = {1, 0.82, 0}
B.BANG = "Interface\\ContainerFrame\\UI-Icon-QuestBang"
function B.isQuest(it) return it ~= nil and (it.quest or it.class == 12) and true or false end
B.LOUD = {"NewItemTexture", "BattlepayItemTexture", "flash"}
B.LOUD_ANIMS = {"newitemglowAnim", "flashAnim"}
-- the game's glows on one of its item buttons: hidden now, and again whenever the game shows or plays them
function B.quiet(btn, name)
  local hook = rawget(_G, "hooksecurefunc")
  for _, k in ipairs(B.LOUD) do
    local t = rawget(btn, k) or (name and rawget(_G, name .. k))
    if type(t) == "table" and t.Hide then
      t:Hide()
      if t.SetAlpha then t:SetAlpha(0) end
      if hook and t.Show then pcall(hook, t, "Show", function(self) self:Hide() end) end
    end
  end
  for _, k in ipairs(B.LOUD_ANIMS) do
    local a = rawget(btn, k)
    if type(a) == "table" and a.Stop then
      a:Stop()
      if hook and a.Play then pcall(hook, a, "Play", function(self) self:Stop() end) end
    end
  end
end
-- our dress on any item button (the game's, or a picture of another character's item): a slate square edged in the
-- item's quality colour, item level, upgrade arrow; the game's own frame art faded
function B.decorate(btn, name)
  local K = NS.kit
  local d = {}
  btn.bui = d
  btn:SetSize(B.SLOT, B.SLOT)
  local nt = btn.GetNormalTexture and btn:GetNormalTexture()
  if nt and nt.SetAlpha then nt:SetAlpha(0) end
  local ib = rawget(btn, "IconBorder")
  if type(ib) == "table" and ib.SetAlpha then ib:SetAlpha(0) end
  -- the game's new-item and shop glows were far too bright over our slots: kept hidden, our faint gold one instead
  B.quiet(btn, name)
  d.edge = btn:CreateTexture(nil, "BACKGROUND", nil, -8)
  d.edge:SetPoint("TOPLEFT", -1, 1); d.edge:SetPoint("BOTTOMRIGHT", 1, -1)
  d.edge:SetTexture(WHITE)
  d.edge:SetColorTexture(K.C.edge[1], K.C.edge[2], K.C.edge[3], 1)
  d.bg = btn:CreateTexture(nil, "BACKGROUND", nil, -7)
  d.bg:SetAllPoints()
  d.bg:SetColorTexture(K.C.deep[1], K.C.deep[2], K.C.deep[3], 1)
  d.icon = rawget(btn, "icon") or rawget(btn, "Icon") or (name and rawget(_G, name .. "IconTexture"))
  if not d.icon then
    d.icon = btn:CreateTexture(nil, "ARTWORK")
    d.icon:SetAllPoints()
    d.own = true
  end
  if d.icon.SetTexCoord then d.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
  d.count = rawget(btn, "Count") or (name and rawget(_G, name .. "Count"))
  if not d.count then
    d.count = btn:CreateFontString(nil, "OVERLAY")
    d.count:SetFont(K.BOLD, 11, "OUTLINE")
    d.count:SetPoint("BOTTOMRIGHT", -2, 2)
    d.ownCount = true
  end
  d.cd = rawget(btn, "Cooldown") or (name and rawget(_G, name .. "Cooldown"))
  d.ilvl = btn:CreateFontString(nil, "OVERLAY")
  d.ilvl:SetFont(K.BOLD, 10, "OUTLINE")
  d.ilvl:SetPoint("TOPRIGHT", -2, -2)
  d.ilvl:SetJustifyH("RIGHT")
  d.glow = btn:CreateTexture(nil, "OVERLAY", nil, 1)
  d.glow:SetPoint("TOPLEFT", 1, -1); d.glow:SetPoint("BOTTOMRIGHT", -1, 1)
  d.glow:SetTexture(WHITE)
  d.glow:SetColorTexture(B.GLOW[1], B.GLOW[2], B.GLOW[3], B.GLOW[4])
  if d.glow.SetBlendMode then d.glow:SetBlendMode("ADD") end
  d.glow:Hide()
  d.bang = btn:CreateTexture(nil, "OVERLAY", nil, 5)
  d.bang:SetAllPoints()
  d.bang:SetTexture(B.BANG)
  d.bang:Hide()
  -- equipment set strips along the bottom, one part per set (above the icon, under the count)
  d.sets = {}
  for i = 1, B.SET_MAX do
    local t = btn:CreateTexture(nil, "ARTWORK", nil, 7)
    t:SetTexture(WHITE)
    t:SetHeight(3)
    t:Hide()
    d.sets[i] = t
  end
  d.up = btn:CreateTexture(nil, "OVERLAY", nil, 6)
  d.up:SetSize(14, 14)
  d.up:SetPoint("TOPLEFT", 1, -1)
  d.up:SetTexture("Interface\\Buttons\\Arrow-Up-Up")
  d.up:SetVertexColor(0.31, 0.88, 0.63, 1)
  d.up:Hide()
  return d
end
-- draw one item (it, or nil for an empty slot) on a button; live = one of your own slots
function B.fill(btn, it, live, w)
  local d = btn.bui
  local K = NS.kit
  btn.item = it
  d.icon:SetTexture(it and it.icon or nil)
  if d.own then d.icon:SetShown(it ~= nil) end
  local n = it and it.count or 0
  if live and rawget(_G, "SetItemButtonCount") and not d.ownCount then SetItemButtonCount(btn, n)
  else d.count:SetText(n > 1 and tostring(n) or ""); d.count:Show() end
  -- quality edge, then the new mark (the accent) in one big grid
  local r, g, b = K.C.edge[1], K.C.edge[2], K.C.edge[3]
  local q = it and it.quality
  if NS.get("bags", "quality") and type(q) == "number" and q >= 2 then
    local c = rawget(_G, "ITEM_QUALITY_COLORS") and ITEM_QUALITY_COLORS[q]
    if c then r, g, b = c.r, c.g, c.b end
  end
  local quest = B.isQuest(it)
  if quest then r, g, b = B.QUEST[1], B.QUEST[2], B.QUEST[3] end
  local o = quest and 2 or 1
  d.edge:ClearAllPoints()
  d.edge:SetPoint("TOPLEFT", -o, o); d.edge:SetPoint("BOTTOMRIGHT", o, -o)
  d.edge:SetColorTexture(r, g, b, 1)
  d.isQuest = quest
  if d.bang then d.bang:SetShown(it and it.starter and true or false) end
  if d.glow then d.glow:SetShown(it and it.new and true or false) end
  B.fillSets(btn, d, it, w)
  local junk = NS.get("bags", "junk") and q == 0 and it ~= nil
  local grey = (it and it.locked) or junk
  if live and rawget(_G, "SetItemButtonDesaturated") then SetItemButtonDesaturated(btn, grey and true or false)
  elseif d.icon.SetDesaturated then d.icon:SetDesaturated(grey and true or false) end
  d.icon:SetAlpha(junk and 0.5 or 1)
  d.junk = junk
  -- item level on gear
  local gear = it and B.EQUIP[it.equipLoc or ""] and (it.class == 2 or it.class == 4)
  if NS.get("bags", "ilvl") and gear and type(it.ilvl) == "number" and it.ilvl > 1 then
    d.ilvl:SetText(tostring(it.ilvl))
    local c = rawget(_G, "ITEM_QUALITY_COLORS") and type(q) == "number" and ITEM_QUALITY_COLORS[q]
    if c then d.ilvl:SetTextColor(c.r, c.g, c.b) else d.ilvl:SetTextColor(1, 1, 1) end
  else d.ilvl:SetText("") end
  -- the upgrade arrow: only for what this character could put on, and not where Leon's Academy has put its own mark
  local up = NS.get("bags", "upgrade") and it and (w == nil or w.mine) and B.isUpgrade(it) or false
  local mark = rawget(btn, "leonsMark")
  if up and type(mark) == "table" and mark.IsShown and mark:IsShown() then up = false end
  d.up:SetShown(up and true or false)
  d.isUp = up and true or false
  -- cooldowns on your own items
  if live and d.cd and rawget(_G, "CooldownFrame_Set") then
    local start, dur, en = NS.V(fn("Container", "GetContainerItemCooldown"), btn.buiBag, btn.buiSlot)
    if start then pcall(CooldownFrame_Set, d.cd, start, dur, en) end
  end
end
-- the equipment set strip: your own items only (the sets are this character's)
function B.fillSets(btn, d, it, w)
  if not d.sets then return end
  local sets = NS.get("bags", "sets") and (w == nil or w.mine) and B.setsFor(it) or nil
  local n = sets and math.min(#sets, B.SET_MAX) or 0
  local width = (btn:GetWidth() or B.SLOT) - 2
  for i, t in ipairs(d.sets) do
    if i <= n then
      local c = sets[i].colour
      t:ClearAllPoints()
      t:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 1 + (i - 1) * width / n, 1)
      t:SetWidth(width / n)
      t:SetColorTexture(c[1], c[2], c[3], 1)
      t:Show()
    else t:Hide() end
  end
  d.setCount = n
end
-- a picture of another character's item: hover for its tooltip, shift-click to link it
function B.picture(w, i)
  w.pics = w.pics or {}
  local b = w.pics[i]
  if b then return b end
  b = CreateFrame("Button", nil, w.content)
  B.decorate(b)
  b:SetScript("OnEnter", function(self)
    local it = rawget(self, "item")
    if not (it and it.link and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(it.link)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  b:SetScript("OnClick", function(self)
    local h = rawget(_G, "HandleModifiedItemClick")
    local it = rawget(self, "item")
    if it and it.link and h then pcall(h, it.link) end
  end)
  w.pics[i] = b
  return b
end

-- ---------------------------------------------------------------- what a window shows
-- live: your own bags (or the bank while you're at it); else what was remembered
function B.entries(w)
  local list = w.kind == "bank" and B.bankList() or B.withKeys()
  local kid = B.keyId()
  local out = {}
  if w.live then
    for _, bag in ipairs(list) do
      for slot = 1, B.numSlots(bag) do
        local it = B.read(bag, slot)
        if it and bag == kid then it.keyring = true end
        table.insert(out, {bag = bag, slot = slot, it = it})
      end
    end
    return out
  end
  if w.kind ~= "bank" and list[#list] ~= kid then list[#list + 1] = kid end
  local e = B.inv()[rawget(w, "char") or B.me() or ""]
  local data = type(e) == "table" and e[w.kind] or nil
  if type(data) ~= "table" then return out, true end
  for _, bag in ipairs(list) do
    local t = data[bag]
    if type(t) == "table" then
      for slot = 1, tonumber(t.size) or 0 do
        local v = t[slot]
        local it = type(v) == "table" and B.describe({link = v[1], count = tonumber(v[2]) or 1}) or nil
        if it and bag == kid then it.keyring = true end
        table.insert(out, {bag = bag, slot = slot, it = it})
      end
    end
  end
  return out
end
-- free and total slots, and apart from them the reagent bag's (free, total)
function B.freeSlots(list)
  local free, total, rf, rt = 0, 0, 0, 0
  local nf = fn("Container", "GetContainerNumFreeSlots")
  local rb = B.reagentBag()
  for _, bag in ipairs(list or B.bagList()) do
    local f = NS.V(nf, bag)
    f = type(f) == "number" and f or 0
    if bag == rb then rf, rt = rf + f, rt + B.numSlots(bag)
    else free, total = free + f, total + B.numSlots(bag) end
  end
  return free, total, rf, rt
end
function B.freeText(list)
  local free, total, rf, rt = B.freeSlots(list)
  if rt > 0 then return string.format(L["%d of %d free, reagents %d"], free, total, rf) end
  return string.format(L["%d of %d free"], free, total)
end
function B.junkValue()
  local v, n = 0, 0
  for _, bag in ipairs(B.bagList()) do
    for slot = 1, B.numSlots(bag) do
      local it = B.read(bag, slot)
      if it and it.quality == 0 and not it.noValue and (it.price or 0) > 0 then
        v = v + it.price * (it.count or 1)
        n = n + 1
      end
    end
  end
  return v, n
end
function B.matches(it, q)
  if q == "" then return true end
  if not it then return false end
  if (it.name or ""):lower():find(q, 1, true) then return true end
  local k = B.kind(it)
  if k:find(q, 1, true) or L[B.LABEL[k]]:lower():find(q, 1, true) then return true end
  local qd = type(it.quality) == "number" and rawget(_G, "ITEM_QUALITY" .. it.quality .. "_DESC")
  if type(qd) == "string" and qd:lower():find(q, 1, true) then return true end
  return false
end
function B.sorter(a, b)
  local x, y = a.it, b.it
  if (x.quality or 0) ~= (y.quality or 0) then return (x.quality or 0) > (y.quality or 0) end
  if (x.ilvl or 0) ~= (y.ilvl or 0) then return (x.ilvl or 0) > (y.ilvl or 0) end
  if x.name ~= y.name then return x.name < y.name end
  if a.bag ~= b.bag then return a.bag < b.bag end
  return a.slot < b.slot
end
-- folded sections, for the whole account
function B.folded()
  local d = NS.DB()
  if type(d.bagFold) ~= "table" then d.bagFold = {} end
  return d.bagFold
end

-- ---------------------------------------------------------------- drawing a window
function B.draw(w)
  local me = B.me()
  w.mine = (rawget(w, "char") == nil or rawget(w, "char") == me)
  w.live = w.mine and (w.kind == "bags" or B.atBank)
  local entries, none = B.entries(w)
  -- the sidebar's counts, then only the section it picked
  local counts = {all = 0}
  for _, e in ipairs(entries) do
    if e.it then local k = B.kind(e.it); counts[k] = (counts[k] or 0) + 1; counts.all = counts.all + 1 end
  end
  local small = B.small()
  if small then
    -- Both layouts use the same occupied slots. The hidden sidebar must not filter them.
    local occupied = {}
    for _, e in ipairs(entries) do
      if e.it and e.bag ~= B.keyId() and B.kind(e.it) ~= "key" then occupied[#occupied+1] = e end
    end
    entries = occupied
  end
  local pick = small and "all" or B.filter[w.kind] or "all"
  if pick ~= "all" and (counts[pick] or 0) == 0 then pick = "all"; B.filter[w.kind] = nil end
  if pick ~= "all" then
    local keep = {}
    for _, e in ipairs(entries) do if e.it and B.kind(e.it) == pick then table.insert(keep, e) end end
    entries = keep
  end
  w.counts, w.pick = counts, pick
  -- everything off first: the buttons and pictures this window showed last time
  for b in pairs(w.used or {}) do b:Hide() end
  w.used = {}
  for _, h in ipairs(w.heads or {}) do h:Hide() end
  local cols = B.cols(w)
  local S, G = small and B.SMALL_SLOT or B.SLOT, small and B.SMALL_GAP or B.GAP
  local side = small and 0 or B.SIDE
  local top = small and B.SMALL_TOP or B.TOP
  local headH, sec = small and B.SMALL_HEAD or 20, small and B.SMALL_SEC or 4
  if w.side then w.side:SetShown(not small); w.sideLine:SetShown(not small) end
  w.content:ClearAllPoints()
  local gridW = cols * (S + G) - G
  local inset = small and math.max(B.PAD, math.floor((B.minWidth(w, true) - gridW) / 2)) or B.PAD
  w.content:SetPoint("TOPLEFT", inset + side, -top)
  w.freeTile, w.reagTile = false, false
  w.search:SetShown(not small)
  if small then w.search.box:ClearFocus() end
  w.smallBtn:SetLabel(small and L["Full"] or L["Compact"])
  w.smallBtn.tip = small and L["Show search, the sidebar, empty slots and the keyring."] or L["Pack items closer and hide search, empty slots and the keyring."]
  NS.headerMark(w.smallBtn, small and "expand" or "compact")
  local y, pics, nh = 0, 0, 0
  local q = not small and (w.search:GetText() or ""):lower() or ""
  w.shown = {}
  local function put(e, col)
    local btn
    if w.live then btn = B.button(e.bag, e.slot, w.content)
    else pics = pics + 1; btn = B.picture(w, pics) end
    if not btn then return end
    B.fill(btn, e.it, w.live, w)
    btn:SetSize(S, S)
    btn:ClearAllPoints()
    btn:SetPoint("TOPLEFT", w.content, "TOPLEFT", col * (S + G), y)
    btn.buiMatch = B.matches(e.it, q)
    btn:Show()
    w.used[btn] = true
    table.insert(w.shown, {btn = btn, e = e})
  end
  local function head(key, label, n)
    nh = nh + 1
    local h = B.head(w, nh)
    h.key = key
    local folded = key and B.folded()[key]
    h.t:SetText((key and (folded and "+  " or "-  ") or "") .. string.upper(label) .. (n and ("  (" .. n .. ")") or ""))
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT", w.content, "TOPLEFT", 0, y)
    h:SetWidth(cols * (S + G) - G)
    h:SetHeight(headH - 2)
    h:Show()
    y = y - headH
    return folded
  end
  local function rows(list)
    for i, e in ipairs(list) do
      local col = (i - 1) % cols
      if col == 0 and i > 1 then y = y - (S + G) end
      put(e, col)
    end
    if #list > 0 then y = y - (S + G) end
  end
  if NS.get("bags", "view") == "grid" then
    -- one grid: each bag under its own title with how many slots it has used (all items only; a picked section is one grid)
    if small or pick ~= "all" then rows(entries)
    else
      local byBag, order = {}, {}
      for _, e in ipairs(entries) do
        if not byBag[e.bag] then byBag[e.bag] = {}; table.insert(order, e.bag) end
        table.insert(byBag[e.bag], e)
      end
      for _, bag in ipairs(order) do
        local list, used = byBag[bag], 0
        for _, e in ipairs(list) do if e.it then used = used + 1 end end
        head(nil, string.format(L["%s  %d/%d"], B.bagName(bag, w), used, #list), nil)
        rows(list)
        y = y - sec
      end
    end
  else
    local by, empty, reag = {}, {}, {}
    local rb = B.reagentBag()
    for _, e in ipairs(entries) do
      if e.it then
        local k = B.kind(e.it)
        by[k] = by[k] or {}
        table.insert(by[k], e)
      elseif e.bag == B.keyId() then -- an empty keyring slot: only keys go there
      elseif e.bag == rb then table.insert(reag, e)
      else table.insert(empty, e) end
    end
    local function section(s)
      local list = by[s[1]]
      if list and #list > 0 then
        local folded = head(s[1], L[s[2]], #list)
        if not folded then table.sort(list, B.sorter); rows(list) end
        y = y - sec
      end
    end
    -- every section but the keyring, then the free slots, then the keyring at the bottom
    for _, s in ipairs(B.SECTIONS) do if s[1] ~= "key" then section(s) end end
    -- free slots: one empty slot of the game's (drop an item on it to put it in your bags), with how many are free
    if #empty > 0 then
      head(nil, L["Free slots"], #empty)
      put(empty[1], 0)
      w.freeTile = w.shown[#w.shown].btn
      w.freeTile.bui.count:SetText(tostring(#empty))
      w.freeTile.bui.count:Show()
      y = y - (S + G)
    end
    -- the reagent bag's free slots, apart: only reagents go there
    if #reag > 0 then
      if #empty > 0 then y = y - sec end
      head(nil, L["Free in the reagent bag"], #reag)
      put(reag[1], 0)
      w.reagTile = w.shown[#w.shown].btn
      w.reagTile.bui.count:SetText(tostring(#reag))
      w.reagTile.bui.count:Show()
      y = y - (S + G)
    end
    if (by.key and #by.key > 0) and (#empty > 0 or #reag > 0) then y = y - sec end
    section({"key", "Keyring"})
  end
  w.none = none and true or false
  if w.emptyText then w.emptyText:SetShown(none and true or false) end
  local width = math.max(cols * (S + G) - G + 2 * B.PAD + side, B.minWidth(w, small) + side)
  local h = top + math.max(-y, none and 40 or S, small and 0 or (B.sideH or 0)) + (small and 4 or 8) + B.FOOT
  w.contentH = -y
  w:SetSize(width, h)
  w.content:SetSize(width - 2 * inset - side, math.max(1, -y))
  -- the spot takes the bag window's size, so its box in move-frames mode matches it
  if w.kind == "bags" and B.spot then B.fit(w) end
  B.header(w)
  B.dim(w)
end
-- a section's title: click to fold or open it
function B.head(w, i)
  w.heads = w.heads or {}
  local h = w.heads[i]
  if h then return h end
  local K = NS.kit
  h = CreateFrame("Button", nil, w.content)
  h:SetHeight(18)
  h.t = K.text(h, 10, K.C.mute, K.BOLD)
  h.t:SetPoint("LEFT", 2, 0)
  h.line = K.tex(h, "ARTWORK", K.C.edge)
  h.line:SetHeight(1)
  h.line:SetPoint("BOTTOMLEFT", 0, 1); h.line:SetPoint("BOTTOMRIGHT", 0, 1)
  h:SetScript("OnClick", function(self)
    if not rawget(self, "key") then return end
    local f = B.folded()
    local k = rawget(self, "key")
    f[k] = (not f[k]) or nil
    B.draw(w)
  end)
  w.heads[i] = h
  return h
end
-- search and the bag bar's highlight: what doesn't match fades
function B.dim(w)
  for _, s in ipairs(w.shown or {}) do
    local a = s.btn.buiMatch and 1 or 0.2
    if rawget(w, "hlBag") ~= nil and s.e.bag ~= rawget(w, "hlBag") then a = 0.2 end
    s.btn:SetAlpha(a)
  end
end

-- a bag's name for its title in one grid: the backpack, the bank, the reagent bag, else the bag's own name
function B.bagName(bag, w)
  if bag == 0 then return L["Backpack"] end
  if bag == -1 then return L["Bank"] end
  if bag == B.reagentBag() then return L["Reagent bag"] end
  if bag == B.keyId() then return L["Keyring"] end
  if w and w.live then
    local name = NS.V(fn("Container", "GetBagName"), bag)
    if type(name) == "string" and name ~= "" then return name end
  end
  return string.format(L["Bag %d"], bag)
end
-- the currencies you show on your backpack (the game's list), as text for the footer
function B.currencies()
  local get = NS.api("CurrencyInfo", "GetBackpackCurrencyInfo")
  if not get then return "" end
  local out = {}
  for i = 1, 3 do
    local c = NS.V(get, i)
    if type(c) ~= "table" or not c.quantity then break end
    table.insert(out, (c.iconFileID and ("|T" .. c.iconFileID .. ":12:12:0:0|t ") or "") .. tostring(c.quantity))
  end
  return table.concat(out, "   ")
end

-- ---------------------------------------------------------------- the header and footer
function B.bagIcon(bag)
  if bag == 0 then return "Interface\\Buttons\\Button-Backpack-Up", nil end
  local inv = NS.V(fn("Container", "ContainerIDToInventoryID"), bag)
  local tex = inv and NS.V(rawget(_G, "GetInventoryItemTexture"), "player", inv)
  return tex, inv
end
function B.bagBar(w)
  local K = NS.kit
  w.bagBtns = w.bagBtns or {}
  local list = w.kind == "bank" and B.bankList() or B.bagList()
  local x = 0
  for i, bag in ipairs(list) do
    local b = w.bagBtns[i]
    if not b then
      b = CreateFrame("Button", nil, w)
      b:SetSize(22, 22)
      K.dress(b, K.C.deep, 1, K.C.edge, 4)
      b.icon = b:CreateTexture(nil, "ARTWORK")
      b.icon:SetPoint("TOPLEFT", 2, -2); b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
      b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      b:SetScript("OnEnter", function(self)
        w.hlBag = self.bag; B.dim(w)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if rawget(self, "inv") and NS.V(rawget(_G, "GetInventoryItemLink"), "player", rawget(self, "inv")) then GameTooltip:SetInventoryItem("player", rawget(self, "inv"))
        else GameTooltip:AddLine(self.bag == 0 and L["Backpack"] or (self.bag == -1 and L["Bank"] or L["Empty bag slot"])) end
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() w.hlBag = nil; B.dim(w); if GameTooltip then GameTooltip:Hide() end end)
      b:SetScript("OnClick", function(self)
        local pick = rawget(_G, "PickupBagFromSlot")
        if rawget(self, "inv") and pick and w.live then pcall(pick, rawget(self, "inv")) end
      end)
      b:SetScript("OnReceiveDrag", function(self)
        local put = rawget(_G, "PutItemInBag")
        if rawget(self, "inv") and put and w.live then pcall(put, rawget(self, "inv")) end
      end)
      w.bagBtns[i] = b
    end
    b.bag = bag
    local tex, inv = B.bagIcon(bag)
    if bag == -1 then tex = "Interface\\Icons\\INV_Misc_Bag_10_Blue" end
    b.inv = inv
    b.icon:SetTexture(tex)
    b.icon:SetShown(tex ~= nil)
    b:ClearAllPoints()
    local size = B.small() and 16 or 22
    b:SetSize(size, size)
    b:SetPoint("TOPLEFT", w, "TOPLEFT", B.PAD + x, B.small() and -36 or -68)
    b:SetShown(w.live and true or false)
    x = x + size + 2 + (B.small() and 0 or 2)
  end
end
function B.header(w)
  local K = NS.kit
  local me = B.me()
  local e = B.inv()[rawget(w, "char") or me or ""] or {}
  w.title:SetText(w.kind == "bank" and L["Bank"] or L["Bags"])
  w.who.opts = {}
  for _, c in ipairs(B.chars()) do table.insert(w.who.opts, {c[1], c[2]}) end
  w.who:Sync()
  B.sideSync(w)
  local width = w:GetWidth() or 426
  local small = B.small()
  w.title:SetShown(width >= 370)
  w.who:SetWidth(math.min(160, width - (w.kind == "bags" and 148 or 96)))
  w.search:SetWidth(width - 2 * B.PAD)
  w.free:ClearAllPoints()
  w.free:SetPoint("TOPRIGHT", -B.PAD - 2, small and -38 or -73)
  w.junk:SetShown(width >= 414)
  w.cur:SetShown(width >= 292)
  B.bagBar(w)
  -- free slots (live), or when this was seen (another character, or your bank away from it)
  if w.live then
    local list = w.kind == "bank" and B.bankList() or B.bagList()
    if small then
      local free, total, rf, rt = B.freeSlots(list)
      local text = free .. "/" .. total
      if rt > 0 then text = text .. "  |cff93d9ff" .. rf .. "/" .. rt .. "|r" end
      w.free:SetText(text)
    else w.free:SetText(B.freeText(list)) end
  elseif w.none then w.free:SetText("")
  else
    local t = w.kind == "bank" and e.bankT or e.t
    w.free:SetText(string.format(L["Seen %s"], NS.ago(t)))
  end
  w.sort:SetUsable(w.live and true or false, L["Only your own bags, and the bank while you're at it, can be sorted."])
  -- footer: gold, and in your bags the junk's worth with Sell junk at a merchant
  local money = w.mine and NS.V(rawget(_G, "GetMoney")) or e.money
  w.gold:SetText(NS.money(type(money) == "number" and money or 0))
  if w.kind == "bags" and w.live then
    local v, n = B.junkValue()
    w.junk:SetText(n > 0 and string.format(L["Junk: %s"], NS.money(v)) or L["No junk"])
    w.sell:SetShown(B.atMerchant and n > 0)
    w.cur:SetText(w.sell:IsShown() and "" or B.currencies())
  else
    w.cur:SetText("")
    w.junk:SetText("")
    w.sell:Hide()
  end
  w.forget:SetShown(not w.mine)
  w.emptyText:SetText(w.kind == "bank" and L["Visit a banker once on this character and the bank shows here."] or L["Log in on this character once and its bags show here."])
end
-- the sidebar: how to view (sections or one grid), then all items or one section, each with its count
B.SIDE_ROWS = {{"head", "View"}, {"view", "sections", "Sections", "Your items in sections. Click a section's title to fold it."},
  {"view", "grid", "One grid", "Every slot in one big grid, in bag order."}, {"head", "Show"}, {"show", "all", "All items"}}
for _, sec in ipairs(B.SECTIONS) do table.insert(B.SIDE_ROWS, {"show", sec[1], sec[2]}) end
function B.side(w)
  local K = NS.kit
  local C = K.C
  local f = CreateFrame("Frame", nil, w)
  f:SetPoint("TOPLEFT", B.PAD, -B.TOP + 2)
  f:SetWidth(B.SIDE - 12)
  w.side, w.sideRows = f, {}
  local y = 0
  for _, d in ipairs(B.SIDE_ROWS) do
    if d[1] == "head" then
      if y < 0 then y = y - 8 end
      local t = K.text(f, 10, C.mute, K.BOLD)
      t:SetPoint("TOPLEFT", 6, y - 2)
      t:SetText(string.upper(L[d[2]]))
      y = y - 18
    else
      local r = CreateFrame("Button", nil, f)
      r:SetHeight(B.ROW)
      r:SetPoint("TOPLEFT", 0, y); r:SetPoint("TOPRIGHT", 0, y)
      K.dress(r, C.line, 0.18, C.line, 4)
      r.kind, r.key = d[1], d[2]
      r.t = K.text(r, 12, C.text)
      r.t:SetPoint("LEFT", 8, 0)
      r.t:SetText(L[d[3]])
      r.n = K.text(r, 11, C.mute)
      r.n:SetPoint("RIGHT", -6, 0)
      r.n:SetJustifyH("RIGHT")
      r.tip = d[4] and L[d[4]] or nil
      r:SetScript("OnEnter", function(self)
        self.hover = true; B.sideSync(w)
        if rawget(self, "tip") and GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(self.tip, 1, 1, 1, true); GameTooltip:Show() end
      end)
      r:SetScript("OnLeave", function(self) self.hover = false; B.sideSync(w); if GameTooltip then GameTooltip:Hide() end end)
      r:SetScript("OnClick", function(self)
        if self.kind == "view" then NS.set("bags", "view", self.key)
        else B.filter[w.kind] = (self.key ~= "all") and self.key or nil; B.draw(w) end
      end)
      table.insert(w.sideRows, r)
      y = y - B.ROW - 2
    end
  end
  B.sideH = -y
  f:SetHeight(-y)
  w.sideLine = K.tex(w, "ARTWORK", C.edge)
  w.sideLine:SetWidth(1)
  w.sideLine:SetPoint("TOPLEFT", f, "TOPRIGHT", 5, 0)
  w.sideLine:SetPoint("BOTTOMLEFT", w, "BOTTOMLEFT", B.PAD + B.SIDE - 7, B.FOOT + 6)
end
-- the sidebar's picks and counts
function B.sideSync(w)
  local C = NS.kit.C
  local view, pick, counts = NS.get("bags", "view"), rawget(w, "pick") or "all", rawget(w, "counts") or {}
  for _, r in ipairs(w.sideRows or {}) do
    local on = (r.kind == "view" and view == r.key) or (r.kind == "show" and pick == r.key)
    local n = r.kind == "show" and (counts[r.key] or 0) or nil
    r.n:SetText(n and tostring(n) or "")
    -- (1.36.1) the pick's fill is a faint wash of the theme's colour, set here every time (a theme refresh can paint it
    -- solid, which hid the text), and its words stay in the text colour so they read on any theme
    r.bg:SetShown(on or rawget(r, "hover") == true)
    r.bg:SetAlpha(1)
    r.bg:SetColorTexture(C.line[1], C.line[2], C.line[3], on and 0.2 or 0.1)
    r.edge:SetShown(on)
    local col = C.text
    r.t:SetTextColor(col[1], col[2], col[3], 1)
    r:SetAlpha((n == 0 and not on) and 0.45 or 1)
  end
end
-- the compact view, for both windows (account-wide, like folded sections)
function B.small() return NS.DB().bagSmall == true end
-- the narrowest a window can be, sidebar aside: room for its header
function B.minWidth(w, small) return w.kind == "bags" and (small and 242 or 426) or (small and 242 or 360) end
-- slots across: the Slots across setting in the full view; the compact view keeps its own (account-wide), from the grip
function B.cols(w)
  local c = B.small() and NS.DB().bagCompactCols or NS.get("bags", "columns")
  c = math.floor(tonumber(c) or 12)
  return math.max(B.MIN_COLS, math.min(B.MAX_COLS, c))
end
function B.setCols(c)
  c = math.max(B.MIN_COLS, math.min(B.MAX_COLS, math.floor(c)))
  if B.small() then NS.DB().bagCompactCols = c else NS.set("bags", "columns", c) end
  for _, w in pairs(B.win) do if w:IsShown() then B.draw(w) end end
end
-- the grip at a window's bottom right: drag it wider or narrower and the slots across follow (the height follows
-- what's in it); kept when you let go. Not in a fight (the slots are the game's item buttons).
function B.grip(w)
  local b = CreateFrame("Button", nil, w)
  b:SetSize(16, 16)
  b:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -2, 2)
  b:SetFrameLevel((w:GetFrameLevel() or 1) + 8)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints()
  b.icon:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  b:SetAlpha(0.35)
  b:SetScript("OnEnter", function(self)
    self:SetAlpha(1)
    if GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine(L["Drag to make the window wider or narrower"]); GameTooltip:Show() end
  end)
  b:SetScript("OnLeave", function(self) if not B.sizing then self:SetAlpha(0.35) end; if GameTooltip then GameTooltip:Hide() end end)
  b:SetScript("OnMouseDown", function(self) B.startSize(w, self) end)
  b:SetScript("OnMouseUp", function(self) B.stopSize(self) end)
  w.grip = b
end
function B.startSize(w, btn)
  if NS.V(InCombatLockdown) or not w.GetLeft then return end
  local l = w:GetLeft()
  if not l then return end
  local small = B.small()
  B.sizing = {w = w, l = l, s = (w.GetEffectiveScale and w:GetEffectiveScale()) or 1, cols = B.cols(w),
    step = (small and B.SMALL_SLOT or B.SLOT) + (small and B.SMALL_GAP or B.GAP), gap = small and B.SMALL_GAP or B.GAP, side = small and 0 or B.SIDE}
  btn:SetScript("OnUpdate", function() B.sizeTo() end)
end
-- x: the mouse in the window's own scale (nil: read it)
function B.sizeTo(x)
  local z = B.sizing
  if not z then return end
  if not x then
    local gx = GetCursorPosition()
    if not gx then return end
    x = gx / z.s
  end
  local c = math.floor((x - z.l - 2 * B.PAD - z.side + z.gap) / z.step + 0.5)
  c = math.max(B.MIN_COLS, math.min(B.MAX_COLS, c))
  if c ~= z.cols then z.cols = c; B.setCols(c) end
end
function B.stopSize(btn)
  if btn then btn:SetScript("OnUpdate", nil); btn:SetAlpha(0.35) end
  B.sizing = nil
end
function B.setSmall(on)
  NS.DB().bagSmall = on and true or nil
  for _, w in pairs(B.win) do if w:IsShown() then B.draw(w) end end
end
-- moving the bag window: by dragging it anywhere but its slots, out of a fight, while unlocked
-- Draw the toolbar in a 16-unit square centred on each button. The
-- rounded lock body and keyhole stay put when the shackle opens.
local body = {-4,1, 4,1, 5,0, 5,-5, 4,-6, -4,-6, -5,-5, -5,0, -4,1}
local keyhole = {0,-1.5, 0,-3.5}
local marks = {
  locked = {body, keyhole, {-3,1, -3,4, -2,5.5, 0,6, 2,5.5, 3,4, 3,1}},
  unlocked = {body, keyhole, {-3,1, -3,4, -4,5.5, -5.5,6, -7,5.5, -8,4, -8,2.5}},
  sort = {{-4,5, -4,-5}, {-7,-2, -4,-5, -1,-2}, {0,4, 7,4}, {0,0, 5,0}, {0,-4, 3,-4}},
  compact = {{-6,-6, -1,-1}, {-6,-1, -1,-1, -1,-6}, {6,6, 1,1}, {6,1, 1,1, 1,6}},
  expand = {{-1,-1, -6,-6}, {-6,-1, -6,-6, -1,-6}, {1,1, 6,6}, {6,1, 6,6, 1,6}},
}
function NS.headerMark(b, name)
  if rawget(b, "mark") == name then return end
  local strokes, n = rawget(b, "strokes") or {}, 0
  for _, path in ipairs(marks[name]) do
    for i = 1, #path-2, 2 do
      n = n + 1
      local line = strokes[n] or b:CreateLine(nil, "OVERLAY")
      strokes[n] = line
      line:SetThickness(1.5)
      line:SetColorTexture(1, .84, .49, 1)
      line:SetStartPoint("CENTER", b, path[i], path[i+1])
      line:SetEndPoint("CENTER", b, path[i+2], path[i+3])
      line:Show()
    end
  end
  for i = n+1, #strokes do strokes[i]:Hide() end
  b.mark, b.strokes = name, strokes
end
function B.locked() return NS.DB().bagLock == true end
function B.setLocked(on)
  NS.DB().bagLock = on and true or nil
  if B.win.bags then B.lockSync(B.win.bags) end
end
function B.lockSync(w)
  local on = B.locked()
  NS.headerMark(w.lock, on and "locked" or "unlocked")
  w.lock.tip = on and L["Locked: click to unlock, then drag the window to move it."] or L["Unlocked: drag the window to move it. Click to lock it in place."]
end
function B.dragStart()
  if B.locked() or not B.spot or NS.V(InCombatLockdown) then return end
  B.spot:SetMovable(true)
  if B.spot.SetClampedToScreen then B.spot:SetClampedToScreen(true) end
  B.spot:StartMoving()
  B.dragging = true
end
function B.dragStop()
  if not B.dragging then return end
  B.dragging = nil
  B.spot:StopMovingOrSizing()
  local x, y = NS.mover.centreOf(B.spot)
  NS.mover.save("bags", x, y, true)
end
-- one of our two windows: "bags" or "bank"
function B.build(kind)
  local K = NS.kit
  local C = K.C
  local w = CreateFrame("Frame", kind == "bank" and "BeautifulUI_Bank" or "BeautifulUI_Bags", UIParent)
  w.kind = kind
  w.used, w.heads, w.shown, w.pics, w.bagBtns, w.none, w.live, w.mine = {}, {}, {}, {}, {}, false, false, true
  w:SetFrameStrata("MEDIUM")
  if w.SetToplevel then w:SetToplevel(true) end
  if w.SetClampedToScreen then w:SetClampedToScreen(true) end
  w:EnableMouse(true)
  w:SetSize(426, 300)
  K.dress(w, C.card, 0.97, C.edge, 12)
  NS.skin.lift(w, 12, true)
  NS.skin.header(w, 30, C.line)
  if NS.skin.backdrop then NS.skin.backdrop(w, 12) end
  w:Hide()
  NS.scaleFrame(w)
  w.title = K.text(w, 14, C.line, K.BOLD)
  w.title:SetPoint("TOPLEFT", B.PAD + 2, -12)
  w.close = K.button(w, "x", 22, 22)
  w.close:SetPoint("TOPRIGHT", -6, -6)
  w.close:SetScript("OnClick", function() w:Hide() end)
  w.who = K.dropdown(w, 160, {}, function() return rawget(w, "char") or B.me() end, function(v)
    w.char = (v ~= B.me()) and v or nil
    B.draw(w)
  end)
  w.who:SetPoint("TOPRIGHT", w.close, "TOPLEFT", -6, 0)
  w.who.tip = L["Look at another character's bags and bank."]
  -- the bag window moves by dragging it, unless locked (the padlock); the bank follows it
  if kind == "bags" then
    w.lock = K.button(w, "", 22, 22)
    w.lock:SetPoint("TOPRIGHT", w.who, "TOPLEFT", -6, 0)
    w.lock:SetScript("OnClick", function() B.setLocked(not B.locked()) end)
    w:RegisterForDrag("LeftButton")
    w:SetScript("OnDragStart", function() B.dragStart() end)
    w:SetScript("OnDragStop", function() B.dragStop() end)
    B.lockSync(w)
  end
  -- Search occupies its own row in Full view.
  w.search = K.edit(w, 160)
  w.search:SetPoint("TOPLEFT", B.PAD, -38)
  w.search.box:SetMaxLetters(40)
  w.search.box:SetScript("OnTextChanged", function()
    local q = (w.search:GetText() or ""):lower()
    for _, s in ipairs(w.shown or {}) do s.btn.buiMatch = B.matches(rawget(s.btn, "item"), q) end
    B.dim(w)
  end)
  K.clear(w.search, w.search.box)
  w.hint = K.text(w.search, 11, C.mute)
  w.hint:SetPoint("LEFT", 9, 0)
  w.hint:SetText(L["Search"])
  w.search.box:SetScript("OnEditFocusGained", function() w.hint:Hide() end)
  w.search.box:SetScript("OnEditFocusLost", function() w.hint:SetShown((w.search:GetText() or "") == "") end)
  local tools = {}
  w.smallBtn = K.button(w, L["Compact"], 64, 22)
  w.smallBtn:SetScript("OnClick", function() B.setSmall(not B.small()) end)
  table.insert(tools, w.smallBtn)
  w.sort = K.button(w, L["Sort"], 50, 22)
  w.sort.tip = kind == "bank" and L["Tidy your bank: the game sorts it by kind and quality."] or L["Tidy your bags: the game sorts them by kind and quality."]
  w.sort:SetScript("OnClick", function() if kind == "bank" then B.sortBank() else B.sort() end end)
  table.insert(tools, w.sort)
  if kind == "bags" then
    w.bank = K.button(w, L["Bank"], 50, 22)
    w.bank.tip = L["Your bank in the same kind of window: live at a banker, else as you last left it."]
    w.bank:SetScript("OnClick", function() B.toggleBank(rawget(w, "char")) end)
    table.insert(tools, w.bank)
  end
  -- Keep the label for the tooltip, but show only the icon in the header.
  NS.headerMark(w.sort, "sort")
  if kind == "bags" then w.bank.art = "Interface\\Icons\\INV_Misc_Coin_01" end
  local anchor = kind == "bags" and w.lock or w.who
  for i = #tools, 1, -1 do
    local t = tools[i]
    t:ClearAllPoints()
    t:SetSize(22, 22)
    t:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -4, 0)
    t.t:Hide()
    if rawget(t, "art") then
      t.icon = t:CreateTexture(nil, "ARTWORK")
      t.icon:SetSize(18, 18)
      t.icon:SetPoint("CENTER")
      t.icon:SetTexture(t.art)
    end
    anchor = t
  end
  -- row three: the bag bar, and free slots
  w.free = K.text(w, 11, C.mute)
  w.free:SetPoint("TOPRIGHT", -B.PAD - 2, -73)
  w.free:SetJustifyH("RIGHT")
  B.side(w)
  w.content = CreateFrame("Frame", nil, w)
  w.content:SetPoint("TOPLEFT", B.PAD + B.SIDE, -B.TOP)
  w.emptyText = K.text(w.content, 11, C.mute)
  w.emptyText:SetPoint("TOPLEFT", 2, -4)
  w.emptyText:SetWidth(330); w.emptyText:SetWordWrap(true)
  w.emptyText:Hide()
  -- footer
  w.foot = K.tex(w, "ARTWORK", C.edge)
  w.foot:SetHeight(1)
  w.foot:SetPoint("BOTTOMLEFT", B.PAD, B.FOOT); w.foot:SetPoint("BOTTOMRIGHT", -B.PAD, B.FOOT)
  w.goldBox = CreateFrame("Frame", nil, w)
  w.goldBox:SetSize(140, 22)
  w.goldBox:SetPoint("BOTTOMLEFT", B.PAD, 6)
  w.gold = K.text(w.goldBox, 12, C.text, K.BOLD)
  w.gold:SetPoint("LEFT", 2, 0)
  w.goldBox:EnableMouse(true)
  w.goldBox:SetScript("OnEnter", function(self) B.goldTip(self) end)
  w.goldBox:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  w.junk = K.text(w, 11, C.mute)
  w.junk:SetPoint("LEFT", w.goldBox, "RIGHT", 4, 0)
  -- the currencies you track on your backpack, right of the footer (Sell junk takes the place at a merchant)
  w.cur = K.text(w, 11, C.text)
  w.cur:SetPoint("BOTTOMRIGHT", -B.PAD - 2, 11)
  w.cur:SetJustifyH("RIGHT")
  w.sell = K.button(w, L["Sell junk"], 78, 22, true)
  w.sell:SetPoint("BOTTOMRIGHT", -B.PAD + 2, 6)
  w.sell.tip = L["Sell every grey item in your bags to this merchant."]
  w.sell:SetScript("OnClick", function() B.sellJunk() end)
  w.sell:Hide()
  w.forget = K.button(w, L["Forget"], 64, 22)
  w.forget:SetPoint("BOTTOMRIGHT", -B.PAD + 2, 6)
  w.forget.tip = L["Forget this character's bags and bank (for a character you deleted)."]
  w.forget:SetScript("OnClick", function() B.forget(rawget(w, "char")) end)
  w.forget:Hide()
  B.grip(w)
  w:SetScript("OnHide", function() B.closed(w) end)
  table.insert(UISpecialFrames, w:GetName())
  B.win[kind] = w
  return w
end
-- gold on every character, on the gold's tooltip
function B.goldTip(owner)
  if not GameTooltip then return end
  GameTooltip:SetOwner(owner, "ANCHOR_TOP")
  GameTooltip:AddLine(L["Gold"])
  local total = 0
  for _, c in ipairs(B.chars()) do
    local e = B.inv()[c[1]] or {}
    local m = c[3] and NS.V(rawget(_G, "GetMoney")) or e.money
    if type(m) == "number" then
      local r, g, b = B.classColour(e.class)
      GameTooltip:AddDoubleLine(c[2], NS.money(m), r, g, b, 1, 1, 1)
      total = total + m
    end
  end
  GameTooltip:AddDoubleLine(L["Total"], NS.money(total), 0.7, 0.7, 0.7, 1, 1, 1)
  GameTooltip:Show()
end

-- ---------------------------------------------------------------- opening and closing
-- the game's bag windows: still opened and closed by the game (under a hidden frame), and ours follow them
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
function B.gameOpen()
  for _, f in ipairs(B.windows()) do if f.IsShown and f:IsShown() then return true end end
  return false
end
function B.sync()
  if B.syncing or B.mode ~= "window" then return end
  local w = B.win.bags
  if not w then return end
  local want = B.gameOpen()
  if want and not w:IsShown() then B.open()
  elseif not want and w:IsShown() then B.syncing = true; w:Hide(); B.syncing = false end
end
function B.open()
  local w = B.win.bags
  B.draw(w)
  w:Show()
end
-- a window closed (the x, Escape, or the game closing the bags): the game closes its own too, and what you've seen
-- stops being new
function B.closed(w)
  if w.kind == "bags" then
    if not B.syncing then
      B.syncing = true
      local close = rawget(_G, "CloseAllBags")
      if close then pcall(close) end
      B.syncing = false
    end
    B.learn(true)
    w.char = nil
  elseif w.kind == "bank" then
    if B.atBank and w.live and not B.syncing then
      local close = rawget(_G, "CloseBankFrame")
      if close then pcall(close) end
    end
    w.char = nil
  end
end
function B.toggleBank(char)
  local w = B.win.bank
  if not w then return end
  if w:IsShown() and rawget(w, "char") == char then w:Hide(); return end
  w.char = char
  B.draw(w)
  w:Show()
end
function B.bankOpened()
  B.atBank = true
  B.snap("bank")
  if not (B.mode == "window" and NS.get("bags", "bank")) then return B.bankRestyle() end
  local w = B.win.bank
  w.char = nil
  B.draw(w)
  w:Show()
end
function B.bankClosed()
  B.atBank = false
  local w = B.win.bank
  if w and w:IsShown() and w.live then B.syncing = true; w:Hide(); B.syncing = false end
end
function B.place()
  local w = B.win.bags
  if w then
    w:ClearAllPoints()
    w:SetPoint("BOTTOMRIGHT", B.spot, "BOTTOMRIGHT", 0, 0)
  end
  local bk = B.win.bank
  if bk and w then
    bk:ClearAllPoints()
    bk:SetPoint("BOTTOMRIGHT", w, "BOTTOMLEFT", -10, 0)
  end
end
-- a change in your bags: everything once, a moment later (many changes come at once)
function B.dirty()
  if B.pending then return end
  B.pending = true
  NS.later(0.05, function() B.pending = false; B.refresh() end)
end
function B.refresh()
  if not B.on then return end
  B.eq = {}
  B.snap("bags")
  if B.atBank then B.snap("bank") end
  if B.mode == "window" then
    for _, w in pairs(B.win) do if w:IsShown() then B.draw(w) end end
  else B.updateAll() end
end

-- only the cooldowns, on the slots on show (they change often in a fight)
function B.cooldowns()
  local set = rawget(_G, "CooldownFrame_Set")
  if not (B.on and B.mode == "window" and set) then return end
  for _, w in pairs(B.win) do
    if w:IsShown() and w.live then
      for _, sh in ipairs(w.shown) do
        local d = sh.btn.bui
        if d.cd and sh.e.it then
          local start, dur, en = NS.V(fn("Container", "GetContainerItemCooldown"), sh.e.bag, sh.e.slot)
          if start then pcall(set, d.cd, start, dur, en) end
        end
      end
    end
  end
end

-- ---------------------------------------------------------------- Sort and Sell junk
function B.sort()
  if NS.LK.inCombat() then NS.say(L["Bags can't be sorted in a fight."]); return end
  local s = fn("Container", "SortBags")
  if s then pcall(s) end
  B.sorted = (B.sorted or 0) + 1
end
function B.sortBank()
  if NS.LK.inCombat() or not B.atBank then return end
  local s = fn("Container", "SortBankBags")
  if s then pcall(s) end
  B.bankSorted = (B.bankSorted or 0) + 1
end
-- every grey item to the merchant: the game's own call when it has one, else ten at a time so the server keeps up
function B.sellJunk()
  if not B.atMerchant then return end
  if NS.LK.inCombat() then NS.say(L["Junk can't be sold in a fight."]); return end
  local v, n = B.junkValue()
  if n == 0 then return end
  local all = NS.api("MerchantFrame", "SellAllJunkItems")
  if all then pcall(all)
  else
    local q = {}
    for _, bag in ipairs(B.bagList()) do
      for slot = 1, B.numSlots(bag) do
        local it = B.read(bag, slot)
        if it and it.quality == 0 and not it.noValue and (it.price or 0) > 0 then table.insert(q, {bag, slot}) end
      end
    end
    B.sellQueue = q
    B.sellNext()
  end
  NS.say(string.format(L["Sold %d junk items for %s."], n, NS.money(v)))
end
function B.sellNext()
  local q = B.sellQueue
  local use = fn("Container", "UseContainerItem")
  if not (q and use and B.atMerchant) then B.sellQueue = nil; return end
  for _ = 1, 10 do
    local e = table.remove(q, 1)
    if not e then break end
    pcall(use, e[1], e[2])
  end
  if #q > 0 then NS.later(0.3, B.sellNext) else B.sellQueue = nil end
end

-- ---------------------------------------------------------------- the 1.7 way, for a client that can't make item buttons
-- the game's one-bag window restyled: every slot a slate square edged in its item's quality, junk faded, a strip
-- under it with free slots and Sort, the window at our spot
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
function B.quality(btn)
  local bag = btn.GetBagID and btn:GetBagID() or (btn.GetParent and btn:GetParent() and btn:GetParent():GetID())
  local slot = btn.GetID and btn:GetID()
  if type(bag) ~= "number" or type(slot) ~= "number" then return nil end
  local info = NS.V(fn("Container", "GetContainerItemInfo"), bag, slot)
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
  local bag = btn.GetBagID and btn:GetBagID() or (btn.GetParent and btn:GetParent() and btn:GetParent():GetID())
  local qi = type(bag) == "number" and btn.GetID and NS.V(fn("Container", "GetContainerItemQuestInfo"), bag, btn:GetID())
  if type(qi) == "table" and (qi.isQuestItem or qi.questID) then r, g, b = B.QUEST[1], B.QUEST[2], B.QUEST[3] end
  s.edge:SetColorTexture(r, g, b, 1)
  local junk = NS.get("bags", "junk") and q == 0
  if s.icon then
    if s.icon.SetDesaturated then s.icon:SetDesaturated(junk) end
    s.icon:SetAlpha(junk and 0.45 or 1)
  end
  s.junk = junk
end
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
function B.update(f)
  if not B.on or B.mode ~= "restyle" then return end
  local name = f.GetName and f:GetName() or tostring(f)
  if NS.skins and NS.skins.dress then NS.skins.dress({key = "bags"}, name, f) end
  for _, btn in ipairs(B.buttons(f)) do B.paint(btn) end
  if f == rawget(_G, B.COMBINED) or f == rawget(_G, "ContainerFrame1") then B.footer(f) end
end
function B.updateAll() for _, f in ipairs(B.windows()) do if f.IsShown and f:IsShown() then B.update(f) end end end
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
  ft.free:SetText(B.freeText())
  ft:Show()
end
function B.cvar(v)
  local C = rawget(_G, "C_CVar")
  local get, set = C and C.GetCVar or rawget(_G, "GetCVar"), C and C.SetCVar or rawget(_G, "SetCVar")
  if not get or NS.V(get, "combinedBags") == nil then return nil end
  if v ~= nil and set then pcall(set, "combinedBags", v and "1" or "0") end
  return NS.V(get, "combinedBags") == "1"
end
function B.placeGame()
  if not B.on or B.mode ~= "restyle" then return end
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
function B.bankRestyle()
  local f = rawget(_G, "BankFrame")
  if not (B.on and B.mode == "restyle" and NS.get("bags", "bank") and type(f) == "table") then return end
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
function B.hookRestyle()
  local hooked = false
  for _, f in ipairs(B.windows()) do
    if f.UpdateItems then hooksecurefunc(f, "UpdateItems", function(self) B.update(self) end); hooked = true end
    if f.HookScript then f:HookScript("OnShow", function(self) B.update(self) end) end
  end
  if rawget(_G, "ContainerFrame_Update") then hooksecurefunc("ContainerFrame_Update", function(self) B.update(self) end); hooked = true end
  B.how = hooked and (rawget(_G, "ContainerFrame_Update") and "ContainerFrame_Update" or "UpdateItems") or "on show only"
  B.combined = B.cvar(true)
  if rawget(_G, "UpdateContainerFrameAnchors") then hooksecurefunc("UpdateContainerFrameAnchors", B.placeGame) end
  local c = rawget(_G, B.COMBINED)
  if type(c) == "table" and c.HookScript then c:HookScript("OnShow", B.placeGame) end
end

-- ---------------------------------------------------------------- starting
B.OPENERS = {"OpenAllBags", "CloseAllBags", "ToggleAllBags", "ToggleBackpack", "OpenBackpack", "CloseBackpack",
  "ToggleBag", "OpenBag", "CloseBag"}
function B.startWindow()
  B.build("bags")
  B.build("bank")
  -- can this client make the game's item buttons? (the first slot of the backpack, made now)
  if not B.button(0, 1, B.win.bags.content) then return false end
  B.place()
  for _, f in ipairs(B.windows()) do
    local name = f.GetName and f:GetName()
    if name then NS.hideGame(name) end
    if f.Show then hooksecurefunc(f, "Show", B.sync) end
    if f.Hide then hooksecurefunc(f, "Hide", B.sync) end
  end
  local hooked = {}
  for _, n in ipairs(B.OPENERS) do
    if type(rawget(_G, n)) == "function" then hooksecurefunc(n, B.sync); table.insert(hooked, n) end
  end
  B.how = #hooked > 0 and table.concat(hooked, ", ") or "the windows' Show and Hide"
  if NS.get("bags", "bank") then NS.hideGame("BankFrame") end
  return true
end

NS.module("bags", {name = "Bags", order = 11, other = {"Bag", "Inventory"},
  enable = function()
    B.on = true
    B.spot = CreateFrame("Frame", "BeautifulUI_BagSpot", UIParent)
    B.spot:SetSize(B.SPOT[1], B.SPOT[2])
    -- (1.27.1) no box in move-frames mode while the bag window is ours: it moves by its own title (the lock in its header)
    NS.mover.add(B.spot, "bags", L["Bags"], "bags", {real = function() return {B.win.bags} end,
      shown = function() return B.mode ~= "window" end})
    if B.startWindow() then B.mode = "window"
    else
      B.mode = "restyle"
      for _, w in pairs(B.win) do w:Hide() end
      B.hookRestyle()
    end
    B.hookTips()
    NS.on("BAG_UPDATE_DELAYED", B.dirty)
    NS.on("BAG_UPDATE", B.dirty)
    NS.on("ITEM_LOCK_CHANGED", B.dirty)
    NS.on("BAG_UPDATE_COOLDOWN", B.cooldowns)
    NS.on("GET_ITEM_INFO_RECEIVED", B.dirty)
    NS.on("PLAYER_EQUIPMENT_CHANGED", B.dirty)
    NS.on("PLAYER_MONEY", B.dirty)
    NS.on("EQUIPMENT_SETS_CHANGED", function() B.readSets(); B.dirty() end)
    NS.on("PLAYER_ENTERING_WORLD", function() B.readSets(); B.dirty() end)
    NS.on("BANKFRAME_OPENED", B.bankOpened)
    NS.on("BANKFRAME_CLOSED", B.bankClosed)
    NS.on("PLAYERBANKSLOTS_CHANGED", function() if B.mode == "restyle" then B.bankRestyle() else B.dirty() end end)
    NS.on("MERCHANT_SHOW", function() B.atMerchant = true; B.dirty() end)
    NS.on("MERCHANT_CLOSED", function() B.atMerchant = false; B.sellQueue = nil; B.dirty() end)
    NS.on("PLAYER_LOGOUT", function() pcall(B.snap, "bags") end)
    -- what's in your bags at login isn't new (the game's own new-item flags stay until you close your bags)
    B.learn(false)
    B.readSets()
    B.snap("bags")
    B.refresh()
  end,
  disable = function() NS.showBits("bag:") end,
})
NS.on("BUI_SET", function(mod, key)
  if mod ~= "bags" or not B.on then return end
  if key == "bank" and B.mode == "window" then
    if NS.get("bags", "bank") then NS.hideGame("BankFrame") else NS.giveBack("BankFrame"); if B.win.bank then B.win.bank:Hide() end end
  end
  if key == "bank" and B.mode == "restyle" and B.bankSort and not NS.get("bags", "bank") then B.bankSort:Hide() end
  B.refresh()
end)
