
local PursuitEncounter = {}

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local function GetPosition(instance)
    if not instance then
        return nil
    end

    if instance:IsA("Model") then
        return instance:GetPivot().Position
    elseif instance:IsA("BasePart") then
        return instance.Position
    end

    return nil
end

local function HasLineOfSight(entity, context, targetPosition)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {
        entity.Model,
        context.Character
    }

    local origin = entity.Model:GetPivot().Position
    local direction = targetPosition - origin

    return workspace:Raycast(origin, direction, params) == nil
end

local function RunMinigame(config, context)
    local player = context.LocalPlayer
    local playerGui = player:WaitForChild("PlayerGui")

    local gui = Instance.new("ScreenGui")
    gui.Name = "PursuitMinigame"
    gui.ResetOnSpawn = false
    gui.Parent = playerGui

    local container = Instance.new("Frame")
    container.Size = UDim2.fromScale(0.55, 0.12)
    container.Position = UDim2.fromScale(0.225, 0.78)
    container.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
    container.Parent = gui

    local bar = Instance.new("Frame")
    bar.Size = UDim2.fromScale(1, 0.35)
    bar.Position = UDim2.fromScale(0, 0.3)
    bar.BackgroundColor3 = Color3.fromRGB(70, 70, 80)
    bar.Parent = container

    local target = Instance.new("Frame")
    target.Size = UDim2.fromScale(0.2, 1)
    target.BackgroundColor3 = Color3.fromRGB(80, 200, 120)
    target.Parent = bar

    local cursor = Instance.new("Frame")
    cursor.Size = UDim2.fromScale(0.035, 1)
    cursor.BackgroundColor3 = Color3.new(1, 1, 1)
    cursor.Parent = bar

    local energy = Instance.new("Frame")
    energy.Size = UDim2.fromScale(1, 0.12)
    energy.Position = UDim2.fromScale(0, 0.82)
    energy.BackgroundColor3 = Color3.fromRGB(80, 200, 120)
    energy.Parent = container

    local input = 0.5
    local targetPosition = 0
    local direction = 1
    local charge = 1
    local started = os.clock()

    local duration = config.Minigame.Duration
    local result = false

    local connection

    connection = UserInputService.InputChanged:Connect(function(event)
        if event.UserInputType == Enum.UserInputType.Touch
            or event.UserInputType == Enum.UserInputType.MouseMovement then

            local relative = (event.Position.X - bar.AbsolutePosition.X)
                / bar.AbsoluteSize.X

            input = math.clamp(relative, 0, 1)
        end
    end)

    while os.clock() - started < duration and charge > 0 do
        if not player.Character or not player.Character.Parent then
            break
        end

        local delta = task.wait()

        targetPosition += direction * delta * 0.45

        if targetPosition >= 0.8 then
            targetPosition = 0.8
            direction = -1
        elseif targetPosition <= 0 then
            targetPosition = 0
            direction = 1
        end

        cursor.Position = UDim2.fromScale(input, 0)
        target.Position = UDim2.fromScale(targetPosition, 0)

        local inside =
            input >= targetPosition
            and input <= targetPosition + 0.2

        if inside then
            charge = math.min(
                1,
                charge + config.Minigame.RecoveryRate * delta * 0.1
            )
        else
            charge -= config.Minigame.DrainRate * delta * 0.1
        end

        energy.Size = UDim2.fromScale(math.max(0, charge), 0.12)
    end

    if connection then
        connection:Disconnect()
    end

    gui:Destroy()

    result = charge > 0 and os.clock() - started >= duration

    return result
end

function PursuitEncounter.PursuitEncounter(entity, context)
    local config = entity.Config.Behavior

    local model = entity.Model
    local root = context.RootPart

    local detected = false
    local targetSpot = nil

    while entity:IsAlive() and not detected do
        if not root or not root.Parent then
            return
        end

        local hidingSpot = context.GetHidingSpot()

        local targetPosition

        if hidingSpot then
            targetPosition = GetPosition(hidingSpot)
        else
            targetPosition = root.Position
        end

        if targetPosition then
            local distance = (
                model:GetPivot().Position - targetPosition
            ).Magnitude

            if distance <= config.Detection.Range
                and HasLineOfSight(entity, context, targetPosition) then

                detected = true
                targetSpot = hidingSpot
            end
        end

        task.wait(0.15)
    end

    if not detected then
        return
    end

    local function GetCurrentTarget()
        local spot = context.GetHidingSpot()

        if spot then
            return GetPosition(spot)
        end

        if root and root.Parent then
            return root.Position
        end

        return nil
    end

    context.MoveTo(
        entity,
        GetCurrentTarget,
        config.Pursuit.Speed,
        config.Pursuit.StopDistance,
        function()
            return not entity:IsAlive()
        end
    )

    if not entity:IsAlive() then
        return
    end

    local hidingSpot = context.GetHidingSpot()

    if hidingSpot then
        local survived = RunMinigame(config, context)

        if not survived then
            context.Damage()
        end
    else
        context.Damage()
    end
end

return PursuitEncounter
