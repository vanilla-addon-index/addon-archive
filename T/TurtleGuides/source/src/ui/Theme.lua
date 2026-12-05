-- shared UI color tokens (arrow/compass excluded)
local TG = _G.TurtleGuides
if not TG then
  TG = {}
  _G.TurtleGuides = TG
end
TG.UI = TG.UI or {}

local Theme = TG.UI.Theme or {}
TG.UI.Theme = Theme

local function c(r, g, b, a)
  return { r, g, b, a or 1 }
end

local function setColor(dst, src)
  dst[1], dst[2], dst[3], dst[4] = src[1], src[2], src[3], src[4] or 1
  return dst
end

local function ensureColor(dst, src)
  if type(dst) ~= "table" then
    return c(src[1], src[2], src[3], src[4])
  end
  return setColor(dst, src)
end

local function applyGroup(dst, src)
  dst = type(dst) == "table" and dst or {}
  for k, v in pairs(src) do
    if type(v) == "table" then
      dst[k] = ensureColor(dst[k], v)
    else
      dst[k] = v
    end
  end
  return dst
end

Theme.c = c

local PALETTES = {
  charcoal = {
    label = "Charcoal",
    panel = {
      bg = c(0.06, 0.06, 0.06, 0.95),
      bgMain = c(0.06, 0.06, 0.06, 0.90),
      border = c(0.87, 0.83, 0.66, 0.90),
      windowBorder = c(0.87, 0.83, 0.66, 0.50),
      buttonBorder = c(0.87, 0.83, 0.66, 0.50),
      inputBg = c(0.10, 0.10, 0.10, 0.95),
      inputBgSolid = c(0.12, 0.12, 0.12, 1),
      valueBg = c(0.08, 0.08, 0.08, 1),
      valueBorder = c(0.87, 0.83, 0.66, 1),
      topbar = c(0.55, 0.52, 0.47, 1.00),
      topbarLine = c(0.85, 0.85, 0.88, 0.08),
      footer = c(0.55, 0.52, 0.47, 1.00),
      footerLine = c(0.85, 0.85, 0.88, 0.08),
      headerLine = c(0.85, 0.85, 0.88, 0.15),
      borderMask = c(0.05, 0.07, 0.11, 1.00),
    },
    text = {
      heading = c(0.99, 0.99, 0.98, 1),
      title = c(0.85, 0.85, 0.88, 1),
      titleBright = c(0.90, 0.90, 0.92, 1),
      muted = c(0.70, 0.70, 0.72, 1),
      mutedSoft = c(0.72, 0.72, 0.74, 1),
      body = c(0.90, 0.90, 0.90, 1),
      bodyDim = c(0.65, 0.65, 0.65, 1),
      bodyFaint = c(0.58, 0.58, 0.62, 1),
      stepNum = c(0.65, 0.65, 0.70, 1),
      progress = c(0.75, 0.75, 0.75, 1),
      guideName = c(0.75, 0.75, 0.75, 1),
      placeholder = c(0.4, 0.4, 0.4, 1),
      input = c(0.95, 0.95, 0.95, 1),
      white = c(1, 1, 1, 1),
      minimapMuted = c(0.7, 0.7, 0.7, 1),
      link = c(0.50, 0.78, 0.95, 1),
      completed = c(0.55, 0.90, 0.55, 1),
      headerActive = c(0.55, 0.66, 0.82, 1),
    },
    accent = c(0.87, 0.83, 0.66, 1),
    check = {
      onFill = c(0.87, 0.83, 0.66, 1),
      offBorder = c(0.35, 0.35, 0.37, 1),
      onBg = c(0.20, 0.28, 0.20, 1),
      offBg = c(0.10, 0.10, 0.10, 1),
    },
    control = {
      closeBg = c(0, 0, 0, 0),
      icon = c(0.82, 0.82, 0.82, 1),
      iconHover = c(1.00, 1.00, 1.00, 1),
      iconMuted = c(0.80, 0.80, 0.82, 1),
      chevron = c(0.82, 0.82, 0.82, 1),
      rowBullet = c(0.60, 0.60, 0.60, 0.80),
      sliderBg = c(0.12, 0.14, 0.18, 0.90),
      scrollbar = c(0.92, 0.90, 0.86, 1),
    },
    picker = {
      categoryBg = c(0.13, 0.13, 0.14, 0.75),
      rowBg = c(0.07, 0.07, 0.08, 0.60),
      rowBgAlt = c(0.10, 0.10, 0.11, 0.60),
      rowBgSelected = c(0.20, 0.18, 0.12, 0.85),
      rowText = c(0.88, 0.88, 0.88, 1),
      categoryText = c(0.85, 0.85, 0.88, 1),
    },
    settings = {
      swatchBorder = c(0.2, 0.2, 0.2, 1),
      swatchSelected = c(1, 1, 1, 1),
    },
    menu = {
      row = c(0.72, 0.72, 0.76, 0.55),
      dot = c(0.90, 0.90, 0.92, 0.85),
      dotAlt = c(0.72, 0.72, 0.76, 0.55),
    },
    hex = {
      item = "ffffd100",
      title = "ffffd100",
      white = "ffffffff",
    },
  },
  midnight = {
    label = "Midnight",
    panel = {
      bg = c(0.05, 0.08, 0.14, 0.95),
      bgMain = c(0.05, 0.08, 0.14, 0.92),
      border = c(0.93, 0.88, 0.72, 0.90),
      windowBorder = c(0.93, 0.88, 0.72, 0.50),
      buttonBorder = c(0.93, 0.88, 0.72, 0.50),
      inputBg = c(0.08, 0.11, 0.18, 0.95),
      inputBgSolid = c(0.10, 0.13, 0.20, 1),
      valueBg = c(0.07, 0.10, 0.16, 1),
      valueBorder = c(0.93, 0.88, 0.72, 1),
      topbar = c(0.55, 0.72, 1.00, 1.00),
      topbarLine = c(0.93, 0.88, 0.72, 0.12),
      footer = c(0.55, 0.72, 1.00, 1.00),
      footerLine = c(0.93, 0.88, 0.72, 0.12),
      headerLine = c(0.93, 0.88, 0.72, 0.18),
      borderMask = c(0.04, 0.06, 0.10, 1.00),
    },
    text = {
      heading = c(0.99, 0.99, 0.98, 1),
      title = c(0.93, 0.88, 0.72, 1),
      titleBright = c(0.96, 0.92, 0.80, 1),
      muted = c(0.66, 0.70, 0.78, 1),
      mutedSoft = c(0.70, 0.74, 0.82, 1),
      body = c(0.90, 0.90, 0.88, 1),
      bodyDim = c(0.64, 0.68, 0.76, 1),
      bodyFaint = c(0.58, 0.62, 0.70, 1),
      stepNum = c(0.70, 0.74, 0.82, 1),
      progress = c(0.74, 0.78, 0.86, 1),
      guideName = c(0.74, 0.78, 0.86, 1),
      placeholder = c(0.45, 0.50, 0.60, 1),
      input = c(0.95, 0.93, 0.88, 1),
      white = c(1, 1, 1, 1),
      minimapMuted = c(0.7, 0.74, 0.82, 1),
      link = c(0.62, 0.80, 0.98, 1),
      completed = c(0.62, 0.90, 0.68, 1),
      headerActive = c(0.93, 0.88, 0.72, 1),
    },
    accent = c(0.93, 0.88, 0.72, 1),
    check = {
      onFill = c(0.93, 0.88, 0.72, 1),
      offBorder = c(0.38, 0.43, 0.54, 1),
      onBg = c(0.16, 0.20, 0.16, 1),
      offBg = c(0.08, 0.11, 0.18, 1),
    },
    control = {
      closeBg = c(0, 0, 0, 0),
      icon = c(0.80, 0.82, 0.88, 1),
      iconHover = c(0.98, 0.94, 0.82, 1),
      iconMuted = c(0.72, 0.76, 0.84, 1),
      chevron = c(0.80, 0.82, 0.88, 1),
      rowBullet = c(0.62, 0.66, 0.74, 0.85),
      sliderBg = c(0.10, 0.14, 0.22, 0.90),
      scrollbar = c(0.55, 0.72, 1.00, 1),
    },
    picker = {
      categoryBg = c(0.10, 0.14, 0.22, 0.80),
      rowBg = c(0.06, 0.09, 0.15, 0.60),
      rowBgAlt = c(0.08, 0.12, 0.19, 0.60),
      rowBgSelected = c(0.20, 0.18, 0.10, 0.85),
      rowText = c(0.88, 0.88, 0.86, 1),
      categoryText = c(0.93, 0.88, 0.72, 1),
    },
    settings = {
      swatchBorder = c(0.24, 0.28, 0.38, 1),
      swatchSelected = c(0.98, 0.94, 0.82, 1),
    },
    menu = {
      row = c(0.66, 0.70, 0.78, 0.55),
      dot = c(0.93, 0.88, 0.72, 0.85),
      dotAlt = c(0.66, 0.70, 0.78, 0.55),
    },
    hex = {
      item = "ffede0b8",
      title = "ffede0b8",
      white = "ffffffff",
    },
  },
}

-- Build a full palette from a compact spec. Palettes are created once at load;
-- switching themes only copies numbers into existing tokens (no allocation).
local function buildPalette(spec)
  local bg = spec.bg
  local acc = spec.accent
  local heading = spec.heading
  local tint = spec.tint
  local function a(rgb, alpha)
    return c(rgb[1], rgb[2], rgb[3], alpha or 1)
  end
  local function dim(rgb, f)
    return c(rgb[1] * f, rgb[2] * f, rgb[3] * f, 1)
  end
  local text = {
    heading = heading,
    title = acc,
    titleBright = dim(acc, 1.05),
    muted = spec.muted or c(0.70, 0.71, 0.74, 1),
    mutedSoft = spec.mutedSoft or c(0.73, 0.74, 0.77, 1),
    body = spec.body or c(0.90, 0.90, 0.89, 1),
    bodyDim = c(0.64, 0.65, 0.68, 1),
    bodyFaint = c(0.57, 0.59, 0.63, 1),
    stepNum = c(0.70, 0.72, 0.75, 1),
    progress = c(0.75, 0.77, 0.81, 1),
    guideName = c(0.75, 0.77, 0.81, 1),
    placeholder = c(0.45, 0.47, 0.51, 1),
    input = c(0.95, 0.95, 0.93, 1),
    white = c(1, 1, 1, 1),
    minimapMuted = c(0.71, 0.73, 0.77, 1),
    link = c(0.55, 0.80, 0.98, 1),
    completed = c(0.58, 0.90, 0.64, 1),
    headerActive = dim(acc, 0.92),
  }
  local off = spec.offBorder or c(0.38, 0.39, 0.42, 1)
  return {
    label = spec.label,
    panel = {
      bg = a(bg, 0.95),
      bgMain = a(bg, 0.92),
      border = a(acc, 0.90),
      windowBorder = a(acc, 0.50),
      buttonBorder = a(acc, 0.50),
      inputBg = a(tint, 0.95),
      inputBgSolid = a(tint, 1),
      valueBg = dim(bg, 1.3),
      valueBorder = a(acc, 1),
      topbar = a(spec.bar, 1),
      topbarLine = a(acc, 0.12),
      footer = a(spec.bar, 1),
      footerLine = a(acc, 0.12),
      headerLine = a(acc, 0.18),
      borderMask = a(dim(bg, 0.85), 1),
    },
    text = text,
    accent = a(acc, 1),
    check = {
      onFill = a(acc, 1),
      offBorder = off,
      onBg = a(spec.onBg or c(0.18, 0.22, 0.18), 1),
      offBg = a(dim(bg, 1.1), 1),
    },
    control = {
      closeBg = c(0, 0, 0, 0),
      icon = a(spec.icon or c(0.82, 0.83, 0.86), 1),
      iconHover = c(1, 1, 1, 1),
      iconMuted = a(spec.muted or c(0.72, 0.74, 0.78), 1),
      chevron = a(spec.icon or c(0.82, 0.83, 0.86), 1),
      rowBullet = a(spec.icon or c(0.62, 0.65, 0.70), 0.85),
      sliderBg = a(tint, 0.90),
      scrollbar = a(spec.bar, 1),
    },
    picker = {
      categoryBg = a(tint, 0.80),
      rowBg = a(dim(bg, 1.15), 0.60),
      rowBgAlt = a(dim(bg, 1.35), 0.60),
      rowBgSelected = a(spec.selected or dim(acc, 0.4), 0.85),
      rowText = a(spec.body or c(0.89, 0.89, 0.87), 1),
      categoryText = a(acc, 1),
    },
    settings = {
      swatchBorder = off,
      swatchSelected = c(1, 1, 1, 1),
    },
    menu = {
      row = a(spec.muted or c(0.70, 0.72, 0.76), 0.55),
      dot = a(acc, 0.85),
      dotAlt = a(spec.muted or c(0.70, 0.72, 0.76), 0.55),
    },
    hex = {
      item = spec.itemHex or "ffffd100",
      title = spec.itemHex or "ffffd100",
      white = "ffffffff",
    },
  }
end

local EXTRA = {
  ocean = { -- deep blue water, warm sunset amber
    label = "Ocean",
    bg = { 0.04, 0.09, 0.14 },
    accent = { 0.98, 0.72, 0.36 },
    heading = { 1.00, 0.99, 0.96 },
    tint = { 0.08, 0.14, 0.20 },
    bar = { 0.55, 0.72, 0.95 },
    icon = { 0.96, 0.84, 0.66 },
    selected = { 0.36, 0.24, 0.10 },
    itemHex = "fffab85c",
  },
  crimson = { -- dark red, cool mint
    label = "Crimson",
    bg = { 0.12, 0.04, 0.05 },
    accent = { 0.50, 0.94, 0.80 },
    heading = { 0.97, 1.00, 0.99 },
    tint = { 0.18, 0.08, 0.09 },
    bar = { 0.92, 0.50, 0.48 },
    icon = { 0.78, 0.96, 0.90 },
    onBg = { 0.12, 0.22, 0.18 },
    selected = { 0.12, 0.34, 0.28 },
    itemHex = "ff80f0cc",
  },
  forest = { -- deep green, warm coral
    label = "Forest",
    bg = { 0.04, 0.10, 0.06 },
    accent = { 0.98, 0.62, 0.45 },
    heading = { 1.00, 0.98, 0.96 },
    tint = { 0.08, 0.15, 0.10 },
    bar = { 0.55, 0.85, 0.60 },
    icon = { 0.96, 0.82, 0.74 },
    onBg = { 0.22, 0.14, 0.10 },
    selected = { 0.34, 0.16, 0.10 },
    itemHex = "fffa9e73",
  },
  amethyst = { -- dark violet, bright gold
    label = "Amethyst",
    bg = { 0.08, 0.05, 0.13 },
    accent = { 0.98, 0.85, 0.48 },
    heading = { 1.00, 0.99, 0.95 },
    tint = { 0.13, 0.09, 0.20 },
    bar = { 0.68, 0.55, 0.92 },
    icon = { 0.97, 0.90, 0.70 },
    selected = { 0.36, 0.28, 0.10 },
    itemHex = "fffad97a",
  },
  sandstone = { -- warm earth, cool sky cyan
    label = "Sandstone",
    bg = { 0.11, 0.09, 0.06 },
    accent = { 0.45, 0.84, 0.98 },
    heading = { 0.96, 0.99, 1.00 },
    tint = { 0.17, 0.14, 0.10 },
    bar = { 0.92, 0.80, 0.55 },
    icon = { 0.74, 0.90, 0.97 },
    onBg = { 0.12, 0.20, 0.22 },
    selected = { 0.10, 0.30, 0.38 },
    itemHex = "ff73d6fa",
  },
  frost = { -- cold slate, warm rose
    label = "Frost",
    bg = { 0.07, 0.10, 0.13 },
    accent = { 0.98, 0.62, 0.82 },
    heading = { 1.00, 0.98, 0.99 },
    tint = { 0.12, 0.16, 0.20 },
    bar = { 0.75, 0.85, 0.95 },
    icon = { 0.96, 0.82, 0.90 },
    selected = { 0.36, 0.14, 0.26 },
    itemHex = "fffa9ed1",
  },
}
for key, spec in pairs(EXTRA) do
  PALETTES[key] = buildPalette(spec)
end

Theme.palettes = PALETTES
Theme.order = { "charcoal", "midnight", "ocean", "crimson", "forest", "amethyst", "sandstone", "frost" }

local function getPalette(name)
  return PALETTES[name] or PALETTES.charcoal
end

function Theme:Get(name)
  return getPalette(name)
end

Theme._onChange = {}

function Theme:OnChange(fn)
  if fn then
    table.insert(self._onChange, fn)
  end
end

-- Bind a widget's color-setting method to a live token so it recolors on
-- theme changes. Tokens are mutated in place, so the reference stays valid.
function Theme:Bind(obj, method, token, alpha)
  local function apply()
    if not obj or not obj[method] or not token then
      return
    end
    if alpha ~= nil then
      obj[method](obj, token[1], token[2], token[3], alpha)
    else
      obj[method](obj, unpack(token))
    end
  end
  table.insert(self._onChange, apply)
  apply()
end

function Theme:Apply(name)
  local palette = getPalette(name)
  self.current = PALETTES[name] and name or "charcoal"
  self.label = palette.label

  self.panel = applyGroup(self.panel, palette.panel)
  self.text = applyGroup(self.text, palette.text)
  self.accent = ensureColor(self.accent, palette.accent)
  self.check = applyGroup(self.check, palette.check)
  self.control = applyGroup(self.control, palette.control)
  self.picker = applyGroup(self.picker, palette.picker)
  self.settings = applyGroup(self.settings, palette.settings)
  self.menu = applyGroup(self.menu, palette.menu)

  -- one accent color drives borders, chrome text, and controls
  setColor(self.panel.border, { self.accent[1], self.accent[2], self.accent[3], self.panel.border[4] })
  setColor(self.panel.windowBorder, { self.accent[1], self.accent[2], self.accent[3], 0.50 })
  setColor(self.panel.buttonBorder, { self.accent[1], self.accent[2], self.accent[3], 0.50 })
  setColor(self.panel.valueBorder, self.accent)
  setColor(self.check.onFill, self.accent)
  for _, key in ipairs({ "title", "titleBright" }) do
    if self.text[key] then
      setColor(self.text[key], self.accent)
    end
  end
  if self.picker and self.picker.categoryText then
    setColor(self.picker.categoryText, self.accent)
  end
  self.hex = self.hex or {}
  for k, v in pairs(palette.hex) do
    self.hex[k] = v
  end

  if TG.UI and TG.UI.Text and TG.UI.Text.SetItemColor then
    TG.UI.Text:SetItemColor(self.hex.item)
  end
  for _, fn in ipairs(self._onChange) do
    fn(self)
  end
  return self.current
end

function Theme:ApplyFromDB()
  local name = TG.db and TG.db.theme or "charcoal"
  return self:Apply(name)
end

if not Theme.current then
  Theme:Apply("charcoal")
end

return Theme
