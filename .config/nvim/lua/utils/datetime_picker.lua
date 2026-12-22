local M = {}

local date_formats = { "%A", "%Y-%m-%d", "%d.%m.%Y", "%A, %d %B %Y" }
local time_formats = { "%H:%M", "%H:%M:%S", "%I:%M %p" }
local datetime_formats = { "%Y-%m-%d %H:%M", "%Y-%m-%d %H:%M:%S", "%Y-%m-%dT%H:%M:%S%:z" }
local weekdays = {
	mon = true,
	tue = true,
	wed = true,
	thu = true,
	fri = true,
	sat = true,
	sun = true,
}

local function bttf(args)
	local command = { "bttf" }
	vim.list_extend(command, args)
	local result = vim.system(command, { text = true }):wait()
	if result.code ~= 0 then
		return nil, vim.trim(result.stderr or "")
	end
	return vim.trim(result.stdout)
end

local function format_time(format, instant)
	return bttf({ "time", "fmt", "-f", format, "--", instant })
end

-- bttf resolves omitted fields, so inspect the original input for display precision.
local function input_kind(input)
	local text = input:lower():gsub("%[.-%]$", "")
	local weekday = text:match("^[%a%s]*%f[%a](%a+)$")
	if
		text == "today"
		or text == "yesterday"
		or text == "tomorrow"
		or text:match("^%d%d%d%d%-%d%d%-%d%d$")
		or text:match("^%d%d%d%d%d%d%d%d$")
		or (weekday and weekdays[weekday:sub(1, 3)])
	then
		return "date"
	end
	if text:match("^%d%d?:[%d:.]+$") or text:match("^%d[%d:.]*[ap]m$") then
		return "time"
	end

	-- Canonical spans let bttf recognize ISO and friendly duration syntax.
	local span = bttf({ "span", "fmt", "-s", "none", "--sign", "prefix", "--", text })
	if span then
		span = span:gsub("^%-", "")
		local clock_units = span:gsub("%d+mo", ""):gsub("%d+[ywd]", "")
		if clock_units == "" then
			return "date"
		elseif clock_units == span then
			return "time"
		end
	end
	return "datetime"
end

local installations = {}

local function chrono_dir(callback)
	local dir = vim.fs.joinpath(vim.fn.stdpath("data"), "datetime-parser", "current")
	local module = vim.fs.joinpath(dir, "node_modules", "chrono-node", "package.json")
	local marker = vim.fs.joinpath(dir, ".installed")
	local function installed_version()
		local loaded, value = pcall(function()
			return vim.json.decode(table.concat(vim.fn.readfile(module, "b"), "\n"))
		end)
		if loaded and type(value) == "table" and type(value.version) == "string" then
			return value.version
		end
	end
	local marked, marker_lines = pcall(vim.fn.readfile, marker)
	local version = installed_version()
	if marked and version and marker_lines[1] == version then
		callback(dir)
		return
	end
	if installations[dir] then
		table.insert(installations[dir], callback)
		return
	end
	if vim.fn.executable("npm") == 0 then
		callback(nil, "Flexible date input requires npm to install chrono-node")
		return
	end
	local made = pcall(vim.fn.mkdir, dir, "p")
	if not made or vim.fn.isdirectory(dir) == 0 then
		callback(nil, "Cannot create date parser directory: " .. dir)
		return
	end
	installations[dir] = { callback }
	vim.notify("Installing chrono-node for flexible date input…")
	local started, err = pcall(
		vim.system,
		{
			"npm",
			"install",
			"--prefix",
			dir,
			"--ignore-scripts",
			"--no-audit",
			"--no-fund",
			"--no-save",
			"--no-package-lock",
			"chrono-node@latest",
		},
		{ text = true, timeout = 120000 },
		vim.schedule_wrap(function(result)
			local waiting = installations[dir]
			installations[dir] = nil
			local failure = result.code ~= 0 and vim.trim(result.stderr or "") or nil
			if failure == "" then
				failure = "npm exited with code " .. result.code
			end
			if not failure then
				local installed = installed_version()
				if not installed then
					failure = "npm did not install chrono-node"
				else
					local wrote, result = pcall(vim.fn.writefile, { installed }, marker)
					if not wrote or result ~= 0 then
						failure = "Cannot record date parser installation"
					end
				end
			end
			for _, done in ipairs(waiting) do
				done(not failure and dir or nil, failure)
			end
		end)
	)
	if not started then
		local waiting = installations[dir]
		installations[dir] = nil
		for _, done in ipairs(waiting) do
			done(nil, "Cannot start npm: " .. tostring(err))
		end
	end
end

local function parse(input, callback)
	local times = bttf({ "time", "fmt", "--", "now", input })
	if times then
		local now, instant = unpack(vim.split(times, "\n", { plain = true }))
		callback(now, instant, input_kind(input))
		return
	end

	if vim.fn.executable("node") == 0 then
		callback(nil, "Flexible date input requires Node.js on PATH")
		return
	end

	local now, err = format_time("rfc3339", "now")
	if not now then
		callback(nil, err)
		return
	end
	chrono_dir(function(dir, install_err)
		if not dir then
			callback(nil, install_err)
			return
		end
		local script = vim.fs.joinpath(vim.fn.stdpath("config"), "scripts", "datetime-parser", "parse.cjs")
		local result = vim.system({ "node", script, input, now, dir }, { text = true }):wait()
		if result.code ~= 0 then
			callback(nil, vim.trim(result.stderr))
			return
		end
		local parsed = vim.json.decode(result.stdout)
		local instant, format_err = bttf({ "time", "fmt", "--", parsed.instant })
		if not instant then
			callback(nil, format_err)
			return
		end
		callback(now, instant, parsed.kind)
	end)
end

local function date_relative(instant, now)
	local date = format_time("%Y-%m-%d", instant)
	local today = format_time("%Y-%m-%d", now)
	if date == today then
		return "today"
	end
	-- Compare calendar dates at UTC midnight to avoid counting DST hours.
	local span = bttf({ "span", "since", "-l", "day", "-r", date .. "T00:00Z", today .. "T00:00Z" })
	if not span then
		return
	end
	local names = { ["1d ago"] = "yesterday", ["1d"] = "tomorrow" }
	local relative =
		bttf({ "span", "fmt", "-d", "verbose", "-s", "units-and-designators", "--sign", "suffix", "--", span })
	if relative and not vim.endswith(relative, " ago") then
		relative = "in " .. relative
	end
	return names[span], relative
end

local function time_relative(instant, now)
	local span = bttf({ "span", "since", "-r", instant, now })
	local rounded = span and bttf({ "span", "round", "-l", "hour", "-s", "minute", "-m", "trunc", "--", span })
	if not rounded then
		return
	end
	if rounded == "0s" then
		return "now"
	end
	local relative = bttf({ "span", "fmt", "-s", "none", "--sign", "suffix", "--", rounded })
	if relative then
		return vim.endswith(relative, " ago") and relative or "in " .. relative
	end
end

function M.open()
	if vim.fn.executable("bttf") == 0 then
		vim.notify("Date picker requires bttf on PATH", vim.log.levels.ERROR)
		return
	end

	local buf = vim.api.nvim_get_current_buf()
	local win = vim.api.nvim_get_current_win()
	local cursor = vim.api.nvim_win_get_cursor(win)
	local tick = vim.api.nvim_buf_get_changedtick(buf)

	local function insert(value)
		if not vim.api.nvim_buf_is_valid(buf) or not vim.bo[buf].modifiable then
			vim.notify("Date picker: original buffer is unavailable or not modifiable", vim.log.levels.WARN)
			return
		end
		if vim.api.nvim_buf_get_changedtick(buf) ~= tick then
			vim.notify("Date picker: buffer changed; insertion canceled", vim.log.levels.WARN)
			return
		end
		local row, col = cursor[1] - 1, cursor[2]
		vim.api.nvim_buf_set_text(buf, row, col, row, col, { value })
		if vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == buf then
			vim.api.nvim_win_set_cursor(win, { cursor[1], col + #value })
		end
	end

	vim.ui.input({ prompt = "Date/time (e.g. now, 09:00 yesterday): ", default = "now" }, function(input)
		if not input then
			return
		end
		input = vim.trim(input)
		if input == "" then
			input = "now"
		end
		parse(input, function(now, instant, kind)
			if not now then
				vim.notify("Date picker: " .. instant, vim.log.levels.ERROR)
				return
			end

			local items, seen = {}, {}
			local function add(value)
				if value and not seen[value] then
					table.insert(items, { text = value })
					seen[value] = true
				end
			end
			local function add_formats(formats)
				for _, format in ipairs(formats) do
					add(format_time(format, instant))
				end
			end
			if kind ~= "time" then
				local label, relative = date_relative(instant, now)
				add(label)
				add_formats(date_formats)
				add(relative)
			end
			if kind ~= "date" then
				add_formats(time_formats)
				add(time_relative(instant, now))
			end
			if kind == "datetime" then
				add_formats(datetime_formats)
			end
			table.insert(items, { text = "Custom format…", custom = true })

			Snacks.picker({
				title = "Insert date/time",
				items = items,
				format = "text",
				layout = { preset = "select" },
				confirm = function(picker, item)
					picker:close()
					if not item then
						return
					end
					local function finish(format)
						if not format or vim.trim(format) == "" then
							return
						end
						local value, format_err = format_time(format, instant)
						if value and not value:find("\n", 1, true) then
							insert(value)
						else
							vim.notify(
								"Date picker: " .. (format_err or "use a single-line format"),
								vim.log.levels.ERROR
							)
						end
					end
					if item.custom then
						vim.schedule(function()
							local default = ({
								date = date_formats[2],
								time = time_formats[1],
								datetime = datetime_formats[1],
							})[kind]
							vim.ui.input({ prompt = "bttf format: ", default = default }, finish)
						end)
					else
						insert(item.text)
					end
				end,
			})
		end)
	end)
end

return M
