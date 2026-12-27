-- SPDX-License-Identifier: CC0-1.0
local home = assert(os.getenv("HOME"), "Set HOME before starting Rex")
local program = home .. "/.local/bin/kanban"

rex.action{
  name = "rex_kanban",
  title = "rex-kanban",
  description = "Open a local task board. Use j/k to move, Enter to open and q to leave.",
  args = { dir = "string?", lang = "string?", split = "string?", follow = "boolean?" },
  run = function(ctx, args)
    if ctx.server then error("Run rex-kanban on the board's own server", 0) end
    local dir = args.dir or os.getenv("KANBAN_DIR") or home .. "/.local/share/rex-kanban"
    if dir:sub(1, 1) ~= "/" then error("Use an absolute board directory", 0) end
    if args.lang and args.lang ~= "en" and args.lang ~= "zh-TW" then
      error("Choose lang=en or lang=zh-TW", 0)
    end
    local command = { program, "--dir", dir }
    if args.follow then table.insert(command, "--follow") end
    local options = { shell = "none", login = false, command = command }
    if args.lang then options.env = { KANBAN_LANG = args.lang } end
    local layout = rex.layout.block{
      flavor = "com.superlogical.terminal.shell", label = "rex-kanban", options = options,
    }
    local result, err
    if not args.split or args.split == "tab" then
      result, err = rex.session.new_window{ label = "rex-kanban", layout = layout }
    else
      if args.split ~= "right" and args.split ~= "below" then
        error("Choose split=tab, right or below", 0)
      end
      if not ctx.block_id then error("Select a pane to split", 0) end
      result, err = rex.session.new_split{
        anchor_id = ctx.block_id, layout = layout, side = "after", focus = true,
        direction = args.split == "right" and "horizontal" or "vertical",
      }
    end
    if err then error(err, 0) end
    return result
  end,
}
