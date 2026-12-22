return {
  'stevearc/conform.nvim',
  event = 'BufWritePre',
  config = function()
    local conform = require('conform')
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
        typescript = { 'oxfmt' },
        typescriptreact = { 'oxfmt' },
        javascript = { 'oxfmt' },
        vue = { 'oxfmt' },
        css = { 'oxfmt' },
        json = { 'oxfmt' },
        jsonc = { 'oxfmt' },
        svelte = { 'oxfmt' },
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
