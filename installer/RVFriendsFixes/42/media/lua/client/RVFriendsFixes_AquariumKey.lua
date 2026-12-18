-- Knox Aquarium opens its beta-tools menu on backslash, the key RVFriendsDrivingView looks back with.
-- Its key stays off while it is backslash; any other key chosen in its mod options still works.
local function freeLookBackKey()
    local aquarium = rawget(_G, "KnoxAquarium")
    if not aquarium or type(aquarium.debugKey) ~= "function" or aquarium.rvfLookBackKeyFreed then return end
    aquarium.rvfLookBackKeyFreed = true

    local chosenKey = aquarium.debugKey
    function aquarium.debugKey()
        local key = chosenKey()
        if key == Keyboard.KEY_BACKSLASH then return nil end
        return key
    end

    print("[RVFriendsFixes] Knox Aquarium's beta tools no longer open on backslash")
end

Events.OnGameStart.Add(freeLookBackKey)
