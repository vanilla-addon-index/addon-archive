local _G = ShaguTweaks.GetGlobalEnv()
local T = ShaguTweaks.T
local API = ShaguTweaks.API
-- Rank-one IDs identify the localized spell families that have reactive gates.
local reactiveSpells = { 7384, 6572, 5308, 24275, 14251, 1495, 19306 }
local module = ShaguTweaks:register({
  title = T["Proc & Reactive Spell Highlights"],
  description = T["Highlights action buttons for active procs and reactive spells using ClassicAPI. Supports spells and macros; central proc artwork is left to other addons."],
  expansions = { ["vanilla"] = true }, category = T["Action Bar"], enabled = nil,
})
module.enable = function(self)
  if self.states then return end
  local query = _G.C_SpellActivationOverlay and _G.C_SpellActivationOverlay.IsSpellOverlayed or _G.IsSpellOverlayed
  local valid = _G.C_EventUtils and _G.C_EventUtils.IsEventValid
  if type(query) ~= "function" or not API.GetActionInfo or not valid
    or not valid("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW")
    or not valid("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE") then return end
  local states, byButton = {}, {}
  local reactive = _G.C_Spell and _G.C_Spell.IsSpellReactiveReady
  local spellName = _G.C_Spell and _G.C_Spell.GetSpellName or _G.GetSpellInfo
  local reactiveNames, reactiveIDs = {}, {}
  if reactive and spellName then
    for _, id in ipairs(reactiveSpells) do
      local name = spellName(id)
      if name then reactiveNames[name] = true end
    end
  end
  local function IsReactive(id)
    if not id or not reactive or not spellName then return end
    if reactiveIDs[id] == nil then
      local name = spellName(id)
      reactiveIDs[id] = name and reactiveNames[name] or false
    end
    return reactiveIDs[id]
  end
  local function IsActive(id)
    if query(id) then return true end
    if not IsReactive(id) then return end
    local ready, comboTarget = reactive(id)
    return ready and (not comboTarget or (_G.UnitGUID and comboTarget == _G.UnitGUID("target")))
  end
  self.states = states
  local function Paint(state, active)
    if active then
      if not state.glow:IsShown() then
        state.glow:Show()
        if state.pulse then state.pulse:Play() end
      end
    elseif state.glow:IsShown() then
      if state.pulse then state.pulse:Stop() end
      state.glow:Hide()
    end
  end
  local function Sync(state)
    local spell, macro
    if state.button:IsVisible() then
      local button = state.button
      if button.stExtraActionButton and button.actionKind == "spell" then spell = button.actionID end
      local slot = not button.stExtraActionButton and ActionButton_GetPagedID(button)
      if slot then
        local kind, id = API.GetActionInfo(slot)
        if kind == "spell" then spell = id
        elseif kind == "macro" and _G.GetMacroSpell then
          macro = true
          local name, rank, spellID = _G.GetMacroSpell(id)
          spell = spellID
        end
      end
    end
    state.spell, state.macro, state.reactive = spell, macro, IsReactive(spell)
    Paint(state, spell and IsActive(spell))
  end
  local function RegisterButton(button)
    if not button or byButton[button] then return end
    local glow = CreateFrame("Frame", nil, button)
    glow:SetAllPoints(button)
    glow:SetFrameLevel(button:GetFrameLevel() + 5)
    glow:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 })
    glow:SetBackdropBorderColor(.7, .9, 1, 1)
    -- Additive light stands out against both dark and gold button rims.
    -- Use the client's existing action-button glow artwork.
    local halo = glow:CreateTexture(nil, "OVERLAY")
    halo:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    halo:SetBlendMode("ADD")
    halo:SetVertexColor(.55, .85, 1, 1)
    halo:SetPoint("TOPLEFT", button, "TOPLEFT", -8, 8)
    halo:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 8, -8)
    glow:EnableMouse(false)
    glow:Hide()
    local state = { button = button, glow = glow, halo = halo }
    if type(glow.CreateAnimationGroup) == "function" then
      local pulse = glow:CreateAnimationGroup()
      local fade = pulse:CreateAnimation("Alpha")
      if type(fade.SetFromAlpha) == "function" and type(fade.SetToAlpha) == "function" then
        pulse:SetLooping("BOUNCE")
        fade:SetFromAlpha(1); fade:SetToAlpha(.7)
        fade:SetDuration(.4); fade:SetSmoothing("IN_OUT")
        state.pulse = pulse
      end
    end
    table.insert(states, state); byButton[button] = state
    local function Changed() Sync(state) end
    ShaguTweaks.HookScript(button, "OnShow", Changed)
    ShaguTweaks.HookScript(button, "OnHide", Changed)
    Sync(state)
  end
  for _, prefix in ipairs({"ActionButton", "BonusActionButton", "MultiBarBottomLeftButton",
    "MultiBarBottomRightButton", "MultiBarRightButton", "MultiBarLeftButton"}) do
    for i = 1, 12 do
      RegisterButton(_G[prefix .. i])
    end
  end
  ShaguTweaks.RegisterExtraActionProc = RegisterButton
  ShaguTweaks.UpdateExtraActionProc = function(button)
    local state = byButton[button]
    if state then Sync(state) end
  end
  if ShaguTweaks.ForEachExtraActionButton then ShaguTweaks.ForEachExtraActionButton(RegisterButton) end
  ShaguTweaks.hooksecurefunc("ActionButton_Update", function()
    local state = byButton[this]
    if state then Sync(state) end
  end)
  local events = CreateFrame("Frame")
  self.events = events
  if reactive and valid("SPELL_UPDATE_USABLE") then events:RegisterEvent("SPELL_UPDATE_USABLE") end
  for _, name in ipairs({"SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE",
    "PLAYER_ENTERING_WORLD", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED",
    "UPDATE_BONUS_ACTIONBAR", "UPDATE_MACROS", "ACTIONBAR_UPDATE_STATE",
    "PLAYER_TARGET_CHANGED", "MODIFIER_STATE_CHANGED", "SPELLS_CHANGED"}) do
    if valid(name) then events:RegisterEvent(name) end
  end
  local conditionEvents = { SPELL_UPDATE_USABLE = true, ACTIONBAR_UPDATE_STATE = true,
    PLAYER_TARGET_CHANGED = true, MODIFIER_STATE_CHANGED = true }
  events:SetScript("OnEvent", function()
    local proc = event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" or event == "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE"
    for _, state in ipairs(states) do
      if proc then
        if state.spell == arg1 then Paint(state, state.button:IsVisible() and IsActive(arg1)) end
      elseif not conditionEvents[event] or state.macro then Sync(state)
      elseif state.reactive then Paint(state, IsActive(state.spell)) end
    end
  end)
end
