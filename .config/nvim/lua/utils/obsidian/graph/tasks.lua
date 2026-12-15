local queue = require("utils.obsidian.task_queue")
local M = {}

function M.build(vault)
	local tasks, state = queue.model(vault)
	local graph = { root = vault.root, nodes = {}, edges = {}, by_path = {}, warnings = vault.warnings }
	for _, task in ipairs(tasks) do
		if task.status ~= "" then
			local node = vault.by_path[task.path]
			node.task, node.state = task, state
			node.neighbors, node.parents, node.children, node.degree = {}, {}, {}, 0
			graph.by_path[node.path] = node
			table.insert(graph.nodes, node)
		end
	end
	for _, child in ipairs(graph.nodes) do
		for _, task in ipairs(child.task.parents) do
			local parent = graph.by_path[task.path]
			if parent then
				child.parents[parent], parent.children[child] = true, true
				if parent ~= child and not child.neighbors[parent] then
					child.neighbors[parent], parent.neighbors[child] = true, true
					child.degree, parent.degree = child.degree + 1, parent.degree + 1
					table.insert(graph.edges, { parent, child })
				end
			end
		end
	end
	return graph
end

return M
