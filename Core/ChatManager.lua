local _, ns = ...

local watchedFrames = {}
local watchedLookup = {}
local frameStates = {}
local hookedFrames = {}
local editBoxes = {}
local originalParents = {}
local originalMouse = {}
local editModeActive = false
local editModeHooked = false

-- Edit boxes park in this invisible but shown frame, so Blizzard can still focus them without our help.
local editBoxHolder = CreateFrame("Frame", nil, UIParent)
editBoxHolder:SetAlpha(0)

local EXTRA_FRAME_NAMES = {
    "GeneralDockManager",
    "ChatFrameMenuButton",
    "ChatFrameChannelButton",
    "ChatFrameToggleVoiceDeafenButton",
    "ChatFrameToggleVoiceMuteButton",
    "QuickJoinToastButton",
}

local MAX_CHAT_FRAME_SCAN = 50
local ENFORCE_INTERVAL = 0.25

local function GetChatWindowCount()
    return NUM_CHAT_WINDOWS or 10
end

-- Chattynator pools every one of its chat windows under this frame.
local function GetChattynatorRoot()
    local api = Chattynator and Chattynator.API
    return api and api.GetHyperlinkHandler and api.GetHyperlinkHandler() or _G.ChattynatorHyperlinkHandler
end

local function AddWatchedFrame(frame, isEditBox)
    if not frame or watchedLookup[frame] then
        return
    end

    watchedLookup[frame] = true
    watchedFrames[#watchedFrames + 1] = frame

    if isEditBox then
        editBoxes[frame] = true
    end
end

local function ParkEditBox(editBox)
    if editBox:GetParent() == editBoxHolder then
        return
    end

    -- Hiding mid-typing would otherwise leave keyboard focus in an invisible box.
    if editBox == _G.ACTIVE_CHAT_EDIT_BOX and editBox.ClearFocus then
        editBox:ClearFocus()
    end

    originalParents[editBox] = editBox:GetParent() or UIParent
    editBox:SetParent(editBoxHolder)

    -- Alpha 0 still catches clicks, which would steal world clicks from players on the classic chat style.
    originalMouse[editBox] = editBox:IsMouseEnabled()
    editBox:EnableMouse(false)
end

local function UnparkEditBox(editBox)
    local parent = originalParents[editBox]
    if parent then
        editBox:SetParent(parent)
        originalParents[editBox] = nil
    end

    if originalMouse[editBox] ~= nil then
        editBox:EnableMouse(originalMouse[editBox])
        originalMouse[editBox] = nil
    end
end

local function IsHiddenByAddon()
    return ns:IsChatHidden() and not editModeActive
end

local function OnEditBoxFocused(editBox)
    if not IsHiddenByAddon() then
        return
    end

    -- The client activates and instantly deactivates chat to refresh it, which must not count as opening it.
    C_Timer.After(0, function()
        if IsHiddenByAddon() and editBox == _G.ACTIVE_CHAT_EDIT_BOX then
            ns:SetChatHidden(false)
        end
    end)
end

local function InstallHooks()
    for _, frame in ipairs(watchedFrames) do
        if not hookedFrames[frame] then
            hookedFrames[frame] = true

            if editBoxes[frame] then
                frame:HookScript("OnEditFocusGained", OnEditBoxFocused)
            else
                frame:HookScript("OnShow", function(self)
                    if IsHiddenByAddon() then
                        self:Hide()
                    end
                end)
            end
        end
    end
end

local function BuildWatchList()
    -- Whisper windows are temporary frames and can sit past NUM_CHAT_WINDOWS.
    for i = 1, math.max(GetChatWindowCount(), MAX_CHAT_FRAME_SCAN) do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame then
            AddWatchedFrame(chatFrame)
            AddWatchedFrame(_G["ChatFrame" .. i .. "Tab"])
            AddWatchedFrame(_G["ChatFrame" .. i .. "EditBox"], true)
        end
    end

    for _, name in ipairs(EXTRA_FRAME_NAMES) do
        AddWatchedFrame(_G[name])
    end

    AddWatchedFrame(GetChattynatorRoot())

    InstallHooks()
end

local function CaptureFrameStates()
    wipe(frameStates)

    for _, frame in ipairs(watchedFrames) do
        frameStates[frame] = frame:IsShown() and true or false
    end
end

local function HideWatchedFrames()
    -- Edit boxes leave first, so hiding their chat frame never runs Blizzard's edit box OnHide from our code.
    for _, frame in ipairs(watchedFrames) do
        if editBoxes[frame] then
            ParkEditBox(frame)
        end
    end

    for _, frame in ipairs(watchedFrames) do
        if not editBoxes[frame] and frame:IsShown() then
            frameStates[frame] = true
            frame:Hide()
        end
    end
end

local function RestoreWatchedFrames()
    -- Chat frames come back first, so a returning edit box never lands in a hidden parent.
    for _, frame in ipairs(watchedFrames) do
        if not editBoxes[frame] and frameStates[frame] then
            frame:Show()
        end
    end

    for _, frame in ipairs(watchedFrames) do
        if editBoxes[frame] then
            UnparkEditBox(frame)
        end
    end
end

local function HookEditMode()
    if editModeHooked or not EditModeManagerFrame then
        return
    end

    editModeHooked = true

    -- Edit Mode must be able to show and move chat even while we hide it.
    EditModeManagerFrame:HookScript("OnShow", function()
        editModeActive = true
        if ns:IsChatHidden() then
            RestoreWatchedFrames()
        end
    end)

    EditModeManagerFrame:HookScript("OnHide", function()
        editModeActive = false
        if ns:IsChatHidden() then
            CaptureFrameStates()
            HideWatchedFrames()
        end
    end)
end

local function EnforceHidden()
    BuildWatchList()
    HideWatchedFrames()
end

local clientHooksInstalled = false

local function InstallClientHooks()
    if clientHooksInstalled then
        return
    end

    clientHooksInstalled = true

    -- The client opens, docks and selects chat windows behind our back.
    for _, name in ipairs({ "FCF_OpenTemporaryWindow", "FCF_OpenNewWindow", "FCF_DockFrame", "FCF_SelectDockFrame" }) do
        if type(_G[name]) == "function" then
            hooksecurefunc(name, function()
                if IsHiddenByAddon() then
                    EnforceHidden()
                end
            end)
        end
    end
end

function ns:IsChatHidden()
    return self:GetCharDB().hidden
end

function ns:SetChatHidden(hidden)
    local db = self:GetCharDB()

    if hidden then
        CaptureFrameStates()
        db.hidden = true

        if not editModeActive then
            HideWatchedFrames()
        end
    else
        db.hidden = false
        RestoreWatchedFrames()

        if self.ClearPendingIndicator then
            self:ClearPendingIndicator()
        end

        if self.ClearMissedMessages then
            self:ClearMissedMessages()
        end

        if self.HideToast then
            self:HideToast(true)
        end
    end

    if self.UpdateButtonVisual then
        self:UpdateButtonVisual()
    end
end

function ns:ToggleChat()
    self:SetChatHidden(not self:IsChatHidden())
end

function ns:RefreshWatchedFrames()
    local previousCount = #watchedFrames
    BuildWatchList()

    if #watchedFrames > previousCount and IsHiddenByAddon() then
        HideWatchedFrames()
    end
end

function ns:InitializeChatManager()
    wipe(watchedFrames)
    wipe(watchedLookup)

    BuildWatchList()
    HookEditMode()
    InstallClientHooks()

    local watcher = CreateFrame("Frame")
    local enforceElapsed = 0

    watcher:SetScript("OnUpdate", function(_, elapsed)
        if not IsHiddenByAddon() then
            return
        end

        enforceElapsed = enforceElapsed + elapsed
        if enforceElapsed < ENFORCE_INTERVAL then
            return
        end

        enforceElapsed = 0
        EnforceHidden()
    end)

    for _, event in ipairs({ "UPDATE_CHAT_WINDOWS", "UPDATE_FLOATING_CHAT_WINDOWS", "ADDON_LOADED", "PLAYER_ENTERING_WORLD" }) do
        pcall(watcher.RegisterEvent, watcher, event)
    end

    watcher:SetScript("OnEvent", function(_, event)
        -- Edit Mode can load late, so keep retrying the hook.
        HookEditMode()

        if event == "UPDATE_CHAT_WINDOWS" or event == "UPDATE_FLOATING_CHAT_WINDOWS" then
            ns:RefreshWatchedFrames()
        end
    end)
end

function ns:ApplyInitialState()
    if self:IsChatHidden() then
        CaptureFrameStates()

        if not editModeActive then
            HideWatchedFrames()
        end
    end

    if self.UpdateButtonVisual then
        self:UpdateButtonVisual()
    end

    if self.UpdateToastPosition then
        self:UpdateToastPosition()
    end
end
