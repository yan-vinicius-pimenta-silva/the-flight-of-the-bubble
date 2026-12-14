local Flight = require("flight")
local lg = love.graphics
local width, height, left = 960, 640, 232

local ink = {0.90, 0.96, 0.99}
local dim = {0.57, 0.69, 0.79}
local frost = {0.47, 0.91, 0.98}
local amber = {1, 0.80, 0.39}
local rose = {1, 0.49, 0.49}
local surface = {0.06, 0.10, 0.16}
local fonts, art, music, sounds, flight
local selected, screen, date = 1, "menu", ""
local records, muted, accumulator, clock = {}, false, 0, 0
local buttons = {
    {title = "Voo livre", detail = "Supere seu recorde de altitude", mode = "endless", y = 342},
    {title = "Rota diária", detail = "Mesmo trajeto do dia · 1.200 m", mode = "daily", y = 414}
}

local function color(rgb, alpha)
    lg.setColor(rgb[1], rgb[2], rgb[3], alpha or 1)
end

local function label(value, x, y, font, clr, align, span)
    lg.setFont(fonts[font])
    color(clr)
    if align then lg.printf(value, x, y, span, align) else lg.print(value, x, y) end
end

local function loadImage(path, trim)
    local data = love.image.newImageData(path)
    local image = lg.newImage(data)
    image:setFilter("nearest", "nearest")
    local w, h = data:getDimensions()
    if not trim then return {image = image, w = w, h = h} end
    local x1, y1, x2, y2 = w, h, 0, 0
    for y = 0, h - 1 do
        for x = 0, w - 1 do
            local _, _, _, alpha = data:getPixel(x, y)
            if alpha > 0.1 then
                x1, y1 = math.min(x1, x), math.min(y1, y)
                x2, y2 = math.max(x2, x), math.max(y2, y)
            end
        end
    end
    if x1 > x2 or y1 > y2 then return {image = image, w = w, h = h} end
    local croppedWidth, croppedHeight = x2 - x1 + 1, y2 - y1 + 1
    return {image = image, quad = lg.newQuad(x1, y1, croppedWidth, croppedHeight, w, h),
        w = croppedWidth, h = croppedHeight}
end

local function sprite(asset, x, y, size, rotation)
    local scale = size / math.max(asset.w, asset.h)
    if asset.quad then
        lg.draw(asset.image, asset.quad, x, y, rotation or 0, scale, scale, asset.w / 2, asset.h / 2)
    else
        lg.draw(asset.image, x, y, rotation or 0, scale, scale, asset.w / 2, asset.h / 2)
    end
end

local function chirp(frequency)
    local rate, duration = 22050, 0.17
    local count = math.floor(rate * duration)
    local data = love.sound.newSoundData(count, rate, 16, 1)
    for i = 0, count - 1 do
        local t = i / rate
        data:setSample(i, math.sin(2 * math.pi * frequency * (t + t * t)) *
            math.min(1, i / 60) * (1 - i / count)^2 * 0.27)
    end
    return love.audio.newSource(data)
end

local function sound(source)
    if muted then return end
    source:stop()
    source:play()
end

local function day()
    return os.date("!%Y-%m-%d")
end

local function recordKey(mode)
    return mode == "daily" and date or "endless"
end

function love.load()
    fonts = {title = lg.newFont(49), heading = lg.newFont(29), name = lg.newFont(21),
        body = lg.newFont(16), small = lg.newFont(13), metric = lg.newFont(36)}
    art = {bubble = {}, obstacle = {}, sky = {}}
    for _, path in ipairs({"bubble1.png", "Bubble2.png", "Bubble3.png", "Bubble4.png"}) do
        art.bubble[#art.bubble + 1] = loadImage(path, true)
    end
    for _, path in ipairs({"COMETA1.png", "Rocket.png", "PLANE1.png"}) do
        art.obstacle[#art.obstacle + 1] = loadImage(path, true)
    end
    for _, path in ipairs({"day.png", "afternoon.png", "night.png"}) do
        art.sky[#art.sky + 1] = loadImage(path, false)
    end
    music = love.audio.newSource("song1.mp3", "stream")
    music:setLooping(true)
    music:setVolume(0.32)
    sounds = {ring = chirp(550), hit = chirp(125), dash = chirp(265)}
    for key, points in (love.filesystem.read("records.txt") or ""):gmatch("([%w-]+) (%d+)") do
        records[key] = tonumber(points)
    end
end

local function saveRecord()
    local key = recordKey(flight.mode)
    if flight.score <= (records[key] or 0) then return end
    records[key] = flight.score
    local lines = {}
    for id, points in pairs(records) do lines[#lines + 1] = id .. " " .. points end
    table.sort(lines)
    love.filesystem.write("records.txt", table.concat(lines, "\n"))
end

local function start(mode)
    date = day()
    local seed = mode == "daily" and tonumber((date:gsub("-", ""))) or love.math.random(1, 2147483647)
    flight = Flight.new(mode, love.math.newRandomGenerator(seed))
    screen, accumulator = "playing", 0
    music:stop()
    if not muted then music:play() end
end

local function axis(positive, negative)
    return (positive and 1 or 0) - (negative and 1 or 0)
end

function love.update(dt)
    clock = clock + math.min(dt, 0.10)
    if screen ~= "playing" then return end
    local kb = love.keyboard
    local dx = axis(kb.isDown("d", "right"), kb.isDown("a", "left"))
    local dy = axis(kb.isDown("s", "down"), kb.isDown("w", "up"))
    local rings, lives = flight.rings, flight.lives
    accumulator = accumulator + math.min(dt, 0.10)
    while accumulator >= Flight.step and flight.state == "playing" do
        flight:update(Flight.step, dx, dy)
        accumulator = accumulator - Flight.step
    end
    if flight.rings > rings then sound(sounds.ring) end
    if flight.lives < lives then sound(sounds.hit) end
    if flight.state ~= "playing" then
        screen = flight.state
        music:stop()
        saveRecord()
    end
end

local function sky()
    local layer = art.sky[(math.floor((flight and flight.distance or 0) / 400) % 3) + 1]
    lg.setScissor(left, 0, Flight.width, height)
    color(ink)
    lg.draw(layer.image, left - (height - Flight.width) / 2, 0, 0, height / layer.w, height / layer.h)
    color(surface, flight and 0.24 or 0.53)
    lg.rectangle("fill", left, 0, Flight.width, height)
    for i = 1, 30 do
        local x = left + ((i * 173) % Flight.width)
        local y = (i * 101 + (flight and flight.distance or clock * 12) * (0.9 + i % 3)) % height
        color(frost, 0.23 + (i % 3) * 0.10)
        lg.circle("fill", x, y, 1 + i % 2)
    end
    lg.setScissor()
end

local function ring(x, y)
    color(surface, 0.79)
    lg.circle("fill", x, y, 17)
    lg.setLineWidth(3)
    color(amber)
    lg.circle("line", x, y, 13)
    lg.setLineWidth(1)
    lg.polygon("fill", x, y - 6, x + 5, y, x, y + 6, x - 5, y)
end

local function runView()
    lg.setScissor(left, 0, Flight.width, height)
    for _, o in ipairs(flight.objects) do
        local x = left + o.x
        if o.ring then ring(x, o.y)
        else
            color(surface, 0.45)
            lg.circle("fill", x, o.y, 21)
            color(ink)
            sprite(art.obstacle[o.kind], x, o.y, 43, o.angle)
        end
    end
    for _, effect in ipairs(flight.effects) do
        color(effect.ring and amber or rose, effect.life / 0.34)
        lg.setLineWidth(3)
        lg.circle("line", left + effect.x, effect.y, 46 - 93 * effect.life)
        lg.setLineWidth(1)
    end
    local p = flight.player
    local px = left + p.x
    if flight.dash > 0 then
        for i = 5, 1, -1 do
            color(frost, 0.44 - i * 0.06)
            lg.circle("fill", px - p.facingX * 12 * i, p.y - p.facingY * 12 * i, 21 - i * 2)
        end
    end
    local alpha = flight.immunity > 0 and (0.38 + 0.62 * math.abs(math.sin(clock * 19))) or 1
    color(frost, 0.30 * alpha)
    lg.circle("fill", px, p.y, 24)
    color(ink, alpha)
    sprite(art.bubble[math.floor(flight.time * 9) % #art.bubble + 1], px, p.y, 35)
    lg.setScissor()
end

local function meter(x, y, value, tint)
    color(ink, 0.13)
    lg.rectangle("fill", x, y, 164, 5, 3)
    color(tint)
    lg.rectangle("fill", x, y, 164 * math.max(0, math.min(1, value)), 5, 3)
end

local function stat(name, value, x, y, tint)
    label(name, x, y, "small", dim)
    label(value, x, y + 17, "metric", tint or ink)
end

local function sidebar()
    color(frost, 0.3)
    lg.line(left, 0, left, height)
    lg.line(left + Flight.width, 0, left + Flight.width, height)
    label("GO BUBBLE!", 31, 41, "name", frost)
    label("SKY TRIALS", 32, 70, "small", dim)

    if flight and screen ~= "menu" then
        stat("ALTITUDE", math.floor(flight.distance) .. " m", 31, 137)
        stat("PONTUAÇÃO", tostring(flight.score), 31, 238, amber)
        label("INTEGRIDADE", 31, 344, "small", dim)
        for i = 1, 3 do
            color(i <= flight.lives and frost or dim, i <= flight.lives and 1 or 0.25)
            lg.circle("fill", 43 + (i - 1) * 26, 379, 8)
        end
        stat("ANÉIS", tostring(flight.rings), 761, 136)
        stat("COMBO", "×" .. math.min(5, flight.combo), 761, 237, amber)
        label(flight.recharge == 0 and "IMPULSO PRONTO" or "IMPULSO", 761, 344, "small", dim)
        meter(761, 368, 1 - flight.recharge / 1.8, frost)
        if flight.mode == "daily" then
            label("META DIÁRIA · 1.200 m", 761, 418, "small", dim)
            meter(761, 443, flight.distance / Flight.dailyTarget, amber)
        end
        label("RECORDE  " .. (records[recordKey(flight.mode)] or 0), 31, 543, "small", dim)
    else
        stat("RECORDE LIVRE", tostring(records.endless or 0), 31, 147, amber)
        stat("RECORDE DE HOJE", tostring(records[day()] or 0), 761, 147, amber)
        label("A rota muda à 00h UTC.", 761, 211, "small", dim)
    end

    label("WASD / SETAS", 31, 576, "small", dim)
    label("Mover", 31, 596, "body", ink)
    label("ESPAÇO · IMPULSO", 761, 546, "small", dim)
    label("ESC · PAUSA", 761, 571, "small", dim)
    label(muted and "M · ATIVAR SOM" or "M · SILENCIAR", 761, 596, "small", dim)
end

local function center(value, y, font, tint)
    label(value, left, y, font, tint, "center", Flight.width)
end

local function menu()
    sprite(art.bubble[math.floor(clock * 7) % #art.bubble + 1],
        width / 2, 114 + math.sin(clock * 3) * 7, 61, 0)
    center("The Flight of", 164, "title", ink)
    center("the Bubble", 217, "title", ink)
    center("Colete anéis, encadeie combos e cruze o céu.", 286, "body", frost)
    for i, button in ipairs(buttons) do
        color(surface, 0.88)
        lg.rectangle("fill", 300, button.y, 360, 61, 9)
        color(i == selected and frost or dim, i == selected and 0.9 or 0.54)
        lg.rectangle("line", 300, button.y, 360, 61, 9)
        label(button.title, 322, button.y + 7, "name", ink)
        label(button.detail, 322, button.y + 35, "small", dim)
        label(tostring(i), 624, button.y + 19, "body", frost)
    end
    center("Setas para escolher · ENTER para decolar", 512, "small", ink)
end

function love.draw()
    color(surface)
    lg.clear(surface[1], surface[2], surface[3])
    sky()
    if screen == "menu" then
        color(ink)
        menu()
    else
        runView()
        if screen ~= "playing" then
            color(surface, 0.92)
            lg.rectangle("fill", left + 23, 202, Flight.width - 46, 223, 15)
            color(frost, 0.54)
            lg.rectangle("line", left + 23, 202, Flight.width - 46, 223, 15)
            if screen == "paused" then
                center("Voo em pausa", 251, "heading", ink)
                center("ESC para voltar · Q para o menu", 322, "body", frost)
            else
                center(screen == "won" and "Rota concluída!" or "A bolha estourou", 236, "heading", ink)
                center(flight.score .. " pontos · " .. flight.rings .. " anéis", 296, "name", amber)
                center("ENTER para repetir · ESC para o menu", 359, "body", frost)
            end
        end
    end
    sidebar()
end

function love.keypressed(key)
    if key == "m" then
        muted = not muted
        if muted then
            music:pause()
            for _, source in pairs(sounds) do source:stop() end
        elseif screen == "playing" then
            music:play()
        end
    elseif screen == "menu" then
        if key == "up" or key == "down" then selected = 3 - selected
        elseif key == "return" then start(buttons[selected].mode)
        elseif key == "1" then selected = 1; start("endless")
        elseif key == "2" then selected = 2; start("daily")
        elseif key == "escape" then love.event.quit() end
    elseif screen == "playing" then
        if key == "space" and flight:boost() then sound(sounds.dash)
        elseif key == "escape" then screen = "paused"; music:pause() end
    elseif screen == "paused" then
        if key == "escape" then
            screen = "playing"
            if not muted then music:play() end
        elseif key == "q" then screen = "menu"; music:stop() end
    elseif key == "return" then
        start(flight.mode)
    elseif key == "escape" then
        screen = "menu"
    end
end

function love.mousepressed(x, y, button)
    if screen ~= "menu" or button ~= 1 or x < 300 or x > 660 then return end
    for i, choice in ipairs(buttons) do
        if y >= choice.y and y <= choice.y + 61 then
            selected = i
            start(choice.mode)
            return
        end
    end
end

function love.focus(focused)
    if not focused and screen == "playing" then
        screen = "paused"
        music:pause()
    end
end
