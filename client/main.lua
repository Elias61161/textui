-- TextUI Client-side Script
-- Handles 2D text UI displays and 3D world text markers

-- Initialize configuration
Config.Players = Config.Players or {}

-- Current displayed text UI data
local currentTextUI = nil

-- Valid alignment positions for text UI
local validAlignments = {
  "top-left", "top-right", "bottom-left", "bottom-right",
  "top-center", "bottom-center", "center", "center-left", "center-right"
}

-- Display a text UI element
function displayTextUI(text, key, alignment)
  -- Use default key if not provided
  if not key and Config.DefaultKey then
    key = Config.DefaultKey.Key
  end
  
  -- Store current text UI data
  currentTextUI = {
    text = text,
    key = key
  }
  
  -- Validate and set alignment
  if not alignment or not table.includes(validAlignments, alignment) then
    alignment = Config.DefaultAlign
  end
  
  -- Send to NUI
  SendNUIMessage({
    action = "textUI",
    show = true,
    key = key,
    text = text,
    align = alignment
  })
end

exports("displayTextUI", displayTextUI)

-- Change the text of currently displayed text UI
function changeText(text, key)
  if not key and Config.DefaultKey then
    key = Config.DefaultKey.Key
  end
  
  SendNUIMessage({
    action = "textUIUpdate",
    key = key,
    text = text
  })
end

exports("changeText", changeText)

-- Hide the text UI
function hideTextUI()
  SendNUIMessage({
    action = "textUI",
    show = false
  })
  currentTextUI = nil
end

exports("hideTextUI", hideTextUI)

-- Create a 3D text UI on a player
function create3DTextUIOnPlayers(playerId, options)
  if Config.Players[playerId] then
    return -- Already exists
  end
  
  local player = GetPlayerFromServerId(options.id)
  local playerPed = GetPlayerPed(player)
  
  Config.Players[playerId] = {
    data = {
      id = playerId,
      ped = playerPed,
      displayDist = options.displayDist,
      interactDist = options.interactDist,
      enableKeyClick = options.enableKeyClick,
      keyNum = options.keyNum,
      keyNum2 = options.keyNum2,
      key = options.key,
      text = options.text,
      job = options.job or "all"
    },
    onKeyClick = function()
      if options.triggerData then
        if options.triggerData.isServer then
          TriggerServerEvent(options.triggerData.triggerName, options.triggerData.args)
        else
          TriggerEvent(options.triggerData.triggerName, options.triggerData.args)
        end
      end
    end,
    onKeyClick2 = function()
      if options.triggerData2 then
        if options.triggerData2.isServer then
          TriggerServerEvent(options.triggerData2.triggerName, options.triggerData2.args)
        else
          TriggerEvent(options.triggerData2.triggerName, options.triggerData2.args)
        end
      end
    end
  }
end

exports("create3DTextUIOnPlayers", create3DTextUIOnPlayers)

-- Delete 3D text UI from a player
function DeleteDrawText3DOnPlayers(playerId)
  if Config.Players[playerId] then
    Config.Players[playerId] = nil
    SendNUIMessage({
      action = "hide3DText",
      id = playerId
    })
  end
end

exports("DeleteDrawText3DOnPlayers", DeleteDrawText3DOnPlayers)

-- Create a 3D text UI at a coordinate
function create3DTextUI(areaId, options)
  if Config.Areas[areaId] then
    return -- Already exists
  end
  
  local areaData = {
    id = areaId,
    type = "3dtext",
    coords = options.coords,
    displayDist = options.displayDist,
    interactDist = options.interactDist,
    enableKeyClick = options.enableKeyClick,
    keyNum = options.keyNum,
    key = options.key,
    text = options.text,
    job = options.job or "all",
    canInteract = options.canInteract or function() return true end,
    invokingResource = options.invokingResource or ""
  }
  
  Config.Areas[areaId] = {
    data = areaData,
    onKeyClick = function()
      if options.triggerData then
        if options.triggerData.isServer then
          TriggerServerEvent(options.triggerData.triggerName, options.triggerData.args)
        else
          TriggerEvent(options.triggerData.triggerName, options.triggerData.args)
        end
      end
    end
  }
end

exports("create3DTextUI", create3DTextUI)

-- Delete a 3D text UI area
function DeleteDrawText3D(areaId)
  if Config.Areas[areaId] then
    Config.Areas[areaId] = nil
    SendNUIMessage({
      action = "hide3DText",
      id = areaId
    })
  end
end

exports("DeleteDrawText3D", DeleteDrawText3D)

-- Update text of a 3D text UI
function update3DTextUI(areaId, newText)
  Config.Areas[areaId].data.text = newText
  
  SendNUIMessage({
    action = "update3DText2",
    id = areaId,
    key = Config.Areas[areaId].data.key,
    text = newText
  })
end

exports("update3DTextUI", update3DTextUI)

-- Filter areas based on distance
function filterAreasByDistance()
  local filteredAreas = table.deepclone(Config.Areas)
  local playerCoords = GetEntityCoords(PlayerPedId())
  
  for areaId, area in pairs(filteredAreas) do
    if area.data.type == "3dtext" then
      if not area.data.displayDist then
        Debug("No displayDist")
      else
        local distance = #(area.data.coords - playerCoords)
        
        if distance > area.data.interactDist and distance <= area.data.displayDist then
          -- Check for duplicate nearby markers
          local duplicateId, duplicateArea = table.find(filteredAreas, function(item, key)
            local itemCoords = vec3(item.data.coords.x, item.data.coords.y, item.data.coords.z)
            local targetCoords = vec3(area.data.coords.x, area.data.coords.y, area.data.coords.z)
            return #(itemCoords - targetCoords) < 2
          end)
          
          if duplicateId then
            SendNUIMessage({
              action = "hide3DText",
              id = duplicateId
            })
            filteredAreas[duplicateId] = nil
          end
        end
      end
    end
  end
  
  return filteredAreas
end

-- State variables for text UI cycling
local textUIItems = {}
local selectedTextUIIndex = 1
local lastTextUISwitch = 0
local switchCooldown = 150
local textUICallbacks = {}
local lastTextUIHash = nil
local lastTextUISelectedIndex = 1

-- State variables for 3D text cycling
local text3DItems = {}
local selected3DIndex = 1
local last3DSwitch = 0
local text3DCallbacks = {}
local last3DHash = nil
local last3DSelectedIndex = 1

-- Cached UI state
local cachedTextUIState = {}
local cached3DTextState = {}
local nuiHidden = false

-- Main thread for handling text UI and 3D text display
CreateThread(function()
  while true do
    local sleepTime = 250
    local playerCoords = GetEntityCoords(PlayerPedId())
    local filteredAreas = filterAreasByDistance()
    
    local currentTextUIItems = {}
    local current3DItems = {}
    
    for areaId, area in pairs(filteredAreas) do
      local distance = #(area.data.coords - playerCoords)
      
      if area.data.type == "3dtext" then
        local shouldDisplay = true
        
        if area.data.displayDist and distance > area.data.displayDist then
          shouldDisplay = false
        end
        
        if IsScreenFadedOut() or IsPauseMenuActive() then
          shouldDisplay = false
        end
        
        if shouldDisplay then
          local canInteract = true
          if area.data.canInteract then
            canInteract = area.data.canInteract()
          end
          
          if canInteract then
            if area.data.job ~= "all" and area.data.job ~= GetJobName() then
              SendNUIMessage({
                action = "hide3DText",
                id = areaId
              })
            else
              sleepTime = 0
              local success, screenX, screenY = GetScreenCoordFromWorldCoord(
                area.data.coords.x,
                area.data.coords.y,
                area.data.coords.z
              )
              
              if distance <= area.data.interactDist then
                -- Within interaction distance
                text3DCallbacks[areaId] = area.onKeyClick
                table.insert(current3DItems, {
                  id = areaId,
                  key = area.data.key,
                  keyNum = area.data.keyNum,
                  text = area.data.text,
                  x = screenX,
                  y = screenY
                })
                
                local needsUpdate = false
                if not cachedTextUIState[areaId] then
                  cachedTextUIState[areaId] = {
                    key = area.data.key,
                    text = area.data.text,
                    type = "text"
                  }
                  needsUpdate = true
                elseif cachedTextUIState[areaId].key ~= area.data.key or 
                       cachedTextUIState[areaId].text ~= area.data.text then
                  cachedTextUIState[areaId].key = area.data.key
                  cachedTextUIState[areaId].text = area.data.text
                  needsUpdate = true
                end
                
                if needsUpdate then
                  SendNUIMessage({
                    action = "update3DText",
                    key = area.data.key,
                    text = area.data.text,
                    id = areaId,
                    type = "text"
                  })
                end
                
                SendNUIMessage({
                  action = "show3DText",
                  id = areaId,
                  x = screenX,
                  y = screenY,
                  type = "text",
                  key = area.data.key,
                  text = area.data.text
                })
              else
                -- Outside interaction distance, show SVG icon
                local needsUpdate = false
                if cachedTextUIState[areaId] and cachedTextUIState[areaId].type ~= "svg" then
                  cachedTextUIState[areaId] = { type = "svg" }
                  needsUpdate = true
                elseif not cachedTextUIState[areaId] then
                  cachedTextUIState[areaId] = { type = "svg" }
                  needsUpdate = true
                end
                
                if needsUpdate then
                  SendNUIMessage({
                    action = "update3DText",
                    id = areaId,
                    type = "svg"
                  })
                end
                
                SendNUIMessage({
                  action = "show3DText",
                  id = areaId,
                  x = screenX,
                  y = screenY,
                  type = "svg"
                })
              end
            end
          else
            SendNUIMessage({
              action = "hide3DText",
              id = areaId
            })
          end
        else
          SendNUIMessage({
            action = "hide3DText",
            id = areaId
          })
        end
      end
      
      if area.data.type == "textui" then
        if distance <= area.data.dist then
          local canInteract = true
          if area.data.canInteract then
            canInteract = area.data.canInteract()
          end
          
          if canInteract then
            if area.data.job == "all" or area.data.job == GetJobName() then
              sleepTime = 0
              textUICallbacks[areaId] = area.onKeyClick
              table.insert(currentTextUIItems, {
                id = areaId,
                key = area.data.key,
                keyNum = area.data.keyNum,
                text = area.data.text
              })
            end
          end
        end
      end
    end
    
    -- Handle text UI display
    if #currentTextUIItems > 0 then
      if selectedTextUIIndex > #currentTextUIItems then
        selectedTextUIIndex = 1
      end
      
      local itemsHash = {}
      for i = 1, #currentTextUIItems do
        itemsHash[#itemsHash + 1] = tostring(currentTextUIItems[i].id) .. ":" .. 
                                      currentTextUIItems[i].key .. ":" .. 
                                      currentTextUIItems[i].text
      end
      local hashString = table.concat(itemsHash, "|") .. "|count:" .. #currentTextUIItems
      
      local needsUpdate = false
      if hashString ~= lastTextUIHash then
        needsUpdate = true
        lastTextUIHash = hashString
      end
      
      if selectedTextUIIndex ~= lastTextUISelectedIndex then
        needsUpdate = true
        lastTextUISelectedIndex = selectedTextUIIndex
      end
      
      if needsUpdate then
        SendNUIMessage({
          action = "textUI",
          show = true,
          items = currentTextUIItems,
          selectedIndex = selectedTextUIIndex
        })
      end
      
      textUIItems = currentTextUIItems
    else
      if #textUIItems > 0 then
        if lastTextUIHash then
          SendNUIMessage({
            action = "textUI",
            show = false
          })
          lastTextUIHash = nil
        end
        
        textUIItems = {}
        selectedTextUIIndex = 1
        lastTextUISelectedIndex = 1
        textUICallbacks = {}
      end
    end
    
    -- Handle 3D text selection updates
    local visible3DIds = {}
    for i = 1, #current3DItems do
      visible3DIds[current3DItems[i].id] = true
    end
    
    -- Hide 3D texts that are no longer visible
    for i = 1, #text3DItems do
      local itemId = text3DItems[i].id
      if not visible3DIds[itemId] then
        SendNUIMessage({
          action = "hide3DText",
          id = itemId
        })
        text3DCallbacks[itemId] = nil
        cachedTextUIState[itemId] = nil
      end
    end
    
    if #current3DItems > 0 then
      if selected3DIndex > #current3DItems then
        selected3DIndex = 1
      end
      
      local itemsHash = {}
      for i = 1, #current3DItems do
        itemsHash[#itemsHash + 1] = tostring(current3DItems[i].id) .. ":" .. 
                                      current3DItems[i].key .. ":" .. 
                                      current3DItems[i].text
      end
      local hashString = table.concat(itemsHash, "|") .. "|count:" .. #current3DItems
      
      local needsUpdate = false
      if hashString ~= last3DHash then
        needsUpdate = true
        last3DHash = hashString
      end
      
      if selected3DIndex ~= last3DSelectedIndex then
        needsUpdate = true
        last3DSelectedIndex = selected3DIndex
      end
      
      if needsUpdate then
        for i = 1, #current3DItems do
          local isSelected = (i == selected3DIndex)
          SendNUIMessage({
            action = "update3DTextSelection",
            id = current3DItems[i].id,
            selected = isSelected
          })
        end
      end
      
      text3DItems = current3DItems
    else
      if #text3DItems > 0 then
        for i = 1, #text3DItems do
          SendNUIMessage({
            action = "update3DTextSelection",
            id = text3DItems[i].id,
            selected = false
          })
          SendNUIMessage({
            action = "hide3DText",
            id = text3DItems[i].id
          })
          text3DCallbacks[text3DItems[i].id] = nil
          cachedTextUIState[text3DItems[i].id] = nil
        end
        
        text3DItems = {}
        selected3DIndex = 1
        last3DSelectedIndex = 1
        text3DCallbacks = {}
        last3DHash = nil
      end
    end
    
    Wait(sleepTime)
  end
end)

-- Thread for handling text UI key presses and cycling
CreateThread(function()
  while true do
    local sleepTime = 0
    
    if #textUIItems > 0 then
      sleepTime = 0
      local currentTime = GetGameTimer()
      
      if currentTime - lastTextUISwitch > switchCooldown then
        local switched = false
        
        if IsControlJustPressed(0, 172) then -- Arrow up
          selectedTextUIIndex = selectedTextUIIndex - 1
          if selectedTextUIIndex < 1 then
            selectedTextUIIndex = #textUIItems
          end
          lastTextUISwitch = currentTime
          switched = true
        elseif IsControlJustPressed(0, 173) then -- Arrow down
          selectedTextUIIndex = selectedTextUIIndex + 1
          if selectedTextUIIndex > #textUIItems then
            selectedTextUIIndex = 1
          end
          lastTextUISwitch = currentTime
          switched = true
        end
        
        if switched then
          lastTextUISelectedIndex = selectedTextUIIndex
          SendNUIMessage({
            action = "textUI",
            show = true,
            items = textUIItems,
            selectedIndex = selectedTextUIIndex
          })
        end
      end
      
      -- Handle key press for selected item
      if selectedTextUIIndex > 0 and selectedTextUIIndex <= #textUIItems then
        local selectedItem = textUIItems[selectedTextUIIndex]
        if selectedItem and selectedItem.keyNum then
          if IsControlJustReleased(0, selectedItem.keyNum) then
            local callback = textUICallbacks[selectedItem.id]
            if callback then
              callback()
            end
          end
        end
      end
    end
    
    Wait(sleepTime)
  end
end)

-- Thread for handling 3D text key presses and cycling
CreateThread(function()
  while true do
    local sleepTime = 0
    
    if #text3DItems > 0 then
      sleepTime = 0
      local currentTime = GetGameTimer()
      
      if currentTime - last3DSwitch > switchCooldown then
        local switched = false
        
        if IsControlJustPressed(0, 172) then -- Arrow up
          selected3DIndex = selected3DIndex - 1
          if selected3DIndex < 1 then
            selected3DIndex = #text3DItems
          end
          last3DSwitch = currentTime
          switched = true
        elseif IsControlJustPressed(0, 173) then -- Arrow down
          selected3DIndex = selected3DIndex + 1
          if selected3DIndex > #text3DItems then
            selected3DIndex = 1
          end
          last3DSwitch = currentTime
          switched = true
        end
        
        if switched then
          last3DSelectedIndex = selected3DIndex
          for i = 1, #text3DItems do
            local isSelected = (i == selected3DIndex)
            SendNUIMessage({
              action = "update3DTextSelection",
              id = text3DItems[i].id,
              selected = isSelected
            })
          end
        end
      end
      
      -- Handle key press for selected item
      if selected3DIndex > 0 and selected3DIndex <= #text3DItems then
        local selectedItem = text3DItems[selected3DIndex]
        if selectedItem and selectedItem.keyNum then
          if IsControlJustReleased(0, selectedItem.keyNum) then
            local callback = text3DCallbacks[selectedItem.id]
            if callback then
              callback()
            end
          end
        end
      end
    end
    
    Wait(sleepTime)
  end
end)

-- Thread for handling player-based 3D text
CreateThread(function()
  while true do
    local sleepTime = 1000
    local playerCoords = GetEntityCoords(PlayerPedId())
    
    for playerId, player in pairs(Config.Players) do
      -- Update player coordinates
      player.data.coords = GetEntityCoords(player.data.ped)
      local distance = #(player.data.coords - playerCoords)
      
      if distance <= player.data.displayDist then
        sleepTime = 0
        local success, screenX, screenY = GetScreenCoordFromWorldCoord(
          player.data.coords.x,
          player.data.coords.y,
          player.data.coords.z
        )
        
        if distance <= player.data.interactDist then
          if not player.updatedNUI then
            player.updatedNUI = true
            SendNUIMessage({
              action = "update3DText",
              key = player.data.key,
              text = player.data.text,
              id = player.data.id,
              type = "text"
            })
          end
          
          SendNUIMessage({
            action = "show3DText",
            id = playerId,
            x = screenX,
            y = screenY,
            type = "text",
            key = player.data.key,
            text = player.data.text
          })
          
          if player.data.enableKeyClick then
            if player.data.keyNum and IsControlJustReleased(0, player.data.keyNum) then
              player.onKeyClick()
            end
            if player.data.keyNum2 and IsControlJustReleased(0, player.data.keyNum2) then
              player.onKeyClick2()
            end
          end
        else
          if player.updatedNUI then
            player.updatedNUI = false
            SendNUIMessage({
              action = "update3DText",
              id = player.data.id,
              type = "svg"
            })
          end
          
          SendNUIMessage({
            action = "show3DText",
            id = player.data.id,
            x = screenX,
            y = screenY,
            type = "svg"
          })
        end
      else
        SendNUIMessage({
          action = "hide3DText",
          id = player.data.id
        })
      end
    end
    
    Wait(sleepTime)
  end
end)

-- Thread to hide UI when NUI is focused
CreateThread(function()
  while true do
    if IsNuiFocused() then
      if not nuiHidden then
        nuiHidden = true
        SendNUIMessage({
          action = "toggle_visibility",
          visible = false
        })
      end
    else
      if nuiHidden then
        SendNUIMessage({
          action = "toggle_visibility",
          visible = true
        })
        nuiHidden = false
      end
    end
    
    Wait(100)
  end
end)

-- Initialize Config.Areas if it doesn't exist
Config.Areas = Config.Areas or {}

-- Simplified wrapper for creating 3D text
function create3DText(id, coords, text, eventName, eventArgs)
  local options = {
    coords = coords,
    displayDist = 20.0,
    interactDist = 3.0,
    enableKeyClick = true,
    keyNum = 38, -- E key
    key = "E",
    text = text,
    triggerData = {
      isServer = false,
      triggerName = eventName,
      args = eventArgs
    }
  }
  
  create3DTextUI(id, options)
end

-- Export function for drawing 3D text (compatibility)
local function drawText3D(x, y, z, text, id, key)
  if not x or not y or not z or not text or not id then
    Error("Invalid data in Draw3DText.")
    return
  end
  
  create3DTextUI(id, {
    coords = vector3(x, y, z),
    displayDist = 5.0,
    interactDist = 2.0,
    enableKeyClick = false,
    key = key,
    text = text,
    invokingResource = GetInvokingResource()
  })
end

exports("drawText3D", drawText3D)
AddEventHandler("textui:DrawText3D", drawText3D)

-- Clean up 3D texts when resource stops
AddEventHandler("onResourceStop", function(resourceName)
  for areaId, area in pairs(Config.Areas) do
    if area.data.invokingResource == resourceName then
      DeleteDrawText3D(areaId)
    end
  end
end)

-- NUI Callback for getting config
RegisterNUICallback("getConfig", function(data, cb)
  local response = {
    colors = Config.Colors
  }
  cb(response)
end)