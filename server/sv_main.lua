-- Load Config explicitly (fallback if shared_scripts doesn't work)
local function LoadConfig()
    if Config then return Config end -- Already loaded from shared_scripts
    
    local configFile = LoadResourceFile(GetCurrentResourceName(), 'config.lua')
    if configFile then
        local configFunc = load(configFile)
        if configFunc then
            return configFunc()
        end
    end
    
    -- Return default config if loading fails
    return {
        Core = 'vorp',
        AdminGroups = {'admin', 'god'},
        AllowedSteamIDs = {},
        ServerOwnerCharIdentifier = nil
    }
end

local Config = LoadConfig()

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

-- Notify helper
local function Notify(src, msg, nType)
    nType = nType or 'inform'
    if GetResourceState('ox_lib') == 'started' then
        TriggerClientEvent('ox_lib:notify', src, { title = 'Prop Placer', description = msg, type = nType, duration = 7000 })
    else
        if not Core then InitializeCore() end -- Ensure core is initialized
        if CoreType == 'vorp' and Core then
            Core.NotifyObjective(src, msg, 7000)
        elseif CoreType == 'rsg' and Core then
            TriggerClientEvent('RSGCore:Notify', src, msg, nType, 7000)
        end
    end
end

-- Permissions Check (compatible with both cores)
local function hasPermission(src)
    if not Core then InitializeCore() end -- Ensure core is initialized
    
    local group = nil
    local identifier = nil
    
    if CoreType == 'vorp' and Core then
        local User = Core.getUser(src)
        if not User then return false end
        
        local Character = User.getUsedCharacter
        if not Character or not Character.charIdentifier then return false end
        
        group = Character.group
        identifier = Character.charIdentifier
    elseif CoreType == 'rsg' and Core then
        local Player = Core.Functions.GetPlayer(src)
        if not Player then return false end
        
        group = Player.PlayerData.group
        identifier = Player.PlayerData.citizenid
    else
        return false
    end
    
    -- Check Admin Groups
    if Config and Config.AdminGroups then
        for _, allowedGroup in ipairs(Config.AdminGroups) do
            if group == allowedGroup then return true end
        end
    end

    -- Check Character Identifier / CitizenID
    if Config and Config.ServerOwnerCharIdentifier and identifier == Config.ServerOwnerCharIdentifier then return true end

    -- Check Steam IDs
    local identifiers = GetPlayerIdentifiers(src)
    if Config and Config.AllowedSteamIDs then
        for _, id in ipairs(identifiers) do
            for _, allowedId in ipairs(Config.AllowedSteamIDs) do
                if id == allowedId then return true end
            end
        end
    end

    return false
end

local function SyncPropsToClients(target)
    local targetId = target or -1
    TriggerClientEvent('ds-propplacer:client:updatePropData', targetId, AllProps)
end

-- Load all props from DB
local propsLoaded = false
local function LoadPropsFromDB()
    exports.oxmysql:query('SELECT * FROM ds_props', {}, function(result)
        AllProps = {}
        if result then
            for i = 1, #result do
                local propData = json.decode(result[i].properties)
                if propData then
                    propData.id = tonumber(result[i].propid)
                    table.insert(AllProps, propData)
                end
            end
            print('^2[ds-propplacer] Cargados ' .. #AllProps .. ' objetos de la base de datos.^7')
        end
        propsLoaded = true
        
        -- Sync after a delay to ensure everything is ready
        Citizen.CreateThread(function()
            Wait(2000) -- Wait 2 seconds after loading
            print('^2[ds-propplacer] Sincronizando ' .. #AllProps .. ' objetos con todos los jugadores...^7')
            SyncPropsToClients() -- Sync to all players
        end)
    end)
end

Citizen.CreateThread(function()
    while GetResourceState('oxmysql') ~= 'started' do
        Citizen.Wait(100)
    end
    Wait(1000) -- Additional wait to ensure mysql is fully ready
    LoadPropsFromDB()
end)

-- Register player loaded events (register both to ensure compatibility)
RegisterNetEvent('vorp:SelectedCharacter', function()
    local src = source
    Citizen.CreateThread(function()
        Wait(1000) -- Wait for player to be fully loaded
        if propsLoaded then
            SyncPropsToClients(src)
        end
    end)
end)

RegisterNetEvent('RSGCore:PlayerLoaded', function()
    local src = source
    Citizen.CreateThread(function()
        Wait(1000) -- Wait for player to be fully loaded
        if propsLoaded then
            SyncPropsToClients(src)
        end
    end)
end)

-- Also sync when player connects (fallback)
AddEventHandler('playerConnecting', function()
    local src = source
    Citizen.CreateThread(function()
        Wait(3000) -- Wait for player to fully connect
        if propsLoaded then
            SyncPropsToClients(src)
        end
    end)
end)

-- Request props from server (client can request when ready)
RegisterNetEvent('ds-propplacer:server:requestProps', function()
    local src = source
    if propsLoaded then
        SyncPropsToClients(src)
    end
end)

-- Sync props when resource starts for already connected players
Citizen.CreateThread(function()
    Wait(8000) -- Wait longer for everything to initialize (mysql, cores, etc)
    if propsLoaded then
        print('^2[ds-propplacer] Sincronizando ' .. #AllProps .. ' objetos con todos los jugadores conectados...^7')
        SyncPropsToClients() -- Sync to all players
    end
end)

-- Periodic sync for newly connected players (every 60 seconds as backup, only for new players)
-- Note: We don't sync existing props periodically to avoid flickering
-- Players will get props when they connect via the events above

-- Create New Prop (compatible with both cores)
RegisterServerEvent('ds-propplacer:server:newProp', function(proptype, position, heading, pitch, roll, hash)
    local src = source
    if not hasPermission(src) then return end

    if not Core then InitializeCore() end -- Ensure core is initialized
    
    local identifier = nil
    
    if CoreType == 'vorp' and Core then
        local User = Core.getUser(src)
        if not User then return end
        
        local Character = User.getUsedCharacter
        if not Character or not Character.charIdentifier then return end
        
        identifier = Character.charIdentifier
    elseif CoreType == 'rsg' and Core then
        local Player = Core.Functions.GetPlayer(src)
        if not Player then return end
        
        identifier = Player.PlayerData.citizenid
    else
        return
    end
    
    local propId = math.random(111111, 999999)
    
    local PropData = {
        id = propId,
        proptype = proptype or "prop",
        x = position.x,
        y = position.y,
        z = position.z,
        h = heading or 0.0,
        p = pitch or 0.0,
        r = roll or 0.0,
        hash = hash,
        builder = identifier,
        buildtime = os.time()
    }

    table.insert(AllProps, PropData)
    
    exports.oxmysql:insert('INSERT INTO ds_props (properties, propid, citizenid, proptype) VALUES (?, ?, ?, ?)', {
        json.encode(PropData),
        propId,
        identifier,
        proptype or "prop"
    }, function(id)
        if id then
            SyncPropsToClients()
            TriggerClientEvent('ds-propplacer:client:propPlaced', src, propId)
        end
    end)
end)

-- Update Existing Prop
RegisterServerEvent('ds-propplacer:server:updateProp', function(propid, position, heading, pitch, roll)
    local src = source
    if not hasPermission(src) then return end
    
    local targetId = tonumber(propid)
    local foundIndex = nil
    
    for i = 1, #AllProps do
        if tonumber(AllProps[i].id) == targetId then
            foundIndex = i
            break
        end
    end
    
    if foundIndex then
        AllProps[foundIndex].x = position.x
        AllProps[foundIndex].y = position.y
        AllProps[foundIndex].z = position.z
        AllProps[foundIndex].h = heading
        AllProps[foundIndex].p = pitch
        AllProps[foundIndex].r = roll
        
        exports.oxmysql:execute('UPDATE ds_props SET properties = ? WHERE propid = ?', {
            json.encode(AllProps[foundIndex]),
            targetId
        }, function(result)
            -- Forzar a los clientes a recrear el objeto con la nueva posición
            TriggerClientEvent('ds-propplacer:client:removePropObject', -1, targetId)
            SyncPropsToClients()
            Notify(src, 'Objeto actualizado correctamente', 'success')
        end)
    end
end)

-- Remove Prop
RegisterServerEvent('ds-propplacer:server:removeProp', function(propid)
    local src = source
    if not hasPermission(src) then return end
    
    local targetId = tonumber(propid)
    if not targetId then return end

    exports.oxmysql:execute('DELETE FROM ds_props WHERE propid = ?', {targetId}, function(result)
        if result and result.affectedRows > 0 then
            for i = #AllProps, 1, -1 do
                if tonumber(AllProps[i].id) == targetId then
                    table.remove(AllProps, i)
                    break
                end
            end
            TriggerClientEvent('ds-propplacer:client:removePropObject', -1, targetId)
            SyncPropsToClients()
            Notify(src, 'Objeto eliminado correctamente', 'success')
        end
    end)
end)
