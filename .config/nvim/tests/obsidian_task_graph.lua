-- Run: nvim --headless -u NONE -l tests/obsidian_task_graph.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local data = vim.fn.stdpath("data") .. "/lazy/"
vim.opt.rtp:prepend({ data .. "obsidian.nvim", data .. "snacks.nvim" })
vim.o.columns, vim.o.lines = 140, 40
require("snacks").setup({ picker = { enabled = true } })
local root = vim.fn.tempname()
vim.fn.mkdir(root, "p")
local function write(name, status, parents)
	local lines = { "---", "id: " .. name }
	if status then
		table.insert(lines, "status: " .. status)
		table.insert(lines, "priority: high")
	end
	if parents then
		table.insert(lines, "parents:")
		for _, parent in ipairs(parents) do
			table.insert(lines, '  - "[[' .. parent .. ']]"')
		end
	end
	vim.list_extend(lines, { "---", "# " .. name })
	vim.fn.writefile(lines, root .. "/" .. name .. ".md")
end
write("Parent", "todo")
write("Child", "active", { "Parent", "Area" })
write("Done", "done", { "Child" })
write("Area")
write("Other")
vim.cmd.edit({ args = { root .. "/Child.md" } })
local s = require("utils.obsidian.graph").open({ root = root, tasks = true })
assert(vim.wait(5000, function() return s.graph and not s.loading end))
assert(#s.graph.nodes == 3 and #s.graph.edges == 2)
assert(not s.graph.by_path[root .. "/Area.md"] and not s.graph.by_path[root .. "/Other.md"])
local child = s.graph.by_path[root .. "/Child.md"]
local parent = s.graph.by_path[root .. "/Parent.md"]
local done = s.graph.by_path[root .. "/Done.md"]
assert(s.selected == child and child.parents[parent] and child.children[done])
s.paused, s.interacted = true, true
parent.x, parent.y, child.x, child.y, done.x, done.y = -16, 0, 0, 0, 16, 0
s.cx, s.cy, s.zoom = 0, 0, 1
s.camera = { cx = 0, cy = 0, zoom = 1 }
vim.fn.maparg("b", "n", false, true).callback()
local colors = {}
for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(s.buf, vim.api.nvim_get_namespaces().obsidian_graph, 0, -1, { details = true })) do
	colors[mark[4].hl_group] = true
end
assert(colors.TaskGraphParent and colors.TaskGraphChild, "Parent and child edges have distinct colors")
assert(s.panel_win and vim.api.nvim_win_is_valid(s.panel_win))
local text = table.concat(vim.api.nvim_buf_get_lines(s.panel_buf, 0, -1, false), "\n")
assert(text:find("id: Child", 1, true) and text:find("Parent", 1, true) and text:find("Done", 1, true))
assert(text:find("Area", 1, true), "The detail pane retains non-task parents")
local marks = vim.api.nvim_buf_get_extmarks(s.panel_buf, vim.api.nvim_get_namespaces().task_queue_preview, 0, -1, { details = true })
local property, related = false, 0
for _, mark in ipairs(marks) do
	property = property or mark[4].hl_group == "@property"
	related = related + (mark[4].hl_group == "TaskRelated" and 1 or 0)
end
assert(property and related == 3)
local mapping = vim.fn.maparg("<Tab>", "n", false, true)
mapping.callback()
assert(vim.wait(1000, function() return s.selected ~= child end))
text = table.concat(vim.api.nvim_buf_get_lines(s.panel_buf, 0, -1, false), "\n")
assert(text:find("id: " .. s.selected.task.id, 1, true), "Pane follows the selection")
local graph_win, panel_win = s.win, s.panel_win
vim.fn.maparg("q", "n", false, true).callback()
assert(not vim.api.nvim_win_is_valid(graph_win) and not vim.api.nvim_win_is_valid(panel_win))
write("Grandparent", "todo")
write("Parent", "todo", { "Grandparent" })
write("Unrelated", "todo")
local local_graph = require("utils.obsidian.graph").open({ root = root, tasks = true })
assert(vim.wait(5000, function() return local_graph.graph and not local_graph.loading end))
assert(#local_graph.view.nodes == 5 and local_graph.selected.task.id == "Child")
vim.fn.maparg("[", "n", false, true).callback()
assert(local_graph.local_view and local_graph.depth == 1 and local_graph.focus == local_graph.selected)
assert(#local_graph.view.nodes == 3, "Depth 1 includes only direct task neighbors")
vim.fn.maparg("]", "n", false, true).callback()
assert(local_graph.depth == 2 and #local_graph.view.nodes == 4, "Depth 2 includes the grandparent")
vim.fn.maparg("[", "n", false, true).callback()
assert(local_graph.depth == 1 and #local_graph.view.nodes == 3)
vim.fn.maparg("g", "n", false, true).callback()
assert(not local_graph.local_view and #local_graph.view.nodes == 5)
vim.fn.maparg("q", "n", false, true).callback()
vim.fn.delete(root, "rf")
print("Visual task graph tests passed")
