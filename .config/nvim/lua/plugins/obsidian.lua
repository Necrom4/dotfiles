return {
	"obsidian-nvim/obsidian.nvim",
	version = "*",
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
					Project = { notes_subdir = "Projects" },
				},
			},
			daily_notes = {
				date_format = "YYYY-MM-DD",
				template = "Daily",
				default_tags = { "daily-notes" },
			},
			picker = { name = "snacks.picker" },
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
		require("obsidian_graph").setup()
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
				vim.cmd("botright 100vsplit")
				vim.cmd.edit({ args = { path } })
				vim.wo.winfixwidth = true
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
				vim.ui.input({ prompt = "Task title: " }, function(title)
					if title and vim.trim(title) ~= "" then
						vim.cmd({ cmd = "Obsidian", args = { "new_from_template", vim.trim(title), "Task" } })
					end
				end)
			end,
			desc = "New task note",
		},
		{
			"<leader>nP",
			function()
				vim.ui.input({ prompt = "Project title: " }, function(title)
					if title and vim.trim(title) ~= "" then
						vim.cmd({ cmd = "Obsidian", args = { "new_from_template", vim.trim(title), "Project" } })
					end
				end)
			end,
			desc = "New project note",
		},
	},
}
