-- Regression tests for the changes of OneLuaPro in dkjson, see README.md.
-- Requires Lua 5.3 or later.
--
-- Usage: lua test/regression.lua              tests src/dkjson.lua
--        lua test/regression.lua installed    tests the installed module

if arg[1] ~= "installed" then
   local directory = arg[0]:match("^(.*[/\\])") or "./"
   package.path = directory .. "../src/?.lua;" .. package.path
end

local json = require "dkjson"

-- Some errors never end and fill the memory, so every test is stopped after
-- this number of VM instructions.
local LIMIT = 5000000

local function equal (got, expected)
   if got ~= expected then
      error(("got %s, expected %s"):format(tostring(got), tostring(expected)), 0)
   end
end

local function again (text, decode)
   return json.encode((decode(text)))
end

local tests = {}
local function test (name, func)
   tests[#tests + 1] = { name = name, func = func }
end

-- The field "n"

local function decodedObjects (decode)
   for _, text in ipairs { '{"n":0}', '{"n":5}', '{"n":2.5}', '{"n":-3}',
                           '{"n":"5"}', '{"list":{"n":3}}', '[{"n":1}]' } do
      equal(again(text, decode), text)
   end
end

test("a decoded object with the only field n stays an object", function ()
   decodedObjects(json.decode)
end)

test("the same with a huge number", function ()
   equal(again('{"n":1e300}', json.decode), '{"n":1e+300}')
   equal(again('{"n":1e400}', json.decode), '{"n":null}')
end)

test("a marked table with elements and n is an object", function ()
   local value = setmetatable({ "a", n = 2 }, { __jsontype = "object" })
   local text = json.encode(value, { keyorder = { 1, "n" } })
   equal(text, '{"1":"a","n":2}')
end)

test("n is no length if it cannot be one", function ()
   equal(json.encode { n = 2.5 }, '{"n":2.5}')
   equal(json.encode { n = -1 }, '{"n":-1}')
   equal(json.encode { n = math.huge }, '{"n":null}')
   equal(json.encode { n = 0/0 }, '{"n":null}')
end)

test("n is still the length of an array", function ()
   equal(json.encode(table.pack(1, nil, 3, nil)), "[1,null,3,null]")
   equal(json.encode { 1, 2, n = 3.0 }, "[1,2,null]")
   equal(json.encode { n = 0 }, "[]")
   equal(json.encode { n = 3 }, "[null,null,null]")
   equal(json.encode(setmetatable({ n = 2 }, { __jsontype = "array" })),
         "[null,null]")
end)

test("arrays and objects without n", function ()
   for _, text in ipairs { "[]", "{}", "[[],{}]", '{"a":[1,2]}' } do
      equal(again(text, json.decode), text)
   end
   equal(json.encode(setmetatable({ 1, 2 }, { __jsontype = "object" })), "[1,2]")
end)

-- State of the encoder

test("an object can fail twice in __tojson", function ()
   local value = setmetatable({}, {
      __tojson = function () return nil, "failed" end
   })
   equal(json.encode({ value, value }, { exception = json.encodeexception }),
         '["<failed>","<failed>"]')
end)

test("a real reference cycle is still found", function ()
   local cycle = {}
   cycle[1] = cycle
   local ok, message = pcall(json.encode, cycle)
   equal(ok, false)
   equal(message, "reference cycle")
   local value = setmetatable({}, {
      __tojson = function (self, state) return json.encode(self, state) end
   })
   equal(pcall(json.encode, value), false)
end)

test("state can be used again after an error", function ()
   local state = { indent = false }
   equal(pcall(json.encode, { 1, 2, print }, state), false)
   equal(state.buffer, nil)
   equal(state.bufferlen, nil)
   equal(json.encode({ 7 }, state), "[7]")
end)

test("a buffer of the caller is kept after an error", function ()
   local buffer = { "x" }
   local state = { buffer = buffer, bufferlen = 1 }
   equal(pcall(json.encode, print, state), false)
   equal(state.buffer, buffer)
   equal(json.encode({ 7 }, state), true)
   equal(table.concat(buffer, "", 1, state.bufferlen), "x[7]")
end)

-- Decoder

local function decodeBehindEnd (decode)
   for _, position in ipairs { 4, 5, 100 } do
      local value, _, message = decode("[1]", position)
      equal(value, nil)
      equal(type(message), "string")
   end
end

test("decode with a position behind the end", function ()
   decodeBehindEnd(json.decode)
end)

local found, lpeg = pcall(json.use_lpeg)
if found then
   test("LPeg: objects with the only field n", function ()
      decodedObjects(lpeg.decode)
   end)
   test("LPeg: decode with a position behind the end", function ()
      decodeBehindEnd(lpeg.decode)
   end)
end

print("Module: " .. tostring(package.searchpath("dkjson", package.path)))
if not found then
   print("LPeg not found, its tests are left out.")
end

local failed = 0
for _, current in ipairs(tests) do
   debug.sethook(function () error("does not end", 0) end, "", LIMIT)
   local ok, message = pcall(current.func)
   debug.sethook()
   if ok then
      print("ok      " .. current.name)
   else
      failed = failed + 1
      print("FAILED  " .. current.name .. "\n        "
            .. tostring(message):sub(1, 200))
   end
end

print(("==> Summary: %d of %d tests failed"):format(failed, #tests))
os.exit(failed == 0)
