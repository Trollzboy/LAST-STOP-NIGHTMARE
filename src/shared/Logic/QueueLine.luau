-- An ordered waiting line. Position 1 is being served. Pure.
local QueueLine = {}
QueueLine.__index = QueueLine

function QueueLine.new()
	return setmetatable({ _line = {} :: { any } }, QueueLine)
end

function QueueLine:join(who: any): number
	local position = self:positionOf(who)
	if position then
		return position
	end
	table.insert(self._line, who)
	return #self._line
end

function QueueLine:leave(who: any)
	local position = self:positionOf(who)
	if position then
		table.remove(self._line, position)
	end
end

function QueueLine:positionOf(who: any): number?
	return table.find(self._line, who)
end

function QueueLine:first(): any
	return self._line[1]
end

function QueueLine:length(): number
	return #self._line
end

return QueueLine
