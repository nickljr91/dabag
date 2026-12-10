local ADDON, ns = ...

-- The sorter never remembers a plan. Every pass it looks at the bags as they are now,
-- works out where everything should end up, and makes the swaps that are still needed.
-- A swap the server rejects is therefore just retried on the next pass.

local PASS_INTERVAL = 0.2
local TIMEOUT = 30

local function GetMaxStack(itemID)
	local getInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
	local maxStack = select(8, getInfo(itemID))
	return maxStack
end

-- Every slot of every sortable bag, in bag order.
function ns.Snapshot()
	local slots, anyLocked = {}, false
	for bag = 0, NUM_BAG_SLOTS or 4 do
		local size = ns.BagSize(bag)
		if size > 0 and ns.IsSortableBag(bag) then
			for slot = 1, size do
				local entry = { bag = bag, slot = slot }
				local info = C_Container.GetContainerItemInfo(bag, slot)
				if info and info.itemID then
					local _, _, _, _, _, classID, subClassID = ns.GetItemInfoInstant(info.itemID)
					local count = info.stackCount or 1
					entry.item = {
						id = info.itemID,
						count = count,
						quality = info.quality or 1,
						link = info.hyperlink or "",
						classID = classID or 99,
						subClassID = subClassID or 99,
						cat = ns.Categorize(info.itemID, info.quality),
						max = GetMaxStack(info.itemID),
						sig = (info.hyperlink or info.itemID) .. "*" .. count,
					}
					if info.isLocked then anyLocked = true end
				end
				slots[#slots + 1] = entry
			end
		end
	end
	return slots, anyLocked
end

function ns.ItemBefore(a, b)
	if a.ci ~= b.ci then return a.ci < b.ci end
	if a.classID ~= b.classID then return a.classID < b.classID end
	if a.subClassID ~= b.subClassID then return a.subClassID < b.subClassID end
	if a.quality ~= b.quality then return a.quality > b.quality end
	if a.id ~= b.id then return a.id < b.id end
	if a.count ~= b.count then return a.count > b.count end
	return a.link < b.link
end

-- Returns target[slotIndex] = the item that should end up in that slot. Items are laid out
-- from the first slot of the backpack onward, grouped by category; empty slots end up last.
function ns.BuildTarget(slots)
	local catIndex = {}
	for i, c in ipairs(ns.GetCategories()) do catIndex[c.key] = i end

	local items = {}
	for _, s in ipairs(slots) do
		if s.item then
			s.item.ci = catIndex[s.item.cat] or 999
			items[#items + 1] = s.item
		end
	end
	table.sort(items, ns.ItemBefore)

	local target = {}
	for i, item in ipairs(items) do target[i] = item end
	return target
end

-- Two stacks of one item sometimes refuse to join (one is soulbound, on a timer or refundable
-- and the other is not). The game swaps them instead, which would repeat forever, so an item
-- whose partial stacks look the same after two join attempts is left alone for this sort.
local joinBefore, joinStrikes = {}, {}

-- Returns a list of {fromIndex, toIndex}; no slot appears twice in one pass.
function ns.ComputeMoves(slots, target)
	local moves = {}

	-- First join partial stacks, so that afterwards any two stacks of one item behave like a swap.
	local partial = {}
	for i, s in ipairs(slots) do
		local item = s.item
		if item and item.max and item.max > 1 and item.count < item.max then
			partial[item.id] = partial[item.id] or {}
			table.insert(partial[item.id], i)
		end
	end
	for id, list in pairs(partial) do
		if #list > 1 and (joinStrikes[id] or 0) < 2 then
			local counts = {}
			for k, i in ipairs(list) do counts[k] = slots[i].item.count end
			table.sort(counts)
			local state = table.concat(counts, ",")
			joinStrikes[id] = joinBefore[id] == state and (joinStrikes[id] or 0) + 1 or 0
			joinBefore[id] = state
			if joinStrikes[id] < 2 then
				for k = 2, #list, 2 do moves[#moves + 1] = { list[k], list[k - 1] } end
			end
		end
	end
	if #moves > 0 then return moves end

	local sources = {} -- signature -> slots holding that item which are not where they belong
	for j, s in ipairs(slots) do
		local item = s.item
		if item and not (target[j] and target[j].sig == item.sig) then
			sources[item.sig] = sources[item.sig] or {}
			table.insert(sources[item.sig], j)
		end
	end

	local busy = {}
	for i, s in ipairs(slots) do
		local want = target[i]
		if want and not busy[i] and not (s.item and s.item.sig == want.sig) then
			local list = sources[want.sig]
			while list and #list > 0 do
				local j = table.remove(list)
				if not busy[j] then
					moves[#moves + 1] = { j, i }
					busy[i], busy[j] = true, true
					break
				end
			end
		end
	end
	return moves
end

local ticker, startedAt, movedAnything

local function Stop(message)
	if ticker then ticker:Cancel() end
	ticker = nil
	if message then ns.Print(message) end
	ns.Refresh()
end

local function Pass()
	if GetTime() - startedAt > TIMEOUT then
		return Stop("Sorting stopped after " .. TIMEOUT .. " seconds without finishing. Press Sort again to continue.")
	end
	if CursorHasItem() then return end -- the player is holding something; wait
	local slots, anyLocked = ns.Snapshot()
	if anyLocked then return end -- the server is still confirming the previous moves
	local moves = ns.ComputeMoves(slots, ns.BuildTarget(slots))
	if #moves == 0 then
		return Stop(movedAnything and "Bags sorted." or "Bags are already sorted.")
	end
	movedAnything = true
	for _, move in ipairs(moves) do
		local from, to = slots[move[1]], slots[move[2]]
		C_Container.PickupContainerItem(from.bag, from.slot)
		C_Container.PickupContainerItem(to.bag, to.slot)
		if CursorHasItem() then ClearCursor() end
	end
end

-- An error inside a pass would otherwise kill the timer silently and leave the sorter
-- believing it is still running, so nothing could ever start it again.
local function SafePass()
	local ok, err = pcall(Pass)
	if not ok then Stop("Sorting hit an error and stopped: " .. tostring(err)) end
end

-- Sorting only ever happens when the player asks for it (Sort button or /dab sort).
function ns.StartSort()
	if ticker then
		ns.Print("Already sorting...")
		return
	end
	if CursorHasItem() then ClearCursor() end
	startedAt, movedAnything = GetTime(), false
	joinBefore, joinStrikes = {}, {}
	ticker = C_Timer.NewTicker(PASS_INTERVAL, SafePass)
	SafePass()
end

function ns.IsSorting()
	return ticker ~= nil
end
