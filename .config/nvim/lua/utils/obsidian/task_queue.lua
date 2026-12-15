local M = {}
local index = require("utils.obsidian.index")

local closed = { done = true, closed = true, completed = true, cancelled = true, canceled = true }
local waiting = { waiting = true, blocked = true, deferred = true, someday = true, backlog = true }
local actionable = { inbox = true, active = true, todo = true, ["in progress"] = true, in_progress = true, open = true }
local priorities = { urgent = 1, critical = 1, high = 2, medium = 3, low = 4, none = 5 }
local preview_ns = vim.api.nvim_create_namespace("task_queue_preview")

local function text(value)
	return (type(value) == "string" or type(value) == "number") and tostring(value) or ""
end

local function priority_rank(value)
	local number = value:match("^p?(%d+)$")
	return priorities[value] or (number and tonumber(number) + 1) or priorities.none
end

local function color(task, state)
	local groups = { "TaskCritical", "TaskHigh", "TaskMedium", "TaskLow", "TaskNone" }
	return state == "done" and "TaskDone" or groups[math.min(math.max(priority_rank(task.priority or ""), 1), 5)]
end

local function vault_tasks(graph)
	local tasks = {}
	for _, node in ipairs(graph.nodes) do
		local meta = node.meta
		local status = vim.trim(text(meta.status)):lower()
		local aliases = type(meta.aliases) == "table" and meta.aliases or {}
		tasks[node] = {
			title = (node.label:match("^TASK%-%x+$") or node.label:match("^%d+%-%u%u%u%u$"))
					and (node.heading or (text(meta.id) ~= "" and text(meta.id)) or text(aliases[1]) or node.label)
				or node.label,
			source = "Obsidian",
			kind = text(meta.kind),
			status = status,
			closed = closed[status],
			waiting = waiting[status],
			unreadable = status ~= "" and not closed[status] and not waiting[status] and not actionable[status],
			priority = text(meta.priority):lower(),
			due = text(meta.due),
			path = node.path,
			rel = node.rel,
			id = text(meta.id),
			parents = meta.parents,
			include = status ~= "",
		}
		if meta.parents ~= nil and meta.parents ~= vim.NIL then
			tasks[node].include = true
		end
	end
	return tasks
end

local function connect(graph, local_tasks)
	local items = {}
	local visited = {}
	-- Children declare their parents; reverse these links for the tree and readiness.
	local children, invalid = {}, {}
	for node, task in pairs(local_tasks) do
		if task.parents ~= nil and task.parents ~= vim.NIL then
			local parents = vim.islist(task.parents) and task.parents or { task.parents }
			for _, value in ipairs(parents) do
				local target = vim.trim(text(value))
				local wiki = target:match("^%[%[([^|#^%]]+).-%]%]$")
				local parent, reason = graph.resolve(node, { target = wiki or target, wiki = wiki ~= nil }, true)
				if parent then
					children[parent] = children[parent] or {}
					table.insert(children[parent], node)
					local_tasks[parent].include = true
				else
					invalid[node] = (reason == "ambiguous" and "Ambiguous parent: " or "Missing parent: ") .. target
				end
			end
		end
	end
	for _, list in pairs(children) do
		table.sort(list, function(a, b)
			return a.rel < b.rel
		end)
	end
	local function visit(node)
		local task = local_tasks[node]
		if visited[node] then
			return task
		end
		visited[node] = true
		table.insert(items, task)
		task.dependencies = {}
		local seen = {}
		for _, child in ipairs(children[node] or {}) do
			local dependency = visit(child)
			if not seen[dependency] then
				seen[dependency] = true
				table.insert(task.dependencies, dependency)
			end
		end
		if invalid[node] then
			task.parent_warning = invalid[node]
		end
		return task
	end
	for _, node in ipairs(graph.nodes) do
		if local_tasks[node].include then
			visit(node)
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
			result = #task.dependencies > 0 and "done" or "unknown"
		end
		for _, dependency in ipairs(task.dependencies) do
			local prerequisite = state(dependency)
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
		"id: " .. text(item.task.id),
		"status: " .. text(item.task.status),
		"priority: " .. item.priority,
		"due: " .. item.due,
	}
	if item.task.parent_warning then
		table.insert(lines, "")
		table.insert(lines, item.task.parent_warning)
		table.insert(marks, { #lines - 1, 0, #lines[#lines], "DiagnosticWarn" })
	end
	table.insert(lines, "")
	local function add(task, indent)
		local state = item.state(task)
		local icon = state == "done" and "󰄴" or (state == "ready" and "●" or "")
		table.insert(lines, icon .. " " .. indent .. task.title)
		table.insert(marks, { #lines - 1, 0, #icon, color(task, state) })
		if task ~= item.task then
			table.insert(marks, { #lines - 1, #icon + 1 + #indent, #lines[#lines], "TaskRelated" })
		end
	end
	for _, parent in ipairs(item.required_by[item.task] or {}) do
		add(parent, "")
	end
	add(item.task, "  ")
	for _, child in ipairs(item.task.dependencies or {}) do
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

local function dependency_rows(entries, entry_for)
	local rows, expanded, visiting = {}, {}, {}
	local function walk(item, prefix, branch)
		local task = item.task
		local row = vim.tbl_extend("force", {}, item)
		row.indent = prefix .. (branch or "")
		table.insert(rows, row)
		if visiting[task] then
			return
		elseif expanded[task] then
			return
		end
		expanded[task], visiting[task] = true, true
		if branch then
			prefix = prefix .. (branch == "└─ " and "   " or "│  ")
		end
		local dependencies = task.dependencies or {}
		for i, dependency in ipairs(dependencies) do
			walk(entry_for(dependency), prefix, i == #dependencies and "└─ " or "├─ ")
		end
		visiting[task] = nil
	end
	for _, item in ipairs(entries) do
		if not item.required_by[item.task] then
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

local function link(task)
	if task.url then
		local label = task.title:gsub("[\\%[%]]", "\\%0")
		return "[" .. label .. "](" .. task.url .. ")"
	end
	return "[[" .. task.rel:gsub("%.md$", "") .. "]]"
end

function M.open(root)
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
		["<M-g>"] = {
			function()
				show("Graph")
			end,
			mode = { "i", "n" },
			desc = "Dependency graph",
		},
		["<C-y>"] = {
			function(p, item)
				if item and (item.task.url or item.task.rel) then
					vim.fn.setreg('"', link(item.task), "v")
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
			local icon = item.readiness == "done" and "󰄴" or (item.readiness == "ready" and "●" or "")
			return {
				{ icon .. " ", color(item.task, item.readiness) },
				{
					(item.indent or "")
						.. (item.task.reference and item.task.reference .. " " or "")
						.. item.task.title,
				},
			}
		end,
		sort = { fields = { "idx" } },
		preview = preview,
		confirm = function(p, item)
			p:close()
			if item and item.task.path then
				vim.cmd.edit({ args = { item.task.path } })
			elseif item and item.task.url then
				vim.ui.open(item.task.url)
			end
		end,
	})

	local function cancelled()
		return picker.closed
	end
	index.scan(root, function(graph)
		local notes = vault_tasks(graph)
		local function publish()
			if cancelled() then
				return
			end
			local tasks = connect(graph, notes)
			local state = analyze()
			local required_by, visited = {}, {}
			local function index_parents(task)
				if visited[task] then
					return
				end
				visited[task] = true
				for _, dependency in ipairs(task.dependencies or {}) do
					required_by[dependency] = required_by[dependency] or {}
					table.insert(required_by[dependency], task)
					index_parents(dependency)
				end
			end
			for _, task in ipairs(tasks) do
				index_parents(task)
			end
			local function entry_for(task)
				local item = {
					task = task,
					required_by = required_by,
					state = state,
					readiness = state(task),
					project = text(task.project),
					source = text(task.source),
					kind = text(task.kind),
					priority = text(task.priority),
					due = text(task.due),
				}
				item.text = table.concat({
					task.title,
					task.rel or task.reference or "",
					item.readiness,
					item.source,
					item.project,
					item.kind,
					item.priority,
					item.due,
				}, " ")
				return item
			end
			local all = vim.tbl_map(entry_for, tasks)
			table.sort(all, function(a, b)
				local a_due = a.due:match("^%d%d%d%d%-%d%d%-%d%d$") or "9999-99-99"
				local b_due = b.due:match("^%d%d%d%d%-%d%d%-%d%d$") or "9999-99-99"
				if a_due ~= b_due then
					return a_due < b_due
				end
				local a_priority, b_priority = priority_rank(a.priority), priority_rank(b.priority)
				if a_priority ~= b_priority then
					return a_priority < b_priority
				end
				return a.text:lower() < b.text:lower()
			end)
			entries = vim.tbl_filter(function(item)
				return item.task.status ~= "" and not item.task.closed
			end, all)
			graph_rows = dependency_rows(all, entry_for)
			show(view)
		end

		publish()
	end, cancelled)
	return picker
end

return M
