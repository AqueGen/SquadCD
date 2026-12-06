-- Copyright (c) 2026 AqueGen. All rights reserved. See LICENSE.
local here = debug.getinfo(1, "S").source:match("^@(.*)[/\\][^/\\]*$") or "tests"
local helpers = dofile(here .. "/helpers.lua")

local SECRET = setmetatable({}, { __tostring = function() return "secret" end })

local function node(opts)
    local f = { kids = {}, opts = opts or {} }
    function f:GetChildren() return unpack(self.kids) end
    function f:GetParent() return self.parent end
    function f:IsForbidden() return false end
    function f:IsVisible() return self.opts.visible == nil and true or self.opts.visible end
    function f:IsObjectType(kind) return kind == (self.opts.kind or "Frame") end
    function f:GetAttribute(key)
        if key == "unit" then return self.opts.unit end
        if key == "type" then return self.opts.action end
    end
    return f
end

local function add(parent, child)
    parent.kids[#parent.kids + 1] = child
    child.parent = parent
    return child
end

describe("Anchors", function()
    local ns, root

    before_each(function()
        root = node()
        ns = helpers.load({ "UI/Anchors.lua" }, {
            UIParent = root,
            issecretvalue = function(v) return v == SECRET end,
        })
        ns.Theme = { MakeMovable = function() end }
    end)

    it("skips a subtree whose visibility is secret", function()
        local auras = add(root, node({ visible = SECRET }))
        add(auras, node({ kind = "Button", unit = "party1" }))
        local header = add(root, node())
        local party2 = add(header, node({ kind = "Button", unit = "party2" }))

        ns.Anchors.Scan()

        assert.are.equal(party2, (ns.Anchors.FrameFor("party2")))
        local _, stacked = ns.Anchors.FrameFor("party1")
        assert.is_true(stacked)
    end)

    it("ignores a button whose unit attribute is secret", function()
        local header = add(root, node())
        add(header, node({ kind = "Button", unit = SECRET }))

        assert.has_no.errors(function() ns.Anchors.Scan() end)
    end)

    it("a lone player frame counts only when solo", function()
        local own = add(add(root, node()), node({ kind = "Button", unit = "player" }))

        ns.Anchors.Scan(false)
        local _, stacked = ns.Anchors.FrameFor("player")
        assert.is_true(stacked)

        ns.Anchors.Scan(true)
        assert.are.same({ own, false }, { ns.Anchors.FrameFor("player", true) })
    end)

    it("a spell button cast on the player is not a unit frame", function()
        add(root, node({ kind = "Button", unit = "player", action = "spell" }))

        ns.Anchors.Scan(true)

        assert.is_nil(ns.Anchors.FrameFor("player", true))
    end)

    it("no frame falls back to the stack, or to nothing when solo", function()
        ns.Anchors.Scan(true)
        local _, stacked = ns.Anchors.FrameFor("player")
        assert.is_true(stacked)
        assert.is_nil(ns.Anchors.FrameFor("player", true))
    end)

    local function stackAt()
        ns.DB = { row = { point = { "CENTER", -360, 120 } } }
        ns.EditMode = { Panels = function() return false end }
        local stack = ns.Anchors.Stack()
        local at
        function stack:ClearAllPoints() at = nil end
        function stack:SetPoint(...) at = { ... } end
        ns.Anchors.PlaceStack()
        return at
    end

    it("lines the members without a frame up under the player's frame shown solo", function()
        local own = add(add(root, node()), node({ kind = "Button", unit = "player" }))
        ns.Anchors.Scan(true)
        assert.are.same({ "TOPLEFT", own, "BOTTOMLEFT", 0, -2 }, stackAt())
    end)

    it("keeps the saved spot when no player frame is shown", function()
        ns.Anchors.Scan(true)
        local at = stackAt()
        assert.are.same({ "CENTER", -360, 120 }, { at[1], at[4], at[5] })
    end)
end)
