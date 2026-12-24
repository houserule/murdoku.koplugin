local here = arg[0]:match("^(.*)/tests/") or "."
package.path = here .. "/murdoku.koplugin/?.lua;" .. package.path

local modules = {
    "ffi/blitbuffer", "ui/widget/buttondialog", "ui/widget/buttontable", "ui/widget/confirmbox",
    "ui/font", "ui/widget/container/framecontainer", "ui/event", "ui/geometry",
    "ui/widget/horizontalgroup", "ui/widget/horizontalspan", "ui/gesturerange",
    "ui/widget/container/centercontainer", "ui/widget/infomessage", "ui/size",
    "ui/widget/textboxwidget", "ui/widget/textviewer", "ui/widget/titlebar", "ui/uimanager",
    "ui/widget/verticalgroup", "ui/widget/verticalspan", "murdoku_store", "murdoku_board",
    "murdoku_html", "murdoku_cards", "murdoku_clueparse",
}
for _, name in ipairs(modules) do
    package.preload[name] = function() return {} end
end
package.preload.device = function() return { screen = {} } end
package.preload["ui/widget/container/inputcontainer"] = function()
    return { extend = function(_, defaults) return defaults end }
end
package.preload.murdoku_puzzle = function()
    return { standable = function() return true end }
end

local Game = require("murdoku_game")
local game = setmetatable({
    puzzle = { w = 3, h = 3 },
    state = {
        placed = {}, marks = {}, history = {}, solved = false,
        notes = {
            ["1,1"] = { [1] = true, [2] = true },
            ["1,2"] = { [1] = true },
            ["2,1"] = { [1] = true },
        },
    },
}, { __index = Game })
game.afterChange = function() end

-- Fixing suspect 1 clears their notes everywhere, but keeps other suspects' notes.
game:place(1, 3, 3)
assert(game.state.placed[1][1] == 3 and game.state.placed[1][2] == 3)
assert(game.state.notes["1,1"][2] and game.state.notes["1,1"][1] == nil)
assert(game.state.notes["1,2"] == nil and game.state.notes["2,1"] == nil)

-- One undo removes the placement and restores all notes cleared by it.
game:undo()
assert(game.state.placed[1] == nil)
assert(game.state.notes["1,1"][1] and game.state.notes["1,1"][2])
assert(game.state.notes["1,2"][1] and game.state.notes["2,1"][1])

print("Game state checks passed")