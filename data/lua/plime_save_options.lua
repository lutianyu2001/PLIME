-- PLIME: saves a switch listed in switcher/save_options whenever it changes, however it was turned (a key
-- binding, a frontend's own menu), as Rime's own switcher menu saves it; librime saves it only from that menu.
-- It writes user.yaml at once, since a frontend killed rather than closed (Android's) never lets Rime write it
-- on exit; a librime-lua whose save_to_file takes no string (Ubuntu 24.04's) leaves it to Rime's write on exit.
local M = {}

function M.init(env)
  local sw = Switcher(env.engine)
  local file = rime_api.get_user_data_dir() .. "/user.yaml"
  env.save_options = sw
  env.save_conn = env.engine.context.option_update_notifier:connect(function(ctx, name)
    if not sw:is_auto_save(name) then return end
    local key, value = "var/option/" .. name, ctx:get_option(name)
    if sw.user_config:get_bool(key) == value then return end -- a session restoring the saved state
    sw.user_config:set_bool(key, value)
    pcall(function() sw.user_config:save_to_file(file) end)
  end)
end

function M.func() return 2 end -- kNoop: it only listens

function M.fini(env)
  if env.save_conn then env.save_conn:disconnect() end
  env.save_conn, env.save_options = nil, nil
  collectgarbage("collect")
end

return M
