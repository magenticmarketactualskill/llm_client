# frozen_string_literal: true

require_relative "lib/mcp_skill_client_server/version"

Gem::Specification.new do |spec|
  spec.name = "mcp_skill_client_server"
  spec.version = McpSkillClientServer::VERSION
  spec.authors = ["RunSpace Team"]
  spec.summary = "MCP client/server with Skills execution engine"
  spec.description = "A Ruby gem providing bidirectional MCP (Model Context Protocol) support - both client and server - with LLM integration and a skills execution engine."
  spec.homepage = "https://github.com/actual-skill/RunSpace"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.1.0"

  spec.files = Dir.chdir(__dir__) do
    Dir["{lib}/**/*", "LICENSE", "README.md", "CHANGELOG.md"]
  end
  spec.require_paths = ["lib"]

  # Runtime dependencies
  spec.add_dependency "faraday", "~> 2.0"
  spec.add_dependency "faraday-retry", "~> 2.0"
  spec.add_dependency "websocket-client-simple", "~> 0.8"
  spec.add_dependency "faye-websocket", "~> 0.11"
  spec.add_dependency "json_schemer", "~> 2.0"
  spec.add_dependency "rubyzip", "~> 2.3"
end
