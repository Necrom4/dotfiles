return {
	{
		"folke/snacks.nvim",
		keys = {
			-- Disable keymaps
			{ "<leader>,", false },
			{ "<leader>/", false },
			{ "<leader>:", false },
			{ "<leader>e", false },
			{ "<leader>E", false },
			{ "<leader>fc", false },
			{ "<leader>gD", false },
			{ "<leader>gI", false },
			{ "<leader>gP", false },
			{ "<leader>gS", false },
			{ "<leader>gd", false },
			{ "<leader>gi", false },
			{ "<leader>gp", false },
			{ "<leader>gs", false },
			{ "<leader>n", false },
			{ "<leader>sC", false },
			{ "<leader>sc", false },
			{ "<leader>sR", false },
			{ "<leader>sw", mode = { "n", "x" }, false },
			{ "<leader>sW", mode = { "n", "x" }, false },
			{ "<leader>uC", false },
			{ "<leader>un", false },
			{ "<leader>.", false },
			{
				"<leader><leader>",
				function()
					Snacks.picker.smart()
				end,
				desc = "Smart Picker",
				silent = true,
			},
			{
				"<leader>=",
				function()
					Snacks.picker.resume()
				end,
				desc = "Resume Picker",
				silent = true,
			},
			{
				"<leader><cr>",
				function()
					Snacks.picker()
				end,
				desc = "Snacks Picker",
				silent = true,
			},
			{
				"<leader>fb",
				function()
					Snacks.picker.buffers({ current = false })
				end,
				desc = "Buffers",
				silent = true,
			},
			{
				"<leader>fy",
				function()
					-- yanky registers the snacks source in its setup
					require("lazy").load({ plugins = { "yanky.nvim" } })
					Snacks.picker.yanky()
				end,
				desc = "Yanky Picker",
				silent = true,
			},
			{
				"<leader>hc",
				function()
					Snacks.picker.command_history()
				end,
				desc = "Command",
			},
			{
				"<leader>hs",
				function()
					Snacks.picker.search_history()
				end,
				desc = "Search",
			},
			{
				"<leader>ns",
				function()
					Snacks.scratch()
				end,
				desc = "Scratch",
				silent = true,
			},
			{
				"<leader>ni",
				function()
					vim.api.nvim_put({ os.date("%Y-%m-%d") }, "c", true, true)
				end,
				desc = "Insert date",
			},
			{
				"<leader>nI",
				function()
					vim.api.nvim_put({ os.date("%H:%M") }, "c", true, true)
				end,
				desc = "Insert time",
			},
			{
				"<leader>nD",
				function()
					require("utils.datetime_picker").open()
				end,
				desc = "Choose date/time",
			},
			{
				"<leader>sc",
				function()
					Snacks.picker.commands()
				end,
				desc = "Commands",
			},
			{
				"<leader>sb",
				function()
					Snacks.picker.grep_buffers()
				end,
				desc = "Buffers",
			},
			{
				"<leader>sg",
				function()
					Snacks.picker.grep_word({ cwd = LazyVim.root() })
				end,
				desc = "Grep Selection (Root Dir)",
				mode = "x",
			},
			{
				"<leader>sG",
				function()
					Snacks.picker.grep_word()
				end,
				desc = "Grep Selection (cwd)",
				mode = "x",
			},
			{
				"<leader>sl",
				function()
					Snacks.picker.lines()
				end,
				desc = "Lines",
			},
			{
				"<leader>ss",
				function()
					Snacks.picker.spelling()
				end,
				desc = "Spelling",
			},
			{
				"<leader>tf",
				function()
					Snacks.terminal("zsh", { cwd = vim.fn.expand("%:p:h") })
				end,
				desc = "Buffer Dir (floating)",
				silent = true,
			},
			{
				"<leader>tt",
				function()
					Snacks.terminal(nil, { cwd = LazyVim.root() })
				end,
				desc = "Root Dir",
				silent = true,
			},
			{
				"<leader>tT",
				function()
					Snacks.terminal()
				end,
				desc = "CWD",
				silent = true,
			},
			{
				"<leader>ua",
				function()
					Snacks.toggle.animate():toggle()
					-- Neovide draws its own cursor trail and does not load either plugin.
					if not vim.g.neovide then
						vim.b.minianimate_disable = not vim.b.minianimate_disable
						-- smear-cursor is lazy, so only toggle it once it exists --
						-- but never let that gate the mini.animate toggle above.
						if package.loaded["smear_cursor"] then
							require("smear_cursor").toggle()
						end
					end
				end,
				desc = "Toggle Animations",
				silent = true,
			},
			{
				"<leader>xx",
				function()
					Snacks.picker.explorer({ cwd = LazyVim.root() })
				end,
				desc = "Root Dir",
				silent = true,
			},
			{
				"<leader>xX",
				function()
					Snacks.picker.explorer()
				end,
				desc = "CWD",
				silent = true,
			},
			{
				"<c-w>z",
				function()
					Snacks.toggle.zoom():toggle()
				end,
				desc = "Toggle maximize",
				silent = true,
			},
			{
				"<leader>.d",
				function()
					Snacks.dashboard.open()
				end,
				desc = "Dashboard",
				silent = true,
			},
			-- use Snacks for default LazyVim LSP function keymaps
			{
				"grd",
				function()
					Snacks.picker.lsp_definitions()
				end,
				desc = "Goto Definition",
			},
			{
				"grD",
				function()
					Snacks.picker.lsp_declarations()
				end,
				desc = "Goto Declaration",
			},
			{
				"gri",
				function()
					Snacks.picker.lsp_implementations()
				end,
				desc = "Goto Implementation",
			},
			{
				"grr",
				function()
					Snacks.picker.lsp_references()
				end,
				desc = "References",
			},
			{
				"grt",
				function()
					Snacks.picker.lsp_type_definitions()
				end,
				desc = "Goto Type Definition",
			},
		},
		opts = {
			bigfile = {
				enabled = true,
				setup = function(ctx)
					-- defaults
					if vim.fn.exists(":NoMatchParen") ~= 0 then
						vim.cmd([[NoMatchParen]])
					end
					Snacks.util.wo(
						0,
						{ foldmethod = "manual", foldenable = false, statuscolumn = "", conceallevel = 0 }
					)
					vim.b.completion = false
					vim.b.minianimate_disable = true
					vim.b.minihipatterns_disable = true
					vim.b[ctx.buf].snacks_scroll = false
					vim.bo[ctx.buf].swapfile = false
					vim.schedule(function()
						if vim.api.nvim_buf_is_valid(ctx.buf) then
							vim.bo[ctx.buf].syntax = ctx.ft
						end
					end)

					-- mine
					vim.b.minidiff_disable = true
					if vim.fn.exists(":UfoDetach") ~= 0 then
						vim.cmd("UfoDetach")
					end
				end,
			},
			dashboard = {
				enabled = true,
				preset = {
					keys = {
						{ icon = " ", key = "n", desc = "New File", action = ":ene" },
						{
							icon = "󰥨 ",
							key = "f",
							desc = "Find File",
							action = function()
								Snacks.dashboard.pick("files", { cwd = "." })
							end,
						},
						{
							icon = "󰈞 ",
							key = "g",
							desc = "Find Text",
							action = function()
								Snacks.dashboard.pick("live_grep")
							end,
						},
						{
							icon = " ",
							key = "r",
							desc = "Recent Files",
							action = function()
								Snacks.dashboard.pick("oldfiles")
							end,
						},
						{
							icon = " ",
							key = "c",
							desc = "Config",
							action = function()
								require("utils.git").pick_yadm_files()
							end,
						},
						{
							icon = " ",
							key = "p",
							desc = "Plugins",
							action = function()
								Snacks.picker.lazy()
							end,
						},
						{ icon = " ", key = "s", desc = "Restore Session", section = "session" },
						{ icon = " ", key = "q", desc = "Quit", action = ":quit" },
					},
				},
				sections = {
					function()
						return {
							header = require("utils.dashboard").header,
							padding = 1,
							pane = 1,
						}
					end,
					{
						pane = 1,
						section = "terminal",
						cmd = "curl -s 'https://wttr.in/?0FQ' | sed 's/^/               /' || echo -n",
						height = 6,
					},
					{ pane = 1, section = "startup" },
					{ pane = 2, section = "keys", padding = 1 },
					{
						pane = 2,
						icon = " ",
						title = "RECENT FILES",
						section = "recent_files",
						indent = 2,
						padding = 1,
					},
					{ pane = 2, icon = "󰙅 ", title = "PROJECTS", section = "projects", indent = 2, padding = 1 },
					function()
						local root = Snacks.git.get_root()
						if not root then
							return nil
						end

						local branch = vim.fn.trim(vim.fn.system({ "git", "-C", root, "branch", "--show-current" }))

						return {
							pane = 2,
							icon = " ",
							title = "GIT STATUS" .. (branch ~= "" and (" [" .. branch .. "]") or ""),
							section = "terminal",
							cmd = "git --no-pager diff --stat -B -M -C && git status --short --renames",
							height = 5,
							padding = 1,
							ttl = 5 * 60,
							indent = 2,
						}
					end,
					{
						pane = 2,
						section = "terminal",
						enabled = function()
							return Snacks.git.get_root() == nil
						end,
						cmd = "rmatrix -C red -b",
						height = 6,
						indent = 2,
						padding = 1,
					},
				},
			},
			dim = {
				enabled = false,
				scope = {
					min_size = 5,
					max_size = 20,
					siblings = false,
				},
			},
			indent = { enabled = true },
			input = { enabled = true },
			lazygit = {
				enabled = true,
			},
			notifier = { enabled = false, style = "fancy" },
			picker = {
				enabled = true,
				sources = {
					explorer = {
						auto_close = true,
						hidden = true,
						win = {
							list = {
								keys = {
									["Y"] = "yank_relative_path",
									["L"] = "explorer_focus",
									["H"] = "explorer_up",
									["K"] = "preview_scroll_up",
									["J"] = "preview_scroll_down",
									["<Tab>"] = { { "select_and_next", "list_up" } },
									["<S-Tab>"] = "select_and_next",
									["<c-w>z"] = "toggle_maximize",
									["<leader>ga"] = "git_add",
									["<leader>gD"] = "git_rm",
									["<leader>xf"] = "yazi_open",
								},
							},
						},
						actions = {
							yank_relative_path = function(_, item)
								if not item then
									return
								end
								local rel = vim.fn.fnamemodify(item.file, ":.")
								vim.fn.setreg("+", rel)
								vim.fn.setreg('"', rel)
								Snacks.notify.info("Yanked relative path: " .. rel)
							end,
							git_add = {
								action = function(picker)
									local path = Snacks.picker.util.path(picker:current())
									if path then
										require("utils.git").run({ "add", "--", path })
									end
								end,
							},
							git_rm = {
								action = function(picker)
									local path = Snacks.picker.util.path(picker:current())
									if path then
										require("utils.git").run({ "rm", "--cached", "--", path })
									end
								end,
							},
							yazi_open = {
								action = function(picker)
									local path = Snacks.picker.util.path(picker:current())
									if path then
										require("yazi").yazi({}, path)
									end
								end,
							},
						},
					},
					files = {
						hidden = true,
					},
				},
				matcher = {
					frecency = true,
				},
				win = {
					input = {
						keys = {
							["<c-q>"] = { "close", mode = { "n", "i" } },
							["<F1>"] = { "toggle_help", mode = { "n", "i" } },
							["<c-/>"] = { "toggle_help", mode = { "i" } },
							["<a-q>"] = { "qflist", mode = { "i", "n" } },
							["<s-k>"] = { "preview_scroll_up", mode = { "n" } },
							["<s-j>"] = { "preview_scroll_down", mode = { "n" } },
							["<a-k>"] = { "history_back", mode = { "i" } },
							["<a-j>"] = { "history_forward", mode = { "i" } },
							["<tab>"] = { { "select_and_next", "list_up" }, mode = { "i", "n" } },
							["<s-tab>"] = { "select_and_next", mode = { "i", "n" } },
						},
					},
				},
			},
			quickfile = { enabled = true },
			scroll = { enabled = not vim.g.neovide },
			statuscolumn = {
				left = { "git" }, -- priority of signs on the left (high to low)
				right = { "sign", "mark", "fold" }, -- priority of signs on the right (high to low)
				folds = {
					open = true, -- show open fold icons
					git_hl = false, -- use Git Signs hl for fold icons
				},
				git = {
					-- patterns to match Git signs
					patterns = { "GitSign", "MiniDiffSign" },
				},
				refresh = 50, -- refresh at most every 50ms
			},
			styles = {
				dashboard = {
					height = 0.8,
					width = 0.8,
					border = "rounded",
				},
				lazygit = {
					border = "rounded",
				},
				terminal = {
					border = "rounded",
				},
			},
			terminal = {
				enabled = true,
				win = {
					keys = {
						nav_h = false,
						nav_j = false,
						nav_k = false,
						nav_l = false,
					},
				},
			},
			words = { enabled = false },
		},
		init = function()
			require("utils.general").on_very_lazy(function()
				Snacks.toggle.dim():map("<leader>uDt")
			end)
		end,
	},
	{
		"ecruzolivera/snacks-unicode",
		dependencies = { "folke/snacks.nvim" },
		config = function(_, opts)
			require("snacks-unicode").setup(opts)
		end,
		event = "VeryLazy",
		keys = {
			{
				"<leader>sI",
				function()
					Snacks.picker.pick("unicode")
				end,
				desc = "All icons",
			},
		},
	},
}
