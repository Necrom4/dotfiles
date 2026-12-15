return {
	"obsidian-nvim/obsidian.nvim",
	version = "*",
	ft = "markdown",
	opts = function()
		local class = vim.trim(string.lower(require("utils.git").yadm_config("local.class")))
		if class == "" then
			vim.notify(
				"obsidian.nvim: yadm config `local.class` is not set; falling back to 'default'",
				vim.log.levels.WARN
			)
			class = "default"
		end

		local vault_path = vim.fn.expand("~/vaults/" .. class)
		if vim.fn.isdirectory(vault_path) == 0 then
			vim.fn.mkdir(vault_path, "p")
		end

		return {
			legacy_commands = false, -- this will be removed in 4.0.0
			templates = {
				folder = vim.fn.stdpath("config") .. "/obsidian/templates",
				customizations = {
					Task = { notes_subdir = "Tasks" },
				},
			},
			daily_notes = {
				date_format = "YYYY-MM-DD",
				template = "Daily",
				default_tags = { "daily-notes" },
			},
			picker = { name = "snacks.picker" },
			link = { format = "absolute" },
			note_id_func = function(title, dir)
				if title and vim.trim(title) ~= "" then
					return vim.trim(title)
				end
				local name, suffix = "Untitled", 0
				while dir and (dir / (name .. ".md")):exists() do
					suffix = suffix + 1
					name = "Untitled " .. suffix
				end
				return name
			end,
			note_path_func = function(spec)
				if spec.id:match("^%d%d%d%d%-%d%d%-%d%d$") then
					return spec.dir / (spec.id .. ".md")
				end
				local name
				repeat
					name = require("obsidian.builtin").zettel_id()
				until not (spec.dir / (name .. ".md")):exists()
				return spec.dir / (name .. ".md")
			end,
			-- Alt-x is the task editor; Enter remains for links/tags/folds.
			checkbox = {
				enabled = false,
				create_new = false,
				order = { " ", "/", "x" },
			},
			ui = {
				enable = false,
			},
			workspaces = {
				{
					name = class,
					path = vault_path,
				},
			},
		}
	end,
	config = function(_, opts)
		require("obsidian").setup(opts)
		local completion = require("obsidian.completion.util")
		local excluded = completion.trigger_is_excluded
		completion.trigger_is_excluded = function(request, start_col, end_col)
			if request.bufnr and request.line and vim.bo[request.bufnr].filetype == "markdown" then
				local lines = vim.api.nvim_buf_get_lines(request.bufnr, 0, request.line + 1, false)
				local line = lines[#lines] or ""
				local before = line:sub(1, start_col)
				if
					lines[1] == "---"
					and (before:match('^%s*[%w_-]+:%s*"[^"]*$') or before:match('^%s*%-%s*"[^"]*$'))
				then
					for i = 2, #lines do
						if lines[i] == "---" or lines[i] == "..." then
							return excluded(request, start_col, end_col)
						end
					end
					return false
				end
			end
			return excluded(request, start_col, end_col)
		end
		require("utils.obsidian.graph").setup()
	end,
	cmd = { "Obsidian" },
	keys = {
		{ "<leader>n<leader>", "<cmd>Obsidian<cr>", desc = "Obsidian" },
		{
			"<leader>nn",
			function()
				local root = tostring(require("obsidian.api").resolve_workspace_dir())
				local path = vim.fs.joinpath(root, "Notes.md")
				local lowercase = vim.fs.joinpath(root, "notes.md")
				if vim.fn.filereadable(path) == 0 and vim.fn.filereadable(lowercase) == 1 then
					path = lowercase
				end
				vim.cmd.edit({ args = { path } })
			end,
			desc = "Open notes",
		},
		{ "<leader>nN", "<cmd>Obsidian new<cr>", desc = "New note" },
		{ "<leader>nd", "<cmd>Obsidian today<cr>", desc = "Today's note" },
		{ "<leader>ny", "<cmd>Obsidian today -1<cr>", desc = "Yesterday's note" },
		{ "<leader>fn", "<cmd>Obsidian quick_switch<cr>", desc = "Find vault note" },
		{ "<leader>sn", "<cmd>Obsidian search<cr>", desc = "Search notes" },
		{ "<leader>nb", "<cmd>Obsidian backlinks<cr>", desc = "Note backlinks" },
		{ "<leader>np", "<cmd>Obsidian properties status<cr>", desc = "Tasks by status" },
		{
			"<leader>nt",
			function()
				local root = tostring(require("obsidian.api").resolve_workspace_dir())
				require("utils.obsidian.task_queue").open(root)
			end,
			desc = "Next actions",
		},
		{
			"<leader>nT",
			function()
				vim.ui.input({ prompt = "Task title: " }, function(title)
					if title and vim.trim(title) ~= "" then
						title = vim.trim(title)
						require("obsidian.actions").new_from_template(title, "Task", function(note)
							note:open({ sync = true })
						end)
					end
				end)
			end,
			desc = "New task note",
		},
	},
}
