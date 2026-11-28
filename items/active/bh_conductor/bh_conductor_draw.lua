local points = {}
local lastX = nil
local lastY = nil
local ttl = 10.0
local stroke = 0
local lastHX, lastHY = nil, nil

function init()
  points = {}
  lastX = nil
  lastY = nil
  stroke = 0
  lastHX, lastHY = nil, nil
end

function update()
  local now = world.time()
  local aim = activeItemAnimation.ownerAimPosition()
  local drawing = animationConfig.animationParameter("bhDrawing") == true
  local newStroke = tonumber(animationConfig.animationParameter("bhStroke")) or 0
  if newStroke ~= stroke then
    stroke = newStroke
    lastX = nil
    lastY = nil
  end

  if drawing and type(aim) == "table" then
    local moved = true
    if lastX then
      local dx, dy = aim[1] - lastX, aim[2] - lastY
      local distSq = dx * dx + dy * dy
      -- Do not connect a stroke across a scene/camera jump.
      if distSq > 1600.0 then
        points = {}
        lastX, lastY = nil, nil
        moved = true
      else
        moved = distSq >= 0.0064
      end
    end
    if moved then
      table.insert(points, {x = aim[1], y = aim[2], t = now, stroke = stroke})
      lastX, lastY = aim[1], aim[2]
    end
  else
    lastX = nil
    lastY = nil
  end

  for i = #points, 1, -1 do
    if now - points[i].t > ttl then
      table.remove(points, i)
    end
  end
  while #points > 500 do table.remove(points, 1) end

  localAnimator.clearDrawables()

  local highlight = animationConfig.animationParameter("bhHighlight") == true
  local hx = tonumber(animationConfig.animationParameter("bhHighlightX"))
  local hy = tonumber(animationConfig.animationParameter("bhHighlightY"))
  if highlight and hx and hy and (hx ~= lastHX or hy ~= lastHY) then
    lastHX, lastHY = hx, hy
    sb.logInfo("bh_conductor draw highlight x=" .. tostring(hx) .. " y=" .. tostring(hy))
  end
  if highlight and hx and hy then
    local pulse = 0.7 + 0.3 * math.sin(now * 9.0)
    local color = {255, 255, 255, math.floor(255 * pulse)}
    local x0, y0 = hx - 0.65, hy - 0.1
    local x1, y1 = hx + 0.65, hy + 2.0
    local segments = {
      { {x0, y0}, {x1, y0} },
      { {x1, y0}, {x1, y1} },
      { {x1, y1}, {x0, y1} },
      { {x0, y1}, {x0, y0} }
    }
    for _, seg in ipairs(segments) do
      localAnimator.addDrawable({
        line = seg,
        color = color,
        width = 0.18,
        fullbright = true
      }, "ForegroundTile+10")
    end
  end

  for i = 1, #points - 1 do
    local a, b = points[i], points[i + 1]
    if a.stroke == b.stroke then
      localAnimator.addDrawable({
        line = { {a.x, a.y}, {b.x, b.y} },
        color = {255, 196, 64, 235},
        width = 0.4,
        fullbright = true
      }, "ForegroundTile+10")
    end
  end
end
