-----------------------------------------------------------------------------------------------
-- NexLFG: JSON lesen (nur lesen; die Anfragen an den Server sind feste Texte).
--
-- NexLFGJson.Decode(str) -> Wert, oder nil bei ungültigem Text. null wird zu nil.
-----------------------------------------------------------------------------------------------

NexLFGJson = {}

local ktEscapes = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }

-- Unicode-Nummer -> UTF-8-Bytes (Lua 5.1 hat kein utf8.char)
local function Utf8(n)
	if n < 0x80 then return string.char(n) end
	if n < 0x800 then return string.char(0xC0 + math.floor(n / 0x40), 0x80 + n % 0x40) end
	if n < 0x10000 then
		return string.char(0xE0 + math.floor(n / 0x1000), 0x80 + math.floor(n / 0x40) % 0x40, 0x80 + n % 0x40)
	end
	return string.char(0xF0 + math.floor(n / 0x40000), 0x80 + math.floor(n / 0x1000) % 0x40,
		0x80 + math.floor(n / 0x40) % 0x40, 0x80 + n % 0x40)
end

local ReadValue

local function Skip(str, i)
	return string.find(str, "[^ \t\r\n]", i) or #str + 1
end

local function ReadString(str, i)
	local t = {}
	i = i + 1
	while true do
		local j = string.find(str, '["\\]', i)
		if not j then error("string") end
		t[#t + 1] = string.sub(str, i, j - 1)
		if string.sub(str, j, j) == '"' then return table.concat(t), j + 1 end
		local c = string.sub(str, j + 1, j + 1)
		if c == "u" then
			local n = tonumber(string.sub(str, j + 2, j + 5), 16) or error("escape")
			i = j + 6
			if n >= 0xD800 and n < 0xDC00 and string.sub(str, i, i + 1) == "\\u" then
				local nLow = tonumber(string.sub(str, i + 2, i + 5), 16) or error("escape")
				n = 0x10000 + (n - 0xD800) * 0x400 + (nLow - 0xDC00)
				i = i + 6
			end
			t[#t + 1] = Utf8(n)
		else
			t[#t + 1] = ktEscapes[c] or error("escape")
			i = j + 2
		end
	end
end

-- Liest "Wert, Wert, ... <Ende>"; fnItem liest ein Element und gibt die Position danach zurück.
local function ReadList(str, i, strEnd, fnItem)
	i = Skip(str, i + 1)
	if string.sub(str, i, i) == strEnd then return i + 1 end
	while true do
		i = Skip(str, fnItem(i))
		local c = string.sub(str, i, i)
		if c == strEnd then return i + 1 end
		if c ~= "," then error("list") end
		i = Skip(str, i + 1)
	end
end

ReadValue = function(str, i)
	i = Skip(str, i)
	local c = string.sub(str, i, i)
	if c == '"' then return ReadString(str, i) end
	if c == "{" then
		local t = {}
		local nNext = ReadList(str, i, "}", function(j)
			if string.sub(str, j, j) ~= '"' then error("key") end
			local strKey, k = ReadString(str, j)
			k = Skip(str, k)
			if string.sub(str, k, k) ~= ":" then error("colon") end
			t[strKey], k = ReadValue(str, k + 1)
			return k
		end)
		return t, nNext
	end
	if c == "[" then
		local t, n = {}, 0
		local nNext = ReadList(str, i, "]", function(j)
			n = n + 1
			t[n], j = ReadValue(str, j)
			return j
		end)
		return t, nNext
	end
	if string.sub(str, i, i + 3) == "true" then return true, i + 4 end
	if string.sub(str, i, i + 4) == "false" then return false, i + 5 end
	if string.sub(str, i, i + 3) == "null" then return nil, i + 4 end
	local strNumber = string.match(str, "^-?%d+%.?%d*[eE]?[+-]?%d*", i)
	return tonumber(strNumber) or error("number"), i + #strNumber
end

function NexLFGJson.Decode(str)
	if type(str) ~= "string" then return nil end
	local ok, value, nNext = pcall(ReadValue, str, 1)
	if not ok or Skip(str, nNext) <= #str then return nil end
	return value
end
