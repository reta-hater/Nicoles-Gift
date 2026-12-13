-- teleport persistence

local SCRIPT_URL = "https://raw.githubusercontent.com/reta-hater/Nicoles-Gift/refs/heads/main/src.lua"

local queueTeleport = queue_on_teleport

if type(queueTeleport) ~= "function" then
    queueTeleport = queueonteleport
end

if type(queueTeleport) ~= "function" and type(syn) == "table" then
    queueTeleport = syn.queue_on_teleport
end

-- Resolve teleport queue clearing function
local clearQueue = clearqueueonteleport

if type(clearQueue) ~= "function" then
    clearQueue = clear_teleport_queue
end

if type(clearQueue) ~= "function" then
    clearQueue = clearteleportqueue
end

if type(clearQueue) ~= "function" and type(syn) == "table" then
    clearQueue = syn.clearqueueonteleport
        or syn.clear_teleport_queue
        or syn.clearteleportqueue
end

if SCRIPT_URL ~= "PASTE_RAW_GITHUB_SCRIPT_URL_HERE"
    and type(queueTeleport) == "function"
then
    local queuedCode = string.format([[
        if not game:IsLoaded() then
            game.Loaded:Wait()
        end

        task.wait(2)

        local success, source = pcall(function()
            return game:HttpGet(%q)
        end)

        if not success then
            warn("[Nicole's Gift] Download failed:", source)
            return
        end

        local compiled, scriptFunction, compileError = pcall(
            loadstring,
            source
        )

        if not compiled or type(scriptFunction) ~= "function" then
            warn("[Nicole's Gift] Compilation failed:", compileError or scriptFunction)
            return
        end

        local executed, runtimeError = pcall(scriptFunction)

        if not executed then
            warn("[Nicole's Gift] Execution failed:", runtimeError)
        end
    ]], SCRIPT_URL)

    -- Clear previous queue BEFORE adding the new script
    if type(clearQueue) == "function" then
        local cleared, clearError = pcall(clearQueue)

        if cleared then
            print("[Nicole's Gift] Previous teleport queue cleared.")
        else
            warn("[Nicole's Gift] Queue clearing failed:", clearError)
        end
    else
        warn("[Nicole's Gift] Queue clearing unsupported by executor.")
    end

    -- Queue Nicole's Gift for the next teleport
    local success, err = pcall(queueTeleport, queuedCode)

    if success then
        print("[Nicole's Gift] Teleport execution queued.")
    else
        warn("[Nicole's Gift] Queue failed:", err)
    end
elseif type(queueTeleport) ~= "function" then
    warn("[Nicole's Gift] Teleport queue unavailable.")
end

if not game:IsLoaded() then
    game.Loaded:Wait()
end

task.wait(1)

-- vars

local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/deividcomsono/Obsidian/refs/heads/main/Library.lua"))()

local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local Workspace = game:GetService("Workspace")
local VirtualUser = game:GetService("VirtualUser")

local Modules = RS:WaitForChild("Modules")
local RM = require(Modules.Utility.RemoteManager)
local FarmConfig = require(Modules.Metadata.FarmConfig)
local GardenData = require(Modules.Utility.GardenData)

local lp = Players.LocalPlayer
local world = lp:WaitForChild("PlayerScripts"):WaitForChild("Client"):WaitForChild("World")
local gardenViewScript = world:WaitForChild("GardenView")
local produceViewScript = world:WaitForChild("ProduceView")

local cells = FarmConfig.GardenCapacity()
local produceFarms
local gardenFarms

local Options = Library.Options
Library.ToggleKeybind = Options.MenuKeybind

-- ver
local ver = "1.4.1"

-- changeable vars

local SEED = "Midnight Pumpkin Seed"
local BATCH = 5

-- movement

local STAND_CELL = 15
local WALK_TO_GARDENS = true
local ARRIVE_RADIUS = 3
local WALK_TIMEOUT = 25
local RETURN_HOME = true
local TELEPORT_FALLBACK = false
local STUCK_TIMEOUT = 2.0
local STUCK_PROGRESS = 0.2
local STUCK_JUMP_AFTER = 0.4
local FENCE_DETECTION_DISTANCE = 5
local FENCE_JUMP_COOLDOWN = 0.85
local GROUND_OFFSET = 3
local BUNNYHOP = true
local BUNNYHOP_STOP_DISTANCE = 4
local DEBUG_WALK = true
local lastBunnyhopAt = 0
local BUNNYHOP_COOLDOWN = 0.15

-- harvesting

local HARVEST_PER_FRAME = 10
local HARVEST_MAX_ATTEMPTS = 6
local HARVEST_PATIENCE = 1.5

-- produce

local PRODUCE_PER_FRAME = 25

-- auto farm

local AUTO_FARM_INTERVAL = 3
local PENDING_PLANT_TIMEOUT = 12
local CELL_MATCH_RADIUS = 2.75

local AutoFarmRunning = false
local AutoFarmRunId = 0
local PendingPlants = {}

-- anti afk

local ANTI_AFK = true
local ANTI_AFK_INTERVAL = 120     -- backup nudge every N seconds, in case Idled doesn't fire
local antiAfkConnection = nil
local antiAfkRunId = 0

-- a tiny virtual click: resets Roblox's idle timer without moving anything
local function nudge()
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new(0, 0))
    end)
end

local function startAntiAfk()
    if antiAfkConnection then
        return
    end

    antiAfkRunId += 1

    local runId = antiAfkRunId

    antiAfkConnection = lp.Idled:Connect(nudge)

    task.spawn(function()
        while antiAfkConnection and antiAfkRunId == runId do
            task.wait(ANTI_AFK_INTERVAL)

            if antiAfkConnection and antiAfkRunId == runId then
                nudge()
            end
        end
    end)
end

local function stopAntiAfk()
    antiAfkRunId += 1

    if antiAfkConnection then
        antiAfkConnection:Disconnect()
        antiAfkConnection = nil
    end
end

if ANTI_AFK then
    startAntiAfk()
end

-- loader

local Loading = Library:CreateLoading({
    Title = "Nicole's Gift",
    Icon = "rbxthumb://type=Asset&id=105118125154065&w=150&h=150",
    TotalSteps = 4
})

Loading:SetMessage("Initializing...")
Loading:SetDescription("Waiting for game to load...")
task.wait(1)

Loading:SetCurrentStep(1)
Loading:SetDescription("Loading configuration...")
task.wait(1)

Loading:SetCurrentStep(2)
Loading:ShowSidebarPage(true)

Loading.Sidebar:AddLabel("User: " .. lp.Name)
Loading.Sidebar:AddLabel("Version: " .. ver)
Loading.Sidebar:AddLabel("Checking executor capabilities..")

assert(type(filtergc) == "function", "filtergc not found")
assert(type(getgc) == "function", "getgc not found")
assert(type(getgenv) == "function", "getgenv not found")
assert(type(getrenv) == "function", "getrenv not found")
assert(type(getfenv) == "function", "getfenv not found")
assert(type(debug) == "table", "debug library not found")
assert(type(debug.getupvalues) == "function", "debug.getupvalues not found")
assert(type(debug.info) == "function", "debug.info not found")

Loading.Sidebar:AddLabel("filtergc: Available")
Loading.Sidebar:AddLabel("debug.getupvalues: Available")
Loading.Sidebar:AddLabel("debug.info: Available")
Loading.Sidebar:AddLabel("getgc: Available")
Loading.Sidebar:AddLabel("getgenv: Available")
Loading.Sidebar:AddLabel("getrenv: Available")

task.wait(1)

Loading:SetCurrentStep(3)
Loading:SetDescription("Loading functions...")
task.wait(1)

-- secondary funcs

local function inScript(f, scr)
    local ok, env = pcall(getfenv, f)

    if ok and type(env) == "table" and env.script == scr then
        return true
    end

    local okI, src = pcall(debug.info, f, "s")

    return okI
        and type(src) == "string"
        and src:find(scr:GetFullName(), 1, true) ~= nil
end

local function isFarmMap(t)
    for k, v in pairs(t) do
        if typeof(k) == "Instance"
            and type(v) == "table"
            and type(rawget(v, "views")) == "table"
        then
            return true
        end
    end

    return false
end

local function farmMapFromFunction(scr, fnName)
    for _, f in ipairs(filtergc("function", {
        Name = fnName,
        IgnoreExecutor = true
    })) do
        if inScript(f, scr) then
            for _, up in pairs(debug.getupvalues(f)) do
                if type(up) == "table" and isFarmMap(up) then
                    return up
                end
            end
        end
    end
end

local function waitFor(fn, timeout)
    local started = os.clock()
    local result = fn()

    while not result and os.clock() - started < timeout do
        task.wait(0.5)
        result = fn()
    end

    return result
end

produceFarms = waitFor(function()
    return farmMapFromFunction(produceViewScript, "syncFarm")
end, 20)

gardenFarms = waitFor(function()
    return farmMapFromFunction(gardenViewScript, "nearestRipe")
end, 20)

assert(produceFarms and gardenFarms, "registries not found yet")

local function cellFromView(view)
    local floor

    if typeof(view.pen) == "Instance" then
        floor = view.pen:GetAttribute("Floor")
    end

    if typeof(floor) ~= "CFrame" or not view.soil then
        return nil
    end

    local ok, worldPosition = pcall(function()
        return view.soil.Position
    end)

    if not ok or typeof(worldPosition) ~= "Vector3" then
        return nil
    end

    local localPosition = floor:PointToObjectSpace(worldPosition)

    if type(GardenData.CellAt) == "function" then
        local cellOK, cell = pcall(
            GardenData.CellAt,
            localPosition.X,
            localPosition.Z
        )

        if cellOK
            and type(cell) == "number"
            and cell % 1 == 0
            and cell >= 1
            and cell <= cells
        then
            return cell
        end
    end

    local bestCell
    local bestDistance = math.huge

    for cell = 1, cells do
        local success, soilPosition = pcall(GardenData.Soil, cell)

        if success and typeof(soilPosition) == "Vector3" then
            local distance = Vector2.new(
                localPosition.X - soilPosition.X,
                localPosition.Z - soilPosition.Z
            ).Magnitude

            if distance < bestDistance then
                bestDistance = distance
                bestCell = cell
            end
        end
    end

    if bestDistance <= CELL_MATCH_RADIUS then
        return bestCell
    end

    return nil
end

local function occupiedCellsForPen(penIndex)
    local occupied = {}

    for _, rec in pairs(gardenFarms) do
        if rec.owner == lp then
            for _, view in pairs(rec.views) do
                if view.penIndex == penIndex
                    and view.kind == "Plant"
                    and not view.gone
                then
                    local cell = cellFromView(view)

                    if not cell then
                        return nil, "Could not identify an existing plant's cell"
                    end

                    occupied[cell] = true
                end
            end
        end
    end

    local pending = PendingPlants[penIndex]
    local now = os.clock()

    if pending then
        for cell, sentAt in pairs(pending) do
            if occupied[cell] then
                pending[cell] = nil
            elseif now - sentAt < PENDING_PLANT_TIMEOUT then
                occupied[cell] = true
            else
                pending[cell] = nil
            end
        end
    end

    return occupied
end

local function emptyCellsForPen(penIndex)
    local occupied, err = occupiedCellsForPen(penIndex)

    if not occupied then
        warn(("Pen %d: skipping planting: %s"):format(penIndex, err))
        return nil
    end

    local empty = {}

    for cell = 1, cells do
        if not occupied[cell] then
            empty[#empty + 1] = cell
        end
    end

    return empty
end

-- PLANTS

local function ripePlants()
    local out = {}
    local now = workspace:GetServerTimeNow()

    for _, rec in pairs(gardenFarms) do
        if rec.owner == lp then
            for _, view in pairs(rec.views) do
                if view.kind == "Plant" and not view.gone then
                    local ok, progress = pcall(
                        GardenData.Progress,
                        view.entry,
                        rec.lists[view.penIndex] or {},
                        now
                    )

                    if ok and type(progress) == "number" and progress >= 1 then
                        out[#out + 1] = view
                    end
                end
            end
        end
    end

    return out
end

local function ripeIn(penIndex)
    local out = {}

    for _, view in ipairs(ripePlants()) do
        if view.penIndex == penIndex then
            out[#out + 1] = view
        end
    end

    return out
end

-- movement helpers

local function standPoint(group)
    local floor = group.pen and group.pen:GetAttribute("Floor")

    if typeof(floor) == "CFrame" then
        local ok, p = pcall(GardenData.Soil, STAND_CELL)

        if ok and typeof(p) == "Vector3" then
            return floor:PointToWorldSpace(p) + Vector3.new(0, GROUND_OFFSET, 0), true
        end
    end

    local sum = Vector3.zero

    for _, view in ipairs(group.views) do
        sum += view.soil.Position
    end

    return sum / #group.views + Vector3.new(0, GROUND_OFFSET, 0), false
end

local function flat(a, b)
    local d = a - b
    return Vector3.new(d.X, 0, d.Z).Magnitude
end

local function teleportTo(hrp, position)
    hrp.CFrame = CFrame.new(position)
    hrp.AssemblyLinearVelocity = Vector3.zero
end

local function myFarmModel()
    local worldModel = Workspace:FindFirstChild("World")
    local playerFolder = worldModel and worldModel:FindFirstChild("Player")

    if not playerFolder then
        return nil
    end

    for _, farm in ipairs(playerFolder:GetChildren()) do
        if farm:GetAttribute("OwnerId") == lp.UserId then
            return farm
        end
    end

    return nil
end

local warnedNoFence = false

local function getOwnedFenceParts()
    local farm = myFarmModel()
    local framPet = farm and farm:FindFirstChild("FramPet")
    local fenceRoot = framPet and framPet:FindFirstChild("Model")
    local parts = {}

    if fenceRoot then
        for _, object in ipairs(fenceRoot:GetDescendants()) do
            if object:IsA("UnionOperation")
                or (object:IsA("BasePart") and object.Name:lower():find("fence"))
            then
                parts[#parts + 1] = object
            end
        end
    end

    if #parts == 0 and not warnedNoFence then
        warnedNoFence = true
        warn("No fence parts found under your farm; relying on bunnyhop and the stuck-jump backup")
    end

    return parts
end

local function walkTo(char, goal, timeout, shouldContinue)
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local humanoid = char and char:FindFirstChildOfClass("Humanoid")

    if not (hrp and humanoid) then
        return false
    end

    local deadline = os.clock() + timeout
    local fenceParts = getOwnedFenceParts()
    local lastFenceJumpAt = 0
    local fenceRayParams = RaycastParams.new()
    fenceRayParams.FilterType = Enum.RaycastFilterType.Include
    fenceRayParams.FilterDescendantsInstances = fenceParts
    fenceRayParams.IgnoreWater = true

    local function running()
        return not shouldContinue or shouldContinue()
    end

    local function arrived()
        return flat(hrp.Position, goal) <= ARRIVE_RADIUS
    end

    local function feetY()
        local hip = humanoid.RigType == Enum.HumanoidRigType.R15
            and (humanoid.HipHeight + hrp.Size.Y / 2)
            or GROUND_OFFSET

        return hrp.Position.Y - hip
    end

    local function fenceAhead(targetPosition)
        if #fenceParts == 0 then
            return false
        end

        local offset = targetPosition - hrp.Position
        local direction = Vector3.new(offset.X, 0, offset.Z)

        if direction.Magnitude < 0.05 then
            return false
        end

        direction = direction.Unit * FENCE_DETECTION_DISTANCE

        local base = feetY()

        for _, height in ipairs({ 0.5, 1.5, 2.5, 3.5 }) do
            local origin = Vector3.new(hrp.Position.X, base + height, hrp.Position.Z)

            if Workspace:Raycast(origin, direction, fenceRayParams) then
                return true
            end
        end

        return false
    end

    local function forceFenceJump(targetPosition)
        if os.clock() - lastFenceJumpAt < FENCE_JUMP_COOLDOWN then
            return false
        end

        if not fenceAhead(targetPosition) then
            return false
        end

        lastFenceJumpAt = os.clock()
        humanoid.Jump = true
        humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
        humanoid:MoveTo(targetPosition)
        return true
    end

    local function bunnyhop()
        if not BUNNYHOP then
            return
        end

        if flat(hrp.Position, goal) <= BUNNYHOP_STOP_DISTANCE then
            return
        end

        local state = humanoid:GetState()

        local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
        local canJump = state == Enum.HumanoidStateType.Running
            or state == Enum.HumanoidStateType.Landed
            or state == Enum.HumanoidStateType.RunningNoPhysics

        if grounded
            and canJump
            and os.clock() - lastBunnyhopAt >= BUNNYHOP_COOLDOWN
        then
            lastBunnyhopAt = os.clock()
            humanoid.Jump = false
            humanoid.Jump = true
            humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end

    local function reportBlocker(position)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = { char }

        local offset = position - hrp.Position
        local direction = Vector3.new(offset.X, 0, offset.Z)

        if direction.Magnitude < 0.05 then
            print("stuck, but the target is right on top of us")
            return
        end

        local origin = Vector3.new(hrp.Position.X, feetY() + 1.5, hrp.Position.Z)
        local result = Workspace:Raycast(origin, direction.Unit * 4, params)

        if result then
            local part = result.Instance
            print(("stuck: blocked by %s | %s | size %s | top about %.1f studs above your feet"):format(
                part:GetFullName(),
                part.ClassName,
                tostring(part.Size),
                (part.Position.Y + part.Size.Y / 2) - feetY()
            ))
        else
            print("stuck, but nothing solid within 4 studs in front of you")
        end
    end

    local function moveToPoint(position, reachDistance, shouldJump)
        if shouldJump then
            humanoid.Jump = true
            humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
        end

        humanoid:MoveTo(position)

        local bestDistance = flat(hrp.Position, position)
        local lastProgressAt = os.clock()
        local reported = false

        while os.clock() < deadline
            and humanoid.Health > 0
            and running()
        do
            local distance = flat(hrp.Position, position)

            if distance <= reachDistance then
                return true
            end

            bunnyhop()

            if forceFenceJump(position) then
                lastProgressAt = os.clock()
            end

            if distance < bestDistance - STUCK_PROGRESS then
                bestDistance = distance
                lastProgressAt = os.clock()
            else
                local stuckFor = os.clock() - lastProgressAt

                if stuckFor >= STUCK_JUMP_AFTER
                    and os.clock() - lastFenceJumpAt >= FENCE_JUMP_COOLDOWN
                then
                    lastFenceJumpAt = os.clock()
                    humanoid.Jump = true
                    humanoid:MoveTo(position)
                end

                if DEBUG_WALK and stuckFor >= 1 and not reported then
                    reported = true
                    reportBlocker(position)
                end

                if stuckFor >= STUCK_TIMEOUT then
                    return false
                end
            end

            task.wait(0.1)
        end

        return flat(hrp.Position, position) <= reachDistance
    end

    local attempts = 0

    while not arrived()
        and os.clock() < deadline
        and attempts < 4
        and humanoid.Health > 0
        and running()
    do
        attempts += 1

        local path = PathfindingService:CreatePath({
            AgentRadius = 2,
            AgentHeight = 5,
            AgentCanJump = true
        })

        local ok = pcall(
            path.ComputeAsync,
            path,
            hrp.Position,
            goal - Vector3.new(0, GROUND_OFFSET, 0)
        )

        if ok and path.Status == Enum.PathStatus.Success then
            local waypoints = path:GetWaypoints()

            for index, waypoint in ipairs(waypoints) do
                if arrived() or not running() or os.clock() >= deadline then
                    break
                end

                local previousWaypoint = waypoints[index - 1]
                local heightDifference = previousWaypoint
                    and (waypoint.Position.Y - previousWaypoint.Position.Y)
                    or 0

                local shouldJump = waypoint.Action == Enum.PathWaypointAction.Jump
                    and heightDifference >= 0

                local reached = moveToPoint(waypoint.Position, 2.5, shouldJump)

                if not reached then
                    break
                end
            end
        else
            moveToPoint(goal, ARRIVE_RADIUS, false)
        end
    end

    return arrived()
end

local warnedFallback = false

local function goTo(list, settle, shouldContinue)
    local char = lp.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")

    if not hrp or (shouldContinue and not shouldContinue()) then
        return false
    end

    local goal, exact = standPoint({
        pen = list[1].pen,
        views = list
    })

    if not exact and not warnedFallback then
        warnedFallback = true
        warn("GardenData.Soil(STAND_CELL) didn't work, using the average of the ripe plants instead")
    end

    if flat(hrp.Position, goal) <= ARRIVE_RADIUS then
        task.wait(settle)
        return true
    end

    if WALK_TO_GARDENS then
        if walkTo(char, goal, WALK_TIMEOUT, shouldContinue) then
            task.wait(settle)
            return true
        end

        if shouldContinue and not shouldContinue() then
            return false
        end

        if not TELEPORT_FALLBACK then
            warn("couldn't walk to the garden")
            return false
        end

        warn("walking failed, teleporting instead")
    end

    teleportTo(hrp, goal)
    task.wait(settle)

    return true
end

-- main funcs

local function plantPen(pen, emptyCells, shouldContinue)
    local planted = 0

    for first = 1, #emptyCells, BATCH do
        if shouldContinue and not shouldContinue() then
            break
        end

        local list = {}

        for i = first, math.min(first + BATCH - 1, #emptyCells) do
            list[#list + 1] = { pen, emptyCells[i] }
        end

        local character = lp.Character or lp.CharacterAdded:Wait()
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        local backpack = lp:FindFirstChildOfClass("Backpack") or lp:WaitForChild("Backpack")
        local seedTool = backpack:FindFirstChild(SEED) or character:FindFirstChild(SEED)

        if not humanoid or not seedTool then
            warn("Plant failed: seed tool or Humanoid not found", pen, first)
            return planted, false
        end

        humanoid:EquipTool(seedTool)

        local ok, err = pcall(
            RM.Fire,
            "GardenPlant",
            SEED,
            list
        )

        humanoid:UnequipTools()

        if not ok then
            warn("plant failed:", pen, first, err)
            return planted, false
        end

        local pending = PendingPlants[pen]

        if not pending then
            pending = {}
            PendingPlants[pen] = pending
        end

        local sentAt = os.clock()

        for _, pair in ipairs(list) do
            pending[pair[2]] = sentAt
        end

        planted += #list
        task.wait()
    end

    return planted, true
end

local function plantEmptyCells(shouldContinue)
    local total = 0

    for _, pen in ipairs(FarmConfig.PensOf("Garden")) do
        if shouldContinue and not shouldContinue() then
            break
        end

        local empty = emptyCellsForPen(pen)

        if empty and #empty > 0 then
            local planted, ok = plantPen(pen, empty, shouldContinue)
            total += planted

            if not ok then
                break
            end
        end
    end

    return total
end

local function plantall()
    return plantEmptyCells()
end

-- produce

local function collectAllProduce(perFrame)
    perFrame = perFrame or PRODUCE_PER_FRAME

    local list = {}

    for _, rec in pairs(produceFarms) do
        if rec.owner == lp then
            for id, view in pairs(rec.views) do
                if view.model and not view.collecting then
                    list[#list + 1] = {
                        pen = view.penIndex,
                        id = id
                    }
                end
            end
        end
    end

    for i, item in ipairs(list) do
        RM.Fire("ProduceAction", "Collect", item.pen, item.id)

        if i % perFrame == 0 then
            task.wait()
        end
    end

    return #list
end

-- garden order

local function visitOrder(from)
    local byPen = {}

    for _, view in ipairs(ripePlants()) do
        local group = byPen[view.penIndex]

        if not group then
            group = {
                pen = view.pen,
                views = {},
                penIndex = view.penIndex
            }

            byPen[view.penIndex] = group
        end

        group.views[#group.views + 1] = view
    end

    local left = {}

    for _, group in pairs(byPen) do
        group.point = standPoint(group)
        left[#left + 1] = group
    end

    local order, here = {}, from

    while #left > 0 do
        local bestIndex, bestDistance = 1, math.huge

        for i, group in ipairs(left) do
            local distance = flat(group.point, here)

            if distance < bestDistance then
                bestIndex, bestDistance = i, distance
            end
        end

        local group = table.remove(left, bestIndex)
        order[#order + 1] = group.penIndex
        here = group.point
    end

    return order
end

-- harvesting

local function harvestAllRipe(settle, perFrame, maxAttempts, patience, shouldContinue)
    perFrame = perFrame or HARVEST_PER_FRAME
    maxAttempts = maxAttempts or HARVEST_MAX_ATTEMPTS
    patience = patience or HARVEST_PATIENCE

    local function running()
        return not shouldContinue or shouldContinue()
    end

    if not settle then
        local ok, ping = pcall(function()
            return lp:GetNetworkPing()
        end)

        settle = 0.25 + 2 * (ok and ping or 0.1)
    end

    local character = lp.Character
    local hrp = character and character:FindFirstChild("HumanoidRootPart")

    if not hrp then
        warn("no character")
        return 0
    end

    local home = hrp.CFrame
    local pens = visitOrder(hrp.Position)

    if #pens == 0 then
        return 0
    end

    for _, penIndex in ipairs(pens) do
        if not running() then
            break
        end

        local previous, stalls = math.huge, 0

        for attempt = 1, maxAttempts do
            if not running() then
                break
            end

            local list = ripeIn(penIndex)

            if #list == 0 then
                break
            end

            if #list >= previous then
                stalls += 1

                if stalls >= 2 then
                    warn(("pen %d: %d ripe plants aren't being harvested, moving on"):format(
                        penIndex,
                        #list
                    ))

                    task.wait(settle)
                    break
                end
            else
                stalls = 0
            end

            previous = #list

            if not goTo(list, settle, shouldContinue) then
                break
            end

            for i, view in ipairs(list) do
                if not running() then
                    break
                end

                RM.Fire(
                    "GardenAction",
                    "Harvest",
                    view.penIndex,
                    view.id
                )

                if i % perFrame == 0 then
                    task.wait()
                end
            end

            local deadline = os.clock() + patience

            while os.clock() < deadline
                and #ripeIn(penIndex) > 0
                and running()
            do
                task.wait(0.1)
            end
        end
    end

    if RETURN_HOME then
        local currentCharacter = lp.Character
        local currentHrp = currentCharacter
            and currentCharacter:FindFirstChild("HumanoidRootPart")

        if currentHrp then
            if WALK_TO_GARDENS then
                local returned = walkTo(
                    currentCharacter,
                    home.Position,
                    WALK_TIMEOUT
                )

                if not returned then
                    if TELEPORT_FALLBACK then
                        currentHrp.CFrame = home
                        currentHrp.AssemblyLinearVelocity = Vector3.zero
                    else
                        warn("couldn't walk back home")
                    end
                end
            else
                currentHrp.CFrame = home
                currentHrp.AssemblyLinearVelocity = Vector3.zero
            end
        end
    end

    local left = #ripePlants()

    print(("gardens visited: %d, still ripe afterwards: %d"):format(
        #pens,
        left
    ))

    return left
end

-- auto farm

local function startAutoFarm()
    if AutoFarmRunning then
        warn("Auto Farm is already running.")
        return
    end

    AutoFarmRunning = true
    AutoFarmRunId += 1

    local runId = AutoFarmRunId

    local function running()
        return AutoFarmRunning and AutoFarmRunId == runId
    end

    task.spawn(function()
        print("Auto Farm started.")

        while running() do
            local ok, err = pcall(function()
                local planted = plantEmptyCells(running)

                if not running() then
                    return
                end

                local remaining = harvestAllRipe(
                    nil,
                    HARVEST_PER_FRAME,
                    HARVEST_MAX_ATTEMPTS,
                    HARVEST_PATIENCE,
                    running
                )

                print(("Auto Farm cycle finished. Planted: %d | Ripe remaining: %d"):format(
                    planted,
                    remaining
                ))
            end)

            if not ok then
                warn("Auto Farm error:", err)
            end

            local deadline = os.clock() + AUTO_FARM_INTERVAL

            while running() and os.clock() < deadline do
                task.wait(0.1)
            end
        end

        print("Auto Farm stopped.")
    end)
end

local function stopAutoFarm()
    AutoFarmRunning = false
    AutoFarmRunId += 1

    print("Auto Farm stop requested.")
end

-- loader finish

Loading:SetCurrentStep(4)
Loading:SetDescription("Ready!")
task.wait(0.5)
Loading:Continue()

-- main window

local Window = Library:CreateWindow({
    Title = "Nicole's Gift",
    Footer = "version: " .. ver,
    Icon = "rbxthumb://type=Asset&id=105118125154065&w=150&h=150",
    NotifySide = "Right",
})

local Tabs = {
    Main = Window:AddTab("Garden", "sprout"),
    Autobuy = Window:AddTab("Auto Buy", "piggy-bank"),
    Stats = Window:AddTab("Stats", "line-chart"),
    ui_settings = Window:AddTab("UI Settings", "settings"),
}

-- main UI

local AutoFarmGroupbox = Tabs.Main:AddGroupbox({
    Side = "Left",
    Name = "Auto Farm",
    Description = "Automatically plant empty cells and harvest ripe plants."
})

AutoFarmGroupbox:AddLabel("Automatic Farming")

local AutoFarmToggle = AutoFarmGroupbox:AddToggle("AutoFarmEnabled", {
    Text = "Enable Auto Farm",
    Default = false,
    Tooltip = "Continuously plant empty cells and harvest ripe plants."
})

local AutoFarmSettings = AutoFarmToggle:AddSettings({
    Width = 270
})

local IntervalSlider = AutoFarmSettings:AddSlider("AutoFarmInterval", {
    Text = "Cycle Interval",
    Default = AUTO_FARM_INTERVAL,
    Min = 1,
    Max = 15,
    Rounding = 0,
    Suffix = "s"
})

local BatchSlider = AutoFarmSettings:AddSlider("PlantBatchSize", {
    Text = "Plant Batch Size",
    Default = BATCH,
    Min = 1,
    Max = cells,
    Rounding = 0
})

local WalkToggle = AutoFarmSettings:AddToggle("WalkToGardens", {
    Text = "Walk to Gardens",
    Default = WALK_TO_GARDENS
})

local ReturnToggle = AutoFarmSettings:AddToggle("ReturnHome", {
    Text = "Return Home",
    Default = RETURN_HOME
})

local FallbackToggle = AutoFarmSettings:AddToggle("TeleportFallback", {
    Text = "Teleport Fallback",
    Default = TELEPORT_FALLBACK
})

local BunnyhopToggle = AutoFarmSettings:AddToggle("Bunnyhop", {
    Text = "Bunnyhop While Walking",
    Default = BUNNYHOP
})

IntervalSlider:OnChanged(function(value)
    AUTO_FARM_INTERVAL = value
end)

BatchSlider:OnChanged(function(value)
    BATCH = math.clamp(math.floor(value), 1, cells)
end)

WalkToggle:OnChanged(function(value)
    WALK_TO_GARDENS = value
end)

ReturnToggle:OnChanged(function(value)
    RETURN_HOME = value
end)

FallbackToggle:OnChanged(function(value)
    TELEPORT_FALLBACK = value
end)

BunnyhopToggle:OnChanged(function(value)
    BUNNYHOP = value
end)

AutoFarmToggle:OnChanged(function(enabled)
    if enabled then
        startAutoFarm()
    else
        stopAutoFarm()
    end
end)

-- manual actions

AutoFarmGroupbox:AddLabel("Manual Actions")

AutoFarmGroupbox:AddButton({
    Text = "Plant Empty Cells",
    Func = function()
        task.spawn(plantall)
    end
})

AutoFarmGroupbox:AddButton({
    Text = "Harvest Ripe",
    Func = function()
        task.spawn(harvestAllRipe)
    end
})

AutoFarmGroupbox:AddButton({
    Text = "Collect All Produce",
    Func = function()
        task.spawn(collectAllProduce)
    end
})

-- debug UI

local DebugGroupbox = Tabs.ui_settings:AddGroupbox({
    Side = "Left",
    Name = "Debug",
    Description = "Change your UI!",
    IconName = "boxes",
})

DebugGroupbox:AddButton({
    Text = "Unload UI",
    Func = function()
        Library:Unload()
    end
})

local UtilityGroupbox = Tabs.ui_settings:AddGroupbox({
    Side = "Right",
    Name = "Utilities",
    Description = "Small helpers that run in the background."
})

local AntiAfkToggle = UtilityGroupbox:AddToggle("AntiAfk", {
    Text = "Anti-AFK",
    Default = ANTI_AFK,
    Tooltip = "Stops Roblox from kicking you for being idle."
})

UtilityGroupbox:AddLabel("Menu bind"):AddKeyPicker("MenuKeybind", {
    Default = "RightShift",
    NoUI = true,
    Text = "Menu keybind"
})

AntiAfkToggle:OnChanged(function(value)
    ANTI_AFK = value

    if value then
        startAntiAfk()
    else
        stopAntiAfk()
    end
end)

-- Save Manager UI

local SaveManager = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/deividcomsono/Obsidian/refs/heads/main/addons/SaveManager.lua"
))()

SaveManager:SetLibrary(Library)
SaveManager:IgnoreThemeSettings()
SaveManager:SetIgnoreIndexes({
    "MenuKeybind"
})
SaveManager:SetFolder("NicolesGift")
SaveManager:SetSubFolder(tostring(game.PlaceId))
SaveManager:BuildConfigSection(Tabs.ui_settings, "folder-cog")

Library:OnUnload(function()
    stopAutoFarm()
    stopAntiAfk()
end)

SaveManager:LoadAutoloadConfig()

print("Nicole's Gift loaded.")
