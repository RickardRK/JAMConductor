local function ownerKey(playerId)
  local ok, uid = pcall(world.entityUniqueId, playerId)
  if ok and type(uid) == "string" and uid ~= "" then return uid end
  local okName, name = pcall(world.entityName, playerId)
  if okName and type(name) == "string" and name ~= "" then return "name:" .. name end
  return "entity:" .. tostring(playerId)
end

local function activeBoxRegistry()
  local value = world.getProperty("bh_jam_active_boxes")
  if type(value) == "table" then return value end
  return {}
end

local function markBoxActive(ownerKey, boxId, active)
  if not ownerKey or ownerKey == "" or not boxId then return end
  local registry = activeBoxRegistry()
  local key = tostring(boxId)
  if active then
    registry[ownerKey] = registry[ownerKey] or {}
    registry[ownerKey][key] = true
  else
    if type(registry[ownerKey]) == "table" then
      registry[ownerKey][key] = nil
      if next(registry[ownerKey]) == nil then registry[ownerKey] = nil end
    end
  end
  world.setProperty("bh_jam_active_boxes", registry)
end

local function ownerHasActiveBox(ownerKey)
  if not ownerKey or ownerKey == "" then return false end
  local registry = activeBoxRegistry()
  return type(registry[ownerKey]) == "table" and next(registry[ownerKey]) ~= nil
end

local function groupRegistry()
  local value = world.getProperty("bh_jam_groups")
  if type(value) == "table" then return value end
  return {}
end

local function cleanupOwnGroup()
  local key = tostring(entity.id())
  local registry = groupRegistry()
  local ids = registry[key]
  registry[key] = nil
  world.setProperty("bh_jam_groups", registry)
  local owners = world.getProperty("bh_jam_target_owners")
  if type(owners) ~= "table" then owners = {} end
  owners[key] = nil
  world.setProperty("bh_jam_target_owners", owners)
  if type(ids) ~= "table" then return 0 end
  local count = 0
  for _, id in ipairs(ids) do
    pcall(world.sendEntityMessage, id, "bh_jam_despawn")
    count = count + 1
  end
  return count
end

local function clearAllGroups()
  local registry = groupRegistry()
  local total = 0
  for _, ids in pairs(registry) do
    if type(ids) == "table" then
      for _, id in ipairs(ids) do
        pcall(world.sendEntityMessage, id, "bh_jam_despawn")
        total = total + 1
      end
    end
  end
  world.setProperty("bh_jam_groups", {})
  return total
end

local function registerOwnGroup(ids)
  local key = tostring(entity.id())
  local registry = groupRegistry()
  registry[key] = ids
  world.setProperty("bh_jam_groups", registry)
  local owners = world.getProperty("bh_jam_target_owners")
  if type(owners) ~= "table" then owners = {} end
  owners[key] = self.ownerUnique
  world.setProperty("bh_jam_target_owners", owners)
end

local performInteraction

function init()
  self.cooldown = 0
  if type(self.active) ~= "boolean" then self.active = false end
  if type(self.targets) ~= "table" then self.targets = {} end
  self.backupActive = false
  self.sessionPerforming = false
  object.setInteractive(true)
  message.setHandler("bh_jam_leader_response", function(_, _, args)
    local pending = self.pendingInteraction
    if not pending then return end
    self.pendingInteraction = nil
    local leaderId = args and tonumber(args.leader)
    if leaderId and world.entityExists(leaderId) then
      performInteraction(leaderId)
    else
      performInteraction(pending.playerId)
    end
  end)

  message.setHandler("bh_jam_captain_backup", function(_, _, args)
    self.backupActive = type(args) == "table" and args.active == true
  end)

  message.setHandler("bh_jam_box_performing", function(_, _, args)
    if type(args) ~= "table" then return end
    local owner = args.owner
    if owner and owner ~= "" and self.ownerUnique ~= owner then return end
    self.sessionPerforming = args.active == true
    if self.sessionPerforming then
      self.active = true
      self.paused = false
    else
      markBoxActive(self.ownerUnique, entity.id(), false)
    end
  end)

  message.setHandler("bh_jam_box_pause", function(_, _, args)
    local owner = type(args) == "table" and args.owner or nil
    if owner and owner ~= "" and self.ownerUnique ~= owner then return end
    self.active = false
    self.paused = true
    self.backupActive = false
    self.sessionPerforming = false
    markBoxActive(self.ownerUnique, entity.id(), false)
  end)

  message.setHandler("bh_jam_box_resume", function(_, _, args)
    local owner = type(args) == "table" and args.owner or nil
    if owner and owner ~= "" and self.ownerUnique ~= owner then return end
    self.active = true
    self.paused = false
  end)

  message.setHandler("bh_jam_box_cleared", function(_, _, args)
    local owner = type(args) == "table" and args.owner or nil
    if owner and owner ~= "" and self.ownerUnique ~= owner then return end
    cleanupOwnGroup()
    for _, id in ipairs(self.targets) do
      pcall(world.sendEntityMessage, id, "bh_jam_despawn")
    end
    self.active = false
    self.paused = false
    self.backupActive = false
    markBoxActive(self.ownerUnique, entity.id(), false)
    self.targets = {}
    self.ownerUnique = nil
  end)

  message.setHandler("bh_jam_box_clear_owner", function(_, _, args)
    local owner = type(args) == "table" and args.owner or nil
    if not owner or owner == "" or self.ownerUnique ~= owner then return end
    cleanupOwnGroup()
    for _, id in ipairs(self.targets) do
      pcall(world.sendEntityMessage, id, "bh_jam_despawn")
    end
    self.active = false
    self.paused = false
    self.backupActive = false
    self.sessionPerforming = false
    self.targets = {}
    self.ownerUnique = nil
    markBoxActive(owner, entity.id(), false)
  end)

  message.setHandler("bh_jam_box_reset", function()
    cleanupOwnGroup()
    self.active = false
    self.backupActive = false
    markBoxActive(self.ownerUnique, entity.id(), false)
    self.targets = {}
    self.ownerUnique = nil
  end)
end

function onInteraction(args)
  if self.cooldown > 0 then return end
  self.cooldown = 0.25

  local playerId = args and (args.sourceId or args.sourceEntityId)
  if not playerId then
    sb.logInfo("bh_jam box: interaction without source player")
    return
  end
  performInteraction(playerId)
end

performInteraction = function(playerId)
  if not playerId then return end
  local p = object.position()
  self.pendingInteraction = nil
  local myKey = ownerKey(playerId)
  local sessionOwner = type(self.ownerUnique) == "string" and self.ownerUnique or ""

  if sessionOwner == "" then
    sessionOwner = myKey
    self.ownerUnique = myKey
    sb.logInfo("bh_jam box: bound owner " .. tostring(myKey))
  end

  if sessionOwner ~= "" then
    local ownerOnline = false
    local okPlayers, players = pcall(world.players)
    if okPlayers and type(players) == "table" then
      for _, pid in ipairs(players) do
        if ownerKey(pid) == sessionOwner then
          ownerOnline = true
          break
        end
      end
    end
    if not ownerOnline then
      self.ownerUnique = nil
      sessionOwner = ""
    end
  end

  if sessionOwner ~= "" and sessionOwner ~= myKey
      and not self.active and #self.targets == 0 then
    sb.logInfo("bh_jam box: releasing empty inactive box from " .. tostring(sessionOwner))
    self.ownerUnique = nil
    sessionOwner = ""
  end

  if sessionOwner == "" then
    sessionOwner = myKey
    self.ownerUnique = myKey
    sb.logInfo("bh_jam box: rebound empty box owner " .. tostring(myKey))
  end

  if sessionOwner ~= "" and sessionOwner ~= myKey then
    sb.logInfo("bh_jam box: session locked to another player")
    return
  end

  sb.logInfo("bh_jam box: active=" .. tostring(self.active) .. " player=" .. tostring(playerId) .. " owner=" .. tostring(sessionOwner) .. " targets=" .. tostring(#self.targets))

  if self.sessionPerforming then
    if playerId then pcall(world.sendEntityMessage, playerId, "bh_jam_stop_keep") end
    local okBoxes, boxes = pcall(world.objectQuery, p, 200, {name = "bh_jambox"})
    if okBoxes and type(boxes) == "table" then
      for _, boxId in ipairs(boxes) do
        pcall(world.sendEntityMessage, boxId, "bh_jam_box_pause", {owner = sessionOwner})
      end
    end
    sb.logInfo("bh_jam box: session performing, pausing all boxes")
    return
  end

  if self.paused then
    local owner = self.ownerUnique
    local cleared = cleanupOwnGroup()
    for _, id in ipairs(self.targets) do
      pcall(world.sendEntityMessage, id, "bh_jam_despawn")
    end
    self.targets = {}
    self.active = false
    self.paused = false
    self.sessionPerforming = false
    markBoxActive(owner, entity.id(), false)
    self.ownerUnique = nil

    local okBoxes, boxes = pcall(world.objectQuery, p, 1000, {name = "bh_jambox"})
    if okBoxes and type(boxes) == "table" then
      for _, boxId in ipairs(boxes) do
        if boxId ~= entity.id() then
          pcall(world.sendEntityMessage, boxId, "bh_jam_box_clear_owner", {owner = owner})
        end
      end
    end
    if playerId then
      pcall(world.sendEntityMessage, playerId, "bh_jam_stop_replicated")
    end
    sb.logInfo("bh_jam box: cleared owner session " .. tostring(owner) .. " targets=" .. tostring(cleared))
    return
  end

  if self.active then
    if playerId then
      pcall(world.sendEntityMessage, playerId, "bh_jam_stop_keep")
    end
    local owner = self.ownerUnique
    local okBoxes, boxes = pcall(world.objectQuery, p, 200, {name = "bh_jambox"})
    if okBoxes and type(boxes) == "table" then
      for _, boxId in ipairs(boxes) do
        pcall(world.sendEntityMessage, boxId, "bh_jam_box_pause", {owner = owner})
      end
    end
    self.active = false
    self.paused = true
    markBoxActive(owner, entity.id(), false)
    sb.logInfo("bh_jam box: paused own group owner=" .. tostring(owner))
    return
  end

  local hadOld = #self.targets > 0
  for _, id in ipairs(self.targets) do
    pcall(world.sendEntityMessage, id, "bh_jam_despawn")
  end
  self.targets = {}
  local ownedOld = cleanupOwnGroup()
  if hadOld or ownedOld > 0 then
    sb.logInfo("bh_jam box: cleared old group, press again to spawn")
    return
  end

  local rng = sb.makeRandomSource()
  self.ownerUnique = myKey
  local species = {}
  local seenSpecies = {}
  local speciesBlacklist = {
    fuphotonpoptop = true,
    cat = true,
    spiderdroid = true
  }
  local function addSpecies(name)
    if type(name) ~= "string" or name == "" or speciesBlacklist[name] or seenSpecies[name] then return end
    seenSpecies[name] = true
    table.insert(species, name)
  end
  for _, name in ipairs({"human", "apex", "avian", "floran", "glitch", "hylotl", "novakid"}) do
    addSpecies(name)
  end

  local playerSpecies = nil
  if playerId then
    local okSpecies, value = pcall(world.entitySpecies, playerId)
    if okSpecies and type(value) == "string" and value ~= "" then
      playerSpecies = value
      addSpecies(value)
    end
  end

  if root and type(root.assetJson) == "function" then
    local okSpeciesAssets, speciesAssets = pcall(root.assetJson, "/bh_jam_species.json")
    if okSpeciesAssets and type(speciesAssets) == "table" then
      for _, name in ipairs(speciesAssets) do
        addSpecies(name)
      end
    end
  end

  sb.logInfo("bh_jam box: species pool " .. tostring(#species) .. " playerSpecies=" .. tostring(playerSpecies))
  local band = "bh_jam_box_" .. tostring(entity.id()) .. "_" .. tostring(rng:randu32())
  local targets = {}

  for i = 1, 4 do
    local x = p[1] + (i - 2.5) * 3
    local y = p[2] + 2
    local npcId = nil
    local chosenSpecies = nil
    -- Try random loaded species; skip bodies that cannot spawn.
    for attempt = 1, 4 do
      local spawnSpecies = species[(rng:randu32() % #species) + 1]
      local okSpawn, id = pcall(world.spawnNpc, {x, y}, spawnSpecies, "bh_jammin", 1, nil, {})
      if okSpawn and id then
        npcId = id
        chosenSpecies = spawnSpecies
        break
      end
    end
    if npcId then
      sb.logInfo("bh_jam box: spawn " .. tostring(npcId) .. " species=" .. tostring(chosenSpecies))
      table.insert(targets, {id = npcId, x = x, y = y})
      table.insert(self.targets, npcId)
    end
  end

  self.active = true
  self.paused = false
  markBoxActive(myKey, entity.id(), true)
  registerOwnGroup(self.targets)

  sb.logInfo("bh_jam box: sending " .. tostring(#targets) .. " targets owner=" .. tostring(myKey))
  if playerId then
    pcall(world.sendEntityMessage, playerId, "bh_jam_spawn_proxies", {
      band = band,
      ownerKey = myKey,
      boxId = entity.id(),
      targets = targets
    })
  end
end

function die()
  local owner = self.ownerUnique
  cleanupOwnGroup()
  for _, id in ipairs(self.targets) do
    pcall(world.sendEntityMessage, id, "bh_jam_despawn")
  end
  self.targets = {}
  self.active = false
  self.paused = false
  self.backupActive = false
  self.sessionPerforming = false
  self.ownerUnique = nil
  if owner then markBoxActive(owner, entity.id(), false) end
  sb.logInfo("bh_jam box: destroyed, despawned own group")
end

function update(dt)
  if self.cooldown > 0 then self.cooldown = self.cooldown - dt end
  if self.pendingInteraction then
    self.pendingInteraction.timer = self.pendingInteraction.timer - dt
    if self.pendingInteraction.timer <= 0 then
      local playerId = self.pendingInteraction.playerId
      self.pendingInteraction = nil
      performInteraction(playerId)
    end
  end
end
