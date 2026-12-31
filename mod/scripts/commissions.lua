-- Optional, force-wide engineering tenders. Statistics are read-only. No items,
-- production effects, technologies or global modifiers are written by this module.
local M, bus = {}, nil
local TOP, WINDOW = "er_comm_button", "er_comm_window"
local GOLD, BLUE, GREEN = { 1, 0.83, 0.52 }, { 0.57, 0.86, 1 }, { 0.65, 0.91, 0.55 }
local BASE = "er-electrification"
local topics, by_id = {}, {}
local function tr(key, ...) return { "er-commissions." .. key, ... } end

-- Each quantity is one share. A bid alternates the balance before the final peak.
local function topic(id, technology, sprite, guide, a, count_a, b, count_b)
  local row = {
    id = id, title = tr("name-" .. id), technology = technology, guide = guide,
    icon = "[img=item/" .. sprite .. "]", a = a, b = b, count_a = count_a, count_b = count_b
  }
  topics[#topics + 1] = row
  by_id[id] = row
end

topic("drive", BASE, "er-mechanical-assembler", "drive",
  "iron-gear-wheel", 24, "pipe", 12)
topic("grid", BASE, "er-generator", "power",
  "electronic-circuit", 40, "copper-cable", 120)
topic("air", "er-cryogenic-engineering", "er-cooling-tower", "ventilation",
  "stone-brick", 24, "steel-plate", 6)
topic("foundry", "er-continuous-metallurgy", "er-casting-machine", "casting",
  "er-molten-iron", 250, "iron-gear-wheel", 12)
topic("reflux", "er-distillation-processing", "er-distillation-stage", "chemistry",
  "light-oil", 100, "petroleum-gas", 150)
topic("bench", "er-precision-machining", "er-precision-frame", "data",
  "er-precision-frame", 2, "er-card-mechanical", 2)
topic("recovery", "er-thermal-recovery", "er-waste-heat-recoverer", "recovery",
  "iron-plate", 60, "steel-plate", 10)
topic("cold", "er-cryogenic-engineering", "er-heat-pump", "cooling",
  "steam", 240, "plastic-bar", 12)
topic("light", "er-industrial-optics", "er-optical-processor", "optics",
  "advanced-circuit", 12, "er-card-optical", 2)
topic("field", "er-electrochemistry", "er-magnetic-sorter", "electromagnetism",
  "er-superconducting-wire", 6, "copper-plate", 24)
topic("beam", "er-particle-acceleration", "er-particle-target", "highenergy",
  "er-high-energy-matrix", 2, "er-card-electrical", 4)
topic("orbit", "er-superconductivity", "er-bending-magnet", "ring",
  "er-high-energy-matrix", 4, "er-superconducting-wire", 12)
topic("expo", "er-launch-complex", "er-research-center", "relay",
  "er-precision-frame", 12, "er-card-electrical", 8)

local TECH_FALLBACK = {
  ["er-industrial-ventilation"] = "er-cryogenic-engineering",
  ["er-reflux-chemistry"]       = "er-distillation-processing",
  ["er-precision-engineering"]  = "er-precision-machining",
  ["er-cryogenics"]             = "er-cryogenic-engineering",
  ["er-electromagnetism"]       = "er-electrochemistry",
  ["er-ground-joint-trial"]     = "er-launch-complex"
}

local function studied(force, name)
  local tech = force.technologies[name]
  if tech and tech.researched then return true end
  local alt = TECH_FALLBACK[name]
  local alt_tech = alt and force.technologies[alt]
  return alt_tech ~= nil and alt_tech.researched
end

local function available(force, row)
  if not row or not studied(force, row.technology) then return false end
  if row.id == "expo" then
    return bus.modules.milestones.is_unlocked(force, "first_rocket_launch")
      or bus.modules.milestones.is_unlocked(force, "first_joint_trial_victory")
      or (force.rockets_launched or 0) > 0
  elseif row.id == "orbit" then
    return studied(force, "er-particle-acceleration")
  elseif row.id == "air" then
    return game.map_settings.pollution.enabled
  end
  return true
end

local function state()
  local er = bus.storage.get()
  er.commissions = er.commissions or { teams = {}, players = {} }
  return er.commissions
end

local function team_for(force)
  local teams = state().teams
  local team = teams[force.name]
  if not team then
    team = { records = {}, revision = 0 }
    teams[force.name] = team
  end
  return team
end

local function watches(player)
  local players = state().players
  local pref = players[player.index]
  if not pref or pref.force ~= player.force.name then
    pref = { force = player.force.name, pins = {} }
    players[player.index] = pref
  end
  return pref.pins
end

local function mastery(team)
  local points = 0
  for _, record in pairs(team.records) do points = points + record.level end
  return points
end

local function slots(points)
  return points >= 16 and 3 or points >= 6 and 2 or 1
end

local function reserve(points)
  return points >= 24 and 50 or points >= 4 and 25 or 0
end

local function offer(team, id)
  local record = team.records[id]
  return record and record.level + 1 or 1
end

local function targets(row, grade, batch)
  local n = grade - 1
  local scale = 1 + 0.22 * n + 0.01 * n * n
  local a, b = math.ceil(row.count_a * scale), math.ceil(row.count_b * scale)
  return a * (batch == 2 and 1 or 2), b * (batch == 1 and 1 or 2)
end

local function item_icon(name)
  return "[img=" .. (prototypes.fluid[name] and "fluid/" or "item/") .. name .. "]"
end

local function item_name(name)
  return (prototypes.fluid[name] or prototypes.item[name]).localised_name
end

-- Include the uncommitted tick at both ends so a click cannot claim pre-bid
-- production. A string ID alone would omit higher-quality items.
local function produced(force, surface, name)
  if prototypes.fluid[name] then
    local stats = force.get_fluid_production_statistics(surface)
    return stats.get_input_count(name) + stats.get_current_input_sample(name)
  end
  local stats = force.get_item_production_statistics(surface)
  local total = 0
  for quality in pairs(prototypes.quality) do
    if quality ~= "quality-unknown" then
      local key = { name = name, quality = quality }
      total = total + stats.get_input_count(key) + stats.get_current_input_sample(key)
    end
  end
  return total
end

local function totals(force, surface, row)
  return produced(force, surface, row.a), produced(force, surface, row.b)
end

local function local_entity(rec, force, surface)
  local ent = rec and rec.entity
  if ent and ent.valid and ent.force == force and ent.surface_index == surface.index then return ent end
end

-- Poll only the signed workshop, and stop inspecting it after a positive
-- reading for this batch. Never scan the map or keep references to machines.
local function shaft_running(mech, force, surface, test)
  for _, net in pairs(mech.networks) do
    if net.surface_index == surface.index and net.active_count >= (test and 1 or 2) then
      local count = 0
      for _, unit in ipairs(net.consumers) do
        local work = mech.machine_state[unit]
        local ent = work and work.active and local_entity(mech.nodes[unit], force, surface)
        if ent and ent.status == defines.entity_status.working then
          if test then
            if ent.name == "er-mechanical-assembler" or ent.name == "er-precision-lathe" then
              local recipe = ent.get_recipe()
              if recipe and (recipe.name == "er-card-mechanical" or recipe.name == "er-card-mechanical-precision") then
                return true
              end
            end
          elseif ent.name == "er-mechanical-assembler" then
            count = count + 1
            if count >= 2 then return true end
          end
        end
      end
    end
  end
  return false
end

local function washing(job, er, force, surface)
  local cleaned = {}
  local seen = false
  for unit, rec in pairs(er.defense and er.defense.towers or {}) do
    if local_entity(rec, force, surface) then
      cleaned[unit] = rec.total or 0
      if job.cleaned and job.cleaned[unit] and cleaned[unit] > job.cleaned[unit] then seen = true end
    end
  end
  job.cleaned = cleaned
  return seen
end

local final_checks = { "grid", "field", "beam" }
local function check_id(id, batch)
  return id == "expo" and final_checks[batch] or id
end

local function operating(job, force, surface)
  local er = bus.storage.get()
  local id = check_id(job.id, job.batch)
  if id == "drive" or id == "bench" then
    return shaft_running(er.mechanical, force, surface, id == "bench")
  elseif id == "air" then
    return washing(job, er, force, surface)
  end
  local buckets = {
    grid = er.power.generators, foundry = er.metallurgy.casters, reflux = er.chemistry.stages,
    recovery = er.thermal.recoverers, cold = er.cryogenics.pumps, light = er.optics.receivers,
    field = er.em.machines, beam = er.highenergy.targets, orbit = er.highenergy.targets
  }
  for _, rec in pairs(buckets[id]) do
    local e = local_entity(rec, force, surface)
    if e then
      if id == "grid" and (rec.last_prod_w or 0) >= 50000 then return true end
      if id == "recovery" and (rec.last_recovered_w or 0) > 0 then return true end
      if e.status == defines.entity_status.working then
        if id == "foundry" then return true end
        if id == "reflux" and rec.has_reflux then return true end
        if id == "cold" and rec.active then return true end
        if id == "light" and e.name == "er-optical-processor" and (rec.watts or 0) >= 500000 then return true end
        if id == "field" and e.name == "er-magnetic-sorter" and (rec.field_tesla or 0) >= 2 then return true end
        if (id == "beam" or id == "orbit") and (rec.beam_mev or 0) >= 150 and (rec.current or 0) > 0
          and (id ~= "orbit" or rec.ring_id) then return true end
      end
    end
  end
  return false
end

local function baseline(job, force, surface, tick)
  job.last_a, job.last_b = totals(force, surface, by_id[job.id])
  job.last_tick = tick
  job.cleaned = nil
  if job.id == "air" then washing(job, bus.storage.get(), force, surface) end
end

local function reset_batch(job, batch, a, b)
  job.batch, job.a, job.b = batch, a or 0, b or 0
  job.elapsed, job.seen = 0, false
  job.need_a, job.need_b = targets(by_id[job.id], job.grade, batch)
end

local function valid_site(surface, row)
  if row.id ~= "air" then return true end
  local pollutant = surface.pollutant_type
  return pollutant and pollutant.name == "pollution"
end

local function start(player, team, row, grade, mode)
  if team.job or not available(player.force, row) or grade < 1 or grade > offer(team, row.id) then return end
  local points = mastery(team)
  local rush, strict = mode == "rush", mode == "strict"
  if not valid_site(player.surface, row) or (strict and points < 4) then return end
  local job = {
    id = row.id, grade = grade, rush = rush, strict = strict, owner = player.index,
    ticket = team.revision + 1,
    surface = player.surface.index, limit = rush and 1800 or 3600, carry = strict and 0 or reserve(points),
    total = 0, restarts = 0
  }
  reset_batch(job, 1)
  baseline(job, player.force, player.surface, game.tick)
  team.job = job
  team.revision = team.revision + 1
end

local function can_cancel(player, job)
  local owner = job.owner and game.get_player(job.owner)
  return player.admin or player.index == job.owner or not owner or not owner.connected or owner.force ~= player.force
end

local function finish(force, team, job)
  local score = job.grade + (job.strict and 2 or job.rush and 1 or 0)
  local record = team.records[job.id]
  local seconds = math.ceil(job.total / 60)
  if not record or score > record.level or (score == record.level and seconds < record.time) then
    record = { level = score, time = seconds }
    team.records[job.id] = record
  end
  team.job = nil
  team.last = job.id
  force.print(tr("delivered", by_id[job.id].title, seconds, record.level, mastery(team)))
end

local function ceiling(target)
  return math.floor(target * 1.25)
end

local function goal(job, need)
  if job.strict then return tr("band", need, ceiling(need)) end
  return need
end

local function advance(team, force, tick)
  local job = team.job
  if not job then return end
  local surface = game.surfaces[job.surface]
  local row = by_id[job.id]
  if not surface or not studied(force, BASE) or not available(force, row) or not valid_site(surface, row) then
    team.job = nil
    team.revision = team.revision + 1
    force.print(tr("withdrawn"))
    return
  end
  if #force.connected_players == 0 then
    job.last_tick = nil
    return
  end
  if not job.last_tick then
    baseline(job, force, surface, tick)
    return
  end
  local dt = tick - job.last_tick
  if dt <= 0 then return end
  job.total, job.elapsed = job.total + dt, job.elapsed + dt
  local a, b = totals(force, surface, row)
  -- A cleared statistics graph is a new baseline, never negative production.
  job.a = job.a + math.max(0, a - job.last_a)
  job.b = job.b + math.max(0, b - job.last_b)
  job.last_a, job.last_b, job.last_tick = a, b, tick
  job.seen = job.seen or operating(job, force, surface)

  local over = job.strict and (job.a > ceiling(job.need_a) or job.b > ceiling(job.need_b))
  if not over and job.elapsed <= job.limit and job.seen and job.a >= job.need_a and job.b >= job.need_b then
    job.warning = nil
    if job.batch == 3 then
      finish(force, team, job)
    else
      local extra_a, extra_b = job.a - job.need_a, job.b - job.need_b
      reset_batch(job, job.batch + 1)
      job.a = math.floor(math.min(extra_a, job.need_a * job.carry / 100))
      job.b = math.floor(math.min(extra_b, job.need_b * job.carry / 100))
    end
  elseif over or job.elapsed >= job.limit then
    if over then
      job.warning = tr("excess", item_icon(job.a > ceiling(job.need_a) and row.a or row.b))
    else
      job.warning = tr(job.seen and "short" or "unverified")
    end
    job.restarts = job.restarts + 1
    reset_batch(job, job.rush and 1 or job.batch)
  else
    return
  end
  team.revision = team.revision + 1
end

-- Opt-in personal gauges. One rolling minute, sampled every five seconds.
-- Keep only the two counter readings and tick per sample, not statistics handles.
local function sample(pin, force, tick)
  local surface = game.surfaces[pin.surface]
  local row = by_id[pin.id]
  if not surface or not row then return false end
  local q = pin.history
  local last = q[#q]
  if last and tick - last.tick < 300 then return true end
  local a, b = totals(force, surface, row)
  if last and (tick - last.tick > 360 or a < last.a or b < last.b) then
    q = {}
    pin.history = q
  end
  q[#q + 1] = { tick = tick, a = a, b = b }
  if #q > 13 then table.remove(q, 1) end
  return true
end

local function pinned(pins, id)
  for i, pin in ipairs(pins) do
    if pin.id == id then return i end
  end
end

local function toggle_pin(player, team, row)
  local pins = watches(player)
  local idx = pinned(pins, row.id)
  if idx then
    table.remove(pins, idx)
  elseif team.records[row.id] and #pins < slots(mastery(team)) then
    local pin = { id = row.id, surface = player.surface.index, history = {} }
    sample(pin, player.force, game.tick)
    pins[#pins + 1] = pin
  end
end

local function gauge(pin)
  local row, q = by_id[pin.id], pin.history
  local first, last = q[1], q[#q]
  local surface = game.surfaces[pin.surface]
  if not surface or not last then return tr("sampling") end
  return tr("gauge", row.title, surface.name, math.floor((last.tick - first.tick) / 60),
    item_icon(row.a), math.floor(last.a - first.a), item_icon(row.b), math.floor(last.b - first.b))
end

local function seconds_left(job)
  return math.max(0, math.ceil((job.limit - job.elapsed) / 60))
end

local function progress(job)
  local row = by_id[job.id]
  return tr("progress", row.title, job.batch, seconds_left(job),
    item_icon(row.a), math.floor(job.a), goal(job, job.need_a),
    item_icon(row.b), math.floor(job.b), goal(job, job.need_b))
end

local function tooltip(team, pins)
  local result = { "", tr("title"), "\n", team.job and progress(team.job) or tr("idle") }
  if team.job and team.job.warning then
    result[#result + 1] = { "", "\n", team.job.warning }
  end
  if team.job and not team.job.seen then
    result[#result + 1] = { "", "\n", tr("check-" .. check_id(team.job.id, team.job.batch)) }
  end
  for _, pin in ipairs(pins) do result[#result + 1] = { "", "\n", gauge(pin) } end
  return result
end

local function dimensions(p)
  local w = math.min(766, math.max(304, math.floor(p.display_resolution.width / p.display_scale) - 32))
  local h = math.min(544, math.max(232, math.floor(p.display_resolution.height / p.display_scale) - 44))
  local rail = w < 595 and 58 or 186
  return { width = w, height = h, rail = rail, inner = h - 48, body = w - rail - 24 }
end

local function label(parent, text, width, font, color, name)
  local el = parent.add{ type = "label", caption = text, name = name }
  el.style.width = width
  el.style.single_line = false
  if font then el.style.font = font end
  if color then el.style.font_color = color end
  return el
end

local function button(parent, id, text, width, hint, style)
  local el = parent.add{ type = "button", name = "er_comm_" .. id,
    style = style or "button", caption = text, tooltip = hint }
  el.style.width = width
  el.style.height = 30
  el.style.left_padding, el.style.right_padding = 5, 5
  return el
end

local function pane(parent, name, width, height)
  local box = parent.add{
    type = "scroll-pane", name = name, style = "naked_scroll_pane",
    horizontal_scroll_policy = "never", vertical_scroll_policy = "auto"
  }
  box.style.width, box.style.height = width, height
  return box
end

local function stack(parent, width, spacing)
  local flow = parent.add{ type = "flow", direction = "vertical" }
  flow.style.width = width
  flow.style.vertical_spacing = spacing
  return flow
end

local function row_flow(parent, name)
  local line = parent.add{ type = "flow", name = name, direction = "horizontal" }
  line.style.horizontal_spacing = 4
  line.style.vertical_align = "center"
  return line
end

local function create_window(p)
  local frame = p.gui.screen.add{ type = "frame", name = WINDOW, direction = "vertical" }
  local head = row_flow(frame)
  head.style.horizontally_stretchable = true
  head.drag_target = frame
  head.add{ type = "label", caption = tr("title"), style = "frame_title", ignored_by_interaction = true }
  local spacer = head.add{ type = "empty-widget", style = "draggable_space_header" }
  spacer.style.height = 24
  spacer.style.horizontally_stretchable = true
  spacer.drag_target = frame
  head.add{ type = "sprite-button", name = "er_comm_close", style = "frame_action_button",
    sprite = "utility/close", tooltip = tr("close") }
  local contents = row_flow(frame, "er_comm_contents")
  contents.style.horizontal_spacing = 8
  return frame
end

local function unlocks(p)
  local open = {}
  for _, row in ipairs(topics) do
    if available(p.force, row) then open[#open + 1] = row.id end
  end
  return table.concat(open, "/")
end

local function navigation(parent, p, team, view, dims)
  local rail = parent.add{ type = "frame", style = "inside_deep_frame", direction = "vertical" }
  rail.style.width, rail.style.height, rail.style.padding = dims.rail, dims.inner, 4
  local list = pane(rail, "topics", dims.rail - 8, dims.inner - 8)
  local selected
  for _, row in ipairs(topics) do
    if available(p.force, row) then
      local level = offer(team, row.id) - 1
      local prefix = team.job and team.job.id == row.id and "▶ " or ""
      local text = dims.rail < 90 and row.icon or
        { "", prefix, row.icon, " ", row.title, level > 0 and ("  · " .. level) or "" }
      local item = button(list, "topic_" .. row.id, text, dims.rail - 22, tr("level", row.title, level), "list_box_item")
      item.toggled = row.id == view.id
      if item.toggled then selected = item end
    end
  end
  if selected then list.scroll_to_element(selected) end
end

local function preview(body, width, row, grade)
  local sheet = body.add{ type = "frame", style = "deep_frame_in_shallow_frame", direction = "vertical" }
  sheet.style.width = width
  sheet.style.padding = 8
  local w = width - 16
  label(sheet, { "", item_icon(row.a), " ", item_name(row.a), "    +    ", item_icon(row.b), " ", item_name(row.b) },
    w, "default-bold", BLUE)
  local compact = w < 280
  for batch = 1, 3 do
    local a, b = targets(row, grade, batch)
    local line = row_flow(sheet)
    local col = math.floor((w - 8) / 3)
    label(line, tr(compact and "small-batch" or "batch", batch), col)
    label(line, item_icon(row.a) .. " " .. a, col, "default-bold")
    label(line, item_icon(row.b) .. " " .. b, col, "default-bold")
  end
  label(body, tr("criterion", tr("check-" .. row.id)), width, "default-semibold", GOLD)
end

local function bid_controls(body, width, p, team, view)
  local max_grade = offer(team, view.id)
  local controls = row_flow(body)
  local small = width < 380
  local word = small and 0 or 75
  button(controls, "lower", "−", 30).enabled = view.grade > 1
  label(controls, tr("grade", view.grade), width - 68 - word, "default-bold", BLUE)
  button(controls, "higher", "+", 30).enabled = view.grade < max_grade
  if not small then
    button(controls, "best", tr("highest"), 71).enabled = view.grade < max_grade
  end
  preview(body, width, by_id[view.id], view.grade)
  if team.job then
    local active = by_id[team.job.id]
    button(body, "follow", tr("follow", active.title), width, tr("shared"))
    return
  end
  if not valid_site(p.surface, by_id[view.id]) then
    label(body, tr("no-pollution"), width, "default-semibold", GOLD)
    return
  end
  local picks = small and stack(body, width, 4) or row_flow(body)
  local size = small and width or math.floor((width - 4) / 2)
  local gain = view.grade - max_grade + 1
  button(picks, "steady", tr("steady", math.max(0, gain)), size, tr("steady-tip"), "confirm_button")
  button(picks, "rush", tr("rush", math.max(0, gain + 1)), size, tr("rush-tip"))
  if mastery(team) >= 4 then
    button(body, "strict", tr(small and "strict-short" or "strict", math.max(0, gain + 2)),
      width, tr("strict-tip"))
  end
  label(body, tr("terms", p.surface.name), width)
end

local function update_job(body, job)
  local row = by_id[job.id]
  local mode = job.strict and "strict-name" or job.rush and "rush-name" or "steady-name"
  body.clock.caption = tr("clock", tr(mode),
    job.grade, job.batch, seconds_left(job), job.restarts)
  body.left.caption = tr("amount", item_icon(row.a), item_name(row.a), math.floor(job.a), goal(job, job.need_a))
  body.right.caption = tr("amount", item_icon(row.b), item_name(row.b), math.floor(job.b), goal(job, job.need_b))
  body.bar_a.value = math.min(1, job.a / job.need_a)
  body.bar_b.value = math.min(1, job.b / job.need_b)
  body.proof.caption = tr(job.seen and "verified" or "pending", tr("check-" .. check_id(job.id, job.batch)))
  body.proof.style.font_color = job.seen and GREEN or GOLD
end

local function active_view(body, width, p, job, view)
  local surface = game.surfaces[job.surface]
  local owner = job.owner and game.get_player(job.owner)
  label(body, tr("site", surface and surface.name or "?", owner and owner.name or tr("team")), width)
  label(body, "", width, "default-bold", BLUE, "clock")
  label(body, "", width, "default-semibold", nil, "left")
  body.add{ type = "progressbar", name = "bar_a", value = 0 }.style.width = width
  label(body, "", width, "default-semibold", nil, "right")
  body.add{ type = "progressbar", name = "bar_b", value = 0 }.style.width = width
  label(body, "", width, "default-semibold", GOLD, "proof")
  update_job(body, job)
  if job.warning then label(body, job.warning, width, "default-semibold", GOLD) end
  if job.batch < 3 then
    local row = by_id[job.id]
    local a, b = targets(row, job.grade, job.batch + 1)
    label(body, tr("up-next", item_icon(row.a), goal(job, a), item_icon(row.b), goal(job, b),
      tr("check-" .. check_id(job.id, job.batch + 1))), width)
  end
  if not can_cancel(p, job) then
    label(body, tr("managed"), width)
  elseif view.confirm then
    local buttons = row_flow(body)
    local size = math.floor((width - 4) / 2)
    button(buttons, "withdraw", tr("withdraw"), size, tr("cancel-tip"), "red_button")
    button(buttons, "keep", tr("keep"), size)
  else
    button(body, "cancel", tr("cancel"), width, tr("cancel-tip"))
  end
end

local function footer(body, width, p, team, row)
  body.add{ type = "line" }
  local pins = watches(p)
  local index = pinned(pins, row.id)
  local points = mastery(team)
  local info = label(body, tr("perks", points, #pins, slots(points), reserve(points)), width, "default-semibold", GOLD)
  info.tooltip = tr("thresholds")
  local actions = width < 300 and stack(body, width, 4) or row_flow(body)
  local size = width < 300 and width or math.floor((width - 4) / 2)
  local pin = button(actions, "pin", tr(index and "unpin" or "pin"), size, tr("pin-tip"))
  if not team.records[row.id] then
    pin.enabled, pin.tooltip = false, tr("earn")
  elseif not index and #pins >= slots(points) then
    pin.enabled, pin.tooltip = false, tr("full")
  end
  button(actions, "guide", tr("guide"), size, tr("guide-tip"))
  if index then label(body, gauge(pins[index]), width, "default-semibold", BLUE, "gauge") end
end

local function draw(p, team, id, grade, confirm)
  local job = team.job
  id = id or (job and job.id) or team.last or topics[1].id
  if not available(p.force, by_id[id]) then id = topics[1].id end
  local row = by_id[id]
  local dims = dimensions(p)
  local view = {
    force = p.force.name, surface = p.surface.index, id = id, confirm = confirm == true,
    grade = math.min(grade or offer(team, id), offer(team, id)),
    revision = team.revision, unlocks = unlocks(p), width = dims.width, height = dims.height,
    ticket = job and job.ticket, cancel = job and can_cancel(p, job) or false
  }
  local frame = p.gui.screen[WINDOW]
  local fresh = not frame
  if fresh then frame = create_window(p) end
  frame.tags = view
  frame.style.width, frame.style.height = dims.width, dims.height
  local root = frame.er_comm_contents
  root.clear()
  navigation(root, p, team, view, dims)

  local inset = root.add{ type = "frame", name = "inset", style = "inside_shallow_frame", direction = "vertical" }
  inset.style.width, inset.style.height, inset.style.padding = dims.body, dims.inner, 12
  local page = pane(inset, "page", dims.body - 24, dims.inner - 24)
  local width = dims.body - 42
  local body = stack(page, width, 6)
  label(body, { "", row.icon, "  ", row.title }, width, "default-large-bold", GOLD)
  local record = team.records[id]
  if record then
    label(body, tr("record", record.level, record.time), width, "default-semibold", GREEN)
  end
  if job and job.id == id then
    active_view(body, width, p, job, view)
  else
    bid_controls(body, width, p, team, view)
  end
  footer(body, width, p, team, row)
  if fresh then frame.force_auto_center() end
  if p.opened ~= frame then p.opened = frame end
  p.gui.top[TOP].toggled = true
end

local function close(p)
  local frame = p.gui.screen[WINDOW]
  if frame then frame.destroy() end
  local launch = p.gui.top[TOP]
  if launch then launch.toggled = false end
end

local function sync(p, reset)
  if not (p and p.valid) then return end
  local launch = p.gui.top[TOP]
  if not studied(p.force, BASE) then
    if launch then close(p) launch.destroy() end
    return
  end
  if not launch then
    launch = p.gui.top.add{
      type = "sprite-button", name = TOP, style = "mod_gui_button", sprite = "item/repair-pack"
    }
    reset = true
  end
  local team, pins = team_for(p.force), watches(p)
  local job = team.job
  local changed = reset or launch.tags.revision ~= team.revision or launch.tags.force ~= p.force.name
  for i = #pins, 1, -1 do
    if not sample(pins[i], p.force, game.tick) then table.remove(pins, i) changed = true end
  end
  if changed or job or #pins > 0 then
    launch.number = job and job.batch or nil
    launch.tooltip = tooltip(team, pins)
    if changed then launch.tags = { force = p.force.name, revision = team.revision } end
  end

  local frame = p.gui.screen[WINDOW]
  if not frame then return end
  if p.opened ~= frame then close(p) return end
  local view, dims = frame.tags, dimensions(p)
  local resize = view.width ~= dims.width or view.height ~= dims.height
  if view.force ~= p.force.name then
    close(p)
  elseif reset or resize or view.revision ~= team.revision or view.unlocks ~= unlocks(p)
    or view.surface ~= p.surface.index or view.cancel ~= (job and can_cancel(p, job) or false) then
    -- Frequent precision overruns must not dismiss a pending withdrawal.
    -- Never carry that confirmation over to a teammate's replacement bid.
    local same = job and job.ticket and job.ticket == view.ticket
    draw(p, team, view.id, (same or view.revision == team.revision) and view.grade or nil,
      same and view.confirm and can_cancel(p, job))
    if resize then frame.force_auto_center() end
  else
    local body = frame.er_comm_contents.inset.page.children[1]
    if job and job.id == view.id then update_job(body, job) end
    local index = pinned(pins, view.id)
    if index and body.gauge then body.gauge.caption = gauge(pins[index]) end
  end
end

function M.on_gui_click(event)
  local element = event.element
  if not (element and element.valid and element.name:sub(1, 8) == "er_comm_"
      and element.enabled and element.visible and element.player_index == event.player_index) then return end
  local p = game.get_player(event.player_index)
  if not (p and p.valid and studied(p.force, BASE)) then return end
  local frame = p.gui.screen[WINDOW]
  local team = team_for(p.force)
  if element == p.gui.top[TOP] then
    if frame then close(p) else draw(p, team) end
    return
  end
  if not frame or p.opened ~= frame then return end
  local parent = element.parent
  while parent and parent ~= frame do parent = parent.parent end
  if not parent then return end

  local cmd, view = element.name:sub(9), frame.tags
  if cmd == "close" then close(p) return end
  if view.revision ~= team.revision or view.force ~= p.force.name or view.surface ~= p.surface.index then
    sync(p, true)
    return
  end
  local row, job = by_id[view.id], team.job
  if not available(p.force, row) then draw(p, team) return end
  if cmd:sub(1, 6) == "topic_" then
    draw(p, team, cmd:sub(7))
  elseif cmd == "lower" or cmd == "higher" or cmd == "best" then
    local grade = view.grade + (cmd == "lower" and -1 or 1)
    if cmd == "best" or event.shift then grade = cmd == "lower" and 1 or offer(team, view.id) end
    draw(p, team, view.id, math.max(1, grade))
  elseif cmd == "follow" and job then
    draw(p, team, job.id)
  elseif cmd == "guide" then
    bus.modules.milestones.open_guide(p.index, row.guide)
  elseif cmd == "pin" then
    toggle_pin(p, team, row)
    sync(p, true)
  elseif (cmd == "steady" or cmd == "rush" or cmd == "strict") and not job then
    start(p, team, row, view.grade, cmd)
    sync(p, true)
  elseif job and job.id == row.id and can_cancel(p, job) then
    if cmd == "cancel" or cmd == "keep" then
      draw(p, team, row.id, nil, cmd == "cancel")
    elseif cmd == "withdraw" and view.confirm then
      team.job = nil
      team.revision = team.revision + 1
      sync(p, true)
    end
  end
end

function M.on_gui_closed(event)
  local el = event.element
  if not (el and el.valid and el.name == WINDOW) then return end
  local p = game.get_player(event.player_index)
  if p and p.valid and p.gui.screen[WINDOW] == el then close(p) end
end

function M.bind(runtime_bus)
  bus = runtime_bus
end

local function setup()
  local data = state()
  for name, team in pairs(data.teams) do
    if not game.forces[name] then
      data.teams[name] = nil
    else
      -- A migration can reset statistics. Do not credit the old totals.
      if team.job then team.job.last_tick = nil end
      team.revision = team.revision + 1
    end
  end
  for index in pairs(data.players) do
    if not game.get_player(index) then data.players[index] = nil end
  end
  for _, p in pairs(game.connected_players) do sync(p, true) end
end
M.on_init, M.on_configuration_changed = setup, setup

function M.on_player_created(event)
  sync(game.get_player(event.player_index), true)
end
M.on_player_joined_game = M.on_player_created
M.on_player_changed_surface = M.on_player_created

function M.on_player_left_game(event)
  local p = game.get_player(event.player_index)
  if not (p and p.valid) then return end
  local team = state().teams[p.force.name]
  if team and team.job then
    for _, other in pairs(p.force.connected_players) do
      if other.index ~= p.index then return end
    end
    team.job.last_tick = nil
  end
end

function M.on_player_removed(event)
  local data = state()
  local p = game.get_player(event.player_index)
  if p and p.valid and p.gui.top[TOP] then
    close(p)
    p.gui.top[TOP].destroy()
  end
  data.players[event.player_index] = nil
  for _, team in pairs(data.teams) do
    if team.job and team.job.owner == event.player_index then team.job.owner = nil end
  end
end

function M.on_forces_merged(event)
  local data = state()
  local origin = data.teams[event.source_name]
  local dest = team_for(event.destination)
  if origin then
    for id, entry in pairs(origin.records) do
      local old = dest.records[id]
      if not old or entry.level > old.level or (entry.level == old.level and entry.time < old.time) then
        dest.records[id] = entry
      end
    end
    dest.job = dest.job or origin.job
    data.teams[event.source_name] = nil
  end
  if dest.job then dest.job.last_tick = nil end
  dest.revision = dest.revision + 1
  for _, pref in pairs(data.players) do
    if pref.force == event.source_name then pref.force = event.destination.name end
    if pref.force == event.destination.name then
      for _, pin in ipairs(pref.pins) do pin.history = {} end
    end
  end
end

function M.update(tick, _dt_ticks)
  local data = state()
  if data.last_tick == tick then return end
  data.last_tick = tick
  for name, team in pairs(data.teams) do
    local force = game.forces[name]
    if not force then
      data.teams[name] = nil
    elseif team.job then
      advance(team, force, tick)
    end
  end
  for _, player in pairs(game.connected_players) do sync(player) end
end

return M
