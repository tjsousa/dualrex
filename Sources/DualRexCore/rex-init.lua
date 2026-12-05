-- DualRex default layout for Rex: paste into ~/.config/rex/init.lua.
-- Rex runs these actions for the Hyper (Ctrl+Option+Cmd) shortcuts DualRex sends.
-- In the rex-open picker (fzf) and in tuicr, some buttons type that program's keys instead.
local TERM = "com.superlogical.terminal"

local function fg(ctx)
  local p = ctx.block_id and rex.block.call(TERM, "process", { block_id = ctx.block_id })
  local f = p and p.foreground or {}
  -- rex-open runs fzf from /bin/sh -c inside $(...), so that shell is the foreground
  if f.name == "fzf" or f.argv0 == "/bin/sh" then return "fzf" end
  return f.name or ""
end

local function write(ctx, data) rex.block.call(TERM, "write", { block_id = ctx.block_id, data = data }) end
local function queue(action) return function() rex.client.queue(action, {}) end end

-- keys: what to type when the focused pane runs fzf or tuicr; otherwise run `otherwise`.
local function pad(name, title, keys, otherwise)
  rex.action{ name = name, title = title, run = function(ctx)
    local k = keys[fg(ctx)]
    if k then write(ctx, k) else otherwise(ctx) end
  end }
end

pad("pad_copy", "Controller: Copy", { fzf = "\25", tuicr = "y" }, function(ctx)
  if fg(ctx) == "claude" then write(ctx, "/copy"); write(ctx, "\r") end
end)
pad("pad_open", "Controller: Open Picker", { fzf = "\27" }, queue("rex_open"))
pad("pad_new_tab", "Controller: New Tab", { fzf = "\20" }, queue("client.tab.new"))
pad("pad_split_right", "Controller: Split Right", { fzf = "\r", tuicr = "]" }, queue("pane.split.right"))
pad("pad_split_down", "Controller: Split Down", { fzf = "\4", tuicr = "m" }, queue("pane.split.down"))
pad("pad_move_tab", "Controller: Move Tab", { tuicr = "\t" }, queue("client.tab.move.forward"))
pad("pad_tab_prev", "Controller: Previous Tab", { tuicr = "{" }, queue("client.tab.previous"))
pad("pad_tab_next", "Controller: Next Tab", { tuicr = "}" }, queue("client.tab.next"))
pad("pad_activity", "Controller: Activity", { tuicr = "c" }, queue("client.sidebar.activity.toggle"))
pad("pad_go_to", "Controller: Go to Anything", { tuicr = ";c" }, queue("pane.go_to"))
pad("pad_mode", "Controller: Mode", { tuicr = "r" }, function(ctx) write(ctx, "\27[Z") end)  -- Shift+Tab
pad("pad_float", "Controller: Float", { tuicr = ";p" }, queue("pane.float"))

rex.bind("alt+cmd+o", "pad_open")                      -- L3 (and keyboard): open picker, or close it
rex.bind("ctrl+alt+cmd+j", "pad_tab_prev")              -- L1         tuicr: previous file
rex.bind("ctrl+alt+cmd+k", "pad_tab_next")              -- R1         tuicr: next file
rex.bind("ctrl+alt+cmd+u", "pad_move_tab")              -- L2+L1      tuicr: cycle focus (commits)
rex.bind("ctrl+alt+cmd+r", "pad_split_right")           -- L2+R1      tuicr: next hunk
rex.bind("ctrl+alt+cmd+d", "pad_split_down")            -- L2+R2      tuicr: next comment
rex.bind("ctrl+alt+cmd+h", "pane.focus_previous")       -- L2+left
rex.bind("ctrl+alt+cmd+l", "pane.focus_next")           -- L2+right
rex.bind("ctrl+alt+cmd+a", "session.previous")          -- L2+up
rex.bind("ctrl+alt+cmd+s", "session.next")              -- L2+down
rex.bind("ctrl+alt+cmd+t", "pad_new_tab")               -- L2+Cross
rex.bind("ctrl+alt+cmd+w", "pane.close")                -- L2+Circle
rex.bind("ctrl+alt+cmd+x", "client.tab.close")          -- L2+Square
rex.bind("ctrl+alt+cmd+v", "pad_activity")              -- Triangle   tuicr: line comment
rex.bind("ctrl+alt+cmd+g", "pad_go_to")                 -- L2+Triangle tuicr: review comment
rex.bind("ctrl+alt+cmd+m", "pad_mode")                  -- Options    tuicr: file reviewed
rex.bind("ctrl+alt+cmd+f", "pad_float")                 -- L2+Options tuicr: jump to file
rex.bind("ctrl+alt+cmd+c", "pad_copy")                  -- Create     tuicr: copy review
rex.bind("ctrl+alt+cmd+z", "pane.zoom")                 -- L2+Create
rex.bind("ctrl+alt+cmd+p", "pane.insert_path")          -- L2+L3
rex.bind("ctrl+alt+cmd+e", "pane.go_to_directory")      -- L2+R3
