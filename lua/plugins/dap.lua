---@diagnostic disable: undefined-field, undefined-global: vim
--
-- nvim-dap, ported from Windows.
-- LINUX: the Windows config hardcoded pythonPath = '/usr/bin/python', which is
-- wrong on NixOS (there is no /usr/bin/python). Resolved at runtime instead.

return {
  "mfussenegger/nvim-dap",
  cmd = { "DapContinue", "DapToggleBreakpoint", "DapStepOver", "DapStepInto", "DapStepOut", "DapTerminate" },
  keys = {
    { "<F5>",      function() require("dap").continue() end,          desc = "DAP continue" },
    { "<F10>",     function() require("dap").step_over() end,         desc = "DAP step over" },
    { "<F11>",     function() require("dap").step_into() end,         desc = "DAP step into" },
    { "<F12>",     function() require("dap").step_out() end,          desc = "DAP step out" },
    { "<leader>b", function() require("dap").toggle_breakpoint() end, desc = "DAP toggle breakpoint" },
    {
      "<leader>B",
      function()
        require("dap").set_breakpoint(vim.fn.input("Breakpoint condition: "))
      end,
      desc = "DAP conditional breakpoint",
    },
  },
  dependencies = {
    "rcarriga/nvim-dap-ui",
    "nvim-neotest/nvim-nio",
    "theHamsta/nvim-dap-virtual-text",
  },
  config = function()
    local dap = require("dap")

    local python = vim.fn.exepath("python3")
    if python == "" then python = vim.fn.exepath("python") end

    if python ~= "" then
      dap.adapters.python = {
        type = "executable",
        command = python,
        args = { "-m", "debugpy.adapter" },
      }

      dap.configurations.python = {
        {
          type = "python",
          request = "launch",
          name = "Launch file",
          program = "${file}",
          pythonPath = function() return python end,
        },
      }
    end

    -- dap-ui opens and closes with the session.
    local ok, dapui = pcall(require, "dapui")
    if ok then
      dapui.setup()
      dap.listeners.after.event_initialized["dapui_config"] = function() dapui.open() end
      dap.listeners.before.event_terminated["dapui_config"] = function() dapui.close() end
      dap.listeners.before.event_exited["dapui_config"] = function() dapui.close() end
    end
  end,
}
