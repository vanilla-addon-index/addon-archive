if not IsAddOnLoaded("pfUI") then return end

local pfapi = pfUI.api

local function EV_FixBackdrop()
  if not MerchantFrame.backdrop then return end

  MerchantFrame.backdrop:ClearAllPoints()
  MerchantFrame.backdrop:SetPoint("TOPLEFT",     MerchantFrame, "TOPLEFT",     10,  -20)
  MerchantFrame.backdrop:SetPoint("BOTTOMRIGHT", MerchantFrame, "BOTTOMRIGHT", -10,  50)

  local toHide = {
    "MerchantFrameInset",
    "MerchantFramePortrait",
    "MerchantFrameBottomLeftBorder",
    "MerchantFrameBottomRightBorder",
    "MerchantFrameMoneyBg",
    "MerchantFrameMoneyInset",
    "BuybackFrameTopLeft",
    "BuybackFrameTopRight",
    "BuybackFrameBotLeft",
    "BuybackFrameBotRight",
  }
  for _, name in ipairs(toHide) do
    local f = _G[name]
    if f then f:Hide() end
  end

  MerchantFrame:DisableDrawLayer("ARTWORK")
  MerchantFrame:DisableDrawLayer("BORDER")
end

EV_FixBackdrop()

if MerchantFrameBottomLeftBorder  then MerchantFrameBottomLeftBorder.Show  = function() end end
if MerchantFrameBottomRightBorder then MerchantFrameBottomRightBorder.Show = function() end end

MerchantFrame:SetHeight(480)

hooksecurefunc("MerchantFrame_OnShow", EV_FixBackdrop)

local function EV_SkinMerchantSlot(i)
  local merchantButton = _G["MerchantItem"..i]
  if not merchantButton or merchantButton._evPfUISkinned then return end
  merchantButton._evPfUISkinned = true

  pfapi.StripTextures(merchantButton)
  merchantButton:SetHeight(37)

  local bg = merchantButton:CreateTexture(nil, "LOW")
  bg:SetTexture(1, 1, 1, 0.05)
  bg:SetAllPoints()

  local itemButton = _G["MerchantItem"..i.."ItemButton"]
  if itemButton then
    pfapi.StripTextures(itemButton)
    pfapi.SkinButton(itemButton, nil, nil, nil,
      _G[itemButton:GetName().."IconTexture"])
  end

  local moneyFrame = _G["MerchantItem"..i.."MoneyFrame"]
  if moneyFrame and itemButton then
    moneyFrame:ClearAllPoints()
    moneyFrame:SetPoint("BOTTOMLEFT", itemButton, "BOTTOMRIGHT", 5, 1)
  end
end

local function EV_SkinExtraSlots()
  for i = BUYBACK_ITEMS_PER_PAGE + 1, MERCHANT_ITEMS_PER_PAGE do
    EV_SkinMerchantSlot(i)
  end
end

EV_SkinExtraSlots()
hooksecurefunc("MerchantFrame_OnShow", EV_SkinExtraSlots)

local function EV_SkinFilterButton()
  local fb = MerchantFrameFilterButton
  if not fb or fb._evPfUISkinned then return end
  fb._evPfUISkinned = true
  pfapi.SkinButton(fb)
end

EV_SkinFilterButton()
hooksecurefunc("MerchantFrame_OnShow", EV_SkinFilterButton)

local function EV_SkinSearchBox()
  local eb = MerchantFrameSearchBox
  if not eb or eb._evPfUISearchSkinned then return end
  eb._evPfUISearchSkinned = true
  local left  = _G[eb:GetName().."Left"]
  local right = _G[eb:GetName().."Right"]
  local mid   = _G[eb:GetName().."Middle"]
  if left  then left:Hide()  end
  if right then right:Hide() end
  if mid   then mid:Hide()   end
  eb:SetBackdrop({
    bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 8, edgeSize = 10,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
  })
  eb:SetBackdropColor(0, 0, 0, 0.5)
  eb:SetBackdropBorderColor(0.4, 0.4, 0.4, 0.8)
end

EV_SkinSearchBox()
hooksecurefunc("MerchantFrame_OnShow", EV_SkinSearchBox)

local evCompatFrame = CreateFrame("Frame")
evCompatFrame:RegisterEvent("VARIABLES_LOADED")
evCompatFrame:SetScript("OnEvent", function()
  hooksecurefunc("ExtVendor_UpdateMerchantInfo", function()
    ExtVendor_UpdateButtonPositions(false)
  end)

  hooksecurefunc("ExtVendor_UpdateBuybackInfo", function()
    ExtVendor_UpdateButtonPositions(true)
  end)
end)