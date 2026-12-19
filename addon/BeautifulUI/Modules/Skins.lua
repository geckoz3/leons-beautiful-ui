-- Leon's Beautiful UI: game windows (1.6). Six of the game's windows in the Soft Slate look: character, spellbook,
-- talents, mail, merchant and the game menu. Each window gets a card behind it (a child one level under the window,
-- so its own text, buttons and item slots stay on top) and its frame art fades out (NS.hideBit, key prefix
-- "skin:<window>:"). Nothing is moved, resized or rewritten: the windows keep working exactly as the game made them.
-- Each window turns on or off on its own at once; off gives its art back and hides the card.
-- Windows that load later (the spellbook and talents can be load-on-demand addons of the game's) are dressed when
-- their addon loads. Several names are tried for each window because the client's frames differ between versions;
-- the self-check lists which were found.
local _, NS = ...
NS = NS or {}
local S = {on = false, done = {}, cards = {}, found = {}}
NS.skins = S
-- each window: its setting, the frame names to try (the first that exists wins for each name listed), and the
-- game addons that bring it in later
S.WINDOWS = {
  {key = "character", names = {"CharacterFrame"}},
  {key = "spellbook", names = {"SpellBookFrame", "PlayerSpellsFrame"}, addons = {"Blizzard_PlayerSpells", "Blizzard_SpellBook"}},
  {key = "talents", names = {"PlayerTalentFrame", "ClassTalentFrame", "TalentFrame"}, addons = {"Blizzard_TalentUI", "Blizzard_ClassTalentUI"}},
  {key = "mail", names = {"MailFrame", "OpenMailFrame"}},
  {key = "merchant", names = {"MerchantFrame"}},
  {key = "menu", names = {"GameMenuFrame"}},
}
-- the art a window draws its frame with: fields on the window (modern frames) and on its inset panels
S.ART = {"NineSlice", "Bg", "Background", "TopTileStreaks", "Border", "BorderFrame", "Header"}
S.INSETS = {"Inset", "InsetLeft", "InsetRight", "LeftInset", "RightInset"}
-- older frames draw their art as textures of their own in these layers (portrait included)
S.LAYERS = {BACKGROUND = true, BORDER = true}

-- fade one piece of a window's art and remember it, so turning the window back on fades the same pieces
function S.fade(d, obj, key)
  if type(obj) ~= "table" or d.seen[obj] then return end
  if NS.hideBit(obj, key) then table.insert(d.bits, {obj, key}); d.seen[obj] = true end
end
function S.art(d, f, key)
  for _, k in ipairs(S.ART) do S.fade(d, rawget(f, k), key .. k) end
end
-- one window: fade its art and put the card behind it
function S.dress(w, name, f)
  if S.done[name] then return S.done[name] end
  local K = NS.kit
  local key = "skin:" .. w.key .. ":" .. name .. ":"
  local d = {window = w.key, key = key, bits = {}, seen = {}}
  S.art(d, f, key)
  for _, ik in ipairs(S.INSETS) do
    local inset = rawget(f, ik) or rawget(_G, name .. ik)
    if type(inset) == "table" then S.art(d, inset, key .. ik) end
  end
  if f.GetRegions then
    local i = 0
    for _, r in ipairs({f:GetRegions()}) do
      i = i + 1
      if type(r) == "table" and r.GetObjectType and r:GetObjectType() == "Texture" and r.GetDrawLayer and S.LAYERS[r:GetDrawLayer() or ""] then
        S.fade(d, r, key .. "region" .. i)
      end
    end
  end
  local card = CreateFrame("Frame", nil, f)
  card:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
  card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
  K.dress(card, K.C.card, 0.96, K.C.edge, 12)
  NS.skin.lift(card, 12)
  card:SetFrameLevel(math.max(0, (f:GetFrameLevel() or 1) - 1))
  -- a thin line in the theme's colour under the title
  card.line = card:CreateTexture(nil, "ARTWORK")
  card.line:SetPoint("TOPLEFT", 10, -22); card.line:SetPoint("TOPRIGHT", -10, -22)
  card.line:SetHeight(1)
  local c = K.C.line
  card.line:SetColorTexture(c[1], c[2], c[3], 0.5)
  if f.HookScript then f:HookScript("OnShow", function() card:SetFrameLevel(math.max(0, (f:GetFrameLevel() or 1) - 1)) end) end
  d.card, d.faded = card, #d.bits
  S.done[name] = d
  S.found[w.key] = S.found[w.key] or {}
  table.insert(S.found[w.key], name)
  return d
end
-- every window that's on and exists now (called at the start and when one of the game's addons loads)
function S.tryAll()
  for _, w in ipairs(S.WINDOWS) do
    if NS.get("skins", w.key) then
      for _, name in ipairs(w.names) do
        local f = rawget(_G, name)
        if type(f) == "table" and f.CreateTexture then S.dress(w, name, f) end
      end
    end
  end
end
-- a window turned on or off at once: its art faded again (or given back) and its card shown (or hidden)
function S.apply(wkey)
  local on = NS.get("skins", wkey)
  for _, d in pairs(S.done) do
    if d.window == wkey then
      if on then for _, b in ipairs(d.bits) do NS.hideBit(b[1], b[2]) end; d.card:Show()
      else NS.showBits(d.key); d.card:Hide() end
    end
  end
  if on then S.tryAll() end
end
function S.windowOf(key) for _, w in ipairs(S.WINDOWS) do if w.key == key then return w end end end

NS.module("skins", {name = "Game windows", order = 10, other = {"Skin", "Blizzard"},
  enable = function()
    S.on = true
    S.tryAll()
    NS.on("ADDON_LOADED", function(name)
      if not S.on then return end
      for _, w in ipairs(S.WINDOWS) do
        for _, a in ipairs(w.addons or {}) do if a == name then S.tryAll() end end
      end
    end)
  end,
  disable = function() NS.showBits("skin:") end,
})
NS.on("BUI_SET", function(mod, key)
  if mod == "skins" and S.on and S.windowOf(key) then S.apply(key) end
end)
