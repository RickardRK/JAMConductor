local lastPrimary = false
local lastAlt = false
local useTimer = 0
local useDuration = 0.28
local strokeCounter = 0
local lastLoggedTarget = nil

local function findJamTargets()
  local okAim, aim = pcall(activeItem.ownerAimPosition)
  if not okAim or type(aim) ~= "table" then return {}, nil end
  local found, seen = {}, {}
  local function consider(id)
    if seen[id] then return end
    seen[id] = true
    local okType, typeName = pcall(world.entityTypeName, id)
    if okType and typeName == "bh_jammin" then
      local okPos, pos = pcall(world.entityPosition, id)
      if okPos and type(pos) == "table" then
        local dx, dy = pos[1] - aim[1], pos[2] - aim[2]
        table.insert(found, {id = id, pos = pos, dist = dx * dx + dy * dy})
      end
    end
  end
  local okAny, anyIds = pcall(world.entityQuery, aim, 8, {})
  if okAny and type(anyIds) == "table" then
    for _, id in ipairs(anyIds) do consider(id) end
  end
  local okNpc, npcIds = pcall(world.npcQuery, aim, 8, {})
  if okNpc and type(npcIds) == "table" then
    for _, id in ipairs(npcIds) do consider(id) end
  end
  table.sort(found, function(a, b) return a.dist < b.dist end)
  return found, aim
end

local function applyPose()
  local swing = 0
  if useTimer > 0 then
    local t = 1 - (useTimer / useDuration)
    swing = math.sin(t * math.pi) * 32
  end
  pcall(activeItem.setFrontArmFrame, "run.2")
  pcall(activeItem.setBackArmFrame, "jump.4")
  pcall(activeItem.setTwoHandedGrip, false)
  pcall(activeItem.setArmAngle, math.rad(-10 + swing))
  pcall(animator.rotateGroup, "baton_rot", math.rad(10 + swing), true)
end

local function startUse()
  useTimer = useDuration
  applyPose()
end

function init()
  lastPrimary = false
  lastAlt = false
  useTimer = 0
  strokeCounter = 0
  lastLoggedTarget = nil
  pcall(activeItem.setScriptedAnimationParameter, "bhStroke", strokeCounter)
  applyPose()
end

function update(dt, fireMode, shiftHeld)
  if useTimer > 0 then
    useTimer = math.max(0, useTimer - dt)
    applyPose()
  end

  local targets, aim = findJamTargets()
  local target = targets[1] and targets[1].id or nil
  if target ~= lastLoggedTarget then
    lastLoggedTarget = target
    if target then
      sb.logInfo("bh_conductor aim target=" .. tostring(target))
    else
      sb.logInfo("bh_conductor aim target=none")
    end
  end
  if type(aim) == "table" then
    pcall(world.sendEntityMessage, activeItem.ownerEntityId(), "bh_conductor_aim", {aim = aim})
  end

  local primary = fireMode == "primary"
  if primary and not lastPrimary then
    startUse()
    sb.logInfo("bh_conductor fire target=" .. tostring(target))
    if type(aim) == "table" then
      pcall(world.sendEntityMessage, activeItem.ownerEntityId(), "bh_conductor_toggle", {
        targetId = target,
        aim = aim
      })
    end
  end
  lastPrimary = primary

  local alt = fireMode == "alt"
  pcall(activeItem.setScriptedAnimationParameter, "bhDrawing", alt)
  if alt and not lastAlt then
    strokeCounter = strokeCounter + 1
    pcall(activeItem.setScriptedAnimationParameter, "bhStroke", strokeCounter)
    startUse()
  end
  lastAlt = alt
end
