local function in_chart(path)
  return vim.fs.root(path, "Chart.yaml") ~= nil
end

vim.filetype.add({
  extension = {
    tf = "terraform",
    tfvars = "terraform",
    hcl = "terraform",
  },
  filename = {
    ["terragrunt.hcl"] = "hcl",
  },
  pattern = {
    [".*/playbooks/.*%.ya?ml"] = "yaml.ansible",
    [".*/roles/.*/tasks/.*%.ya?ml"] = "yaml.ansible",
    [".*/roles/.*/handlers/.*%.ya?ml"] = "yaml.ansible",
    ["playbook.*%.ya?ml"] = "yaml.ansible",
    [".*/docker%-compose[^/]*%.ya?ml"] = "yaml.docker-compose",
    [".*/compose[^/]*%.ya?ml"] = "yaml.docker-compose",
    [".*/templates/.*%.ya?ml"] = function(path)
      return in_chart(path) and "helm" or nil
    end,
    [".*/templates/.*%.tpl"] = function(path)
      return in_chart(path) and "helm" or nil
    end,
    [".*/values[^/]*%.ya?ml"] = function(path)
      return in_chart(path) and "yaml.helm-values" or nil
    end,
  },
})

for _, ft in ipairs({ "yaml.ansible", "yaml.docker-compose", "yaml.helm-values" }) do
  vim.treesitter.language.register("yaml", ft)
end
