local severity = {
  error = vim.diagnostic.severity.ERROR,
  warning = vim.diagnostic.severity.WARN,
  notice = vim.diagnostic.severity.INFO,
}

local function decode(out)
  local ok, data = pcall(vim.json.decode, out)
  return ok and type(data) == "table" and data or {}
end

local function has_k8s_manifest(buf)
  local api, kind = false, false
  for _, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
    api = api or line:match("^apiVersion:") ~= nil
    kind = kind or line:match("^kind:") ~= nil
  end
  return api and kind
end

local linters = {
  tflint = {
    applies = function(buf) return vim.bo[buf].filetype == "terraform" end,
    cmd = function(file)
      return { "tflint", "--format=json", "--chdir=" .. vim.fs.dirname(file) }
    end,
    parse = function(out, file)
      local items = {}
      for _, i in ipairs(decode(out).issues or {}) do
        local r = i.range
        if r.filename == vim.fs.basename(file) then
          items[#items + 1] = {
            lnum = r.start.line - 1,
            col = r.start.column - 1,
            end_lnum = r["end"].line - 1,
            end_col = r["end"].column - 1,
            severity = severity[i.rule.severity] or severity.warning,
            message = i.message,
            code = i.rule.name,
          }
        end
      end
      return items
    end,
  },
  actionlint = {
    applies = function(_, file) return file:match("/%.github/workflows/[^/]+%.ya?ml$") ~= nil end,
    cmd = function(file) return { "actionlint", "-format", "{{json .}}", file } end,
    parse = function(out)
      local items = {}
      for _, i in ipairs(decode(out)) do
        items[#items + 1] = {
          lnum = i.line - 1,
          col = i.column - 1,
          severity = severity.error,
          message = i.message,
          code = i.kind,
        }
      end
      return items
    end,
  },
  kubeconform = {
    applies = function(buf) return vim.bo[buf].filetype == "yaml" and has_k8s_manifest(buf) end,
    cmd = function(file) return { "kubeconform", "-output", "json", "-ignore-missing-schemas", file } end,
    parse = function(out)
      local items = {}
      for _, r in ipairs(decode(out).resources or {}) do
        if r.status == "statusInvalid" or r.status == "statusError" then
          local msgs = {}
          for _, e in ipairs(r.validationErrors or {}) do
            msgs[#msgs + 1] = e.path .. ": " .. e.msg
          end
          items[#items + 1] = {
            lnum = 0,
            col = 0,
            severity = severity.error,
            message = (r.kind or "?") .. "/" .. (r.name or "?") .. ": " .. (#msgs > 0 and table.concat(msgs, "; ") or r.msg),
          }
        end
      end
      return items
    end,
  },
}

vim.api.nvim_create_autocmd({ "FileType", "BufWritePost" }, {
  callback = function(args)
    local file = vim.api.nvim_buf_get_name(args.buf)
    if file == "" then
      return
    end
    for name, l in pairs(linters) do
      local cmd = l.cmd(file)
      if vim.fn.executable(cmd[1]) == 1 and l.applies(args.buf, file) then
        vim.system(cmd, { text = true }, vim.schedule_wrap(function(res)
          if vim.api.nvim_buf_is_valid(args.buf) then
            local items = l.parse(res.stdout or "", file)
            for _, item in ipairs(items) do
              item.source = name
            end
            local ns = vim.api.nvim_create_namespace("lint." .. name)
            vim.diagnostic.set(ns, args.buf, items)
          end
        end))
      end
    end
  end,
})
