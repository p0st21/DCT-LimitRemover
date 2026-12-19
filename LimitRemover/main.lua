-- Limit Remover: takes away build limits and raises the game's caps.
--   Data limits (build area, reach, ground, caps, level locks): ModKit tweaks, see limits.lua.
--   Wall rules: removes the wall validators from the buildables (Lua, below).
--   Hard-coded limits (clearance, 64 racks, 60 m areas, blueprint sizes): code patches in patches/,
--   only active when the player approved the mod in DCTMods/code_patches.txt.
local limits = require("limits")

local cfg = limits.clean(DCT.config(limits.DEFAULTS))

for _, entry in ipairs(limits.tweaks(cfg)) do
  DCT.tweak(entry)
end

-- Wall validators ------------------------------------------------------------------------------------------------

local function class_name(obj)
  local ok, n = pcall(function() return obj:GetClass():GetFName():ToString() end)
  return ok and n or nil
end

-- Empties the slots of wall validators in every buildable's Validators list. The build plugin skips empty slots.
-- Returns how many it took out.
local function drop_wall_validators()
  local removed = 0
  for _, def in ipairs(DCT.find_all("BaquBuildableDefinition")) do
    local ok, err = pcall(function()
      local list = def.Validators
      for i = 1, #list do
        local v = list[i]
        if v and DCT.valid(v) and limits.WALL_VALIDATORS[class_name(v) or ""] then
          list[i] = nil
          removed = removed + 1
        end
      end
    end)
    if not ok then DCT.log("wall validators of %s: %s", DCT.value(def:GetFullName()), tostring(err)) end
  end
  return removed
end

-- Entries of catalog arrays (rack caps per project size and model generation, level requirements). The catalogs are
-- loaded by now; their tweaks stay registered, and the ModKit applies them again after every load.
local arrays_added = false
local function count_arrays()
  local function len(class, field)
    local o = (FindAllOf(class) or {})[1]
    if not o then o = StaticFindObject("/Script/AITycoon.Default__" .. class) end
    if not o or not o:IsValid() then return 0 end
    local ok, n = pcall(function() return #o[field] end)
    return ok and n or 0
  end
  return {
    sizes = len("DCTProjectCatalog", "Sizes"),
    gens = len("DCTModelCatalog", "Generations"),
    unlocks = len("DCTProgressionCatalog", "BuildableUnlocks"),
    staff_levels = len("DCTStaffSettings", "Levels"),
    roles = len("DCTStaffSettings", "Roles"),
    cloud_kinds = len("DCTCloudSettings", "Kinds"),
    loans = len("DCTLoanSettings", "CreditLines"),
    items = len("DCTSupplySettings", "Items"),
  }
end

DCT.on("game_ready", function()
  if not arrays_added then
    arrays_added = true
    local counts = count_arrays()
    local entries = limits.array_tweaks(cfg, counts)
    for _, entry in ipairs(entries) do DCT.tweak(entry) end
    DCT.log("catalogs: %d project sizes, %d model generations, %d buildable unlocks, %d staff levels, %d roles, "
      .. "%d cloud kinds, %d credit lines, %d supply items -> %d array tweaks", counts.sizes, counts.gens,
      counts.unlocks, counts.staff_levels, counts.roles, counts.cloud_kinds, counts.loans, counts.items, #entries)
  end
  if cfg.wall_rules then
    DCT.log("wall rules off: %d wall validators taken out", drop_wall_validators())
  end
end)

DCT.on("mods_loaded", function()
  local st = DCT.patch_state()
  local states = {}
  for _, g in ipairs(st and st.groups or {}) do
    states[#states + 1] = string.format("%s=%s%s", g.file, g.state, g.error and (" (" .. g.error .. ")") or "")
  end
  DCT.log("settings: zone=%s reach=%dm ground=%s overlap=%s walls=%s caps=%s %s unlock_all=%s | code patches approved=%s %s",
    tostring(cfg.build_zone), cfg.reach_m, tostring(cfg.ground), tostring(cfg.overlap),
    tostring(cfg.wall_rules), tostring(cfg.caps), cfg.cap_max and "max" or ("x" .. tostring(cfg.cap_factor)), tostring(cfg.unlock_all),
    tostring(st and st.approved), table.concat(states, ", "))
end)

-- Tests (run with the MCP bridge; they never change the save) -----------------------------------------------------

DCT.test("settings are cleaned", function(check)
  local c = limits.clean({ reach_m = 99999, cap_factor = "x", overlap = true, ground = false })
  check.equal(c.reach_m, 500, "reach is capped")
  check.equal(c.cap_factor, limits.DEFAULTS.cap_factor, "bad factor falls back")
  check.equal(c.overlap, true, "true is kept")
  check.equal(c.ground, false, "false is kept")
  check.equal(c.build_zone, true, "missing value takes default")
end)

-- The value a tweak list gives a property with op ("set" or "mul"), or nil.
local function tweak_value(list, op, prop)
  for _, e in ipairs(list) do
    if e[op] and e[op][prop] ~= nil then return e[op][prop] end
  end
end

DCT.test("tweaks follow the settings", function(check)
  local all_off = limits.tweaks({ build_zone = false, ground = false, overlap = false, caps = false })
  check.equal(#all_off, 1, "only reach is left")
  local n = #limits.tweaks(limits.DEFAULTS)
  check.equal(n, 5 + #limits.CAPS + #limits.FACTOR_CAPS, "defaults give zone (2), reach, ground, overlap and caps")
  local maxed = limits.tweaks({ caps = true, cap_max = true })
  check.equal(tweak_value(maxed, "set", "RunMaxRacks"), limits.INT_MAX, "cap_max sets ints to the maximum")
  check.equal(tweak_value(maxed, "set", "MaxCableLength"), limits.FLOAT_MAX, "and the cable length to 1e9")
  check.equal(tweak_value(maxed, "mul", "CandidatesPerRole"), limits.DEFAULTS.cap_factor, "listed things stay multiplied")
  local factor = limits.tweaks({ caps = true, cap_max = false, cap_factor = 5 })
  check.equal(tweak_value(factor, "mul", "RunMaxRacks"), 5, "without cap_max the factor is used")
end)

DCT.test("array tweaks follow the settings", function(check)
  local counts = { sizes = 9, gens = 6, unlocks = 100 }
  local t = limits.array_tweaks(limits.DEFAULTS, counts)
  check.equal(#t, 2, "caps: sizes and generations")
  check.equal(t[1].set["Sizes[9].MaxRacks"], limits.INT_MAX, "last size is at the maximum")
  local f = limits.array_tweaks({ caps = true, cap_max = false, cap_factor = 5 }, counts)
  check.equal(f[1].mul["Sizes[9].MaxRacks"], 5, "or multiplied without cap_max")
  check.equal(#limits.array_tweaks({ caps = false }, counts), 0, "nothing without caps")
  local u = limits.array_tweaks({ caps = false, unlock_all = true }, counts)
  check.equal(#u, 3, "unlock_all: unlocks, sizes, generations")
  check.equal(u[1].clamp["BuildableUnlocks[100].Level"][2], 1, "levels clamped to 1")
  local more = limits.array_tweaks(limits.DEFAULTS, { staff_levels = 4, cloud_kinds = 5, loans = 12, items = 30 })
  check.equal(tweak_value(more, "set", "Levels[4].ManagedProducts"), limits.INT_MAX, "products per manager at the maximum")
  check.equal(tweak_value(more, "mul", "CreditLines[12]"), limits.DEFAULTS.cap_factor, "credit lines multiplied")
  check.equal(tweak_value(more, "mul", "Items[30].MaxCarry"), limits.DEFAULTS.cap_factor, "carry amounts multiplied")
end)

DCT.test("catalogs can be counted", function(check)
  local c = count_arrays()
  check.ok(c.sizes > 0 and c.gens > 0 and c.unlocks > 0, "catalog arrays found")
  check.ok(c.staff_levels > 0 and c.roles > 0 and c.cloud_kinds > 0 and c.loans > 0 and c.items > 0,
    "settings arrays found")
  check.note(string.format("%d sizes, %d generations, %d unlocks, %d staff levels, %d roles, %d cloud kinds, "
    .. "%d credit lines, %d supply items", c.sizes, c.gens, c.unlocks, c.staff_levels, c.roles, c.cloud_kinds,
    c.loans, c.items))
end)

DCT.test("code patches are active", function(check)
  local st = DCT.patch_state()
  check.ok(st ~= nil, "patch state readable")
  if not (st and st.approved) then
    check.note("not approved: add LimitRemover to DCTMods/code_patches.txt")
    return
  end
  for _, g in ipairs(st.groups) do
    check.equal(g.state, "active", g.file .. (g.error and (": " .. g.error) or ""))
  end
end)

DCT.test("build settings can be read", function(check)
  local s = StaticFindObject("/Script/BaquBuild.Default__BaquBuildSettings")
  check.ok(s and DCT.valid(s), "BaquBuildSettings default object found")
  if s and DCT.valid(s) then
    check.note(string.format("bRequireBuildZone=%s MaxBuildDistance=%s ServerDistanceTolerance=%s",
      tostring(s.bRequireBuildZone), tostring(s.MaxBuildDistance), tostring(s.ServerDistanceTolerance)))
  end
end)

DCT.test("buildables can be read", function(check)
  local defs = DCT.find_all("BaquBuildableDefinition")
  check.ok(#defs > 0, "buildable definitions found")
  local zones, ground, walls, counts = 0, 0, 0, 0
  for _, d in ipairs(defs) do
    if d.Placement.bIgnoreZones then zones = zones + 1 end
    if not d.Placement.bRequireGround then ground = ground + 1 end
    local list = d.Validators
    for i = 1, #list do
      local v = list[i]
      if v and DCT.valid(v) then
        local cn = class_name(v) or ""
        if limits.WALL_VALIDATORS[cn] then walls = walls + 1 end
        if cn == "BaquBuildValidator_MaxCount" then counts = counts + 1 end
      end
    end
  end
  check.note(string.format("%d buildables: %d ignore zones, %d don't need ground, %d wall validators, %d count limits",
    #defs, zones, ground, walls, counts))
end)
