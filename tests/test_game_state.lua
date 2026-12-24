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
local Store = require("murdoku_store")
local UIManager = require("ui/uimanager")
local stored_options = {}
local dirty_update
Store.setOption = function(name, value) stored_options[name] = value end
UIManager.setDirty = function(_, update) dirty_update = update end
local game = setmetatable({
    puzzle = {
        w = 3, h = 3,
        cells = {
            { { void = false }, { void = false }, { void = false } },
            { { void = false }, { void = false }, { void = false } },
            { { void = false }, { void = false }, { void = false } },
        },
    },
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
game.refresh = function() end
game.updateHighlight = function() end
game.updateClue = function() end

-- The default unselected state shows X active, while selection and Eraser override it.
assert(game:isToolActive("mark"))
game.selected = 1
assert(not game:isToolActive("mark"))
game.selected = nil
game.tool = "erase"
assert(not game:isToolActive("mark") and game:isToolActive("erase"))
game.tool = nil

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

-- Adding a manual X clears every candidate note on that square.
game.state.notes["2,2"] = { [1] = true, [2] = true }
game:toggleMark(2, 2)
assert(game.state.marks["2,2"] and game.state.notes["2,2"] == nil)
-- Undo removes the X and restores those candidate notes.
game:undo()
assert(game.state.marks["2,2"] == nil and game.state.notes["2,2"][1] and game.state.notes["2,2"][2])

-- Tapping an X with a suspect selected does not place or toggle a candidate note.
game.selected = 1
game.state.notes["1,1"] = nil
game.state.marks["1,1"] = true
game:onCellTap(1, 1)
assert(game.state.marks["1,1"] and game.state.notes["1,1"] == nil)
game.state.marks["1,1"] = nil
game.selected = nil

-- Automatic row and column Xs also clear candidate notes on crossed squares.
game.state.notes["1,3"] = { [2] = true }
game:place(1, 3, 3)
assert(game.state.marks["1,3"] == "auto" and game.state.notes["1,3"] == nil)
-- Undo removes the placement and restores notes cleared by its automatic Xs.
game:undo()
assert(game.state.placed[1] == nil and game.state.notes["1,3"][2])

-- Swipe marking clears notes on newly crossed squares and undo restores them.
game.state.notes["1,1"] = { [2] = true }
game:onCellsSwipe({ { 1, 1 } })
assert(game.state.marks["1,1"] and game.state.notes["1,1"] == nil)
game:undo()
assert(game.state.marks["1,1"] == nil and game.state.notes["1,1"][2])

-- The first square controls whether a suspect swipe adds or removes notes.
game.selected = 1
game.state.notes["2,1"] = { [1] = true, [2] = true }
game.state.marks["2,2"] = true
game.state.notes["2,3"] = { [1] = true }
game.state.notes["3,3"] = nil
game:onCellsSwipe({ { 2, 1 }, { 2, 2 }, { 2, 3 }, { 3, 3 } })
assert(game.state.notes["2,1"][1] == nil and game.state.notes["2,1"][2])
assert(game.state.notes["2,2"] == nil and game.state.marks["2,2"])
assert(game.state.notes["2,3"] == nil and game.state.notes["3,3"] == nil)
assert(not game.state.marks["2,1"] and not game.state.marks["2,3"])
-- Undo restores every removed note and leaves the X untouched.
game:undo()
assert(game.state.notes["2,1"][1] and game.state.notes["2,1"][2])
assert(game.state.notes["2,2"] == nil and game.state.marks["2,2"])
assert(game.state.notes["2,3"][1] and game.state.notes["3,3"] == nil)

-- If the first square has no note, add only missing notes and preserve existing ones.
game.state.notes["3,1"] = { [2] = true }
game.state.notes["3,2"] = { [1] = true, [2] = true }
game.state.notes["3,3"] = nil
game:onCellsSwipe({ { 3, 1 }, { 3, 2 }, { 3, 3 } })
assert(game.state.notes["3,1"][1] and game.state.notes["3,1"][2])
assert(game.state.notes["3,2"][1] and game.state.notes["3,2"][2])
assert(game.state.notes["3,3"][1])
game:undo()
assert(game.state.notes["3,1"][1] == nil and game.state.notes["3,1"][2])
assert(game.state.notes["3,2"][1] and game.state.notes["3,2"][2])
assert(game.state.notes["3,3"] == nil)
game.state.marks["2,2"] = nil

-- Candidate-note highlighting persists across suspect changes and clears when selecting a tool.
game.selected = 1
game:toggleNoteLocator()
assert(game.locate_notes)
game:select(2)
assert(game.selected == 2 and game.locate_notes)
game:onSuspectTap(1)
assert(game.selected == 1 and game.locate_notes)
game:setTool("mark")
assert(game.selected == nil and not game.locate_notes)

-- Display-mode changes persist, request the expected refresh, and reject invalid modes.
game.options = { display_mode = "grayscale" }
assert(game:setDisplayMode("color"))
assert(game.options.display_mode == "color" and stored_options.display_mode == "color")
local refresh_kind, refresh_region, dithered = dirty_update()
assert(refresh_kind == "full" and refresh_region == nil and dithered)
-- Color mode uses partial updates between periodic dithered full refreshes.
for _ = 1, 5 do
    game:refresh()
    assert(dirty_update() == "ui")
end
game:refresh()
refresh_kind, refresh_region, dithered = dirty_update()
assert(refresh_kind == "full" and refresh_region == nil and dithered)
assert(game:setDisplayMode("grayscale"))
assert(game.options.display_mode == "grayscale" and stored_options.display_mode == "grayscale")
assert(dirty_update == "flashui")
game:refreshDisplay(true)
assert(dirty_update == "full")
assert(not game:setDisplayMode("original"))
assert(not game:setDisplayMode("unknown"))
assert(game.options.display_mode == "grayscale" and stored_options.display_mode == "grayscale")

print("Game state checks passed")