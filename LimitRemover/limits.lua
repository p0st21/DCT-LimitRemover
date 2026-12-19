-- Turns the player's settings into ModKit tweaks. No game objects here, so it can be tested on its own.
local M = {}

M.DEFAULTS = {
  build_zone = true,     -- build outside the hall's build area
  reach_m = 30,          -- build reach in metres (only ever raised, never lowered)
  ground = true,         -- no "Needs solid ground" / "Ground is too steep"
  overlap = true,        -- no "Space is blocked": things can be placed inside each other
  wall_rules = false,    -- wall-hung things and wall shelves don't need a wall
  caps = true,           -- raise the game's caps (projects, contracts, cables, racks per project, ...)
  cap_factor = 10,       -- how much the caps are multiplied by
  cap_max = true,        -- caps set to the largest value instead (2,147,483,647; cable length 10,000 km)
  unlock_all = false,    -- buildables, project sizes and model generations need no company level
}

-- Rack caps in catalog arrays, multiplied by cap_factor. Counted in the game, see M.array_tweaks.
-- key in the counts table, target, array, field
M.ARRAY_CAPS = {
  { "sizes", "all:DCTProjectCatalog", "Sizes", "MaxRacks" },         -- "{0} projects use at most {1} racks"
  { "gens", "all:DCTModelCatalog", "Generations", "MaxRacks" },      -- "This training run uses at most {0} racks"
  { "staff_levels", "settings:DCTStaffSettings", "Levels", "ManagedProducts" }, -- live products per project manager
  { "cloud_kinds", "settings:DCTCloudSettings", "Kinds", "MaxRacks" }, -- racks per cloud contract
}
-- Arrays that are always multiplied by cap_factor, also with cap_max (money and things you carry).
-- field nil: the array holds the numbers itself.
M.ARRAY_FACTORS = {
  { "loans", "settings:DCTLoanSettings", "CreditLines", nil },       -- "the bank lends up to {Line} at your level"
  { "items", "settings:DCTSupplySettings", "Items", "MaxCarry" },    -- how many of a supply item you carry
}
-- Level requirements set to 1 by unlock_all.
M.ARRAY_LEVELS = {
  { "unlocks", "all:DCTProgressionCatalog", "BuildableUnlocks", "Level" },
  { "sizes", "all:DCTProjectCatalog", "Sizes", "UnlockLevel" },
  { "gens", "all:DCTModelCatalog", "Generations", "RequiredLevel" },
  { "roles", "settings:DCTStaffSettings", "Roles", "UnlockLevel" },  -- staff roles (researcher, ops manager, ...)
}

-- The largest value of an int32 property; MaxCableLength is a float in cm, so it gets 1e9 (10,000 km).
M.INT_MAX = 2147483647
M.FLOAT_MAX = 1e9

-- Caps of the game, multiplied by cap_factor (or set to the maximum with cap_max).
-- target, property, what the player sees when it is reached, true if the property is a float.
M.CAPS = {
  { "all:DCTProjectManagerComponent", "MaxActiveProjects", "At most {0} projects at the same time" },
  { "settings:DCTCloudSettings", "MaxContracts", "At most {0} contracts at once" },
  { "settings:DCTBladeSettings", "MaxBlades", "The company has {0} blades - no room for another one" },
  { "settings:DCTBladeSettings", "MaxBlueprints", "{0} blueprints at most - delete one first" },
  { "settings:DCTCableSettings", "MaxPoints", "Max. {0} points per cable" },
  { "settings:DCTCableSettings", "MaxSplitterStages", "Too many in a row: ... a line takes {1}" },
  { "all:DCTHardwareCatalog", "MaxCableLength", "Cable too short for this route: {0} (max. {1})", true },
  { "settings:DCTSupplySettings", "MaxItemsPerOrder", "items per order" },
  { "settings:DCTBotSettings", "MaxTargets", "machines per bot" },
  { "settings:DCTBotSettings", "HubMaxTargets", "machines per bot hub" },
  { "settings:DCTAgiSettings", "RunMaxRacks", "racks per Project AGI run" },
  { "all:DCTProjectCatalog", "MaxProductSlots", "product slots (5 + 1 per level, at most 16)" },
  { "settings:DCTBladeSettings", "MaxKeepSpares", "spare blades the ops manager keeps" },
}

-- Caps that are always multiplied by cap_factor, also with cap_max: the game makes or lists this many things,
-- so the largest value could hang it. target, property, what it is.
M.FACTOR_CAPS = {
  { "all:DCTProjectCatalog", "ProductSlotsBase", "product slots at level 1" },
  { "all:DCTProjectCatalog", "TokenStorageBuiltIn", "token storage without drives" },
  { "all:DCTProjectCatalog", "TokenStorageMin", "smallest token storage" },
  { "settings:DCTStaffSettings", "CandidatesPerRole", "job candidates per role" },
  { "settings:DCTSupplySettings", "MaxRestockCrates", "crates per restock" },
  { "settings:DCTSupplySettings", "MaxRestockTarget", "restock target" },
  { "settings:DCTMiningSettings", "MaxRackEntries", "\"Too many racks with a coin of their own\"" },
  { "settings:DCTBotSettings", "MaxRange", "bot range" },
}

local BUILD = "settings:/Script/BaquBuild.BaquBuildSettings"
local DEFS = "all:BaquBuildableDefinition"

local function num(v, lo, hi, default)
  if type(v) ~= "number" or v ~= v then return default end
  return math.min(math.max(v, lo), hi)
end

-- Fills in missing or wrong values. Returns a clean copy.
function M.clean(cfg)
  local d, out = M.DEFAULTS, {}
  cfg = type(cfg) == "table" and cfg or {}
  for k, v in pairs(d) do
    if type(v) == "boolean" then
      if type(cfg[k]) == "boolean" then out[k] = cfg[k] else out[k] = v end
    end
  end
  out.reach_m = num(cfg.reach_m, 5, 500, d.reach_m)
  out.cap_factor = num(cfg.cap_factor, 1, 1000, d.cap_factor)
  return out
end

-- The tweak entries (ModKit format) for these settings.
function M.tweaks(cfg)
  cfg = M.clean(cfg)
  local t = {}
  local function add(e) t[#t + 1] = e end

  if cfg.build_zone then
    add({ target = BUILD, set = { bRequireBuildZone = false } })
    add({ target = DEFS, set = { ["Placement.bIgnoreZones"] = true } })
  end

  -- Reach in cm. clamp only raises values below the minimum, so a bigger value of the game stays.
  local cm = cfg.reach_m * 100
  add({ target = BUILD, clamp = {
    MaxBuildDistance = { cm, 1e9 },
    MaxTraceDistance = { cm + 500, 1e9 },
    ServerDistanceTolerance = { cm, 1e9 },
  } })

  if cfg.ground then
    add({ target = DEFS, set = { ["Placement.bRequireGround"] = false, ["Placement.MaxGroundSlope"] = 90 } })
  end
  if cfg.overlap then
    add({ target = DEFS, set = { ["Placement.bCheckOverlap"] = false } })
  end
  if cfg.caps and cfg.cap_max then
    for _, c in ipairs(M.CAPS) do
      add({ target = c[1], set = { [c[2]] = c[4] and M.FLOAT_MAX or M.INT_MAX } })
    end
  elseif cfg.caps and cfg.cap_factor > 1 then
    for _, c in ipairs(M.CAPS) do
      add({ target = c[1], mul = { [c[2]] = cfg.cap_factor } })
    end
  end
  if cfg.caps and cfg.cap_factor > 1 then
    for _, c in ipairs(M.FACTOR_CAPS) do
      add({ target = c[1], mul = { [c[2]] = cfg.cap_factor } })
    end
  end
  return t
end

-- Tweaks for entries of catalog arrays. counts: { sizes = n, gens = n, unlocks = n } as found in the game
-- (missing keys count 0). ModKit paths are 1-based.
function M.array_tweaks(cfg, counts)
  cfg = M.clean(cfg)
  counts = type(counts) == "table" and counts or {}
  local out = {}
  -- One tweak per array: op = "mul" or "clamp", value for every entry.
  local function per_entry(list, op, value)
    for _, a in ipairs(list) do
      local key, target, array, field = a[1], a[2], a[3], a[4]
      local vals = {}
      for i = 1, math.floor(tonumber(counts[key]) or 0) do
        local path = field and string.format("%s[%d].%s", array, i, field) or string.format("%s[%d]", array, i)
        vals[path] = value
      end
      if next(vals) then out[#out + 1] = { target = target, [op] = vals } end
    end
  end
  if cfg.caps and cfg.cap_max then per_entry(M.ARRAY_CAPS, "set", M.INT_MAX)
  elseif cfg.caps and cfg.cap_factor > 1 then per_entry(M.ARRAY_CAPS, "mul", cfg.cap_factor) end
  if cfg.caps and cfg.cap_factor > 1 then per_entry(M.ARRAY_FACTORS, "mul", cfg.cap_factor) end
  if cfg.unlock_all then per_entry(M.ARRAY_LEVELS, "clamp", { 0, 1 }) end
  return out
end

-- Validators that need a wall (class names as UE4SS reports them).
M.WALL_VALIDATORS = { DCTWallHungValidator = true, DCTWallShelfValidator = true }

return M
