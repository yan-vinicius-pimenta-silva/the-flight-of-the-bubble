local Flight = {}
Flight.__index = Flight
Flight.width, Flight.height = 496, 640
Flight.dailyTarget = 1200
Flight.step = 1 / 120

local function clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

function Flight.new(mode, rng)
    return setmetatable({
        mode = mode, rng = rng, player = {x = 248, y = 508, facingX = 0, facingY = -1},
        state = "playing", time = 0, distance = 0, nextRow = 0, route = 4, row = 0, lastRing = 0,
        rings = 0, combo = 0, scoreBonus = 0, score = 0, lives = 3,
        dash = 0, recharge = 0, immunity = 0, objects = {}, effects = {}
    }, Flight)
end

function Flight:spawnRow()
    local safeLane = self.route
    self.route = clamp(safeLane + self.rng:random(-1, 1), 1, 7)
    self.row = self.row + 1
    local function laneX(lane) return 44 + (lane - 1) * 68 end
    local y = -44
    table.insert(self.objects, {ring = true, row = self.row, x = laneX(safeLane), y = y, r = 15})
    local lanes = {}
    for lane = 1, 7 do
        if lane ~= safeLane and lane ~= self.route then lanes[#lanes + 1] = lane end
    end
    local hazardCount = 2 + math.min(2, math.floor(self.distance / 420))
    for _ = 1, hazardCount do
        local lane = table.remove(lanes, self.rng:random(#lanes))
        table.insert(self.objects, {
            kind = self.rng:random(3), x = laneX(lane), y = y, r = 19,
            angle = (self.rng:random() - 0.5) * 0.5
        })
    end
end

function Flight:boost()
    if self.state ~= "playing" or self.recharge > 0 then return false end
    self.dash, self.recharge = 0.22, 1.8
    return true
end

function Flight:update(dt, dx, dy)
    if self.state ~= "playing" then return end
    local p = self.player
    local speed = 94 + math.min(152, self.distance * 0.115)
    self.time = self.time + dt
    self.distance = self.distance + speed / 4.1 * dt
    self.immunity = math.max(0, self.immunity - dt)
    self.recharge = math.max(0, self.recharge - dt)

    local length = math.sqrt(dx * dx + dy * dy)
    if length > 0 and self.dash == 0 then
        p.facingX, p.facingY = dx / length, dy / length
    end
    if self.dash > 0 then
        p.x = p.x + p.facingX * 475 * dt
        p.y = p.y + p.facingY * 475 * dt
        self.dash = math.max(0, self.dash - dt)
    elseif length > 0 then
        p.x = p.x + dx / length * 271 * dt
        p.y = p.y + dy / length * 271 * dt
    end
    p.x = clamp(p.x, 19, self.width - 19)
    p.y = clamp(p.y, 140, self.height - 35)

    if self.distance >= self.nextRow then
        self:spawnRow()
        self.nextRow = self.nextRow + math.max(43, 55 - self.distance / 120)
    end

    for i = #self.effects, 1, -1 do
        local effect = self.effects[i]
        effect.life = effect.life - dt
        if effect.life <= 0 then table.remove(self.effects, i) end
    end

    for i = #self.objects, 1, -1 do
        local o = self.objects[i]
        o.y = o.y + speed * dt
        if (o.x - p.x)^2 + (o.y - p.y)^2 <= (o.r + 14)^2 then
            if o.ring then
                local multiplier = 1
                if o.row > self.lastRing then
                    self.combo = o.row == self.lastRing + 1 and self.combo + 1 or 1
                    self.lastRing = o.row
                    multiplier = math.min(5, self.combo)
                end
                self.rings = self.rings + 1
                self.scoreBonus = self.scoreBonus + 60 * multiplier
                self.effects[#self.effects + 1] = {x = o.x, y = o.y, life = 0.34, ring = true}
                table.remove(self.objects, i)
            elseif self.immunity == 0 and self.dash == 0 then
                self.lives = self.lives - 1
                self.combo = 0
                self.immunity = 1
                self.effects[#self.effects + 1] = {x = p.x, y = p.y, life = 0.34}
                table.remove(self.objects, i)
                if self.lives == 0 then
                    self.state = "lost"
                    break
                end
            end
        elseif o.y > self.height + 36 then
            if o.ring and o.row > self.lastRing then self.combo = 0 end
            table.remove(self.objects, i)
        end
    end

    if self.mode == "daily" and self.state == "playing" and self.distance >= self.dailyTarget then
        self.distance = self.dailyTarget
        self.state = "won"
    end
    self.score = math.floor(self.distance) + self.scoreBonus
end

return Flight
