return {
  'stevearc/conform.nvim',
  event = 'BufWritePre',
  config = function()
    local conform = require('conform')
    local prettier_config_files = {
      '.prettierrc',
      '.prettierrc.json',
      '.prettierrc.yml',
      '.prettierrc.yaml',
      '.prettierrc.js',
      '.prettierrc.cjs',
      '.prettierrc.mjs',
      '.prettierrc.ts',
      '.prettierrc.cts',
      '.prettierrc.mts',
      'prettier.config.js',
      'prettier.config.cjs',
      'prettier.config.mjs',
      'prettier.config.ts',
      'prettier.config.cts',
      'prettier.config.mts',
    }

    local function package_json_has_prettier_config(dirname)
      local package_json = vim.fs.joinpath(dirname, 'package.json')
      if vim.fn.filereadable(package_json) ~= 1 then
        return false
      end

      local ok, package = pcall(vim.json.decode, table.concat(vim.fn.readfile(package_json), '\n'))
      return ok and type(package) == 'table' and package.prettier ~= nil
    end

    local function uses_prettier(bufnr)
      local filename = vim.api.nvim_buf_get_name(bufnr)
      if filename == '' then
        return false
      end

      local dirname = vim.fs.dirname(filename)
      while dirname do
        if vim.fs.find(prettier_config_files, { path = dirname, type = 'file', limit = 1 })[1] then
          return true
        end

        if package_json_has_prettier_config(dirname) then
          return true
        end

        local parent = vim.fs.dirname(dirname)
        if parent == dirname then
          break
        end
        dirname = parent
      end

      return false
    end

    local function javascript_formatters(bufnr)
      if uses_prettier(bufnr) then
        return { 'prettier' }
      end
      return { 'oxfmt' }
    end

    conform.setup({
      log_level = vim.log.levels.INFO,
      formatters = {
        -- ['goimports-reviser'] = { prepend_args = { '-rm-unused' } },
        stylua = {
          prepend_args = function(_, ctx)
            local stylua_conf = vim.fs.find('.stylua.toml', {
              path = ctx.dirname,
              upward = true,
              type = 'file',
            })[1] or (vim.fn.stdpath('config') .. '/.stylua.toml')

            if vim.fn.filereadable(stylua_conf) == 1 then
              return { '--config-path', stylua_conf }
            end
            return {}
          end,
        },
        oxfmt = {
          prepend_args = function(self, ctx)
            -- Prefer project config; otherwise keep the editor's formatting defaults.
            if require('conform.formatters.oxfmt').cwd(self, ctx) then
              return {}
            end

            return { '--config', vim.fn.stdpath('config') .. '/.oxfmtrc.json' }
          end,
        },
        goctl = {
          command = 'goctl',
          args = { 'api', 'format', '--stdin' },
        },
      },
      formatters_by_ft = {
        python = { 'ruff_format' },
        lua = { 'stylua' },
        go = { 'goimports', 'goimports-reviser', 'gofumpt' },
        typescript = javascript_formatters,
        typescriptreact = javascript_formatters,
        javascript = javascript_formatters,
        vue = javascript_formatters,
        css = javascript_formatters,
        json = javascript_formatters,
        jsonc = javascript_formatters,
        svelte = javascript_formatters,
        api = { 'goctl' },
      },

      format_on_save = function(bufnr)
        -- Disable with a global or buffer-local variable
        if vim.g.disable_autoformat or vim.b[bufnr].disable_autoformat then
          return
        end
        return { timeout_ms = 500, lsp_format = 'fallback' }
      end,
    })

    vim.keymap.set({ 'n', 'v' }, '=f', function()
      conform.format({
        lsp_format = 'fallback',
        async = false,
        timeout_ms = 500,
      })
    end, { desc = 'Format file (or range in visual mode)' })

    -- Command to toggle format-on-save
    vim.api.nvim_create_user_command('FormatDisable', function(args)
      if args.bang then
        -- FormatDisable! will disable formatting just for this buffer
        vim.b.disable_autoformat = true
      else
        vim.g.disable_autoformat = true
      end
    end, {
      desc = 'Disable autoformat-on-save',
      bang = true,
    })
    vim.api.nvim_create_user_command('FormatEnable', function()
      vim.b.disable_autoformat = false
      vim.g.disable_autoformat = false
    end, {
      desc = 'Re-enable autoformat-on-save',
    })
  end,
}
