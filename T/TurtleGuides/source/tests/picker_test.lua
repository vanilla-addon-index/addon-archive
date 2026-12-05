local env = dofile("tests/env.lua")

local function fresh()
  env.reset()
  return env.load(
    "src/Core.lua",
    "src/core/Util.lua",
    "src/ui/State.lua",
    "src/ui/Icons.lua",
    "src/ui/Text.lua",
    "src/ui/Scrollbar.lua",
    "src/ui/Windows.lua",
    "src/ui/Picker.lua"
  )
end

local function freshWithStepRendering()
  env.reset()
  local TG = env.load(
    "src/Core.lua",
    "src/compat/Runtime.lua",
    "src/core/Util.lua",
    "src/compat/Text.lua",
    "src/ui/State.lua",
    "src/ui/Icons.lua",
    "src/ui/Text.lua",
    "src/ui/Scrollbar.lua",
    "src/ui/Windows.lua",
    "src/ui/Picker.lua"
  )
  TG.db = {}
  TG.IsElementTrackable = function()
    return false
  end
  TG.IsElementDone = function()
    return false
  end
  TG.GetActiveAuxSteps = function()
    return {}
  end
  return TG
end

return {
  test_picker_lists_and_loads_guides = function()
    local TG = fresh()
    TG.GetGuidesForPicker = function()
      return { { name = "Starter", guides = { { key = "human", group = "Alliance", name = "Human 1-10" } } } }
    end
    local loaded, found
    TG.SetGuide = function(_, key)
      loaded = key
    end
    TG.FindMyPlace = function(_, quiet)
      found = quiet
    end
    TG:ShowGuidePicker()
    local picker = TG.UI.State.picker
    env.eq(picker:IsShown(), true)
    env.eq(picker.rows[1]:IsShown(), true)
    env.eq(picker.rows[1].text.value, "Starter (1)")
    env.eq(picker.rows[2].text.value, "Alliance - Human 1-10")
    picker.rows[2].scripts.OnClick()
    env.eq(loaded, "human")
    env.eq(found, true)
    env.eq(picker:IsShown(), false)
  end,

  test_picker_header_collapses_category = function()
    local TG = fresh()
    TG.GetGuidesForPicker = function()
      return { { name = "Starter", guides = { { key = "human", group = "Alliance", name = "Human 1-10" } } } }
    end
    TG:ShowGuidePicker()
    local picker = TG.UI.State.picker
    env.eq(picker.rows[2]:IsShown(), true)
    picker.rows[1].scripts.OnClick()
    env.eq(picker.rows[2]:IsShown(), false)
    env.eq(picker.rows[1].chevron ~= nil, true)
    picker.rows[1].scripts.OnClick()
    env.eq(picker.rows[2]:IsShown(), true)
  end,

  test_picker_grows_rows_for_all_guides = function()
    local TG = fresh()
    local guides = {}
    for i = 1, 40 do
      table.insert(guides, { key = "g" .. i, group = "Alliance", name = "Guide " .. i })
    end
    TG.GetGuidesForPicker = function()
      return { { name = "Speedrun", guides = guides } }
    end
    TG:ShowGuidePicker()
    local picker = TG.UI.State.picker
    env.eq(table.getn(picker.rows) >= 41, true)
    env.eq(picker.rows[41]:IsShown(), true)
    env.eq(picker.rows[41].text.value, "Fast Route - Guide 40")
  end,

  test_picker_steps_page_lists_all_steps = function()
    local TG = freshWithStepRendering()
    TG.currentGuide = {
      key = "redridge",
      name = "19-20 Redridge",
      category = "Speedrun",
      group = "Alliance",
      steps = {},
    }
    for i = 1, 12 do
      TG.currentGuide.steps[i] = { elements = { { t = "text", text = "step " .. i } } }
    end
    TG.currentStepIndex = 3

    TG:ShowMenu("steps")
    local picker = TG.UI.State.picker
    env.eq(picker:IsShown(), true)
    env.eq(picker.stepGuideLabel.value, "Fast Route - 19-20 Redridge")
    env.eq(picker.stepScroll:IsShown(), true)
    env.eq(picker.githubButton:IsShown(), false)
    env.eq(picker.pagePrev:IsShown(), true)
    env.eq(picker.rows[1]:IsShown(), false)
    env.eq(table.getn(picker.stepRows) >= 20, true)
    env.eq(picker.pageLabel.value, "1/2")
    env.eq(picker.stepRows[1].text.value, "Step 1")
    env.eq(picker.stepRows[2].text.value, "step 1")
    env.eq(picker.stepRows[19].text.value, "Step 10")

    picker.pageNext.scripts.OnClick()
    env.eq(picker.pageLabel.value, "2/2")
    env.eq(picker.stepRows[1].text.value, "Step 11")
    env.eq(picker.stepRows[2].text.value, "step 11")
    env.eq(picker.stepRows[5]:IsShown(), false)
  end,

  test_picker_steps_page_only_processes_ten_steps = function()
    local TG = freshWithStepRendering()
    TG.currentGuide = { key = "big", name = "Big guide", steps = {} }
    for i = 1, 25 do
      local count = (i > 10 and i <= 20) and 8 or 1
      local elements = {}
      for j = 1, count do
        elements[j] = { t = "text", text = "step " .. i .. " line " .. j }
      end
      TG.currentGuide.steps[i] = { elements = elements }
    end
    local calls = 0
    local realEntries = TG.UI.Text.entries
    TG.UI.Text.entries = function(self, step)
      calls = calls + 1
      return realEntries(self, step)
    end

    TG:ShowMenu("steps")
    env.eq(calls, 10)
    local picker = TG.UI.State.picker
    local rows = table.getn(picker.stepRows)

    calls = 0
    picker.pageNext.scripts.OnClick()
    env.eq(calls, 10)
    env.eq(table.getn(picker.stepRows), rows)
  end,

  test_picker_steps_tab_returns_to_guides = function()
    local TG = freshWithStepRendering()
    TG.currentGuide = { key = "k", name = "Guide", steps = {} }
    TG.GetGuidesForPicker = function()
      return {}
    end
    TG:ShowMenu("steps")
    local picker = TG.UI.State.picker
    env.eq(picker._view, "steps")
    TG:ShowMenu("guides")
    env.eq(picker._view, "guides")
    env.eq(picker.stepScroll:IsShown(), false)
    env.eq(picker.githubButton:IsShown(), true)
    env.eq(picker.pagePrev:IsShown(), false)
  end,

  test_picker_search_filters_results = function()
    local TG = fresh()
    TG.GetGuidesForPicker = function()
      return { { name = "Starter", guides = { { key = "human", group = "Alliance", name = "Human 1-10" } } } }
    end
    TG:ShowGuidePicker()
    local picker = TG.UI.State.picker
    picker.search:SetText("does not match")
    TG:RefreshGuidePicker()
    env.eq(picker.rows[1]:IsShown(), false)
    env.eq(string.find(picker.placeholder.value or "", "Search", 1, true) ~= nil, false)
  end,
}
