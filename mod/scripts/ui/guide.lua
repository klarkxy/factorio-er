-- Native handbook. All view state lives on the player's frame, including
-- while a save is being restored. No GUI references or closures in storage.
local M = {}
local BUTTON, WINDOW = "er_guide_button", "er_guide_window"
local CLOSE, LINK = "er_guide_close", "er_guide_link_"
local BOOK = "item/blueprint-book"
local GOLD = { 1, 0.83, 0.52 }
local BLUE = { 0.57, 0.86, 1 }
local GREEN = { 0.65, 0.91, 0.55 }
local pages, by_id = {}, {}
local tabs = { home = true, route = true, branches = true, records = true, archive = true }
local milestones, force_records

local function tr(key, ...)
  return { "er-guide." .. key, ... }
end

local function icon(sprite)
  return "[img=" .. sprite .. "]"
end

-- Extensions provide {id, sprite, title, diagram, build, check, technology?}.
-- The four text fields accept LocalisedStrings. Registration is load-time only.
function M.register_page(page)
  assert(type(page.id) == "string" and page.id:match("^[%w_-]+$")
    and not by_id[page.id] and not tabs[page.id],
    "Missing, duplicate or reserved ER guide page id")
  assert(page.sprite and page.title and page.diagram and page.build and page.check,
    "Incomplete ER guide page: " .. page.id)
  pages[#pages + 1] = page
  by_id[page.id] = page
end

local function topic(id, item, technology)
  M.register_page{
    id = id, sprite = "item/" .. item, technology = technology,
    title = tr(id), diagram = tr(id .. "-diagram"),
    build = tr(id .. "-build"), check = tr(id .. "-check")
  }
end

-- One possible order for the launch prerequisites. Alternative power sources
-- and specialist workshops stay browsable without holding the home page back.
local route, main = {}, {}
local function step(id, item, technology)
  topic(id, item, technology)
  route[#route + 1] = id
  main[id] = true
end

step("mechanical", "er-windmill", "er-practice-thermal")
step("research", "er-research-center", "er-continuous-logistics")
step("transmission", "er-gearbox", "er-mechanical-transmission")
step("steam", "er-heat-boiler", "er-steam-engineering")
step("precision", "er-precision-lathe", "er-precision-machining")
step("beneficiation", "er-crusher-screener", "er-mineral-beneficiation")
step("pneumatic", "er-blower", "er-forced-airflow")
step("thermal", "er-central-smelter", "er-alloy-smelting")
step("material", "er-card-material", "er-practice-material")
step("fluid", "er-card-fluid", "er-practice-fluid")
step("handling", "storage-tank", "er-fluid-handling")
step("power", "er-generator", "er-electrification")
step("electrical", "er-card-electrical", "er-practice-electrical")
step("distribution", "big-electric-pole", "er-electric-distribution")
step("chemistry", "er-distillation-stage", "er-distillation-processing")
step("chemical", "er-card-chemical", "er-practice-chemical")
step("catalysis", "plastic-bar", "er-catalytic-chemistry")
step("electrochemistry", "battery", "er-electrochemistry")
step("electronics", "processing-unit", "er-industrial-electronics")
step("structures", "er-rocket-assembly-bay", "er-aerospace-structures")
step("propellant", "er-propellant-umbilical", "er-rocket-propulsion")
step("endgame", "er-launch-pad", "er-launch-complex")

topic("data", "er-card-mechanical")
topic("drive", "er-mechanical-assembler", "er-electrification")
topic("relay", "er-card-electrical", "er-launch-complex")
topic("water", "er-waterwheel", "er-water-power")
topic("ducts", "er-cooling-fin", "er-forced-airflow")
topic("metallurgy", "er-blast-furnace", "er-continuous-metallurgy")
topic("casting", "er-casting-machine", "er-continuous-metallurgy")
topic("recovery", "er-waste-heat-recoverer", "er-thermal-recovery")
topic("cryogenics", "er-heat-exchanger", "er-fluid-handling")
topic("coolant", "chemical-plant", "er-cryogenic-engineering")
topic("ventilation", "er-cooling-tower", "er-cryogenic-engineering")
topic("cooling", "er-heat-pump", "er-cryogenic-engineering")
topic("fission", "er-fission-reactor", "er-nuclear-fission")
topic("fusion", "er-fusion-reactor", "er-nuclear-fusion")
topic("bioreactor", "er-bioreactor", "er-industrial-biotech")
topic("optics", "er-laser-emitter", "er-industrial-optics")
topic("electromagnetism", "er-magnetic-sorter", "er-electrochemistry")
topic("superconductivity", "er-superconducting-coil", "er-superconductivity")
topic("highenergy", "er-particle-injector", "er-particle-acceleration")
topic("ring", "er-bending-magnet", "er-particle-acceleration")
topic("telemetry", "er-orbital-telemetry", "er-launch-complex")

function M.bind(entries, read_records)
  milestones, force_records = entries, read_records
  for _, entry in ipairs(entries) do
    assert(by_id[entry.page], "Unknown ER guide page: " .. entry.page)
  end
end

local function researched(force, name)
  if not name then return true end
  local tech = force.technologies[name]
  return tech and tech.researched or false
end

-- Use the force's actual card costs, including the game's research multiplier.
-- A practice technology is completed at the factory, without a lab order.
local function guidance(force, page)
  local tech = force.technologies[page.technology]
  if not tech then return tr("check-tree") end
  if tech.researched then
    return tr(script.active_mods["space-age"] and "launch-space" or "launch-base")
  end
  local cards = {}
  for _, ingredient in pairs(tech.research_unit_ingredients or {}) do
    cards[#cards + 1] = icon("item/" .. ingredient.name)
  end
  if #cards == 0 then return tr("practice", tech.localised_name) end
  return tr("study", tech.localised_name, table.concat(cards, " "), tech.research_unit_count)
end

local function snapshot(player)
  local force = player.force
  local records = force_records(force) or {}
  local state = { ready = {}, done = {}, count = 0, hidden = 0, stage = #route }
  local signature = { force.name }
  for _, page in ipairs(pages) do
    if researched(force, page.technology) then
      state.ready[page.id] = true
      signature[#signature + 1] = page.id
    end
  end
  for position, id in ipairs(route) do
    if not state.ready[id] and not state.ready.endgame then
      state.stage = position
      break
    end
  end
  for _, entry in ipairs(milestones) do
    if records[entry.id] ~= nil then
      state.count = state.count + 1
      state.done[entry.page] = true
      signature[#signature + 1] = entry.id
    elseif not state.ready[entry.page] then
      state.hidden = state.hidden + 1
    elseif not main[entry.page] then
      -- Prefer a recently reached domain, keeping melting before casting.
      if not state.optional or by_id[entry.page].technology ~= by_id[state.optional.page].technology then
        state.optional = entry
      end
    end
  end
  state.won = records.first_rocket_launch ~= nil
  state.signature = table.concat(signature, "|")
  return state
end

local function dimensions(player)
  local res, scale = player.display_resolution, player.display_scale
  local w = math.min(760, math.max(300, math.floor(res.width / scale) - 32))
  local h = math.min(524, math.max(224, math.floor(res.height / scale) - 44))
  local nav = w < 570 and 56 or 186
  return { w = w, h = h, nav = nav, body = w - nav - 24, height = h - 48 }
end

local function label(parent, caption, width, font, color)
  local el = parent.add{ type = "label", caption = caption }
  el.style.single_line = false
  el.style.width = width
  if font then el.style.font = font end
  if color then el.style.font_color = color end
  return el
end

local function scroll(parent, name, width, height)
  local pane = parent.add{
    type = "scroll-pane", name = name, style = "naked_scroll_pane",
    horizontal_scroll_policy = "never", vertical_scroll_policy = "auto"
  }
  pane.style.width = width
  pane.style.height = height
  return pane
end

local function link(parent, id, caption, width, selected, tooltip)
  local button = parent.add{
    type = "button", style = "list_box_item", name = LINK .. id,
    caption = caption, tooltip = tooltip
  }
  button.style.width = width
  button.style.height = 31
  button.style.left_padding = 6
  button.toggled = selected
  return button
end

local function navigation(parent, dims, state, view)
  local rail = parent.add{ type = "frame", direction = "vertical", style = "inside_deep_frame" }
  rail.style.width = dims.nav
  rail.style.height = dims.height
  rail.style.padding = 4
  local side = rail.add{ type = "flow", direction = "vertical" }
  side.style.vertical_spacing = 2
  local width, compact = dims.nav - 8, dims.nav < 100
  local function entry(target, id, name, sprite, size)
    local caption = compact and icon(sprite) or { "", icon(sprite), "  ", name }
    local active = view.page == id or (id == "records" and view.page == "archive")
    return link(target, id, caption, size, active, name)
  end
  entry(side, "home", tr("home"), BOOK, width)
  entry(side, "route", tr("route"), "item/transport-belt", width)
  entry(side, "branches", tr("branches"), "item/splitter", width)
  entry(side, "records", tr("records", state.count, #milestones), "item/blueprint", width)
  side.add{ type = "line" }
  local list = scroll(side, "er_guide_topics", width, dims.height - 150)
  local selected
  for _, page in ipairs(pages) do
    if state.ready[page.id] or state.done[page.id] or view.page == page.id
      or page.id == route[state.stage] or page.id == "research" or page.id == "mechanical" then
      local button = entry(list, page.id, page.title, page.sprite, width - 14)
      if page.id == view.page then selected = button end
    end
  end
  if selected then list.scroll_to_element(selected) end
end

local function milestone_key(prefix, entry)
  return { "er-milestone." .. prefix .. "-" .. entry.id }
end

local function draw_records(body, width, state, reveal)
  label(body, tr("record-title", state.count, #milestones), width, "default-large-bold", GOLD)
  local meter = body.add{ type = "progressbar", value = state.count / #milestones }
  meter.style.width = width
  label(body, tr("record-hint"), width)
  if state.hidden > 0 then
    local id = reveal and "records" or "archive"
    local caption = reveal and tr("conceal") or tr("reveal", state.hidden)
    link(body, id, caption, width, false, caption)
  end
  for _, entry in ipairs(milestones) do
    local page = by_id[entry.page]
    local done = state.done[page.id]
    if done or state.ready[page.id] or reveal then
      local status = done and "done" or (state.ready[page.id] and "ready" or "locked")
      local caption = { "", icon(page.sprite), "  ", tr(status), "   ", milestone_key("title", entry) }
      local tip = { "", milestone_key("title", entry), "\n", milestone_key("desc", entry) }
      local row = link(body, page.id, caption, width, false, tip)
      if done then row.style.font_color = GREEN end
    end
  end
end

local function section(body, width, heading, content, color)
  local box = body.add{ type = "flow", direction = "vertical" }
  box.style.vertical_spacing = 1
  label(box, heading, width, "default-bold", color)
  label(box, content, width)
end

local function draw_example(body, width, page)
  local strip = body.add{ type = "frame", direction = "vertical", style = "deep_frame_in_shallow_frame" }
  strip.style.width = width
  strip.style.padding = 10
  local diagram = label(strip, page.diagram, width - 20, "default-bold")
  diagram.style.horizontal_align = "center"
  section(body, width, tr("build"), page.build, BLUE)
  section(body, width, tr("check"), page.check, GOLD)
end

local function draw_index(body, width, state, branches)
  local heading = branches and "branches" or "route"
  label(body, tr(heading), width, "default-large-bold", GOLD)
  label(body, tr(heading .. "-hint"), width)
  if branches and state.optional then
    label(body, tr("optional", milestone_key("desc", state.optional)), width, "default-semibold", BLUE)
  end
  local function index_row(page)
    local status = "locked"
    if page.id == "endgame" and state.won then
      status = "passed"
    elseif state.ready[page.id] then
      status = "available"
    elseif not branches and page.id == route[state.stage] and not state.won then
      status = "upcoming"
    end
    local caption = { "", icon(page.sprite), "  ", page.title }
    local tip = { "", page.title, "\n", page.build }
    local row = body.add{ type = "flow", direction = "horizontal" }
    row.style.vertical_align = "center"
    row.style.horizontal_spacing = 4
    local status_width = math.min(105, math.floor(width * 0.34))
    link(row, page.id, caption, width - status_width - 4, false, tip)
    local tint = (status == "available" or status == "passed") and GREEN or (status == "upcoming" and GOLD or nil)
    label(row, tr(status), status_width, "default-semibold", tint)
  end
  if branches then
    for _, page in ipairs(pages) do
      if not main[page.id] then index_row(page) end
    end
  else
    for _, id in ipairs(route) do index_row(by_id[id]) end
  end
end

local function related(body, width, state, id)
  local page = by_id[id]
  if state.ready[id] then
    local caption = tr("also", icon(page.sprite), page.title)
    link(body, id, caption, width, false, page.build)
  end
end

local function draw_home(body, width, state, force)
  if state.won then
    label(body, tr("complete"), width, "default-large-bold", GREEN)
    label(body, tr(script.active_mods["space-age"] and "after-space" or "after"), width)
    related(body, width, state, "telemetry")
    if state.optional then
      local entry = state.optional
      local page = by_id[entry.page]
      label(body, tr("optional", milestone_key("desc", entry)), width, "default-semibold", BLUE)
      draw_example(body, width, page)
    else
      link(body, "branches", tr("branches"), width, false)
    end
    return
  end
  local page = by_id[route[state.stage]]
  label(body, tr("step", state.stage, #route, icon(page.sprite), page.title),
    width, "default-large-bold", GOLD)
  label(body, guidance(force, page), width, "default-semibold")
  draw_example(body, width, page)
  if page.id == "research" or page.id == "steam" then related(body, width, state, "data") end
  if page.id == "endgame" then related(body, width, state, "telemetry") end
end

local function draw(player, frame, id, state, dims)
  local view = { page = id, signature = state.signature, w = dims.w, h = dims.h }
  frame.tags = view
  frame.style.width = dims.w
  frame.style.height = dims.h
  local contents = frame.er_guide_contents
  contents.clear()
  contents.style.horizontal_spacing = 8
  navigation(contents, dims, state, view)
  local inset = contents.add{ type = "frame", direction = "vertical", style = "inside_shallow_frame" }
  inset.style.width = dims.body
  inset.style.height = dims.height
  inset.style.padding = 12
  local pane = scroll(inset, "er_guide_body", dims.body - 24, dims.height - 24)
  local body = pane.add{ type = "flow", direction = "vertical" }
  local width = dims.body - 42
  body.style.vertical_spacing = 8
  if id == "home" then
    draw_home(body, width, state, player.force)
  elseif id == "records" or id == "archive" then
    draw_records(body, width, state, id == "archive")
  elseif id == "route" or id == "branches" then
    draw_index(body, width, state, id == "branches")
  else
    local page = by_id[id]
    label(body, { "", icon(page.sprite), "  ", page.title }, width, "default-large-bold", GOLD)
    local tech = page.technology and player.force.technologies[page.technology]
    if main[id] and (not state.ready[id] or (id == "endgame" and not state.won)) then
      label(body, guidance(player.force, page), width, "default-semibold")
    elseif tech and not tech.researched then
      label(body, tr("preview", { "?", tech.localised_name, page.title }), width)
    end
    draw_example(body, width, page)
    if id == "research" or id == "steam" or id == "precision" then related(body, width, state, "data") end
    if id == "cooling" or id == "superconductivity" then related(body, width, state, "coolant") end
    if id == "endgame" then related(body, width, state, "telemetry") end
    for _, entry in ipairs(milestones) do
      if entry.page == id then
        body.add{ type = "line" }
        local done = state.done[id]
        section(body, width, tr(done and "recorded" or "try", milestone_key("title", entry)),
          milestone_key("desc", entry), done and GREEN or BLUE)
      end
    end
  end
end

local function create_frame(player)
  local frame = player.gui.screen.add{ type = "frame", name = WINDOW, direction = "vertical" }
  local title = frame.add{ type = "flow", direction = "horizontal" }
  title.style.vertical_align = "center"
  title.style.horizontally_stretchable = true
  title.drag_target = frame
  title.add{ type = "label", style = "frame_title", caption = tr("title"), ignored_by_interaction = true }
  local handle = title.add{ type = "empty-widget", style = "draggable_space_header" }
  handle.style.height = 24
  handle.style.horizontally_stretchable = true
  handle.drag_target = frame
  title.add{
    type = "sprite-button", name = CLOSE, sprite = "utility/close",
    style = "frame_action_button", tooltip = tr("close")
  }
  frame.add{ type = "flow", direction = "horizontal", name = "er_guide_contents" }
  return frame
end

local function close(player)
  local frame = player.gui.screen[WINDOW]
  if frame then frame.destroy() end
  local button = player.gui.top[BUTTON]
  if button then button.toggled = false end
end

local function show(player, id)
  if not tabs[id] and not by_id[id] then id = "home" end
  local frame = player.gui.screen[WINDOW]
  local fresh = not frame
  if fresh then frame = create_frame(player) end
  draw(player, frame, id, snapshot(player), dimensions(player))
  if fresh then frame.force_auto_center() end
  if player.opened ~= frame then player.opened = frame end
  local button = player.gui.top[BUTTON]
  if button then button.toggled = true end
end

function M.attach(player, rebuild)
  if not (player and player.valid) then return end
  local button = player.gui.top[BUTTON]
  if not button then
    button = player.gui.top.add{
      type = "sprite-button", name = BUTTON, style = "mod_gui_button",
      sprite = BOOK, tooltip = tr("tooltip")
    }
  end
  local frame = player.gui.screen[WINDOW]
  if frame and player.opened == frame then
    local page = frame.tags.page
    if rebuild then close(player) end
    show(player, page)
  else
    close(player)
  end
end

function M.open(player_index, page_id)
  local player = game.get_player(player_index)
  if not (player and player.valid) then return false end
  if not player.gui.top[BUTTON] then M.attach(player) end
  show(player, page_id or "home")
  return true
end

function M.on_player_available(event)
  M.attach(game.get_player(event.player_index))
end

function M.on_player_removed(event)
  -- Factorio normally destroys the player's GUI before this event.
  local player = game.get_player(event.player_index)
  if player and player.valid then
    close(player)
    local button = player.gui.top[BUTTON]
    if button then button.destroy() end
  end
end

function M.on_gui_click(event)
  local el = event.element
  if not (el and el.valid) then return end
  local name = el.name
  if name ~= BUTTON and name ~= CLOSE and name:sub(1, #LINK) ~= LINK then return end
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  local frame = player.gui.screen[WINDOW]
  if el == player.gui.top[BUTTON] then
    if frame then close(player) else show(player, "home") end
    return
  end
  if not frame then return end
  local parent = el.parent
  while parent and parent ~= frame do parent = parent.parent end
  if not parent then return end
  if name == CLOSE then close(player) else show(player, name:sub(#LINK + 1)) end
end

function M.on_gui_closed(event)
  local el = event.element
  if not (el and el.valid and el.name == WINDOW) then return end
  local player = game.get_player(event.player_index)
  if player and player.valid and player.gui.screen[WINDOW] == el then close(player) end
end

function M.refresh(player)
  if not (player and player.valid) then return end
  if not player.gui.top[BUTTON] then M.attach(player) end
  local frame = player.gui.screen[WINDOW]
  if not frame then return end
  if player.opened ~= frame then close(player) return end
  local view, dims, state = frame.tags, dimensions(player), snapshot(player)
  local resize = dims.w ~= view.w or dims.h ~= view.h
  if resize or state.signature ~= view.signature then
    local id = view.page
    if not tabs[id] and not by_id[id] then id = "home" end
    draw(player, frame, id, state, dims)
    if resize then frame.force_auto_center() end
  end
end

return M
