-- PLIME: Control+Return commits the pinyin as shown (rime-ice binds it to commit_script_text, the keys written out
-- through translator/preedit_format) without the spaces between its syllables. The spaces only show where the
-- engine split the keys; letters committed as text never carry them, as Return and Shift (the raw keys) do not.
local M = {}
function M.func(key, env)
  if key:release() or key:repr() ~= "Control+Return" then return 2 end -- kNoop
  local ctx = env.engine.context
  if not ctx:is_composing() then return 2 end
  local text = ctx:get_script_text():gsub(" ", "")
  ctx:clear()
  env.engine:commit_text(text)
  return 1 -- kAccepted
end
return M
