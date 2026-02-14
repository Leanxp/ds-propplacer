-- Core Detection and Initialization
local Core = nil
local CoreType = nil

-- Initialize Core based on configuration (after Config is loaded)
local function InitializeCore()
    if Core then return end -- Already initialized
    
    CoreType = (Config and Config.Core) or 'vorp'
    
    if CoreType == 'vorp' then
        if GetResourceState('vorp_core') == 'started' then
            Core = exports.vorp_core:GetCore()
        else
            print('^1[ds-propplacer] ERROR: vorp_core no está iniciado. Cambiando a RSG-Core...^7')
            CoreType = 'rsg'
        end
    end
    
    if CoreType == 'rsg' or not Core then
        if GetResourceState('rsg-core') == 'started' then
            Core = exports['rsg-core']:GetCoreObject()
            CoreType = 'rsg'
        else
            print('^1[ds-propplacer] ERROR: No se encontró ningún core (vorp_core o rsg-core). El script puede no funcionar correctamente.^7')
        end
    end
end

-- Initialize core after a short delay to ensure Config is loaded
Citizen.CreateThread(function()
    Wait(100) -- Wait for Config to load
    InitializeCore()
end)

local AllProps = {}
local SpawnedProps = {}
local lastPlacedPropId = nil
local PromptPlacerGroup = GetRandomIntInRange(0, 0xffffff)
local CancelPrompt, SetPrompt, RotateLeftPrompt, RotateRightPrompt, RaisePrompt, LowerPrompt
local PitchUpPrompt, PitchDownPrompt, RollLeftPrompt, RollRightPrompt
local GroundSnapPrompt, MoveForwardPrompt, MoveBackwardPrompt, MoveLeftPrompt, MoveRightPrompt

local function Notify(msg, nType, duration)
    nType = nType or 'inform'
    if GetResourceState('ox_lib') == 'started' then
        exports.ox_lib:notify({ title = 'Prop Placer', description = msg, type = nType, duration = duration or 5000 })
    else
        if not Core then InitializeCore() end -- Ensure core is initialized
        if CoreType == 'vorp' and Core then
            Core.NotifyObjective(msg, duration or 5000)
        elseif CoreType == 'rsg' and Core then
            TriggerEvent('RSGCore:Notify', msg, nType, duration or 5000)
        end
    end
end

-- Prompts registration
local function RegisterPrompt(name, control, holdMode, standardMode)
    local prompt = PromptRegisterBegin()
    PromptSetControlAction(prompt, control)
    PromptSetText(prompt, CreateVarString(10, 'LITERAL_STRING', name))
    PromptSetEnabled(prompt, true)
    PromptSetVisible(prompt, true)
    if holdMode then PromptSetHoldMode(prompt, true) end
    if standardMode then PromptSetStandardMode(prompt, true) end
    PromptSetGroup(prompt, PromptPlacerGroup)
    PromptRegisterEnd(prompt)
    return prompt
end

Citizen.CreateThread(function()
    SetPrompt = RegisterPrompt('Confirmar', 0x07CE1E61, true, false)
    CancelPrompt = RegisterPrompt('Cancelar', 0xF84FA74F, true, false)
    RotateLeftPrompt = RegisterPrompt('Girar Izq', 0xA65EBAB4, false, true)
    RotateRightPrompt = RegisterPrompt('Girar Der', 0xDEB34313, false, true)
    RaisePrompt = RegisterPrompt('Subir', 0x6319DB71, false, true)
    LowerPrompt = RegisterPrompt('Bajar', 0x05CA7C52, false, true)
    RollLeftPrompt = RegisterPrompt('Roll Izq', 0xDE794E3E, false, true)
    RollRightPrompt = RegisterPrompt('Roll Der', 0xCEFD9220, false, true)
    PitchUpPrompt = RegisterPrompt('Pitch Arriba', 0xE30CD707, false, true)
    PitchDownPrompt = RegisterPrompt('Pitch Abajo', 0xB2F377E8, false, true)
    GroundSnapPrompt = RegisterPrompt('Ajustar Suelo', 0x430593AA, false, true)
    -- Controles de movimiento (WASD)
    MoveForwardPrompt = RegisterPrompt('Mover Adelante', 0x8FD015D8, false, true)  -- W / Flecha Arriba
    MoveBackwardPrompt = RegisterPrompt('Mover Atrás', 0xD27782E3, false, true)    -- S / Flecha Abajo
    MoveLeftPrompt = RegisterPrompt('Mover Izquierda', 0x7065027D, false, true)     -- A / Flecha Izquierda
    MoveRightPrompt = RegisterPrompt('Mover Derecha', 0xB4E465B4, false, true)     -- D / Flecha Derecha
end)

local function RequestAndLoadModel(model)
    if not IsModelInCdimage(model) then return false end
    RequestModel(model)
    while not HasModelLoaded(model) do Wait(0) end
    return true
end

function PropPlacer(proptype, ObjectModel, isEditing, existingData)
    local myPed = PlayerPedId()
    local PropHash = type(ObjectModel) == "number" and ObjectModel or GetHashKey(ObjectModel)

    if not RequestAndLoadModel(PropHash) then
        Notify('Modelo no válido: '..ObjectModel, 'error')
        return
    end

    local heading, pitch, roll, currentPos
    local pedPos = GetEntityCoords(myPed)
    local forward = GetEntityForwardVector(myPed)
    
    if isEditing and existingData then
        heading = existingData.h or 0.0
        pitch = existingData.p or 0.0
        roll = existingData.r or 0.0
        currentPos = vector3(existingData.x, existingData.y, existingData.z)
    else
        heading = GetEntityHeading(myPed)
        pitch = 0.0
        roll = 0.0
        currentPos = pedPos + forward * 2.5
    end

    local tempObj = CreateObject(PropHash, currentPos.x, currentPos.y, currentPos.z, false, false, false)
    SetEntityAlpha(tempObj, 180)
    SetEntityCollision(tempObj, false, false)
    FreezeEntityPosition(tempObj, true)
    
    if not isEditing then
        PlaceObjectOnGroundProperly(tempObj)
        currentPos = GetEntityCoords(tempObj)
    end

    while true do
        Wait(0)
        PromptSetActiveGroupThisFrame(PromptPlacerGroup, CreateVarString(10, 'LITERAL_STRING', isEditing and "Editando Objeto" or "Colocando Objeto"))

        local moveSpeed = 0.01
        local horizontalMoveSpeed = 0.02
        
        -- Deshabilitar movimiento del jugador mientras se coloca el objeto
        DisableControlAction(0, 0x8FD015D8, true) -- W
        DisableControlAction(0, 0xD27782E3, true) -- S
        DisableControlAction(0, 0x7065027D, true) -- A
        DisableControlAction(0, 0xB4E465B4, true) -- D
        
        -- Movimiento vertical (arriba/abajo) - Usando las teclas de rotación cuando se mantiene Shift
        local isShiftPressed = IsControlPressed(0, 0x8FFC75D6) -- Left Shift
        if isShiftPressed then
            if IsControlPressed(1, 0x6319DB71) then currentPos = vector3(currentPos.x, currentPos.y, currentPos.z + moveSpeed) end
            if IsControlPressed(1, 0x05CA7C52) then currentPos = vector3(currentPos.x, currentPos.y, currentPos.z - moveSpeed) end
        end
        
        -- Movimiento horizontal relativo al jugador usando WASD
        local pedHeading = GetEntityHeading(myPed)
        local radHeading = math.rad(pedHeading)
        local forwardX = math.sin(radHeading) * horizontalMoveSpeed
        local forwardY = math.cos(radHeading) * horizontalMoveSpeed
        local rightX = math.cos(radHeading) * horizontalMoveSpeed
        local rightY = -math.sin(radHeading) * horizontalMoveSpeed
        
        -- W - Mover adelante
        if IsDisabledControlPressed(0, 0x8FD015D8) then
            currentPos = vector3(currentPos.x + forwardX, currentPos.y + forwardY, currentPos.z)
        end
        -- S - Mover atrás
        if IsDisabledControlPressed(0, 0xD27782E3) then
            currentPos = vector3(currentPos.x - forwardX, currentPos.y - forwardY, currentPos.z)
        end
        -- A - Mover izquierda
        if IsDisabledControlPressed(0, 0x7065027D) then
            currentPos = vector3(currentPos.x - rightX, currentPos.y - rightY, currentPos.z)
        end
        -- D - Mover derecha
        if IsDisabledControlPressed(0, 0xB4E465B4) then
            currentPos = vector3(currentPos.x + rightX, currentPos.y + rightY, currentPos.z)
        end
        
        -- Movimiento vertical sin Shift (compatibilidad con el sistema anterior)
        if not isShiftPressed then
            if IsControlPressed(1, 0x6319DB71) then currentPos = vector3(currentPos.x, currentPos.y, currentPos.z + moveSpeed) end
            if IsControlPressed(1, 0x05CA7C52) then currentPos = vector3(currentPos.x, currentPos.y, currentPos.z - moveSpeed) end
        end
        
        -- Rotación
        if IsControlPressed(1, 0xA65EBAB4) then heading = heading - 1.5 end
        if IsControlPressed(1, 0xDEB34313) then heading = heading + 1.5 end
        if IsControlPressed(1, 0xDE794E3E) then roll = roll - 1.5 end
        if IsControlPressed(1, 0xCEFD9220) then roll = roll + 1.5 end
        if IsControlPressed(1, 0xE30CD707) then pitch = pitch + 1.5 end
        if IsControlPressed(1, 0xB2F377E8) then pitch = pitch - 1.5 end

        if IsControlJustPressed(1, 0x430593AA) then
            PlaceObjectOnGroundProperly(tempObj)
            currentPos = GetEntityCoords(tempObj)
            Notify('Ajustado al suelo', 'success', 2000)
        end

        SetEntityCoordsNoOffset(tempObj, currentPos.x, currentPos.y, currentPos.z, false, false, false)
        SetEntityRotation(tempObj, pitch, roll, heading, 2, true)

        if PromptHasHoldModeCompleted(SetPrompt) then
            -- IMPORTANTE: Usamos GetEntityCoords con el objeto ya rotado y posicionado
            local finalCoords = GetEntityCoords(tempObj)
            if isEditing then
                TriggerServerEvent('ds-propplacer:server:updateProp', existingData.id, finalCoords, heading, pitch, roll)
            else
                TriggerServerEvent('ds-propplacer:server:newProp', proptype, finalCoords, heading, pitch, roll, PropHash)
            end
            DeleteEntity(tempObj)
            break
        end

        if PromptHasHoldModeCompleted(CancelPrompt) then
            DeleteEntity(tempObj)
            break
        end
    end
end

-- Sync Events
RegisterNetEvent('ds-propplacer:client:updatePropData', function(props)
    -- Only update if props actually changed
    local propsChanged = false
    if #AllProps ~= #props then
        propsChanged = true
    else
        -- Check if any prop changed
        for i = 1, #props do
            local newProp = props[i]
            local oldProp = AllProps[i]
            if not oldProp or 
               tonumber(oldProp.id) ~= tonumber(newProp.id) or
               oldProp.x ~= newProp.x or
               oldProp.y ~= newProp.y or
               oldProp.z ~= newProp.z or
               oldProp.hash ~= newProp.hash then
                propsChanged = true
                break
            end
        end
    end
    
    -- Only update if there are actual changes
    if propsChanged then
        -- Find props that were removed
        local existingIds = {}
        for i = 1, #props do
            existingIds[tonumber(props[i].id)] = true
        end
        
        -- Remove props that no longer exist
        for id, propData in pairs(SpawnedProps) do
            if not existingIds[id] then
                if DoesEntityExist(propData.obj) then
                    DeleteEntity(propData.obj)
                end
                SpawnedProps[id] = nil
            end
        end
        
        -- Update AllProps
        AllProps = props
    end
    -- If no changes, don't do anything to avoid flickering
end)

RegisterNetEvent('ds-propplacer:client:removePropObject', function(propid)
    local id = tonumber(propid)
    if SpawnedProps[id] then
        if DoesEntityExist(SpawnedProps[id].obj) then
            DeleteEntity(SpawnedProps[id].obj)
        end
        SpawnedProps[id] = nil
    end
    for i = #AllProps, 1, -1 do
        if tonumber(AllProps[i].id) == id then
            table.remove(AllProps, i)
        end
    end
end)

RegisterNetEvent('ds-propplacer:client:propPlaced', function(id)
    lastPlacedPropId = id
    Notify('Objeto guardado. ID: '..id, 'success')
end)

-- Request props from server when client is ready
Citizen.CreateThread(function()
    Wait(5000) -- Wait for everything to initialize
    TriggerServerEvent('ds-propplacer:server:requestProps')
end)

-- Main Loop for Spawning (Corregido para evitar que se suban)
CreateThread(function()
    while true do
        Wait(1000)
        local pos = GetEntityCoords(PlayerPedId())
        for i = 1, #AllProps do
            local p = AllProps[i]
            local propPos = vector3(p.x, p.y, p.z)
            local id = tonumber(p.id)
            local distance = #(pos - propPos)
            
            if distance < 70.0 then
                if not SpawnedProps[id] then
                    -- Spawn new prop
                    if RequestAndLoadModel(p.hash) then
                        local obj = CreateObject(p.hash, p.x, p.y, p.z, false, false, false)
                        SetEntityRotation(obj, p.p or 0.0, p.r or 0.0, p.h or 0.0, 2, true)
                        SetEntityCoordsNoOffset(obj, p.x, p.y, p.z, false, false, false)
                        FreezeEntityPosition(obj, true)
                        SpawnedProps[id] = {obj = obj, x = p.x, y = p.y, z = p.z, h = p.h, p = p.p, r = p.r}
                    end
                else
                    -- Update existing prop if position/rotation changed (without deleting)
                    local existing = SpawnedProps[id]
                    if DoesEntityExist(existing.obj) then
                        local needsUpdate = false
                        if existing.x ~= p.x or existing.y ~= p.y or existing.z ~= p.z then
                            needsUpdate = true
                        end
                        if existing.h ~= p.h or existing.p ~= p.p or existing.r ~= p.r then
                            needsUpdate = true
                        end
                        
                        if needsUpdate then
                            SetEntityCoordsNoOffset(existing.obj, p.x, p.y, p.z, false, false, false)
                            SetEntityRotation(existing.obj, p.p or 0.0, p.r or 0.0, p.h or 0.0, 2, true)
                            existing.x = p.x
                            existing.y = p.y
                            existing.z = p.z
                            existing.h = p.h
                            existing.p = p.p
                            existing.r = p.r
                        end
                    else
                        -- Object was deleted somehow, respawn it
                        SpawnedProps[id] = nil
                    end
                end
            else
                -- Remove prop if too far
                if SpawnedProps[id] then
                    if DoesEntityExist(SpawnedProps[id].obj) then 
                        DeleteEntity(SpawnedProps[id].obj) 
                    end
                    SpawnedProps[id] = nil
                end
            end
        end
    end
end)

-- Commands & Menu
RegisterCommand('proplist', function()
    if GetResourceState('ox_lib') == 'started' then
        -- Use ox_lib menu if available
        local options = {}
        for i = 1, #AllProps do
            local prop = AllProps[i]
            table.insert(options, {
                title = 'Objeto: ' .. (prop.proptype or 'Prop'),
                description = 'ID: ' .. prop.id,
                icon = 'box',
                onSelect = function()
                    exports.ox_lib:registerContext({
                        id = 'prop_opt_' .. prop.id,
                        title = 'Opciones ID: ' .. prop.id,
                        menu = 'prop_list_menu',
                        options = {
                            {
                                title = 'Modificar Posición',
                                icon = 'arrows-up-down-left-right',
                                onSelect = function()
                                    PropPlacer(prop.proptype, prop.hash, true, prop)
                                end
                            },
                            {
                                title = 'Teletransportarse',
                                icon = 'location-dot',
                                onSelect = function()
                                    SetEntityCoords(PlayerPedId(), prop.x, prop.y, prop.z + 1.0)
                                end
                            },
                            {
                                title = 'Eliminar',
                                icon = 'trash',
                                onSelect = function()
                                    TriggerServerEvent('ds-propplacer:server:removeProp', prop.id)
                                end
                            }
                        }
                    })
                    exports.ox_lib:showContext('prop_opt_' .. prop.id)
                end
            })
        end
        exports.ox_lib:registerContext({id = 'prop_list_menu', title = 'Lista de Objetos', options = options})
        exports.ox_lib:showContext('prop_list_menu')
    else
        -- Fallback: Show list in chat
        local propCount = #AllProps
        if propCount == 0 then
            Notify('No hay objetos colocados', 'inform')
            return
        end
        
        Notify('Total de objetos: ' .. propCount, 'inform', 3000)
        print('^3[ds-propplacer] Lista de objetos (' .. propCount .. '):^7')
        
        for i = 1, math.min(propCount, 20) do -- Limit to 20 to avoid spam
            local prop = AllProps[i]
            print(string.format('^6[%d]^7 Tipo: %s | ID: %s | Pos: %.2f, %.2f, %.2f', 
                i, 
                prop.proptype or 'Prop', 
                prop.id, 
                prop.x or 0, 
                prop.y or 0, 
                prop.z or 0
            ))
        end
        
        if propCount > 20 then
            print('^3... y ' .. (propCount - 20) .. ' objetos más.^7')
        end
        
        print('^3Usa /delprop [ID] para eliminar un objeto^7')
        print('^3Usa /placeprop [tipo] [modelo] para colocar un objeto^7')
    end
end)

RegisterCommand('placeprop', function(_, args)
    if args[1] and args[2] then 
        PropPlacer(args[1], args[2], false) 
    else
        Notify('Uso: /placeprop [tipo] [modelo]', 'error')
    end
end)

RegisterCommand('delprop', function(_, args)
    local id = args[1] and tonumber(args[1]) or nil
    if id then TriggerServerEvent('ds-propplacer:server:removeProp', id) end
end)
