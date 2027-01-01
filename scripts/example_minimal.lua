-- Minimal example for Voblox (runs after pressing Insert).
-- Voblox compiles and signs the whole file; no chunk/size restrictions.
LoadedAt = tick()
print("[base] script loaded", LoadedAt)

function pingLoop()
    while true do
        task.wait(5)
        print("[base] alive", tick() - LoadedAt)
    end
end

task.spawn(pingLoop)
