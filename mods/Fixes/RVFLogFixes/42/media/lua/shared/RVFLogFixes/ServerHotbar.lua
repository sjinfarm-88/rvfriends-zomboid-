-- A server has no hotbars; Better Backpack Bottoms asks for one on every clothing change and errors there.
if isServer() and getPlayerHotbar == nil then
    function getPlayerHotbar()
        return nil
    end
end
