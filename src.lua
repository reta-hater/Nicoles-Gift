-- teleport persistence

local SCRIPT_URL = "https://raw.githubusercontent.com/reta-hater/Nicoles-Gift/refs/heads/main/src.lua"

local queueTeleport = queue_on_teleport

if type(queueTeleport) ~= "function" then
    queueTeleport = queueonteleport
end

if type(queueTeleport) ~= "function" and type(syn) == "table" then
    queueTeleport = syn.queue_on_teleport
end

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

    if type(clearQueue) == "function" then
        local cleared, clearError = pcall(clearQueue)
        if not cleared then
            warn("[Nicole's Gift] Queue clearing failed:", clearError)
        end
    end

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
local ScytheVFXModule = require(Modules.Effects.VFX)
local ScytheConfig = require(Modules.Metadata.ScytheConfig)
local SwingConfig = require(Modules.Metadata.SwingConfig)

local lp = Players.LocalPlayer
local world = lp:WaitForChild("PlayerScripts"):WaitForChild("Client"):WaitForChild("World")
local gardenViewScript = world:WaitForChild("GardenView")
local produceViewScript = world:WaitForChild("ProduceView")

local cells = FarmConfig.GardenCapacity()
local produceFarms
local gardenFarms

-- ver
local ver = "1.6.0"

-- changeable vars

local SEED = "Midnight Pumpkin Seed"
local BATCH = 5
local PLANT_BATCH_DELAY = 0.15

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
local FENCE_RING_SIZE = 12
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

-- sweep harvesting

local SWEEP_MODE = false
local SWEEP_FIRST_CELL = 13
local SWEEP_LAST_CELL = 18
local SWEEP_RANGE = 16
local SWEEP_BACK_RANGE = SWEEP_RANGE * 0.5
local SWEEP_STEP_DELAY = 0.08

-- auto farm

local AUTO_FARM_INTERVAL = 3
local PENDING_PLANT_TIMEOUT = 12
local CELL_MATCH_RADIUS = 2.75

local AutoFarmRunning = false
local AutoFarmRunId = 0
local PendingPlants = {}

-- anti AFK

local ANTI_AFK = true
local ANTI_AFK_INTERVAL = 120
local antiAfkConnection = nil
local antiAfkRunId = 0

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
assert(type(getfenv) == "function", "getfenv not found")
assert(type(debug) == "table", "debug library not found")
assert(type(debug.getupvalues) == "function", "debug.getupvalues not found")
assert(type(debug.info) == "function", "debug.info not found")

Loading.Sidebar:AddLabel("filtergc: Available")
Loading.Sidebar:AddLabel("debug.getupvalues: Available")
Loading.Sidebar:AddLabel("debug.info: Available")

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

assert(produceFarms and gardenFarms, "produce or garden registry not found yet")

local function resolveScytheStartSwing()
    local modules = ScytheVFXModule.Modules
    local scytheVFX = modules and modules.ScytheVFX
    local ownHandler = scytheVFX and scytheVFX.Own

    if type(ownHandler) ~= "function" then
        return nil
    end

    local ok, upvalues = pcall(debug.getupvalues, ownHandler)
    if not ok or type(upvalues) ~= "table" then
        return nil
    end

    local startSwing = upvalues[3]
    if type(startSwing) == "function" then
        return startSwing
    end

    for _, value in pairs(upvalues) do
        if type(value) == "function" then
            local nameOK, name = pcall(debug.info, value, "n")
            if nameOK and (name == "startSwing" or name == "v_u_156") then
                return value
            end
        end
    end

    return nil
end

local SCYTHE_COSMETIC_DURATION = math.max(
    0.15,
    math.min(
        tonumber(ScytheConfig.SwingTime) or 0.75,
        (tonumber(SwingConfig.Time) or 0.75) * 0.9
    )
)
local SCYTHE_COSMETIC_STEP = math.max(0.12, SCYTHE_COSMETIC_DURATION * 0.55)
local ScytheStartSwing = waitFor(resolveScytheStartSwing, 10)
local ScytheSwingQueue = 0
local ScytheSwingWorkerRunning = false
local ScytheSwingWarningShown = false

local function queueScytheCosmeticSwing()
    ScytheSwingQueue += 1

    if ScytheSwingWorkerRunning then
        return
    end

    ScytheSwingWorkerRunning = true

    task.spawn(function()
        while ScytheSwingQueue > 0 do
            ScytheSwingQueue -= 1

            local character = lp.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")

            if character and root then
                if not ScytheStartSwing then
                    ScytheStartSwing = resolveScytheStartSwing()
                end

                if ScytheStartSwing then
                    local ok, err = pcall(
                        ScytheStartSwing,
                        character,
                        SCYTHE_COSMETIC_DURATION,
                        true
                    )

                    if not ok and not ScytheSwingWarningShown then
                        ScytheSwingWarningShown = true
                        warn("Scythe cosmetic swing failed:", err)
                    end
                elseif not ScytheSwingWarningShown then
                    ScytheSwingWarningShown = true
                    warn("Scythe cosmetic swing unavailable: ScytheController has not registered its VFX handlers")
                end
            end

            task.wait(SCYTHE_COSMETIC_STEP)
        end

        ScytheSwingWorkerRunning = false
    end)
end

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
local printedFenceInfo = false

local function getOwnedFenceParts()
    local farm = myFarmModel()
    local framPet = farm and (
        farm:FindFirstChild("Fram Pet")
        or farm:FindFirstChild("FramPet")
        or farm:FindFirstChild("Fram Pet", true)
        or farm:FindFirstChild("FramPet", true)
    )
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

    if DEBUG_WALK and #parts > 0 and not printedFenceInfo then
        printedFenceInfo = true

        for _, part in ipairs(parts) do
            print(("fence part: %s | size %s"):format(part:GetFullName(), tostring(part.Size)))
        end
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

        direction = direction.Unit
        local knee = Vector3.new(hrp.Position.X, feetY() + 1.5, hrp.Position.Z)

        for _, part in ipairs(fenceParts) do
            if part.Parent then
                local half = part.Size * 0.5
                local localPoint = part.CFrame:PointToObjectSpace(knee)
                local clamped = Vector3.new(
                    math.clamp(localPoint.X, -half.X, half.X),
                    math.clamp(localPoint.Y, -half.Y, half.Y),
                    math.clamp(localPoint.Z, -half.Z, half.Z)
                )

                local closest = part.CFrame:PointToWorldSpace(clamped)
                local toFence = closest - knee
                local distance = toFence.Magnitude
                local smallestXZ = math.min(part.Size.X, part.Size.Z)

                if distance < 0.001 and smallestXZ < FENCE_RING_SIZE then
                    return true
                end

                if distance <= FENCE_DETECTION_DISTANCE then
                    local flatTo = Vector3.new(toFence.X, 0, toFence.Z)

                    if flatTo.Magnitude < 0.05
                        or flatTo.Unit:Dot(direction) > 0.3
                    then
                        return true
                    end
                end

                if smallestXZ < FENCE_RING_SIZE then
                    local localDirection = part.CFrame:VectorToObjectSpace(direction)
                    local crossesThinAxis

                    if part.Size.X <= part.Size.Z then
                        crossesThinAxis = math.abs(localDirection.X) > 0.15
                    else
                        crossesThinAxis = math.abs(localDirection.Z) > 0.15
                    end

                    if crossesThinAxis then
                        local padding = math.max(hrp.Size.X, hrp.Size.Z) * 0.75

                        for ahead = 0, FENCE_DETECTION_DISTANCE, 0.5 do
                            local probe = knee + direction * ahead
                            local probeLocal = part.CFrame:PointToObjectSpace(probe)

                            if math.abs(probeLocal.Y) <= half.Y + 0.35
                                and math.abs(probeLocal.X) <= half.X + padding
                                and math.abs(probeLocal.Z) <= half.Z + padding
                            then
                                return true
                            end
                        end
                    end
                end
            end
        end

        return false
    end

    local function forceFenceJump(targetPosition)
        if os.clock() - lastFenceJumpAt < FENCE_JUMP_COOLDOWN then
            return false
        end

        if humanoid.FloorMaterial == Enum.Material.Air then
            return false
        end

        if not fenceAhead(targetPosition) then
            return false
        end

        lastFenceJumpAt = os.clock()
        humanoid.Jump = false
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
                    and humanoid.FloorMaterial ~= Enum.Material.Air
                then
                    lastFenceJumpAt = os.clock()
                    humanoid.Jump = false
                    humanoid.Jump = true
                    humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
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
    local character = lp.Character or lp.CharacterAdded:Wait()
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local backpack = lp:FindFirstChildOfClass("Backpack") or lp:WaitForChild("Backpack")
    local seedTool = backpack:FindFirstChild(SEED) or character:FindFirstChild(SEED)

    if not humanoid or not seedTool then
        warn("Plant failed: seed tool or Humanoid not found", pen)
        return planted, false
    end

    humanoid:EquipTool(seedTool)

    if WALK_TO_GARDENS then
        local targetPosition

        for _, rec in pairs(gardenFarms) do
            if rec.owner == lp then
                for _, view in pairs(rec.views) do
                    if view.penIndex == pen and view.pen then
                        local floor = view.pen:GetAttribute("Floor")
                        local ok, soilPosition = pcall(GardenData.Soil, STAND_CELL)

                        if typeof(floor) == "CFrame"
                            and ok
                            and typeof(soilPosition) == "Vector3"
                        then
                            targetPosition = floor:PointToWorldSpace(soilPosition)
                                + Vector3.new(0, GROUND_OFFSET, 0)
                            break
                        end
                    end
                end
            end

            if targetPosition then
                break
            end
        end

        if targetPosition then
            local currentCharacter = lp.Character
            local reached = currentCharacter
                and walkTo(currentCharacter, targetPosition, WALK_TIMEOUT, shouldContinue)

            if not reached then
                local currentHrp = currentCharacter
                    and currentCharacter:FindFirstChild("HumanoidRootPart")

                if TELEPORT_FALLBACK and currentHrp then
                    teleportTo(currentHrp, targetPosition)
                else
                    warn(("Planting: couldn't walk to pen %d; sending plant requests from current position"):format(pen))
                end
            end
        end
    end

    for first = 1, #emptyCells, BATCH do
        if shouldContinue and not shouldContinue() then
            break
        end

        local list = {}
        for i = first, math.min(first + BATCH - 1, #emptyCells) do
            list[#list + 1] = { pen, emptyCells[i] }
        end

        local ok, err = pcall(RM.Fire, "GardenPlant", SEED, list)
        if not ok then
            warn("plant failed:", pen, first, err)
            humanoid:UnequipTools()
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

        if first + BATCH <= #emptyCells then
            task.wait(PLANT_BATCH_DELAY)
        end
    end

    humanoid:UnequipTools()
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

-- produce collection (kept as a separate manual action)

local PRODUCE_PER_FRAME = 25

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


local function sweepGardenGroups(from)
    local byPen = {}

    for _, rec in pairs(gardenFarms) do
        if rec.owner == lp then
            for _, view in pairs(rec.views) do
                if view.kind == "Plant" and not view.gone then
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
            end
        end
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
        order[#order + 1] = group
        here = group.point
    end

    return order
end

local function sweepCellPosition(group, cell)
    local floor = group.pen and group.pen:GetAttribute("Floor")
    if typeof(floor) ~= "CFrame" then
        return nil
    end

    local ok, soilPosition = pcall(GardenData.Soil, cell)
    if not ok or typeof(soilPosition) ~= "Vector3" then
        return nil
    end

    return floor:PointToWorldSpace(soilPosition)
        + Vector3.new(0, GROUND_OFFSET, 0)
end

local function moveToSweepCell(char, position, shouldContinue)
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then
        return false
    end

    if WALK_TO_GARDENS then
        return walkTo(char, position, WALK_TIMEOUT, shouldContinue)
    end

    teleportTo(hrp, position)
    return true
end

local function faceSweepDirection(hrp, fromPosition, toPosition)
    local offset = toPosition - fromPosition
    local flatDirection = Vector3.new(offset.X, 0, offset.Z)
    if flatDirection.Magnitude > 0.01 then
        hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flatDirection.Unit)
    end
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

                queueScytheCosmeticSwing()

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


local function sweepHarvestRipe(settle, perFrame, maxAttempts, patience, shouldContinue)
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
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not (hrp and humanoid) then
        warn("Sweep Mode: character is unavailable")
        return #ripePlants()
    end

    local backpack = lp:FindFirstChildOfClass("Backpack")
    local scythe
    for _, container in ipairs({ character, backpack }) do
        if container then
            for _, tool in ipairs(container:GetChildren()) do
                if tool:IsA("Tool") and tool.Name:lower():find("scythe", 1, true) then
                    scythe = tool
                    break
                end
            end
        end
        if scythe then
            break
        end
    end

    if not scythe then
        warn("Sweep Mode: no Scythe tool was found in Character or Backpack")
        return #ripePlants()
    end

    local equipOK, equipError = pcall(humanoid.EquipTool, humanoid, scythe)
    if not equipOK then
        warn("Sweep Mode: couldn't equip Scythe:", equipError)
        return #ripePlants()
    end

    local home = hrp.CFrame
    local groups = sweepGardenGroups(hrp.Position)
    local visited, totalSent = 0, 0

    for _, group in ipairs(groups) do
        if not running() then
            break
        end

        local penIndex = group.penIndex
        local stalls = 0

        for attempt = 1, maxAttempts do
            if not running() then
                break
            end

            local before = #ripeIn(penIndex)
            if before == 0 then
                break
            end

            local attempted = {}
            local sentThisAttempt = 0
            local routeFailed = false

            for cell = SWEEP_FIRST_CELL, math.min(SWEEP_LAST_CELL, cells) do
                if not running() then
                    break
                end

                local target = sweepCellPosition(group, cell)
                if not target then
                    warn(("Sweep Mode: couldn't calculate pen %d cell %d"):format(penIndex, cell))
                    routeFailed = true
                    break
                end

                local previousTarget
                if cell > SWEEP_FIRST_CELL then
                    previousTarget = sweepCellPosition(group, cell - 1)
                else
                    previousTarget = target - (group.pen:GetAttribute("Floor").LookVector * 2)
                end

                local currentCharacter = lp.Character
                if not moveToSweepCell(currentCharacter, target, running) then
                    if not TELEPORT_FALLBACK then
                        warn(("Sweep Mode: couldn't reach pen %d cell %d"):format(penIndex, cell))
                        routeFailed = true
                        break
                    end
                    currentCharacter = lp.Character
                    local currentHrp = currentCharacter and currentCharacter:FindFirstChild("HumanoidRootPart")
                    if not currentHrp then
                        routeFailed = true
                        break
                    end
                    teleportTo(currentHrp, target)
                end

                task.wait(SWEEP_STEP_DELAY)

                currentCharacter = lp.Character
                local currentHrp = currentCharacter and currentCharacter:FindFirstChild("HumanoidRootPart")
                if not currentHrp then
                    routeFailed = true
                    break
                end

                if cell < math.min(SWEEP_LAST_CELL, cells) then
                    local nextTarget = sweepCellPosition(group, cell + 1)
                    if nextTarget then
                        faceSweepDirection(currentHrp, target, nextTarget)
                    else
                        faceSweepDirection(currentHrp, previousTarget, target)
                    end
                else
                    faceSweepDirection(currentHrp, previousTarget, target)
                end

                local look = currentHrp.CFrame.LookVector
                local flatLook = Vector3.new(look.X, 0, look.Z)
                if flatLook.Magnitude > 0.001 then
                    flatLook = flatLook.Unit

                    for _, view in ipairs(ripeIn(penIndex)) do
                        if not running() then
                            break
                        end

                        if not attempted[view.id] and view.soil then
                            local offset = view.soil.Position - currentHrp.Position
                            local flatOffset = Vector3.new(offset.X, 0, offset.Z)
                            local directionDot = flatOffset.Magnitude > 0.001
                                and flatLook:Dot(flatOffset.Unit)
                                or 0
                            local inFront = directionDot > 0
                                and offset.Magnitude <= SWEEP_RANGE
                            local behind = directionDot < 0
                                and offset.Magnitude <= SWEEP_BACK_RANGE

                            if inFront or behind then
                                attempted[view.id] = true
                                local ok, err = pcall(
                                    RM.Fire,
                                    "GardenAction",
                                    "Harvest",
                                    view.penIndex,
                                    view.id
                                )
                                if ok then
                                    totalSent += 1
                                    sentThisAttempt += 1
                                    queueScytheCosmeticSwing()
                                else
                                    warn("Sweep harvest request failed:", err)
                                end

                                if sentThisAttempt > 0 and sentThisAttempt % perFrame == 0 then
                                    task.wait()
                                end
                            end
                        end
                    end
                end

                task.wait(SWEEP_STEP_DELAY)
            end

            local deadline = os.clock() + patience
            while os.clock() < deadline and #ripeIn(penIndex) > 0 and running() do
                task.wait(0.1)
            end

            local remaining = #ripeIn(penIndex)
            if remaining == 0 then
                break
            end

            if remaining >= before then
                stalls += 1
            else
                stalls = 0
            end

            if routeFailed or stalls >= 2 then
                warn(("Sweep Mode: pen %d still has %d ripe plants; moving on"):format(
                    penIndex,
                    remaining
                ))
                break
            end
        end

        visited += 1
    end

    if RETURN_HOME then
        local currentCharacter = lp.Character
        local currentHrp = currentCharacter and currentCharacter:FindFirstChild("HumanoidRootPart")
        if currentHrp then
            if WALK_TO_GARDENS then
                local returned = walkTo(currentCharacter, home.Position, WALK_TIMEOUT, running)
                if not returned then
                    if TELEPORT_FALLBACK then
                        currentHrp.CFrame = home
                        currentHrp.AssemblyLinearVelocity = Vector3.zero
                    else
                        warn("Sweep Mode: couldn't walk back home")
                    end
                end
            else
                currentHrp.CFrame = home
                currentHrp.AssemblyLinearVelocity = Vector3.zero
            end
        end
    end

    local currentCharacter = lp.Character
    local currentHumanoid = currentCharacter and currentCharacter:FindFirstChildOfClass("Humanoid")
    if currentHumanoid then
        currentHumanoid:UnequipTools()
    end

    local left = #ripePlants()
    print(("Sweep finished. Gardens visited: %d | Harvest requests: %d | Ripe remaining: %d"):format(
        visited,
        totalSent,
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

                local remaining
                if SWEEP_MODE then
                    remaining = sweepHarvestRipe(
                        nil,
                        HARVEST_PER_FRAME,
                        HARVEST_MAX_ATTEMPTS,
                        HARVEST_PATIENCE,
                        running
                    )
                else
                    remaining = harvestAllRipe(
                        nil,
                        HARVEST_PER_FRAME,
                        HARVEST_MAX_ATTEMPTS,
                        HARVEST_PATIENCE,
                        running
                    )
                end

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

local Options = Library.Options

-- UI settings

local MenuGroupbox = Tabs.ui_settings:AddGroupbox({
    Side = "Left",
    Name = "Menu",
    Description = "Configure the menu keybind."
})

MenuGroupbox:AddLabel("Menu bind"):AddKeyPicker("MenuKeybind", {
    Default = "RightShift",
    NoUI = true,
    Text = "Menu keybind"
})

Library.ToggleKeybind = Options.MenuKeybind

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

local PlantDelaySlider = AutoFarmSettings:AddSlider("PlantBatchDelay", {
    Text = "Plant Batch Delay",
    Default = PLANT_BATCH_DELAY,
    Min = 0,
    Max = 1,
    Rounding = 2,
    Suffix = "s"
})

local SweepToggle = AutoFarmSettings:AddToggle("SweepMode", {
    Text = "Sweep Mode (Cells 13-18)",
    Default = SWEEP_MODE,
    Tooltip = "Walk cells 13-18 with the Scythe equipped; harvest only ripe plants within 16 studs in front."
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

PlantDelaySlider:OnChanged(function(value)
    PLANT_BATCH_DELAY = math.max(0, value)
end)

SweepToggle:OnChanged(function(value)
    SWEEP_MODE = value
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
        task.spawn(function()
            if SWEEP_MODE then
                sweepHarvestRipe()
            else
                harvestAllRipe()
            end
        end)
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
    Tooltip = "Prevents idle disconnects."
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
