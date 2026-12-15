local M = {}
local index = require("utils.obsidian.index")

local closed = { done = true, closed = true, completed = true, cancelled = true, canceled = true }
local waiting = { waiting = true, blocked = true, deferred = true, someday = true, backlog = true }
local actionable = { inbox = true, active = true, todo = true, ["in progress"] = true, in_progress = true, open = true }
local priorities = { urgent = 1, critical = 1, high = 2, medium = 3, low = 4, none = 5 }
local priority_colors = { "TaskCritical", "TaskHigh", "TaskMedium", "TaskLow", "TaskNone" }
local status_icons = { done = "󰄴", ready = "●" }
local preview_ns = vim.api.nvim_create_namespace("task_queue_preview")

local function text(value)
	return (type(value) == "string" or type(value) == "number") and tostring(value) or ""
end

local function priority_rank(value)
	local number = value:match("^p?(%d+)$")
	return priorities[value] or (number and tonumber(number) + 1) or priorities.none
end

local function color(task, state)
	return state == "done" and "TaskDone" or priority_colors[math.min(priority_rank(task.priority), #priority_colors)]
end

local function vault_tasks(graph)
	local tasks = {}
	for _, node in ipairs(graph.nodes) do
		local meta = node.meta
		local status = vim.trim(text(meta.status)):lower()
		local aliases = type(meta.aliases) == "table" and meta.aliases or {}
		local id, title = text(meta.id), node.label
		if title:match("^TASK%-%x+$") or title:match("^%d+%-%u%u%u%u$") then
			local alias = text(aliases[1])
			title = node.heading or (id ~= "" and id) or (alias ~= "" and alias) or node.label
		end
		tasks[node] = {
			title = title,
			kind = text(meta.kind),
			status = status,
			closed = closed[status],
			waiting = waiting[status],
			unreadable = status ~= "" and not closed[status] and not waiting[status] and not actionable[status],
			priority = text(meta.priority):lower(),
			due = text(meta.due),
			path = node.path,
			rel = node.rel,
			id = id,
			parents = {},
			children = {},
		}
	end
	-- Children declare their parents; reverse these links for the tree and readiness.
	for _, node in ipairs(graph.nodes) do
		local task, declared = tasks[node], node.meta.parents
		if declared ~= nil and declared ~= vim.NIL then
			local parents = vim.islist(declared) and declared or { declared }
			local seen = {}
			for _, value in ipairs(parents) do
				local target = vim.trim(text(value))
				local wiki = target:match("^%[%[([^|#^%]]+).-%]%]$")
				local destination, reason = graph.resolve(node, { target = wiki or target, wiki = wiki ~= nil }, true)
				local parent = tasks[destination]
				if parent then
					if not seen[parent] then
						seen[parent] = true
						table.insert(task.parents, parent)
						table.insert(parent.children, task)
					end
				else
					task.parent_warning = (reason == "ambiguous" and "Ambiguous parent: " or "Missing parent: ") .. target
				end
			end
		end
	end
	local items = {}
	for _, node in ipairs(graph.nodes) do
		local task, declared = tasks[node], node.meta.parents
		if task.status ~= "" or #task.children > 0 or (declared ~= nil and declared ~= vim.NIL) then
			table.insert(items, task)
		end
	end
	return items
end

local function analyze()
	local visiting, states = {}, {}
	local function state(task)
		if visiting[task] or task.unreadable then
			return "unknown"
		end
		if task.closed then
			return "done"
		end
		if states[task] then
			return states[task]
		end
		visiting[task] = true
		local result = task.waiting and "waiting" or "ready"
		if task.status == "" then
			result = #task.children > 0 and "done" or "unknown"
		end
		for _, child in ipairs(task.children) do
			local prerequisite = state(child)
			if prerequisite == "unknown" then
				result = "unknown"
				break
			elseif prerequisite ~= "done" then
				result = "blocked"
			end
		end
		visiting[task] = nil
		states[task] = result
		return result
	end
	return state
end

local function preview(ctx)
	local item = ctx.item
	local marks = {}
	local lines = {
		"id: " .. item.task.id,
		"status: " .. item.task.status,
		"priority: " .. item.task.priority,
		"due: " .. item.task.due,
	}
	if item.task.parent_warning then
		table.insert(lines, "")
		table.insert(lines, item.task.parent_warning)
		table.insert(marks, { #lines - 1, 0, #lines[#lines], "DiagnosticWarn" })
	end
	table.insert(lines, "")
	local function add(task, indent)
		local state = item.state(task)
		local icon = status_icons[state] or ""
		table.insert(lines, icon .. " " .. indent .. task.title)
		table.insert(marks, { #lines - 1, 0, #icon, color(task, state) })
		if task ~= item.task then
			table.insert(marks, { #lines - 1, #icon + 1 + #indent, #lines[#lines], "TaskRelated" })
		end
	end
	for _, parent in ipairs(item.task.parents) do
		add(parent, "")
	end
	add(item.task, "  ")
	for _, child in ipairs(item.task.children) do
		add(child, "    ")
	end
	ctx.preview:set_title("Task")
	ctx.preview:set_lines(lines)
	local buf = ctx.preview.win.buf
	vim.api.nvim_buf_clear_namespace(buf, preview_ns, 0, -1)
	for i = 1, 4 do
		local colon = assert(lines[i]:find(":", 1, true))
		table.insert(marks, { i - 1, 0, colon - 1, "@property" })
		table.insert(marks, { i - 1, colon - 1, colon, "@punctuation.delimiter" })
		if #lines[i] > colon + 1 then
			table.insert(marks, { i - 1, colon + 1, #lines[i], "String" })
		end
	end
	for _, mark in ipairs(marks) do
		vim.api.nvim_buf_set_extmark(buf, preview_ns, mark[1], mark[2], { end_col = mark[3], hl_group = mark[4] })
	end
end

local function dependency_rows(entries, by_task)
	local rows, expanded = {}, {}
	local function walk(item, prefix, branch)
		local task = item.task
		local row = vim.tbl_extend("force", {}, item)
		row.indent = prefix .. (branch or "")
		table.insert(rows, row)
		if expanded[task] then
			return
		end
		expanded[task] = true
		if branch then
			prefix = prefix .. (branch == "└─ " and "   " or "│  ")
		end
		for i, child in ipairs(task.children) do
			walk(by_task[child], prefix, i == #task.children and "└─ " or "├─ ")
		end
	end
	for _, item in ipairs(entries) do
		if #item.task.parents == 0 then
			walk(item, "")
		end
	end
	-- A cycle can leave a component without a root.
	for _, item in ipairs(entries) do
		if not expanded[item.task] then
			walk(item, "")
		end
	end
	return rows
end

function M.highlights()
	for name, color in pairs({
		TaskCritical = "#FF757F",
		TaskHigh = "#FF966C",
		TaskMedium = "#FFC777",
		TaskLow = "#C3E88D",
		TaskNone = "#787E93",
		TaskDone = "#65BCFF",
	}) do
		vim.api.nvim_set_hl(0, name, { fg = color })
	end
	local normal = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
	local fg, bg = normal.fg or 0xc0caf5, normal.bg or 0x1a1b26
	local function channel(value, shift)
		return bit.band(bit.rshift(value, shift), 0xff)
	end
	local related = 0
	for _, shift in ipairs({ 16, 8, 0 }) do
		local blended = math.floor(channel(fg, shift) * 0.65 + channel(bg, shift) * 0.35 + 0.5)
		related = related + bit.lshift(blended, shift)
	end
	vim.api.nvim_set_hl(0, "TaskRelated", { fg = related })
end

function M.model(graph)
	return vault_tasks(graph), analyze()
end

function M.preview(buf, task, state)
	preview({
		item = { task = task, state = state },
		preview = {
			win = { buf = buf },
			set_title = function() end,
			set_lines = function(_, lines)
				vim.bo[buf].modifiable = true
				vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
				vim.bo[buf].modifiable = false
			end,
		},
	})
end

function M.open(root)
	M.highlights()
	local entries, graph_rows, view = {}, {}, "Next"
	local picker

	local function show(new_view)
		view = new_view
		picker.opts.title = "Tasks - " .. view
		picker.title = picker.opts.title
		picker:update_titles()
		picker:find()
	end

	local keys = {
		["<M-n>"] = {
			function()
				show("Next")
			end,
			mode = { "i", "n" },
			desc = "Ready tasks",
		},
		["<M-b>"] = {
			function()
				show("Waiting")
			end,
			mode = { "i", "n" },
			desc = "Blocked, waiting or unknown",
		},
		["<M-a>"] = {
			function()
				show("All")
			end,
			mode = { "i", "n" },
			desc = "All open tasks",
		},
		["<M-t>"] = {
			function()
				show("Graph")
			end,
			mode = { "i", "n" },
			desc = "Dependency graph",
		},
		["<M-g>"] = {
			function(p)
				p:close()
				require("utils.obsidian.graph").open({ root = root, tasks = true })
			end,
			mode = { "i", "n" },
			desc = "Visual task graph",
		},
		["<C-y>"] = {
			function(p, item)
				if item then
					vim.fn.setreg('"', "[[" .. item.task.rel:gsub("%.md$", "") .. "]]", "v")
					p:close()
					vim.notify("Task link copied to the unnamed register")
				end
			end,
			mode = { "i", "n" },
			desc = "Copy task link for a note",
		},
	}
	picker = Snacks.picker({
		title = "Tasks - Next",
		show_empty = true,
		layout = { preset = "default" },
		win = { input = { keys = keys }, list = { keys = keys } },
		finder = function()
			if view == "Graph" then
				return graph_rows
			end
			return vim.tbl_filter(function(item)
				return view == "All"
					or (view == "Next" and item.readiness == "ready")
					or (view == "Waiting" and item.readiness ~= "ready")
			end, entries)
		end,
		format = function(item)
			local icon = status_icons[item.readiness] or ""
			return {
				{ icon .. " ", color(item.task, item.readiness) },
				{ (item.indent or "") .. item.task.title },
			}
		end,
		sort = { fields = { "idx" } },
		preview = preview,
		confirm = function(p, item)
			p:close()
			if item then
				vim.cmd.edit({ args = { item.task.path } })
			end
		end,
	})

	local function cancelled()
		return picker.closed
	end
	index.scan(root, function(graph)
		if cancelled() then
			return
		end
		local state = analyze()
		local all, by_task = {}, {}
		for _, task in ipairs(vault_tasks(graph)) do
			local readiness = state(task)
			local item = {
				task = task,
				state = state,
				readiness = readiness,
				text = table.concat({
					task.title, task.rel, readiness, "Obsidian", task.kind, task.priority, task.due,
				}, " "),
			}
			by_task[task] = item
			table.insert(all, item)
		end
		table.sort(all, function(a, b)
			local a_due = a.task.due:match("^%d%d%d%d%-%d%d%-%d%d$") or "9999-99-99"
			local b_due = b.task.due:match("^%d%d%d%d%-%d%d%-%d%d$") or "9999-99-99"
			if a_due ~= b_due then
				return a_due < b_due
			end
			local a_priority, b_priority = priority_rank(a.task.priority), priority_rank(b.task.priority)
			if a_priority ~= b_priority then
				return a_priority < b_priority
			end
			return a.text:lower() < b.text:lower()
		end)
		entries = vim.tbl_filter(function(item)
			return item.task.status ~= "" and not item.task.closed
		end, all)
		graph_rows = dependency_rows(all, by_task)
		show(view)
	end, cancelled)
	return picker
end

return M
