-- Pandoc filter for dkjson.html. It adds the sections of doc/readme.md, the
-- documentation of the original, to doc/dkjson.md.in and compares the page with
-- src/dkjson.lua. A dead link, an undocumented function, value or metatable
-- field and the documentation of one that does not exist are errors and stop
-- the build.
--
-- Metadata: readme = doc/readme.md, source = src/dkjson.lua

local stringify = pandoc.utils.stringify

-- Headings of the page below which the sections are inserted
local FUNCTIONS = "functions-and-values"
local FIELDS = "metatable-fields"
local LPEG = "lpeg-support"

-- Sections of the readme that the page has in words of its own
local DROPPED = { ["contact"] = true }

-- Address of LPeg in the readme and its manual in OneLuaPro
local LPEG_HOME = "http://www.inf.puc-rio.br/~roberto/lpeg/"
local LPEG_MANUAL = "../lpeg/index.html"

local function readFile (name)
   local file = assert(io.open(name, "r"))
   local text = file:read("a")
   file:close()
   return text
end

-- The heading `json.encode (object [, state])` gets the id "encode"
local function nameOf (header)
   local text = stringify(header)
   return text:match("^json%.([%w_]+)") or text:match("^<metatable>%.([%w_]+)")
end

local function newSections ()
   return { [FUNCTIONS] = pandoc.Blocks({}), [FIELDS] = pandoc.Blocks({}),
            [LPEG] = pandoc.Blocks({}) }
end

-- The sections of the readme, sorted by the chapters of the page
local function readSections (readme)
   local sections = newSections()
   local names, target = {}, nil
   for _, block in ipairs(readme.blocks) do
      if block.t == "Header" and block.level > 1 then
         local name = nameOf(block)
         if name then
            assert(not names[name], "dkjson docs: described twice: " .. name)
            names[name] = true
            if block.level == 2 then
               local isField = stringify(block):find("^<metatable>")
               target = isField and FIELDS or FUNCTIONS
            end
            block.level = 2
            block.identifier = name
            sections[target]:insert(block)
         elseif block.identifier == LPEG then
            target = LPEG
         else
            assert(DROPPED[block.identifier],
                   "dkjson docs: unknown section " .. stringify(block))
            target = nil
         end
      elseif target and block.t ~= "HorizontalRule" then
         sections[target]:insert(block)
      end
   end
   return sections, names
end

local function insertSections (blocks, sections)
   local result = pandoc.Blocks({})
   for _, block in ipairs(blocks) do
      result:insert(block)
      if block.t == "Header" and sections[block.identifier] then
         assert(#sections[block.identifier] > 0,
                "dkjson docs: nothing in doc/readme.md for " .. block.identifier)
         result:extend(sections[block.identifier])
         sections[block.identifier] = nil
      end
   end
   assert(not next(sections), "dkjson docs: no heading for " .. tostring(next(sections)))
   return result
end

-- Fields of the module table and the metatable fields that are used
local function compareNames (documented, source)
   local exists, wrong = {}, pandoc.List()
   for _, pattern in ipairs { "\nfunction json%.([%a_][%w_]*)", "\njson%.([%a_][%w_]*) =",
                              "local json = { ([%a_][%w_]*) =",
                              "\n  jsonlpeg%.([%a_][%w_]*) =", "%.(__json%a+)",
                              "%.(__tojson)" } do
      local found = false
      for name in source:gmatch(pattern) do
         exists[name], found = true, true
      end
      assert(found, "dkjson docs: nothing in src/dkjson.lua for " .. pattern)
   end
   for name in pairs(exists) do
      if not documented[name] then
         wrong:insert(name)
      end
   end
   for name in pairs(documented) do
      if not exists[name] then
         wrong:insert(name .. " (only in the documentation)")
      end
   end
   if #wrong > 0 then
      wrong:sort()
      error("dkjson docs: not documented: " .. table.concat(wrong, ", "))
   end
end

local function checkLinks (doc)
   local ids = {}
   doc:walk({
      Header = function (header)
         assert(not ids[header.identifier],
                "dkjson docs: two headings with the id " .. header.identifier)
         ids[header.identifier] = true
      end
   })
   doc:walk({
      Link = function (link)
         local id = link.target:match("^#(.+)$")
         assert(not id or ids[id], "dkjson docs: no heading for the link #"
                .. tostring(id))
      end
   })
end

local function localLinks (link)
   if link.target == LPEG_HOME then
      return pandoc.Link("LPeg", LPEG_MANUAL)
   end
end

function Pandoc (doc)
   local readme = pandoc.read(readFile(stringify(doc.meta.readme)), "gfm")
   local version = "Version " .. stringify(doc.meta.version)
   assert(stringify(readme):find(version, 1, true),
          "dkjson docs: doc/readme.md does not describe " .. version)
   local sections, names = readSections(readme)
   compareNames(names, readFile(stringify(doc.meta.source)))
   doc.blocks = insertSections(doc.blocks, sections):walk({ Link = localLinks })
   checkLinks(doc)
   doc.meta.readme, doc.meta.source, doc.meta.version = nil, nil, nil
   return doc
end
