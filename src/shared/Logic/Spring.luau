--[[
	Follows a value smoothly: quick to start, never past the target, and just as good at any frame rate.
	Works for numbers and for Vector3. `speed` is how eagerly it follows: 5 is lazy, 20 is quick.
]]
local Spring = {}

-- Returns the new value and its new velocity.
function Spring.step<T>(value: T, velocity: T, target: T, speed: number, dt: number): (T, T)
	local decay = math.exp(-speed * dt)
	local gap = (value :: any) - target
	local pull = ((velocity :: any) + gap * speed) * dt
	return (target :: any) + (gap + pull) * decay, ((velocity :: any) - pull * speed) * decay
end

return Spring
