local routes = {}

local function get(path, handler)
  routes[path] = handler
end

get("/health", function()
  return { status = 200, body = "ok" }
end)

return routes
